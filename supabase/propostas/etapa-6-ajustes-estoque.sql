-- Candidato exclusivamente para CI descartável. NÃO aplicar em produção.
-- Correção individual de localização, dentro do mesmo par empresa/garagem.
create table frota_acesso.ajuste_locais (
 nome text not null, empresa text not null, garagem_id integer not null,
 primary key(nome,empresa,garagem_id),
 foreign key(nome,empresa,garagem_id) references frota_acesso.localizacoes_estoque_escopo(nome,empresa,garagem_id)
);
alter table frota_acesso.ajuste_locais enable row level security;
revoke all on frota_acesso.ajuste_locais from public,anon,authenticated,service_role;
alter table frota_acesso.conferencias_escopo add constraint etapa6_conferencia_par unique(conferencia_id,empresa,garagem_id);
create table frota_acesso.ajustes_estoque (
 id uuid primary key, empresa text not null, garagem_id integer not null,
 conferencia_id uuid not null, pneu_uid text not null,
 origem text not null, destino text not null check(origem<>destino),
 motivo text not null check(length(btrim(motivo)) between 1 and 500),
 antes jsonb not null, configuracao jsonb not null,
 solicitante uuid not null, solicitado_em timestamptz not null default clock_timestamp(),
 estado text not null default 'pendente' check(estado in ('pendente','aprovado','rejeitado')),
 decisor uuid, decidido_em timestamptz, justificativa_decisao text, depois jsonb,
 foreign key(conferencia_id,empresa,garagem_id) references frota_acesso.conferencias_escopo(conferencia_id,empresa,garagem_id),
 foreign key(pneu_uid,empresa) references public.pneus(uid,"Emp"),
 check((estado='pendente' and decisor is null and decidido_em is null and justificativa_decisao is null and depois is null)
 or (estado in ('aprovado','rejeitado') and decisor is not null and decisor<>solicitante and decidido_em is not null
 and justificativa_decisao is not null and length(btrim(justificativa_decisao)) between 1 and 500
 and ((estado='aprovado' and depois is not null) or (estado='rejeitado' and depois is null))))
);
create unique index etapa6_ajuste_pendente on frota_acesso.ajustes_estoque(pneu_uid) where estado='pendente';
create index etapa6_ajuste_par on frota_acesso.ajustes_estoque(empresa,garagem_id,estado);
alter table frota_acesso.ajustes_estoque enable row level security;
revoke all on frota_acesso.ajustes_estoque from public,anon,authenticated,service_role;
grant select on frota_acesso.ajustes_estoque to authenticated;
create policy etapa6_ajuste_leitura on frota_acesso.ajustes_estoque for select to authenticated using(
 frota_acesso.perfil_no_escopo(empresa,garagem_id)='supervisor'
 or (frota_acesso.perfil_no_escopo(empresa,garagem_id)='operador' and solicitante=auth.uid())
);

