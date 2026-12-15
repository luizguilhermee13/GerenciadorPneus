begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6920000-0000-4000-8000-000000000001'),('a6920000-0000-4000-8000-000000000002'),('a6920000-0000-4000-8000-000000000003'),('a6920000-0000-4000-8000-000000000004'),('a6920000-0000-4000-8000-000000000005'),('a6920000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99201),(99202);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida) values
 ('e6-aj-A','027','99201','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-aj-B','027','99202','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-aj-C','27','99201','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-aj-D','027','99203','0000','NOVO','ESTOQUE','Mesmo nome','295/80R22,5');
insert into public.estoque_localizacoes values ('E6 Prateleira','localizacao','E6 PRATELEIRA'),('E6 Outro','localizacao','E6 OUTRO');
insert into auth.users values ('a6960000-0000-4000-8000-000000000001'),('a6960000-0000-4000-8000-000000000002'),('a6960000-0000-4000-8000-000000000003'),('a6960000-0000-4000-8000-000000000004'),('a6960000-0000-4000-8000-000000000005'),('a6960000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99601),(99602);
insert into public.empresas_reformadoras(id) values(99601);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values('e6-fw-A','027','99601','0000'),('e6-fw-B','27','99601','0000');
insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status) values
 ('a6960000-0000-4000-8000-000000000061','E6-FW-A',current_date,99601,99601,'FINALIZADA'),('a6960000-0000-4000-8000-000000000062','E6-FW-M',current_date,99601,99601,'FINALIZADA');
insert into public.itens_coleta(id,id_coleta,pneu_uid,empresa_pneu,numero_fogo,status_item,destino_pneu,motivo_saida) values
 ('a6960000-0000-4000-8000-000000000071','a6960000-0000-4000-8000-000000000061','e6-fw-A','027','99601','ENTREGUE','99601','REFORMA'),
 ('a6960000-0000-4000-8000-000000000072','a6960000-0000-4000-8000-000000000062','e6-fw-A','027','99601','ENTREGUE','99601','REFORMA'),
 ('a6960000-0000-4000-8000-000000000073','a6960000-0000-4000-8000-000000000062','e6-fw-B','27','99601','ENTREGUE','99601','REFORMA');
insert into public.fin_fornecedores(id,nome,criado_por) values('a6960000-0000-4000-8000-000000000011','E6 FW fornecedor A','a6960000-0000-4000-8000-000000000001'),('a6960000-0000-4000-8000-000000000012','E6 FW fornecedor B','a6960000-0000-4000-8000-000000000002');
insert into public.fin_categorias(id,nome,grupo) values
 ('a6960000-0000-4000-8000-000000000021','E6 FW material A','material'),('a6960000-0000-4000-8000-000000000022','E6 FW material B','material'),('a6960000-0000-4000-8000-000000000023','E6 FW reforma A','recapagem');
insert into auth.users values ('a6950000-0000-4000-8000-000000000001'),('a6950000-0000-4000-8000-000000000002'),('a6950000-0000-4000-8000-000000000003'),('a6950000-0000-4000-8000-000000000004'),('a6950000-0000-4000-8000-000000000005'),('a6950000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99501),(99502);
insert into public.empresas_reformadoras(id) values(99501);
insert into public.carros(id,garagem_nome,status) values('a6950000-0000-4000-8000-000000000011','E6 Origem','ATIVO');
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida) values
 ('e6-sc-A','027','99501','0000','R8','ESTOQUE','E6 Origem','275/80R22,5'),
 ('e6-sc-B','027','99502','0000','NOVO','DD','E6 Origem','275/80R22,5'),
 ('e6-sc-C','27','99501','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5'),
 ('e6-sc-D','027','99503','0000','NOVO','ESTOQUE','E6 Destino','275/80R22,5'),
 ('e6-sc-E','027','99504','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5');
