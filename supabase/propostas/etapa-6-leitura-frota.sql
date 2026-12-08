-- Ensaio de leitura de pneus/veículos em PostgreSQL DESCARTÁVEL.
-- Pré-requisito: proposta etapa-6-escopos.sql e migrações 1–5.
-- NÃO executar no ambiente real: esta proposta restringe os módulos
-- existentes a uma superfície de leitura mínima até revisão das RPCs.
-- O teste chama este arquivo em transação e executa ROLLBACK.

-- Vínculos confirmados por cadastro administrativo, não por nome da garagem.
-- A empresa do pneu deve corresponder exatamente à identidade cadastrada.
alter table public.pneus add constraint etapa6_pneu_uid_empresa unique (uid,"Emp");
create table frota_acesso.pneus_escopo (
  pneu_uid text primary key,
  empresa text not null,
  garagem_id integer not null,
  foreign key (pneu_uid,empresa) references public.pneus(uid,"Emp") on delete restrict,
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create table frota_acesso.carros_escopo (
  carro_id uuid primary key references public.carros(id) on delete restrict,
  empresa text not null,
  garagem_id integer not null,
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index pneus_escopo_par_idx on frota_acesso.pneus_escopo(empresa,garagem_id);
create index carros_escopo_par_idx on frota_acesso.carros_escopo(empresa,garagem_id);

alter table frota_acesso.pneus_escopo enable row level security;
alter table frota_acesso.carros_escopo enable row level security;
revoke all on frota_acesso.pneus_escopo, frota_acesso.carros_escopo
  from public, anon, authenticated, service_role;
grant select on frota_acesso.pneus_escopo, frota_acesso.carros_escopo to authenticated;
create policy pneu_mapa_leitura on frota_acesso.pneus_escopo for select to authenticated
  using (frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'));
create policy carro_mapa_leitura on frota_acesso.carros_escopo for select to authenticated
  using (frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'));

-- Isolar toda a superfície pública da fixture, inclusive grants de coluna,
-- views, sequências e RPCs SECURITY DEFINER. Não é um plano de deploy:
-- os módulos ainda não migrados ficam intencionalmente indisponíveis no ensaio.
revoke all on all tables in schema public from public, anon, authenticated;
revoke all on all sequences in schema public from public, anon, authenticated;
revoke execute on all routines in schema public from public, anon, authenticated;
do $$
declare r record;
begin
  for r in select c.relname, a.attname
    from pg_class c join pg_namespace n on n.oid=c.relnamespace
    join pg_attribute a on a.attrelid=c.oid
    where n.nspname='public' and c.relkind in ('r','p','v','m','f')
      and a.attnum>0 and not a.attisdropped
  loop
    execute format('revoke all (%I) on public.%I from public, anon, authenticated', r.attname,r.relname);
  end loop;
end $$;

-- A fonte de autorização deste ensaio é o vínculo atual, não o claim legado.
-- Políticas restritivas continuam limitando quaisquer políticas permissivas antigas.
-- Sem mapeamento explícito, não há leitura; nenhuma escrita é liberada.
drop policy frota_acesso on public.pneus;
drop policy frota_acesso on public.carros;
drop policy frota_acesso on public.garagens;
create policy etapa6_pneu_limite on public.pneus as restrictive for select to authenticated
  using (exists (select 1 from frota_acesso.pneus_escopo m
    where m.pneu_uid=pneus.uid and m.empresa=pneus."Emp"));
create policy etapa6_carro_limite on public.carros as restrictive for select to authenticated
  using (exists (select 1 from frota_acesso.carros_escopo m where m.carro_id=carros.id));
create policy etapa6_garagem_limite on public.garagens as restrictive for select to authenticated
  using (exists (select 1 from frota_acesso.escopos e where e.garagem_id=garagens.id
    and frota_acesso.perfil_no_escopo(e.empresa,e.garagem_id) in ('consulta','operador','supervisor')));
-- O limite acima é obrigatório mesmo se políticas amplas forem mantidas.
create policy etapa6_pneu_leitura on public.pneus for select to authenticated using (true);
create policy etapa6_carro_leitura on public.carros for select to authenticated using (true);
create policy etapa6_garagem_leitura on public.garagens for select to authenticated using (true);
grant select on public.pneus, public.carros, public.garagens to authenticated;

-- Na fixture, estas views são agregações de pneus. Validar sua definição
-- REAL e dependências em homologação antes de qualquer liberação.
alter view public.contagem_pneus_view set (security_invoker=true);
alter view public.estatisticas_sulco_view set (security_invoker=true);
grant select on public.contagem_pneus_view, public.estatisticas_sulco_view to authenticated;
