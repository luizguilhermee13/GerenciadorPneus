begin;
create table public.pneu_motivos_sucata (
  codigo text primary key check (btrim(codigo) <> '' and length(codigo) <= 30),
  descricao text not null check (btrim(descricao) <> '' and length(descricao) <= 160),
  regiao text not null check (btrim(regiao) <> '' and length(regiao) <= 80),
  motivo_sistema text not null check (length(motivo_sistema) <= 120)
);
create table public.pneu_sucatas (
  id uuid primary key default gen_random_uuid(),
  pneu_uid text not null unique references public.pneus(uid),
  empresa text not null,
  fogo text not null,
  estado text not null check (estado in ('analise','baixa_pendente','baixado')),
  motivo_codigo text references public.pneu_motivos_sucata(codigo),
  dados jsonb not null,
  foto_url text check (foto_url is null or (length(foto_url) <= 1000 and foto_url ~ '^https://[^[:space:]]+$')),
  observacao text not null check (length(observacao) <= 500),
  criado_em timestamptz not null default now(),
  criado_por uuid not null,
  aprovado_em timestamptz,
  aprovado_por uuid,
  baixado_em timestamptz,
  baixado_por uuid
);
create index pneu_sucatas_fila on public.pneu_sucatas (estado, criado_em desc, id);

