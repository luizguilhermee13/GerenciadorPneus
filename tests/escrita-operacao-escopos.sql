-- CI descartável. Nenhuma alteração persiste.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values ('a6900000-0000-4000-8000-000000000001'),('a6900000-0000-4000-8000-000000000002'),('a6900000-0000-4000-8000-000000000003'),('a6900000-0000-4000-8000-000000000004'),('a6900000-0000-4000-8000-000000000005'),('a6900000-0000-4000-8000-000000000006');
insert into public.garagens(id) values(99001),(99002);
insert into public.carros(id,garagem_nome,status) values
 ('a6900000-0000-4000-8000-000000000011','Garagem A','ATIVO'),('a6900000-0000-4000-8000-000000000012','Garagem B','ATIVO'),('a6900000-0000-4000-8000-000000000013','Garagem A','ATIVO');
insert into public.pneus(uid,"Emp","Nr Pneu",dot,posicao,garagem) values
 ('e6-w-A','027','99001','0000','ESTOQUE','Garagem A'),
 ('e6-w-B','27','99001','0000','ESTOQUE','Garagem A'),
 ('e6-w-C','027','99002','0000','ESTOQUE','Garagem A'),
 ('e6-w-D','027','99003','0000','ESTOQUE','Garagem B'),
 ('e6-w-sem','027','99004','0000','ESTOQUE','Garagem A');
