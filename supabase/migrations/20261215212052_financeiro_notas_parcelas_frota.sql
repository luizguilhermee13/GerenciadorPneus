SET LOCAL lock_timeout='5s';
CREATE SCHEMA frota_fin_privado;
REVOKE ALL ON SCHEMA frota_fin_privado FROM PUBLIC,anon,authenticated;
GRANT USAGE ON SCHEMA frota_fin_privado TO authenticated;
create table public.fin_fornecedores (
  id uuid primary key default gen_random_uuid(),
  nome text not null check (btrim(nome) <> ''),
  documento text,
  criado_em timestamptz not null default now(),
  criado_por uuid not null default auth.uid()
);
create unique index fin_fornecedor_nome on public.fin_fornecedores (lower(btrim(nome)));
create unique index fin_fornecedor_doc on public.fin_fornecedores (documento) where documento is not null;
create table public.fin_categorias (
  id uuid primary key default gen_random_uuid(), nome text not null check (btrim(nome) <> ''),
  grupo text not null check (grupo in ('pneu','recapagem','conserto','ferramenta','material','outros')),
  criado_em timestamptz not null default now(), criado_por uuid default auth.uid()
);
create unique index fin_categoria_nome on public.fin_categorias (lower(btrim(nome)));
insert into public.fin_categorias(nome,grupo) values
 ('Compra de pneus novos','pneu'),('Recapagens','recapagem'),('Consertos','conserto'),
 ('Compra de ferramentas','ferramenta'),('Materiais e suprimentos','material'),('Outros serviços','outros');
create table public.fin_notas (
  id uuid primary key, numero text not null check (btrim(numero) <> ''),
  serie text not null, emissao date not null, empresa text not null check (btrim(empresa) <> ''),
  garagem text not null check (btrim(garagem) <> ''),
  fornecedor_id uuid not null references public.fin_fornecedores(id),
  coleta_id uuid references public.coletas(id), condicao text not null check (btrim(condicao) <> ''),
  observacao text not null, total numeric(14,2) not null check (total > 0),
  criado_em timestamptz not null default now(), criado_por uuid not null,
  unique (empresa,fornecedor_id,serie,numero)
);
create index fin_notas_emissao on public.fin_notas (emissao,id);
create table public.fin_itens (
  id uuid primary key default gen_random_uuid(), nota_id uuid not null references public.fin_notas(id),
  categoria_id uuid not null references public.fin_categorias(id), descricao text not null check (btrim(descricao) <> ''),
  quantidade numeric(12,3) not null check (quantidade > 0),
  unitario numeric(14,4) not null check (unitario > 0),
  total numeric(14,2) generated always as (round(quantidade*unitario,2)) stored check (total > 0),
  coleta_item_id uuid unique references public.itens_coleta(id)
);
create index fin_itens_nota on public.fin_itens(nota_id);
create table public.fin_parcelas (
  id uuid primary key default gen_random_uuid(), nota_id uuid not null references public.fin_notas(id),
  ordem integer not null, vencimento date not null, valor numeric(14,2) not null check (valor > 0),
  pago_em date, pago_por uuid, unique (nota_id,ordem)
);

create function public.frota_fin_operador() returns boolean
language sql stable security invoker set search_path = '' as $$
  select auth.uid() is not null and coalesce(auth.jwt()->>'is_anonymous','false')='false' and coalesce(
    auth.jwt()->'app_metadata'->>'frota_perfil' = 'operador'
    or auth.jwt()->'app_metadata'->'frota_operador' = 'true'::jsonb, false)
$$;
revoke all on function public.frota_fin_operador() from public, anon;
grant execute on function public.frota_fin_operador() to authenticated;

