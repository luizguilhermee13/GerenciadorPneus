SET LOCAL lock_timeout='5s';
CREATE TABLE public.pneu_analises_sucata (
 id uuid PRIMARY KEY,
 pneu_uid text NOT NULL REFERENCES public.pneus(uid),
 empresa text NOT NULL,
 fogo text NOT NULL,
 motivo text NOT NULL CHECK (char_length(btrim(motivo)) BETWEEN 1 AND 500),
 estado text NOT NULL DEFAULT 'analise' CHECK (estado IN ('analise','favoravel','rejeitada')),
 criado_em timestamptz NOT NULL DEFAULT clock_timestamp(),
 criado_por uuid NOT NULL DEFAULT auth.uid(),
 dados jsonb NOT NULL DEFAULT '{}'::jsonb,
 decidido_em timestamptz,
 decidido_por uuid,
 justificativa text CHECK (justificativa IS NULL OR char_length(btrim(justificativa)) BETWEEN 1 AND 500),
 CHECK ((estado='analise' AND decidido_em IS NULL AND decidido_por IS NULL AND justificativa IS NULL) OR (estado<>'analise' AND decidido_em IS NOT NULL AND decidido_por IS NOT NULL AND justificativa IS NOT NULL))
);
CREATE UNIQUE INDEX pneu_analise_sucata_ativa ON public.pneu_analises_sucata(pneu_uid) WHERE estado IN ('analise','favoravel');
CREATE INDEX pneu_analises_sucata_fila ON public.pneu_analises_sucata(estado,criado_em DESC,id);
CREATE INDEX IF NOT EXISTS itens_coleta_fogo_sem_vinculo ON public.itens_coleta(numero_fogo) WHERE pneu_uid IS NULL;
ALTER TABLE public.pneu_analises_sucata ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.pneu_analises_sucata FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.pneu_analises_sucata TO authenticated;
GRANT INSERT(id,pneu_uid,motivo) ON public.pneu_analises_sucata TO authenticated;
GRANT UPDATE(estado,justificativa) ON public.pneu_analises_sucata TO authenticated;
CREATE POLICY analise_sucata_leitura ON public.pneu_analises_sucata FOR SELECT TO authenticated USING (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil' IN ('consulta','operador') OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)));
CREATE POLICY analise_sucata_insercao ON public.pneu_analises_sucata FOR INSERT TO authenticated WITH CHECK (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil'='operador' OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)) AND criado_por=(select auth.uid()) AND estado='analise');
CREATE POLICY analise_sucata_decisao ON public.pneu_analises_sucata FOR UPDATE TO authenticated USING (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil'='operador' OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)) AND estado='analise') WITH CHECK (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil'='operador' OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)) AND estado IN ('favoravel','rejeitada') AND decidido_por=(select auth.uid()));
CREATE FUNCTION public.validar_analise_sucata()
RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
DECLARE p public.pneus%rowtype; abertas bigint; ambiguas bigint;
BEGIN
 IF NOT coalesce(((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil'='operador' OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)),false) THEN RAISE EXCEPTION 'Acesso de operador necessário.' USING ERRCODE='42501'; END IF;
 SELECT * INTO p FROM public.pneus WHERE uid=NEW.pneu_uid FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Pneu não encontrado.' USING ERRCODE='22023'; END IF;
 IF TG_OP='INSERT' THEN
  IF NEW.criado_por IS DISTINCT FROM auth.uid() THEN RAISE EXCEPTION 'Autor inválido.' USING ERRCODE='42501'; END IF;
  NEW.empresa:=p."Emp"; NEW.fogo:=p."Nr Pneu";
  NEW.motivo:=btrim(NEW.motivo);
  NEW.dados:=jsonb_build_object('marca',p.marca,'medida',p.medida,'vida',p.vida,'dot',p.dot,'posicao',p.posicao,'garagem',p.garagem,'status_pneu',p.status_pneu);
  RETURN NEW;
 END IF;
 IF OLD.estado<>'analise' OR NEW.estado NOT IN ('favoravel','rejeitada') OR nullif(btrim(NEW.justificativa),'') IS NULL THEN
  RAISE EXCEPTION 'Transição ou justificativa inválida.' USING ERRCODE='22023';
 END IF;
 IF NEW.estado='favoravel' THEN
  IF (p."Emp",p."Nr Pneu") IS DISTINCT FROM (OLD.empresa,OLD.fogo) OR upper(btrim(coalesce(p.posicao,'')))<>'ESTOQUE' OR upper(btrim(coalesce(p.status_pneu,'')))='SUCATA' THEN
   RAISE EXCEPTION 'Identidade ou posição não permite parecer favorável. Confira o cadastro.' USING ERRCODE='22023';
  END IF;
  SELECT count(*) INTO abertas FROM public.itens_coleta WHERE pneu_uid=p.uid AND status_item='NA REFORMADORA';
  SELECT count(*) INTO ambiguas FROM public.itens_coleta WHERE pneu_uid IS NULL AND numero_fogo=p."Nr Pneu" AND status_item='NA REFORMADORA';
  IF abertas>0 OR ambiguas>0 THEN RAISE EXCEPTION 'Coleta aberta ou histórico sem vínculo pode envolver este pneu.' USING ERRCODE='22023'; END IF;
 END IF;
 NEW.justificativa:=btrim(NEW.justificativa); NEW.decidido_em:=clock_timestamp(); NEW.decidido_por:=auth.uid();
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.validar_analise_sucata() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER validar_analise_sucata BEFORE INSERT OR UPDATE ON public.pneu_analises_sucata FOR EACH ROW EXECUTE FUNCTION public.validar_analise_sucata();
NOTIFY pgrst,'reload schema';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE u text; livre text; id1 uuid:=gen_random_uuid(); id2 uuid:=gen_random_uuid(); id3 uuid:=gen_random_uuid();
BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000020","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_perfil":"consulta"}}',true);
 SELECT uid INTO u FROM public.pneus WHERE upper(btrim(coalesce(posicao,'')))<>'ESTOQUE' ORDER BY uid LIMIT 1;
 IF u IS NULL THEN RAISE EXCEPTION 'Fixture sem pneu fora de estoque'; END IF;
 BEGIN
  INSERT INTO public.pneu_analises_sucata(id,pneu_uid,motivo) VALUES(id1,u,'Ensaio');
  RAISE EXCEPTION 'Consulta gravou';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000020","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_operador":true}}',true);
 SELECT p.uid INTO livre FROM public.pneus p WHERE upper(btrim(p.posicao))='ESTOQUE' AND upper(btrim(coalesce(p.status_pneu,'')))<>'SUCATA' AND NOT EXISTS(SELECT 1 FROM public.itens_coleta i WHERE i.status_item='NA REFORMADORA' AND (i.pneu_uid=p.uid OR (i.pneu_uid IS NULL AND i.numero_fogo=p."Nr Pneu"))) ORDER BY p.uid LIMIT 1;
 IF livre IS NULL THEN RAISE EXCEPTION 'Nenhum candidato livre para ensaio'; END IF;
 BEGIN
  INSERT INTO public.pneu_analises_sucata(id,pneu_uid,motivo) VALUES(id1,u,'Ensaio');
  IF NOT EXISTS(SELECT 1 FROM public.pneu_analises_sucata WHERE id=id1 AND criado_por=auth.uid() AND estado='analise') THEN RAISE EXCEPTION 'Autoria incorreta'; END IF;
  BEGIN
   INSERT INTO public.pneu_analises_sucata(id,pneu_uid,motivo) VALUES(id3,u,'Duplicado');
   RAISE EXCEPTION 'Duplicidade aceita';
  EXCEPTION WHEN unique_violation THEN NULL; END;
  BEGIN
   UPDATE public.pneu_analises_sucata SET estado='favoravel',justificativa='Ensaio' WHERE id=id1;
   RAISE EXCEPTION 'Pneu fora de estoque aprovado';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  UPDATE public.pneu_analises_sucata SET estado='rejeitada',justificativa='Ensaio' WHERE id=id1;
  INSERT INTO public.pneu_analises_sucata(id,pneu_uid,motivo) VALUES(id2,livre,'Ensaio');
  UPDATE public.pneu_analises_sucata SET estado='favoravel',justificativa='Ensaio' WHERE id=id2;
  IF NOT EXISTS(SELECT 1 FROM public.pneu_analises_sucata WHERE id=id2 AND estado='favoravel' AND decidido_por=auth.uid()) THEN RAISE EXCEPTION 'Decisão ausente'; END IF;
  IF EXISTS(SELECT 1 FROM public.pneus WHERE uid=livre AND upper(btrim(coalesce(status_pneu,'')))='SUCATA') THEN RAISE EXCEPTION 'Baixa física indevida'; END IF;
  BEGIN
   DELETE FROM public.pneu_analises_sucata WHERE id=id2;
   RAISE EXCEPTION 'Histórico excluível';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  RAISE SQLSTATE 'P7777' USING MESSAGE='Rollback de ensaio';
 EXCEPTION WHEN SQLSTATE 'P7777' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.pneu_analises_sucata WHERE id IN(id1,id2,id3)) THEN RAISE EXCEPTION 'Ensaio persistido'; END IF;
END $test$;
RESET ROLE;