-- Auxiliar interno invoker, sem execução para clientes. Os núcleos chamadores
-- autorizam e bloqueiam o escopo antes de acessar dados privilegiados.
create function frota_acesso.contexto_ajuste(p_empresa text,p_garagem_id integer,p_conferencia uuid,p_uid text,p_origem text,p_destino text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare
 pneu public.pneus%rowtype; cf public.estoque_conferencias%rowtype;
 a public.estoque_localizacoes%rowtype; b public.estoque_localizacoes%rowtype;
 saldo jsonb; esperado jsonb; diferenca bigint;
begin
 select c.* into cf from public.estoque_conferencias c join frota_acesso.conferencias_escopo m on m.conferencia_id=c.id
 where c.id=p_conferencia and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of c,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where p.uid=p_uid and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of p for share of m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_origem is null or p_destino is null or p_origem=p_destino
  or upper(btrim(pneu.medida)) is distinct from upper(btrim(cf.medida))
  or exists(select from public.pneu_montagens where pneu_uid=p_uid)
  or exists(select from public.pneu_sucatas where pneu_uid=p_uid)
  or upper(btrim(coalesce(pneu.status_pneu,'')))='SUCATA'
  or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
    and (i.pneu_uid=p_uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))) then
  raise exception 'Pneu indisponível para ajuste.' using errcode='22023'; end if;
 select l.* into a from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where l.nome=p_origem and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of l,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select l.* into b from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where l.nome=p_destino and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of l,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if (a.campo='posicao' and upper(btrim(a.valor))<>'ESTOQUE')
  or (b.campo='posicao' and upper(btrim(b.valor))<>'ESTOQUE')
  or (a.campo=b.campo and upper(btrim(a.valor))=upper(btrim(b.valor)))
  or (a.campo='posicao' and (upper(btrim(pneu.posicao)) is distinct from upper(btrim(a.valor)) or pneu.localizacao is not null))
  or (a.campo='localizacao' and (upper(btrim(pneu.localizacao)) is distinct from upper(btrim(a.valor)) or pneu.posicao is not null)) then
  raise exception 'Localização original incompatível.' using errcode='22023'; end if;
 select jsonb_agg(jsonb_build_object('categoria',x.categoria,'sistema',x.sistema) order by x.categoria),
  sum(x.fisico::bigint-x.sistema::bigint)
 into esperado,diferenca from jsonb_to_recordset(cf.linhas) x(categoria text,sistema integer,fisico integer);
 if not coalesce((cf.localizacao=p_destino and diferenca>0) or (cf.localizacao=p_origem and diferenca<0),false) then
  raise exception 'A conferência não sustenta este ajuste.' using errcode='22023'; end if;
 select jsonb_agg(to_jsonb(e) order by e.categoria) into saldo
 from public.estimar_estoque_escopo(p_empresa,p_garagem_id,cf.localizacao,cf.medida) e;
 if saldo is null or saldo is distinct from esperado then raise exception 'Saldo alterado. Realize nova conferência.' using errcode='22023'; end if;
 return jsonb_build_object('antes',jsonb_build_object('posicao',pneu.posicao,'localizacao',pneu.localizacao,
 'medida',pneu.medida,'vida',pneu.vida,'status_pneu',pneu.status_pneu,'garagem',pneu.garagem),
 'configuracao',jsonb_build_object('origem',to_jsonb(a),'destino',to_jsonb(b)));
end $$;
revoke all on function frota_acesso.contexto_ajuste(text,integer,uuid,text,text,text) from public,anon,authenticated,service_role;

create function frota_acesso.solicitar_ajuste(p_id uuid,p_empresa text,p_garagem_id integer,p_conferencia uuid,p_fogo text,p_origem text,p_destino text,p_motivo text)
returns uuid language plpgsql security definer set search_path='' as $$
declare uid_pneu text; ctx jsonb; anterior frota_acesso.ajustes_estoque%rowtype;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_conferencia is null or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500 then
  raise exception 'Informe conferência e motivo.' using errcode='22023'; end if;
 select p.uid into uid_pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p."Nr Pneu"=p_fogo;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,61));
 select * into anterior from frota_acesso.ajustes_estoque where id=p_id;
 if found then
  if anterior.solicitante=auth.uid() and anterior.empresa=p_empresa and anterior.garagem_id=p_garagem_id
   and anterior.conferencia_id=p_conferencia and anterior.pneu_uid=uid_pneu and anterior.origem=p_origem
   and anterior.destino=p_destino and anterior.motivo=btrim(p_motivo) then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 ctx:=frota_acesso.contexto_ajuste(p_empresa,p_garagem_id,p_conferencia,uid_pneu,p_origem,p_destino);
 insert into frota_acesso.ajustes_estoque(id,empresa,garagem_id,conferencia_id,pneu_uid,origem,destino,motivo,antes,configuracao,solicitante)
 values(p_id,p_empresa,p_garagem_id,p_conferencia,uid_pneu,p_origem,p_destino,btrim(p_motivo),ctx->'antes',ctx->'configuracao',auth.uid());
 return p_id;
