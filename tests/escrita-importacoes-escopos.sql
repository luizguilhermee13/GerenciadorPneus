begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6970000-0000-4000-8000-000000000001'),('a6970000-0000-4000-8000-000000000002'),('a6970000-0000-4000-8000-000000000003'),('a6970000-0000-4000-8000-000000000004'),('a6970000-0000-4000-8000-000000000005'),('a6970000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99701),(99702);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,posicao,garagem) values('e6-im-A','027','99701','0000','DE','E6 Origem'),('e6-im-B','27','99701','0000','DE','E6 Origem');
insert into public.carros(id,numero_carro,garagem_nome,status) values('a6970000-0000-4000-8000-000000000011','99701','E6 Origem','ATIVO'),('a6970000-0000-4000-8000-000000000012','99702','E6 Origem','ATIVO');
insert into public.pneu_montagens values('e6-im-A','a6970000-0000-4000-8000-000000000011','DE'),('e6-im-B','a6970000-0000-4000-8000-000000000012','DE');
insert into public.fin_fornecedores(id,nome,criado_por) values('a6970000-0000-4000-8000-000000000021','E6 IM fornecedor','a6970000-0000-4000-8000-000000000003');
insert into public.fin_categorias(id,nome,grupo) values('a6970000-0000-4000-8000-000000000022','E6 IM material','material');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99701,true),('027',99702,true),('27',99701,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6970000-0000-4000-8000-000000000001','027',99701,'operador',true),('a6970000-0000-4000-8000-000000000002','027',99701,'supervisor',true),
 ('a6970000-0000-4000-8000-000000000003','027',99701,'financeiro',true),('a6970000-0000-4000-8000-000000000004','27',99701,'operador',true),('a6970000-0000-4000-8000-000000000005','027',99701,'consulta',true);
insert into frota_acesso.garagens_transferencia values('027',99701,'E6 Origem'),('27',99701,'E6 Origem');
insert into frota_acesso.localizacoes_estoque_escopo values('Estoque','027',99701),('Estoque','27',99701);
insert into frota_acesso.ajuste_locais values('Estoque','027',99701),('Estoque','27',99701);
insert into frota_acesso.pneus_escopo values('e6-im-A','027',99701),('e6-im-B','27',99701);
insert into frota_acesso.carros_escopo values('a6970000-0000-4000-8000-000000000011','027',99701),('a6970000-0000-4000-8000-000000000012','27',99701);
insert into frota_acesso.fornecedores_fin_escopo values('a6970000-0000-4000-8000-000000000021','027',99701);
insert into frota_acesso.categorias_fin_escopo values('a6970000-0000-4000-8000-000000000022','027',99701);
do $$ begin
 if has_function_privilege('anon','public.importar_lote_frota_escopo(uuid,text,integer,text,text,jsonb)','EXECUTE')
 or has_function_privilege('anon','public.reverter_lote_frota_escopo(uuid,text,integer,text)','EXECUTE')
 or has_function_privilege('authenticated','public.importar_lote_frota(text,text,jsonb)','EXECUTE')
 or has_function_privilege('authenticated','frota_acesso.marcar_cadastro_importado()','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.importacoes_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.importacoes_linhas','SELECT,INSERT,UPDATE,DELETE')
 or has_column_privilege('authenticated','public.frota_importacoes','assinatura','SELECT')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare v_med jsonb; begin
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99702,'pneus','e6.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); raise exception 'Garagem indevida'; exception when insufficient_privilege then null; end;
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb||'[{"empresa":"27","fogo":"099702"}]'::jsonb); raise exception 'Lote misto'; exception when insufficient_privilege then null; end;
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb||'[{"empresa":"027","fogo":"99701"}]'::jsonb); raise exception 'Cadastro duplicado'; exception when invalid_parameter_value then null; end;
 if exists(select id from public.frota_importacoes) or exists(select from public.pneus where uid='027-099701') then raise exception 'Importação parcial'; end if;
 perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb);
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000032','027',99701,'pneus','outro.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); raise exception 'Lote duplicado'; exception when invalid_parameter_value then null; end;
 perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000032','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099702","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb);
 perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000033','027',99701,'carros','e6.csv','[{"empresa":"027","prefixo":"099701","ano":"2020"}]'::jsonb);
 v_med:=jsonb_build_object('empresa','027','fogo','99701','prefixo','99701','posicao','DE','data',(now() at time zone 'America/Sao_Paulo')::date);
 perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000034','027',99701,'sulco','e6.csv',jsonb_build_array(v_med||'{"mm":"7.5"}'::jsonb));
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000035','027',99701,'sulco','e6.csv',jsonb_build_array(v_med||'{"mm":7.5}'::jsonb)); raise exception 'Medição repetida'; exception when invalid_parameter_value then null; end;
 perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000035','027',99701,'calibragem','e6.csv',jsonb_build_array(v_med||'{"antes":99,"depois":110}'::jsonb));
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000036','027',99701,'notas','e6.csv','[]'); raise exception 'Operador importou notas'; exception when insufficient_privilege then null; end;
 begin perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'Cadastro importado incorretamente'); raise exception 'Operador reverteu'; exception when insufficient_privilege then null; end;
 if not exists(select from public.pneus where uid='027-099701' and "Nr Pneu"='099701' and dot='0010' and garagem='E6 Origem')
 or not exists(select from public.carros where numero_carro='099701')
 or not exists(select from public.pneus where uid='e6-im-A' and sulco_atual=7.5)
 or (select count(id) from public.frota_importacoes)<>5 then raise exception 'Importação inconsistente'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ declare v_nota jsonb; begin
 v_nota:=jsonb_build_array(jsonb_build_object('empresa','027','numero','E6-IM-NF','serie','01','emissao',(now() at time zone 'America/Sao_Paulo')::date,'vencimento',(now() at time zone 'America/Sao_Paulo')::date+30,'fornecedor','E6 IM fornecedor','categoria','E6 IM material','descricao','Material','quantidade','1','unitario','20','total','20','condicao','Prazo'));
 perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000036','027',99701,'notas','e6.csv',v_nota);
 if (select count(id) from public.frota_importacoes)<>1 or not exists(select from public.fin_notas where numero='E6-IM-NF' and total=20) then raise exception 'Importação financeira incorreta'; end if;
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000037','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099703","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); raise exception 'Financeiro importou pneus'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select id from public.frota_importacoes) then raise exception 'Lotes alheios'; end if;
 begin perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','27',99701,'Cadastro importado incorretamente'); raise exception 'Outra empresa reverteu'; exception when insufficient_privilege then null; end;
