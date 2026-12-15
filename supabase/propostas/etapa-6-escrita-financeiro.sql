-- Proposta de homologação exclusivamente em CI descartável. NÃO aplicar em produção.
-- Catálogos já confirmados. Relação fornecedor/reformadora explícita.
create table frota_acesso.fornecedores_reformadoras (
 fornecedor_id uuid not null, reformadora_id integer not null, empresa text not null, garagem_id integer not null,
 primary key(fornecedor_id,reformadora_id,empresa,garagem_id),
 foreign key(fornecedor_id,empresa,garagem_id) references frota_acesso.fornecedores_fin_escopo(fornecedor_id,empresa,garagem_id),
 foreign key(reformadora_id,empresa,garagem_id) references frota_acesso.reformadoras_escopo(reformadora_id,empresa,garagem_id)
);
alter table frota_acesso.fornecedores_reformadoras enable row level security;
revoke all on frota_acesso.fornecedores_reformadoras from public,anon,authenticated,service_role;
create table frota_acesso.financeiro_gravacoes (
 id uuid primary key, nota_id uuid not null references public.fin_notas(id), parcela_id uuid references public.fin_parcelas(id),
 empresa text not null, garagem_id integer not null, acao text not null check(acao in ('nota','pagamento')),
 responsavel uuid not null, ocorrido_em timestamptz not null default clock_timestamp(),
 pedido jsonb not null, resultado jsonb not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id),
 check((acao='nota' and parcela_id is null) or (acao='pagamento' and parcela_id is not null))
);
create unique index etapa6_fin_gravacao_nota on frota_acesso.financeiro_gravacoes(nota_id) where acao='nota';
create unique index etapa6_fin_gravacao_parcela on frota_acesso.financeiro_gravacoes(parcela_id) where acao='pagamento';
alter table frota_acesso.financeiro_gravacoes enable row level security;
revoke all on frota_acesso.financeiro_gravacoes from public,anon,authenticated,service_role;