end $$;
create function frota_acesso.decidir_ajuste(p_id uuid,p_empresa text,p_garagem_id integer,p_aprovar boolean,p_justificativa text)
returns uuid language plpgsql security definer set search_path='' as $$
declare r frota_acesso.ajustes_estoque%rowtype; ctx jsonb; novo public.pneus%rowtype; depois_json jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='supervisor'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select * into r from frota_acesso.ajustes_estoque where id=p_id and empresa=p_empresa and garagem_id=p_garagem_id for update;
 if not found or r.solicitante=auth.uid() then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_aprovar is null or nullif(btrim(p_justificativa),'') is null or length(btrim(p_justificativa))>500 then
  raise exception 'Informe decisão e justificativa.' using errcode='22023'; end if;
 if r.estado<>'pendente' then
  if r.decisor=auth.uid() and r.estado=(case when p_aprovar then 'aprovado' else 'rejeitado' end)
   and r.justificativa_decisao=btrim(p_justificativa) then return p_id; end if;
  raise exception 'Solicitação já decidida.' using errcode='22023'; end if;
 if p_aprovar then
  ctx:=frota_acesso.contexto_ajuste(p_empresa,p_garagem_id,r.conferencia_id,r.pneu_uid,r.origem,r.destino);
  if ctx->'antes' is distinct from r.antes or ctx->'configuracao' is distinct from r.configuracao then
   raise exception 'Dados alterados. Abra nova solicitação.' using errcode='22023'; end if;
  update public.pneus set
   posicao=case when ctx#>>'{configuracao,destino,campo}'='posicao' then ctx#>>'{configuracao,destino,valor}' end,
   localizacao=case when ctx#>>'{configuracao,destino,campo}'='localizacao' then ctx#>>'{configuracao,destino,valor}' end
   where uid=r.pneu_uid returning * into novo;
  if not found then raise exception 'Pneu indisponível.' using errcode='22023'; end if;
  if novo.posicao is distinct from (case when ctx#>>'{configuracao,destino,campo}'='posicao' then ctx#>>'{configuracao,destino,valor}' end)
   or novo.localizacao is distinct from (case when ctx#>>'{configuracao,destino,campo}'='localizacao' then ctx#>>'{configuracao,destino,valor}' end) then
   raise exception 'Trigger alterou o destino.' using errcode='22023'; end if;
  depois_json:=jsonb_build_object('posicao',novo.posicao,'localizacao',novo.localizacao,'medida',novo.medida,
   'vida',novo.vida,'status_pneu',novo.status_pneu,'garagem',novo.garagem);
 end if;
 update frota_acesso.ajustes_estoque set estado=case when p_aprovar then 'aprovado' else 'rejeitado' end,
  decisor=auth.uid(),decidido_em=clock_timestamp(),justificativa_decisao=btrim(p_justificativa),depois=depois_json where id=r.id;
 return p_id;
end $$;
revoke all on function frota_acesso.solicitar_ajuste(uuid,text,integer,uuid,text,text,text,text),frota_acesso.decidir_ajuste(uuid,text,integer,boolean,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.solicitar_ajuste(uuid,text,integer,uuid,text,text,text,text),frota_acesso.decidir_ajuste(uuid,text,integer,boolean,text) to authenticated;
create function public.solicitar_ajuste_estoque_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_conferencia uuid,p_fogo text,p_origem text,p_destino text,p_motivo text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.solicitar_ajuste(p_id,p_empresa,p_garagem_id,p_conferencia,p_fogo,p_origem,p_destino,p_motivo)
$$;
create function public.decidir_ajuste_estoque_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_aprovar boolean,p_justificativa text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.decidir_ajuste(p_id,p_empresa,p_garagem_id,p_aprovar,p_justificativa)
$$;
create function public.listar_ajustes_estoque_escopo(p_empresa text,p_garagem_id integer)
returns setof frota_acesso.ajustes_estoque language sql stable security invoker set search_path='' as $$
 select a.* from frota_acesso.ajustes_estoque a where a.empresa=p_empresa and a.garagem_id=p_garagem_id order by a.solicitado_em desc,a.id
$$;
revoke all on function public.solicitar_ajuste_estoque_escopo(uuid,text,integer,uuid,text,text,text,text),public.decidir_ajuste_estoque_escopo(uuid,text,integer,boolean,text),
 public.listar_ajustes_estoque_escopo(text,integer) from public,anon,authenticated,service_role;
grant execute on function public.solicitar_ajuste_estoque_escopo(uuid,text,integer,uuid,text,text,text,text),public.decidir_ajuste_estoque_escopo(uuid,text,integer,boolean,text),
 public.listar_ajustes_estoque_escopo(text,integer) to authenticated;
