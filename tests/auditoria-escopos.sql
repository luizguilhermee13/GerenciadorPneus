begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a69a0000-0000-4000-8000-000000000001'),('a69a0000-0000-4000-8000-000000000002'),('a69a0000-0000-4000-8000-000000000003'),('a69a0000-0000-4000-8000-000000000004'),('a69a0000-0000-4000-8000-000000000005'),('a69a0000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99101),(99102);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values('e6-au-A','027','99101','0000'),('e6-au-B','27','99101','0000');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99101,true),('27',99101,true),('027',99102,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a69a0000-0000-4000-8000-000000000001','027',99101,'administrador',true),('a69a0000-0000-4000-8000-000000000002','27',99101,'administrador',true),
 ('a69a0000-0000-4000-8000-000000000003','027',99101,'operador',true),('a69a0000-0000-4000-8000-000000000004','027',99101,'financeiro',true),
 ('a69a0000-0000-4000-8000-000000000005','027',99102,'administrador',true),('a69a0000-0000-4000-8000-000000000006','027',99101,'supervisor',true);
insert into frota_acesso.pneus_escopo values('e6-au-A','027',99101),('e6-au-B','27',99101);
insert into public.pneu_eventos(id,pneu_uid,empresa,fogo,responsavel,tipo,dados,observacao,ocorrido_em) values
 ('a69a0000-0000-4000-8000-000000000011','e6-au-A','027','99101','a69a0000-0000-4000-8000-000000000003','core','{"privado":"SEGREDO"}','SEGREDO','2026-01-01 10:00+00'),
 ('a69a0000-0000-4000-8000-000000000012','e6-au-B','27','99101','a69a0000-0000-4000-8000-000000000003','core','{}','SEGREDO','2026-01-01 10:00+00'),
 ('a69a0000-0000-4000-8000-000000000013','e6-au-A','027','99101','a69a0000-0000-4000-8000-000000000003','core','{}','Sem mapa','2026-01-01 10:00+00');
insert into frota_acesso.eventos_escopo values('a69a0000-0000-4000-8000-000000000011','027',99101),('a69a0000-0000-4000-8000-000000000012','27',99101);
insert into frota_acesso.transferencias(id,empresa,origem,destino,pneu_uid,fogo,responsavel,motivo,antes,depois,ocorrido_em)
values('a69a0000-0000-4000-8000-000000000021','027',99101,99102,'e6-au-A','99101','a69a0000-0000-4000-8000-000000000003','SEGREDO','{}','{}','2026-01-01 11:00+00');
insert into frota_acesso.transferencias_eventos(transferencia_id,empresa,garagem_id,lado,pneu_uid,fogo,ocorrido_em)
values('a69a0000-0000-4000-8000-000000000021','027',99101,'saida','e6-au-A','99101','2026-01-01 11:00+00'),('a69a0000-0000-4000-8000-000000000021','027',99102,'entrada','e6-au-A','99101','2026-01-01 11:00+00');
insert into frota_acesso.acessos_gravacoes(id,empresa,garagem_id,autor,alvo,pedido,antes,depois,ocorrido_em)
values('a69a0000-0000-4000-8000-000000000031','027',99101,'a69a0000-0000-4000-8000-000000000001','a69a0000-0000-4000-8000-000000000003','{"motivo":"SEGREDO"}',null,'{"ativo":true}','2026-01-01 12:00+00');
insert into frota_acesso.provisionamento_gravacoes(id,empresa,garagem_id,alvo,executor_bd,referencia,pedido,antes,depois,ocorrido_em)
values('a69a0000-0000-4000-8000-000000000041','027',99101,'a69a0000-0000-4000-8000-000000000003','SEGREDO','SEGREDO','{"acao":"habilitar"}','{}','{}','2026-01-01 12:00+00');
do $$ begin
 if has_function_privilege('anon','public.consultar_auditoria_frota_escopo(text,integer,text,timestamptz,timestamptz,integer,integer)','EXECUTE')
 or has_function_privilege('anon','frota_acesso.consultar_auditoria(text,integer,text,timestamptz,timestamptz,integer,integer)','EXECUTE')
 or has_table_privilege('authenticated','frota_acesso.acessos_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 or has_table_privilege('authenticated','frota_acesso.financeiro_gravacoes','SELECT,INSERT,UPDATE,DELETE')
 then raise exception 'Grant indevido'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99101))<>4
 or (select count(*) from public.consultar_auditoria_frota_escopo('027',99101,'transferencia'))<>1
 or not exists(select from public.consultar_auditoria_frota_escopo('027',99101,'transferencia') where acao='saida')
 or not exists(select from public.consultar_auditoria_frota_escopo('027',99101,'provisionamento') where responsavel is null and origem_responsavel='backend')
 or exists(select from public.consultar_auditoria_frota_escopo('027',99101) x where to_jsonb(x)::text like '%SEGREDO%')
 or exists(select from public.pneus) or exists(select from public.fin_notas)
 then raise exception 'Projeção indevida'; end if;
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99101,null,'2026-01-01 11:00+00','2026-01-01 12:00+00'))<>1
 or (select count(*) from public.consultar_auditoria_frota_escopo('027',99101,null,null,null,2,2))<>2
 or (select chave from public.consultar_auditoria_frota_escopo('027',99101,null,null,null,1,0)) is distinct from 'acesso:'||'a69a0000-0000-4000-8000-000000000031'::text
 then raise exception 'Filtro ou paginação incorreto'; end if;
 begin perform public.consultar_auditoria_frota_escopo('27',99101); raise exception 'Outra empresa'; exception when insufficient_privilege then null; end;
 begin perform public.consultar_auditoria_frota_escopo('027',99102); raise exception 'Outra garagem'; exception when insufficient_privilege then null; end;
 begin perform public.consultar_auditoria_frota_escopo('027',99101,'inexistente'); raise exception 'Filtro aceito'; exception when invalid_parameter_value then null; end;
end $$;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('27',99101))<>1
 then raise exception 'Empresa alheia'; end if;
end $$;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99102))<>1
 or not exists(select from public.consultar_auditoria_frota_escopo('027',99102) where acao='entrada')
 then raise exception 'Transferência vazou contraparte'; end if;
end $$;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.consultar_auditoria_frota_escopo('027',99101); raise exception 'Perfil indevido'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.consultar_auditoria_frota_escopo('027',99101); raise exception 'Perfil indevido'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.consultar_auditoria_frota_escopo('027',99101); raise exception 'Perfil indevido'; exception when insufficient_privilege then null; end;
end $$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a69a0000-0000-4000-8000-000000000001';
set local role authenticated;
set local request.jwt.claims='{"sub":"a69a0000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform frota_acesso.consultar_auditoria('027',99101,null,null,null,100,0); raise exception 'Revogação falhou'; exception when insufficient_privilege then null; end;
end $$;
reset role;
rollback;
