begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6800000-0000-4000-8000-000000000001'),('a6800000-0000-4000-8000-000000000002'),('a6800000-0000-4000-8000-000000000003'),('a6800000-0000-4000-8000-000000000004'),('a6800000-0000-4000-8000-000000000005');
insert into public.garagens(id) values(98001),(98002);
insert into public.auditoria_inventario(id) values ('a6800000-0000-4000-8000-000000000011'),('a6800000-0000-4000-8000-000000000012'),('a6800000-0000-4000-8000-000000000013');
insert into public.movimentacoes(id) values ('a6800000-0000-4000-8000-000000000021'),('a6800000-0000-4000-8000-000000000022'),('a6800000-0000-4000-8000-000000000023');
insert into public.calibragem(id,id_carro,data_calibragem) values ('a6800000-0000-4000-8000-000000000031',null,'2026-01-02'),('a6800000-0000-4000-8000-000000000032',null,'2026-01-02'),('a6800000-0000-4000-8000-000000000033',null,'2026-01-02');
-- Simular colunas legadas não auditadas: nunca conceder SELECT *.
alter table public.auditoria_inventario add column etapa6_dado_nao_auditado text default 'restrito';
alter table public.movimentacoes add column etapa6_dado_nao_auditado text default 'restrito';
alter table public.calibragem add column etapa6_dado_nao_auditado text default 'restrito';
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
\ir ../supabase/propostas/etapa-6-leitura-reformadora.sql
\ir ../supabase/propostas/etapa-6-leitura-financeiro.sql
\ir ../supabase/propostas/etapa-6-leitura-relatorios.sql
\ir ../supabase/propostas/etapa-6-leitura-legados.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values ('027',98001,true),('27',98001,true),('027',98002,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6800000-0000-4000-8000-000000000001','027',98001,'consulta',true),('a6800000-0000-4000-8000-000000000002','27',98001,'operador',true),
 ('a6800000-0000-4000-8000-000000000003','027',98001,'supervisor',true),('a6800000-0000-4000-8000-000000000003','27',98001,'supervisor',true),
 ('a6800000-0000-4000-8000-000000000004','027',98001,'financeiro',true);
insert into frota_acesso.auditoria_inventario_escopo values ('a6800000-0000-4000-8000-000000000011','027',98001),('a6800000-0000-4000-8000-000000000012','27',98001);
insert into frota_acesso.movimentacoes_escopo values ('a6800000-0000-4000-8000-000000000021','027',98001),('a6800000-0000-4000-8000-000000000022','27',98001);
insert into frota_acesso.calibragem_escopo values ('a6800000-0000-4000-8000-000000000031','027',98001),('a6800000-0000-4000-8000-000000000032','27',98001);
do $$ begin
 if has_any_column_privilege('anon','public.auditoria_inventario','SELECT')
   or has_column_privilege('authenticated','public.auditoria_inventario','etapa6_dado_nao_auditado','SELECT')
   or has_any_column_privilege('authenticated','public.auditoria_inventario','INSERT,UPDATE')
   or has_table_privilege('authenticated','public.auditoria_inventario','DELETE')
   or has_table_privilege('authenticated','frota_acesso.auditoria_inventario_escopo','INSERT,UPDATE,DELETE')
   then raise exception 'Grant indevido: auditoria_inventario'; end if;
 if has_any_column_privilege('anon','public.movimentacoes','SELECT')
   or has_column_privilege('authenticated','public.movimentacoes','etapa6_dado_nao_auditado','SELECT')
   or has_any_column_privilege('authenticated','public.movimentacoes','INSERT,UPDATE')
   or has_table_privilege('authenticated','public.movimentacoes','DELETE')
   or has_table_privilege('authenticated','frota_acesso.movimentacoes_escopo','INSERT,UPDATE,DELETE')
   then raise exception 'Grant indevido: movimentacoes'; end if;
 if has_any_column_privilege('anon','public.calibragem','SELECT')
   or has_column_privilege('authenticated','public.calibragem','etapa6_dado_nao_auditado','SELECT')
   or has_any_column_privilege('authenticated','public.calibragem','INSERT,UPDATE')
   or has_table_privilege('authenticated','public.calibragem','DELETE')
   or has_table_privilege('authenticated','frota_acesso.calibragem_escopo','INSERT,UPDATE,DELETE')
   then raise exception 'Grant indevido: calibragem'; end if;
 if has_function_privilege('authenticated','public.resumo_calibragem_frota()','EXECUTE')
  or has_table_privilege('authenticated','public.pneus_limpeza','SELECT')
  or has_table_privilege('authenticated','public.equipamentos','SELECT')
  or has_table_privilege('authenticated','public.frota_registros','SELECT') then
  raise exception 'Legado não auditado exposto'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6800000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 if (select array_agg(id order by id) from public.auditoria_inventario) is distinct from array['a6800000-0000-4000-8000-000000000011'::uuid] then raise exception 'Isolamento incorreto auditoria_inventario'; end if;
 if (select array_agg(id order by id) from public.movimentacoes) is distinct from array['a6800000-0000-4000-8000-000000000021'::uuid] then raise exception 'Isolamento incorreto movimentacoes'; end if;
 if (select array_agg(id order by id) from public.calibragem) is distinct from array['a6800000-0000-4000-8000-000000000031'::uuid] then raise exception 'Isolamento incorreto calibragem'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6800000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 if (select array_agg(id order by id) from public.auditoria_inventario) is distinct from array['a6800000-0000-4000-8000-000000000012'::uuid] then raise exception 'Isolamento incorreto auditoria_inventario'; end if;
 if (select array_agg(id order by id) from public.movimentacoes) is distinct from array['a6800000-0000-4000-8000-000000000022'::uuid] then raise exception 'Isolamento incorreto movimentacoes'; end if;
 if (select array_agg(id order by id) from public.calibragem) is distinct from array['a6800000-0000-4000-8000-000000000032'::uuid] then raise exception 'Isolamento incorreto calibragem'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6800000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ begin
 if (select array_agg(id order by id) from public.auditoria_inventario) is distinct from array['a6800000-0000-4000-8000-000000000011'::uuid,'a6800000-0000-4000-8000-000000000012'::uuid] then raise exception 'Isolamento incorreto auditoria_inventario'; end if;
 if (select array_agg(id order by id) from public.movimentacoes) is distinct from array['a6800000-0000-4000-8000-000000000021'::uuid,'a6800000-0000-4000-8000-000000000022'::uuid] then raise exception 'Isolamento incorreto movimentacoes'; end if;
 if (select array_agg(id order by id) from public.calibragem) is distinct from array['a6800000-0000-4000-8000-000000000031'::uuid,'a6800000-0000-4000-8000-000000000032'::uuid] then raise exception 'Isolamento incorreto calibragem'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6800000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select id from public.auditoria_inventario) then raise exception 'Legado exposto auditoria_inventario'; end if;
 if exists(select id from public.movimentacoes) then raise exception 'Legado exposto movimentacoes'; end if;
 if exists(select id from public.calibragem) then raise exception 'Legado exposto calibragem'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6800000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select id from public.auditoria_inventario) then raise exception 'Legado exposto auditoria_inventario'; end if;
 if exists(select id from public.movimentacoes) then raise exception 'Legado exposto movimentacoes'; end if;
 if exists(select id from public.calibragem) then raise exception 'Legado exposto calibragem'; end if;
end $$;
reset role;
update frota_acesso.escopos set ativo=false where empresa='027' and garagem_id=98001;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6800000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select id from public.auditoria_inventario) then raise exception 'Revogação falhou auditoria_inventario'; end if;
 if exists(select id from public.movimentacoes) then raise exception 'Revogação falhou movimentacoes'; end if;
 if exists(select id from public.calibragem) then raise exception 'Revogação falhou calibragem'; end if;
end $$;
reset role;
rollback;
