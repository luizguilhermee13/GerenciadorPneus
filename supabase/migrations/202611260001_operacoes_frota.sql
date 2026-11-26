begin;

create table public.frota_registros (
  id uuid primary key default gen_random_uuid(),
  criado_em timestamptz not null default clock_timestamp(),
  operador uuid not null default auth.uid(),
  tipo text not null check (tipo in ('movimentacoes','calibragem','controle-km','equipamentos')),
  empresa text, numero_fogo text, origem text, destino text, pressao numeric,
  carro text, odometro bigint, equipamento text, situacao text, observacao text,
  check (char_length(observacao) <= 500),
  check (tipo not in ('movimentacoes','calibragem') or
    (nullif(trim(empresa),'') is not null and nullif(trim(numero_fogo),'') is not null)),
  check (tipo <> 'movimentacoes' or nullif(trim(destino),'') is not null),
  check (tipo <> 'calibragem' or (pressao is not null and pressao > 0)),
  check (tipo <> 'controle-km' or
    (nullif(trim(carro),'') is not null and odometro is not null and odometro >= 0)),
  check (tipo <> 'equipamentos' or
    (nullif(trim(equipamento),'') is not null and situacao is not null
      and situacao in ('Em uso','Em manutenção','Disponível','Baixado')))
);
create index frota_historico on public.frota_registros(tipo, criado_em desc, id);
create index frota_historico_km on public.frota_registros(carro, odometro desc) where tipo = 'controle-km';

alter table public.frota_registros enable row level security;
revoke all on public.frota_registros from public, anon, authenticated;
grant select on public.frota_registros to authenticated;
grant insert(id,tipo,empresa,numero_fogo,destino,pressao,carro,odometro,equipamento,situacao,observacao)
  on public.frota_registros to authenticated;
create policy leitura_operador on public.frota_registros for select to authenticated
  using ((auth.jwt()->'app_metadata'->>'frota_operador') = 'true');
create policy registro_operador on public.frota_registros for insert to authenticated
  with check (operador = auth.uid() and (auth.jwt()->'app_metadata'->>'frota_operador') = 'true');

-- A posição e o histórico são gravados na mesma transação.
create function public.preparar_registro_frota() returns trigger
language plpgsql security invoker set search_path = '' as $$
declare
  anterior bigint;
begin
  if exists (select 1 from public.frota_registros where id = new.id) then
    raise unique_violation using message = 'Registro já recebido.';
  end if;
  if new.tipo in ('calibragem','movimentacoes') then
    select posicao into new.origem from public.pneus
      where empresa = new.empresa and numero_fogo = new.numero_fogo for update;
    if not found then raise exception 'Pneu não encontrado para essa empresa.'; end if;
    if new.tipo = 'movimentacoes' then
      if new.origem is not distinct from new.destino then raise exception 'O pneu já está nessa posição.'; end if;
      update public.pneus set posicao = new.destino
        where empresa = new.empresa and numero_fogo = new.numero_fogo;
      if not found then raise exception 'Sem acesso para atualizar o pneu.'; end if;
    end if;
  elsif new.tipo = 'controle-km' then
    perform 1 from public.carros where numero_carro::text = new.carro;
    if not found then raise exception 'Carro não encontrado.'; end if;
    perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.carro, 0));
    select max(odometro) into anterior from public.frota_registros
      where tipo = 'controle-km' and carro = new.carro;
    if new.odometro < anterior then raise exception 'Leitura inferior à anterior.'; end if;
  end if;
  new.criado_em := clock_timestamp();
  return new;
end;
$$;
revoke all on function public.preparar_registro_frota() from public, anon, authenticated;
create trigger preparar_registro before insert on public.frota_registros
  for each row execute function public.preparar_registro_frota();
commit;
