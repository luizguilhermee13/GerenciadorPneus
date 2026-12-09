begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6930000-0000-4000-8000-000000000001'),('a6930000-0000-4000-8000-000000000002'),('a6930000-0000-4000-8000-000000000003'),('a6930000-0000-4000-8000-000000000004'),('a6930000-0000-4000-8000-000000000005'),('a6930000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99301),(99302),(99303);
insert into public.carros(id,garagem_nome) values('a6930000-0000-4000-8000-000000000011','E6 Origem');
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida,status_pneu) values
 ('e6-tr-A','027','99301','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5',null),
 ('e6-tr-B','027','99302','0000','NOVO','DD','E6 Origem','275/80R22,5',null),
 ('e6-tr-C','027','99303','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5','SUCATA'),
 ('e6-tr-D','027','99304','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5',null),
 ('e6-tr-E','27','99301','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5',null);
insert into public.pneu_montagens values('e6-tr-B','a6930000-0000-4000-8000-000000000011','DD');
insert into public.pneu_eventos(id,pneu_uid,empresa,fogo,responsavel,tipo,dados,observacao)
 values('a6930000-0000-4000-8000-000000000021','e6-tr-A','027','99301','a6930000-0000-4000-8000-000000000001','core','{"core":true}','Histórico anterior');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values ('027',99301,true),('027',99302,true),('027',99303,true),('27',99301,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6930000-0000-4000-8000-000000000001','027',99301,'operador',true),('a6930000-0000-4000-8000-000000000001','027',99302,'operador',true),
 ('a6930000-0000-4000-8000-000000000002','027',99301,'operador',true),('a6930000-0000-4000-8000-000000000003','027',99302,'consulta',true),
 ('a6930000-0000-4000-8000-000000000004','027',99301,'supervisor',true),('a6930000-0000-4000-8000-000000000004','027',99302,'supervisor',true),
 ('a6930000-0000-4000-8000-000000000005','27',99301,'operador',true),('a6930000-0000-4000-8000-000000000006','027',99301,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-tr-A','027',99301),('e6-tr-B','027',99301),('e6-tr-C','027',99301),('e6-tr-D','027',99301),('e6-tr-E','27',99301);
insert into frota_acesso.carros_escopo values('a6930000-0000-4000-8000-000000000011','027',99301);
insert into frota_acesso.eventos_escopo values('a6930000-0000-4000-8000-000000000021','027',99301);
insert into frota_acesso.garagens_transferencia values ('027',99301,'E6 Origem'),('027',99302,'E6 Destino');
insert into frota_acesso.localizacoes_estoque_escopo values ('Estoque','027',99301),('Estoque','027',99302);
insert into frota_acesso.ajuste_locais values ('Estoque','027',99301),('Estoque','027',99302);
insert into frota_acesso.categorias_estoque_escopo values ('Novos','027',99301),('Novos','027',99302);
do $$ begin
 if has_function_privilege('anon','public.transferir_pneu_escopo(uuid,text,integer,integer,text,text)','EXECUTE')
 or has_function_privilege('anon','frota_acesso.transferir_pneu(uuid,text,integer,integer,text,text)','EXECUTE')
 or has_function_privilege('anon','public.listar_transferencias_escopo(text,integer,integer,integer)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.transferencias','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.garagens_transferencia','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.transferencias_eventos','INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.pneus_escopo','UPDATE')
 or has_any_column_privilege('authenticated','public.pneus','UPDATE,INSERT') then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99301','Remanejamento'); raise exception 'Operador sem destino transferiu'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99301','Remanejamento'); raise exception 'Supervisor transferiu'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99303,'99301','Remanejamento'); raise exception 'Destino não autorizado'; exception when insufficient_privilege then null; end;
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','27',99301,99302,'99301','Remanejamento'); raise exception 'Outra empresa'; exception when insufficient_privilege then null; end;
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99302','Remanejamento'); raise exception 'Pneu montado transferido'; exception when invalid_parameter_value then null; end;
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99303','Remanejamento'); raise exception 'Pneu sucateado transferido'; exception when invalid_parameter_value then null; end;
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99301,'99301','Remanejamento'); raise exception 'Origem igual ao destino'; exception when invalid_parameter_value then null; end;
 perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99301','Remanejamento');
 perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99301','Remanejamento');
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99301','Motivo alterado'); raise exception 'UUID reutilizado'; exception when insufficient_privilege then null; end;
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000032','027',99301,99302,'99301','Remanejamento'); raise exception 'Pneu transferido novamente da origem antiga'; exception when insufficient_privilege then null; end;
 if (select count(*) from public.listar_transferencias_escopo('027',99301))<>1
 or (select count(*) from public.listar_transferencias_escopo('027',99302))<>1
 or not exists(select from frota_acesso.pneus_escopo where pneu_uid='e6-tr-A' and garagem_id=99302)
 or not exists(select from public.pneus where uid='e6-tr-A' and garagem='E6 Destino')
 or not exists(select from frota_acesso.eventos_escopo where evento_id='a6930000-0000-4000-8000-000000000021' and garagem_id=99301)
 then raise exception 'Transferência ou histórico inconsistente'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select from public.pneus where uid='e6-tr-A')
 or exists(select from public.listar_transferencias_escopo('027',99302))
 or not exists(select from public.listar_transferencias_escopo('027',99301) where lado='saida')
 or not exists(select from public.pneu_eventos where id='a6930000-0000-4000-8000-000000000021') then raise exception 'Origem perdeu histórico ou manteve acesso atual'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ begin
 if not exists(select from public.pneus where uid='e6-tr-A')
 or exists(select from public.pneu_eventos where id='a6930000-0000-4000-8000-000000000021')
 or exists(select from public.listar_transferencias_escopo('027',99301))
 or not exists(select from public.listar_transferencias_escopo('027',99302) where lado='entrada') then raise exception 'Destino recebeu histórico indevido'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select from frota_acesso.transferencias_eventos) then raise exception 'Histórico indevido'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select from frota_acesso.transferencias_eventos) then raise exception 'Histórico indevido'; end if;
end $$;
reset role;
-- Simular falha tardia na trilha; cadastro e mapa devem ser revertidos juntos.
alter table frota_acesso.transferencias_eventos add constraint teste_falha check(transferencia_id<>'a6930000-0000-4000-8000-000000000034'::uuid);
set local role authenticated;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000034','027',99301,99302,'99304','Remanejamento'); raise exception 'Falha de trilha não rejeitada'; exception when check_violation then null; end;
 if not exists(select from public.pneus where uid='e6-tr-D' and garagem='E6 Origem')
 or not exists(select from frota_acesso.pneus_escopo where pneu_uid='e6-tr-D' and garagem_id=99301)
 then raise exception 'Transferência parcial'; end if;
end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6930000-0000-4000-8000-000000000001' and garagem_id=99302;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6930000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.transferir_pneu_escopo('a6930000-0000-4000-8000-000000000031','027',99301,99302,'99301','Remanejamento'); raise exception 'Reenvio após revogação'; exception when insufficient_privilege then null; end;
 begin perform frota_acesso.transferir_pneu('a6930000-0000-4000-8000-000000000035','027',99301,99302,'99304','Remanejamento'); raise exception 'Núcleo privado ignorou revogação'; exception when insufficient_privilege then null; end;
 if exists(select from public.listar_transferencias_escopo('027',99302)) then raise exception 'Revogação não aplicada'; end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.transferencias)<>1 or (select count(*) from frota_acesso.transferencias_eventos)<>2 then
 raise exception 'Duplicação ou gravação parcial'; end if;
end $$;
rollback;
