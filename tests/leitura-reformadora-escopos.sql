-- Ensaio no CI, em transação com rollback.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values
 ('a6500000-0000-4000-8000-000000000001'),
 ('a6500000-0000-4000-8000-000000000002'),
 ('a6500000-0000-4000-8000-000000000003'),
 ('a6500000-0000-4000-8000-000000000004'),
 ('a6500000-0000-4000-8000-000000000005');
insert into public.garagens(id) values (95001),(95002);
insert into public.empresas_reformadoras(id) values(95001),(95002),(95003);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values
 ('e6-ref-A','027','95001','0000'),('e6-ref-B','27','95001','0000'),
 ('e6-ref-C','027','95002','0000'),('e6-ref-D','027','95003','0000');
-- A e B são confirmadas. Mista, legado, retorno cruzado, vazia,
-- fornecedor sem confirmação e coleta sem mapa devem ficar ocultas.
insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status)
select ('a6500000-0000-4000-8000-'||lpad(n::text,12,'0'))::uuid,
  'E6-'||n,current_date,g,r,'ABERTA'
from (values(11,95001,95001),(12,95002,95002),(13,95001,95001),
 (14,95001,95001),(15,95001,95001),(16,95001,95001),(17,95001,95003),
 (18,95001,95001)) t(n,g,r);
insert into public.itens_coleta(id_coleta,pneu_uid,empresa_pneu,numero_fogo,status_item,destino_pneu,valor_reforma)
values
 ('a6500000-0000-4000-8000-000000000011','e6-ref-A','027','95001','ENTREGUE','95001',100),
 ('a6500000-0000-4000-8000-000000000012','e6-ref-B','27','95001','ENTREGUE','95002',200),
 ('a6500000-0000-4000-8000-000000000013','e6-ref-A','027','95001','ENTREGUE','95001',100),
 ('a6500000-0000-4000-8000-000000000013','e6-ref-B','27','95001','ENTREGUE','95001',200),
 ('a6500000-0000-4000-8000-000000000014',null,null,'95001','ENTREGUE','95001',300),
 ('a6500000-0000-4000-8000-000000000015','e6-ref-C','027','95002','ENTREGUE','95002',400),
 ('a6500000-0000-4000-8000-000000000017','e6-ref-A','027','95001','ENTREGUE','95001',100),
 ('a6500000-0000-4000-8000-000000000018','e6-ref-D','027','95003','NA REFORMADORA',null,500);
insert into public.pneu_motivos_sucata values ('E6A','Corte A','Lateral','CORTE'),('E6B','Corte B','Banda','CORTE');
insert into public.pneu_sucatas(id,pneu_uid,empresa,fogo,estado,motivo_codigo,dados,foto_url,observacao,criado_por)
values
 ('a6500000-0000-4000-8000-000000000021','e6-ref-A','027','95001','baixado','E6A','{"vida":"R8","reformas_vinculadas":1}','https://example.invalid/a','Snapshot A','a6500000-0000-4000-8000-000000000001'),
 ('a6500000-0000-4000-8000-000000000022','e6-ref-B','27','95001','baixado','E6B','{"vida":"R9"}',null,'Snapshot B','a6500000-0000-4000-8000-000000000002'),
 ('a6500000-0000-4000-8000-000000000023','e6-ref-C','027','95002','analise',null,'{"vida":"R8","reformas_vinculadas":99}',null,'Origem duvidosa','a6500000-0000-4000-8000-000000000001');
\ir ../supabase/propostas/etapa-6-escopos.sql
\ir ../supabase/propostas/etapa-6-leitura-frota.sql
\ir ../supabase/propostas/etapa-6-leitura-operacao.sql
\ir ../supabase/propostas/etapa-6-leitura-estoque.sql
\ir ../supabase/propostas/etapa-6-leitura-reformadora.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',95001,true),('27',95002,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6500000-0000-4000-8000-000000000001','027',95001,'consulta',true),
 ('a6500000-0000-4000-8000-000000000002','27',95002,'operador',true),
 ('a6500000-0000-4000-8000-000000000003','027',95001,'supervisor',true),
 ('a6500000-0000-4000-8000-000000000003','27',95002,'supervisor',true),
 ('a6500000-0000-4000-8000-000000000004','027',95001,'financeiro',true);
insert into frota_acesso.reformadoras_escopo values(95001,'027',95001),(95002,'27',95002);
insert into frota_acesso.coletas_escopo
select id,case when numero_nota='E6-12' then '27' else '027' end,id_garagem
from public.coletas where numero_nota in ('E6-11','E6-12','E6-13','E6-14','E6-15','E6-16','E6-17');
insert into frota_acesso.sucatas_escopo values
 ('a6500000-0000-4000-8000-000000000021','027',95001),
 ('a6500000-0000-4000-8000-000000000022','27',95002);
insert into frota_acesso.motivos_sucata_escopo values('E6A','027',95001),('E6B','27',95002);
-- O pneu A pode ter sido transferido ou não ter mapeamento atual; o histórico
-- confirmado não depende dele. Não se consultam pneus atuais para autorização.
insert into frota_acesso.pneus_escopo values('e6-ref-B','27',95002);

