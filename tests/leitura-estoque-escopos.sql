-- Apenas CI descartável. Todas as alterações são revertidas.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values
 ('a6400000-0000-4000-8000-000000000001'),
 ('a6400000-0000-4000-8000-000000000002'),
 ('a6400000-0000-4000-8000-000000000003'),
 ('a6400000-0000-4000-8000-000000000004'),
 ('a6400000-0000-4000-8000-000000000005');
insert into public.garagens(id) values (94001),(94002),(94003);
insert into public.pneus(uid,"Emp","Nr Pneu",dot,vida,posicao,garagem,medida,status_pneu) values
 ('e6-est-A','027','94001','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5',null),
 ('e6-est-R7','027','94002','0000','R7','ESTOQUE','Mesmo nome','275/80R22,5',null),
 ('e6-est-R8','027','94003','0000','R8','ESTOQUE','Mesmo nome','275/80R22,5','PARA CONSERTO'),
 ('e6-est-sem','027','94004','0000','DESCONHECIDO','ESTOQUE','Mesmo nome','275/80R22,5',null),
 ('e6-est-B','027','94005','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5',null),
 ('e6-est-C','27','94001','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5',null),
 ('e6-est-med','027','94006','0000','NOVO','ESTOQUE','Mesmo nome','295/80R22,5',null),
 ('e6-est-local','027','94007','0000','NOVO','DD','Mesmo nome','275/80R22,5',null),
 ('e6-est-sem-mapa','027','94008','0000','NOVO','ESTOQUE','Mesmo nome','275/80R22,5',null);
insert into public.estoque_localizacoes values ('Local exclusivo B','posicao','ESTOQUE');
insert into public.estoque_categorias(nome,campo,valor,prioridade) values ('Categoria exclusiva B','vida','NOVO',1);
insert into public.estoque_conferencias(id,responsavel,localizacao,garagem,medida,observacao,linhas) values
 ('a6400000-0000-4000-8000-000000000011','a6400000-0000-4000-8000-000000000001','Estoque','Mesmo nome','275/80R22,5','Snapshot A','[{"categoria":"Novos","sistema":1,"fisico":0}]'),
 ('a6400000-0000-4000-8000-000000000012','a6400000-0000-4000-8000-000000000002','Estoque','Mesmo nome','275/80R22,5','Snapshot B','[{"categoria":"Categoria exclusiva B","sistema":1,"fisico":1}]'),
 ('a6400000-0000-4000-8000-000000000013','a6400000-0000-4000-8000-000000000001','Estoque','Mesmo nome','275/80R22,5','Snapshot misto sem confirmação','[{"categoria":"Novos","sistema":99,"fisico":99}]');
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',94001,true),('027',94002,true),('27',94001,true),('027',94003,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6400000-0000-4000-8000-000000000001','027',94001,'consulta',true),
 ('a6400000-0000-4000-8000-000000000001','027',94003,'consulta',true),
 ('a6400000-0000-4000-8000-000000000002','027',94002,'operador',true),
 ('a6400000-0000-4000-8000-000000000003','027',94001,'supervisor',true),
 ('a6400000-0000-4000-8000-000000000003','027',94002,'supervisor',true),
 ('a6400000-0000-4000-8000-000000000003','27',94001,'supervisor',true),
 ('a6400000-0000-4000-8000-000000000004','027',94001,'financeiro',true);
insert into frota_acesso.pneus_escopo values
 ('e6-est-A','027',94001),('e6-est-R7','027',94001),('e6-est-R8','027',94001),('e6-est-sem','027',94001),
 ('e6-est-B','027',94002),('e6-est-C','27',94001),('e6-est-med','027',94001),('e6-est-local','027',94001);
insert into frota_acesso.localizacoes_estoque_escopo values
 ('Estoque','027',94001),('Estoque','027',94002),('Estoque','27',94001),('Estoque','027',94003),
 ('Local exclusivo B','027',94002);
-- As categorias padrão são confirmadas explicitamente para cada par neste teste.
insert into frota_acesso.categorias_estoque_escopo(nome,empresa,garagem_id)
select c.nome,e.empresa,e.garagem_id from public.estoque_categorias c cross join frota_acesso.escopos e
where c.nome in ('Novos','Reformados','Aguardando conserto','Meia-vida','Sucatas','Aguardando reforma');
insert into frota_acesso.categorias_estoque_escopo values ('Categoria exclusiva B','027',94002);
insert into frota_acesso.conferencias_escopo values
 ('a6400000-0000-4000-8000-000000000011','027',94001),
 ('a6400000-0000-4000-8000-000000000012','027',94002);

