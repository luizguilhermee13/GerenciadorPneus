-- Ensaio cumulativo de segurança, exclusivamente no banco descartável da CI.
-- Não aplicar este arquivo ou as propostas em um projeto Supabase real.
begin;
create table auth.users(id uuid primary key);
insert into auth.users values
 ('a6970000-0000-4000-8000-000000000001'),
 ('a6970000-0000-4000-8000-000000000002');
insert into public.garagens(id) values(99701),(99702);
insert into public.pneus(uid,"Emp","Nr Pneu",dot) values
 ('e6-seg-A','027','99701','0000'),
 ('e6-seg-B','27','99701','0000'),
 ('e6-seg-C','027','99702','0000'),
 ('e6-seg-sem-mapa','027','99703','0000');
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
\ir ../supabase/propostas/etapa-6-decisoes-sucata.sql
\ir ../supabase/propostas/etapa-6-correcoes-medicao.sql
\ir ../supabase/propostas/etapa-6-estornos-financeiros.sql
\ir ../supabase/propostas/etapa-6-consulta-sucatas.sql
\ir ../supabase/propostas/etapa-6-consultas-decisoes.sql
\ir ../supabase/propostas/etapa-6-consultas-logistica.sql
\ir ../supabase/propostas/etapa-6-consultas-painel.sql
\ir ../supabase/propostas/etapa-6-consultas-operacoes.sql
\ir ../supabase/propostas/etapa-6-catalogos-manuais.sql
\ir ../supabase/propostas/etapa-6-cadastros-individuais.sql
\ir ../supabase/propostas/etapa-6-cobrancas-coletas.sql
insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
 ('027',99701,true),('27',99701,true),('027',99702,true);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
 ('a6970000-0000-4000-8000-000000000001','027',99701,'operador',true);
insert into frota_acesso.pneus_escopo values
 ('e6-seg-A','027',99701),('e6-seg-B','27',99701),('e6-seg-C','027',99702);

