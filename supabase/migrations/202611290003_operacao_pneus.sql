begin;

create table public.pneu_montagens (
  pneu_uid text primary key references public.pneus(uid),
  carro_id uuid not null references public.carros(id),
  posicao text not null check (posicao in ('DD','DE','TDE','TDI','TEE','TEI')),
  unique (carro_id, posicao)
);
create table public.pneu_classificacoes (
  pneu_uid text primary key references public.pneus(uid),
  core boolean not null
);
create table public.pneu_eventos (
  id uuid primary key default gen_random_uuid(),
  pneu_uid text not null references public.pneus(uid),
  empresa text not null,
  fogo text not null,
  carro_id uuid references public.carros(id),
  posicao text,
  ocorrido_em timestamptz not null default now(),
  responsavel uuid not null,
  tipo text not null check (tipo in ('instalacao','retirada','sulco','calibragem','core')),
  dados jsonb not null,
  observacao text not null check (length(observacao) <= 500)
);
create index pneu_eventos_pneu on public.pneu_eventos (pneu_uid, ocorrido_em desc, id);
create index pneu_eventos_carro on public.pneu_eventos (carro_id, ocorrido_em desc, id);
create index pneu_eventos_tipo on public.pneu_eventos (tipo, ocorrido_em desc, id);