do $$ begin
  if has_function_privilege('anon','frota_acesso.coleta_visivel(uuid)','EXECUTE')
    or has_table_privilege('authenticated','frota_acesso.coletas_escopo','SELECT,INSERT,UPDATE,DELETE')
    or has_column_privilege('authenticated','public.itens_coleta','valor_reforma','SELECT')
    or has_column_privilege('authenticated','public.pneu_sucatas','foto_url','SELECT')
    or has_any_column_privilege('authenticated','public.itens_coleta','UPDATE,INSERT')
    or has_table_privilege('authenticated','public.pneu_sucatas','INSERT,UPDATE,DELETE')
    or has_function_privilege('authenticated','public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb)','EXECUTE')
    or has_function_privilege('authenticated','public.receber_coleta_frota(jsonb,date,text)','EXECUTE')
    or has_function_privilege('authenticated','public.registrar_sucata_pneu(text,text,text,text,text,text)','EXECUTE')
    or has_function_privilege('anon','public.resumo_sucatas(text)','EXECUTE') then
    raise exception 'Grants indevidos na reformadora/sucateamento';
  end if;
  if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.prosecdef and has_function_privilege('authenticated',p.oid,'EXECUTE')) then
    raise exception 'RPC pública privilegiada acessível';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claims='{"sub":"a6500000-0000-4000-8000-000000000001","user_metadata":{"frota_perfil":"administrador"}}';
do $$ begin
  if (select array_agg(numero_nota order by numero_nota) from public.coletas) is distinct from array['E6-11']
    or (select array_agg(pneu_uid order by pneu_uid) from public.itens_coleta) is distinct from array['e6-ref-A']
    or (select array_agg(id order by id) from public.empresas_reformadoras) is distinct from array[95001]
    or (select array_agg(id order by id) from public.pneu_sucatas) is distinct from array['a6500000-0000-4000-8000-000000000021'::uuid]
    or (select array_agg(codigo order by codigo) from public.pneu_motivos_sucata) is distinct from array['E6A']
    or (select quantidade from public.resumo_sucatas('vida') where grupo='R8') is distinct from 1::bigint
    or exists(select from public.pneus where uid='e6-ref-A') then
    raise exception 'Consulta recebeu dados mistos ou perdeu histórico autorizado';
  end if;
  if frota_acesso.coleta_visivel('a6500000-0000-4000-8000-000000000013')
    or frota_acesso.coleta_visivel('a6500000-0000-4000-8000-000000000012')
    or frota_acesso.coleta_visivel(null) then
    raise exception 'Função de visibilidade aceitou coleta indevida';
  end if;
  begin
    perform valor_reforma from public.itens_coleta;
    raise exception 'Valor financeiro exposto';
  exception when insufficient_privilege then null;
  end;
  begin
    perform foto_url from public.pneu_sucatas;
    raise exception 'URL de foto exposta';
  exception when insufficient_privilege then null;
  end;
end $$;
set local request.jwt.claims='{"sub":"a6500000-0000-4000-8000-000000000002"}';
do $$ begin
  if (select array_agg(numero_nota order by numero_nota) from public.coletas) is distinct from array['E6-12']
    or (select array_agg(pneu_uid order by pneu_uid) from public.itens_coleta) is distinct from array['e6-ref-B']
    or (select quantidade from public.resumo_sucatas('vida') where grupo='R9') is distinct from 1::bigint then
    raise exception 'Operador recebeu coleta de outro escopo';
  end if;
  begin
    update public.itens_coleta set dot='1234';
    raise exception 'Escrita liberada';
  exception when insufficient_privilege then null;
  end;
end $$;
set local request.jwt.claims='{"sub":"a6500000-0000-4000-8000-000000000003"}';
do $$ begin
  if (select array_agg(numero_nota order by numero_nota) from public.coletas) is distinct from array['E6-11','E6-12']
    or (select count(id) from public.itens_coleta)<>2
    or (select sum(quantidade) from public.resumo_sucatas('vida')) is distinct from 2::numeric then
    raise exception 'Supervisor com múltiplos vínculos recebeu coleta mista ou não confirmada';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6500000-0000-4000-8000-000000000004","app_metadata":{"frota_operador":true}}';
do $$ begin
  if exists(select from public.coletas) or exists(select id from public.itens_coleta)
    or exists(select id from public.pneu_sucatas) or exists(select from public.resumo_sucatas('vida')) then
    raise exception 'Perfil financeiro recebeu leitura operacional indevida';
  end if;
end $$;
set local request.jwt.claims='{"sub":"a6500000-0000-4000-8000-000000000005","app_metadata":{"frota_perfil":"operador"}}';
do $$ begin
  if exists(select from public.coletas) or exists(select id from public.itens_coleta)
    or exists(select id from public.pneu_sucatas) or exists(select from public.pneu_motivos_sucata) then
    raise exception 'Conta sem vínculo recebeu dados';
  end if;
end $$;
reset role;
update frota_acesso.escopos set ativo=false where empresa='027' and garagem_id=95001;
set local role authenticated;
set local request.jwt.claims='{"sub":"a6500000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true}}';
do $$ begin
  if exists(select from public.coletas) or exists(select id from public.itens_coleta)
    or exists(select id from public.pneu_sucatas) or exists(select from public.empresas_reformadoras)
    or exists(select from public.resumo_sucatas('vida')) then
    raise exception 'Revogação não bloqueou reformadora e sucatas';
  end if;
end $$;
reset role;
rollback;
