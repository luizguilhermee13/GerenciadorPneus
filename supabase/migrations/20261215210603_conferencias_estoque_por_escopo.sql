SET LOCAL lock_timeout='5s';
CREATE TABLE public.estoque_conferencias_escopo (
 id uuid PRIMARY KEY,
 criado_em timestamptz NOT NULL DEFAULT clock_timestamp(),
 responsavel uuid NOT NULL DEFAULT auth.uid(),
 empresa text NOT NULL CHECK (btrim(empresa)<>'' AND empresa=btrim(empresa)),
 garagem text CHECK (garagem IS NULL OR (btrim(garagem)<>'' AND garagem=btrim(garagem))),
 medida text NOT NULL CHECK (btrim(medida)<>'' AND medida=btrim(medida)),
 sistema integer NOT NULL CHECK (sistema>=0),
 fisico integer NOT NULL CHECK (fisico>=0),
 observacao text NOT NULL DEFAULT '' CHECK (char_length(observacao)<=1000),
 CHECK (sistema=fisico OR btrim(observacao)<>'')
);
ALTER TABLE public.estoque_conferencias_escopo ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.estoque_conferencias_escopo FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.estoque_conferencias_escopo TO authenticated;
GRANT INSERT(id,empresa,garagem,medida,sistema,fisico,observacao) ON public.estoque_conferencias_escopo TO authenticated;
CREATE POLICY conferencia_leitura ON public.estoque_conferencias_escopo FOR SELECT TO authenticated USING (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil' IN ('consulta','operador') OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)));
CREATE POLICY conferencia_insercao ON public.estoque_conferencias_escopo FOR INSERT TO authenticated WITH CHECK (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil'='operador' OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)) AND responsavel=(select auth.uid()));
CREATE INDEX estoque_conferencias_escopo_data ON public.estoque_conferencias_escopo(criado_em DESC,id);
CREATE FUNCTION public.listar_escopos_estoque()
RETURNS TABLE(empresa text,garagem text,medida text,sistema bigint)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path='' AS $$
 SELECT btrim(p."Emp"),nullif(btrim(p.garagem),''),btrim(p.medida),count(*)
 FROM public.pneus p WHERE upper(btrim(p.posicao))='ESTOQUE'
 AND nullif(btrim(p."Emp"),'') IS NOT NULL AND nullif(btrim(p.medida),'') IS NOT NULL
 GROUP BY 1,2,3 ORDER BY 1,2 NULLS FIRST,3;
$$;
REVOKE ALL ON FUNCTION public.listar_escopos_estoque() FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.listar_escopos_estoque() TO authenticated;
CREATE FUNCTION public.validar_conferencia_escopo()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE saldo bigint;
BEGIN
 IF NOT coalesce(((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil'='operador' OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)),false) OR NEW.responsavel IS DISTINCT FROM auth.uid() THEN
  RAISE EXCEPTION 'Acesso de operador necessário.' USING ERRCODE='42501';
 END IF;
 SELECT count(*) INTO saldo FROM public.pneus p
 WHERE upper(btrim(p.posicao))='ESTOQUE' AND btrim(p."Emp")=NEW.empresa
 AND nullif(btrim(p.garagem),'') IS NOT DISTINCT FROM NEW.garagem AND btrim(p.medida)=NEW.medida;
 IF saldo=0 OR saldo IS DISTINCT FROM NEW.sistema::bigint THEN
  RAISE EXCEPTION 'Saldo alterado ou escopo sem registros. Atualize a prévia.' USING ERRCODE='22023';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.validar_conferencia_escopo() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER validar_conferencia_escopo BEFORE INSERT ON public.estoque_conferencias_escopo FOR EACH ROW EXECUTE FUNCTION public.validar_conferencia_escopo();
NOTIFY pgrst,'reload schema';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE e record; p uuid:=gen_random_uuid();
BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000019","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_perfil":"consulta"}}',true);
 SELECT * INTO e FROM public.listar_escopos_estoque() LIMIT 1;
 IF e.sistema IS NULL OR e.sistema<=0 THEN RAISE EXCEPTION 'Escopo ausente'; END IF;
 BEGIN
  INSERT INTO public.estoque_conferencias_escopo(id,empresa,garagem,medida,sistema,fisico) VALUES(p,e.empresa,e.garagem,e.medida,e.sistema,e.sistema);
  RAISE EXCEPTION 'Consulta conseguiu gravar';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000019","role":"authenticated","is_anonymous":false,"app_metadata":{}}',true);
 IF EXISTS(SELECT 1 FROM public.listar_escopos_estoque()) THEN RAISE EXCEPTION 'Sem perfil visualizou estoque'; END IF;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000019","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_operador":true}}',true);
 BEGIN
  INSERT INTO public.estoque_conferencias_escopo(id,empresa,garagem,medida,sistema,fisico,observacao) VALUES(p,e.empresa,e.garagem,e.medida,e.sistema+1,e.sistema,'teste');
  RAISE EXCEPTION 'Saldo adulterado aceito';
 EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
 BEGIN
  INSERT INTO public.estoque_conferencias_escopo(id,empresa,garagem,medida,sistema,fisico) VALUES(p,e.empresa,e.garagem,e.medida,e.sistema,e.sistema+1);
  RAISE EXCEPTION 'Divergência sem justificativa aceita';
 EXCEPTION WHEN check_violation THEN NULL; END;
 BEGIN
  INSERT INTO public.estoque_conferencias_escopo(id,empresa,garagem,medida,sistema,fisico,observacao) VALUES(p,e.empresa,e.garagem,e.medida,e.sistema,e.sistema+1,'Ensaio temporário');
  IF NOT EXISTS(SELECT 1 FROM public.estoque_conferencias_escopo WHERE id=p AND responsavel=auth.uid() AND fisico-sistema=1) THEN RAISE EXCEPTION 'Snapshot incorreto'; END IF;
  BEGIN
   UPDATE public.estoque_conferencias_escopo SET fisico=0 WHERE id=p;
   RAISE EXCEPTION 'Histórico alterável';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  RAISE SQLSTATE 'P7777' USING MESSAGE='Rollback de ensaio';
 EXCEPTION WHEN SQLSTATE 'P7777' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.estoque_conferencias_escopo WHERE id=p) THEN RAISE EXCEPTION 'Ensaio persistido'; END IF;
END $test$;
RESET ROLE;
