-- Candidato de homologação, NÃO aplicar em produção.
-- Coleta de uma empresa e garagem, sem preços, sem cadastro automático de pneus.
create table frota_acesso.coletas_gravacoes (
 id uuid primary key, coleta_id uuid not null references public.coletas(id),
 empresa text not null, garagem_id integer not null,
 acao text not null check(acao in ('envio','retorno')),
 responsavel uuid not null, ocorrido_em timestamptz not null default clock_timestamp(),
 pedido jsonb not null, resultado jsonb not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create unique index etapa6_coleta_envio_unico on frota_acesso.coletas_gravacoes(coleta_id) where acao='envio';
alter table frota_acesso.coletas_gravacoes enable row level security;
revoke all on frota_acesso.coletas_gravacoes from public,anon,authenticated,service_role;

create function frota_acesso.enviar_coleta(p_id uuid,p_empresa text,p_garagem_id integer,p_reformadora integer,p_nota text,p_data date,p_linhas jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 linha record; x jsonb; pneu public.pneus%rowtype; novo public.pneus%rowtype;
 antigo frota_acesso.coletas_gravacoes%rowtype; pedido_json jsonb; linhas_json jsonb;
 nome_garagem text; item uuid; trilha jsonb:='[]'::jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_data is null or p_data>(now() at time zone 'America/Sao_Paulo')::date
  or nullif(btrim(p_nota),'') is null or length(btrim(p_nota))>100
  or jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Informe a coleta.' using errcode='22023'; end if;
 if jsonb_array_length(p_linhas) not between 1 and 500 then raise exception 'Quantidade de itens inválida.' using errcode='22023'; end if;
 for x in select value from jsonb_array_elements(p_linhas) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Item inválido.' using errcode='22023'; end if;
  if jsonb_typeof(x->'fogo') is distinct from 'string' or nullif(btrim(x->>'fogo'),'') is null
   or x->>'fogo'<>btrim(x->>'fogo') or length(x->>'fogo')>100
   or jsonb_typeof(x->'motivo') is distinct from 'string' or x->>'motivo' not in ('REFORMA','CONSERTO')
   or (x-'fogo'-'motivo')<>'{}'::jsonb then raise exception 'Item inválido.' using errcode='22023'; end if;
 end loop;
 if (select count(distinct l->>'fogo') from jsonb_array_elements(p_linhas) l)<>jsonb_array_length(p_linhas)
 then raise exception 'Pneu repetido.' using errcode='22023'; end if;
 select jsonb_agg(value order by value->>'fogo') into linhas_json from jsonb_array_elements(p_linhas);
 pedido_json:=jsonb_build_object('nota',btrim(p_nota),'data',p_data,'reformadora',p_reformadora,'linhas',linhas_json);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,63));
 select * into antigo from frota_acesso.coletas_gravacoes where id=p_id;
 if found then
  if antigo.responsavel=auth.uid() and antigo.empresa=p_empresa and antigo.garagem_id=p_garagem_id
   and antigo.acao='envio' and antigo.coleta_id=p_id and antigo.pedido=pedido_json then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 if exists(select from public.coletas where id=p_id) then raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 perform 1 from frota_acesso.reformadoras_escopo m join public.empresas_reformadoras r on r.id=m.reformadora_id
 where m.reformadora_id=p_reformadora and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of m,r;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select nome_legado into nome_garagem from frota_acesso.garagens_transferencia
 where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and l.nome='Estoque'
 and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
 if not found then raise exception 'Estoque não confirmado.' using errcode='42501'; end if;
 insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status)
 values(p_id,btrim(p_nota),p_data,p_garagem_id,p_reformadora,'ABERTA');
 insert into frota_acesso.coletas_escopo values(p_id,p_empresa,p_garagem_id);
 for linha in select * from jsonb_to_recordset(linhas_json) l(fogo text,motivo text) order by fogo loop
  select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
  where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p."Nr Pneu"=linha.fogo
  for update of p for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if upper(btrim(pneu.posicao)) is distinct from 'ESTOQUE' or pneu.localizacao is not null or pneu.garagem is distinct from nome_garagem
   or upper(btrim(coalesce(pneu.status_pneu,''))) in ('SUCATA','NA REFORMADORA')
   or exists(select from public.pneu_montagens where pneu_uid=pneu.uid)
   or exists(select from public.pneu_sucatas where pneu_uid=pneu.uid)
   or exists(select from frota_acesso.ajustes_estoque where pneu_uid=pneu.uid and estado='pendente')
   or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
    and (i.pneu_uid=pneu.uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))) then
   raise exception 'Pneu indisponível para coleta.' using errcode='22023'; end if;
  insert into public.itens_coleta(id_coleta,pneu_uid,empresa_pneu,numero_fogo,medida,marca,modelo,desenho,dot,vida,motivo_saida,status_item)
  values(p_id,pneu.uid,p_empresa,pneu."Nr Pneu",pneu.medida,pneu.marca,pneu.desenho,pneu.desenho,pneu.dot,pneu.vida,linha.motivo,'NA REFORMADORA')
  returning id into item;
  update public.pneus set posicao=null,localizacao=null,status_pneu='NA REFORMADORA' where uid=pneu.uid returning * into novo;
  if not found or novo.posicao is not null or novo.localizacao is not null or novo.status_pneu is distinct from 'NA REFORMADORA'
   or (to_jsonb(novo)-'posicao'-'localizacao'-'status_pneu') is distinct from (to_jsonb(pneu)-'posicao'-'localizacao'-'status_pneu')
  then raise exception 'Cadastro alterado de modo inesperado.' using errcode='22023'; end if;
  trilha:=trilha||jsonb_build_array(jsonb_build_object('item',item,'uid',pneu.uid,'antes',to_jsonb(pneu),'depois',to_jsonb(novo)));
 end loop;
 insert into frota_acesso.coletas_gravacoes(id,coleta_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,p_id,p_empresa,p_garagem_id,'envio',auth.uid(),pedido_json,trilha);
 return p_id;
