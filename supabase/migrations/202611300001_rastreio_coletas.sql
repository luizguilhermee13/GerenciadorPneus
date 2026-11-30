begin;
alter table public.itens_coleta
  add column pneu_uid text references public.pneus(uid),
  add column empresa_pneu text,
  add constraint itens_coleta_identidade_completa check ((pneu_uid is null) = (empresa_pneu is null));
create index itens_coleta_pneu_status on public.itens_coleta (pneu_uid, status_item) where pneu_uid is not null;

create function public.proteger_identidade_coleta() returns trigger
language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and old.pneu_uid is not null and
    (new.pneu_uid, new.empresa_pneu, new.numero_fogo) is distinct from
    (old.pneu_uid, old.empresa_pneu, old.numero_fogo) then
    raise exception 'O vínculo do item identificado não pode ser alterado.' using errcode = '22023';
  end if;
  if new.pneu_uid is not null and not exists (
    select from public.pneus p where p.uid = new.pneu_uid
      and p."Emp" = new.empresa_pneu and p."Nr Pneu" = new.numero_fogo
  ) then
    raise exception 'A identidade do item não corresponde ao pneu.' using errcode = '22023';
  end if;
  return new;
end $$;
revoke all on function public.proteger_identidade_coleta() from public, anon, authenticated;
create trigger proteger_identidade_coleta before insert or update of pneu_uid, empresa_pneu, numero_fogo
  on public.itens_coleta for each row execute function public.proteger_identidade_coleta();

create or replace function public.registrar_coleta_frota_v2(
  pedido uuid, nota text, envio date, garagem integer, reformadora integer, linhas jsonb
) returns uuid
language plpgsql security invoker set search_path = ''
as $$
declare
  linha record;
  vinculo text;
begin
  if not coalesce(
    auth.jwt()->'app_metadata'->>'frota_perfil' = 'operador'
    or auth.jwt()->'app_metadata'->'frota_operador' = 'true'::jsonb, false
  ) then
    raise exception 'Acesso de operador necessário.' using errcode = '42501';
  end if;
  if pedido is null or nullif(trim(nota), '') is null
      or envio is null or garagem is null or reformadora is null
      or jsonb_typeof(linhas) is distinct from 'array' then
    raise exception 'Informe os dados da coleta e seus pneus.' using errcode = '22023';
  end if;
  if jsonb_array_length(linhas) = 0 then
    raise exception 'Inclua ao menos um pneu na coleta.' using errcode = '22023';
  end if;

  insert into public.coletas (id, numero_nota, data_envio, id_garagem, id_reformadora, status)
  values (pedido, trim(nota), envio, garagem, reformadora, 'ABERTA')
  on conflict (id) do nothing;
  if not found then return pedido; end if;

  for linha in
    select trim(p.empresa) as empresa, trim(p.fogo) as fogo, p.medida, p.marca,
      p.desenho, p.dot, p.vida, p.preco, p.motivo
    from jsonb_to_recordset(linhas) as p(
      empresa text, fogo text, medida text, marca text, desenho text,
      dot text, vida text, preco numeric, motivo text
    )
  loop
    if nullif(linha.empresa, '') is null or nullif(linha.fogo, '') is null then
      raise exception 'Informe empresa e número de fogo em todos os pneus.' using errcode = '22023';
    end if;
    insert into public.pneus (uid, "Emp", "Nr Pneu", medida, marca, dot, vida, desenho)
    values (
      linha.empresa || '-' || linha.fogo, linha.empresa, linha.fogo, linha.medida,
      linha.marca, coalesce(nullif(linha.dot, ''), '0000'), linha.vida, linha.desenho
    )
    on conflict ("Emp", "Nr Pneu") do update set
      medida = excluded.medida, marca = excluded.marca, dot = excluded.dot,
      vida = excluded.vida, desenho = excluded.desenho
    returning uid into vinculo;
    insert into public.itens_coleta (
      id_coleta, pneu_uid, empresa_pneu, numero_fogo, medida, marca, modelo, desenho, dot, vida,
      valor_reforma, motivo_saida, status_item
    ) values (
      pedido, vinculo, linha.empresa, linha.fogo, linha.medida, linha.marca, linha.desenho, linha.desenho,
      linha.dot, linha.vida, linha.preco, linha.motivo, 'NA REFORMADORA'
    );
  end loop;
  return pedido;
end;
$$;

notify pgrst, 'reload schema';
commit;