insert into public.pneu_montagens values('e6-sc-B','a6950000-0000-4000-8000-000000000011','DD');
insert into public.pneu_motivos_sucata values('E6-A','Corte E6','Lateral','CORTE'),('E6-B','Outro E6','Banda','OUTRO');
insert into auth.users values ('a6980000-0000-4000-8000-000000000001'),('a6980000-0000-4000-8000-000000000002'),('a6980000-0000-4000-8000-000000000003'),('a6980000-0000-4000-8000-000000000004');
insert into public.garagens(id) values(99801),(99802);
insert into public.empresas_reformadoras(id) values(99801);
insert into public.carros(id,numero_carro,garagem_nome,status) values('a6980000-0000-4000-8000-000000000011','0998','E6 LG origem','ATIVO');
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida) values
 ('e6-lg-A','027','99801','0000','NOVO','ESTOQUE','E6 LG origem','275/80R22,5'),
 ('e6-lg-B','027','99802','0000','NOVO','ESTOQUE','E6 LG origem','275/80R22,5');
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
\ir ../supabase/propostas/etapa-6-leitura-reformadora.sql
\ir ../supabase/propostas/etapa-6-leitura-financeiro.sql
\ir ../supabase/propostas/etapa-6-leitura-relatorios.sql
\ir ../supabase/propostas/etapa-6-leitura-legados.sql
\ir ../supabase/propostas/etapa-6-escrita-operacao.sql
\ir ../supabase/propostas/etapa-6-escrita-estoque.sql
\ir ../supabase/propostas/etapa-6-ajustes-estoque.sql
\ir ../supabase/propostas/etapa-6-transferencias.sql
\ir ../supabase/propostas/etapa-6-escrita-reformadora.sql
\ir ../supabase/propostas/etapa-6-escrita-sucatas.sql
\ir ../supabase/propostas/etapa-6-escrita-financeiro.sql
\ir ../supabase/propostas/etapa-6-escrita-importacoes.sql
\ir ../supabase/propostas/etapa-6-administracao.sql
\ir ../supabase/propostas/etapa-6-provisionamento.sql
\ir ../supabase/propostas/etapa-6-auditoria.sql
\ir ../supabase/propostas/etapa-6-decisoes-sucata.sql
\ir ../supabase/propostas/etapa-6-correcoes-medicao.sql
\ir ../supabase/propostas/etapa-6-estornos-financeiros.sql
\ir ../supabase/propostas/etapa-6-consulta-sucatas.sql
\ir ../supabase/propostas/etapa-6-consultas-decisoes.sql
\ir ../supabase/propostas/etapa-6-consultas-logistica.sql
\ir ../supabase/propostas/etapa-6-consultas-painel.sql
\ir ../supabase/propostas/etapa-6-consultas-operacoes.sql
\ir ../supabase/propostas/etapa-6-catalogos-manuais.sql
\ir ../supabase/propostas/etapa-6-cadastros-individuais.sql
\ir ../supabase/propostas/etapa-6-cobrancas-coletas.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99801,true),('027',99802,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6980000-0000-4000-8000-000000000001','027',99801,'operador',true),
 ('a6980000-0000-4000-8000-000000000001','027',99802,'operador',true),
 ('a6980000-0000-4000-8000-000000000002','027',99801,'supervisor',true),
 ('a6980000-0000-4000-8000-000000000003','027',99802,'consulta',true),('a6980000-0000-4000-8000-000000000004','027',99801,'administrador',true);
insert into frota_acesso.carros_escopo values('a6980000-0000-4000-8000-000000000011','027',99801);
insert into frota_acesso.pneus_escopo values('e6-lg-A','027',99801),('e6-lg-B','027',99801);
insert into frota_acesso.garagens_transferencia values('027',99801,'E6 LG origem'),('027',99802,'E6 LG destino');
insert into frota_acesso.localizacoes_estoque_escopo values('Estoque','027',99801),('Estoque','027',99802);
insert into frota_acesso.ajuste_locais values('Estoque','027',99801),('Estoque','027',99802);
insert into frota_acesso.reformadoras_escopo values(99801,'027',99801);

insert into frota_acesso.escopos(empresa,garagem_id,ativo) values ('027',99201,true),('27',99201,true),('027',99202,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6920000-0000-4000-8000-000000000001','027',99201,'operador',true),('a6920000-0000-4000-8000-000000000002','027',99201,'supervisor',true),
 ('a6920000-0000-4000-8000-000000000003','27',99201,'supervisor',true),('a6920000-0000-4000-8000-000000000004','027',99201,'consulta',true),
 ('a6920000-0000-4000-8000-000000000005','027',99201,'operador',true),('a6920000-0000-4000-8000-000000000006','027',99201,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-aj-A','027',99201),('e6-aj-B','027',99201),('e6-aj-C','27',99201),('e6-aj-D','027',99201);
insert into frota_acesso.localizacoes_estoque_escopo values ('Estoque','027',99201),('E6 Prateleira','027',99201),('E6 Outro','027',99201);
insert into frota_acesso.ajuste_locais values ('Estoque','027',99201),('E6 Prateleira','027',99201);
insert into frota_acesso.categorias_estoque_escopo values ('Novos','027',99201);
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99601,true),('027',99602,true),('27',99601,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6960000-0000-4000-8000-000000000001','027',99601,'financeiro',true),('a6960000-0000-4000-8000-000000000001','027',99602,'financeiro',true),
 ('a6960000-0000-4000-8000-000000000002','27',99601,'financeiro',true),('a6960000-0000-4000-8000-000000000003','027',99601,'operador',true),
 ('a6960000-0000-4000-8000-000000000004','027',99601,'supervisor',true),('a6960000-0000-4000-8000-000000000005','027',99601,'administrador',true);
insert into frota_acesso.garagens_transferencia values('027',99601,'E6 Origem'),('027',99602,'E6 Destino'),('27',99601,'E6 Origem');
insert into frota_acesso.fornecedores_fin_escopo values('a6960000-0000-4000-8000-000000000011','027',99601),('a6960000-0000-4000-8000-000000000012','27',99601);
insert into frota_acesso.categorias_fin_escopo values('a6960000-0000-4000-8000-000000000021','027',99601),('a6960000-0000-4000-8000-000000000022','27',99601),('a6960000-0000-4000-8000-000000000023','027',99601);
insert into frota_acesso.reformadoras_escopo values(99601,'027',99601);
insert into frota_acesso.coletas_escopo values('a6960000-0000-4000-8000-000000000061','027',99601),('a6960000-0000-4000-8000-000000000062','027',99601);
insert into frota_acesso.fornecedores_reformadoras values('a6960000-0000-4000-8000-000000000011',99601,'027',99601);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values('a6960000-0000-4000-8000-000000000006','027',99601,'financeiro',true);
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values ('027',99501,true),('027',99502,true),('27',99501,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6950000-0000-4000-8000-000000000001','027',99501,'operador',true),('a6950000-0000-4000-8000-000000000001','027',99502,'operador',true),
 ('a6950000-0000-4000-8000-000000000002','027',99501,'supervisor',true),('a6950000-0000-4000-8000-000000000003','27',99501,'supervisor',true),
 ('a6950000-0000-4000-8000-000000000004','027',99501,'consulta',true),('a6950000-0000-4000-8000-000000000005','027',99501,'financeiro',true);
insert into frota_acesso.pneus_escopo values ('e6-sc-A','027',99501),('e6-sc-B','027',99501),('e6-sc-C','27',99501),('e6-sc-D','027',99502),('e6-sc-E','027',99501);
insert into frota_acesso.carros_escopo values('a6950000-0000-4000-8000-000000000011','027',99501);
insert into frota_acesso.garagens_transferencia values ('027',99501,'E6 Origem'),('027',99502,'E6 Destino');
insert into frota_acesso.localizacoes_estoque_escopo values ('Estoque','027',99501),('Estoque','027',99502);
insert into frota_acesso.ajuste_locais values ('Estoque','027',99501),('Estoque','027',99502);
insert into frota_acesso.reformadoras_escopo values(99501,'027',99501);
insert into frota_acesso.motivos_sucata_escopo values ('E6-A','027',99501),('E6-B','027',99502);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values('a6950000-0000-4000-8000-000000000006','027',99501,'administrador',true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6950000-0000-4000-8000-000000000003','027',99501,'supervisor',true);
update frota_acesso.vinculos set perfil='operador' where usuario='a6950000-0000-4000-8000-000000000004' and empresa='027' and garagem_id=99501;
-- Duas identidades independentes por papel para disputar a mesma ação.
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6920000-0000-4000-8000-000000000003','027',99201,'supervisor',true),
 ('a6960000-0000-4000-8000-000000000002','027',99601,'financeiro',true);
set local role authenticated;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000001"}';
do $cf$ declare linhas jsonb; begin
 select jsonb_agg(to_jsonb(s)||jsonb_build_object('fisico',case when categoria='Novos' then 0 else sistema end))
 into linhas from public.estimar_estoque_escopo('027',99201,'Estoque','275/80R22,5') s;
 perform public.registrar_conferencia_estoque_escopo('a6920000-0000-4000-8000-000000000021','027',99201,'Estoque','275/80R22,5','Falta física',linhas);
end $cf$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001"}';
do $fin$ begin
 perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100)));
 perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,(select id from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031'),current_date);
end $fin$;
reset role;
-- Identidade de ensaio com perfis distintos, sem união de capacidades.
insert into auth.users values('a6980000-0000-4000-8000-000000000005');
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6980000-0000-4000-8000-000000000005','027',99802,'consulta',true),
 ('a6980000-0000-4000-8000-000000000005','27',99501,'supervisor',true),
 ('a6980000-0000-4000-8000-000000000005','027',99601,'financeiro',true),
 ('a6980000-0000-4000-8000-000000000005','027',99801,'administrador',true);
-- Escopo independente para cobrança consolidada de dois serviços.
insert into auth.users values('a6990000-0000-4000-8000-000000000001');
insert into public.garagens(id) values(99901);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values
 ('e6-cb-A','027','099901','0000'),('e6-cb-B','027','099902','0000');
insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status) values
 ('a6990000-0000-4000-8000-000000000061','E6-FW-CONS',current_date,99901,99601,'FINALIZADA');
insert into public.itens_coleta(id,id_coleta,pneu_uid,empresa_pneu,numero_fogo,status_item,destino_pneu,motivo_saida) values
 ('a6990000-0000-4000-8000-000000000071','a6990000-0000-4000-8000-000000000061','e6-cb-A','027','099901','ENTREGUE','99901','REFORMA'),
 ('a6990000-0000-4000-8000-000000000072','a6990000-0000-4000-8000-000000000061','e6-cb-B','027','099902','ENTREGUE','99901','REFORMA');
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99901,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values('a6990000-0000-4000-8000-000000000001','027',99901,'financeiro',true);
insert into frota_acesso.garagens_transferencia values('027',99901,'E6 Cobrança');
insert into frota_acesso.pneus_escopo values('e6-cb-A','027',99901),('e6-cb-B','027',99901);
insert into frota_acesso.fornecedores_fin_escopo values('a6960000-0000-4000-8000-000000000011','027',99901);
insert into frota_acesso.categorias_fin_escopo values('a6960000-0000-4000-8000-000000000023','027',99901);
insert into frota_acesso.reformadoras_escopo values(99601,'027',99901);
insert into frota_acesso.coletas_escopo values('a6990000-0000-4000-8000-000000000061','027',99901);
insert into frota_acesso.fornecedores_reformadoras values('a6960000-0000-4000-8000-000000000011',99601,'027',99901);
commit;
