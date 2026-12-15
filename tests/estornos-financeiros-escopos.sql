begin;
create table auth.users(id uuid primary key);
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
do $$ begin
 if has_function_privilege('anon','public.solicitar_estorno_financeiro_escopo(uuid,text,integer,uuid,text)','EXECUTE')
 or has_function_privilege('anon','public.decidir_estorno_financeiro_escopo(uuid,text,integer,boolean,text)','EXECUTE')
 or has_function_privilege('anon','public.listar_pagamentos_ativos_escopo(text,integer,integer,integer)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.estornos_financeiros','INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.financeiro_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100)));
 perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,(select id from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031'),current_date);
 perform public.solicitar_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,'a6960000-0000-4000-8000-000000000041','Quitação registrada por engano'); perform public.solicitar_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,'a6960000-0000-4000-8000-000000000041','Quitação registrada por engano');
 begin perform public.solicitar_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000052','027',99601,'a6960000-0000-4000-8000-000000000041','Quitação registrada por engano'); raise exception 'Solicitação duplicada'; exception when invalid_parameter_value then null; end;
 begin perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,true,'Comprovante conferido'); raise exception 'Autoaprovação'; exception when insufficient_privilege then null; end;
 if public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":100,"aberto":0}'::jsonb
 or not exists(select from public.listar_pagamentos_ativos_escopo('027',99601) where pagamento_id='a6960000-0000-4000-8000-000000000041' and estorno_pendente)
 then raise exception 'Solicitação alterou saldo'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 begin perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','27',99601,true,'Comprovante conferido'); raise exception 'Outra empresa aprovou'; exception when insufficient_privilege then null; end;
 if exists(select from frota_acesso.estornos_financeiros) or exists(select from public.listar_pagamentos_ativos_escopo('27',99601)) then raise exception 'Vazamento'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin begin perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,true,'Comprovante conferido'); raise exception 'Supervisor operacional aprovou'; exception when insufficient_privilege then null; end; begin perform public.listar_pagamentos_ativos_escopo('027',99601); raise exception 'Supervisor consultou'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,false,'Comprovante conferido'); perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,false,'Comprovante conferido');
 begin perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000051','027',99601,true,'Comprovante conferido'); raise exception 'Rejeição reescrita'; exception when invalid_parameter_value then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 perform public.solicitar_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000052','027',99601,'a6960000-0000-4000-8000-000000000041','Quitação registrada por engano');
end $$;
reset role;
alter table frota_acesso.estornos_financeiros add constraint teste_falha check(id<>'a6960000-0000-4000-8000-000000000052'::uuid or estado<>'aprovado');
set local role authenticated;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 begin perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000052','027',99601,true,'Comprovante conferido'); raise exception 'Falha de trilha ignorada'; exception when check_violation then null; end;
 if public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":100,"aberto":0}'::jsonb
 then raise exception 'Estorno parcial'; end if;
end $$;
reset role;
alter table frota_acesso.estornos_financeiros drop constraint teste_falha;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000052','027',99601,true,'Comprovante conferido'); perform public.decidir_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000052','027',99601,true,'Comprovante conferido');
 if public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":100,"aberto":100}'::jsonb
 or exists(select from public.listar_pagamentos_ativos_escopo('027',99601))
 or not exists(select from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031' and pago_em is null and pago_por is null)
 then raise exception 'Estorno incorreto'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,(select id from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031'),current_date); raise exception 'Reenvio de pagamento estornado'; exception when invalid_parameter_value then null; end;
 begin perform public.solicitar_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000053','027',99601,'a6960000-0000-4000-8000-000000000041','Quitação registrada por engano'); raise exception 'Estorno repetido'; exception when invalid_parameter_value then null; end;
 perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000042','027',99601,(select id from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031'),current_date);
 if public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":100,"aberto":0}'::jsonb
 or (select count(*) from public.listar_pagamentos_ativos_escopo('027',99601))<>1
 or not exists(select from public.listar_pagamentos_ativos_escopo('027',99601) where pagamento_id='a6960000-0000-4000-8000-000000000042')
 then raise exception 'Nova quitação incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99601,'financeiro') where acao like 'estorno_%')<>4
 or exists(select from frota_acesso.estornos_financeiros) then raise exception 'Auditoria ou isolamento incorretos'; end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.financeiro_gravacoes where acao='pagamento')<>2
 or not exists(select from frota_acesso.financeiro_gravacoes where id='a6960000-0000-4000-8000-000000000041' and resultado->'depois'->>'pago_por'='a6960000-0000-4000-8000-000000000001')
 or not exists(select from frota_acesso.estornos_financeiros where id='a6960000-0000-4000-8000-000000000052' and estado='aprovado' and decisor='a6960000-0000-4000-8000-000000000006' and depois->>'pago_em' is null)
 then raise exception 'Histórico incompleto'; end if;
end $$;
rollback;
