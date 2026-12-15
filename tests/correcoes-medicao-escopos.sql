begin;
create table auth.users(id uuid primary key);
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
create temp table teste_medicoes(k text primary key,id uuid not null);
grant all on teste_medicoes to authenticated;
do $$ begin
 if has_function_privilege('anon','public.solicitar_correcao_medicao_escopo(uuid,text,integer,uuid,jsonb,text)','EXECUTE')
 or has_function_privilege('anon','public.decidir_correcao_medicao_escopo(uuid,text,integer,boolean,text)','EXECUTE')
 or has_function_privilege('authenticated','frota_acesso.validar_correcao(text,integer,uuid)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.correcoes_medicao','INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.revisoes_medicao','SELECT,INSERT,UPDATE,DELETE')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
insert into teste_medicoes values('s1',public.registrar_operacao_pneu_escopo('027',99501,'99502','sulco','a6950000-0000-4000-8000-000000000011','DD','{"mm":8,"km":1000}',null));
do $$ begin
 begin perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,(select id from teste_medicoes where k='s1'),'{"mm":-1}'::jsonb,'Erro de digitação'); raise exception 'Sulco negativo'; exception when invalid_parameter_value then null; end;
 begin perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,(select id from teste_medicoes where k='s1'),'{"mm":7,"km":1}'::jsonb,'Erro de digitação'); raise exception 'KM indevido'; exception when invalid_parameter_value then null; end;
 perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,(select id from teste_medicoes where k='s1'),'{"mm":7}'::jsonb,'Erro de digitação'); perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,(select id from teste_medicoes where k='s1'),'{"mm":7}'::jsonb,'Erro de digitação');
 begin perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,true,'Conferido fisicamente'); raise exception 'Operador aprovou'; exception when insufficient_privilege then null; end;
 if not exists(select from public.pneus where uid='e6-sc-B' and sulco_atual=8) then raise exception 'Solicitação alterou cadastro'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','27',99501,true,'Conferido fisicamente'); raise exception 'Supervisor alheio aprovou'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set perfil='supervisor' where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,true,'Conferido fisicamente'); raise exception 'Autoaprovação'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set perfil='operador' where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,true,'Conferido fisicamente'); perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,true,'Conferido fisicamente');
 begin perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000051','027',99501,false,'Conferido fisicamente'); raise exception 'Decisão reescrita'; exception when invalid_parameter_value then null; end;
 if not exists(select from public.pneus where uid='e6-sc-B' and sulco_atual=7 and km_rodada=1000)
 or not exists(select from public.medicoes_corrigidas_escopo('027',99501) where dados_originais->>'mm'='8' and dados_efetivos->>'mm'='7' and correcao_id='a6950000-0000-4000-8000-000000000051')
 then raise exception 'Correção incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
insert into teste_medicoes values('c1',public.registrar_operacao_pneu_escopo('027',99501,'99502','calibragem','a6950000-0000-4000-8000-000000000011','DD','{"antes":90,"depois":100}',null));
do $$ begin perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000052','027',99501,(select id from teste_medicoes where k='c1'),'{"antes":92,"depois":101}'::jsonb,'Erro de digitação'); end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000052','027',99501,true,'Conferido fisicamente'); end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
insert into teste_medicoes values('s2',public.registrar_operacao_pneu_escopo('027',99501,'99502','sulco','a6950000-0000-4000-8000-000000000011','DD','{"mm":6}',null));
do $$ begin perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000053','027',99501,(select id from teste_medicoes where k='s2'),'{"mm":5}'::jsonb,'Erro de digitação'); end $$;
insert into teste_medicoes values('s3',public.registrar_operacao_pneu_escopo('027',99501,'99502','sulco','a6950000-0000-4000-8000-000000000011','DD','{"mm":6}',null));
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000053','027',99501,true,'Conferido fisicamente'); raise exception 'Medição posterior sobrescrita'; exception when invalid_parameter_value then null; end;
 perform public.decidir_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000053','027',99501,false,'Conferido fisicamente');
 if not exists(select from public.pneus where uid='e6-sc-B' and sulco_atual=6) then raise exception 'Cadastro sobrescrito'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
 if not exists(select from public.medicoes_corrigidas_escopo('027',99501) where correcao_id='a6950000-0000-4000-8000-000000000052' and dados_efetivos->>'antes'='92')
 or exists(select from public.medicoes_corrigidas_escopo('27',99501))
 or exists(select from frota_acesso.correcoes_medicao where estado='rejeitado') then raise exception 'Leitura incorreta'; end if;
 begin perform public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000054','027',99501,(select id from teste_medicoes where k='s3'),'{"mm":4}'::jsonb,'Erro de digitação'); raise exception 'Consulta solicitou'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true}}';
do $$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99501,'operacao') where acao like 'correcao_%')<>6 then raise exception 'Auditoria incompleta'; end if;
end $$;
reset role;
rollback;
