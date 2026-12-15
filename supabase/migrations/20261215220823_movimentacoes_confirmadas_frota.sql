SET LOCAL lock_timeout='5s';
CREATE TABLE public.pneu_montagens (
 pneu_uid text PRIMARY KEY REFERENCES public.pneus(uid),
 carro_id uuid NOT NULL REFERENCES public.carros(id),
 posicao text NOT NULL CHECK(posicao IN ('DD','DE','TDE','TDI','TEE','TEI')),
 confirmado_em timestamptz NOT NULL DEFAULT clock_timestamp(),
 confirmado_por uuid NOT NULL,
 UNIQUE(carro_id,posicao)
);
CREATE TABLE public.pneu_eventos (
 id uuid PRIMARY KEY,
 pneu_uid text NOT NULL REFERENCES public.pneus(uid),
 empresa text NOT NULL,
 fogo text NOT NULL,
 carro_id uuid NOT NULL REFERENCES public.carros(id),
 posicao text NOT NULL CHECK(posicao IN ('DD','DE','TDE','TDI','TEE','TEI')),
 ocorrido_em timestamptz NOT NULL DEFAULT clock_timestamp(),
 responsavel uuid NOT NULL,
 tipo text NOT NULL CHECK(tipo IN ('confirmacao','instalacao','retirada','sulco')),
 dados jsonb NOT NULL,
 observacao text NOT NULL CHECK(char_length(btrim(observacao)) BETWEEN 1 AND 500)
);
CREATE INDEX pneu_eventos_pneu ON public.pneu_eventos(pneu_uid,ocorrido_em DESC,id);
CREATE INDEX pneu_eventos_carro ON public.pneu_eventos(carro_id,ocorrido_em DESC,id);
ALTER TABLE public.pneu_montagens ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.pneu_eventos ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.pneu_montagens,public.pneu_eventos FROM PUBLIC,anon,authenticated;
GRANT SELECT ON public.pneu_montagens,public.pneu_eventos TO authenticated;
CREATE POLICY montagens_leitura ON public.pneu_montagens FOR SELECT TO authenticated USING (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil' IN ('consulta','operador') OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)));
CREATE POLICY eventos_leitura ON public.pneu_eventos FOR SELECT TO authenticated USING (((select auth.uid()) IS NOT NULL AND coalesce((select auth.jwt())->>'is_anonymous','false')='false' AND ((select auth.jwt())->'app_metadata'->>'frota_perfil' IN ('consulta','operador') OR (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb)));
CREATE FUNCTION public.proteger_montagem_confirmada() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
 IF EXISTS(SELECT 1 FROM public.pneu_montagens m WHERE m.pneu_uid=OLD.uid) AND
  (NEW.uid,NEW."Emp",NEW."Nr Pneu",NEW.posicao,NEW.localizacao,NEW.garagem,NEW.centro_custo,NEW.status_pneu) IS DISTINCT FROM
  (OLD.uid,OLD."Emp",OLD."Nr Pneu",OLD.posicao,OLD.localizacao,OLD.garagem,OLD.centro_custo,OLD.status_pneu) THEN
  RAISE EXCEPTION 'Use o módulo de movimentação para alterar pneu com montagem confirmada.' USING ERRCODE='22023';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.proteger_montagem_confirmada() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER zz_proteger_montagem_confirmada BEFORE UPDATE ON public.pneus FOR EACH ROW EXECUTE FUNCTION public.proteger_montagem_confirmada();
CREATE FUNCTION public.bloquear_coleta_montada() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path='' AS $$
BEGIN
 IF NEW.status_item='NA REFORMADORA' THEN
  PERFORM 1 FROM public.pneus p WHERE (NEW.pneu_uid IS NOT NULL AND p.uid=NEW.pneu_uid) OR (NEW.pneu_uid IS NULL AND p."Nr Pneu"=NEW.numero_fogo) ORDER BY p.uid FOR UPDATE;
  IF EXISTS(SELECT 1 FROM public.pneu_montagens m JOIN public.pneus p ON p.uid=m.pneu_uid WHERE (NEW.pneu_uid IS NOT NULL AND p.uid=NEW.pneu_uid) OR (NEW.pneu_uid IS NULL AND p."Nr Pneu"=NEW.numero_fogo)) THEN
   RAISE EXCEPTION 'Pneu com montagem confirmada não pode entrar em coleta.' USING ERRCODE='22023';
  END IF;
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.bloquear_coleta_montada() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER bloquear_coleta_montada BEFORE INSERT OR UPDATE OF pneu_uid,numero_fogo,status_item ON public.itens_coleta FOR EACH ROW EXECUTE FUNCTION public.bloquear_coleta_montada();
CREATE FUNCTION frota_fin_privado.registrar_movimento_confirmado(p_id uuid,p_empresa text,p_fogo text,p_tipo text,p_carro uuid,p_posicao text,p_garagem integer,p_mm numeric,p_observacao text,p_confirmado boolean)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
DECLARE p public.pneus%rowtype; m public.pneu_montagens%rowtype; v public.carros%rowtype; g text; d jsonb; entrada jsonb; anterior public.pneu_eventos%rowtype;
BEGIN
 IF NOT public.frota_fin_operador() THEN RAISE EXCEPTION 'Acesso de operador necessário.' USING ERRCODE='42501'; END IF;
 IF p_id IS NULL OR p_tipo IS NULL OR p_tipo NOT IN ('confirmacao','instalacao','retirada','sulco') OR p_carro IS NULL OR p_posicao IS NULL OR p_posicao NOT IN ('DD','DE','TDE','TDI','TEE','TEI') OR p_confirmado IS DISTINCT FROM true OR coalesce(char_length(btrim(p_observacao)),0) NOT BETWEEN 1 AND 500 THEN
  RAISE EXCEPTION 'Confirme a verificação física, posição e observação.' USING ERRCODE='22023';
 END IF;
 IF (p_tipo='sulco' AND (p_mm IS NULL OR p_mm<0 OR p_mm::text IN ('NaN','Infinity','-Infinity') OR p_mm<>round(p_mm,3))) OR (p_tipo<>'sulco' AND p_mm IS NOT NULL) OR (p_tipo='retirada' AND p_garagem IS NULL) OR (p_tipo<>'retirada' AND p_garagem IS NOT NULL) THEN
  RAISE EXCEPTION 'Dados da operação inválidos.' USING ERRCODE='22023';
 END IF;
 entrada:=jsonb_build_object('garagem_id',p_garagem,'mm',p_mm);
 PERFORM pg_advisory_xact_lock(hashtextextended(p_id::text,23));
 SELECT * INTO anterior FROM public.pneu_eventos WHERE id=p_id;
 IF FOUND THEN
  IF (anterior.empresa,anterior.fogo,anterior.tipo,anterior.carro_id,anterior.posicao,anterior.observacao,anterior.responsavel,anterior.dados->'entrada') IS NOT DISTINCT FROM (btrim(p_empresa),btrim(p_fogo),p_tipo,p_carro,p_posicao,btrim(p_observacao),auth.uid(),entrada) THEN RETURN p_id; END IF;
  RAISE EXCEPTION 'Identificador já utilizado para outra operação.' USING ERRCODE='22023';
 END IF;
 SELECT * INTO p FROM public.pneus WHERE "Emp"=btrim(p_empresa) AND "Nr Pneu"=btrim(p_fogo) FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Pneu não encontrado.' USING ERRCODE='22023'; END IF;
 SELECT * INTO v FROM public.carros WHERE id=p_carro FOR UPDATE;
 IF NOT FOUND THEN RAISE EXCEPTION 'Veículo não encontrado.' USING ERRCODE='22023'; END IF;
 SELECT * INTO m FROM public.pneu_montagens WHERE pneu_uid=p.uid;
 IF p_tipo IN ('confirmacao','instalacao') THEN
  IF m.pneu_uid IS NOT NULL OR v.status IS DISTINCT FROM 'ATIVO' OR upper(btrim(coalesce(p.status_pneu,''))) IN ('SUCATA','BAIXADO','PARA REFORMAR','PARA CONSERTO') OR EXISTS(SELECT 1 FROM public.pneu_analises_sucata a WHERE a.pneu_uid=p.uid AND a.estado IN ('analise','favoravel')) OR EXISTS(SELECT 1 FROM public.itens_coleta i WHERE i.status_item='NA REFORMADORA' AND (i.pneu_uid=p.uid OR (i.pneu_uid IS NULL AND i.numero_fogo=p."Nr Pneu"))) THEN
   RAISE EXCEPTION 'Pneu ou veículo indisponível: montagem, coleta, sucata ou situação pendente.' USING ERRCODE='22023';
  END IF;
  IF (p_tipo='instalacao' AND upper(btrim(coalesce(p.posicao,'')))<>'ESTOQUE') OR (p_tipo='confirmacao' AND upper(btrim(coalesce(p.posicao,''))) NOT IN ('',p_posicao)) THEN RAISE EXCEPTION 'Posição cadastrada incompatível com a operação.' USING ERRCODE='22023'; END IF;
  SELECT nome INTO g FROM public.garagens WHERE id=v.id_garagem;
  IF g IS NULL OR v.garagem_nome IS DISTINCT FROM g OR (nullif(btrim(p.garagem),'') IS NOT NULL AND btrim(p.garagem)<>g) THEN RAISE EXCEPTION 'Garagem inconsistente. Confira o cadastro.' USING ERRCODE='22023'; END IF;
  d:=jsonb_build_object('posicao_anterior',p.posicao,'garagem_anterior',p.garagem,'garagem',g);
  UPDATE public.pneus SET posicao=p_posicao,localizacao=NULL,garagem=g,centro_custo=CASE WHEN centro_custo='ESTOQUE' THEN NULL ELSE centro_custo END WHERE uid=p.uid;
  INSERT INTO public.pneu_montagens(pneu_uid,carro_id,posicao,confirmado_por) VALUES(p.uid,p_carro,p_posicao,auth.uid());
 ELSE
  IF m.pneu_uid IS NULL OR m.carro_id IS DISTINCT FROM p_carro OR m.posicao IS DISTINCT FROM p_posicao THEN RAISE EXCEPTION 'Montagem não confirmada ou divergente.' USING ERRCODE='22023'; END IF;
  IF p_tipo='retirada' THEN
   SELECT nome INTO g FROM public.garagens WHERE id=p_garagem;
   IF g IS NULL THEN RAISE EXCEPTION 'Garagem de destino inexistente.' USING ERRCODE='22023'; END IF;
   DELETE FROM public.pneu_montagens WHERE pneu_uid=p.uid;
   UPDATE public.pneus SET posicao='ESTOQUE',localizacao=NULL,garagem=g,centro_custo='ESTOQUE' WHERE uid=p.uid;
   d:=jsonb_build_object('destino','ESTOQUE','garagem',g);
  ELSE
   UPDATE public.pneus SET sulco_atual=p_mm WHERE uid=p.uid;
   d:=jsonb_build_object('mm',p_mm,'sulco_anterior',p.sulco_atual);
  END IF;
 END IF;
 INSERT INTO public.pneu_eventos(id,pneu_uid,empresa,fogo,carro_id,posicao,responsavel,tipo,dados,observacao)
 VALUES(p_id,p.uid,p."Emp",p."Nr Pneu",p_carro,p_posicao,auth.uid(),p_tipo,d||jsonb_build_object('entrada',entrada),btrim(p_observacao));
 RETURN p_id;
END $$;
REVOKE ALL ON FUNCTION frota_fin_privado.registrar_movimento_confirmado(uuid,text,text,text,uuid,text,integer,numeric,text,boolean) FROM PUBLIC,anon,authenticated;
GRANT EXECUTE ON FUNCTION frota_fin_privado.registrar_movimento_confirmado(uuid,text,text,text,uuid,text,integer,numeric,text,boolean) TO authenticated;
CREATE FUNCTION public.registrar_movimento_confirmado(p_id uuid,p_empresa text,p_fogo text,p_tipo text,p_carro uuid,p_posicao text,p_garagem integer,p_mm numeric,p_observacao text,p_confirmado boolean)
RETURNS uuid LANGUAGE sql SECURITY INVOKER SET search_path='' AS $$
 SELECT frota_fin_privado.registrar_movimento_confirmado(p_id,p_empresa,p_fogo,p_tipo,p_carro,p_posicao,p_garagem,p_mm,p_observacao,p_confirmado)
$$;
REVOKE ALL ON FUNCTION public.registrar_movimento_confirmado(uuid,text,text,text,uuid,text,integer,numeric,text,boolean) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.registrar_movimento_confirmado(uuid,text,text,text,uuid,text,integer,numeric,text,boolean) TO authenticated;
NOTIFY pgrst,'reload schema';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE e text:='TESTE-'||gen_random_uuid()::text; c uuid; g integer; nome text; id1 uuid:=gen_random_uuid(); id2 uuid:=gen_random_uuid(); id3 uuid:=gen_random_uuid(); id4 uuid:=gen_random_uuid();
BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000023","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_perfil":"consulta"}}',true);
 BEGIN
  PERFORM public.registrar_movimento_confirmado(id1,e,'001','instalacao',null,'DD',null,null,'Teste',true);
  RAISE EXCEPTION 'Consulta gravou';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000023","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_operador":true}}',true);
 SELECT ga.id,ga.nome INTO g,nome FROM public.garagens ga ORDER BY ga.id LIMIT 1;
 BEGIN
  INSERT INTO public.carros(numero_carro,id_garagem,garagem_nome,status) VALUES(e,g,nome,'ATIVO') RETURNING id INTO c;
  INSERT INTO public.pneus(uid,"Emp","Nr Pneu",posicao,dot) VALUES(e||'-001',e,'001','ESTOQUE','0000'),(e||'-002',e,'002','ESTOQUE','0000'),(e||'-003',e,'003','DE','0000');
  PERFORM public.registrar_movimento_confirmado(id1,e,'001','instalacao',c,'DD',null,null,'Teste',true);
  PERFORM public.registrar_movimento_confirmado(id1,e,'001','instalacao',c,'DD',null,null,'Teste',true);
  BEGIN
   PERFORM public.registrar_movimento_confirmado(gen_random_uuid(),e,'002','instalacao',c,'DD',null,null,'Teste',true);
   RAISE EXCEPTION 'Posição duplicada';
  EXCEPTION WHEN unique_violation THEN NULL; END;
  BEGIN
   UPDATE public.pneus SET posicao='ESTOQUE' WHERE uid=e||'-001';
   RAISE EXCEPTION 'Alteração direta aceita';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  PERFORM public.registrar_movimento_confirmado(id2,e,'001','sulco',c,'DD',null,7.5,'Teste',true);
  IF (SELECT sulco_atual FROM public.pneus WHERE uid=e||'-001') IS DISTINCT FROM 7.5::numeric THEN RAISE EXCEPTION 'Sulco ausente'; END IF;
  PERFORM public.registrar_movimento_confirmado(id3,e,'001','retirada',c,'DD',g,null,'Teste',true);
  IF EXISTS(SELECT 1 FROM public.pneu_montagens WHERE pneu_uid=e||'-001') OR NOT EXISTS(SELECT 1 FROM public.pneus WHERE uid=e||'-001' AND posicao='ESTOQUE') THEN RAISE EXCEPTION 'Retirada incorreta'; END IF;
  PERFORM public.registrar_movimento_confirmado(id4,e,'003','confirmacao',c,'DE',null,null,'Teste',true);
  IF (SELECT count(*) FROM public.pneu_eventos WHERE empresa=e)<>4 THEN RAISE EXCEPTION 'Histórico divergente'; END IF;
  RAISE SQLSTATE 'P7777' USING MESSAGE='Rollback intencional';
 EXCEPTION WHEN SQLSTATE 'P7777' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.pneus WHERE "Emp"=e) OR EXISTS(SELECT 1 FROM public.carros WHERE numero_carro=e) OR EXISTS(SELECT 1 FROM public.pneu_eventos WHERE empresa=e) THEN RAISE EXCEPTION 'Ensaio persistiu'; END IF;
END $test$;
RESET ROLE;
