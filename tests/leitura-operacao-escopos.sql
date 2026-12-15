-- Fixture descartável das etapas 1–5; reverter tudo ao final.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values
 ('a6300000-0000-4000-8000-000000000001'),
 ('a6300000-0000-4000-8000-000000000002'),
 ('a6300000-0000-4000-8000-000000000003'),
 ('a6300000-0000-4000-8000-000000000004'),
 ('a6300000-0000-4000-8000-000000000005');
insert into public.garagens(id) values(93001),(93002),(93003);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,garagem,sulco_atual) values
 ('e6-op-A','027','93001','0000','Mesmo nome',4),
 ('e6-op-B','027','93002','0000','Mesmo nome',5),
 ('e6-op-C','027','93003','0000','Mesmo nome',6),
 ('e6-op-D','27','93001','0000','Mesmo nome',7),
 ('e6-op-E','027','93004','0000','Mesmo nome',8);
insert into public.carros(id,garagem_nome,status) values
 ('a6300000-0000-4000-8000-000000000011','Mesmo nome','ATIVO'),
 ('a6300000-0000-4000-8000-000000000012','Mesmo nome','ATIVO'),
 ('a6300000-0000-4000-8000-000000000013','Mesmo nome','ATIVO');
-- C está montado em veículo de outro par; E não possui mapeamento.
insert into public.pneu_montagens(pneu_uid,carro_id,posicao) values
 ('e6-op-A','a6300000-0000-4000-8000-000000000011','DD'),
 ('e6-op-B','a6300000-0000-4000-8000-000000000012','DD'),
 ('e6-op-C','a6300000-0000-4000-8000-000000000012','DE'),
 ('e6-op-D','a6300000-0000-4000-8000-000000000013','DD'),
 ('e6-op-E','a6300000-0000-4000-8000-000000000011','DE');
insert into public.pneu_classificacoes values
 ('e6-op-A',true),('e6-op-B',false),('e6-op-C',true),('e6-op-D',true),('e6-op-E',true);
-- A hoje está no par A, mas o primeiro evento ocorreu no par B.
-- O terceiro evento permanece sem origem confirmada.
insert into public.pneu_eventos(id,pneu_uid,empresa,fogo,carro_id,responsavel,tipo,dados,observacao) values
 ('a6300000-0000-4000-8000-000000000021','e6-op-A','027','93001','a6300000-0000-4000-8000-000000000012','a6300000-0000-4000-8000-000000000002','sulco','{"mm":3}','Histórico B'),
 ('a6300000-0000-4000-8000-000000000022','e6-op-A','027','93001','a6300000-0000-4000-8000-000000000011','a6300000-0000-4000-8000-000000000001','calibragem','{"antes":90,"depois":100}','Histórico A'),
 ('a6300000-0000-4000-8000-000000000023','e6-op-A','027','93001',null,'a6300000-0000-4000-8000-000000000001','core','{"core":true}','Sem origem confirmada'),
 ('a6300000-0000-4000-8000-000000000024','e6-op-D','27','93001','a6300000-0000-4000-8000-000000000013','a6300000-0000-4000-8000-000000000003','core','{"core":true}','Outra empresa');
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',93001,true),('027',93002,true),('27',93003,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6300000-0000-4000-8000-000000000001','027',93001,'consulta',true),
 ('a6300000-0000-4000-8000-000000000002','027',93002,'operador',true),
 ('a6300000-0000-4000-8000-000000000003','027',93001,'supervisor',true),
 ('a6300000-0000-4000-8000-000000000003','027',93002,'supervisor',true),
 ('a6300000-0000-4000-8000-000000000003','27',93003,'supervisor',true),
 ('a6300000-0000-4000-8000-000000000004','027',93001,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-op-A','027',93001),('e6-op-B','027',93002),('e6-op-C','027',93001),('e6-op-D','27',93003);
insert into frota_acesso.carros_escopo values
 ('a6300000-0000-4000-8000-000000000011','027',93001),
 ('a6300000-0000-4000-8000-000000000012','027',93002),
 ('a6300000-0000-4000-8000-000000000013','27',93003);
insert into frota_acesso.eventos_escopo values
 ('a6300000-0000-4000-8000-000000000021','027',93002),
 ('a6300000-0000-4000-8000-000000000022','027',93001),
 ('a6300000-0000-4000-8000-000000000024','27',93003);

do $$ begin
  begin
    insert into frota_acesso.eventos_escopo values
      ('a6300000-0000-4000-8000-000000000023','27',93003);
    raise exception 'Evento associado à empresa errada';
  exception when foreign_key_violation then null;
  end;
  if has_schema_privilege('anon','frota_acesso','USAGE')
    or has_table_privilege('anon','public.pneu_eventos','SELECT')
    or has_table_privilege('authenticated','public.pneu_eventos','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','public.pneu_montagens','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','public.pneu_classificacoes','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','frota_acesso.eventos_escopo','INSERT,UPDATE,DELETE')
    or has_function_privilege('anon','public.resumo_pneus_montados()','EXECUTE')
    or has_function_privilege('authenticated','public.registrar_operacao_pneu(text,text,text,uuid,text,jsonb,text)','EXECUTE')
    or has_function_privilege('authenticated','public.resumo_calibragem_frota()','EXECUTE') then
    raise exception 'Grants indevidos no ensaio operacional';
  end if;
  if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.prosecdef and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
    raise exception 'Função definer indevidamente acessível';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claims='{"sub":"a6300000-0000-4000-8000-000000000001","user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
  if (select array_agg(pneu_uid order by pneu_uid) from public.pneu_montagens) is distinct from array['e6-op-A']
    or (select array_agg(pneu_uid order by pneu_uid) from public.pneu_classificacoes) is distinct from array['e6-op-A','e6-op-C']
    or (select array_agg(id order by id) from public.pneu_eventos) is distinct from array['a6300000-0000-4000-8000-000000000022'::uuid]
    or public.resumo_pneus_montados() is distinct from '{"montados":1,"core":1,"sem_classificacao":0,"sulcos":[{"mm":4,"quantidade":1}]}'::jsonb then
    raise exception 'Consulta recebeu dados ou totais de outro escopo';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6300000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true}}';