do $$ begin
  if has_function_privilege('anon','public.estimar_estoque_escopo(text,integer,text,text)','EXECUTE')
    or has_function_privilege('authenticated','public.estimar_estoque(text,text,text)','EXECUTE')
    or has_function_privilege('authenticated','public.registrar_conferencia_estoque(uuid,text,text,text,text,jsonb)','EXECUTE')
    or has_table_privilege('anon','public.estoque_conferencias','SELECT')
    or has_table_privilege('authenticated','public.estoque_conferencias','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','public.estoque_categorias','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','public.estoque_localizacoes','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','public.auditoria_inventario','SELECT')
    or has_table_privilege('authenticated','frota_acesso.conferencias_escopo','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','frota_acesso.categorias_estoque_escopo','INSERT,UPDATE,DELETE')
    or has_table_privilege('authenticated','frota_acesso.localizacoes_estoque_escopo','INSERT,UPDATE,DELETE') then
    raise exception 'Superfície indevida liberada';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claims='{"sub":"a6400000-0000-4000-8000-000000000001","user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
  if (select sistema from public.estimar_estoque_escopo('027',94001,'Estoque',' 275/80r22,5 ') where categoria='Novos') is distinct from 1
     or (select sistema from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5') where categoria='Reformados') is distinct from 1
     or (select sistema from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5') where categoria='Aguardando conserto') is distinct from 1
     or (select sistema from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5') where categoria='Sem classificação') is distinct from 1
     or (select sum(sistema) from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5')) is distinct from 4::bigint then
    raise exception 'Saldo misturou escopos ou perdeu as regras existentes';
  end if;
  if exists(select from public.estimar_estoque_escopo('27',94001,'Estoque','275/80R22,5'))
     or exists(select from public.estimar_estoque_escopo('027',94002,'Estoque','275/80R22,5'))
     or exists(select from public.estimar_estoque_escopo('027',94001,'Local exclusivo B','275/80R22,5'))
     or exists(select from public.estimar_estoque_escopo('027',94001,'Estoque',' '))
     or exists(select from public.estoque_categorias where nome='Categoria exclusiva B')
     or exists(select from public.estoque_localizacoes where nome='Local exclusivo B') then
    raise exception 'Consulta recebeu escopo, parâmetro ou configuração indevida';
  end if;
  if (select count(*) from public.estimar_estoque_escopo('027',94003,'Estoque','275/80R22,5')) <> 7
     or (select sum(sistema) from public.estimar_estoque_escopo('027',94003,'Estoque','275/80R22,5')) is distinct from 0::bigint then
    raise exception 'Estoque autorizado vazio confundido com acesso negado';
  end if;
  if (select array_agg(id order by id) from public.estoque_conferencias) is distinct from array['a6400000-0000-4000-8000-000000000011'::uuid]
     or (select linhas->0->>'sistema' from public.estoque_conferencias) is distinct from '1' then
    raise exception 'Snapshot misto ou de outra garagem foi exposto';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6400000-0000-4000-8000-000000000002"}';
do $$ begin
  if (select sistema from public.estimar_estoque_escopo('027',94002,'Local exclusivo B','275/80R22,5') where categoria='Categoria exclusiva B') is distinct from 1
    or (select array_agg(id order by id) from public.estoque_conferencias) is distinct from array['a6400000-0000-4000-8000-000000000012'::uuid] then
    raise exception 'Configuração exclusiva ou histórico B não retornou corretamente';
  end if;
  begin
    update public.estoque_conferencias set observacao='Indevido';
    raise exception 'Operador modificou snapshot';
  exception when insufficient_privilege then null;
  end;
  begin
    update frota_acesso.conferencias_escopo set garagem_id=94002;
    raise exception 'Operador reatribuiu snapshot';
  exception when insufficient_privilege then null;
  end;
end $$;
set local request.jwt.claims='{"sub":"a6400000-0000-4000-8000-000000000003"}';
do $$ begin
  if (select sum(sistema) from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5')) is distinct from 4::bigint
    or (select sum(sistema) from public.estimar_estoque_escopo('027',94002,'Estoque','275/80R22,5')) is distinct from 1::bigint
    or (select sum(sistema) from public.estimar_estoque_escopo('27',94001,'Estoque','275/80R22,5')) is distinct from 1::bigint
    or exists(select from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5') where categoria='Categoria exclusiva B')
    or exists(select from public.estimar_estoque_escopo('027',94001,'Local exclusivo B','275/80R22,5'))
    or (select count(*) from public.estoque_conferencias)<>2 then
    raise exception 'Usuário com múltiplos vínculos misturou saldos ou regras';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6400000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
  if exists(select from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5'))
    or exists(select from public.estoque_conferencias) or exists(select from public.estoque_categorias)
    or exists(select from public.estoque_localizacoes) then
    raise exception 'Financeiro recebeu estoque por claim antigo';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6400000-0000-4000-8000-000000000005","app_metadata":{"frota_perfil":"operador"}}';
do $$ begin
  if exists(select from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5'))
    or exists(select from public.estoque_conferencias) then
    raise exception 'Conta sem vínculo recebeu estoque';
  end if;
end $$;
reset role;
-- Alterar o mapeamento atual do pneu não altera o snapshot histórico.
update frota_acesso.pneus_escopo set garagem_id=94002 where pneu_uid='e6-est-A';
set local role authenticated;
set local request.jwt.claims='{"sub":"a6400000-0000-4000-8000-000000000001"}';
do $$ begin
  if (select sum(sistema) from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5')) is distinct from 3::bigint
    or (select linhas->0->>'sistema' from public.estoque_conferencias) is distinct from '1' then
    raise exception 'Transferência adulterou snapshot ou saldo';
  end if;
end $$;
reset role;
update frota_acesso.escopos set ativo=false where empresa='027' and garagem_id=94001;
set local role authenticated;
do $$ begin
  if exists(select from public.estimar_estoque_escopo('027',94001,'Estoque','275/80R22,5'))
    or exists(select from public.estoque_conferencias) then
    raise exception 'Desativação não bloqueou saldo e histórico';
  end if;
end $$;
reset role;
rollback;