end $$;

create function frota_acesso.retornar_coleta(p_id uuid,p_empresa text,p_garagem_id integer,p_coleta uuid,p_data date,p_linhas jsonb)
returns integer language plpgsql security definer set search_path='' as $$
declare
 x jsonb; linha record; c public.coletas%rowtype; i public.itens_coleta%rowtype;
 pneu public.pneus%rowtype; novo public.pneus%rowtype; antigo frota_acesso.coletas_gravacoes%rowtype;
 pedido_json jsonb; linhas_json jsonb; nome_garagem text; trilha jsonb:='[]'::jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_coleta is null or p_data is null or p_data>(now() at time zone 'America/Sao_Paulo')::date
  or jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Informe o retorno.' using errcode='22023'; end if;
 if jsonb_array_length(p_linhas) not between 1 and 500 then raise exception 'Quantidade de itens inválida.' using errcode='22023'; end if;
 for x in select value from jsonb_array_elements(p_linhas) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Item inválido.' using errcode='22023'; end if;
  if jsonb_typeof(x->'id') is distinct from 'string' or x->>'id' !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
   or jsonb_typeof(x->'sulco') is distinct from 'number' or (x->>'sulco') !~ '^[0-9]{1,3}(\.[0-9]{1,3})?$'
   or (x-'id'-'sulco')<>'{}'::jsonb then raise exception 'Item ou sulco inválido.' using errcode='22023'; end if;
 end loop;
 if (select count(distinct l->>'id') from jsonb_array_elements(p_linhas) l)<>jsonb_array_length(p_linhas)
 then raise exception 'Item repetido.' using errcode='22023'; end if;
 select jsonb_agg(value order by value->>'id') into linhas_json from jsonb_array_elements(p_linhas);
 pedido_json:=jsonb_build_object('data',p_data,'linhas',linhas_json);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,63));
 select * into antigo from frota_acesso.coletas_gravacoes where id=p_id;
 if found then
  if antigo.responsavel=auth.uid() and antigo.empresa=p_empresa and antigo.garagem_id=p_garagem_id
   and antigo.acao='retorno' and antigo.coleta_id=p_coleta and antigo.pedido=pedido_json then return jsonb_array_length(antigo.resultado); end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 -- Só retornar coletas abertas por este candidato; não inferir situação legada.
 select h.* into c from public.coletas h join frota_acesso.coletas_escopo m on m.coleta_id=h.id
 join frota_acesso.reformadoras_escopo r on r.reformadora_id=h.id_reformadora and r.empresa=m.empresa and r.garagem_id=m.garagem_id
 where h.id=p_coleta and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 and exists(select from frota_acesso.coletas_gravacoes a where a.coleta_id=h.id and a.acao='envio' and a.empresa=m.empresa and a.garagem_id=m.garagem_id)
 for update of h for share of m,r;
 if not found or not frota_acesso.coleta_visivel(p_coleta) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if c.status is distinct from 'ABERTA' or p_data<c.data_envio then raise exception 'Coleta ou data inválida.' using errcode='22023'; end if;
 select nome_legado into nome_garagem from frota_acesso.garagens_transferencia where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and l.nome='Estoque'
 and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
 if not found then raise exception 'Estoque não confirmado.' using errcode='42501'; end if;
 for linha in select * from jsonb_to_recordset(linhas_json) l(id uuid,sulco numeric) order by id loop
  select * into i from public.itens_coleta where id=linha.id and id_coleta=p_coleta for update;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if i.status_item is distinct from 'NA REFORMADORA' or i.empresa_pneu is distinct from p_empresa
    or i.motivo_saida not in ('REFORMA','CONSERTO') then raise exception 'Item não pendente.' using errcode='22023'; end if;
  select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
  where p.uid=i.pneu_uid and p."Nr Pneu"=i.numero_fogo and m.empresa=p_empresa and m.garagem_id=p_garagem_id
  for update of p for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if pneu.status_pneu is distinct from 'NA REFORMADORA' or pneu.posicao is not null or pneu.localizacao is not null
   or pneu.garagem is distinct from nome_garagem
   or exists(select from public.pneu_montagens where pneu_uid=pneu.uid)
   or exists(select from public.pneu_sucatas where pneu_uid=pneu.uid)
   or exists(select from frota_acesso.ajustes_estoque where pneu_uid=pneu.uid and estado='pendente')
   then raise exception 'Cadastro inconsistente para retorno.' using errcode='22023'; end if;
  update public.itens_coleta set status_item='ENTREGUE',data_entrega=p_data,destino_pneu=p_garagem_id::text,
   sulco=linha.sulco::text,recebido_em=clock_timestamp(),recebido_por=auth.uid() where id=i.id;
  update public.pneus set posicao='ESTOQUE',localizacao=null,status_pneu=null,sulco_atual=linha.sulco where uid=pneu.uid returning * into novo;
  if not found or novo.posicao is distinct from 'ESTOQUE' or novo.localizacao is not null or novo.status_pneu is not null
   or novo.sulco_atual is distinct from linha.sulco
   or (to_jsonb(novo)-'posicao'-'localizacao'-'status_pneu'-'sulco_atual') is distinct from (to_jsonb(pneu)-'posicao'-'localizacao'-'status_pneu'-'sulco_atual')
  then raise exception 'Cadastro alterado de modo inesperado.' using errcode='22023'; end if;
  trilha:=trilha||jsonb_build_array(jsonb_build_object('item',i.id,'uid',pneu.uid,'antes',to_jsonb(pneu),'depois',to_jsonb(novo)));
 end loop;
 if not exists(select from public.itens_coleta where id_coleta=p_coleta and status_item='NA REFORMADORA') then
  update public.coletas set status='FINALIZADA' where id=p_coleta;
 end if;
 insert into frota_acesso.coletas_gravacoes(id,coleta_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,p_coleta,p_empresa,p_garagem_id,'retorno',auth.uid(),pedido_json,trilha);
 return jsonb_array_length(trilha);
