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
do $$ begin
 if has_function_privilege('anon','public.registrar_sucata_pneu_escopo(uuid,text,integer,text,text,text,text)','EXECUTE')
 or has_function_privilege('anon','frota_acesso.registrar_sucata_escopo(uuid,text,integer,text,text,text,text)','EXECUTE')
 or has_function_privilege('authenticated','public.registrar_sucata_pneu(text,text,text,text,text,text)','EXECUTE')
 or has_function_privilege('authenticated','public.bloquear_reuso_sucata()','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.sucatas_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 or has_any_column_privilege('authenticated','public.pneu_sucatas','INSERT,UPDATE')
 or has_column_privilege('authenticated','public.pneu_sucatas','foto_url','SELECT')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000031','027',99501,'99502','analise',null,'Verificação física'); raise exception 'Pneu montado aceito'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000031','027',99501,'99503','analise',null,'Verificação física'); raise exception 'Pneu de outro par aceito'; exception when insufficient_privilege then null; end;
 f:=public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000031','027',99501,'99501','analise',null,'Verificação física');
 if public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000031','027',99501,'99501','analise',null,'Verificação física') is distinct from f then raise exception 'Reenvio falhou'; end if;
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000032','027',99501,'99501','analise',null,'Verificação física'); raise exception 'Ficha duplicada'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Operador aprovou'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','baixar',null,'Verificação física'); raise exception 'Baixa sem aprovação'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_operacao_pneu_escopo('027',99501,'99501','instalacao','a6950000-0000-4000-8000-000000000011','DE','{}',null); raise exception 'Montagem com ficha aberta'; exception when invalid_parameter_value then null; end;
 begin perform public.enviar_coleta_escopo('a6950000-0000-4000-8000-000000000041','027',99501,99501,'E6-SC',current_date,'[{"fogo":"99501","motivo":"REFORMA"}]'); raise exception 'Coleta com ficha aberta'; exception when invalid_parameter_value then null; end;
 begin perform public.transferir_pneu_escopo('a6950000-0000-4000-8000-000000000042','027',99501,99502,'99501','Teste'); raise exception 'Transferência com ficha aberta'; exception when invalid_parameter_value then null; end;
 if not exists(select id from public.pneu_sucatas where id=f and estado='analise' and criado_por=auth.uid() and not(dados?'reformas_vinculadas'))
 or exists(select from public.pneus where uid='e6-sc-A' and status_pneu='SUCATA') then raise exception 'Análise alterou cadastro ou vazou histórico'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','27',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Supervisor de outra empresa aprovou'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Supervisor de outra empresa acessou escopo alheio'; exception when insufficient_privilege then null; end;
 if exists(select id from public.pneu_sucatas) then raise exception 'Ficha alheia exposta'; end if;
end $$;
reset role;
update frota_acesso.vinculos set perfil='supervisor' where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Autoaprovação após mudança de perfil'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set perfil='operador' where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','aprovar','E6-B','Verificação física'); raise exception 'Motivo de outro par'; exception when insufficient_privilege then null; end;
 perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','aprovar','E6-A','Verificação física');
 perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','aprovar','E6-A','Verificação física');
 if not exists(select id from public.pneu_sucatas where pneu_uid='e6-sc-A' and estado='baixa_pendente' and aprovado_por=auth.uid())
 then raise exception 'Aprovação incorreta'; end if;
end $$;
reset role;
update frota_acesso.vinculos set perfil='operador' where usuario='a6950000-0000-4000-8000-000000000002';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','baixar',null,'Verificação física'); raise exception 'Aprovador executou baixa'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set perfil='supervisor' where usuario='a6950000-0000-4000-8000-000000000002';
-- Falha tardia da auditoria deve reverter a baixa.
alter table frota_acesso.sucatas_gravacoes add constraint teste_falha check(id<>'a6950000-0000-4000-8000-000000000035'::uuid);
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000035','027',99501,'99501','baixar',null,'Verificação física'); raise exception 'Falha de auditoria não bloqueou'; exception when check_violation then null; end;
 if not exists(select id from public.pneu_sucatas where pneu_uid='e6-sc-A' and estado='baixa_pendente')
 or exists(select from public.pneus where uid='e6-sc-A' and status_pneu='SUCATA') then raise exception 'Baixa parcial'; end if;
 perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','baixar',null,'Verificação física');
 perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','baixar',null,'Verificação física');
 begin perform public.registrar_operacao_pneu_escopo('027',99501,'99501','instalacao','a6950000-0000-4000-8000-000000000011','DE','{}',null); raise exception 'Montagem após baixa'; exception when invalid_parameter_value then null; end;
 if not exists(select from public.pneus where uid='e6-sc-A' and status_pneu='SUCATA' and posicao='ESTOQUE')
 or not exists(select id from public.pneu_sucatas where pneu_uid='e6-sc-A' and estado='baixado' and baixado_por=auth.uid())
 or not exists(select from public.resumo_sucatas('vida') where grupo='R8' and quantidade=1)
 then raise exception 'Baixa incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000036','027',99501,'99504','analise',null,'Verificação física'); raise exception 'Perfil indevido solicitou'; exception when insufficient_privilege then null; end; begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000037','027',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Perfil indevido aprovou'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000036','027',99501,'99504','analise',null,'Verificação física'); raise exception 'Perfil indevido solicitou'; exception when insufficient_privilege then null; end; begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000037','027',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Perfil indevido aprovou'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000036','027',99501,'99504','analise',null,'Verificação física'); raise exception 'Perfil indevido solicitou'; exception when insufficient_privilege then null; end; begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000037','027',99501,'99501','aprovar','E6-A','Verificação física'); raise exception 'Perfil indevido aprovou'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.registrar_sucata_pneu_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','baixar',null,'Verificação física'); raise exception 'Reenvio revogado'; exception when insufficient_privilege then null; end;
 if exists(select id from public.pneu_sucatas) then raise exception 'Revogação falhou'; end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.sucatas_gravacoes)<>3 then raise exception 'Auditoria duplicada'; end if;
end $$;
rollback;
