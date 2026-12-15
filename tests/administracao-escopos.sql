begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6980000-0000-4000-8000-000000000001'),('a6980000-0000-4000-8000-000000000002'),('a6980000-0000-4000-8000-000000000003'),('a6980000-0000-4000-8000-000000000004'),('a6980000-0000-4000-8000-000000000005'),('a6980000-0000-4000-8000-000000000006'),('a6980000-0000-4000-8000-000000000007'),('a6980000-0000-4000-8000-000000000008'),('a6980000-0000-4000-8000-000000000009');
insert into public.garagens(id) values(99801),(99802);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values('e6-ad-A','027','99801','0000'),('e6-ad-B','27','99801','0000');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99801,true),('27',99801,true),('027',99802,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6980000-0000-4000-8000-000000000001','027',99801,'administrador',true),('a6980000-0000-4000-8000-000000000002','27',99801,'administrador',true),
 ('a6980000-0000-4000-8000-000000000003','027',99801,'administrador',true),('a6980000-0000-4000-8000-000000000004','027',99801,'operador',true),
 ('a6980000-0000-4000-8000-000000000004','27',99801,'consulta',true),('a6980000-0000-4000-8000-000000000007','027',99802,'consulta',true);
insert into frota_acesso.usuarios_habilitados values
 ('a6980000-0000-4000-8000-000000000005','027',99801,true),('a6980000-0000-4000-8000-000000000006','027',99801,false),('a6980000-0000-4000-8000-000000000008','27',99801,true);
insert into frota_acesso.pneus_escopo values('e6-ad-A','027',99801),('e6-ad-B','27',99801);
do $$ begin
 if has_function_privilege('anon','public.alterar_vinculo_frota_escopo(uuid,text,integer,uuid,text,boolean,bigint,text)','EXECUTE')
 or has_function_privilege('anon','public.listar_usuarios_frota_escopo(text,integer,integer,integer)','EXECUTE')
 or has_function_privilege('anon','public.meus_vinculos_frota()','EXECUTE')
 or has_any_column_privilege('authenticated','frota_acesso.vinculos','INSERT,UPDATE')
 or has_table_privilege('authenticated','frota_acesso.vinculos','DELETE')
 or has_table_privilege('authenticated','frota_acesso.usuarios_habilitados','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.acessos_gravacoes','SELECT,INSERT,UPDATE,DELETE') then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6980000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select count(*) from public.listar_usuarios_frota_escopo('027',99801))<>5
 or exists(select from public.listar_usuarios_frota_escopo('027',99801) where usuario in ('a6980000-0000-4000-8000-000000000002','a6980000-0000-4000-8000-000000000007','a6980000-0000-4000-8000-000000000008','a6980000-0000-4000-8000-000000000009'))
 or exists(select from public.pneus) then raise exception 'Admin recebeu dados indevidos'; end if;
 begin perform public.listar_usuarios_frota_escopo('27',99801); raise exception 'Listagem alheia'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000001','operador',true,0,'Acesso autorizado'); raise exception 'Autoalteração'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000003','consulta',false,1,'Acesso autorizado'); raise exception 'Alterou outro administrador'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000005','administrador',true,0,'Acesso autorizado'); raise exception 'Criou administrador'; exception when invalid_parameter_value then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000006','operador',true,0,'Acesso autorizado'); raise exception 'Conta não habilitada'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000008','operador',true,0,'Acesso autorizado'); raise exception 'Conta de outro par'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000009','operador',true,0,'Acesso autorizado'); raise exception 'Conta sem habilitação'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','27',99801,'a6980000-0000-4000-8000-000000000008','operador',true,0,'Acesso autorizado'); raise exception 'Par alheio'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99802,'a6980000-0000-4000-8000-000000000007','operador',true,1,'Acesso autorizado'); raise exception 'Garagem alheia'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000004','financeiro',true,1,'Acesso autorizado'); raise exception 'Trocou perfil legado sem habilitação'; exception when insufficient_privilege then null; end;
 if public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000005','operador',true,0,'Acesso autorizado')<>1 or public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000005','operador',true,0,'Acesso autorizado')<>1 then raise exception 'Criação ou reenvio incorreto'; end if;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000005','consulta',true,0,'Acesso autorizado'); raise exception 'UUID reutilizado'; exception when insufficient_privilege then null; end;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000032','027',99801,'a6980000-0000-4000-8000-000000000005','consulta',true,0,'Acesso autorizado'); raise exception 'Revisão antiga'; exception when invalid_parameter_value then null; end;
 if public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000032','027',99801,'a6980000-0000-4000-8000-000000000005','consulta',true,1,'Acesso autorizado')<>2 then raise exception 'Alteração incorreta'; end if;
 if public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000033','027',99801,'a6980000-0000-4000-8000-000000000004','operador',false,1,'Acesso autorizado')<>2 then raise exception 'Revogação legada incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6980000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select count(*) from public.meus_vinculos_frota())<>1 or not exists(select from public.meus_vinculos_frota() where perfil='consulta' and revisao=2)
 or not exists(select from public.pneus where uid='e6-ad-A') or exists(select from public.pneus where uid='e6-ad-B') then raise exception 'Novo vínculo incorreto'; end if;
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000034','027',99801,'a6980000-0000-4000-8000-000000000006','operador',true,0,'Acesso autorizado'); raise exception 'Consulta escalou privilégios'; exception when insufficient_privilege then null; end;
 begin perform public.listar_usuarios_frota_escopo('027',99801); raise exception 'Consulta listou usuários'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6980000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if exists(select from public.meus_vinculos_frota() where empresa='027') or not exists(select from public.meus_vinculos_frota() where empresa='27')
 or exists(select from public.pneus where uid='e6-ad-A') or not exists(select from public.pneus where uid='e6-ad-B') then raise exception 'Revogação cruzou escopos'; end if;
