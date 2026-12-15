-- Proposta 29. Cadastro individual e edição descritiva, somente CI descartável.
-- Cadastro novo reaproveita a importação transacional de uma linha.
create table frota_acesso.cadastros_edicoes (
 id uuid primary key, empresa text not null, garagem_id integer not null,
 tipo text not null check(tipo in ('pneus','carros')), alvo text not null,
 autor uuid not null, ocorrido_em timestamptz not null default clock_timestamp(),
 revisao text not null, pedido jsonb not null, motivo text not null,
 antes jsonb not null, depois jsonb not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table frota_acesso.cadastros_edicoes enable row level security;
revoke all on frota_acesso.cadastros_edicoes from public,anon,authenticated,service_role;
create index etapa6_cadastro_audit on frota_acesso.cadastros_edicoes(empresa,garagem_id,ocorrido_em desc,id);
create function public.listar_cadastros_pneus_escopo(p_empresa text,p_garagem_id integer,p_busca text default '',p_limite integer default 20,p_offset integer default 0)
returns table(id text,empresa text,garagem_id integer,fogo text,marca text,dot text,medida text,vida text,posicao text,status text,revisao text)
language sql stable security invoker set search_path='' as $p$
 select p.uid,m.empresa,m.garagem_id,p."Nr Pneu",p.marca,p.dot,p.medida,p.vida,p.posicao,p.status_pneu,
 md5(to_jsonb(p)::text||p.xmin::text)
 from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and (coalesce(p_busca,'')='' or p."Nr Pneu"=p_busca)
 order by p."Nr Pneu",p.uid limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$p$;
create function public.listar_cadastros_carros_escopo(p_empresa text,p_garagem_id integer,p_busca text default '',p_limite integer default 20,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,prefixo text,tipo text,ano integer,status text,revisao text)
language sql stable security invoker set search_path='' as $c$
 select c.id,m.empresa,m.garagem_id,c.numero_carro::text,c.tipo::text,c.ano::integer,c.status::text,md5(to_jsonb(c)::text||c.xmin::text)
 from public.carros c join frota_acesso.carros_escopo m on m.carro_id=c.id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and (coalesce(p_busca,'')='' or c.numero_carro=p_busca)
 order by c.numero_carro nulls last,c.id limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$c$;
create function frota_acesso.editar_cadastro(p_id uuid,p_empresa text,p_garagem_id integer,p_tipo text,p_alvo text,p_revisao text,p_dados jsonb,p_motivo text)
returns uuid language plpgsql security definer set search_path='' as $edit$
declare a frota_acesso.cadastros_edicoes%rowtype; v_antes jsonb; v_depois jsonb; v_revisao text; v_novo jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_tipo is null or p_tipo not in ('pneus','carros') or nullif(btrim(p_alvo),'') is null
 or p_revisao is null or p_revisao!~'^[a-f0-9]{32}$' or jsonb_typeof(p_dados) is distinct from 'object'
 or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500 then raise exception 'Edição inválida.' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,70));
 select * into a from frota_acesso.cadastros_edicoes where id=p_id;
 if found then
  if a.autor=auth.uid() and a.empresa=p_empresa and a.garagem_id=p_garagem_id and a.tipo=p_tipo and a.alvo=p_alvo
  and a.revisao=p_revisao and a.pedido=p_dados and a.motivo=btrim(p_motivo) then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501';
 end if;
 if p_tipo='pneus' then
  if (p_dados-array['marca','dot'])<>'{}'::jsonb or jsonb_typeof(p_dados->'marca') is distinct from 'string'
  or jsonb_typeof(p_dados->'dot') is distinct from 'string' or length(btrim(p_dados->>'marca'))>100
  or (p_dados->>'dot')!~'^[0-9]{4}$' then raise exception 'Campos de pneu inválidos.' using errcode='22023'; end if;
  select to_jsonb(p),md5(to_jsonb(p)::text||p.xmin::text) into v_antes,v_revisao
  from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
  where p.uid=p_alvo and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of p for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if v_revisao<>p_revisao then raise exception 'Cadastro desatualizado.' using errcode='22023'; end if;
  if upper(btrim(coalesce(v_antes->>'status_pneu',''))) in ('SUCATA','NA REFORMADORA')
   or exists(select from public.pneu_sucatas s where s.pneu_uid=p_alvo and s.estado not in ('rejeitado','cancelado'))
   or exists(select from frota_acesso.ajustes_estoque s where s.pneu_uid=p_alvo and s.estado='pendente')
   or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA' and (i.pneu_uid=p_alvo or (i.pneu_uid is null and i.numero_fogo=v_antes->>'Nr Pneu' and (i.empresa_pneu is null or i.empresa_pneu=p_empresa))))
  then raise exception 'Pneu em fluxo protegido.' using errcode='22023'; end if;
  v_novo:=jsonb_build_object('marca',nullif(btrim(p_dados->>'marca'),''),'dot',p_dados->>'dot');
  update public.pneus p set marca=nullif(btrim(p_dados->>'marca'),''),dot=p_dados->>'dot' where p.uid=p_alvo returning to_jsonb(p) into v_depois;
 else
  if (p_dados-array['tipo','ano'])<>'{}'::jsonb or jsonb_typeof(p_dados->'tipo') is distinct from 'string'
  or length(btrim(p_dados->>'tipo'))>100 or not (p_dados?'ano')
  or jsonb_typeof(p_dados->'ano') not in ('null','number')
  or (p_dados->>'ano' is not null and ((p_dados->>'ano')!~'^[0-9]{4}$' or (p_dados->>'ano')::integer not between 1900 and 2100))
  then raise exception 'Campos de veículo inválidos.' using errcode='22023'; end if;
  select to_jsonb(c),md5(to_jsonb(c)::text||c.xmin::text) into v_antes,v_revisao
  from public.carros c join frota_acesso.carros_escopo m on m.carro_id=c.id
  where c.id::text=p_alvo and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of c for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if v_revisao<>p_revisao then raise exception 'Cadastro desatualizado.' using errcode='22023'; end if;
  v_novo:=jsonb_build_object('tipo',nullif(btrim(p_dados->>'tipo'),''),'ano',p_dados->'ano');
  update public.carros c set tipo=nullif(btrim(p_dados->>'tipo'),''),ano=(p_dados->>'ano')::integer where c.id::text=p_alvo returning to_jsonb(c) into v_depois;
 end if;
 if v_depois is distinct from (v_antes||v_novo) then raise exception 'Alteração inesperada.' using errcode='22023'; end if;
 if v_antes=v_depois then raise exception 'Nenhuma alteração.' using errcode='22023'; end if;
 insert into frota_acesso.cadastros_edicoes(id,empresa,garagem_id,tipo,alvo,autor,revisao,pedido,motivo,antes,depois)
 values(p_id,p_empresa,p_garagem_id,p_tipo,p_alvo,auth.uid(),p_revisao,p_dados,btrim(p_motivo),v_antes,v_depois);
 return p_id;
