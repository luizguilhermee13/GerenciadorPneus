-- Candidato para CI descartável. NÃO aplicar em produção.
-- Administradores do aplicativo gerenciam vínculos não administrativos
-- de contas existentes e previamente habilitadas no par por backend confiável.
-- Não cria contas Auth, não altera senhas, tokens ou app_metadata.
alter table frota_acesso.vinculos add column revisao bigint not null default 1 check(revisao>0);
create table frota_acesso.usuarios_habilitados (
 usuario uuid not null references auth.users(id) on delete cascade,
 empresa text not null, garagem_id integer not null,
 ativo boolean not null default false,
 primary key(usuario,empresa,garagem_id),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table frota_acesso.usuarios_habilitados enable row level security;
revoke all on frota_acesso.usuarios_habilitados from public,anon,authenticated,service_role;

create table frota_acesso.acessos_gravacoes (
 id uuid primary key, empresa text not null, garagem_id integer not null,
 autor uuid not null, alvo uuid not null check(autor<>alvo),
 ocorrido_em timestamptz not null default clock_timestamp(),
 pedido jsonb not null, antes jsonb, depois jsonb not null,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table frota_acesso.acessos_gravacoes enable row level security;
revoke all on frota_acesso.acessos_gravacoes from public,anon,authenticated,service_role;

-- Consulta do administrador retorna somente identidades previamente habilitadas
-- ou vínculos existentes no seu par. Nenhum email ou dado de auth.users.
create function frota_acesso.listar_usuarios(p_empresa text,p_garagem_id integer,p_limite integer,p_offset integer)
returns table(usuario uuid,perfil text,ativo boolean,revisao bigint,habilitado boolean)
language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(
  select from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
  where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo
  and v.usuario=auth.uid() and v.ativo and v.perfil='administrador'
 ) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 return query
 select coalesce(h.usuario,v.usuario),v.perfil,coalesce(v.ativo,false),coalesce(v.revisao,0::bigint),coalesce(h.ativo,false)
 from (select x.usuario,x.ativo from frota_acesso.usuarios_habilitados x where x.empresa=p_empresa and x.garagem_id=p_garagem_id) h
 full join (select x.usuario,x.perfil,x.ativo,x.revisao from frota_acesso.vinculos x where x.empresa=p_empresa and x.garagem_id=p_garagem_id) v using(usuario)
 order by coalesce(h.usuario,v.usuario)
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0));
end $$;
create function frota_acesso.alterar_vinculo(p_id uuid,p_empresa text,p_garagem_id integer,p_usuario uuid,p_perfil text,p_ativo boolean,p_revisao bigint,p_motivo text)
returns bigint language plpgsql security definer set search_path='' as $$
declare
 v_atual frota_acesso.vinculos%rowtype; v_novo frota_acesso.vinculos%rowtype;
 v_anterior frota_acesso.acessos_gravacoes%rowtype;
 v_pedido jsonb; v_antes jsonb; v_existe boolean; v_habilitado boolean;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 -- Lock exclusivo do escopo serializa alterações com escritores anteriores.
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo
 and v.usuario=auth.uid() and v.ativo and v.perfil='administrador'
 for update of e for share of v;
 if not found or p_usuario=auth.uid() then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_usuario is null or p_ativo is null or p_revisao is null or p_revisao<0
 or p_perfil is null or p_perfil not in ('supervisor','operador','financeiro','consulta')
 or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500
 then raise exception 'Dados de vínculo inválidos.' using errcode='22023'; end if;
 v_pedido:=jsonb_build_object('usuario',p_usuario,'perfil',p_perfil,'ativo',p_ativo,'revisao',p_revisao,'motivo',btrim(p_motivo));
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,67));
 select * into v_anterior from frota_acesso.acessos_gravacoes where id=p_id;
 if found then
  if v_anterior.autor=auth.uid() and v_anterior.empresa=p_empresa and v_anterior.garagem_id=p_garagem_id
  and v_anterior.alvo=p_usuario and v_anterior.pedido=v_pedido then return (v_anterior.depois->>'revisao')::bigint; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 select * into v_atual from frota_acesso.vinculos v
 where v.usuario=p_usuario and v.empresa=p_empresa and v.garagem_id=p_garagem_id for update;
 v_existe:=found;
 if v_existe and v_atual.perfil='administrador' then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select h.ativo into v_habilitado from frota_acesso.usuarios_habilitados h
 where h.usuario=p_usuario and h.empresa=p_empresa and h.garagem_id=p_garagem_id for share;
 -- Permite revogar um vínculo legado mesmo sem habilitação, mas não
 -- criar, reativar ou trocar o perfil de uma conta não habilitada.
 if not coalesce(v_habilitado,false) and (not v_existe or p_ativo or p_perfil is distinct from v_atual.perfil)
 then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if (v_existe and v_atual.revisao<>p_revisao) or (not v_existe and p_revisao<>0)
 then raise exception 'Vínculo desatualizado. Recarregue a lista.' using errcode='22023'; end if;
 if not v_existe and not p_ativo then raise exception 'Novo vínculo deve ser ativo.' using errcode='22023'; end if;
 if v_existe and v_atual.perfil=p_perfil and v_atual.ativo=p_ativo then raise exception 'Nenhuma alteração.' using errcode='22023'; end if;
 if v_existe then
  v_antes:=to_jsonb(v_atual);
  update frota_acesso.vinculos set perfil=p_perfil,ativo=p_ativo,revisao=revisao+1
  where usuario=p_usuario and empresa=p_empresa and garagem_id=p_garagem_id returning * into v_novo;
 else
  insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo)
  values(p_usuario,p_empresa,p_garagem_id,p_perfil,p_ativo) returning * into v_novo;
 end if;
 insert into frota_acesso.acessos_gravacoes(id,empresa,garagem_id,autor,alvo,pedido,antes,depois)
 values(p_id,p_empresa,p_garagem_id,auth.uid(),p_usuario,v_pedido,v_antes,to_jsonb(v_novo));
 return v_novo.revisao;