do $$
declare tabela text;
begin
  foreach tabela in array array['pneu_montagens','pneu_classificacoes','pneu_eventos'] loop
    execute format('alter table public.%I enable row level security', tabela);
    execute format('revoke all on public.%I from public, anon, authenticated', tabela);
    execute format('grant select on public.%I to authenticated', tabela);
    execute format($p$create policy operacao_leitura on public.%I for select to authenticated using (
      (select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta','operador')
      or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb)$p$, tabela);
  end loop;
end $$;

-- Operations that still write through the legacy cadastro may not invalidate a confirmed mount.
create function public.validar_posicao_pneu_montado() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if exists (select from public.pneu_montagens m where m.pneu_uid = old.uid
    and (new.posicao is distinct from m.posicao or new.localizacao is not null)) then
    raise exception 'Retire o pneu da posição pelo módulo de frota antes de alterar a localização.' using errcode = '22023';
  end if;
  return new;
end $$;
revoke all on function public.validar_posicao_pneu_montado() from public, anon, authenticated;
create trigger validar_posicao_pneu_montado
  before update of posicao, localizacao on public.pneus
  for each row execute function public.validar_posicao_pneu_montado();

create function public.registrar_operacao_pneu(
  p_empresa text, p_fogo text, p_tipo text, p_carro uuid, p_posicao text,
  p_dados jsonb, p_observacao text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  pneu public.pneus%rowtype;
  montagem public.pneu_montagens%rowtype;
  destino public.estoque_localizacoes%rowtype;
  evento uuid;
  dados jsonb;
begin
  if auth.uid() is null or not coalesce(
    auth.jwt()->'app_metadata'->>'frota_perfil' = 'operador'
    or auth.jwt()->'app_metadata'->'frota_operador' = 'true'::jsonb, false
  ) then
    raise exception 'Acesso de operador necessário.' using errcode = '42501';
  end if;
  if p_tipo is null or p_tipo not in ('instalacao','retirada','sulco','calibragem','core')
    or jsonb_typeof(p_dados) is distinct from 'object' then
    raise exception 'Operação inválida.' using errcode = '22023';
  end if;

  select * into pneu from public.pneus
    where "Emp" = btrim(p_empresa) and "Nr Pneu" = btrim(p_fogo) for update;
  if not found then
    raise exception 'Pneu não encontrado para a empresa e o número de fogo.' using errcode = '22023';
  end if;
  select * into montagem from public.pneu_montagens where pneu_uid = pneu.uid;
  if p_tipo = 'instalacao' then
    if montagem.pneu_uid is not null or p_carro is null or p_posicao is null then
      raise exception 'Selecione veículo e posição de um pneu sem montagem registrada.' using errcode = '22023';
    end if;
    insert into public.pneu_montagens values (pneu.uid, p_carro, p_posicao);
    dados := jsonb_build_object('posicao_anterior', pneu.posicao, 'localizacao_anterior', pneu.localizacao);
    update public.pneus set posicao = p_posicao, localizacao = null,
      garagem = coalesce((select garagem_nome from public.carros where id = p_carro), garagem)
      where uid = pneu.uid;
  elsif p_tipo = 'core' then
    if jsonb_typeof(p_dados->'core') is distinct from 'boolean' then
      raise exception 'Informe se o pneu é CORE.' using errcode = '22023';
    end if;
    insert into public.pneu_classificacoes values (pneu.uid, (p_dados->>'core')::boolean)
      on conflict (pneu_uid) do update set core = excluded.core;
    dados := jsonb_build_object('core', (p_dados->>'core')::boolean);
    p_carro := montagem.carro_id;
    p_posicao := montagem.posicao;
  else
    if montagem.pneu_uid is null or montagem.carro_id is distinct from p_carro
      or montagem.posicao is distinct from p_posicao then
      raise exception 'A montagem atual não corresponde à posição selecionada.' using errcode = '22023';
    end if;
    case p_tipo
      when 'retirada' then
        select * into destino from public.estoque_localizacoes where nome = p_dados->>'destino';
        if not found then raise exception 'Escolha uma localização cadastrada.' using errcode = '22023'; end if;
        if nullif(btrim(p_dados->>'garagem'), '') is null then
          raise exception 'Informe a garagem de destino.' using errcode = '22023';
        end if;
        delete from public.pneu_montagens where pneu_uid = pneu.uid;
        update public.pneus set
          posicao = case when destino.campo = 'posicao' then destino.valor end,
          localizacao = case when destino.campo = 'localizacao' then destino.valor end,
          garagem = btrim(p_dados->>'garagem')
          where uid = pneu.uid;
        dados := jsonb_build_object('destino', destino.nome, 'garagem', btrim(p_dados->>'garagem'));
      when 'sulco' then
        if jsonb_typeof(p_dados->'mm') is distinct from 'number'
          or (p_dados->>'mm')::numeric < 0
          or (p_dados ? 'km' and (jsonb_typeof(p_dados->'km') is distinct from 'number' or (p_dados->>'km')::numeric < 0)) then
          raise exception 'Informe sulco em mm e quilometragem válida.' using errcode = '22023';
        end if;
        update public.pneus set sulco_atual = (p_dados->>'mm')::numeric,
          km_rodada = coalesce((p_dados->>'km')::numeric, km_rodada) where uid = pneu.uid;
        dados := jsonb_strip_nulls(jsonb_build_object('mm', p_dados->'mm', 'km', p_dados->'km'));
      when 'calibragem' then
        if jsonb_typeof(p_dados->'antes') is distinct from 'number'
          or jsonb_typeof(p_dados->'depois') is distinct from 'number'
          or (p_dados->>'antes')::numeric < 0 or (p_dados->>'depois')::numeric <= 0 then
          raise exception 'Informe pressões anterior e atual em PSI.' using errcode = '22023';
        end if;
        dados := jsonb_build_object('antes', p_dados->'antes', 'depois', p_dados->'depois');
    end case;
  end if;
  insert into public.pneu_eventos
    (pneu_uid, empresa, fogo, carro_id, posicao, responsavel, tipo, dados, observacao)
  values
    (pneu.uid, pneu."Emp", pneu."Nr Pneu", p_carro, p_posicao, auth.uid(), p_tipo,
      dados || jsonb_build_object('marca', pneu.marca, 'medida', pneu.medida,
        'desenho', pneu.desenho, 'vida', pneu.vida, 'garagem_origem', pneu.garagem),
      coalesce(p_observacao, ''))
  returning id into evento;
  return evento;
end $$;

revoke all on function public.registrar_operacao_pneu(text,text,text,uuid,text,jsonb,text) from public, anon;
grant execute on function public.registrar_operacao_pneu(text,text,text,uuid,text,jsonb,text) to authenticated;
create function public.resumo_pneus_montados()
returns jsonb language sql stable security invoker set search_path = '' as $$
  with montados as (
    select p.sulco_atual, c.core
    from public.pneu_montagens m
    join public.pneus p on p.uid = m.pneu_uid
    left join public.pneu_classificacoes c on c.pneu_uid = m.pneu_uid
  ), sulcos as (
    select sulco_atual as mm, count(*) as quantidade from montados
    where sulco_atual >= 0 group by sulco_atual
  )
  select jsonb_build_object(
    'montados', (select count(*) from montados),
    'core', (select count(*) from montados where core),
    'sem_classificacao', (select count(*) from montados where core is null),
    'sulcos', coalesce((select jsonb_agg(to_jsonb(s) order by s.mm) from sulcos s), '[]'::jsonb)
  )
$$;
revoke all on function public.resumo_pneus_montados() from public, anon;
grant execute on function public.resumo_pneus_montados() to authenticated;
notify pgrst, 'reload schema';
commit;
