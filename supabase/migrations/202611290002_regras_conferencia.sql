begin;

update public.estoque_categorias
set valor = 'REFORMADO|@REFORMA'
where nome = 'Reformados' and campo = 'vida'
  and valor = 'REFORMADO|1REF|2REF|3REF|4REF|R1|R2|R3|R4';

create or replace function public.estimar_estoque(p_local text, p_garagem text, p_medida text)
returns table(categoria text, sistema integer)
language sql stable security invoker set search_path = '' as $$
  with saldo as (
    select coalesce(c.nome, 'Sem classificação') as nome, count(*)::integer as total
    from public.pneus p
    join public.estoque_localizacoes l on l.nome = p_local
      and upper(btrim(case l.campo when 'posicao' then p.posicao else p.localizacao end))
          = upper(btrim(l.valor))
    left join lateral (
      select regra.nome from public.estoque_categorias regra
      where upper(btrim(case regra.campo when 'vida' then p.vida
        when 'posicao' then p.posicao when 'localizacao' then p.localizacao else p.status_pneu end))
        = any(array(
          select upper(btrim(alias)) from unnest(string_to_array(regra.valor, '|')) as alias
        ))
        or (regra.campo = 'vida'
          and '@REFORMA' = any(string_to_array(upper(regra.valor), '|'))
          and upper(btrim(p.vida)) ~ '^(R[1-9][0-9]*|[1-9][0-9]*[[:space:]]*REF)$')
      order by (regra.campo <> 'status_pneu'), regra.prioridade, regra.nome
      limit 1
    ) c on true
    where upper(btrim(p.garagem)) = upper(btrim(p_garagem))
      and upper(btrim(p.medida)) = upper(btrim(p_medida))
    group by 1
  ), categorias as (
    select nome from public.estoque_categorias
    union all
    select 'Sem classificação' from public.estoque_localizacoes where nome = p_local
  )
  select categorias.nome, coalesce(saldo.total, 0)
  from categorias
  left join saldo on saldo.nome = categorias.nome
  where exists (select from public.estoque_localizacoes where nome = p_local)
  order by categorias.nome
$$;

create or replace function public.registrar_conferencia_estoque(
  p_id uuid, p_local text, p_garagem text, p_medida text, p_observacao text, p_linhas jsonb
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  saldo jsonb;
  registrado jsonb;
begin
  if auth.uid() is null or not coalesce(
    auth.jwt()->'app_metadata'->>'frota_perfil' = 'operador'
    or auth.jwt()->'app_metadata'->'frota_operador' = 'true'::jsonb, false
  ) then
    raise exception 'Acesso de operador necessário.' using errcode = '42501';
  end if;
  if p_id is null or nullif(btrim(p_garagem), '') is null
    or nullif(btrim(p_medida), '') is null or jsonb_typeof(p_linhas) is distinct from 'array' then
    raise exception 'Informe o escopo e a contagem.' using errcode = '22023';
  end if;
  -- Prevent a concurrent retry from generating a second snapshot or changing the first.
  perform pg_advisory_xact_lock(hashtextextended(p_id::text, 19));
  if exists(select from public.estoque_conferencias where id = p_id and responsavel = auth.uid()) then
    return p_id;
  end if;
  select jsonb_agg(to_jsonb(e) order by e.categoria) into saldo
    from public.estimar_estoque(p_local, p_garagem, p_medida) e;
  select jsonb_agg(jsonb_build_object('categoria', l.categoria, 'sistema', l.sistema) order by l.categoria),
         jsonb_agg(to_jsonb(l) order by l.categoria)
    into registrado, p_linhas
    from jsonb_to_recordset(p_linhas) as l(categoria text, sistema integer, fisico integer, justificativa text)
    where l.fisico >= 0 and length(coalesce(l.justificativa, '')) <= 500;
  if saldo is null or saldo is distinct from registrado then
    raise exception 'A contagem ou o saldo mudou. Atualize a prévia e confira os valores.'
      using errcode = '22023';
  end if;
  insert into public.estoque_conferencias (id, localizacao, garagem, medida, observacao, linhas)
  values (p_id, p_local, btrim(p_garagem), btrim(p_medida), coalesce(p_observacao, ''), p_linhas);
  return p_id;
end
$$;
notify pgrst, 'reload schema';
commit;
