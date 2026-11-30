create role anon;
create role authenticated;
create role service_role;
create schema auth;
create function auth.jwt() returns jsonb language sql stable as
  $$ select current_setting('request.jwt.claims', true)::jsonb $$;
create function auth.uid() returns uuid language sql stable as
  $$ select (auth.jwt()->>'sub')::uuid $$;
grant usage on schema auth to authenticated;

create table public.pneus (
  uid text primary key, "Emp" text not null, "Nr Pneu" text not null,
  dot text not null, marca text, medida text, vida text, desenho text,
  posicao text, localizacao text, garagem text, status_pneu text,
  sulco_atual numeric, km_rodada numeric,
  unique ("Emp", "Nr Pneu")
);
insert into public.pneus (uid,"Emp","Nr Pneu",dot,marca) values ('27-001', '27', '001', '0000', 'Exemplo');
grant select (uid) on public.pneus to anon;
grant all on public.pneus to authenticated;
create policy legado on public.pneus for all to authenticated using (true) with check (true);

do $$
declare nome text;
begin
  foreach nome in array array['carros','pneus_limpeza','auditoria_inventario','movimentacoes','equipamentos','calibragem']
  loop
    execute format('create table public.%I (id uuid primary key default gen_random_uuid())', nome);
  end loop;
end $$;
create view public.contagem_pneus_view as select count(*) as total from public.pneus;
grant select (total) on public.contagem_pneus_view to anon;

create view public.estatisticas_sulco_view as select count(*) as total from public.pneus;
grant select on public.estatisticas_sulco_view to anon;
create table public.garagens (id serial primary key);
create table public.empresas_reformadoras (id serial primary key);
create sequence public.equipamentos_id_seq;
grant usage on sequence public.garagens_id_seq to anon;
insert into public.garagens default values;
insert into public.empresas_reformadoras default values;
create table public.coletas (
  id uuid primary key, numero_nota text, data_envio date,
  id_garagem integer references public.garagens(id),
  id_reformadora integer references public.empresas_reformadoras(id),
  status text check (status in ('ABERTA','FINALIZADA'))
);
create table public.itens_coleta (
  id uuid primary key default gen_random_uuid(),
  id_coleta uuid references public.coletas(id) on delete cascade,
  numero_fogo text, medida text, marca text, modelo text, desenho text, dot text,
  vida text, valor_reforma numeric, motivo_saida text, data_entrega date, sulco text, destino_pneu text,
  status_item text check (status_item in ('NA REFORMADORA','ENTREGUE','RECUSADO'))
);
create table public.frota_registros (
  id uuid primary key default gen_random_uuid(), tipo text, empresa text, numero_fogo text,
  destino text, pressao numeric, carro text, odometro bigint, equipamento text,
  situacao text, observacao text, operador uuid not null default auth.uid()
);
create function public.dashboard_pneus_real_v3() returns bigint language sql security definer
  as $$ select count(*) from public.pneus $$;
create function public.get_pneus_stats() returns int language sql security definer as $$ select 1 $$;
create function public.get_pneus_stats_definitivo() returns int language sql security definer as $$ select 1 $$;
create function public.atualizar_pneu_pos_inventario() returns int language sql as $$ select 1 $$;
create function public.check_estoque_venculo() returns trigger language plpgsql as $$ begin return new; end $$;
create trigger trigger_limpar_estoque before insert or update on public.pneus
  for each row execute function public.check_estoque_venculo();
create function public.contar_pneus_reforma() returns int language sql as $$ select 1 $$;
create function public.contar_total_pneus() returns bigint language sql as $$ select count(*) from public.pneus $$;
create function public.mover_pneu_para_estoque(text,text) returns int language sql as $$ select 1 $$;

alter table public.carros add column garagem_nome text;
alter table public.carros add column status text;
alter table public.calibragem add column id_carro uuid, add column data_calibragem date;
