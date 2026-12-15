-- Banco descartável; todas as mudanças revertidas.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6910000-0000-4000-8000-000000000001'),('a6910000-0000-4000-8000-000000000002'),('a6910000-0000-4000-8000-000000000003'),('a6910000-0000-4000-8000-000000000004'),('a6910000-0000-4000-8000-000000000005'),('a6910000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99101),(99102);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida) values
 ('e6-cf-A','027','99101','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-cf-R','027','99102','0000','R8','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-cf-B','27','99101','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-cf-C','027','99103','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5'),
 ('e6-cf-sem','027','99104','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5');
insert into public.estoque_localizacoes values('Local exclusivo B','posicao','ESTOQUE');
insert into public.estoque_conferencias(id,responsavel,localizacao,garagem,medida,observacao,linhas) values
 ('a6910000-0000-4000-8000-000000000029','a6910000-0000-4000-8000-000000000001','Estoque','Mesmo nome','275/80R22,5','Legado sem mapa','[]');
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
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values ('027',99101,true),('27',99101,true),('027',99102,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6910000-0000-4000-8000-000000000001','027',99101,'operador',true),('a6910000-0000-4000-8000-000000000001','027',99102,'operador',true),
 ('a6910000-0000-4000-8000-000000000002','27',99101,'operador',true),('a6910000-0000-4000-8000-000000000003','027',99101,'consulta',true),
 ('a6910000-0000-4000-8000-000000000004','027',99101,'supervisor',true),('a6910000-0000-4000-8000-000000000005','027',99101,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-cf-A','027',99101),('e6-cf-R','027',99101),('e6-cf-B','27',99101),('e6-cf-C','027',99102);
insert into frota_acesso.localizacoes_estoque_escopo values
 ('Estoque','027',99101),('Estoque','27',99101),('Local exclusivo B','027',99102);
insert into frota_acesso.categorias_estoque_escopo(nome,empresa,garagem_id)
select c.nome,e.empresa,e.garagem_id from public.estoque_categorias c cross join frota_acesso.escopos e
where c.nome in ('Novos','Reformados','Aguardando conserto','Meia-vida','Sucatas','Aguardando reforma');
do $$ begin
 if has_function_privilege('anon','public.registrar_conferencia_estoque_escopo(uuid,text,integer,text,text,text,jsonb)','EXECUTE')
  or has_function_privilege('anon','frota_acesso.registrar_conferencia_escopo(uuid,text,integer,text,text,text,jsonb)','EXECUTE')
  or has_function_privilege('authenticated','public.registrar_conferencia_estoque(uuid,text,text,text,text,jsonb)','EXECUTE')
  or has_table_privilege('authenticated','public.estoque_conferencias','INSERT,UPDATE,DELETE')
  or has_table_privilege('authenticated','frota_acesso.conferencias_escopo','INSERT,UPDATE,DELETE')
  or has_any_column_privilege('authenticated','public.pneus','INSERT,UPDATE') then
  raise exception 'Superfície de escrita indevida';
 end if;
 if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace where n.nspname='public'
  and p.prosecdef and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
  raise exception 'Definer público executável'; end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$
declare contagem jsonb; reversa jsonb; alterada jsonb;
begin
 select jsonb_agg(to_jsonb(s)||jsonb_build_object('fisico',0,'justificativa','Contagem física') order by categoria)
 into contagem from public.estimar_estoque_escopo('027',99101,'Estoque','275/80R22,5') s;
 if (select sum(sistema) from public.estimar_estoque_escopo('027',99101,'Estoque','275/80R22,5'))<>2 then
  raise exception 'Prévia misturou escopos'; end if;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','27',99101,'Estoque','275/80R22,5','teste',contagem); raise exception 'Empresa alheia'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Local exclusivo B','275/80R22,5','teste',contagem); raise exception 'Localização alheia'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000029','027',99101,'Estoque','275/80R22,5','teste',contagem); raise exception 'Reuso de UUID legado'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste','[]'); raise exception 'Prévia vazia'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste',contagem||(contagem->0)); raise exception 'Categoria duplicada'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste',contagem||'{"categoria":"Invalida","sistema":0,"fisico":-1}'::jsonb); raise exception 'Linha inválida descartada'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste',jsonb_set(contagem,'{0,sistema}','99')); raise exception 'Saldo desatualizado'; exception when invalid_parameter_value then null; end;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste',jsonb_set(contagem,'{0,fisico}','1.5')); raise exception 'Contagem fracionária'; exception when invalid_parameter_value then null; end;
 if exists(select from public.estoque_conferencias where id='a6910000-0000-4000-8000-000000000021') then raise exception 'Falha deixou snapshot'; end if;
 perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste',contagem);
 select jsonb_agg(value order by ord desc) into reversa from jsonb_array_elements(contagem) with ordinality t(value,ord);
 perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste',reversa);
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','reenvio alterado',contagem); raise exception 'UUID reutilizado com outro conteúdo'; exception when insufficient_privilege then null; end;
 begin perform frota_acesso.registrar_conferencia_escopo('a6910000-0000-4000-8000-000000000021','027',99102,'Local exclusivo B','275/80R22,5','teste',contagem); raise exception 'Núcleo aceitou reuso em outro par'; exception when insufficient_privilege then null; end;
 if not exists(select from public.estoque_conferencias c join frota_acesso.conferencias_escopo m on m.conferencia_id=c.id
  where c.id='a6910000-0000-4000-8000-000000000021' and c.responsavel=auth.uid() and c.garagem='99101' and c.observacao='teste'
   and m.empresa='027' and m.garagem_id=99101
   and c.linhas @> '[{"categoria":"Novos","sistema":1,"fisico":0},{"categoria":"Reformados","sistema":1,"fisico":0}]')
  or (select count(*) from public.estoque_conferencias)<>1
  or (select count(*) from public.pneus where uid in ('e6-cf-A','e6-cf-R') and posicao='ESTOQUE')<>2 then
  raise exception 'Snapshot, vínculo ou saldo físico alterado indevidamente'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ declare contagem jsonb; begin
 select jsonb_agg(to_jsonb(s)||jsonb_build_object('fisico',1)) into contagem
 from public.estimar_estoque_escopo('27',99101,'Estoque','275/80R22,5') s;
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','27',99101,'Estoque','275/80R22,5','teste',contagem); raise exception 'UUID de outro operador reutilizado'; exception when insufficient_privilege then null; end;
 perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000022','27',99101,'Estoque','275/80R22,5','B',contagem);
 if (select array_agg(id) from public.estoque_conferencias) is distinct from array['a6910000-0000-4000-8000-000000000022'::uuid] then
  raise exception 'Histórico de outra empresa exposto'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000023','027',99101,'Estoque','275/80R22,5','teste','[]'); raise exception 'Perfil indevido gravou'; exception when insufficient_privilege then null; end;
 if (select array_agg(id) from public.estoque_conferencias) is distinct from array['a6910000-0000-4000-8000-000000000021'::uuid] then raise exception 'Leitura autorizada perdida'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000023','027',99101,'Estoque','275/80R22,5','teste','[]'); raise exception 'Perfil indevido gravou'; exception when insufficient_privilege then null; end;
 if (select array_agg(id) from public.estoque_conferencias) is distinct from array['a6910000-0000-4000-8000-000000000021'::uuid] then raise exception 'Leitura autorizada perdida'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000023','027',99101,'Estoque','275/80R22,5','teste','[]'); raise exception 'Perfil indevido gravou'; exception when insufficient_privilege then null; end;
 if exists(select from public.estoque_conferencias) then raise exception 'Leitura indevida'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000023','027',99101,'Estoque','275/80R22,5','teste','[]'); raise exception 'Perfil indevido gravou'; exception when insufficient_privilege then null; end;
 if exists(select from public.estoque_conferencias) then raise exception 'Leitura indevida'; end if;
end $$;
reset role;
do $$ begin
 if (select count(*) from frota_acesso.conferencias_escopo where conferencia_id in ('a6910000-0000-4000-8000-000000000021','a6910000-0000-4000-8000-000000000022'))<>2
   or (select count(*) from public.estoque_conferencias where id in ('a6910000-0000-4000-8000-000000000021','a6910000-0000-4000-8000-000000000022'))<>2 then
   raise exception 'Gravação parcial'; end if;
end $$;
update frota_acesso.vinculos set ativo=false where usuario='a6910000-0000-4000-8000-000000000001' and garagem_id=99101;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6910000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_conferencia_estoque_escopo('a6910000-0000-4000-8000-000000000021','027',99101,'Estoque','275/80R22,5','teste','[]'); raise exception 'Vínculo revogado aceito'; exception when insufficient_privilege then null; end;
 if exists(select from public.estoque_conferencias) then raise exception 'Histórico acessível após revogação'; end if;
end $$;
reset role;
rollback;
