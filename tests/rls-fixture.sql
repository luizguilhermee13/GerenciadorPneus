create role anon;
create role authenticated;
create schema auth;
create function auth.jwt() returns jsonb language sql stable as
  $$ select current_setting('request.jwt.claims', true)::jsonb $$;
grant usage on schema auth to authenticated;

create table public.pneus (
  uid text primary key, "Emp" text not null, "Nr Pneu" text not null,
  dot text not null, marca text
);
insert into public.pneus values ('27-001', '27', '001', '0000', 'Exemplo');
grant select (uid) on public.pneus to anon;
grant all on public.pneus to authenticated;
create policy legado on public.pneus for all to authenticated using (true) with check (true);

do $$
declare nome text;
begin
  foreach nome in array array['carros','garagens','pneus_limpeza','auditoria_inventario','coletas',
    'itens_coleta','empresas_reformadoras','movimentacoes','calibragem','equipamentos','frota_registros']
  loop
    execute format('create table public.%I (id uuid primary key default gen_random_uuid())', nome);
  end loop;
end $$;
create view public.contagem_pneus_view as select count(*) as total from public.pneus;
grant select (total) on public.contagem_pneus_view to anon;
