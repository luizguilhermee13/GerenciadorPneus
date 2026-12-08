-- Banco descartável do GitHub Actions. Rollback integral.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6700000-0000-4000-8000-000000000001'),('a6700000-0000-4000-8000-000000000002'),('a6700000-0000-4000-8000-000000000003'),('a6700000-0000-4000-8000-000000000004'),('a6700000-0000-4000-8000-000000000005'),('a6700000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(97001),(97002);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,garagem,vida) values
 ('e6-rel-A1','027','97001','0000','Mesmo nome','NOVO'),
 ('e6-rel-A2','027','97002','0000','Mesmo nome','R7'),
 ('e6-rel-B','27','97001','0000','Mesmo nome','NOVO'),
 ('e6-rel-C','027','97003','0000','Mesmo nome','NOVO'),
 ('e6-rel-sem','027','97004','0000','Mesmo nome','NOVO');
insert into public.pneu_eventos(id,pneu_uid,empresa,fogo,responsavel,tipo,dados,observacao,ocorrido_em) values
 ('a6700000-0000-4000-8000-000000000021','e6-rel-A1','027','97001','a6700000-0000-4000-8000-000000000001','core','{"core":true}','A','2026-01-02 12:00:00+00'),
 ('a6700000-0000-4000-8000-000000000022','e6-rel-B','27','97001','a6700000-0000-4000-8000-000000000002','core','{"core":false}','B','2026-01-03 12:00:00+00'),
 ('a6700000-0000-4000-8000-000000000023','e6-rel-A2','027','97002','a6700000-0000-4000-8000-000000000001','core','{"core":true}','Sem mapa','2026-01-02 12:00:00+00'),
 ('a6700000-0000-4000-8000-000000000024','e6-rel-C','027','97003','a6700000-0000-4000-8000-000000000001','core','{"core":true}','Histórico A','2026-01-02 12:00:00+00');
insert into public.frota_importacoes(id,tipo,arquivo,quantidade,assinatura,criado_por) values
 ('a6700000-0000-4000-8000-000000000031','pneus','A.csv',2,'e6-imp-A','a6700000-0000-4000-8000-000000000001'),
 ('a6700000-0000-4000-8000-000000000032','carros','B.xlsx',1,'e6-imp-B','a6700000-0000-4000-8000-000000000002'),
 ('a6700000-0000-4000-8000-000000000033','notas','A-notas.csv',1,'e6-imp-F','a6700000-0000-4000-8000-000000000003'),
 ('a6700000-0000-4000-8000-000000000034','pneus','misto.csv',99,'e6-imp-M','a6700000-0000-4000-8000-000000000001'),
 ('a6700000-0000-4000-8000-000000000035','sulco','C.csv',1,'e6-imp-C','a6700000-0000-4000-8000-000000000001'),
 ('a6700000-0000-4000-8000-000000000036','calibragem','sem-mapa.csv',1,'e6-imp-S','a6700000-0000-4000-8000-000000000001');
insert into public.fin_fornecedores(id,nome,criado_por) values
 ('a6700000-0000-4000-8000-000000000041','E6 Rel Fornecedor','a6700000-0000-4000-8000-000000000003');
insert into public.fin_categorias(id,nome,grupo) values ('a6700000-0000-4000-8000-000000000042','E6 Rel Categoria','material');
insert into public.fin_notas(id,numero,serie,emissao,empresa,garagem,fornecedor_id,condicao,observacao,total,criado_por) values
 ('a6700000-0000-4000-8000-000000000051','E6R-A','1','2026-01-02','027','Mesmo nome','a6700000-0000-4000-8000-000000000041','À vista','A',100,'a6700000-0000-4000-8000-000000000003'),
 ('a6700000-0000-4000-8000-000000000052','E6R-B','1','2026-01-03','27','Mesmo nome','a6700000-0000-4000-8000-000000000041','À vista','B',200,'a6700000-0000-4000-8000-000000000003'),
 ('a6700000-0000-4000-8000-000000000053','E6R-C','1','2026-01-02','027','Mesmo nome','a6700000-0000-4000-8000-000000000041','À vista','C',50,'a6700000-0000-4000-8000-000000000003');
insert into public.fin_itens(id,nota_id,categoria_id,descricao,quantidade,unitario) values
 ('a6700000-0000-4000-8000-000000000061','a6700000-0000-4000-8000-000000000051','a6700000-0000-4000-8000-000000000042','A',1,100),('a6700000-0000-4000-8000-000000000062','a6700000-0000-4000-8000-000000000052','a6700000-0000-4000-8000-000000000042','B',1,200),
 ('a6700000-0000-4000-8000-000000000063','a6700000-0000-4000-8000-000000000053','a6700000-0000-4000-8000-000000000042','C',1,50);
