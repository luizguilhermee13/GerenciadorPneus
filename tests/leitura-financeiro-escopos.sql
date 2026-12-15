-- CI descartável; rollback integral.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6600000-0000-4000-8000-000000000001'),('a6600000-0000-4000-8000-000000000002'),('a6600000-0000-4000-8000-000000000003'),('a6600000-0000-4000-8000-000000000004'),('a6600000-0000-4000-8000-000000000005'),('a6600000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(96001),(96002),(96003);
insert into public.empresas_reformadoras(id) values(96001);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values
 ('e6-fin-A','027','96001','0000'),('e6-fin-B','27','96001','0000');
insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status) values
 ('a6600000-0000-4000-8000-000000000041','E6F-A',current_date,96001,96001,'FINALIZADA'),
 ('a6600000-0000-4000-8000-000000000042','E6F-M',current_date,96001,96001,'FINALIZADA');
insert into public.itens_coleta(id,id_coleta,pneu_uid,empresa_pneu,numero_fogo,status_item,destino_pneu,motivo_saida,valor_reforma) values
 ('a6600000-0000-4000-8000-000000000051','a6600000-0000-4000-8000-000000000041','e6-fin-A','027','96001','ENTREGUE','96001','REFORMA',40),
 ('a6600000-0000-4000-8000-000000000052','a6600000-0000-4000-8000-000000000042','e6-fin-A','027','96001','ENTREGUE','96001','REFORMA',10),
 ('a6600000-0000-4000-8000-000000000053','a6600000-0000-4000-8000-000000000042','e6-fin-B','27','96001','ENTREGUE','96001','REFORMA',20);
insert into public.fin_fornecedores(id,nome,criado_por) values
 ('a6600000-0000-4000-8000-000000000061','E6 Fornecedor A','a6600000-0000-4000-8000-000000000001'),('a6600000-0000-4000-8000-000000000062','E6 Fornecedor B','a6600000-0000-4000-8000-000000000002');
insert into public.fin_categorias(id,nome,grupo) values
 ('a6600000-0000-4000-8000-000000000071','E6 Categoria A','material'),('a6600000-0000-4000-8000-000000000072','E6 Categoria B','material'),('a6600000-0000-4000-8000-000000000073','E6 Recapagem A','recapagem');
-- 11 A válida, 12 B válida, 13 fornecedor indevido, 14 categoria indevida,
-- 15 soma divergente, 16 sem mapa, 17 coleta válida, 18 coleta mista,
-- 19 sem parcela, 20 outra garagem.
insert into public.fin_notas(id,numero,serie,emissao,empresa,garagem,fornecedor_id,coleta_id,condicao,observacao,total,criado_por) values
 ('a6600000-0000-4000-8000-000000000011','E6F-11','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061',null,'À vista','Fixture',100,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000012','E6F-12','1',(now() at time zone 'America/Sao_Paulo')::date,'27','Mesmo nome','a6600000-0000-4000-8000-000000000062',null,'À vista','Fixture',200,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000013','E6F-13','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000062',null,'À vista','Fixture',300,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000014','E6F-14','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061',null,'À vista','Fixture',400,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000015','E6F-15','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061',null,'À vista','Fixture',500,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000016','E6F-16','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061',null,'À vista','Fixture',600,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000017','E6F-17','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061','a6600000-0000-4000-8000-000000000041','À vista','Fixture',40,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000018','E6F-18','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061','a6600000-0000-4000-8000-000000000042','À vista','Fixture',30,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000019','E6F-19','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061',null,'À vista','Fixture',90,'a6600000-0000-4000-8000-000000000001'),
 ('a6600000-0000-4000-8000-000000000020','E6F-20','1',(now() at time zone 'America/Sao_Paulo')::date,'027','Mesmo nome','a6600000-0000-4000-8000-000000000061',null,'À vista','Fixture',70,'a6600000-0000-4000-8000-000000000001');