do $$ begin
  if (select array_agg(pneu_uid order by pneu_uid) from public.pneu_montagens) is distinct from array['e6-op-B']
    or (select array_agg(id order by id) from public.pneu_eventos) is distinct from array['a6300000-0000-4000-8000-000000000021'::uuid]
    or exists(select from public.pneus where uid='e6-op-A')
    or public.resumo_pneus_montados() is distinct from '{"montados":1,"core":0,"sem_classificacao":0,"sulcos":[{"mm":5,"quantidade":1}]}'::jsonb then
    raise exception 'Histórico foi atribuído ao escopo atual ou montagem cruzada';
  end if;
  begin
    update frota_acesso.eventos_escopo set garagem_id=93001;
    raise exception 'Cliente conseguiu reatribuir histórico';
  exception when insufficient_privilege then null;
  end;
  begin
    update public.pneu_classificacoes set core=true where pneu_uid='e6-op-B';
    raise exception 'Escrita liberada no ensaio';
  exception when insufficient_privilege then null;
  end;
end $$;
set local request.jwt.claims='{"sub":"a6300000-0000-4000-8000-000000000003"}';
do $$ begin
  if (select array_agg(pneu_uid order by pneu_uid) from public.pneu_montagens) is distinct from array['e6-op-A','e6-op-B','e6-op-D']
    or (select count(*) from public.pneu_eventos)<>3
    or (public.resumo_pneus_montados()->>'montados')::int<>3 then
    raise exception 'Acesso múltiplo aceitou montagem inconsistente ou evento sem confirmação';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6300000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
  if exists(select from public.pneu_eventos) or exists(select from public.pneu_montagens)
    or exists(select from public.pneu_classificacoes) or (public.resumo_pneus_montados()->>'montados')::int<>0 then
    raise exception 'Financeiro recebeu operação por claim antigo';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6300000-0000-4000-8000-000000000005","app_metadata":{"frota_operador":true}}';
do $$ begin
  if exists(select from public.pneu_eventos) or exists(select from public.pneu_montagens)
    or exists(select from public.pneu_classificacoes) or (public.resumo_pneus_montados()->>'montados')::int<>0 then
    raise exception 'Conta sem vínculo recebeu operação';
  end if;
end $$;

reset role;
-- Transferência cadastral simulada: o histórico já confirmado não muda.
update frota_acesso.pneus_escopo set garagem_id=93002 where pneu_uid='e6-op-A';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6300000-0000-4000-8000-000000000001"}';
do $$ begin
  if exists(select from public.pneus where uid='e6-op-A')
    or (select array_agg(id order by id) from public.pneu_eventos) is distinct from array['a6300000-0000-4000-8000-000000000022'::uuid]
    or exists(select from public.pneu_montagens where pneu_uid='e6-op-A') then
    raise exception 'Mudança de garagem alterou histórico ou expôs montagem';
  end if;
end $$;
reset role;
update frota_acesso.vinculos set ativo=false
where usuario='a6300000-0000-4000-8000-000000000001';
set local role authenticated;
do $$ begin
  if exists(select from public.pneu_eventos) or exists(select from public.pneu_classificacoes)
    or exists(select from public.pneu_montagens) then
    raise exception 'Revogação não bloqueou histórico';
  end if;
end $$;
reset role;
rollback;
