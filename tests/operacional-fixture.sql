-- Synthetic legacy baseline, ONLY for the isolated CI database.
-- The December migrations describe a legacy schema, not a replay of November.
\ir rls-fixture.sql
alter table public.pneus
  add column posicao text, add column localizacao text,
  add column garagem text, add column centro_custo text,
  add column status_pneu text, add column sulco_atual numeric;
alter table public.garagens add column nome text;
update public.garagens set nome='CI garagem' where id=1;
insert into public.garagens(nome) values ('CI destino');
alter table public.carros
  add column numero_carro text unique, add column id_garagem integer references public.garagens(id),
  add column garagem_nome text, add column status text,
  add column tipo text, add column ano integer;

-- Supply the legacy named policies and privileges the December scripts expect.
alter policy legado on public.pneus rename to "Permitir acesso total para usuários autenticados";
create policy auditoria_operador on public.auditoria_inventario for all to authenticated using (true) with check (true);
create policy leitura_operador on public.frota_registros for select to authenticated using (true);
create policy registro_operador on public.frota_registros for insert to authenticated with check (true);
create policy limpeza_operador on public.pneus_limpeza for all to authenticated using (true) with check (true);
alter table public.auditoria_inventario enable row level security;
alter table public.frota_registros enable row level security;
alter table public.pneus_limpeza enable row level security;
grant select on public.garagens,public.empresas_reformadoras,public.carros,public.coletas,public.itens_coleta to authenticated;
grant insert on public.carros,public.coletas,public.itens_coleta to authenticated;
grant update on public.carros,public.itens_coleta to authenticated;
grant select on public.contagem_pneus_view,public.estatisticas_sulco_view to authenticated;
-- Legacy RPC signatures (not production implementations).
drop function public.dashboard_pneus_real_v3();
create function public.dashboard_pneus_real_v3() returns json language sql security definer
  as $$ select json_build_object('total',count(*)) from public.pneus $$;
drop function public.contar_pneus_reforma();
create function public.contar_pneus_reforma() returns bigint language sql as $$ select count(*) from public.pneus where posicao ilike '%REFORMA%' $$;
drop function public.get_pneus_stats_definitivo();
create function public.get_pneus_stats_definitivo() returns table(total_count bigint) language sql security definer
  as $$ select count(*) from public.pneus $$;
grant execute on function public.dashboard_pneus_real_v3(),public.get_pneus_stats_definitivo(),public.contar_total_pneus() to authenticated;
-- Realistic distinguishable stock and a legacy tire outside stock.
update public.pneus set posicao='DE', medida='275', garagem='CI garagem' where uid='27-001';
insert into public.pneus(uid,"Emp","Nr Pneu",dot,medida,posicao,garagem,centro_custo)
values ('027-001','027','001','0000','275','ESTOQUE','CI garagem','ESTOQUE'),
       ('027-002','027','002','0000','275','ESTOQUE','CI garagem','ESTOQUE'),
       ('027-003','027','003','0000','275','ESTOQUE','CI garagem','ESTOQUE'),
       ('27-002','27','002','0000','275','ESTOQUE',null,'ESTOQUE');
insert into public.carros(id,numero_carro,id_garagem,garagem_nome,status)
values ('10000000-0000-4000-8000-000000000001','0002',1,'CI garagem','ATIVO'),
       ('10000000-0000-4000-8000-000000000002','0003',1,'CI garagem','INATIVO');