insert into public.fin_itens(nota_id,categoria_id,descricao,quantidade,unitario,coleta_item_id) values
 ('a6600000-0000-4000-8000-000000000011','a6600000-0000-4000-8000-000000000071','Fixture',1,100,null),
 ('a6600000-0000-4000-8000-000000000012','a6600000-0000-4000-8000-000000000072','Fixture',1,200,null),
 ('a6600000-0000-4000-8000-000000000013','a6600000-0000-4000-8000-000000000071','Fixture',1,300,null),
 ('a6600000-0000-4000-8000-000000000014','a6600000-0000-4000-8000-000000000072','Fixture',1,400,null),
 ('a6600000-0000-4000-8000-000000000015','a6600000-0000-4000-8000-000000000071','Fixture',1,499,null),
 ('a6600000-0000-4000-8000-000000000016','a6600000-0000-4000-8000-000000000071','Fixture',1,600,null),
 ('a6600000-0000-4000-8000-000000000017','a6600000-0000-4000-8000-000000000073','Fixture',1,40,'a6600000-0000-4000-8000-000000000051'),
 ('a6600000-0000-4000-8000-000000000018','a6600000-0000-4000-8000-000000000073','Fixture',1,30,null),
 ('a6600000-0000-4000-8000-000000000019','a6600000-0000-4000-8000-000000000071','Fixture',1,90,null),
 ('a6600000-0000-4000-8000-000000000020','a6600000-0000-4000-8000-000000000071','Fixture',1,70,null);
insert into public.fin_parcelas(nota_id,ordem,vencimento,valor,pago_em)
select id,1,emissao,total,case when numero='E6F-17' then emissao else null end
from public.fin_notas where numero like 'E6F-%' and numero<>'E6F-19';
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
\ir ../supabase/propostas/etapa-6-leitura-reformadora.sql
\ir ../supabase/propostas/etapa-6-leitura-financeiro.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',96001,true),('27',96001,true),('027',96002,true),('027',96003,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6600000-0000-4000-8000-000000000001','027',96001,'financeiro',true),('a6600000-0000-4000-8000-000000000001','027',96003,'financeiro',true),
 ('a6600000-0000-4000-8000-000000000002','27',96001,'financeiro',true),('a6600000-0000-4000-8000-000000000003','027',96001,'operador',true),
 ('a6600000-0000-4000-8000-000000000004','027',96001,'financeiro',true),('a6600000-0000-4000-8000-000000000004','27',96001,'financeiro',true),
 ('a6600000-0000-4000-8000-000000000004','027',96002,'financeiro',true),('a6600000-0000-4000-8000-000000000006','027',96001,'administrador',true);
insert into frota_acesso.reformadoras_escopo values(96001,'027',96001);
insert into frota_acesso.coletas_escopo values ('a6600000-0000-4000-8000-000000000041','027',96001),('a6600000-0000-4000-8000-000000000042','027',96001);
insert into frota_acesso.fornecedores_fin_escopo values
 ('a6600000-0000-4000-8000-000000000061','027',96001),('a6600000-0000-4000-8000-000000000061','027',96002),('a6600000-0000-4000-8000-000000000062','27',96001);
insert into frota_acesso.categorias_fin_escopo values
 ('a6600000-0000-4000-8000-000000000071','027',96001),('a6600000-0000-4000-8000-000000000071','027',96002),('a6600000-0000-4000-8000-000000000072','27',96001),('a6600000-0000-4000-8000-000000000073','027',96001);
insert into frota_acesso.notas_escopo
select id,empresa,case when numero='E6F-20' then 96002 else 96001 end
from public.fin_notas where numero like 'E6F-%' and numero<>'E6F-16';
do $$ begin
 if has_function_privilege('anon','frota_acesso.nota_visivel(uuid)','EXECUTE')
  or has_function_privilege('anon','public.resumo_financeiro_escopo(text,integer)','EXECUTE')
  or has_function_privilege('authenticated','public.registrar_nota_pneu(jsonb,jsonb,jsonb)','EXECUTE')
  or has_function_privilege('authenticated','public.pagar_parcela_pneu(uuid,date)','EXECUTE')
  or has_any_column_privilege('authenticated','public.fin_fornecedores','INSERT,UPDATE')
  or has_table_privilege('authenticated','public.fin_parcelas','INSERT,UPDATE,DELETE')
  or has_table_privilege('authenticated','frota_acesso.notas_escopo','INSERT,UPDATE,DELETE') then
  raise exception 'Superfície indevida';
 end if;
 if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace
   where n.nspname='public' and p.prosecdef and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
  raise exception 'Definer público executável';
 end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000001"}';
