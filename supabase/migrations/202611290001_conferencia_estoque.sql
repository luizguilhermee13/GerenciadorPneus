begin;

create table public.estoque_localizacoes (
  nome text primary key check (btrim(nome) <> ''),
  campo text not null check (campo in ('posicao','localizacao')),
  valor text not null check (btrim(valor) <> '')
);
create table public.estoque_categorias (
  nome text primary key check (btrim(nome) <> '' and nome <> 'Sem classificação'),
  campo text not null check (campo in ('vida','status_pneu','posicao','localizacao')),
  valor text not null check (btrim(valor) <> ''),
  prioridade integer not null default 100
);
insert into public.estoque_localizacoes values ('Estoque', 'posicao', 'ESTOQUE');
insert into public.estoque_categorias values
  ('Sucatas','status_pneu','SUCATA',10),
  ('Aguardando reforma','status_pneu','PARA REFORMAR',20),
  ('Aguardando conserto','status_pneu','PARA CONSERTO',20),
  ('Meia-vida','vida','MEIA VIDA|MEIA-VIDA',30),
  ('Novos','vida','NOVO|N',40),
  ('Reformados','vida','REFORMADO|1REF|2REF|3REF|4REF|R1|R2|R3|R4',40);

create table public.estoque_conferencias (
  id uuid primary key,
  criado_em timestamptz not null default now(),
  responsavel uuid not null default auth.uid(),
  localizacao text not null,
  garagem text not null,
  medida text not null,
  observacao text not null check (length(observacao) <= 1000),
  linhas jsonb not null check (jsonb_typeof(linhas) = 'array')
);

create index estoque_conferencias_recentes on public.estoque_conferencias (criado_em desc, id);

do $$
declare tabela text;
  acesso text := $x$((select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta','operador')
  or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb)$x$;
  operador text := $x$((select auth.jwt())->'app_metadata'->>'frota_perfil' = 'operador'
  or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb)$x$;
begin
  foreach tabela in array array['estoque_localizacoes','estoque_categorias','estoque_conferencias'] loop
    execute format('alter table public.%I enable row level security', tabela);
    execute format('revoke all on public.%I from public, anon, authenticated', tabela);
    execute format('grant select on public.%I to authenticated', tabela);
    execute format('create policy estoque_consulta on public.%I for select to authenticated using (%s)', tabela, acesso);
    if tabela <> 'estoque_conferencias' then
      execute format('grant insert, update on public.%I to authenticated', tabela);
      execute format('create policy estoque_operador on public.%I for insert to authenticated with check (%s)', tabela, operador);
      execute format('create policy estoque_edicao on public.%I for update to authenticated using (%s) with check (%s)', tabela, operador, operador);
    end if;
  end loop;
end $$;

create function public.estimar_estoque(p_local text, p_garagem text, p_medida text)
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
      order by regra.prioridade, regra.nome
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

create function public.registrar_conferencia_estoque(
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
    from jsonb_to_recordset(p_linhas) as l(categoria text, sistema integer, fisico integer)
    where l.fisico >= 0;
  if saldo is null or saldo is distinct from registrado then
    raise exception 'A contagem ou o saldo mudou. Atualize a prévia e confira os valores.'
      using errcode = '22023';
  end if;
  insert into public.estoque_conferencias (id, localizacao, garagem, medida, observacao, linhas)
  values (p_id, p_local, btrim(p_garagem), btrim(p_medida), coalesce(p_observacao, ''), p_linhas);
  return p_id;
end
$$;
revoke all on function public.estimar_estoque(text,text,text),
  public.registrar_conferencia_estoque(uuid,text,text,text,text,jsonb) from public, anon;
grant execute on function public.estimar_estoque(text,text,text),
  public.registrar_conferencia_estoque(uuid,text,text,text,text,jsonb) to authenticated;

notify pgrst, 'reload schema';
commit;