do $$
declare tabela text;
begin
  foreach tabela in array array['pneu_motivos_sucata','pneu_sucatas'] loop
    execute format('alter table public.%I enable row level security', tabela);
    execute format('revoke all on public.%I from public, anon, authenticated', tabela);
    execute format('grant select on public.%I to authenticated', tabela);
    execute format($p$create policy sucata_leitura on public.%I to authenticated using (
      (select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta','operador')
      or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb)$p$, tabela);
  end loop;
end $$;

grant insert, update on public.pneu_motivos_sucata to authenticated;
create policy sucata_motivo_operador on public.pneu_motivos_sucata for all to authenticated
  using ((select auth.jwt())->'app_metadata'->>'frota_perfil' = 'operador'
    or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb)
  with check ((select auth.jwt())->'app_metadata'->>'frota_perfil' = 'operador'
    or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb);

create function public.registrar_sucata_pneu(
  p_empresa text, p_fogo text, p_acao text, p_motivo text, p_observacao text, p_foto text
) returns uuid language plpgsql security definer set search_path = '' as $$
declare
  pneu public.pneus%rowtype;
  ficha public.pneu_sucatas%rowtype;
  motivo public.pneu_motivos_sucata%rowtype;
  id_ficha uuid;
begin
  if auth.uid() is null or not coalesce(
    auth.jwt()->'app_metadata'->>'frota_perfil' = 'operador'
    or auth.jwt()->'app_metadata'->'frota_operador' = 'true'::jsonb, false
  ) then
    raise exception 'Acesso de operador necessário.' using errcode = '42501';
  end if;

  select * into pneu from public.pneus where "Emp" = btrim(p_empresa) and "Nr Pneu" = btrim(p_fogo) for update;
  if not found then raise exception 'Pneu não encontrado.' using errcode = '22023'; end if;
  select * into ficha from public.pneu_sucatas where pneu_uid = pneu.uid;

  if p_acao = 'analise' and ficha.id is null then
    insert into public.pneu_sucatas (pneu_uid, empresa, fogo, estado, dados, observacao, foto_url, criado_por)
    values (pneu.uid, pneu."Emp", pneu."Nr Pneu", 'analise',
      jsonb_build_object('vida', pneu.vida, 'marca', pneu.marca, 'medida', pneu.medida,
        'dot', pneu.dot, 'km', pneu.km_rodada, 'garagem', pneu.garagem,
        'reformas_vinculadas', (select count(*) from public.itens_coleta
          where pneu_uid = pneu.uid and status_item = 'ENTREGUE' and upper(btrim(motivo_saida)) = 'REFORMA')),
      coalesce(p_observacao, ''), nullif(p_foto, ''), auth.uid()) returning id into id_ficha;
    return id_ficha;
  elsif p_acao = 'aprovar' and ficha.estado = 'analise' then
    select * into motivo from public.pneu_motivos_sucata where codigo = p_motivo;
    if not found then raise exception 'Escolha um motivo cadastrado.' using errcode = '22023'; end if;
    update public.pneu_sucatas set estado = 'baixa_pendente', motivo_codigo = motivo.codigo,
      dados = dados || jsonb_build_object('motivo', motivo.descricao, 'regiao', motivo.regiao, 'motivo_sistema', motivo.motivo_sistema),
      aprovado_em = now(), aprovado_por = auth.uid() where id = ficha.id;
  elsif p_acao = 'baixar' and ficha.estado = 'baixa_pendente' then
    if exists(select from public.pneu_montagens where pneu_uid = pneu.uid)
      or upper(btrim(coalesce(pneu.posicao,''))) in ('DD','DE','TDE','TDI','TEE','TEI')
      or exists(select from public.itens_coleta where pneu_uid = pneu.uid and status_item = 'NA REFORMADORA') then
      raise exception 'Retire o pneu do veículo ou conclua a coleta antes da baixa.' using errcode = '22023';
    end if;
    update public.pneus set status_pneu = 'SUCATA' where uid = pneu.uid;
    update public.pneu_sucatas set estado = 'baixado', baixado_em = now(), baixado_por = auth.uid() where id = ficha.id;
  else
    raise exception 'A transição solicitada não está disponível.' using errcode = '22023';
  end if;
  return ficha.id;
end $$;

revoke all on function public.registrar_sucata_pneu(text,text,text,text,text,text) from public, anon;
grant execute on function public.registrar_sucata_pneu(text,text,text,text,text,text) to authenticated;
create function public.bloquear_reuso_sucata() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.pneu_uid is not null then
    perform 1 from public.pneus where uid = new.pneu_uid for update;
    if exists (select from public.pneu_sucatas where pneu_uid = new.pneu_uid and estado = 'baixado') then
      raise exception 'Pneu baixado por sucateamento.' using errcode = '22023';
    end if;
  end if;
  return new;
end $$;
revoke all on function public.bloquear_reuso_sucata() from public, anon, authenticated;
create trigger bloquear_reuso_sucata before insert on public.pneu_montagens
  for each row execute function public.bloquear_reuso_sucata();
create trigger bloquear_reuso_sucata before insert or update of pneu_uid on public.itens_coleta
  for each row execute function public.bloquear_reuso_sucata();
create function public.resumo_sucatas(p_grupo text)
returns table (grupo text, quantidade bigint)
language sql stable security invoker set search_path = '' as $$
  select coalesce(nullif(case p_grupo
    when 'vida' then dados->>'vida'
    when 'marca' then dados->>'marca'
    when 'medida' then dados->>'medida'
    when 'motivo' then dados->>'motivo'
    when 'regiao' then dados->>'regiao'
    when 'mes' then to_char(baixado_em at time zone 'America/Sao_Paulo', 'YYYY-MM')
    when 'km' then case when dados->>'km' is not null then
      floor((dados->>'km')::numeric / 10000) * 10000 || ' a ' ||
        (floor((dados->>'km')::numeric / 10000) * 10000 + 9999) || ' km' end
  end, ''), 'Não informado') as grupo, count(*) as quantidade
  from public.pneu_sucatas where estado = 'baixado'
    and p_grupo in ('vida','marca','medida','motivo','regiao','mes','km')
  group by 1 order by 2 desc, 1 limit 20
$$;
revoke all on function public.resumo_sucatas(text) from public, anon;
grant execute on function public.resumo_sucatas(text) to authenticated;
notify pgrst, 'reload schema';
commit;