create function frota_acesso.registrar_nota_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_nota jsonb,p_itens jsonb,p_parcelas jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 n public.fin_notas%rowtype;
 i record; p record; x jsonb; conferido numeric;
 v_garagem text; v_pedido jsonb; v_anterior frota_acesso.financeiro_gravacoes%rowtype;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='financeiro'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or jsonb_typeof(p_nota) is distinct from 'object' or jsonb_typeof(p_itens) is distinct from 'array'
 or jsonb_typeof(p_parcelas) is distinct from 'array' then raise exception 'Informe nota, itens e parcelas.' using errcode='22023'; end if;
 if jsonb_array_length(p_itens) not between 1 and 500 or jsonb_array_length(p_parcelas) not between 1 and 120
 or (p_nota-array['numero','serie','emissao','fornecedor_id','coleta_id','condicao','observacao','total'])<>'{}'::jsonb
 or jsonb_typeof(p_nota->'total') is distinct from 'number' or (p_nota->>'total') !~ '^[0-9]{1,12}(\.[0-9]{1,2})?$'
 or jsonb_typeof(p_nota->'numero') is distinct from 'string' or length(btrim(p_nota->>'numero')) not between 1 and 100
 or jsonb_typeof(p_nota->'condicao') is distinct from 'string' or length(btrim(p_nota->>'condicao')) not between 1 and 100
 or length(coalesce(p_nota->>'serie',''))>30 or length(coalesce(p_nota->>'observacao',''))>1000
 then raise exception 'Dados da nota inválidos.' using errcode='22023'; end if;
 for x in select value from jsonb_array_elements(p_itens) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Item inválido.' using errcode='22023'; end if;
  if (x-array['categoria_id','descricao','quantidade','unitario','coleta_item_id'])<>'{}'::jsonb
  or jsonb_typeof(x->'descricao') is distinct from 'string' or length(btrim(x->>'descricao')) not between 1 and 500
  or jsonb_typeof(x->'quantidade') is distinct from 'number' or (x->>'quantidade') !~ '^[0-9]{1,9}(\.[0-9]{1,3})?$'
  or jsonb_typeof(x->'unitario') is distinct from 'number' or (x->>'unitario') !~ '^[0-9]{1,10}(\.[0-9]{1,4})?$'
  then raise exception 'Item inválido.' using errcode='22023'; end if;
  if (x->>'quantidade')::numeric<=0 or (x->>'unitario')::numeric<=0 then raise exception 'Item inválido.' using errcode='22023'; end if;
 end loop;
 for x in select value from jsonb_array_elements(p_parcelas) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Parcela inválida.' using errcode='22023'; end if;
  if (x-array['ordem','vencimento','valor'])<>'{}'::jsonb
  or jsonb_typeof(x->'valor') is distinct from 'number' or (x->>'valor') !~ '^[0-9]{1,12}(\.[0-9]{1,2})?$'
  or jsonb_typeof(x->'ordem') is distinct from 'number' or (x->>'ordem') !~ '^[0-9]{1,3}$'
  or jsonb_typeof(x->'vencimento') is distinct from 'string'
  then raise exception 'Parcela inválida.' using errcode='22023'; end if;
  if (x->>'valor')::numeric<=0 then raise exception 'Parcela inválida.' using errcode='22023'; end if;
 end loop;
 n:=jsonb_populate_record(null::public.fin_notas,p_nota);
 n.id:=p_id; n.empresa:=p_empresa;
 if n.emissao is null or n.emissao>(now() at time zone 'America/Sao_Paulo')::date
 or n.fornecedor_id is null or n.total is null or n.total<=0 then raise exception 'Nota inválida.' using errcode='22023'; end if;
 -- Ordem do array faz parte do pedido. Reenvio idêntico, sem sobrescrita.
 v_pedido:=jsonb_build_object('nota',p_nota,'itens',p_itens,'parcelas',p_parcelas);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,65));
 select * into v_anterior from frota_acesso.financeiro_gravacoes where id=p_id;
 if found then
  if v_anterior.responsavel=auth.uid() and v_anterior.empresa=p_empresa and v_anterior.garagem_id=p_garagem_id
   and v_anterior.acao='nota' and v_anterior.nota_id=p_id and v_anterior.pedido=v_pedido
   and frota_acesso.nota_visivel(p_id) then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 if exists(select from public.fin_notas where id=p_id) then raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 select nome_legado into v_garagem from frota_acesso.garagens_transferencia where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 n.garagem:=v_garagem;
 perform 1 from public.fin_fornecedores f join frota_acesso.fornecedores_fin_escopo m on m.fornecedor_id=f.id
 where f.id=n.fornecedor_id and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of f,m;
 if not found then raise exception 'Fornecedor não autorizado.' using errcode='42501'; end if;
 if n.coleta_id is not null then
  perform 1 from public.coletas c join frota_acesso.coletas_escopo m on m.coleta_id=c.id
   join frota_acesso.fornecedores_reformadoras f on f.reformadora_id=c.id_reformadora and f.empresa=m.empresa and f.garagem_id=m.garagem_id
  where c.id=n.coleta_id and m.empresa=p_empresa and m.garagem_id=p_garagem_id and f.fornecedor_id=n.fornecedor_id
   and c.status='FINALIZADA' and c.data_envio<=n.emissao for update of c for share of m,f;
  if not found then raise exception 'Coleta não autorizada ou não finalizada.' using errcode='42501'; end if;
  if not exists(select from public.itens_coleta where id_coleta=n.coleta_id)
    or exists(select from public.itens_coleta where id_coleta=n.coleta_id and status_item is distinct from 'ENTREGUE')
    then raise exception 'Coleta com itens não entregues.' using errcode='22023'; end if;
 end if;
 for i in select * from jsonb_to_recordset(p_itens) l(categoria_id uuid,coleta_item_id uuid) loop
  perform 1 from public.fin_categorias cat join frota_acesso.categorias_fin_escopo m on m.categoria_id=cat.id
  where cat.id=i.categoria_id and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of cat,m;
  if not found then raise exception 'Categoria não autorizada.' using errcode='42501'; end if;
  if n.coleta_id is null and i.coleta_item_id is not null then raise exception 'Item sem coleta.' using errcode='22023'; end if;
  if n.coleta_id is not null and not exists(
   select from public.fin_categorias cat join public.itens_coleta ic on ic.id_coleta=n.coleta_id
   where cat.id=i.categoria_id and (i.coleta_item_id is null or ic.id=i.coleta_item_id)
    and ic.empresa_pneu=p_empresa and ic.status_item='ENTREGUE'
    and ((cat.grupo='recapagem' and upper(btrim(ic.motivo_saida))='REFORMA')
      or (cat.grupo='conserto' and upper(btrim(ic.motivo_saida))='CONSERTO'))
  ) then raise exception 'Serviço incompatível com coleta.' using errcode='22023'; end if;
 end loop;
 -- Reutiliza validação de totais, itens, parcelas e conflito de cobrança da migration anterior.
 select sum(round(x.quantidade::numeric(12,3)*x.unitario::numeric(14,4),2)) into conferido
   from jsonb_to_recordset(p_itens) x(quantidade numeric,unitario numeric);
 if n.total is null or n.total is distinct from conferido or n.total is distinct from (
   select sum(x.valor::numeric(14,2)) from jsonb_to_recordset(p_parcelas) x(valor numeric)
 ) then raise exception 'O total da nota deve coincidir com os itens e as parcelas.' using errcode='22023'; end if;

 insert into public.fin_notas(id,numero,serie,emissao,empresa,garagem,fornecedor_id,coleta_id,condicao,observacao,total,criado_por)
 values(n.id,btrim(n.numero),btrim(coalesce(n.serie,'')),n.emissao,btrim(n.empresa),btrim(n.garagem),
        n.fornecedor_id,n.coleta_id,btrim(n.condicao),coalesce(n.observacao,''),n.total,auth.uid());
 for i in select * from jsonb_to_recordset(p_itens) x(
   categoria_id uuid,descricao text,quantidade numeric,unitario numeric,coleta_item_id uuid)
 loop
  if i.coleta_item_id is not null and (i.quantidade is distinct from 1::numeric or not exists (
   select from public.itens_coleta c join public.fin_categorias cat on cat.id=i.categoria_id
   where c.id=i.coleta_item_id and c.id_coleta=n.coleta_id and c.pneu_uid is not null
     and c.empresa_pneu=n.empresa and c.status_item='ENTREGUE'
     and ((cat.grupo='recapagem' and upper(btrim(c.motivo_saida))='REFORMA')
       or (cat.grupo='conserto' and upper(btrim(c.motivo_saida))='CONSERTO'))
  )) then raise exception 'O item individual deve ser unitário, entregue, da mesma empresa e serviço, e pertencer à coleta.' using errcode='22023'; end if;
  if n.coleta_id is not null and exists (
    select from public.fin_itens antigo join public.fin_notas anterior on anterior.id=antigo.nota_id
    join public.fin_categorias anterior_cat on anterior_cat.id=antigo.categoria_id
    join public.fin_categorias novo_cat on novo_cat.id=i.categoria_id
    where anterior.coleta_id=n.coleta_id and novo_cat.grupo in ('recapagem','conserto')
      and anterior_cat.grupo=novo_cat.grupo and (
        (antigo.nota_id<>n.id and (antigo.coleta_item_id is null or i.coleta_item_id is null))
        or (antigo.nota_id=n.id and (antigo.coleta_item_id is null)<>(i.coleta_item_id is null))
      )
  ) then raise exception 'Já há cobrança consolidada ou individual conflitante para este serviço na coleta.' using errcode='22023'; end if;
  insert into public.fin_itens(nota_id,categoria_id,descricao,quantidade,unitario,coleta_item_id)
   values(n.id,i.categoria_id,btrim(i.descricao),i.quantidade,i.unitario,i.coleta_item_id);
 end loop;
 for p in select x.* from jsonb_to_recordset(p_parcelas) x(ordem integer,vencimento date,valor numeric)
 loop
  if p.ordem not between 1 and jsonb_array_length(p_parcelas) or p.vencimento < n.emissao then
   raise exception 'Ordem ou vencimento de parcela inválido.' using errcode='22023';
  end if;
  insert into public.fin_parcelas(nota_id,ordem,vencimento,valor) values(n.id,p.ordem,p.vencimento,p.valor);
 end loop;

 insert into frota_acesso.notas_escopo values(n.id,p_empresa,p_garagem_id);
 if not frota_acesso.nota_visivel(n.id) then raise exception 'Nota incompatível com escopo ou totais.' using errcode='22023'; end if;
 insert into frota_acesso.financeiro_gravacoes(id,nota_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,n.id,p_empresa,p_garagem_id,'nota',auth.uid(),v_pedido,jsonb_build_object('total',n.total,'itens',jsonb_array_length(p_itens),'parcelas',jsonb_array_length(p_parcelas)));
 return n.id;
