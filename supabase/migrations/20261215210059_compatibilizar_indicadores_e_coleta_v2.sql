SET LOCAL lock_timeout = '5s';
CREATE OR REPLACE FUNCTION public.dashboard_pneus_real_v3()
RETURNS json LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$
 SELECT json_build_object('total',count(*)::integer,
 'reforma',count(*) FILTER (WHERE posicao ILIKE '%REFORMA%')::integer,
 'estoque',count(*) FILTER (WHERE posicao ILIKE '%ESTOQUE%' OR posicao IS NULL)::integer)
 FROM public.pneus;
$$;
CREATE OR REPLACE FUNCTION public.contar_total_pneus()
RETURNS bigint LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$ SELECT count(*) FROM public.pneus; $$;
CREATE OR REPLACE FUNCTION public.contar_pneus_reforma()
RETURNS bigint LANGUAGE sql SECURITY INVOKER SET search_path = '' AS $$ SELECT count(*) FROM public.pneus WHERE posicao ILIKE '%REFORMA%'; $$;
ALTER FUNCTION public.atualizar_pneu_pos_inventario() SET search_path TO '';
ALTER FUNCTION public.mover_pneu_para_estoque(text,text) SET search_path TO pg_catalog, public, pg_temp;
ALTER TABLE public.itens_coleta ADD COLUMN pneu_uid text REFERENCES public.pneus(uid), ADD COLUMN empresa_pneu text,
 ADD CONSTRAINT itens_coleta_identidade_completa CHECK ((pneu_uid IS NULL) = (empresa_pneu IS NULL));
CREATE INDEX itens_coleta_pneu_status ON public.itens_coleta (pneu_uid,status_item) WHERE pneu_uid IS NOT NULL;
CREATE FUNCTION public.proteger_identidade_coleta() RETURNS trigger LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
BEGIN
 IF TG_OP = 'UPDATE' AND OLD.pneu_uid IS NOT NULL AND
 (NEW.pneu_uid,NEW.empresa_pneu,NEW.numero_fogo) IS DISTINCT FROM (OLD.pneu_uid,OLD.empresa_pneu,OLD.numero_fogo) THEN
  RAISE EXCEPTION 'O vínculo do item identificado não pode ser alterado.' USING ERRCODE='22023';
 END IF;
 IF NEW.pneu_uid IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public.pneus p WHERE p.uid=NEW.pneu_uid AND p."Emp"=NEW.empresa_pneu AND p."Nr Pneu"=NEW.numero_fogo) THEN
  RAISE EXCEPTION 'A identidade do item não corresponde ao pneu.' USING ERRCODE='22023';
 END IF;
 RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.proteger_identidade_coleta() FROM PUBLIC,anon,authenticated;
CREATE TRIGGER proteger_identidade_coleta BEFORE INSERT OR UPDATE OF pneu_uid,empresa_pneu,numero_fogo ON public.itens_coleta FOR EACH ROW EXECUTE FUNCTION public.proteger_identidade_coleta();
CREATE FUNCTION public.registrar_coleta_frota_v2(pedido uuid,nota text,envio date,garagem integer,reformadora integer,linhas jsonb)
RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path = '' AS $$
DECLARE linha record; vinculo text;
BEGIN
 IF auth.uid() IS NULL OR coalesce(auth.jwt()->>'is_anonymous','false') <> 'false' OR NOT coalesce(auth.jwt()->'app_metadata'->>'frota_perfil'='operador' OR auth.jwt()->'app_metadata'->'frota_operador'='true'::jsonb,false) THEN
  RAISE EXCEPTION 'Acesso de operador necessário.' USING ERRCODE='42501';
 END IF;
 IF pedido IS NULL OR nullif(trim(nota),'') IS NULL OR envio IS NULL OR garagem IS NULL OR reformadora IS NULL OR jsonb_typeof(linhas) IS DISTINCT FROM 'array' THEN
  RAISE EXCEPTION 'Informe os dados da coleta e seus pneus.' USING ERRCODE='22023';
 END IF;
 IF jsonb_array_length(linhas)=0 OR jsonb_array_length(linhas)>500 THEN RAISE EXCEPTION 'Informe de 1 a 500 pneus.' USING ERRCODE='22023'; END IF;
 IF EXISTS (SELECT 1 FROM jsonb_to_recordset(linhas) p(empresa text,fogo text) GROUP BY trim(p.empresa),trim(p.fogo) HAVING count(*)>1) THEN
  RAISE EXCEPTION 'Pneu repetido na coleta.' USING ERRCODE='22023';
 END IF;
 INSERT INTO public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status) VALUES(pedido,trim(nota),envio,garagem,reformadora,'ABERTA') ON CONFLICT(id) DO NOTHING;
 IF NOT FOUND THEN
  IF NOT EXISTS (SELECT 1 FROM public.coletas c WHERE c.id=pedido AND (c.numero_nota,c.data_envio,c.id_garagem,c.id_reformadora) IS NOT DISTINCT FROM (trim(nota),envio,garagem,reformadora))
     OR (SELECT count(*) FROM public.itens_coleta i WHERE i.id_coleta=pedido)<>jsonb_array_length(linhas)
     OR EXISTS (SELECT 1 FROM jsonb_to_recordset(linhas) p(empresa text,fogo text,medida text,marca text,desenho text,dot text,vida text,preco numeric,motivo text)
       WHERE NOT EXISTS (SELECT 1 FROM public.itens_coleta i WHERE i.id_coleta=pedido AND
        (i.empresa_pneu,i.numero_fogo,i.medida,i.marca,i.desenho,i.dot,i.vida,i.valor_reforma,i.motivo_saida) IS NOT DISTINCT FROM
        (trim(p.empresa),trim(p.fogo),p.medida,p.marca,p.desenho,p.dot,p.vida,p.preco,p.motivo))) THEN
   RAISE EXCEPTION 'Identificador de pedido já utilizado com dados diferentes.' USING ERRCODE='22023';
  END IF;
  RETURN pedido;
 END IF;
 FOR linha IN SELECT trim(p.empresa) empresa,trim(p.fogo) fogo,p.medida,p.marca,p.desenho,p.dot,p.vida,p.preco,p.motivo
 FROM jsonb_to_recordset(linhas) p(empresa text,fogo text,medida text,marca text,desenho text,dot text,vida text,preco numeric,motivo text)
 ORDER BY trim(p.empresa),trim(p.fogo)
 LOOP
  IF nullif(linha.empresa,'') IS NULL OR nullif(linha.fogo,'') IS NULL OR linha.preco IS NULL OR linha.preco<0 OR linha.preco::text IN ('NaN','Infinity','-Infinity') THEN RAISE EXCEPTION 'Informe empresa, fogo e preço válido em todas as linhas.' USING ERRCODE='22023'; END IF;
  INSERT INTO public.pneus(uid,"Emp","Nr Pneu",medida,marca,dot,vida,desenho)
   VALUES(linha.empresa||'-'||linha.fogo,linha.empresa,linha.fogo,linha.medida,linha.marca,coalesce(nullif(linha.dot,''),'0000'),linha.vida,linha.desenho)
   ON CONFLICT("Emp","Nr Pneu") DO UPDATE SET medida=excluded.medida,marca=excluded.marca,dot=excluded.dot,vida=excluded.vida,desenho=excluded.desenho
   RETURNING uid INTO vinculo;
  INSERT INTO public.itens_coleta(id_coleta,pneu_uid,empresa_pneu,numero_fogo,medida,marca,modelo,desenho,dot,vida,valor_reforma,motivo_saida,status_item)
   VALUES(pedido,vinculo,linha.empresa,linha.fogo,linha.medida,linha.marca,linha.desenho,linha.desenho,linha.dot,linha.vida,linha.preco,linha.motivo,'NA REFORMADORA');
 END LOOP;
 RETURN pedido;
