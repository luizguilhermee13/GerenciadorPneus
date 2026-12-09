-- Candidato exclusivo para CI descartável. NÃO aplicar em produção.
create table frota_acesso.importacoes_gravacoes (
 lote_id uuid primary key references public.frota_importacoes(id),
 empresa text not null, garagem_id integer not null, autor uuid not null,
 pedido jsonb not null, revertido_em timestamptz, revertido_por uuid, motivo_reversao text,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id),
 check((revertido_em is null and revertido_por is null and motivo_reversao is null)
 or (revertido_em is not null and revertido_por is not null and revertido_por<>autor and motivo_reversao is not null))
);
create table frota_acesso.importacoes_linhas (
 lote_id uuid not null references frota_acesso.importacoes_gravacoes(lote_id),
 alvo text not null, tipo text not null check(tipo in ('pneus','carros','sulco','calibragem','notas')),
 snapshot jsonb not null, tocado boolean not null default false,
 primary key(lote_id,alvo)
);
create index etapa6_import_alvo on frota_acesso.importacoes_linhas(tipo,alvo);
alter table frota_acesso.importacoes_gravacoes enable row level security;
alter table frota_acesso.importacoes_linhas enable row level security;
revoke all on frota_acesso.importacoes_gravacoes,frota_acesso.importacoes_linhas from public,anon,authenticated,service_role;

-- Inclusive alteração seguida de restauração dos valores originais.
create function frota_acesso.marcar_cadastro_importado() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 update frota_acesso.importacoes_linhas set tocado=true
 where tipo=tg_table_name and alvo=case when tg_table_name='pneus' then to_jsonb(old)->>'uid' else to_jsonb(old)->>'id' end;
 return old;
end $$;
revoke all on function frota_acesso.marcar_cadastro_importado() from public,anon,authenticated,service_role;
create trigger etapa6_import_pneu_tocado after update or delete on public.pneus for each row execute function frota_acesso.marcar_cadastro_importado();
create trigger etapa6_import_carro_tocado after update or delete on public.carros for each row execute function frota_acesso.marcar_cadastro_importado();

