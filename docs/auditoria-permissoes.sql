-- Execute com autorização de leitura administrativa. Consulte primeiro os
-- schemas expostos em Settings > Data API e acrescente os que não sejam public.
begin read only;
set local statement_timeout = '20s';

-- Catálogo de schemas: confirme no painel quais estão realmente expostos.
select nspname as schema,
  has_schema_privilege('anon', oid, 'USAGE') as anon_uso,
  has_schema_privilege('authenticated', oid, 'USAGE') as autenticado_uso
from pg_namespace
where nspname not in ('pg_catalog', 'information_schema')
  and nspname not like 'pg_%'
order by nspname;

select n.nspname as schema, c.relname as objeto, c.relkind as tipo,
  c.relrowsecurity as rls, c.relforcerowsecurity as force_rls, c.reloptions,
  has_any_column_privilege('anon',c.oid,'SELECT') as anon_le,
  has_any_column_privilege('anon',c.oid,'INSERT') as anon_insere,
  has_any_column_privilege('anon',c.oid,'UPDATE') as anon_altera,
  has_table_privilege('anon',c.oid,'DELETE') as anon_exclui,
  has_table_privilege('anon',c.oid,'TRUNCATE') as anon_trunca,
  has_any_column_privilege('authenticated',c.oid,'SELECT') as autenticado_le,
  has_any_column_privilege('authenticated',c.oid,'INSERT') as autenticado_insere,
  has_any_column_privilege('authenticated',c.oid,'UPDATE') as autenticado_altera,
  c.relacl as grants
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname in ('public') and c.relkind in ('r','p','v','m','f')
order by 1,2;

select schemaname, tablename, policyname, permissive, roles, cmd, qual, with_check
from pg_policies where schemaname in ('public') order by tablename,policyname;

select n.nspname as schema, p.oid::regprocedure as assinatura,
  p.prosecdef as security_definer, p.proconfig, p.proacl,
  has_function_privilege('anon',p.oid,'EXECUTE') as anon_executa,
  has_function_privilege('authenticated',p.oid,'EXECUTE') as autenticado_executa
from pg_proc p join pg_namespace n on n.oid=p.pronamespace
where n.nspname in ('public') order by 1,2;

-- Grants efetivos de sequências, incluindo privilégios herdados.
select n.nspname as schema, c.relname as sequencia,
  has_sequence_privilege('anon', c.oid, 'USAGE') as anon_uso,
  has_sequence_privilege('anon', c.oid, 'SELECT') as anon_le,
  has_sequence_privilege('anon', c.oid, 'UPDATE') as anon_altera,
  c.relacl as grants
from pg_class c join pg_namespace n on n.oid=c.relnamespace
where n.nspname in ('public') and c.relkind = 'S'
order by 1,2;

rollback;