END $$;
REVOKE ALL ON FUNCTION public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb) FROM PUBLIC,anon;
GRANT EXECUTE ON FUNCTION public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb) TO authenticated;
NOTIFY pgrst, 'reload schema';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE g integer; r integer; p uuid := gen_random_uuid(); emp text := 'CI-'||p::text; fogo text := 'TESTE'; payload jsonb; n bigint;
BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000017","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_perfil":"consulta"}}',true);
 IF (public.dashboard_pneus_real_v3()->>'total')::bigint IS DISTINCT FROM public.contar_total_pneus() THEN RAISE EXCEPTION 'Indicadores divergentes'; END IF;
 BEGIN
  PERFORM public.registrar_coleta_frota_v2(p,'TESTE',current_date,1,1,'[]'::jsonb);
  RAISE EXCEPTION 'Consulta conseguiu executar escrita';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000017","role":"authenticated","is_anonymous":false,"app_metadata":{}}',true);
 IF (public.dashboard_pneus_real_v3()->>'total')::bigint <> 0 THEN RAISE EXCEPTION 'Indicador contorna RLS'; END IF;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000017","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_operador":true}}',true);
 SELECT min(id) INTO g FROM public.garagens;
 SELECT min(id) INTO r FROM public.empresas_reformadoras;
 IF g IS NULL OR r IS NULL THEN RAISE EXCEPTION 'Cadastros auxiliares ausentes'; END IF;
 payload:=jsonb_build_array(jsonb_build_object('empresa',emp,'fogo',fogo,'medida','275/80R22.5','marca','TESTE','desenho','TESTE','dot','0000','vida','1','preco',1,'motivo','REFORMA'));
 BEGIN
  PERFORM public.registrar_coleta_frota_v2(p,'TESTE',current_date,g,r,payload);
  PERFORM public.registrar_coleta_frota_v2(p,'TESTE',current_date,g,r,payload);
  SELECT count(*) INTO n FROM public.itens_coleta i JOIN public.pneus t ON t.uid=i.pneu_uid WHERE i.id_coleta=p AND i.empresa_pneu=emp AND t."Nr Pneu"=fogo;
  IF n<>1 THEN RAISE EXCEPTION 'Vínculo ou idempotência incorretos'; END IF;
  BEGIN
   PERFORM public.registrar_coleta_frota_v2(p,'DIFERENTE',current_date,g,r,payload);
   RAISE EXCEPTION 'Reutilização indevida de pedido';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  BEGIN
   UPDATE public.itens_coleta SET numero_fogo='OUTRO' WHERE id_coleta=p;
   RAISE EXCEPTION 'Identidade alterável';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  RAISE SQLSTATE 'P7777' USING MESSAGE='Rollback intencional do ensaio';
 EXCEPTION WHEN SQLSTATE 'P7777' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.coletas WHERE id=p) OR EXISTS(SELECT 1 FROM public.pneus WHERE "Emp"=emp) THEN RAISE EXCEPTION 'Ensaio deixou registros'; END IF;
END $test$;
RESET ROLE;
