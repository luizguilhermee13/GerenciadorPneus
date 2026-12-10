begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6940000-0000-4000-8000-000000000001'),('a6940000-0000-4000-8000-000000000002'),('a6940000-0000-4000-8000-000000000003'),('a6940000-0000-4000-8000-000000000004'),('a6940000-0000-4000-8000-000000000005'),('a6940000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99401),(99402);
insert into public.empresas_reformadoras(id) values(99401),(99402);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida,status_pneu) values
 ('e6-rf-A','027','99401','0000','R7','ESTOQUE','E6 Origem','275/80R22,5','PARA REFORMAR'),
 ('e6-rf-B','027','99402','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5','PARA CONSERTO'),
 ('e6-rf-C','027','99403','0000','NOVO','ESTOQUE','E6 Destino','275/80R22,5',null),
 ('e6-rf-D','27','99401','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5',null),
 ('e6-rf-E','027','99404','0000','NOVO','ESTOQUE','E6 Origem','275/80R22,5','SUCATA');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values ('027',99401,true),('027',99402,true),('27',99401,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6940000-0000-4000-8000-000000000001','027',99401,'operador',true),('a6940000-0000-4000-8000-000000000001','027',99402,'operador',true),
 ('a6940000-0000-4000-8000-000000000002','27',99401,'operador',true),('a6940000-0000-4000-8000-000000000003','027',99401,'consulta',true),
 ('a6940000-0000-4000-8000-000000000004','027',99401,'supervisor',true),('a6940000-0000-4000-8000-000000000005','027',99401,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-rf-A','027',99401),('e6-rf-B','027',99401),('e6-rf-C','027',99402),('e6-rf-D','27',99401),('e6-rf-E','027',99401);
insert into frota_acesso.garagens_transferencia values ('027',99401,'E6 Origem'),('027',99402,'E6 Destino');
insert into frota_acesso.localizacoes_estoque_escopo values ('Estoque','027',99401),('Estoque','027',99402);
insert into frota_acesso.ajuste_locais values ('Estoque','027',99401),('Estoque','027',99402);
insert into frota_acesso.reformadoras_escopo values (99401,'027',99401),(99402,'027',99402);
do $$ begin
 if has_function_privilege('anon','public.enviar_coleta_escopo(uuid,text,integer,integer,text,date,jsonb)','EXECUTE')
 or has_function_privilege('anon','public.retornar_coleta_escopo(uuid,text,integer,uuid,date,jsonb)','EXECUTE')
 or has_function_privilege('authenticated','public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb)','EXECUTE')
 or has_function_privilege('authenticated','public.receber_coleta_frota(jsonb,date,text)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.coletas_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 or has_any_column_privilege('authenticated','public.itens_coleta','INSERT,UPDATE')
 or has_column_privilege('authenticated','public.itens_coleta','valor_reforma','SELECT')
 or has_table_privilege('authenticated','public.coletas','INSERT,UPDATE,DELETE') then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare a uuid; b uuid; l jsonb; begin
 if current_date is distinct from (now() at time zone 'America/Sao_Paulo')::date then raise exception 'Data civil da fixture diverge do dia operacional.'; end if;
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',(now() at time zone 'America/Sao_Paulo')::date+1,'[{"fogo":"99401","motivo":"REFORMA"}]'::jsonb); raise exception 'Data futura aceita'; exception when invalid_parameter_value then null; end;
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99402,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Reformadora alheia'; exception when insufficient_privilege then null; end;
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99403","motivo":"CONSERTO"}]'::jsonb); raise exception 'Lote misto aceito'; exception when insufficient_privilege then null; end;
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99401","motivo":"REFORMA"}]'::jsonb); raise exception 'Duplicidade aceita'; exception when invalid_parameter_value then null; end;
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99404","motivo":"REFORMA"}]'::jsonb); raise exception 'Sucata enviada'; exception when invalid_parameter_value then null; end;
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA","preco":100}]'::jsonb); raise exception 'Preço enviado pelo operador'; exception when invalid_parameter_value then null; end;
 if exists(select from public.coletas where id='a6940000-0000-4000-8000-000000000031') or not exists(select from public.pneus where uid='e6-rf-A' and posicao='ESTOQUE') then raise exception 'Envio parcial'; end if;
 perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb);
 perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99402","motivo":"CONSERTO"},{"fogo":"99401","motivo":"REFORMA"}]'::jsonb);
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000032','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Envio pendente repetido'; exception when invalid_parameter_value then null; end;
 if (select count(id) from public.itens_coleta where id_coleta='a6940000-0000-4000-8000-000000000031')<>2
 or not exists(select from public.coletas where id='a6940000-0000-4000-8000-000000000031' and status='ABERTA')
 or (select count(*) from public.pneus where uid in ('e6-rf-A','e6-rf-B') and status_pneu='NA REFORMADORA' and posicao is null)<>2 then raise exception 'Envio inconsistente'; end if;
 select id into a from public.itens_coleta where id_coleta='a6940000-0000-4000-8000-000000000031' and numero_fogo='99401';
 select id into b from public.itens_coleta where id_coleta='a6940000-0000-4000-8000-000000000031' and numero_fogo='99402';
 l:=jsonb_build_array(jsonb_build_object('id',a,'sulco',12.5));
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000041','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,l||jsonb_build_array(jsonb_build_object('id',a,'sulco',12.5))); raise exception 'Item repetido'; exception when invalid_parameter_value then null; end;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000041','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,l||jsonb_build_array(jsonb_build_object('id','a6940000-0000-4000-8000-000000000099'::uuid,'sulco',7))); raise exception 'Item alheio aceito'; exception when insufficient_privilege then null; end;
 if not exists(select id from public.itens_coleta where id=a and status_item='NA REFORMADORA') then raise exception 'Retorno parcial'; end if;
 if public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000041','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,l)<>1 or public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000041','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,l)<>1 then raise exception 'Retorno idempotente falhou'; end if;
 if not exists(select from public.coletas where id='a6940000-0000-4000-8000-000000000031' and status='ABERTA')
 or not exists(select from public.pneus where uid='e6-rf-A' and posicao='ESTOQUE' and sulco_atual=12.5 and vida='R7' and status_pneu is null)
 or not exists(select id from public.itens_coleta where id=a and status_item='ENTREGUE' and destino_pneu='99401' and recebido_por=auth.uid()) then raise exception 'Retorno parcial incorreto'; end if;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000042','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,l); raise exception 'Item entregue novamente'; exception when invalid_parameter_value then null; end;
 l:=jsonb_build_array(jsonb_build_object('id',b,'sulco',7));
 if public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000042','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,l)<>1 then raise exception 'Retorno final falhou'; end if;
 if not exists(select from public.coletas where id='a6940000-0000-4000-8000-000000000031' and status='FINALIZADA')
 or not exists(select from public.pneus where uid='e6-rf-B' and posicao='ESTOQUE' and sulco_atual=7) then raise exception 'Fechamento incorreto'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select from public.coletas where id='a6940000-0000-4000-8000-000000000031') or exists(select id from public.itens_coleta where id_coleta='a6940000-0000-4000-8000-000000000031') then raise exception 'Coleta alheia exposta'; end if;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000043','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,'[]'); raise exception 'Operador alheio retornou'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000033','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Perfil indevido enviou'; exception when insufficient_privilege then null; end;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000043','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,'[]'); raise exception 'Perfil indevido retornou'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000033','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Perfil indevido enviou'; exception when insufficient_privilege then null; end;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000043','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,'[]'); raise exception 'Perfil indevido retornou'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000033','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Perfil indevido enviou'; exception when insufficient_privilege then null; end;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000043','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,'[]'); raise exception 'Perfil indevido retornou'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.enviar_coleta_escopo('a6940000-0000-4000-8000-000000000033','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Perfil indevido enviou'; exception when insufficient_privilege then null; end;
 begin perform public.retornar_coleta_escopo('a6940000-0000-4000-8000-000000000043','027',99401,'a6940000-0000-4000-8000-000000000031',current_date,'[]'); raise exception 'Perfil indevido retornou'; exception when insufficient_privilege then null; end;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.coletas_gravacoes)<>3 or exists(select from public.itens_coleta where id_coleta='a6940000-0000-4000-8000-000000000031' and valor_reforma is not null)
 then raise exception 'Auditoria duplicada ou preço alterado'; end if;
end $$;
update frota_acesso.vinculos set ativo=false where usuario='a6940000-0000-4000-8000-000000000001' and garagem_id=99401;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6940000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform frota_acesso.enviar_coleta('a6940000-0000-4000-8000-000000000031','027',99401,99401,'E6-994',current_date,'[{"fogo":"99401","motivo":"REFORMA"},{"fogo":"99402","motivo":"CONSERTO"}]'::jsonb); raise exception 'Reenvio revogado'; exception when insufficient_privilege then null; end;
 if exists(select from public.coletas where id='a6940000-0000-4000-8000-000000000031') then raise exception 'Revogação falhou'; end if;
end $$;
reset role;
rollback;