-- Montagem inconsistente preexistente; CORE não pode contornar o vínculo.
insert into public.pneu_montagens values('e6-w-C','a6900000-0000-4000-8000-000000000012','DE');
insert into public.estoque_localizacoes values('Local exclusivo B','posicao','ESTOQUE');
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
\ir ../supabase/propostas/etapa-6-leitura-reformadora.sql
\ir ../supabase/propostas/etapa-6-leitura-financeiro.sql
\ir ../supabase/propostas/etapa-6-leitura-relatorios.sql
\ir ../supabase/propostas/etapa-6-leitura-legados.sql
\ir ../supabase/propostas/etapa-6-escrita-operacao.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values('027',99001,true),('027',99002,true),('27',99001,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6900000-0000-4000-8000-000000000001','027',99001,'operador',true),('a6900000-0000-4000-8000-000000000001','027',99002,'operador',true),
 ('a6900000-0000-4000-8000-000000000002','27',99001,'operador',true),('a6900000-0000-4000-8000-000000000003','027',99001,'consulta',true),
 ('a6900000-0000-4000-8000-000000000004','027',99001,'supervisor',true),('a6900000-0000-4000-8000-000000000005','027',99001,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-w-A','027',99001),('e6-w-B','27',99001),('e6-w-C','027',99001),('e6-w-D','027',99002);
insert into frota_acesso.carros_escopo values('a6900000-0000-4000-8000-000000000011','027',99001),('a6900000-0000-4000-8000-000000000012','027',99002),('a6900000-0000-4000-8000-000000000013','27',99001);
insert into frota_acesso.localizacoes_estoque_escopo values('Estoque','027',99001),('Local exclusivo B','027',99002);
do $$ begin
 if has_function_privilege('anon','public.registrar_operacao_pneu_escopo(text,integer,text,text,uuid,text,jsonb,text)','EXECUTE')
  or has_function_privilege('anon','frota_acesso.registrar_operacao_escopo(text,integer,text,text,uuid,text,jsonb,text)','EXECUTE')
  or has_function_privilege('authenticated','public.registrar_operacao_pneu(text,text,text,uuid,text,jsonb,text)','EXECUTE')
  or has_any_column_privilege('authenticated','public.pneus','INSERT,UPDATE')
  or has_table_privilege('authenticated','public.pneu_montagens','INSERT,UPDATE,DELETE')
  or has_table_privilege('authenticated','public.pneu_eventos','INSERT,UPDATE,DELETE')
  or has_table_privilege('authenticated','frota_acesso.eventos_escopo','INSERT,UPDATE,DELETE') then
  raise exception 'Superfície de escrita indevida';
 end if;
 if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.prosecdef and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
  raise exception 'Definer público executável';
 end if;
end $$;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$
declare e uuid;
begin
 begin perform public.registrar_operacao_pneu_escopo('27',99001,'99001','core',null,null,'{"core":true}',null); raise exception 'Empresa alheia'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99004','core',null,null,'{"core":true}',null); raise exception 'Pneu sem mapa'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','instalacao','a6900000-0000-4000-8000-000000000012','DD','{}',null); raise exception 'Montagem em outro par mesmo com dois vínculos'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','instalacao','a6900000-0000-4000-8000-000000000013','DD','{}',null); raise exception 'Veículo de outra empresa'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99002','core',null,null,'{"core":true}',null); raise exception 'CORE em montagem cruzada'; exception when insufficient_privilege then null; end;
 begin perform frota_acesso.registrar_operacao_escopo('027',99002,'99001','core',null,null,'{"core":true}',null); raise exception 'Núcleo privado aceitou par incorreto'; exception when insufficient_privilege then null; end;
 e:=public.registrar_operacao_pneu_escopo('027',99001,'99001','instalacao','a6900000-0000-4000-8000-000000000011','DD','{}',null);
 if not exists(select from frota_acesso.eventos_escopo where evento_id=e and empresa='027' and garagem_id=99001)
  or not exists(select from public.pneu_eventos where id=e and responsavel=auth.uid()) then
  raise exception 'Evento ou escopo não registrados'; end if;
 perform public.registrar_operacao_pneu_escopo('027',99001,'99001','sulco','a6900000-0000-4000-8000-000000000011','DD','{"mm":4,"km":2000}',null);
 perform public.registrar_operacao_pneu_escopo('027',99001,'99001','calibragem','a6900000-0000-4000-8000-000000000011','DD','{"antes":95,"depois":110}',null);
 perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":true}',null);
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','retirada','a6900000-0000-4000-8000-000000000011','DD','{"destino":"Local exclusivo B"}',null); raise exception 'Localização de outro par'; exception when insufficient_privilege then null; end;
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','retirada','a6900000-0000-4000-8000-000000000011','DD','{"destino":"Estoque","garagem":"Garagem B"}',null); raise exception 'Destino forjado'; exception when insufficient_privilege then null; end;
 begin
  perform public.registrar_operacao_pneu_escopo('027',99001,'99001','sulco','a6900000-0000-4000-8000-000000000011','DD','{"mm":-1}',null);
  raise exception 'Sulco inválido aceito';
 exception when invalid_parameter_value then null; end;
 -- Falha de restrição na inserção do evento deve reverter alteração anterior.
 begin
  perform public.registrar_operacao_pneu_escopo('027',99001,'99001','sulco','a6900000-0000-4000-8000-000000000011','DD','{"mm":9}',repeat('x',501));
  raise exception 'Observação inválida aceita';
 exception when check_violation then null; end;
 if (select sulco_atual from public.pneus where uid='e6-w-A') is distinct from 4::numeric
  or (select count(*) from public.pneu_eventos where pneu_uid='e6-w-A')<>4 then
  raise exception 'Falha deixou alteração parcial'; end if;
 perform public.registrar_operacao_pneu_escopo('027',99001,'99001','retirada','a6900000-0000-4000-8000-000000000011','DD','{"destino":"Estoque","garagem_id":99001}',null);
 if exists(select from public.pneu_montagens where pneu_uid='e6-w-A')
  or not exists(select from public.pneus where uid='e6-w-A' and posicao='ESTOQUE' and sulco_atual=4)
  or (select count(*) from public.pneu_eventos where pneu_uid='e6-w-A')<>5 then
  raise exception 'Retirada ou histórico incorretos'; end if;
end $$;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":false}',null); raise exception 'Perfil ou escopo indevido'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":false}',null); raise exception 'Perfil ou escopo indevido'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":false}',null); raise exception 'Perfil ou escopo indevido'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":false}',null); raise exception 'Perfil ou escopo indevido'; exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000006","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":false}',null); raise exception 'Perfil ou escopo indevido'; exception when insufficient_privilege then null; end;
end $$;
reset role;
-- Confirma que as cinco operações e seus mapas persistiram na transação.
do $$ begin
 if (select count(*) from public.pneu_eventos e join frota_acesso.eventos_escopo m on m.evento_id=e.id
  where e.pneu_uid='e6-w-A' and m.empresa='027' and m.garagem_id=99001)<>5 then
  raise exception 'Histórico sem mapa'; end if;
end $$;
update frota_acesso.vinculos set ativo=false where usuario='a6900000-0000-4000-8000-000000000001' and garagem_id=99001;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6900000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
 begin perform public.registrar_operacao_pneu_escopo('027',99001,'99001','core',null,null,'{"core":false}',null); raise exception 'Vínculo revogado'; exception when insufficient_privilege then null; end;
 if exists(select from public.pneu_eventos where pneu_uid='e6-w-A') then raise exception 'Revogação falhou'; end if;
end $$;
reset role;
rollback;