do $$ begin
 if (select array_agg(numero order by numero) from public.fin_notas) is distinct from array['E6F-11','E6F-17']
  or (select count(*) from public.fin_itens)<>2
  or (select count(*) from public.fin_parcelas)<>2
  or (select count(*) from frota_acesso.notas_escopo)<>2
  or public.resumo_financeiro_pneus() is distinct from '{"mes":140,"aberto":100}'::jsonb
  or exists(select from public.coletas) or exists(select id from public.itens_coleta)
  or exists(select from public.pneus) then raise exception 'Isolamento financeiro incorreto para usuário 1'; end if;
 if (select array_agg(nome) from public.fin_fornecedores) is distinct from array['E6 Fornecedor A']
  or (select count(*) from public.fin_categorias)<>2
  or public.resumo_financeiro_escopo('027',96001) is distinct from '{"mes":140,"aberto":100}'::jsonb
  or public.resumo_financeiro_escopo('027',96003) is distinct from '{"mes":0,"aberto":0}'::jsonb
  or public.resumo_financeiro_escopo('27',96001) is not null
  or public.resumo_financeiro_escopo('027',96002) is not null then raise exception 'Catálogos ou resumo A incorretos'; end if;
 begin update public.fin_parcelas set pago_em=current_date;
  raise exception 'Pagamento direto permitido';
 exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000002"}';
do $$ begin
 if (select array_agg(numero order by numero) from public.fin_notas) is distinct from array['E6F-12']
  or (select count(*) from public.fin_itens)<>1
  or (select count(*) from public.fin_parcelas)<>1
  or (select count(*) from frota_acesso.notas_escopo)<>1
  or public.resumo_financeiro_pneus() is distinct from '{"mes":200,"aberto":200}'::jsonb
  or exists(select from public.coletas) or exists(select id from public.itens_coleta)
  or exists(select from public.pneus) then raise exception 'Isolamento financeiro incorreto para usuário 2'; end if;
 
end $$;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000004"}';
do $$ begin
 if (select array_agg(numero order by numero) from public.fin_notas) is distinct from array['E6F-11','E6F-12','E6F-17','E6F-20']
  or (select count(*) from public.fin_itens)<>4
  or (select count(*) from public.fin_parcelas)<>4
  or (select count(*) from frota_acesso.notas_escopo)<>4
  or public.resumo_financeiro_pneus() is distinct from '{"mes":410,"aberto":370}'::jsonb
  or exists(select from public.coletas) or exists(select id from public.itens_coleta)
  or exists(select from public.pneus) then raise exception 'Isolamento financeiro incorreto para usuário 4'; end if;
 if public.resumo_financeiro_escopo('027',96002) is distinct from '{"mes":70,"aberto":70}'::jsonb
  or public.resumo_financeiro_escopo('027',96001) is distinct from '{"mes":140,"aberto":100}'::jsonb
  or frota_acesso.nota_visivel('a6600000-0000-4000-8000-000000000014') or frota_acesso.nota_visivel('a6600000-0000-4000-8000-000000000018') then
  raise exception 'Mistura de escopos'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 if exists(select from public.fin_notas) or exists(select from public.fin_itens)
  or exists(select from public.fin_parcelas) or exists(select from public.fin_fornecedores)
  or exists(select from public.fin_categorias) or public.resumo_financeiro_escopo('027',96001) is not null then
  raise exception 'Perfil não financeiro recebeu dados';
 end if;
end $$;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 if exists(select from public.fin_notas) or exists(select from public.fin_itens)
  or exists(select from public.fin_parcelas) or exists(select from public.fin_fornecedores)
  or exists(select from public.fin_categorias) or public.resumo_financeiro_escopo('027',96001) is not null then
  raise exception 'Perfil não financeiro recebeu dados';
 end if;
end $$;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 if exists(select from public.fin_notas) or exists(select from public.fin_itens)
  or exists(select from public.fin_parcelas) or exists(select from public.fin_fornecedores)
  or exists(select from public.fin_categorias) or public.resumo_financeiro_escopo('027',96001) is not null then
  raise exception 'Perfil não financeiro recebeu dados';
 end if;
end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6600000-0000-4000-8000-000000000001' and garagem_id=96001;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6600000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select from public.fin_notas) or exists(select from public.fin_parcelas)
  or exists(select from frota_acesso.notas_escopo)
  or public.resumo_financeiro_escopo('027',96001) is not null then raise exception 'Revogação incorreta'; end if;
end $$;
reset role;
rollback;