end $$;
revoke all on function frota_acesso.listar_usuarios(text,integer,integer,integer),frota_acesso.alterar_vinculo(uuid,text,integer,uuid,text,boolean,bigint,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.listar_usuarios(text,integer,integer,integer),frota_acesso.alterar_vinculo(uuid,text,integer,uuid,text,boolean,bigint,text) to authenticated;

create function public.meus_vinculos_frota()
returns table(empresa text,garagem_id integer,perfil text,revisao bigint)
language sql stable security invoker set search_path='' as $$
 select v.empresa,v.garagem_id,v.perfil,v.revisao from frota_acesso.vinculos v join frota_acesso.escopos e using(empresa,garagem_id)
 where v.usuario=auth.uid() and v.ativo and e.ativo order by v.empresa,v.garagem_id
$$;
create function public.listar_usuarios_frota_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(usuario uuid,perfil text,ativo boolean,revisao bigint,habilitado boolean)
language sql stable security invoker set search_path='' as $$
 select * from frota_acesso.listar_usuarios(p_empresa,p_garagem_id,p_limite,p_offset)
$$;
create function public.alterar_vinculo_frota_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_usuario uuid,p_perfil text,p_ativo boolean,p_revisao bigint,p_motivo text)
returns bigint language sql security invoker set search_path='' as $$
 select frota_acesso.alterar_vinculo(p_id,p_empresa,p_garagem_id,p_usuario,p_perfil,p_ativo,p_revisao,p_motivo)
$$;
revoke all on function public.meus_vinculos_frota(),public.listar_usuarios_frota_escopo(text,integer,integer,integer),public.alterar_vinculo_frota_escopo(uuid,text,integer,uuid,text,boolean,bigint,text) from public,anon,authenticated,service_role;
grant execute on function public.meus_vinculos_frota(),public.listar_usuarios_frota_escopo(text,integer,integer,integer),public.alterar_vinculo_frota_escopo(uuid,text,integer,uuid,text,boolean,bigint,text) to authenticated;
