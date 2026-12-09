begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6990000-0000-4000-8000-000000000001'),('a6990000-0000-4000-8000-000000000002'),('a6990000-0000-4000-8000-000000000003'),('a6990000-0000-4000-8000-000000000004'),('a6990000-0000-4000-8000-000000000005'),('a6990000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99901),(99902);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values('e6-pr-A','027','99901','0000'),('e6-pr-B','27','99901','0000');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99901,true),('27',99901,true),('027',99902,false);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values('a6990000-0000-4000-8000-000000000003','27',99901,'consulta',true);
insert into frota_acesso.pneus_escopo values('e6-pr-A','027',99901),('e6-pr-B','27',99901);
do $$ begin
 if has_function_privilege('anon','frota_acesso.provisionar_usuario(uuid,text,integer,uuid,text,bigint,bigint,text,text)','EXECUTE')
 or has_function_privilege('authenticated','frota_acesso.provisionar_usuario(uuid,text,integer,uuid,text,bigint,bigint,text,text)','EXECUTE')
 or has_function_privilege('service_role','frota_acesso.provisionar_usuario(uuid,text,integer,uuid,text,bigint,bigint,text,text)','EXECUTE')
 or pg_has_role('authenticated','frota_provisionador','MEMBER') or pg_has_role('service_role','frota_provisionador','MEMBER')
 or has_table_privilege('frota_provisionador','frota_acesso.vinculos','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('frota_provisionador','frota_acesso.usuarios_habilitados','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('frota_provisionador','frota_acesso.provisionamento_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role frota_provisionador;
do $$ declare r jsonb; begin
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000031','027',99901,'a6990000-0000-4000-8000-000000000099','habilitar',0,0,'CH-0063','Validação do responsável'); raise exception 'Conta inexistente'; exception when insufficient_privilege then null; end;
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000031','027',99902,'a6990000-0000-4000-8000-000000000001','administrador',0,0,'CH-0063','Validação do responsável'); raise exception 'Escopo inativo'; exception when insufficient_privilege then null; end;
 r:=frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000031','027',99901,'a6990000-0000-4000-8000-000000000001','administrador',0,0,'CH-0063','Validação do responsável');
 if r->'vinculo'->>'perfil' is distinct from 'administrador' or r->'vinculo'->>'ativo' is distinct from 'true' then raise exception 'Bootstrap incorreto'; end if;
 if frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000031','027',99901,'a6990000-0000-4000-8000-000000000001','administrador',0,0,'CH-0063','Validação do responsável') is distinct from r then raise exception 'Reenvio incorreto'; end if;
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000031','027',99901,'a6990000-0000-4000-8000-000000000002','administrador',0,0,'CH-0063','Validação do responsável'); raise exception 'UUID reutilizado'; exception when insufficient_privilege then null; end;
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000032','027',99901,'a6990000-0000-4000-8000-000000000001','desabilitar',1,1,'CH-0063','Validação do responsável'); raise exception 'Último administrador removido'; exception when invalid_parameter_value then null; end;
 perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000032','027',99901,'a6990000-0000-4000-8000-000000000002','administrador',0,0,'CH-0063','Validação do responsável');
 perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000033','027',99901,'a6990000-0000-4000-8000-000000000003','habilitar',0,0,'CH-0063','Validação do responsável');
end $$;
reset role;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6990000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000034','027',99901,'a6990000-0000-4000-8000-000000000004','administrador',0,0,'CH-0063','Validação do responsável'); raise exception 'Admin do app chamou provisionamento'; exception when insufficient_privilege then null; end;
 if not exists(select from public.listar_usuarios_frota_escopo('027',99901) where usuario='a6990000-0000-4000-8000-000000000003' and habilitado and not ativo and revisao=0)
 then raise exception 'Habilitação concedeu acesso direto ou não apareceu'; end if;
 perform public.alterar_vinculo_frota_escopo('a6990000-0000-4000-8000-000000000041','027',99901,'a6990000-0000-4000-8000-000000000003','operador',true,0,'Acesso autorizado');
end $$;
set local request.jwt.claims='{"sub":"a6990000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if not exists(select from public.pneus where uid='e6-pr-A') or not exists(select from public.pneus where uid='e6-pr-B')
 then raise exception 'Atribuição de perfil incorreta'; end if;
end $$;
reset role;
set local role frota_provisionador;
do $$ begin
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000034','027',99901,'a6990000-0000-4000-8000-000000000003','desabilitar',1,0,'CH-0063','Validação do responsável'); raise exception 'Revisão obsoleta'; exception when invalid_parameter_value then null; end;
 perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000034','027',99901,'a6990000-0000-4000-8000-000000000003','desabilitar',1,1,'CH-0063','Validação do responsável');
 perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000035','027',99901,'a6990000-0000-4000-8000-000000000001','desabilitar',1,1,'CH-0063','Validação do responsável');
 begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000036','027',99901,'a6990000-0000-4000-8000-000000000002','desabilitar',1,1,'CH-0063','Validação do responsável'); raise exception 'Último administrador removido'; exception when invalid_parameter_value then null; end;
 perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000036','027',99901,'a6990000-0000-4000-8000-000000000003','habilitar',2,2,'CH-0063','Validação do responsável');
end $$;
reset role;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6990000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if exists(select from public.meus_vinculos_frota() where empresa='027')
 or exists(select from public.pneus where uid='e6-pr-A')
 or not exists(select from public.pneus where uid='e6-pr-B') then raise exception 'Revogação ou reabilitação incorreta'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6990000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.listar_usuarios_frota_escopo('027',99901); raise exception 'Admin revogado consultou'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6990000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if not exists(select from public.listar_usuarios_frota_escopo('027',99901) where usuario='a6990000-0000-4000-8000-000000000003' and habilitado and not ativo and revisao=2) then raise exception 'Reabilitação reativou vínculo'; end if;
 perform public.alterar_vinculo_frota_escopo('a6990000-0000-4000-8000-000000000042','027',99901,'a6990000-0000-4000-8000-000000000003','consulta',true,2,'Acesso autorizado');
end $$;
reset role;
alter table frota_acesso.provisionamento_gravacoes add constraint teste_falha check(id<>'a6990000-0000-4000-8000-000000000037'::uuid);
set local role frota_provisionador;
do $$ begin begin perform frota_acesso.provisionar_usuario('a6990000-0000-4000-8000-000000000037','027',99901,'a6990000-0000-4000-8000-000000000003','desabilitar',3,3,'CH-0063','Validação do responsável'); raise exception 'Falha de trilha não bloqueou'; exception when check_violation then null; end; end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.provisionamento_gravacoes)<>6
 or not exists(select from frota_acesso.vinculos where usuario='a6990000-0000-4000-8000-000000000003' and empresa='027' and ativo and perfil='consulta' and revisao=3)
 or not exists(select from frota_acesso.usuarios_habilitados where usuario='a6990000-0000-4000-8000-000000000003' and empresa='027' and ativo and revisao=3)
 or not exists(select from frota_acesso.provisionamento_gravacoes where id='a6990000-0000-4000-8000-000000000034' and antes->'vinculo'->>'ativo'='true' and depois->'vinculo'->>'ativo'='false')
 then raise exception 'Trilha ou rollback incorreto'; end if;
end $$;
rollback;
