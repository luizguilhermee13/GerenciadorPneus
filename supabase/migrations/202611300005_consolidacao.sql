begin;

-- Keep corrections allowed by the old screen. Delivery is a single, audited RPC.
revoke update on public.itens_coleta from authenticated;
grant update (numero_fogo,dot) on public.itens_coleta to authenticated;

alter table public.itens_coleta
  add column recebido_em timestamptz,
  add column recebido_por uuid;

create function public.receber_coleta_frota(p_linhas jsonb,p_data date,p_destino text)
returns integer language plpgsql security definer set search_path = '' as $$
declare
  r record;
  total integer;
begin
  if not public.frota_fin_operador() then
    raise exception 'Acesso de operador necessário.' using errcode='42501';
  end if;
  if jsonb_typeof(p_linhas) is distinct from 'array' or p_data is null
    or p_data > (now() at time zone 'America/Sao_Paulo')::date
    or (p_destino is distinct from 'SUCATA' and not exists (
      select from public.garagens where id::text=p_destino
    )) then
    raise exception 'Informe itens, data e destino válidos.' using errcode='22023';
  end if;
  total := jsonb_array_length(p_linhas);
  if total not between 1 and 500 then
    raise exception 'Selecione entre 1 e 500 itens.' using errcode='22023';
  end if;

  -- Acquire locks in ID order. A concurrent delivery fails on the pending-state check.
  for r in select * from jsonb_to_recordset(p_linhas) l(id uuid,motivo text,valor numeric,sulco text) order by id
  loop
    if r.id is null or r.valor < 0 or length(r.motivo)>100 or length(r.sulco)>30 then
      raise exception 'Há um valor, sulco ou motivo inválido.' using errcode='22023';
    end if;
    update public.itens_coleta i set
      status_item='ENTREGUE', data_entrega=p_data, destino_pneu=p_destino,
      motivo_saida=coalesce(nullif(btrim(r.motivo),''),i.motivo_saida),
      valor_reforma=coalesce(r.valor,i.valor_reforma), sulco=coalesce(r.sulco,i.sulco),
      recebido_em=now(), recebido_por=auth.uid()
    where i.id=r.id and i.status_item='NA REFORMADORA'
      and not exists (select from public.coletas c where c.id=i.id_coleta and c.data_envio>p_data);
    if not found then
      raise exception 'Um item não está pendente, foi repetido ou sua data antecede o envio. Atualize a lista.'
        using errcode='22023';
    end if;
  end loop;
  return total;
end $$;
revoke all on function public.receber_coleta_frota(jsonb,date,text) from public,anon;
grant execute on function public.receber_coleta_frota(jsonb,date,text) to authenticated;

-- An open linked item cannot be duplicated. Unknown legacy identities are not inferred.
create unique index itens_coleta_pneu_pendente on public.itens_coleta(pneu_uid)
  where status_item='NA REFORMADORA' and pneu_uid is not null;
create index calibragem_frota_data on public.calibragem(id_carro,data_calibragem desc);
create index pneu_eventos_ultima_calibragem on public.pneu_eventos(carro_id,ocorrido_em desc)
  where tipo='calibragem';

create function public.resumo_calibragem_frota()
returns jsonb language sql stable security invoker set search_path='' as $$
  with hoje as (select (now() at time zone 'America/Sao_Paulo')::date as dia),
  legadas as (
    select id_carro, max(data_calibragem) as dia from public.calibragem
    where data_calibragem <= (select dia from hoje) group by id_carro
  ), novas as (
    select carro_id,max((ocorrido_em at time zone 'America/Sao_Paulo')::date) as dia
    from public.pneu_eventos where tipo='calibragem' and ocorrido_em <= now()
    group by carro_id
  ), dias as (
    select h.dia-greatest(l.dia,n.dia) as idade
    from public.carros c cross join hoje h
    left join legadas l on l.id_carro=c.id left join novas n on n.carro_id=c.id
    where c.status='ATIVO'
  )
  select jsonb_build_object('total',count(*),'ate15',count(*) filter(where idade<=15),
    'ate30',count(*) filter(where idade between 16 and 30),
    'acima30',count(*) filter(where idade>30),'sem_registro',count(*) filter(where idade is null))
  from dias
$$;
revoke all on function public.resumo_calibragem_frota() from public,anon;
grant execute on function public.resumo_calibragem_frota() to authenticated;
notify pgrst, 'reload schema';
commit;