end $$;
reset role;
-- Simular alteração e restauração: mesmo snapshot não deve permitir reversão.
update public.pneus set marca='Mudança' where uid='027-099702';
update public.pneus set marca=null where uid='027-099702';
update frota_acesso.vinculos set perfil='supervisor' where usuario='a6970000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'Cadastro importado incorretamente'); raise exception 'Autoaprovação'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set perfil='operador' where usuario='a6970000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000032','027',99701,'Cadastro importado incorretamente'); raise exception 'Cadastro alterado revertido'; exception when invalid_parameter_value then null; end;
 begin perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000034','027',99701,'Cadastro importado incorretamente'); raise exception 'Medição excluída'; exception when invalid_parameter_value then null; end;
 begin perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000036','027',99701,'Cadastro importado incorretamente'); raise exception 'Nota excluída'; exception when invalid_parameter_value then null; end;
 perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'Cadastro importado incorretamente'); perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'Cadastro importado incorretamente');
 perform public.reverter_lote_frota_escopo('a6970000-0000-4000-8000-000000000033','027',99701,'Cadastro importado incorretamente');
 if exists(select from public.pneus where uid='027-099701') or exists(select from public.carros where numero_carro='099701')
 or not exists(select from public.pneus where uid='027-099702') or (select count(id) from public.frota_importacoes)<>5 then raise exception 'Reversão incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000031','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); raise exception 'Reenvio de lote revertido'; exception when insufficient_privilege then null; end;
 begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000037','027',99701,'pneus','novo.csv','[{"empresa":"027","fogo":"099701","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); raise exception 'Identidade revertida reutilizada'; exception when invalid_parameter_value then null; end;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.importacoes_gravacoes)<>6
 or (select count(*) from frota_acesso.importacoes_gravacoes where revertido_em is not null)<>2
 or (select count(*) from frota_acesso.importacoes_linhas)<>6 then raise exception 'Trilha incorreta'; end if;
end $$;
update frota_acesso.vinculos set ativo=false where usuario='a6970000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.importar_lote_frota_escopo('a6970000-0000-4000-8000-000000000038','027',99701,'pneus','e6.csv','[{"empresa":"027","fogo":"099704","dot":"0010","vida":"NOVO","medida":"275/80R22,5"}]'::jsonb); raise exception 'Vínculo revogado'; exception when insufficient_privilege then null; end;
 if exists(select id from public.frota_importacoes) then raise exception 'Revogação falhou'; end if;
end $$;
reset role;
rollback;