exception when unique_violation then
 raise exception 'Registro duplicado ou indisponível.' using errcode='22023';
end $$;

create function frota_acesso.pagar_parcela_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_parcela uuid,p_data date)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 v_nota public.fin_notas%rowtype; v_parcela public.fin_parcelas%rowtype; v_depois public.fin_parcelas%rowtype;
 v_anterior frota_acesso.financeiro_gravacoes%rowtype; v_pedido jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='financeiro'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_parcela is null or p_data is null or p_data>(now() at time zone 'America/Sao_Paulo')::date
 then raise exception 'Dados de pagamento inválidos.' using errcode='22023'; end if;
 select n.* into v_nota from public.fin_notas n join frota_acesso.notas_escopo m on m.nota_id=n.id
 join public.fin_parcelas p on p.nota_id=n.id
 where p.id=p_parcela and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of n for share of m;
 if not found or not frota_acesso.nota_visivel(v_nota.id) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 v_pedido:=jsonb_build_object('parcela',p_parcela,'data',p_data);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,65));
 select * into v_anterior from frota_acesso.financeiro_gravacoes where id=p_id;
 if found then
  if v_anterior.responsavel=auth.uid() and v_anterior.empresa=p_empresa and v_anterior.garagem_id=p_garagem_id
   and v_anterior.acao='pagamento' and v_anterior.parcela_id=p_parcela and v_anterior.pedido=v_pedido then return p_parcela; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 select * into v_parcela from public.fin_parcelas where id=p_parcela and nota_id=v_nota.id for update;
 if not found or v_parcela.pago_em is not null or v_parcela.pago_por is not null or p_data<v_nota.emissao
 then raise exception 'Parcela ou data indisponível.' using errcode='22023'; end if;
 update public.fin_parcelas set pago_em=p_data,pago_por=auth.uid() where id=p_parcela returning * into v_depois;
 if not found or v_depois.pago_em is distinct from p_data or v_depois.pago_por is distinct from auth.uid()
 or (to_jsonb(v_depois)-'pago_em'-'pago_por') is distinct from (to_jsonb(v_parcela)-'pago_em'-'pago_por')
 then raise exception 'Parcela alterada inesperadamente.' using errcode='22023'; end if;
 insert into frota_acesso.financeiro_gravacoes(id,nota_id,parcela_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,v_nota.id,p_parcela,p_empresa,p_garagem_id,'pagamento',auth.uid(),v_pedido,jsonb_build_object('antes',to_jsonb(v_parcela),'depois',to_jsonb(v_depois)));
 return p_parcela;
