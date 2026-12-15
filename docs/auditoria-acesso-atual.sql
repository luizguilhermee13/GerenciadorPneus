-- Auditoria somente leitura: executar no projeto correto.
SELECT c.relname, c.relkind, c.relrowsecurity,
  has_table_privilege('anon',c.oid,'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER') AS acesso_anonimo,
  has_table_privilege('authenticated',c.oid,'SELECT') AS leitura_autenticada
FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
WHERE n.nspname='public' AND c.relkind IN ('r','v') ORDER BY c.relname;
SELECT p.proname, pg_get_function_identity_arguments(p.oid) AS argumentos,
  p.prosecdef AS security_definer,
  has_function_privilege('anon',p.oid,'EXECUTE') AS acesso_anonimo
FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
WHERE n.nspname='public' ORDER BY p.proname;
SELECT (SELECT count(*) FROM public.pneus) AS pneus,
       (SELECT count(*) FROM public.carros) AS carros;
