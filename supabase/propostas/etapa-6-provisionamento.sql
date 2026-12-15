-- Ensaio exclusivo em PostgreSQL descartável. NÃO aplicar em produção.
-- Papel de backend dedicado, não concedido a papéis do navegador ou Data API.
create role frota_provisionador nologin noinherit nocreatedb nocreaterole nosuperuser noreplication nobypassrls;
grant usage on schema frota_acesso to frota_provisionador;
alter table frota_acesso.usuarios_habilitados add column revisao bigint not null default 1 check(revisao>0);

create table frota_acesso.provisionamento_gravacoes (
 id uuid primary key, empresa text not null, garagem_id integer not null, alvo uuid not null,
 executor_bd text not null, referencia text not null, ocorrido_em timestamptz not null default clock_timestamp(),
 pedido jsonb not null, antes jsonb not null, depois jsonb not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table frota_acesso.provisionamento_gravacoes enable row level security;
revoke all on frota_acesso.provisionamento_gravacoes from public,anon,authenticated,service_role,frota_provisionador;

-- Entrada somente para conexão SQL administrativa confiável. A referência
-- é um identificador de chamado verificado externamente, não identidade JWT.
create function frota_acesso.provisionar_usuario(p_id uuid,p_empresa text,p_garagem_id integer,p_usuario uuid,p_acao text,p_rev_habilitacao bigint,p_rev_vinculo bigint,p_referencia text,p_motivo text)
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 h frota_acesso.usuarios_habilitados%rowtype; v frota_acesso.vinculos%rowtype;
 a frota_acesso.provisionamento_gravacoes%rowtype;
 v_pedido jsonb; v_antes jsonb; v_depois jsonb;
begin
 if p_id is null or p_usuario is null or p_acao is null or p_acao not in ('habilitar','desabilitar','administrador')
 or p_rev_habilitacao is null or p_rev_habilitacao<0 or p_rev_vinculo is null or p_rev_vinculo<0
 or nullif(btrim(p_referencia),'') is null or length(btrim(p_referencia))>120
 or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500
 then raise exception 'Dados de provisionamento inválidos.' using errcode='22023'; end if;
 perform 1 from frota_acesso.escopos e where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo for update;
 if not found then raise exception 'Escopo não confirmado.' using errcode='42501'; end if;
 v_pedido:=jsonb_build_object('usuario',p_usuario,'acao',p_acao,'rev_habilitacao',p_rev_habilitacao,'rev_vinculo',p_rev_vinculo,'referencia',btrim(p_referencia),'motivo',btrim(p_motivo));
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,68));
 select * into a from frota_acesso.provisionamento_gravacoes where id=p_id;
 if found then
  if a.executor_bd=session_user::text and a.empresa=p_empresa and a.garagem_id=p_garagem_id
  and a.alvo=p_usuario and a.pedido=v_pedido then return a.depois; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 perform 1 from auth.users u where u.id=p_usuario for key share;
 if not found then raise exception 'Conta não confirmada.' using errcode='42501'; end if;
 select * into v from frota_acesso.vinculos x where x.usuario=p_usuario and x.empresa=p_empresa and x.garagem_id=p_garagem_id for update;
 select * into h from frota_acesso.usuarios_habilitados x where x.usuario=p_usuario and x.empresa=p_empresa and x.garagem_id=p_garagem_id for update;
 if coalesce(h.revisao,0)<>p_rev_habilitacao or coalesce(v.revisao,0)<>p_rev_vinculo
 then raise exception 'Revisão desatualizada.' using errcode='22023'; end if;
 v_antes:=jsonb_build_object('habilitacao',case when h.usuario is not null then to_jsonb(h) end,'vinculo',case when v.usuario is not null then to_jsonb(v) end);
 if p_acao='desabilitar' then
  if v.ativo and v.perfil='administrador' and not exists(
   select from frota_acesso.vinculos x where x.empresa=p_empresa and x.garagem_id=p_garagem_id
   and x.usuario<>p_usuario and x.ativo and x.perfil='administrador'
  ) then raise exception 'Último administrador ativo.' using errcode='22023'; end if;
  if not coalesce(h.ativo,false) and not coalesce(v.ativo,false)
  then raise exception 'Nenhuma alteração.' using errcode='22023'; end if;
  if h.usuario is not null and h.ativo then
   update frota_acesso.usuarios_habilitados set ativo=false,revisao=revisao+1
   where usuario=p_usuario and empresa=p_empresa and garagem_id=p_garagem_id returning * into h;
  end if;
  if v.usuario is not null and v.ativo then
   update frota_acesso.vinculos set ativo=false,revisao=revisao+1
   where usuario=p_usuario and empresa=p_empresa and garagem_id=p_garagem_id returning * into v;
  end if;
 else
  if p_acao='habilitar' and coalesce(h.ativo,false) then raise exception 'Nenhuma alteração.' using errcode='22023'; end if;
  if p_acao='administrador' and coalesce(h.ativo,false) and coalesce(v.ativo,false) and v.perfil='administrador'
  then raise exception 'Nenhuma alteração.' using errcode='22023'; end if;
  if not coalesce(h.ativo,false) then
   insert into frota_acesso.usuarios_habilitados as x(usuario,empresa,garagem_id,ativo)
   values(p_usuario,p_empresa,p_garagem_id,true)
   on conflict(usuario,empresa,garagem_id) do update set ativo=true,revisao=x.revisao+1 returning * into h;
  end if;
  -- Habilitação simples NUNCA reativa um vínculo nem concede acesso.
  if p_acao='administrador' and (not coalesce(v.ativo,false) or v.perfil is distinct from 'administrador') then
   insert into frota_acesso.vinculos as x(usuario,empresa,garagem_id,perfil,ativo)
   values(p_usuario,p_empresa,p_garagem_id,'administrador',true)
   on conflict(usuario,empresa,garagem_id) do update set perfil='administrador',ativo=true,revisao=x.revisao+1 returning * into v;
  end if;
 end if;
 v_depois:=jsonb_build_object('habilitacao',case when h.usuario is not null then to_jsonb(h) end,'vinculo',case when v.usuario is not null then to_jsonb(v) end);
 insert into frota_acesso.provisionamento_gravacoes(id,empresa,garagem_id,alvo,executor_bd,referencia,pedido,antes,depois)
 values(p_id,p_empresa,p_garagem_id,p_usuario,session_user::text,btrim(p_referencia),v_pedido,v_antes,v_depois);
 return v_depois;
end $$;
revoke all on function frota_acesso.provisionar_usuario(uuid,text,integer,uuid,text,bigint,bigint,text,text) from public,anon,authenticated,service_role,frota_provisionador;
grant execute on function frota_acesso.provisionar_usuario(uuid,text,integer,uuid,text,bigint,bigint,text,text) to frota_provisionador;