end $$;
revoke all on function frota_acesso.registrar_nota_escopo(uuid,text,integer,jsonb,jsonb,jsonb),frota_acesso.pagar_parcela_escopo(uuid,text,integer,uuid,date) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.registrar_nota_escopo(uuid,text,integer,jsonb,jsonb,jsonb),frota_acesso.pagar_parcela_escopo(uuid,text,integer,uuid,date) to authenticated;
create function public.registrar_nota_pneu_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_nota jsonb,p_itens jsonb,p_parcelas jsonb)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.registrar_nota_escopo(p_id,p_empresa,p_garagem_id,p_nota,p_itens,p_parcelas)
$$;
create function public.pagar_parcela_pneu_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_parcela uuid,p_data date)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.pagar_parcela_escopo(p_id,p_empresa,p_garagem_id,p_parcela,p_data)
$$;
revoke all on function public.registrar_nota_pneu_escopo(uuid,text,integer,jsonb,jsonb,jsonb),public.pagar_parcela_pneu_escopo(uuid,text,integer,uuid,date) from public,anon,authenticated,service_role;
grant execute on function public.registrar_nota_pneu_escopo(uuid,text,integer,jsonb,jsonb,jsonb),public.pagar_parcela_pneu_escopo(uuid,text,integer,uuid,date) to authenticated;