end $edit$;
create function public.editar_cadastro_frota_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_tipo text,p_alvo text,p_revisao text,p_dados jsonb,p_motivo text)
returns uuid language sql security invoker set search_path='' as $w$
 select frota_acesso.editar_cadastro(p_id,p_empresa,p_garagem_id,p_tipo,p_alvo,p_revisao,p_dados,p_motivo)
$w$;
revoke all on function public.listar_cadastros_pneus_escopo(text,integer,text,integer,integer),public.listar_cadastros_carros_escopo(text,integer,text,integer,integer),frota_acesso.editar_cadastro(uuid,text,integer,text,text,text,jsonb,text),public.editar_cadastro_frota_escopo(uuid,text,integer,text,text,text,jsonb,text) from public,anon,authenticated,service_role;
grant execute on function public.listar_cadastros_pneus_escopo(text,integer,text,integer,integer),public.listar_cadastros_carros_escopo(text,integer,text,integer,integer),frota_acesso.editar_cadastro(uuid,text,integer,text,text,text,jsonb,text),public.editar_cadastro_frota_escopo(uuid,text,integer,text,text,text,jsonb,text) to authenticated;

create or replace function frota_acesso.consultar_auditoria(p_empresa text,p_garagem_id integer,p_modulo text,p_inicio timestamptz,p_fim timestamptz,p_limite integer,p_offset integer)
returns table(chave text,modulo text,acao text,empresa text,garagem_id integer,ocorrido_em timestamptz,responsavel uuid,origem_responsavel text)
language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(
 select from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid()
 and v.ativo and v.perfil='administrador'
 ) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_modulo is not null and p_modulo not in ('operacao','estoque','transferencia','reformadora','sucata','financeiro','importacao','acesso','provisionamento')
 or (p_inicio is not null and p_fim is not null and p_inicio>=p_fim)
 then raise exception 'Filtro inválido.' using errcode='22023'; end if;
 return query
 with eventos(k,m,a,emp,g,t,u,o) as (
 select 'operacao:'||e.id::text,'operacao',e.tipo,s.empresa,s.garagem_id,e.ocorrido_em,e.responsavel,'usuario'
 from public.pneu_eventos e join frota_acesso.eventos_escopo s on s.evento_id=e.id and s.empresa=e.empresa
 where s.empresa=p_empresa and s.garagem_id=p_garagem_id
 union all
 select 'correcao:'||r.id::text||':solicitacao','operacao','correcao_solicitada',r.empresa,r.garagem_id,r.solicitado_em,r.solicitante,'usuario'
 from frota_acesso.correcoes_medicao r where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 union all
 select 'correcao:'||r.id::text||':decisao','operacao','correcao_'||r.estado,r.empresa,r.garagem_id,r.decidido_em,r.decisor,'usuario'
 from frota_acesso.correcoes_medicao r where r.empresa=p_empresa and r.garagem_id=p_garagem_id and r.estado<>'pendente'
 union all
 select 'cadastro:'||a.id::text,'operacao','cadastro_editado',a.empresa,a.garagem_id,a.ocorrido_em,a.autor,'usuario'
 from frota_acesso.cadastros_edicoes a where a.empresa=p_empresa and a.garagem_id=p_garagem_id
 union all
 select 'conferencia:'||c.id::text,'estoque','conferencia',s.empresa,s.garagem_id,c.criado_em,c.responsavel,'usuario'
 from public.estoque_conferencias c join frota_acesso.conferencias_escopo s on s.conferencia_id=c.id
 where s.empresa=p_empresa and s.garagem_id=p_garagem_id
 union all
 select 'ajuste:'||j.id::text||':solicitacao','estoque','ajuste_solicitado',j.empresa,j.garagem_id,j.solicitado_em,j.solicitante,'usuario'
 from frota_acesso.ajustes_estoque j where j.empresa=p_empresa and j.garagem_id=p_garagem_id
 union all
 select 'ajuste:'||j.id::text||':decisao','estoque','ajuste_'||j.estado,j.empresa,j.garagem_id,j.decidido_em,j.decisor,'usuario'
 from frota_acesso.ajustes_estoque j where j.empresa=p_empresa and j.garagem_id=p_garagem_id and j.estado in ('aprovado','rejeitado')
 union all
 select 'transferencia:'||t.transferencia_id::text||':'||t.lado,'transferencia',t.lado,t.empresa,t.garagem_id,t.ocorrido_em,x.responsavel,'usuario'
 from frota_acesso.transferencias_eventos t join frota_acesso.transferencias x on x.id=t.transferencia_id and x.empresa=t.empresa
 where t.empresa=p_empresa and t.garagem_id=p_garagem_id
 and ((t.lado='saida' and x.origem=t.garagem_id) or (t.lado='entrada' and x.destino=t.garagem_id))
 union all
 select 'reformadora:'||c.id::text,'reformadora',c.acao,c.empresa,c.garagem_id,c.ocorrido_em,c.responsavel,'usuario'
 from frota_acesso.coletas_gravacoes c where c.empresa=p_empresa and c.garagem_id=p_garagem_id
 union all
 select 'sucata:'||s.id::text,'sucata',s.acao,s.empresa,s.garagem_id,s.ocorrido_em,s.responsavel,'usuario'
 from frota_acesso.sucatas_gravacoes s where s.empresa=p_empresa and s.garagem_id=p_garagem_id
 union all
 select 'financeiro:'||f.id::text,'financeiro',f.acao,f.empresa,f.garagem_id,f.ocorrido_em,f.responsavel,'usuario'
 from frota_acesso.financeiro_gravacoes f where f.empresa=p_empresa and f.garagem_id=p_garagem_id
 union all
 select 'estorno:'||r.id::text||':solicitacao','financeiro','estorno_solicitado',r.empresa,r.garagem_id,r.solicitado_em,r.solicitante,'usuario'
 from frota_acesso.estornos_financeiros r where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 union all
 select 'estorno:'||r.id::text||':decisao','financeiro','estorno_'||r.estado,r.empresa,r.garagem_id,r.decidido_em,r.decisor,'usuario'
 from frota_acesso.estornos_financeiros r where r.empresa=p_empresa and r.garagem_id=p_garagem_id and r.estado<>'pendente'
 union all
 select 'importacao:'||g.lote_id::text||':registro','importacao','registro',g.empresa,g.garagem_id,i.criado_em,g.autor,'usuario'
 from frota_acesso.importacoes_gravacoes g join public.frota_importacoes i on i.id=g.lote_id
 where g.empresa=p_empresa and g.garagem_id=p_garagem_id
 union all
 select 'importacao:'||g.lote_id::text||':reversao','importacao','reversao',g.empresa,g.garagem_id,g.revertido_em,g.revertido_por,'usuario'
 from frota_acesso.importacoes_gravacoes g where g.empresa=p_empresa and g.garagem_id=p_garagem_id and g.revertido_em is not null
 union all
 select 'acesso:'||a.id::text,'acesso',case when a.antes is null then 'atribuicao' when a.depois->>'ativo'='false' then 'revogacao' else 'alteracao' end,a.empresa,a.garagem_id,a.ocorrido_em,a.autor,'usuario'
 from frota_acesso.acessos_gravacoes a where a.empresa=p_empresa and a.garagem_id=p_garagem_id
 union all
 select 'provisionamento:'||p.id::text,'provisionamento',p.pedido->>'acao',p.empresa,p.garagem_id,p.ocorrido_em,null::uuid,'backend'
 from frota_acesso.provisionamento_gravacoes p where p.empresa=p_empresa and p.garagem_id=p_garagem_id
 )
 select z.k,z.m,z.a,z.emp,z.g,z.t,z.u,z.o from eventos z
 where (p_modulo is null or z.m=p_modulo)
 and (p_inicio is null or z.t>=p_inicio) and (p_fim is null or z.t<p_fim)
 order by z.t desc,z.k
 limit greatest(1,least(coalesce(p_limite,100),500)) offset greatest(0,coalesce(p_offset,0));
end $$;
