-- Ensaio em banco descartável; nenhuma mudança persiste.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values
 ('a6200000-0000-4000-8000-000000000001'),
 ('a6200000-0000-4000-8000-000000000002'),
 ('a6200000-0000-4000-8000-000000000003'),
 ('a6200000-0000-4000-8000-000000000004'),
 ('a6200000-0000-4000-8000-000000000005');
insert into public.garagens(id) values(92001),(92002),(92003);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,garagem) values
 ('etapa6-A','027','92001','0000','Nome repetido'),
 ('etapa6-B','27','92001','0000','Nome repetido'),
 ('etapa6-C','027','92002','0000','Nome repetido'),
 ('etapa6-D','027','92003','0000','Nome repetido');
insert into public.carros(id,garagem_nome,status) values
 ('a6200000-0000-4000-8000-000000000011','Nome repetido','ATIVO'),
 ('a6200000-0000-4000-8000-000000000012','Nome repetido','ATIVO'),
 ('a6200000-0000-4000-8000-000000000013','Nome repetido','ATIVO');
-- Provar que também bloqueamos concessões de coluna legadas.
grant select (id) on public.coletas to authenticated;
grant update (marca) on public.pneus to authenticated;
grant select (id) on public.carros to anon;
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',92001,true),('27',92002,true),('027',92003,false);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6200000-0000-4000-8000-000000000001','027',92001,'consulta',true),
 ('a6200000-0000-4000-8000-000000000001','027',92003,'operador',true),
 ('a6200000-0000-4000-8000-000000000002','27',92002,'operador',true),
 ('a6200000-0000-4000-8000-000000000003','027',92001,'financeiro',true),
 ('a6200000-0000-4000-8000-000000000004','027',92001,'supervisor',true);
insert into frota_acesso.pneus_escopo values
 ('etapa6-A','027',92001),('etapa6-B','27',92002),('etapa6-D','027',92003);
insert into frota_acesso.carros_escopo values
 ('a6200000-0000-4000-8000-000000000011','027',92001),
 ('a6200000-0000-4000-8000-000000000012','27',92002);
do $$
begin
  begin
    insert into frota_acesso.pneus_escopo values ('etapa6-C','27',92002);
    raise exception 'Vínculo com empresa diferente do cadastro foi aceito';
  exception when foreign_key_violation then null;
  end;
  if has_any_column_privilege('anon','public.carros','SELECT')
     or has_any_column_privilege('authenticated','public.coletas','SELECT')
     or has_any_column_privilege('authenticated','public.pneus','UPDATE')
     or has_table_privilege('authenticated','public.pneus','INSERT,DELETE,TRUNCATE')
     or has_table_privilege('authenticated','frota_acesso.pneus_escopo','INSERT,UPDATE,DELETE')
     or has_table_privilege('authenticated','frota_acesso.carros_escopo','INSERT,UPDATE,DELETE') then
    raise exception 'Grants indevidos sobreviveram';
  end if;
  if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
    raise exception 'RPC pública acessível durante ensaio de leitura';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claims='{"sub":"a6200000-0000-4000-8000-000000000001","user_metadata":{"frota_perfil":"operador"}}';
do $$
begin
  if (select array_agg(uid order by uid) from public.pneus) is distinct from array['etapa6-A']
     or (select array_agg(id order by id) from public.carros) is distinct from array['a6200000-0000-4000-8000-000000000011'::uuid]
     or (select array_agg(id order by id) from public.garagens) is distinct from array[92001]
     or (select total from public.contagem_pneus_view) is distinct from 1::bigint
     or (select total from public.estatisticas_sulco_view) is distinct from 1::bigint then
    raise exception 'Leitura, vínculo ou agregação fora do escopo';
  end if;
  if (select count(*) from frota_acesso.pneus_escopo) <> 1
     or (select count(*) from frota_acesso.carros_escopo) <> 1 then
    raise exception 'Catálogo de mapeamento expôs outro escopo';
  end if;
  begin
    perform public.registrar_operacao_pneu('27','92001','core',null,null,'{"core":true}'::jsonb,'');
    raise exception 'RPC SECURITY DEFINER não foi bloqueada';
  exception when insufficient_privilege then null;
  end;
  begin
    perform id from public.coletas;
    raise exception 'Módulo ainda não segregado ficou exposto';
  exception when insufficient_privilege then null;
  end;
end $$;
set local request.jwt.claims='{"sub":"a6200000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$
begin
  if (select array_agg(uid order by uid) from public.pneus) is distinct from array['etapa6-B']
     or (select array_agg(id order by id) from public.carros) is distinct from array['a6200000-0000-4000-8000-000000000012'::uuid] then
    raise exception 'Operador recebeu outro escopo';
  end if;
  begin
    update public.pneus set marca='Indevido' where uid='etapa6-B';
    raise exception 'Escrita permitida no ensaio de leitura';
  exception when insufficient_privilege then null;
  end;
  begin
    update frota_acesso.pneus_escopo set garagem_id=92001 where pneu_uid='etapa6-B';
    raise exception 'Cliente alterou mapeamento';
  exception when insufficient_privilege then null;
  end;
end $$;
set local request.jwt.claims='{"sub":"a6200000-0000-4000-8000-000000000003","app_metadata":{"frota_operador":true}}';
do $$
begin
  if exists(select from public.pneus) or exists(select from public.carros) or exists(select from public.garagens)
     or (select total from public.contagem_pneus_view) is distinct from 0::bigint then
    raise exception 'Financeiro obteve leitura operacional por claim legado';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6200000-0000-4000-8000-000000000004"}';
do $$
begin
  if (select array_agg(uid order by uid) from public.pneus) is distinct from array['etapa6-A'] then
    raise exception 'Supervisor sem claim legado não conseguiu consultar vínculo válido';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6200000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$
begin
  if exists(select from public.pneus) or exists(select from public.carros) or exists(select from public.garagens) then
    raise exception 'Conta sem vínculo recebeu dados';
  end if;
end $$;
reset role;
update frota_acesso.escopos set ativo=false where empresa='027' and garagem_id=92001;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6200000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$
begin
  if exists(select from public.pneus) or exists(select from public.carros) or exists(select from public.garagens) then
    raise exception 'Desativação do escopo não impediu consulta';
  end if;
end $$;
reset role;
rollback;