insert into public.fin_parcelas(id,nota_id,ordem,vencimento,valor) values
 ('a6700000-0000-4000-8000-000000000071','a6700000-0000-4000-8000-000000000051',1,'2026-02-01',100),('a6700000-0000-4000-8000-000000000072','a6700000-0000-4000-8000-000000000052',1,'2026-02-01',200),
 ('a6700000-0000-4000-8000-000000000073','a6700000-0000-4000-8000-000000000053',1,'2026-02-01',50);
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
\ir ../supabase/propostas/etapa-6-leitura-reformadora.sql
\ir ../supabase/propostas/etapa-6-leitura-financeiro.sql
\ir ../supabase/propostas/etapa-6-leitura-relatorios.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',97001,true),('27',97001,true),('027',97002,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6700000-0000-4000-8000-000000000001','027',97001,'consulta',true),('a6700000-0000-4000-8000-000000000002','27',97001,'operador',true),
 ('a6700000-0000-4000-8000-000000000003','027',97001,'financeiro',true),('a6700000-0000-4000-8000-000000000003','27',97001,'financeiro',true),
 ('a6700000-0000-4000-8000-000000000003','027',97002,'financeiro',true),
 ('a6700000-0000-4000-8000-000000000004','027',97001,'supervisor',true),('a6700000-0000-4000-8000-000000000004','27',97001,'supervisor',true),
 ('a6700000-0000-4000-8000-000000000004','027',97002,'supervisor',true),
 ('a6700000-0000-4000-8000-000000000005','027',97001,'administrador',true);
insert into frota_acesso.pneus_escopo values
 ('e6-rel-A1','027',97001),('e6-rel-A2','027',97001),('e6-rel-B','27',97001),('e6-rel-C','027',97002);
insert into frota_acesso.eventos_escopo values
 ('a6700000-0000-4000-8000-000000000021','027',97001),('a6700000-0000-4000-8000-000000000022','27',97001),('a6700000-0000-4000-8000-000000000024','027',97001);
insert into frota_acesso.importacoes_escopo values
 ('a6700000-0000-4000-8000-000000000031','pneus','027',97001),('a6700000-0000-4000-8000-000000000032','carros','27',97001),
 ('a6700000-0000-4000-8000-000000000033','notas','027',97001),('a6700000-0000-4000-8000-000000000035','sulco','027',97002);
insert into frota_acesso.fornecedores_fin_escopo values
 ('a6700000-0000-4000-8000-000000000041','027',97001),('a6700000-0000-4000-8000-000000000041','27',97001),('a6700000-0000-4000-8000-000000000041','027',97002);
insert into frota_acesso.categorias_fin_escopo values
 ('a6700000-0000-4000-8000-000000000042','027',97001),('a6700000-0000-4000-8000-000000000042','27',97001),('a6700000-0000-4000-8000-000000000042','027',97002);
insert into frota_acesso.notas_escopo values
 ('a6700000-0000-4000-8000-000000000051','027',97001),('a6700000-0000-4000-8000-000000000052','27',97001),('a6700000-0000-4000-8000-000000000053','027',97002);
