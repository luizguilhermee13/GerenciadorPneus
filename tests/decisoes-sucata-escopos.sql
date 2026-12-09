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
create temp table teste_fichas(k text primary key,id uuid not null);
grant all on teste_fichas to authenticated;
do $$ begin
 if has_function_privilege('anon','public.registrar_sucata_pneu_decisao_escopo(uuid,text,integer,text,text,text,text,uuid)','EXECUTE')
 or has_function_privilege('authenticated','public.registrar_sucata_pneu_escopo(uuid,text,integer,text,text,text,text)','EXECUTE')
 or has_function_privilege('authenticated','frota_acesso.registrar_sucata_escopo(uuid,text,integer,text,text,text,text)','EXECUTE')
 or has_any_column_privilege('authenticated','public.pneu_sucatas','INSERT,UPDATE')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 f:=public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000031','027',99501,'99501','analise',null,'Verificação física',null); insert into teste_fichas values('primeira',f);
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000032','027',99501,'99501','rejeitar',null,'Verificação física',f); raise exception 'Operador rejeitou'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000032','027',99501,'99501','cancelar',null,'Verificação física',null); raise exception 'Sem ficha'; exception when invalid_parameter_value then null; end;
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000032','027',99501,'99501','cancelar',null,'Verificação física',f);
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000032','027',99501,'99501','cancelar',null,'Verificação física',f);
 if not exists(select id from public.pneu_sucatas where id=f and estado='cancelado') then raise exception 'Cancelamento incorreto'; end if;
 f:=public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000033','027',99501,'99501','analise',null,'Verificação física',null); insert into teste_fichas values('segunda',f);
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ declare a uuid; b uuid; begin
 select id into a from teste_fichas where k='primeira'; select id into b from teste_fichas where k='segunda';
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','aprovar','E6-A','Verificação física',a); raise exception 'Aprovação antiga atingiu ficha nova'; exception when insufficient_privilege then null; end;
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000034','027',99501,'99501','aprovar','E6-A','Verificação física',b);
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 select id into f from teste_fichas where k='segunda';
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000035','027',99501,'99501','cancelar',null,'Verificação física',f); raise exception 'Operador cancelou após aprovação'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 select id into f from teste_fichas where k='segunda';
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000035','27',99501,'99501','rejeitar',null,'Verificação física',f); raise exception 'Supervisor de outra empresa rejeitou'; exception when insufficient_privilege then null; end;
end $$;
reset role;
alter table frota_acesso.sucatas_gravacoes add constraint teste_falha check(id<>'a6950000-0000-4000-8000-000000000036'::uuid);
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 select id into f from teste_fichas where k='segunda';
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000036','027',99501,'99501','rejeitar',null,'Verificação física',f); raise exception 'Falha de trilha ignorada'; exception when check_violation then null; end;
 if not exists(select id from public.pneu_sucatas where id=f and estado='baixa_pendente') then raise exception 'Rejeição parcial'; end if;
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000035','027',99501,'99501','rejeitar',null,'Verificação física',f);
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000035','027',99501,'99501','rejeitar',null,'Verificação física',f);
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 if (select count(id) from public.pneu_sucatas where pneu_uid='e6-sc-A' and estado in ('rejeitado','cancelado'))<>2
 or not exists(select from public.pneus where uid='e6-sc-A' and status_pneu is null) then raise exception 'Histórico ou cadastro incorreto'; end if;
 perform public.registrar_operacao_pneu_escopo('027',99501,'99501','instalacao','a6950000-0000-4000-8000-000000000011','DE','{}',null);
 perform public.registrar_operacao_pneu_escopo('027',99501,'99501','retirada','a6950000-0000-4000-8000-000000000011','DE','{"destino":"Estoque"}',null);
 perform public.transferir_pneu_escopo('a6950000-0000-4000-8000-000000000041','027',99501,99502,'99501','Teste');
 perform public.transferir_pneu_escopo('a6950000-0000-4000-8000-000000000042','027',99502,99501,'99501','Teste');
 perform public.enviar_coleta_escopo('a6950000-0000-4000-8000-000000000043','027',99501,99501,'E6-DEC',current_date,'[{"fogo":"99501","motivo":"REFORMA"}]');
 perform public.retornar_coleta_escopo('a6950000-0000-4000-8000-000000000044','027',99501,'a6950000-0000-4000-8000-000000000043',current_date,(select jsonb_agg(jsonb_build_object('id',i.id,'sulco',7)) from public.itens_coleta i where id_coleta='a6950000-0000-4000-8000-000000000043'));
 f:=public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000037','027',99501,'99501','analise',null,'Verificação física',null); insert into teste_fichas values('terceira',f);
end $$;
reset role;
update frota_acesso.vinculos set perfil='supervisor' where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 select id into f from teste_fichas where k='terceira';
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000038','027',99501,'99501','rejeitar',null,'Verificação física',f); raise exception 'Autor rejeitou após troca de perfil'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 select id into f from teste_fichas where k='terceira';
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000038','027',99501,'99501','aprovar','E6-A','Verificação física',f);
end $$;
reset role;
update frota_acesso.vinculos set perfil='operador' where usuario='a6950000-0000-4000-8000-000000000001' and garagem_id=99501;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare f uuid; begin
 select id into f from teste_fichas where k='terceira';
 perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000039','027',99501,'99501','baixar',null,'Verificação física',f);
 begin perform public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000040','027',99501,'99501','analise',null,'Verificação física',null); raise exception 'Reabriu pneu baixado'; exception when invalid_parameter_value then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true}}';
do $$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99501,'sucata'))<>8
 or not exists(select from public.consultar_auditoria_frota_escopo('027',99501,'sucata') where acao='rejeitar')
 or not exists(select from public.consultar_auditoria_frota_escopo('027',99501,'sucata') where acao='cancelar')
 then raise exception 'Auditoria incompleta'; end if;
end $$;
reset role;
rollback;
