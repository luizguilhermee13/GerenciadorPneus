begin;
create table public.frota_importacoes (
 id uuid primary key default gen_random_uuid(), tipo text not null, arquivo text not null,
 quantidade integer not null, assinatura text not null unique,
 criado_em timestamptz not null default now(), criado_por uuid not null
);
alter table public.frota_importacoes enable row level security;
revoke all on public.frota_importacoes from public,anon,authenticated;
grant select on public.frota_importacoes to authenticated;
create policy leitura on public.frota_importacoes for select to authenticated using (
 (select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta','operador')
 or (select auth.jwt())->'app_metadata'->'frota_operador'='true'::jsonb);

create function public.importar_lote_frota(p_tipo text,p_arquivo text,p_linhas jsonb)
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
 if p_tipo is null or p_tipo not in ('pneus','carros','sulco','calibragem','notas') or
   jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Lote inválido.'; end if;
 n := jsonb_array_length(p_linhas);
 if n not between 1 and 500 or length(coalesce(p_arquivo,'')) not between 1 and 255 then
  raise exception 'Informe um arquivo e um lote de 1 a 500 registros.';
 end if;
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
  elsif p_tipo in ('sulco','calibragem') then
   v_data := (r->>'data')::date;
   if v_data is distinct from (now() at time zone 'America/Sao_Paulo')::date then
    raise exception 'Importe apenas medições do dia em montagens confirmadas.';
   end if;
   select p.uid,m.carro_id into pneu,carro
   from public.pneus p join public.pneu_montagens m on m.pneu_uid=p.uid
   join public.carros c on c.id=m.carro_id
   where p."Emp"=empresa and p."Nr Pneu"=fogo and m.posicao=v_pos and c.numero_carro=prefixo
   for update of p;
   if not found then raise exception 'Montagem não confirmada: % / %.',empresa,fogo; end if;
   if exists(select from public.pneu_eventos e where e.tipo=p_tipo and e.pneu_uid=pneu and e.carro_id=carro
     and e.posicao=v_pos and (e.ocorrido_em at time zone 'America/Sao_Paulo')::date=v_data
     and (case when p_tipo='sulco' then (e.dados->>'mm')::numeric is not distinct from (r->>'mm')::numeric
       and (e.dados->>'km')::numeric is not distinct from nullif(r->>'km','')::numeric
       else (e.dados->>'antes')::numeric is not distinct from (r->>'antes')::numeric
       and (e.dados->>'depois')::numeric is not distinct from (r->>'depois')::numeric end)) then
    raise exception 'Medição idêntica já registrada para % / %.',empresa,fogo using errcode='23505';
   end if;
   perform public.registrar_operacao_pneu(empresa,fogo,p_tipo,carro,v_pos,
    case when p_tipo='sulco' then jsonb_strip_nulls(jsonb_build_object('mm',(r->>'mm')::numeric,'km',nullif(r->>'km','')::numeric))
      else jsonb_build_object('antes',(r->>'antes')::numeric,'depois',(r->>'depois')::numeric) end,
    'Importação '||lote::text);
  else
   select id into fornecedor from public.fin_fornecedores where lower(btrim(nome))=lower(btrim(r->>'fornecedor'));
   select id into categoria from public.fin_categorias where lower(btrim(nome))=lower(btrim(r->>'categoria'));
   if fornecedor is null or categoria is null then raise exception 'Fornecedor ou categoria não cadastrado.'; end if;
   perform public.registrar_nota_pneu(
    jsonb_build_object('numero',r->>'numero','serie',r->>'serie','emissao',r->>'emissao','empresa',empresa,
      'garagem',r->>'garagem','fornecedor_id',fornecedor,'condicao',r->>'condicao','total',(r->>'total')::numeric,
      'observacao','Importação '||lote::text),
    jsonb_build_array(jsonb_build_object('categoria_id',categoria,'descricao',r->>'descricao',
      'quantidade',(r->>'quantidade')::numeric,'unitario',(r->>'unitario')::numeric)),
    jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',r->>'vencimento','valor',(r->>'total')::numeric)));
  end if;
 end loop;
 return lote;
end $$;
revoke all on function public.importar_lote_frota(text,text,jsonb) from public,anon;
grant execute on function public.importar_lote_frota(text,text,jsonb) to authenticated;
notify pgrst, 'reload schema';
commit;