create function frota_acesso.importar_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_tipo text,p_arquivo text,p_linhas jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 v_perfil text; v_garagem text; v_assinatura text; v_pedido jsonb;
 v_anterior frota_acesso.importacoes_gravacoes%rowtype;
 r jsonb; v_alvo text; v_evento uuid; v_carro uuid; v_pneu text; v_forn uuid; v_cat uuid;
 v_dados jsonb; v_snapshot jsonb; v_fogo text; v_prefixo text; v_pos text;
 v_dia date:=(now() at time zone 'America/Sao_Paulo')::date;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_tipo is null or p_tipo not in ('pneus','carros','sulco','calibragem','notas') then raise exception 'Tipo inválido.' using errcode='22023'; end if;
 v_perfil:=case when p_tipo='notas' then 'financeiro' else 'operador' end;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil=v_perfil
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or nullif(btrim(p_arquivo),'') is null or length(p_arquivo)>255
 or jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Lote inválido.' using errcode='22023'; end if;
 if jsonb_array_length(p_linhas) not between 1 and 500 then raise exception 'Lote inválido.' using errcode='22023'; end if;
 for r in select value from jsonb_array_elements(p_linhas) loop
  if jsonb_typeof(r) is distinct from 'object' then raise exception 'Linha inválida.' using errcode='22023'; end if;
  if jsonb_typeof(r->'empresa') is distinct from 'string' or r->>'empresa' is distinct from p_empresa
  then raise exception 'Linha fora do escopo.' using errcode='42501'; end if;
 end loop;
 select jsonb_build_object('tipo',p_tipo,'arquivo',p_arquivo,'linhas',jsonb_agg(value order by value)) into v_pedido from jsonb_array_elements(p_linhas);
 v_assinatura:='e6:'||md5(jsonb_build_array(p_empresa,p_garagem_id,p_tipo,v_pedido->'linhas')::text);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,66));
 select * into v_anterior from frota_acesso.importacoes_gravacoes where lote_id=p_id;
 if found then
  if v_anterior.autor=auth.uid() and v_anterior.empresa=p_empresa and v_anterior.garagem_id=p_garagem_id
  and v_anterior.pedido=v_pedido and v_anterior.revertido_em is null then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 if exists(select from public.frota_importacoes where id=p_id) then raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 select nome_legado into v_garagem from frota_acesso.garagens_transferencia where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 if p_tipo='pneus' then
  perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
  where m.empresa=p_empresa and m.garagem_id=p_garagem_id and l.nome='Estoque'
  and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
  if not found then raise exception 'Estoque não confirmado.' using errcode='42501'; end if;
 end if;
 if p_tipo='carros' then perform pg_advisory_xact_lock(hashtextextended('etapa6-importacao-prefixo',66)); end if;
 insert into public.frota_importacoes(id,tipo,arquivo,quantidade,assinatura,criado_por)
 values(p_id,p_tipo,p_arquivo,jsonb_array_length(p_linhas),v_assinatura,auth.uid());
 insert into frota_acesso.importacoes_escopo values(p_id,p_tipo,p_empresa,p_garagem_id);
 insert into frota_acesso.importacoes_gravacoes(lote_id,empresa,garagem_id,autor,pedido) values(p_id,p_empresa,p_garagem_id,auth.uid(),v_pedido);
 for r in select value from jsonb_array_elements(v_pedido->'linhas') loop
  v_fogo:=r->>'fogo'; v_prefixo:=r->>'prefixo'; v_pos:=r->>'posicao';
  if p_tipo='pneus' then
   if (r-array['empresa','fogo','dot','marca','medida','vida'])<>'{}'::jsonb
   or jsonb_typeof(r->'fogo') is distinct from 'string' or nullif(btrim(v_fogo),'') is null or v_fogo<>btrim(v_fogo) or length(v_fogo)>100
   or (r?'dot' and jsonb_typeof(r->'dot') is distinct from 'string') then raise exception 'Cadastro de pneu inválido.' using errcode='22023'; end if;
   if exists(select from public.pneus p where p."Emp"=p_empresa and p."Nr Pneu"=v_fogo)
   or exists(select from public.itens_coleta i where i.numero_fogo=v_fogo and (i.empresa_pneu is null or i.empresa_pneu=p_empresa))
   or exists(select from public.frota_registros f where f.numero_fogo=v_fogo and (f.empresa is null or f.empresa=p_empresa))
   or exists(select from frota_acesso.importacoes_linhas i where i.tipo='pneus' and i.alvo=p_empresa||'-'||v_fogo)
   then raise exception 'Identidade indisponível.' using errcode='22023'; end if;
   v_alvo:=p_empresa||'-'||v_fogo;
   insert into public.pneus as p(uid,"Emp","Nr Pneu",dot,marca,medida,vida,posicao,garagem)
   values(v_alvo,p_empresa,v_fogo,coalesce(nullif(btrim(r->>'dot'),''),'0000'),nullif(btrim(r->>'marca'),''),nullif(btrim(r->>'medida'),''),nullif(btrim(r->>'vida'),''),'ESTOQUE',v_garagem)
   returning to_jsonb(p) into v_snapshot;
   if v_snapshot->>'posicao' is distinct from 'ESTOQUE' or v_snapshot->>'garagem' is distinct from v_garagem
   or v_snapshot->>'uid' is distinct from v_alvo or v_snapshot->>'Nr Pneu' is distinct from v_fogo then raise exception 'Cadastro inesperado.' using errcode='22023'; end if;
   insert into frota_acesso.pneus_escopo values(v_alvo,p_empresa,p_garagem_id);
  elsif p_tipo='carros' then
   if (r-array['empresa','prefixo','tipo','ano'])<>'{}'::jsonb
   or jsonb_typeof(r->'prefixo') is distinct from 'string' or nullif(btrim(v_prefixo),'') is null or v_prefixo<>btrim(v_prefixo) or length(v_prefixo)>100
   or exists(select from public.carros c where c.numero_carro=v_prefixo)
   or exists(select from public.frota_registros f where f.carro=v_prefixo)
   or exists(select from frota_acesso.importacoes_linhas i where i.tipo='carros' and i.snapshot->>'numero_carro'=v_prefixo)
   then raise exception 'Prefixo indisponível ou inválido.' using errcode='22023'; end if;
   v_carro:=gen_random_uuid(); v_alvo:=v_carro::text;
   insert into public.carros as c(id,numero_carro,garagem_nome,tipo,ano,status)
   values(v_carro,v_prefixo,v_garagem,nullif(btrim(r->>'tipo'),''),nullif(r->>'ano','')::integer,'ATIVO') returning to_jsonb(c) into v_snapshot;
   if v_snapshot->>'numero_carro' is distinct from v_prefixo or v_snapshot->>'garagem_nome' is distinct from v_garagem
   or v_snapshot->>'id' is distinct from v_alvo then raise exception 'Cadastro inesperado.' using errcode='22023'; end if;
   insert into frota_acesso.carros_escopo values(v_carro,p_empresa,p_garagem_id);
  elsif p_tipo in ('sulco','calibragem') then
   if (r-array['empresa','fogo','prefixo','posicao','data','mm','km','antes','depois'])<>'{}'::jsonb
   or jsonb_typeof(r->'fogo') is distinct from 'string' or jsonb_typeof(r->'prefixo') is distinct from 'string'
   or (r->>'data')::date is distinct from v_dia
   or (p_tipo='sulco' and (r?'antes' or r?'depois'))
   or (p_tipo='calibragem' and (r?'mm' or r?'km'))
   then raise exception 'Medição inválida.' using errcode='22023'; end if;
   select p.uid,c.id into v_pneu,v_carro from public.pneus p join frota_acesso.pneus_escopo pm on pm.pneu_uid=p.uid
   join public.pneu_montagens m on m.pneu_uid=p.uid join public.carros c on c.id=m.carro_id join frota_acesso.carros_escopo cm on cm.carro_id=c.id
   where pm.empresa=p_empresa and pm.garagem_id=p_garagem_id and cm.empresa=p_empresa and cm.garagem_id=p_garagem_id
   and p."Nr Pneu"=v_fogo and c.numero_carro=v_prefixo and m.posicao=v_pos for update of p for share of pm,cm,c;
   if not found then raise exception 'Montagem não autorizada.' using errcode='42501'; end if;
   v_dados:=case when p_tipo='sulco' then jsonb_strip_nulls(jsonb_build_object('mm',(r->>'mm')::numeric,'km',nullif(r->>'km','')::numeric))
    else jsonb_build_object('antes',(r->>'antes')::numeric,'depois',(r->>'depois')::numeric) end;
   if exists(select from public.pneu_eventos e where e.tipo=p_tipo and e.pneu_uid=v_pneu and e.carro_id=v_carro and e.posicao=v_pos
   and (e.ocorrido_em at time zone 'America/Sao_Paulo')::date=v_dia and e.dados @> v_dados
   and (p_tipo<>'sulco' or (e.dados->>'km')::numeric is not distinct from (v_dados->>'km')::numeric))
   then raise exception 'Medição repetida.' using errcode='22023'; end if;
   v_evento:=frota_acesso.registrar_operacao_escopo(p_empresa,p_garagem_id,v_fogo,p_tipo,v_carro,v_pos,v_dados,'Importação '||p_id::text);
   v_alvo:=v_evento::text; select to_jsonb(e) into v_snapshot from public.pneu_eventos e where e.id=v_evento;
  else
   if (r-array['empresa','numero','serie','emissao','vencimento','fornecedor','categoria','descricao','quantidade','unitario','total','condicao'])<>'{}'::jsonb
   then raise exception 'Nota inválida.' using errcode='22023'; end if;
   select f.id into v_forn from public.fin_fornecedores f join frota_acesso.fornecedores_fin_escopo m on m.fornecedor_id=f.id
   where m.empresa=p_empresa and m.garagem_id=p_garagem_id and lower(btrim(f.nome))=lower(btrim(r->>'fornecedor'));
   select c.id into v_cat from public.fin_categorias c join frota_acesso.categorias_fin_escopo m on m.categoria_id=c.id
   where m.empresa=p_empresa and m.garagem_id=p_garagem_id and lower(btrim(c.nome))=lower(btrim(r->>'categoria'));
   if v_forn is null or v_cat is null then raise exception 'Catálogo não autorizado.' using errcode='42501'; end if;
   v_evento:=frota_acesso.registrar_nota_escopo(gen_random_uuid(),p_empresa,p_garagem_id,
   jsonb_build_object('numero',r->>'numero','serie',r->>'serie','emissao',r->>'emissao','fornecedor_id',v_forn,'condicao',r->>'condicao','total',(r->>'total')::numeric,'observacao','Importação '||p_id::text),
   jsonb_build_array(jsonb_build_object('categoria_id',v_cat,'descricao',r->>'descricao','quantidade',(r->>'quantidade')::numeric,'unitario',(r->>'unitario')::numeric)),
   jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',r->>'vencimento','valor',(r->>'total')::numeric)));
   v_alvo:=v_evento::text; select to_jsonb(n) into v_snapshot from public.fin_notas n where n.id=v_evento;
  end if;
  insert into frota_acesso.importacoes_linhas(lote_id,alvo,tipo,snapshot) values(p_id,v_alvo,p_tipo,v_snapshot);
 end loop;
 return p_id;
exception when unique_violation then raise exception 'Lote ou registro duplicado.' using errcode='22023';
end $$;

-- Reversão limitada a cadastros novos sem dependências, apenas nesta fixture.
create function frota_acesso.reverter_importacao(p_id uuid,p_empresa text,p_garagem_id integer,p_motivo text)
returns uuid language plpgsql security definer set search_path='' as $$
declare b frota_acesso.importacoes_gravacoes%rowtype; l frota_acesso.importacoes_linhas%rowtype;
 v_tipo text; v_snapshot jsonb; v_fogo text;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='supervisor'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select * into b from frota_acesso.importacoes_gravacoes g where g.lote_id=p_id and g.empresa=p_empresa and g.garagem_id=p_garagem_id for update;
 if not found or b.autor=auth.uid() then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500 then raise exception 'Motivo obrigatório.' using errcode='22023'; end if;
 if b.revertido_em is not null then
  if b.revertido_por=auth.uid() and b.motivo_reversao=btrim(p_motivo) then return p_id; end if;
  raise exception 'Lote já revertido.' using errcode='22023'; end if;
 select i.tipo into v_tipo from public.frota_importacoes i where i.id=p_id;
 if v_tipo not in ('pneus','carros') then raise exception 'Tipo exige correção auditada, não exclusão.' using errcode='22023'; end if;
 -- Uma conferência posterior pode ter contado o cadastro, mesmo sem alteração dele.
 -- Bloqueio conservador de qualquer conferência no par, sem tentar inferir datas legadas.
 if exists(select from frota_acesso.conferencias_escopo m where m.empresa=p_empresa and m.garagem_id=p_garagem_id)
 then raise exception 'Existem conferências no escopo; revisão necessária.' using errcode='22023'; end if;
 for l in select * from frota_acesso.importacoes_linhas i where i.lote_id=p_id order by i.alvo loop
  if l.tocado or l.tipo<>v_tipo then raise exception 'Cadastro utilizado ou alterado.' using errcode='22023'; end if;
  if v_tipo='pneus' then
   select to_jsonb(p) into v_snapshot from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid
   where p.uid=l.alvo and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of p,m;
   if not found or v_snapshot is distinct from l.snapshot then raise exception 'Cadastro desatualizado.' using errcode='22023'; end if;
   v_fogo:=l.snapshot->>'Nr Pneu';
   if exists(select from public.itens_coleta i where i.pneu_uid=l.alvo or (i.numero_fogo=v_fogo and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))
   or exists(select from public.frota_registros f where f.numero_fogo=v_fogo and (f.empresa is null or f.empresa=p_empresa))
   then raise exception 'Cadastro utilizado.' using errcode='22023'; end if;
   delete from frota_acesso.pneus_escopo where pneu_uid=l.alvo;
   delete from public.pneus where uid=l.alvo;
  else
   select to_jsonb(c) into v_snapshot from public.carros c join frota_acesso.carros_escopo m on m.carro_id=c.id
   where c.id=l.alvo::uuid and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of c,m;
   if not found or v_snapshot is distinct from l.snapshot
   or exists(select from public.calibragem c where c.id_carro=l.alvo::uuid)
   or exists(select from public.frota_registros f where f.carro=l.snapshot->>'numero_carro')
   then raise exception 'Cadastro utilizado ou desatualizado.' using errcode='22023'; end if;
   delete from frota_acesso.carros_escopo where carro_id=l.alvo::uuid;
   delete from public.carros where id=l.alvo::uuid;
  end if;
 end loop;
 update frota_acesso.importacoes_gravacoes set revertido_em=clock_timestamp(),revertido_por=auth.uid(),motivo_reversao=btrim(p_motivo) where lote_id=p_id;
 return p_id;
exception when foreign_key_violation then raise exception 'Cadastro possui dependências.' using errcode='22023';
end $$;
revoke all on function frota_acesso.importar_escopo(uuid,text,integer,text,text,jsonb),frota_acesso.reverter_importacao(uuid,text,integer,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.importar_escopo(uuid,text,integer,text,text,jsonb),frota_acesso.reverter_importacao(uuid,text,integer,text) to authenticated;
create function public.importar_lote_frota_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_tipo text,p_arquivo text,p_linhas jsonb)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.importar_escopo(p_id,p_empresa,p_garagem_id,p_tipo,p_arquivo,p_linhas)
$$;
create function public.reverter_lote_frota_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_motivo text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.reverter_importacao(p_id,p_empresa,p_garagem_id,p_motivo)
$$;
revoke all on function public.importar_lote_frota_escopo(uuid,text,integer,text,text,jsonb),public.reverter_lote_frota_escopo(uuid,text,integer,text) from public,anon,authenticated,service_role;
grant execute on function public.importar_lote_frota_escopo(uuid,text,integer,text,text,jsonb),public.reverter_lote_frota_escopo(uuid,text,integer,text) to authenticated;