do $$
declare t text;
begin
 foreach t in array array['fin_fornecedores','fin_categorias','fin_notas','fin_itens','fin_parcelas'] loop
  execute format('alter table public.%I enable row level security',t);
  execute format('revoke all on public.%I from public, anon, authenticated',t);
  execute format('grant select on public.%I to authenticated',t);
  execute format($p$create policy leitura on public.%I for select to authenticated using ((select auth.uid()) is not null and coalesce((select auth.jwt())->>'is_anonymous','false')='false' and (
   (select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta','operador')
   or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb))$p$,t);
  if t in ('fin_fornecedores','fin_categorias') then
    execute format('grant insert (nome,%I) on public.%I to authenticated',
      case when t='fin_fornecedores' then 'documento' else 'grupo' end,t);
    execute format('create policy inserir on public.%I for insert to authenticated with check ((select public.frota_fin_operador()))',t);
  end if;
 end loop;
end $$;

create function frota_fin_privado.registrar_nota_pneu(p_nota jsonb,p_itens jsonb,p_parcelas jsonb)
returns uuid language plpgsql security definer set search_path = '' as $$
declare
 n public.fin_notas%rowtype;
 i record;
 p record;
 conferido numeric;
begin
 if not public.frota_fin_operador() then raise exception 'Acesso de operador necessário.' using errcode='42501'; end if;
 if jsonb_typeof(p_nota) is distinct from 'object' or jsonb_typeof(p_itens) is distinct from 'array'
   or jsonb_typeof(p_parcelas) is distinct from 'array' then raise exception 'Informe nota, itens e parcelas.'; end if;
 if jsonb_array_length(p_itens) not between 1 and 500 or jsonb_array_length(p_parcelas) not between 1 and 120 then
   raise exception 'Informe de 1 a 500 itens e de 1 a 120 parcelas.';
 end if;
 n := jsonb_populate_record(null::public.fin_notas,p_nota);
 if n.id is null then raise exception 'Identificador da nota obrigatório.' using errcode='22023'; end if;
 if n.total is distinct from (p_nota->>'total')::numeric or exists (
   select 1 from jsonb_to_recordset(p_itens) x(quantidade numeric,unitario numeric)
   where x.quantidade is null or x.unitario is null or x.quantidade<=0 or x.unitario<=0
     or x.quantidade<>round(x.quantidade,3) or x.unitario<>round(x.unitario,4)
     or x.quantidade::text in ('NaN','Infinity','-Infinity') or x.unitario::text in ('NaN','Infinity','-Infinity')
 ) or exists (select 1 from jsonb_to_recordset(p_parcelas) x(valor numeric)
 where x.valor is null or x.valor<=0 or x.valor<>round(x.valor,2) or x.valor::text in ('NaN','Infinity','-Infinity')) 
 or n.total::text in ('NaN','Infinity','-Infinity') then raise exception 'Precisão ou valor inválido.' using errcode='22023'; end if;
 -- Serialize invoices against the same collection before checking consolidated charges.
 if n.coleta_id is not null then
  perform 1 from public.coletas where id=n.coleta_id for update;
  if not found then raise exception 'Coleta inexistente.' using errcode='22023'; end if;
 end if;
 select sum(round(x.quantidade::numeric(12,3)*x.unitario::numeric(14,4),2)) into conferido
   from jsonb_to_recordset(p_itens) x(quantidade numeric,unitario numeric);
 if n.total is null or n.total is distinct from conferido or n.total is distinct from (
   select sum(x.valor::numeric(14,2)) from jsonb_to_recordset(p_parcelas) x(valor numeric)
 ) then raise exception 'O total da nota deve coincidir com os itens e as parcelas.' using errcode='22023'; end if;

 insert into public.fin_notas(id,numero,serie,emissao,empresa,garagem,fornecedor_id,coleta_id,condicao,observacao,total,criado_por)
 values(n.id,btrim(n.numero),btrim(coalesce(n.serie,'')),n.emissao,btrim(n.empresa),btrim(n.garagem),
        n.fornecedor_id,n.coleta_id,btrim(n.condicao),coalesce(n.observacao,''),n.total,auth.uid());
 for i in select * from jsonb_to_recordset(p_itens) x(
   categoria_id uuid,descricao text,quantidade numeric,unitario numeric,coleta_item_id uuid)
 loop
  if i.coleta_item_id is not null and (i.quantidade is distinct from 1::numeric or not exists (
   select from public.itens_coleta c join public.fin_categorias cat on cat.id=i.categoria_id
   where c.id=i.coleta_item_id and c.id_coleta=n.coleta_id and c.pneu_uid is not null
     and c.empresa_pneu=n.empresa and c.status_item='ENTREGUE'
     and ((cat.grupo='recapagem' and upper(btrim(c.motivo_saida))='REFORMA')
       or (cat.grupo='conserto' and upper(btrim(c.motivo_saida))='CONSERTO'))
  )) then raise exception 'O item individual deve ser unitário, entregue, da mesma empresa e serviço, e pertencer à coleta.' using errcode='22023'; end if;
  if n.coleta_id is not null and exists (
    select from public.fin_itens antigo join public.fin_notas anterior on anterior.id=antigo.nota_id
    join public.fin_categorias anterior_cat on anterior_cat.id=antigo.categoria_id
    join public.fin_categorias novo_cat on novo_cat.id=i.categoria_id
    where anterior.coleta_id=n.coleta_id and novo_cat.grupo in ('recapagem','conserto')
      and anterior_cat.grupo=novo_cat.grupo and (
        (antigo.nota_id<>n.id and (antigo.coleta_item_id is null or i.coleta_item_id is null))
        or (antigo.nota_id=n.id and (antigo.coleta_item_id is null)<>(i.coleta_item_id is null))
      )
  ) then raise exception 'Já há cobrança consolidada ou individual conflitante para este serviço na coleta.' using errcode='22023'; end if;
  insert into public.fin_itens(nota_id,categoria_id,descricao,quantidade,unitario,coleta_item_id)
   values(n.id,i.categoria_id,btrim(i.descricao),i.quantidade,i.unitario,i.coleta_item_id);
 end loop;
 for p in select x.* from jsonb_to_recordset(p_parcelas) x(ordem integer,vencimento date,valor numeric)
 loop
  if p.ordem is null or p.vencimento is null or p.ordem not between 1 and jsonb_array_length(p_parcelas) or p.vencimento < n.emissao then
   raise exception 'Ordem ou vencimento de parcela inválido.' using errcode='22023';
  end if;
  insert into public.fin_parcelas(nota_id,ordem,vencimento,valor) values(n.id,p.ordem,p.vencimento,p.valor);
 end loop;
 return n.id;
end $$;

create function frota_fin_privado.pagar_parcela_pneu(p_id uuid,p_data date)
returns void language plpgsql security definer set search_path = '' as $$
begin
 if not public.frota_fin_operador() then raise exception 'Acesso de operador necessário.' using errcode='42501'; end if;
 if p_data is null or p_data > (now() at time zone 'America/Sao_Paulo')::date then raise exception 'Informe uma data de pagamento válida.'; end if;
 update public.fin_parcelas p set pago_em=p_data,pago_por=auth.uid() from public.fin_notas n
  where p.id=p_id and p.pago_em is null and n.id=p.nota_id and p_data>=n.emissao;
 if not found then raise exception 'Parcela inexistente, já paga ou data anterior à emissão.'; end if;
end $$;
revoke all on function frota_fin_privado.registrar_nota_pneu(jsonb,jsonb,jsonb), frota_fin_privado.pagar_parcela_pneu(uuid,date) from public,anon,authenticated;
grant execute on function frota_fin_privado.registrar_nota_pneu(jsonb,jsonb,jsonb), frota_fin_privado.pagar_parcela_pneu(uuid,date) to authenticated;
create function public.registrar_nota_pneu(p_nota jsonb,p_itens jsonb,p_parcelas jsonb) returns uuid language sql security invoker set search_path='' as $wrapper$
 select frota_fin_privado.registrar_nota_pneu(p_nota,p_itens,p_parcelas)
$wrapper$;
create function public.pagar_parcela_pneu(p_id uuid,p_data date) returns void language sql security invoker set search_path='' as $wrapper$
 select frota_fin_privado.pagar_parcela_pneu(p_id,p_data)
$wrapper$;
revoke all on function public.registrar_nota_pneu(jsonb,jsonb,jsonb), public.pagar_parcela_pneu(uuid,date) from public,anon;
grant execute on function public.registrar_nota_pneu(jsonb,jsonb,jsonb), public.pagar_parcela_pneu(uuid,date) to authenticated;
create function public.resumo_financeiro_pneus()
returns jsonb language sql stable security invoker set search_path = '' as $$
 select jsonb_build_object(
  'mes', coalesce((select sum(total) from public.fin_notas
    where emissao >= date_trunc('month',now() at time zone 'America/Sao_Paulo')::date
    and emissao < (date_trunc('month',now() at time zone 'America/Sao_Paulo')+interval '1 month')::date),0),
  'aberto', coalesce((select sum(valor) from public.fin_parcelas where pago_em is null),0)
 )
$$;
revoke all on function public.resumo_financeiro_pneus() from public,anon;
grant execute on function public.resumo_financeiro_pneus() to authenticated;

notify pgrst, 'reload schema';
SET LOCAL ROLE authenticated;
DO $test$
DECLARE f uuid; cat uuid; n uuid:=gen_random_uuid(); p uuid; nota jsonb; itens jsonb; parcelas jsonb; hoje date:=(now() at time zone 'America/Sao_Paulo')::date;
BEGIN
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000021","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_perfil":"consulta"}}',true);
 BEGIN
  PERFORM public.registrar_nota_pneu('{}','[]','[]');
  RAISE EXCEPTION 'Consulta gravou';
 EXCEPTION WHEN insufficient_privilege THEN NULL; END;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000021","role":"authenticated","is_anonymous":true,"app_metadata":{"frota_perfil":"operador"}}',true);
 IF EXISTS(SELECT 1 FROM public.fin_categorias) THEN RAISE EXCEPTION 'Anônimo autenticado leu'; END IF;
 PERFORM set_config('request.jwt.claims','{"sub":"00000000-0000-4000-8000-000000000021","role":"authenticated","is_anonymous":false,"app_metadata":{"frota_operador":true}}',true);
 BEGIN
  INSERT INTO public.fin_fornecedores(nome) VALUES('Ensaio '||n::text) RETURNING id INTO f;
  SELECT id INTO cat FROM public.fin_categorias WHERE grupo='pneu' LIMIT 1;
  nota:=jsonb_build_object('id',n,'numero','ENSAIO','serie','01','emissao',hoje,'empresa','027','garagem','Teste','fornecedor_id',f,'condicao','2x','total',20.01);
  itens:=jsonb_build_array(jsonb_build_object('categoria_id',cat,'descricao','Teste A','quantidade',1,'unitario',10.005),jsonb_build_object('categoria_id',cat,'descricao','Teste B','quantidade',2,'unitario',5));
  parcelas:=jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',hoje,'valor',10.01),jsonb_build_object('ordem',2,'vencimento',hoje+30,'valor',10));
  BEGIN
   PERFORM public.registrar_nota_pneu(nota||'{"total":21}',itens,parcelas);
   RAISE EXCEPTION 'Total divergente aceito';
  EXCEPTION WHEN invalid_parameter_value THEN NULL; END;
  PERFORM public.registrar_nota_pneu(nota,itens,parcelas);
  IF (SELECT sum(total) FROM public.fin_itens WHERE nota_id=n)<>20.01 OR (SELECT count(*) FROM public.fin_parcelas WHERE nota_id=n)<>2 THEN RAISE EXCEPTION 'Valores divergentes'; END IF;
  BEGIN
   PERFORM public.registrar_nota_pneu(nota,itens,parcelas);
   RAISE EXCEPTION 'Duplicidade aceita';
  EXCEPTION WHEN unique_violation THEN NULL; END;
  SELECT id INTO p FROM public.fin_parcelas WHERE nota_id=n AND ordem=1;
  PERFORM public.pagar_parcela_pneu(p,hoje);
  IF NOT EXISTS(SELECT 1 FROM public.fin_parcelas WHERE id=p AND pago_por=auth.uid() AND pago_em=hoje) THEN RAISE EXCEPTION 'Pagamento ausente'; END IF;
  BEGIN
   UPDATE public.fin_notas SET total=1 WHERE id=n;
   RAISE EXCEPTION 'Nota alterável';
  EXCEPTION WHEN insufficient_privilege THEN NULL; END;
  RAISE SQLSTATE 'P7777' USING MESSAGE='Rollback do ensaio';
 EXCEPTION WHEN SQLSTATE 'P7777' THEN NULL; END;
 IF EXISTS(SELECT 1 FROM public.fin_notas WHERE id=n) OR EXISTS(SELECT 1 FROM public.fin_fornecedores WHERE nome='Ensaio '||n::text) THEN RAISE EXCEPTION 'Ensaio persistiu'; END IF;
END $test$;
RESET ROLE;