do $$ begin
 begin
  insert into frota_acesso.importacoes_escopo values ('a6700000-0000-4000-8000-000000000034','notas','027',97001);
  raise exception 'Tipo de lote adulterado';
 exception when foreign_key_violation then null; end;
 if has_function_privilege('authenticated','public.importar_lote_frota(text,text,jsonb)','EXECUTE')
  or has_column_privilege('authenticated','public.frota_importacoes','assinatura','SELECT')
  or has_any_column_privilege('anon','public.frota_importacoes','SELECT')
  or has_table_privilege('authenticated','frota_acesso.importacoes_escopo','INSERT,UPDATE,DELETE')
  or has_table_privilege('authenticated','public.frota_importacoes','INSERT,UPDATE,DELETE')
  or has_table_privilege('authenticated','public.auditoria_inventario','SELECT')
  or has_table_privilege('authenticated','public.movimentacoes','SELECT')
  or has_table_privilege('authenticated','public.calibragem','SELECT')
  or has_function_privilege('anon','public.relatorio_pneus_escopo(text,integer,integer,integer)','EXECUTE')
  or has_function_privilege('anon','public.relatorio_eventos_escopo(text,integer,date,date,integer,integer)','EXECUTE')
  or has_function_privilege('anon','public.relatorio_custos_escopo(text,integer,date,date,integer,integer)','EXECUTE')
  or has_function_privilege('anon','public.relatorio_parcelas_escopo(text,integer,date,date,integer,integer)','EXECUTE') then
  raise exception 'Superfície indevida';
 end if;
 if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public'
  and p.prosecdef and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
  raise exception 'Definer público executável';
 end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select array_agg(arquivo order by arquivo) from public.frota_importacoes) is distinct from array['A.csv']
  or (select array_agg(uid order by uid) from public.relatorio_pneus_escopo('027',97001)) is distinct from array['e6-rel-A1','e6-rel-A2']
  or exists(select from public.relatorio_pneus_escopo('27',97001))
  or exists(select from public.relatorio_pneus_escopo('027',97002))
  or (select array_agg(id order by id) from public.relatorio_eventos_escopo('027',97001,'2026-01-02','2026-01-02')) is distinct from array['a6700000-0000-4000-8000-000000000021'::uuid,'a6700000-0000-4000-8000-000000000024'::uuid]
  or exists(select from public.relatorio_eventos_escopo('027',97001,'2026-01-03','2026-01-03'))
  or exists(select from public.relatorio_custos_escopo('027',97001))
  or exists(select from public.relatorio_parcelas_escopo('027',97001)) then
  raise exception 'Consulta recebeu registros indevidos ou perdeu histórico';
 end if;
 begin perform assinatura from public.frota_importacoes;
  raise exception 'Assinatura exposta'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select array_agg(arquivo) from public.frota_importacoes) is distinct from array['B.xlsx']
  or (select array_agg(uid) from public.relatorio_pneus_escopo('27',97001)) is distinct from array['e6-rel-B']
  or exists(select from public.relatorio_pneus_escopo('027',97001)) then raise exception 'Operador fora do escopo'; end if;
 begin update public.frota_importacoes set arquivo='indevido';
  raise exception 'Histórico alterável'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select array_agg(arquivo) from public.frota_importacoes) is distinct from array['A-notas.csv']
  or (select sum(total) from public.relatorio_custos_escopo('027',97001)) is distinct from 100::numeric
  or (select sum(total) from public.relatorio_custos_escopo('27',97001)) is distinct from 200::numeric
  or (select sum(valor) from public.relatorio_parcelas_escopo('027',97002)) is distinct from 50::numeric
  or (select sum(valor) from public.relatorio_parcelas_escopo('027',97001,'2026-01-02','2026-01-02')) is distinct from 100::numeric
  or exists(select from public.relatorio_custos_escopo('027',97001,'2026-01-03','2026-01-03'))
  or exists(select from public.relatorio_pneus_escopo('027',97001))
  or exists(select from public.relatorio_eventos_escopo('027',97001)) then raise exception 'Financeiro misturou domínios ou recortes'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select array_agg(arquivo order by arquivo) from public.frota_importacoes) is distinct from array['A.csv','B.xlsx','C.csv']
  or (select array_agg(uid) from public.relatorio_pneus_escopo('027',97001,1,0)) is distinct from array['e6-rel-A1']
  or (select array_agg(uid) from public.relatorio_pneus_escopo('027',97001,1,1)) is distinct from array['e6-rel-A2']
  or exists(select from public.relatorio_pneus_escopo('027',97001,1,2))
  or (select array_agg(uid) from public.relatorio_pneus_escopo('027',97002)) is distinct from array['e6-rel-C']
  or exists(select from public.relatorio_custos_escopo('027',97001)) then raise exception 'Múltiplos escopos, paginação ou domínio incorretos'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if exists(select id from public.frota_importacoes)
  or exists(select from public.relatorio_pneus_escopo('027',97001))
  or exists(select from public.relatorio_eventos_escopo('027',97001))
  or exists(select from public.relatorio_custos_escopo('027',97001))
  or exists(select from public.relatorio_parcelas_escopo('027',97001)) then raise exception 'Acesso implícito indevido'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if exists(select id from public.frota_importacoes)
  or exists(select from public.relatorio_pneus_escopo('027',97001))
  or exists(select from public.relatorio_eventos_escopo('027',97001))
  or exists(select from public.relatorio_custos_escopo('027',97001))
  or exists(select from public.relatorio_parcelas_escopo('027',97001)) then raise exception 'Acesso implícito indevido'; end if;
end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6700000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6700000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if exists(select id from public.frota_importacoes) or exists(select from public.relatorio_pneus_escopo('027',97001))
  or exists(select from public.relatorio_eventos_escopo('027',97001)) then raise exception 'Revogação não bloqueou relatórios'; end if;
end $$;
reset role;
rollback;
