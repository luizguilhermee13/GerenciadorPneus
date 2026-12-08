-- Candidato de homologação, NÃO é uma migração de produção.
-- Executar dentro de uma transação em banco descartável.
-- Manter frota_acesso fora dos schemas expostos na Data API.
-- Não altera políticas nem RPCs das etapas 1–5.
create schema frota_acesso;
revoke all on schema frota_acesso from public, anon, authenticated, service_role;
grant usage on schema frota_acesso to authenticated;

-- Um par explicitamente confirmado pela administração. Código de empresa
-- em texto: 027 e 27 são empresas distintas até validação cadastral.
create table frota_acesso.escopos (
  empresa text not null check (empresa <> '' and empresa = btrim(empresa) and empresa <> '*'),
  garagem_id integer not null references public.garagens(id) on delete restrict,
  ativo boolean not null default false,
  primary key (empresa, garagem_id)
);
create table frota_acesso.vinculos (
  usuario uuid not null references auth.users(id) on delete cascade,
  empresa text not null,
  garagem_id integer not null,
  perfil text not null check (perfil in ('administrador','supervisor','operador','financeiro','consulta')),
  ativo boolean not null default false,
  primary key (usuario, empresa, garagem_id),
  foreign key (empresa, garagem_id) references frota_acesso.escopos(empresa, garagem_id) on delete restrict
);
create index vinculos_escopo_idx on frota_acesso.vinculos (empresa, garagem_id);

alter table frota_acesso.escopos enable row level security;
alter table frota_acesso.vinculos enable row level security;
revoke all on frota_acesso.escopos, frota_acesso.vinculos from public, anon, authenticated, service_role;
grant select on frota_acesso.escopos, frota_acesso.vinculos to authenticated;

-- Sem política de escrita para clientes, inclusive administradores do app.
-- O provisionamento administrativo real depende da etapa 6.3.
create policy vinculo_proprio_ativo on frota_acesso.vinculos
  for select to authenticated
  using (ativo and usuario = (select auth.uid()));

create policy escopo_confirmado_proprio on frota_acesso.escopos
  for select to authenticated
  using (ativo and exists (
    select 1 from frota_acesso.vinculos v
    where v.usuario = (select auth.uid()) and v.ativo
      and v.empresa = escopos.empresa and v.garagem_id = escopos.garagem_id
  ));

-- A consulta não aceita outro usuário como parâmetro e não usa metadados
-- editáveis ou perfil declarado pelo cliente. SECURITY INVOKER preserva RLS.
-- O perfil é consultado a cada instrução (revogação visível após commit).
create function frota_acesso.perfil_no_escopo(p_empresa text, p_garagem_id integer)
returns text language sql stable security invoker set search_path = ''
as $$
  select v.perfil
  from frota_acesso.vinculos v
  join frota_acesso.escopos e using (empresa, garagem_id)
  where v.usuario = (select auth.uid()) and v.ativo and e.ativo
    and v.empresa = p_empresa and v.garagem_id = p_garagem_id
$$;
revoke all on function frota_acesso.perfil_no_escopo(text, integer) from public, anon, authenticated, service_role;
grant execute on function frota_acesso.perfil_no_escopo(text, integer) to authenticated;