end $$;
reset role;
alter table frota_acesso.acessos_gravacoes add constraint teste_falha check(id<>'a6980000-0000-4000-8000-000000000035'::uuid);
set local role authenticated;
set local request.jwt.claims='{"sub":"a6980000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000035','027',99801,'a6980000-0000-4000-8000-000000000005','financeiro',true,2,'Acesso autorizado'); raise exception 'Falha de trilha não bloqueou'; exception when check_violation then null; end;
 if not exists(select from public.listar_usuarios_frota_escopo('027',99801) where usuario='a6980000-0000-4000-8000-000000000005' and perfil='consulta' and revisao=2) then raise exception 'Alteração parcial'; end if;
 if public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000036','027',99801,'a6980000-0000-4000-8000-000000000005','consulta',false,2,'Acesso autorizado')<>3 then raise exception 'Revogação incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6980000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if exists(select from public.meus_vinculos_frota()) or exists(select from public.pneus) then raise exception 'Revogação não aplicada'; end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.acessos_gravacoes)<>4
 or not exists(select from frota_acesso.acessos_gravacoes where id='a6980000-0000-4000-8000-000000000031' and antes is null and depois->>'perfil'='operador')
 or not exists(select from frota_acesso.acessos_gravacoes where id='a6980000-0000-4000-8000-000000000036' and antes->>'ativo'='true' and depois->>'ativo'='false')
 then raise exception 'Auditoria incorreta'; end if;
end $$;
update frota_acesso.vinculos set ativo=false where usuario='a6980000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6980000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin begin perform public.alterar_vinculo_frota_escopo('a6980000-0000-4000-8000-000000000031','027',99801,'a6980000-0000-4000-8000-000000000005','operador',true,0,'Acesso autorizado'); raise exception 'Administrador revogado reexecutou'; exception when insufficient_privilege then null; end; begin perform public.listar_usuarios_frota_escopo('027',99801); raise exception 'Administrador revogado listou'; exception when insufficient_privilege then null; end; end $$;
reset role;
rollback;
