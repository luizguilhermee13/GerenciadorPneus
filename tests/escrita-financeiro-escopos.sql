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
do $$ begin
 if has_function_privilege('anon','public.registrar_nota_pneu_escopo(uuid,text,integer,jsonb,jsonb,jsonb)','EXECUTE')
 or has_function_privilege('anon','public.pagar_parcela_pneu_escopo(uuid,text,integer,uuid,date)','EXECUTE')
 or has_function_privilege('authenticated','public.registrar_nota_pneu(jsonb,jsonb,jsonb)','EXECUTE')
 or has_function_privilege('authenticated','public.pagar_parcela_pneu(uuid,date)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.financeiro_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 or has_any_column_privilege('authenticated','public.fin_fornecedores','INSERT,UPDATE')
 or has_table_privilege('authenticated','public.fin_parcelas','INSERT,UPDATE,DELETE') then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ declare v_parcela uuid; begin
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000012'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Fornecedor alheio'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000022'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Categoria alheia'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99602,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Outro escopo'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','27',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Outra empresa'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',99)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Total divergente'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',99))); raise exception 'Parcelas divergentes'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100)||'{"empresa":"27"}'::jsonb,jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Empresa forjada'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100,'coleta_id','a6960000-0000-4000-8000-000000000062'::uuid),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000023'::uuid,'descricao','Material','quantidade',1,'unitario',100,'coleta_item_id','a6960000-0000-4000-8000-000000000072'::uuid)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Coleta mista'; exception when invalid_parameter_value then null; end;
 if exists(select from public.fin_notas) then raise exception 'Nota parcial'; end if;
 perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100)));
 perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100)));
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000032','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Nota duplicada'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N2','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'UUID reutilizado'; exception when insufficient_privilege then null; end;
 perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000033','027',99601,jsonb_build_object('numero','E6-N2','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',40,'coleta_id','a6960000-0000-4000-8000-000000000061'::uuid),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000023'::uuid,'descricao','Material','quantidade',1,'unitario',40,'coleta_item_id','a6960000-0000-4000-8000-000000000071'::uuid)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',40)));
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000034','027',99601,jsonb_build_object('numero','E6-N3','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',40,'coleta_id','a6960000-0000-4000-8000-000000000061'::uuid),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000023'::uuid,'descricao','Material','quantidade',1,'unitario',40)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',40))); raise exception 'Cobrança consolidada conflitante'; exception when invalid_parameter_value then null; end;
 if (select count(*) from public.fin_notas)<>2 or (select count(*) from public.fin_itens)<>2
 or public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":140,"aberto":140}'::jsonb
 or exists(select from public.coletas) or exists(select id from public.itens_coleta) then raise exception 'Isolamento ou totais incorretos'; end if;
 select id into v_parcela from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031';
 begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99602,v_parcela,current_date); raise exception 'Pagamento em outro par'; exception when insufficient_privilege then null; end;
 begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,v_parcela,current_date+1); raise exception 'Data futura'; exception when invalid_parameter_value then null; end;
 begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,v_parcela,current_date-1); raise exception 'Antes da emissão'; exception when invalid_parameter_value then null; end;
 perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,v_parcela,current_date);
 perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000041','027',99601,v_parcela,current_date);
 begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000042','027',99601,v_parcela,current_date); raise exception 'Pagamento duplicado'; exception when invalid_parameter_value then null; end;
 if not exists(select from public.fin_parcelas where id=v_parcela and pago_por=auth.uid() and pago_em=current_date)
 or public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":140,"aberto":40}'::jsonb then raise exception 'Quitação incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin
 if exists(select from public.fin_notas) then raise exception 'Notas alheias'; end if;
 begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Financeiro alheio gravou'; exception when insufficient_privilege then null; end;
 perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000035','27',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000012'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000022'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100)));
 if (select count(*) from public.fin_notas)<>1 then raise exception 'Mistura de empresas'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000036','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Perfil indevido lançou'; exception when insufficient_privilege then null; end; begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000043','027',99601,'a6960000-0000-4000-8000-000000000099',current_date); raise exception 'Perfil indevido pagou'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000036','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Perfil indevido lançou'; exception when insufficient_privilege then null; end; begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000043','027',99601,'a6960000-0000-4000-8000-000000000099',current_date); raise exception 'Perfil indevido pagou'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000036','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Perfil indevido lançou'; exception when insufficient_privilege then null; end; begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000043','027',99601,'a6960000-0000-4000-8000-000000000099',current_date); raise exception 'Perfil indevido pagou'; exception when insufficient_privilege then null; end; end $$;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000036','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Perfil indevido lançou'; exception when insufficient_privilege then null; end; begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000043','027',99601,'a6960000-0000-4000-8000-000000000099',current_date); raise exception 'Perfil indevido pagou'; exception when insufficient_privilege then null; end; end $$;
reset role;
alter table frota_acesso.financeiro_gravacoes add constraint teste_falha check(id<>'a6960000-0000-4000-8000-000000000044'::uuid);
set local role authenticated;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ declare v_parcela uuid; begin
 select id into v_parcela from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000033';
 begin perform public.pagar_parcela_pneu_escopo('a6960000-0000-4000-8000-000000000044','027',99601,v_parcela,current_date); raise exception 'Falha de auditoria não bloqueou'; exception when check_violation then null; end;
 if not exists(select from public.fin_parcelas where id=v_parcela and pago_em is null) then raise exception 'Pagamento parcial'; end if;
end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6960000-0000-4000-8000-000000000001' and garagem_id=99601;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"financeiro"}}';
do $$ begin begin perform public.registrar_nota_pneu_escopo('a6960000-0000-4000-8000-000000000031','027',99601,jsonb_build_object('numero','E6-N1','serie','1','emissao',current_date,'fornecedor_id','a6960000-0000-4000-8000-000000000011'::uuid,'condicao','Prazo','total',100),jsonb_build_array(jsonb_build_object('categoria_id','a6960000-0000-4000-8000-000000000021'::uuid,'descricao','Material','quantidade',1,'unitario',100)),jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',current_date+30,'valor',100))); raise exception 'Reenvio revogado'; exception when insufficient_privilege then null; end;
 if exists(select from public.fin_notas) then raise exception 'Revogação falhou'; end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.financeiro_gravacoes)<>4 then raise exception 'Auditoria incompleta ou duplicada'; end if;
end $$;
rollback;