-- Inspeciona privilégios efetivos, inclusive grants indiretos e de coluna,
-- depois de carregar todas as propostas. Não confundir RLS com GRANT.
do $catalogo$
declare r record; v_total integer:=0;
begin
 for r in select c.oid,c.relname,c.relkind,c.relrowsecurity,c.reloptions,n.nspname
 from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname in ('public','frota_acesso') and c.relkind in ('r','p','v','m','f')
 loop
   if has_table_privilege('anon',r.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
    or has_any_column_privilege('anon',r.oid,'SELECT,INSERT,UPDATE,REFERENCES') then
      raise exception 'Grant anônimo indevido: %.%',r.nspname,r.relname;
   end if;
   if has_table_privilege('authenticated',r.oid,'INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER')
    or has_any_column_privilege('authenticated',r.oid,'INSERT,UPDATE,REFERENCES') then
      raise exception 'Escrita direta indevida: %.%',r.nspname,r.relname;
   end if;
   if has_any_column_privilege('authenticated',r.oid,'SELECT') then
     v_total:=v_total+1;
     if r.relkind in ('r','p') and not r.relrowsecurity then
       raise exception 'Tabela legível sem RLS: %.%',r.nspname,r.relname;
     elsif r.relkind='v' and not coalesce('security_invoker=true'=any(r.reloptions),false) then
       raise exception 'View legível sem security_invoker: %.%',r.nspname,r.relname;
     elsif r.relkind in ('m','f') then
       raise exception 'Relação legível não auditada: %.%',r.nspname,r.relname;
     end if;
   end if;
 end loop;
 if v_total<10 then raise exception 'Superfície de leitura ausente: %',v_total; end if;
 for r in select c.oid,c.relname,n.nspname from pg_class c join pg_namespace n on n.oid=c.relnamespace
 where n.nspname in ('public','frota_acesso') and c.relkind='S'
 loop
   if has_sequence_privilege('anon',r.oid,'USAGE,SELECT,UPDATE')
    or has_sequence_privilege('authenticated',r.oid,'USAGE,SELECT,UPDATE') then
     raise exception 'Sequência exposta: %.%',r.nspname,r.relname;
   end if;
 end loop;
 for r in select p.oid,p.proname,p.prosecdef,p.proconfig,n.nspname
 from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname in ('public','frota_acesso')
 loop
   if has_function_privilege('anon',r.oid,'EXECUTE') then
     raise exception 'Função anônima executável: %',r.oid::regprocedure;
   end if;
   if r.nspname='public' and r.prosecdef and has_function_privilege('authenticated',r.oid,'EXECUTE') then
     raise exception 'SECURITY DEFINER pública executável: %',r.oid::regprocedure;
   end if;
   if r.nspname='frota_acesso' and r.prosecdef
     and not exists(select 1 from unnest(r.proconfig) as cfg(valor) where cfg.valor in ('search_path=""','search_path=')) then
     raise exception 'SECURITY DEFINER privada sem search_path vazio: %',r.oid::regprocedure;
   end if;
 end loop;
 if has_schema_privilege('anon','frota_acesso','USAGE,CREATE')
   or has_schema_privilege('authenticated','frota_acesso','CREATE')
   or pg_has_role('authenticated','frota_provisionador','MEMBER')
   or pg_has_role('anon','frota_provisionador','MEMBER')
   or has_function_privilege('authenticated','frota_acesso.provisionar_usuario(uuid,text,integer,uuid,text,bigint,bigint,text,text)','EXECUTE') then
   raise exception 'Schema privado ou provisionamento exposto';
 end if;
 if exists(select from pg_roles where rolname in ('anon','authenticated') and (rolsuper or rolbypassrls or rolcreaterole)) then
   raise exception 'Papel cliente privilegiado';
 end if;
 raise notice 'Catálogo cumulativo: % relações legíveis inspecionadas',v_total;
end $catalogo$;

-- A função temporária é apenas um auxiliar de testes SECURITY INVOKER:
-- executa SELECT com o papel cliente, nunca com privilégios do proprietário.
create function pg_temp.assert_sem_vinculo() returns void language plpgsql security invoker set search_path='' as $sem$
declare r record; visivel boolean; total integer:=0;
begin
 for r in select distinct on (c.oid) n.nspname,c.relname,a.attname
 from pg_class c join pg_namespace n on n.oid=c.relnamespace
 join pg_attribute a on a.attrelid=c.oid and a.attnum>0 and not a.attisdropped
 where n.nspname in ('public','frota_acesso') and c.relkind in ('r','p')
 and has_column_privilege(current_user,c.oid,a.attnum,'SELECT')
 order by c.oid,a.attnum
 loop
   execute format('select exists(select %I from %I.%I)',r.attname,r.nspname,r.relname) into visivel;
   if visivel then raise exception 'Sem vínculo conseguiu ler %.%',r.nspname,r.relname; end if;
   total:=total+1;
 end loop;
 if total<10 then raise exception 'Cobertura insuficiente: % tabelas',total; end if;
 if exists(select from public.meus_vinculos_frota())
 or exists(select from public.relatorio_pneus_escopo('027',99701))
 or exists(select from public.relatorio_pneus_escopo('27',99701))
 or exists(select from public.medicoes_corrigidas_escopo('027',99701))
 or exists(select from public.listar_correcoes_medicao_escopo('027',99701))
 or exists(select from public.listar_medicoes_elegiveis_escopo('027',99701))
 or exists(select from public.listar_estornos_escopo('027',99701))
 or exists(select from public.listar_parcelas_abertas_escopo('027',99701))
 or exists(select from public.listar_ajustes_resumidos_escopo('027',99701))
 or exists(select from public.listar_conferencias_ajuste_escopo('027',99701))
 or exists(select from public.listar_ajustes_elegiveis_escopo('027',99701,'a6970000-0000-4000-8000-000000000011'))
 or exists(select from public.listar_cobrancas_coleta_escopo('027',99701,'individual'))
 or exists(select from public.listar_cobrancas_coleta_escopo('027',99701,'consolidada'))
 or exists(select from public.listar_cadastros_pneus_escopo('027',99701))
 or exists(select from public.listar_cadastros_carros_escopo('027',99701))
 or exists(select from public.listar_catalogo_financeiro_escopo('027',99701,'fornecedor'))
 or exists(select from public.listar_catalogo_financeiro_escopo('027',99701,'categoria'))
 or exists(select from public.listar_montagens_escopo('027',99701))
 or exists(select from public.listar_locais_retirada_escopo('027',99701))
 or exists(select from public.listar_veiculos_escopo('027',99701))
 or public.indicadores_frota_escopo('027',99701) is not null
 or exists(select from public.listar_pneus_logistica_escopo('027',99701,true))
 or exists(select from public.listar_destinos_transferencia_escopo('027',99701))
 or exists(select from public.listar_reformadoras_escopo('027',99701))
 or exists(select from public.listar_coletas_escopo('027',99701))
 or exists(select from public.listar_itens_coleta_escopo('027',99701,'a6970000-0000-4000-8000-000000000011'))
 or exists(select from public.listar_importacoes_escopo('027',99701))
 or exists(select from public.listar_sucatas_escopo('027',99701))
 or exists(select from public.listar_motivos_sucata_escopo('027',99701))
 or exists(select from public.listar_pneus_elegiveis_sucata_escopo('027',99701))
 or (select v.total from public.contagem_pneus_view v)<>0
 or (select v.total from public.estatisticas_sulco_view v)<>0 then
   raise exception 'Vazamento via RPC ou view sem vínculo';
 end if;
 begin
   perform public.alterar_vinculo_frota_escopo('a6970000-0000-4000-8000-000000000011','027',99701,
    'a6970000-0000-4000-8000-000000000002','operador',true,0,'Teste de segurança');
   raise exception 'Alteração de vínculo sem autorização';
 exception when insufficient_privilege then null; end;
 raise notice 'Sem vínculo: % tabelas consultadas sem retorno',total;
end $sem$;

grant execute on function pg_temp.assert_sem_vinculo() to authenticated;
set local role authenticated;
-- Identidade sem vínculo com metadados privilegiados: não confiar nas claims.
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000002","app_metadata":{"frota_operador":true,"frota_perfil":"operador"},"user_metadata":{"frota_perfil":"administrador"}}';
select pg_temp.assert_sem_vinculo();
set local request.jwt.claims='{"app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
select pg_temp.assert_sem_vinculo();
-- Controle positivo: mesma consulta enxerga exatamente o par vinculado.
set local request.jwt.claims='{"sub":"a6970000-0000-4000-8000-000000000001","app_metadata":{"frota_operador":true},"user_metadata":{"frota_perfil":"administrador"}}';
do $ativo$ begin
 if (select count(*) from public.meus_vinculos_frota())<>1
 or (select count(*) from public.pneus)<>1
 or not exists(select from public.pneus where uid='e6-seg-A')
 or (select count(*) from public.relatorio_pneus_escopo('027',99701))<>1
 or exists(select from public.relatorio_pneus_escopo('27',99701))
 or exists(select from public.relatorio_pneus_escopo('027',99702))
 or (select v.total from public.contagem_pneus_view v)<>1 then
   raise exception 'Controle positivo de segregação falhou';
 end if;
end $ativo$;
reset role;
update frota_acesso.vinculos set ativo=false where usuario='a6970000-0000-4000-8000-000000000001';
set local role authenticated;
-- Mantém exatamente as claims anteriores: a revogação precisa prevalecer.
select pg_temp.assert_sem_vinculo();
reset role;
rollback;
