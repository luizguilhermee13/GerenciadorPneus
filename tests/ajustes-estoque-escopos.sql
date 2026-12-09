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
do $$ begin
 if has_function_privilege('anon','public.solicitar_ajuste_estoque_escopo(uuid,text,integer,uuid,text,text,text,text)','EXECUTE')
 or has_function_privilege('anon','public.decidir_ajuste_estoque_escopo(uuid,text,integer,boolean,text)','EXECUTE')
 or has_function_privilege('authenticated','frota_acesso.contexto_ajuste(text,integer,uuid,text,text,text)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.ajustes_estoque','INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.ajuste_locais','INSERT,UPDATE,DELETE,SELECT')
 or has_any_column_privilege('authenticated','public.pneus','UPDATE,INSERT') then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ declare linhas jsonb; begin
 select jsonb_agg(to_jsonb(s)||jsonb_build_object('fisico',case when categoria='Novos' then 0 else sistema end))
 into linhas from public.estimar_estoque_escopo('027',99201,'Estoque','275/80R22,5') s;
 perform public.registrar_conferencia_estoque_escopo('a6920000-0000-4000-8000-000000000021','027',99201,'Estoque','275/80R22,5','Falta física',linhas);
 select jsonb_agg(to_jsonb(s)||jsonb_build_object('fisico',sistema))
 into linhas from public.estimar_estoque_escopo('027',99201,'Estoque','295/80R22,5') s;
 perform public.registrar_conferencia_estoque_escopo('a6920000-0000-4000-8000-000000000022','027',99201,'Estoque','295/80R22,5','Sem divergência',linhas);
 begin perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,'a6920000-0000-4000-8000-000000000021','99201','Estoque','E6 Outro','Conferência física'); raise exception 'Destino não habilitado'; exception when insufficient_privilege then null; end;
 begin perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,'a6920000-0000-4000-8000-000000000022','99203','Estoque','E6 Prateleira','Conferência física'); raise exception 'Conferência sem divergência'; exception when invalid_parameter_value then null; end;
 perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,'a6920000-0000-4000-8000-000000000021','99201','Estoque','E6 Prateleira','Conferência física');
 perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,'a6920000-0000-4000-8000-000000000021','99201','Estoque','E6 Prateleira','Conferência física');
 begin perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000032','027',99201,'a6920000-0000-4000-8000-000000000021','99201','Estoque','E6 Prateleira','Conferência física'); raise exception 'Segunda solicitação pendente'; exception when unique_violation then null; end;
 perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000033','027',99201,'a6920000-0000-4000-8000-000000000021','99202','Estoque','E6 Prateleira','Conferência física');
 begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado'); raise exception 'Operador aprovou'; exception when insufficient_privilege then null; end;
 if (select count(*) from public.listar_ajustes_estoque_escopo('027',99201))<>2
 or not exists(select from public.pneus where uid='e6-aj-A' and posicao='ESTOQUE') then raise exception 'Solicitação alterou estoque'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$ begin
 if exists(select from public.listar_ajustes_estoque_escopo('027',99201)) then raise exception 'Operador viu solicitação alheia'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','27',99201,true,'Verificado'); raise exception 'Supervisor de outra empresa aprovou'; exception when insufficient_privilege then null; end;
 if exists(select from public.listar_ajustes_estoque_escopo('27',99201)) then raise exception 'Escopo indevido'; end if;
end $$;
reset role;
update frota_acesso.vinculos set perfil='supervisor' where usuario='a6920000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado'); raise exception 'Autoaprovação após troca de perfil'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set perfil='operador' where usuario='a6920000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado');
 perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado');
 begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,false,'Verificado'); raise exception 'Decisão alterada'; exception when invalid_parameter_value then null; end;
 begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000033','027',99201,true,'Verificado'); raise exception 'Saldo desatualizado aceito'; exception when invalid_parameter_value then null; end;
 perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000033','027',99201,false,'Verificado');
 if not exists(select from public.pneus where uid='e6-aj-A' and posicao is null and localizacao='E6 PRATELEIRA')
 or not exists(select from public.pneus where uid='e6-aj-B' and posicao='ESTOQUE')
 or not exists(select from public.listar_ajustes_estoque_escopo('027',99201) where id='a6920000-0000-4000-8000-000000000031' and estado='aprovado'
  and decisor=auth.uid() and antes->>'posicao'='ESTOQUE' and depois->>'localizacao'='E6 PRATELEIRA')
 or not exists(select from public.listar_ajustes_estoque_escopo('027',99201) where id='a6920000-0000-4000-8000-000000000033' and estado='rejeitado' and depois is null)
 then raise exception 'Ajuste ou auditoria incorretos'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000034','027',99201,'a6920000-0000-4000-8000-000000000021','99201','Estoque','E6 Prateleira','Conferência física'); raise exception 'Consulta solicitou'; exception when insufficient_privilege then null; end;
 begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado'); raise exception 'Consulta decidiu'; exception when insufficient_privilege then null; end;
 if exists(select from public.listar_ajustes_estoque_escopo('027',99201)) then raise exception 'Consulta viu fila'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true}}';
do $$ begin begin perform public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000034','027',99201,'a6920000-0000-4000-8000-000000000021','99201','Estoque','E6 Prateleira','Conferência física'); raise exception 'Financeiro solicitou'; exception when insufficient_privilege then null; end; begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado'); raise exception 'Financeiro decidiu'; exception when insufficient_privilege then null; end; end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6920000-0000-4000-8000-000000000002';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6920000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
 begin perform public.decidir_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000031','027',99201,true,'Verificado'); raise exception 'Supervisor revogado decidiu'; exception when insufficient_privilege then null; end;
 if exists(select from public.listar_ajustes_estoque_escopo('027',99201)) then raise exception 'Revogação falhou'; end if;
end $$;
reset role;
rollback;