end $$;
revoke all on function frota_acesso.enviar_coleta(uuid,text,integer,integer,text,date,jsonb),frota_acesso.retornar_coleta(uuid,text,integer,uuid,date,jsonb) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.enviar_coleta(uuid,text,integer,integer,text,date,jsonb),frota_acesso.retornar_coleta(uuid,text,integer,uuid,date,jsonb) to authenticated;
create function public.enviar_coleta_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_reformadora integer,p_nota text,p_data date,p_linhas jsonb)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.enviar_coleta(p_id,p_empresa,p_garagem_id,p_reformadora,p_nota,p_data,p_linhas)
$$;
create function public.retornar_coleta_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_coleta uuid,p_data date,p_linhas jsonb)
returns integer language sql security invoker set search_path='' as $$
 select frota_acesso.retornar_coleta(p_id,p_empresa,p_garagem_id,p_coleta,p_data,p_linhas)
$$;
revoke all on function public.enviar_coleta_escopo(uuid,text,integer,integer,text,date,jsonb),public.retornar_coleta_escopo(uuid,text,integer,uuid,date,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.enviar_coleta_escopo(uuid,text,integer,integer,text,date,jsonb),public.retornar_coleta_escopo(uuid,text,integer,uuid,date,jsonb) to authenticated;
