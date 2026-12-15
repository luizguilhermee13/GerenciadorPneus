SET LOCAL lock_timeout='5s';
create table public.frota_importacoes (
 id uuid primary key default gen_random_uuid(), tipo text not null, arquivo text not null,
 quantidade integer not null, assinatura text not null unique,
 criado_em timestamptz not null default now(), criado_por uuid not null
);
alter table public.frota_importacoes enable row level security;
revoke all on public.frota_importacoes from public,anon,authenticated;
grant select on public.frota_importacoes to authenticated;
create policy leitura on public.frota_importacoes for select to authenticated using ((select auth.uid()) is not null and coalesce((select auth.jwt())->>'is_anonymous','false')='false' and ((select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta','operador') or (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb));

create function frota_fin_privado.importar_lote_frota(p_tipo text,p_arquivo text,p_linhas jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
 lote uuid;
 n integer;
 r jsonb;
 empresa text;
 fogo text;
 prefixo text;
 carro uuid;
 pneu text;
 fornecedor uuid;
 categoria uuid;
 assinatura text;
 v_data date;
 v_pos text;
begin
 if not public.frota_fin_operador() then raise exception 'Acesso de operador necessário.' using errcode='42501'; end if;
 if p_tipo is null or p_tipo not in ('pneus','carros','notas') or
   jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Lote inválido.'; end if;
 n := jsonb_array_length(p_linhas);
 if n not between 1 and 500 or length(coalesce(p_arquivo,'')) not between 1 and 255 then
  raise exception 'Informe um arquivo e um lote de 1 a 500 registros.';
 end if;
 if octet_length(p_linhas::text)>1048576 then raise exception 'Lote excede 1 MB.' using errcode='22023'; end if;
 assinatura := md5(p_tipo || ':' || (select jsonb_agg(v order by v)::text from jsonb_array_elements(p_linhas) e(v)));
 perform pg_advisory_xact_lock(hashtextextended('importar_lote_frota:'||p_tipo,0));
 insert into public.frota_importacoes(tipo,arquivo,quantidade,assinatura,criado_por)
  values(p_tipo,p_arquivo,n,assinatura,auth.uid()) returning id into lote;
 for r in select value from jsonb_array_elements(p_linhas)
 loop
  empresa := nullif(btrim(r->>'empresa'),'');
  fogo := nullif(btrim(r->>'fogo'),'');
  prefixo := nullif(btrim(r->>'prefixo'),'');
  v_pos := upper(btrim(r->>'posicao'));
  if p_tipo='pneus' then
   if empresa is null or fogo is null then raise exception 'Empresa e fogo são obrigatórios.'; end if;
   insert into public.pneus(uid,"Emp","Nr Pneu",dot,marca,medida,vida)
   values(coalesce(nullif(btrim(r->>'uid'),''),empresa||'-'||fogo),empresa,fogo,
     coalesce(nullif(btrim(r->>'dot'),''),'0000'),nullif(btrim(r->>'marca'),''),nullif(btrim(r->>'medida'),''),nullif(btrim(r->>'vida'),''));
  elsif p_tipo='carros' then
   if prefixo is null or exists(select from public.carros where numero_carro=prefixo) then
    raise exception 'Prefixo ausente ou já cadastrado: %',prefixo using errcode='23505';
   end if;
   insert into public.carros(numero_carro,garagem_nome,tipo,ano)
   values(prefixo,nullif(btrim(r->>'garagem'),''),nullif(btrim(r->>'tipo'),''),nullif(r->>'ano','')::integer);
  else
   select id into fornecedor from public.fin_fornecedores where lower(btrim(nome))=lower(btrim(r->>'fornecedor'));
   select id into categoria from public.fin_categorias where lower(btrim(nome))=lower(btrim(r->>'categoria'));
   if fornecedor is null or categoria is null then raise exception 'Fornecedor ou categoria não cadastrado.'; end if;
   perform public.registrar_nota_pneu(
    jsonb_build_object('id',gen_random_uuid(),'numero',r->>'numero','serie',r->>'serie','emissao',r->>'emissao','empresa',empresa,
      'garagem',r->>'garagem','fornecedor_id',fornecedor,'condicao',r->>'condicao','total',(r->>'total')::numeric,
      'observacao','Importação '||lote::text),
    jsonb_build_array(jsonb_build_object('categoria_id',categoria,'descricao',r->>'descricao',
      'quantidade',(r->>'quantidade')::numeric,'unitario',(r->>'unitario')::numeric)),
    jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',r->>'vencimento','valor',(r->>'total')::numeric)));
  end if;
 end loop;
 return lote;
end $$;
revoke all on function frota_fin_privado.importar_lote_frota(text,text,jsonb) from public,anon,authenticated;
grant execute on function frota_fin_privado.importar_lote_frota(text,text,jsonb) to authenticated;
create function public.importar_lote_frota(p_tipo text,p_arquivo text,p_linhas jsonb) returns uuid language sql security invoker set search_path='' as $wrapper$
 select frota_fin_privado.importar_lote_frota(p_tipo,p_arquivo,p_linhas)
$wrapper$;
revoke all on function public.importar_lote_frota(text,text,jsonb) from public,anon;
grant execute on function public.importar_lote_frota(text,text,jsonb) to authenticated;
notify pgrst, 'reload schema';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE e text:='TESTE-'||gen_random_uuid()::text; f text; g text; lote uuid; fornecedor text; categoria text; dia date:=(now() at time zone 'America/Sao_Paulo')::date; payload jsonb;
BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000022","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_perfil":"consulta"}}',true);
 BEGIN
  PERFORM public.importar_lote_frota('pneus','teste.csv','[]');
  RAISE EXCEPTION 'Consulta gravou';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000022","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_operador":true}}',true);
 SELECT "Emp","Nr Pneu" INTO g,f FROM public.pneus ORDER BY uid LIMIT 1;
 BEGIN
  PERFORM public.importar_lote_frota('pneus','invalido.csv',jsonb_build_array(jsonb_build_object('empresa',e,'fogo','0001'),jsonb_build_object('empresa',g,'fogo',f)));
  RAISE EXCEPTION 'Lote parcialmente aceito';
 EXCEPTION WHEN unique_violation THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.pneus WHERE "Emp"=e) THEN RAISE EXCEPTION 'Importação parcial'; END IF;
 BEGIN
  payload:=jsonb_build_array(jsonb_build_object('empresa',e,'fogo','0001','dot','0010'));
  lote:=public.importar_lote_frota('pneus','teste.csv',payload);
  IF NOT EXISTS(SELECT 1 FROM public.pneus WHERE "Emp"=e AND "Nr Pneu"='0001' AND dot='0010') THEN RAISE EXCEPTION 'Zeros perdidos'; END IF;
  BEGIN
   PERFORM public.importar_lote_frota('pneus','reenvio.csv',payload);
   RAISE EXCEPTION 'Duplicidade aceita';
  EXCEPTION WHEN unique_violation THEN NULL; END;
  PERFORM public.importar_lote_frota('carros','veiculos.csv',jsonb_build_array(jsonb_build_object('prefixo',e)));
  IF NOT EXISTS(SELECT 1 FROM public.carros WHERE numero_carro=e) THEN RAISE EXCEPTION 'Veículo ausente'; END IF;
  fornecedor:=e;
  INSERT INTO public.fin_fornecedores(nome) VALUES(fornecedor);
  SELECT nome INTO categoria FROM public.fin_categorias WHERE grupo='pneu' LIMIT 1;
  PERFORM public.importar_lote_frota('notas','notas.csv',jsonb_build_array(jsonb_build_object('numero','001','emissao',dia,'empresa',e,'garagem','Teste','fornecedor',fornecedor,'categoria',categoria,'descricao','Teste','quantidade','1','unitario','10.005','total','10.01','condicao','À vista','vencimento',dia)));
  IF NOT EXISTS(SELECT 1 FROM public.fin_notas WHERE empresa=e AND total=10.01) THEN RAISE EXCEPTION 'Nota ausente'; END IF;
  IF NOT EXISTS(SELECT 1 FROM public.frota_importacoes WHERE id=lote AND criado_por=auth.uid() AND quantidade=1) THEN RAISE EXCEPTION 'Histórico ausente'; END IF;
  RAISE SQLSTATE 'P7777' USING MESSAGE='Rollback de ensaio';
 EXCEPTION WHEN SQLSTATE 'P7777' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.pneus WHERE "Emp"=e) OR EXISTS(SELECT 1 FROM public.carros WHERE numero_carro=e) OR EXISTS(SELECT 1 FROM public.fin_notas WHERE empresa=e) OR EXISTS(SELECT 1 FROM public.frota_importacoes WHERE id=lote) THEN RAISE EXCEPTION 'Ensaio persistiu'; END IF;
END $test$;
RESET ROLE;
