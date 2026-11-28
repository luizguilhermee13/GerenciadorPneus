-- Apply first to a staging copy of the fleet schema, after provisioning Auth users.
begin;

do $$
declare
  recurso record;
  coluna record;
  acesso text := $expr$(
    (select auth.jwt())->'app_metadata'->>'frota_perfil' in ('consulta', 'operador')
    or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb
  )$expr$;
  operador text := $expr$(
    (select auth.jwt())->'app_metadata'->>'frota_perfil' = 'operador'
    or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb
  )$expr$;
begin
  for recurso in select * from (values
    ('pneus', true, true),
    ('carros', false, false),
    ('garagens', false, false),
    ('pneus_limpeza', true, true),
    ('auditoria_inventario', true, false),
    ('coletas', true, false),
    ('itens_coleta', true, true),
    ('empresas_reformadoras', false, false),
    ('movimentacoes', false, false),
    ('calibragem', false, false),
    ('equipamentos', false, false),
    ('frota_registros', false, false)
  ) as t(nome, insere, atualiza)
  loop
    execute format('alter table public.%I enable row level security', recurso.nome);
    execute format('revoke all on public.%I from public, anon, authenticated', recurso.nome);
    -- Table-level REVOKE does not remove independent column grants.
    for coluna in select attname from pg_attribute
      where attrelid = format('public.%I', recurso.nome)::regclass and attnum > 0 and not attisdropped
    loop
      execute format('revoke all (%I) on public.%I from public, anon, authenticated', coluna.attname, recurso.nome);
    end loop;
    execute format('grant select on public.%I to authenticated', recurso.nome);
    -- Restrictive guards cap access even when an older permissive policy still exists.
    execute format('create policy frota_acesso on public.%I as restrictive to authenticated using (%s) with check (%s)', recurso.nome, acesso, acesso);
    execute format('create policy frota_consulta on public.%I for select to authenticated using (%s)', recurso.nome, acesso);
    if recurso.insere then
      execute format('grant insert on public.%I to authenticated', recurso.nome);
      execute format('create policy frota_insercao_limite on public.%I as restrictive for insert to authenticated with check (%s)', recurso.nome, operador);
      execute format('create policy frota_insercao on public.%I for insert to authenticated with check (%s)', recurso.nome, operador);
    end if;
    if recurso.atualiza then
      execute format('grant update on public.%I to authenticated', recurso.nome);
      execute format('create policy frota_atualizacao_limite on public.%I as restrictive for update to authenticated using (%s) with check (%s)', recurso.nome, operador, operador);
      execute format('create policy frota_atualizacao on public.%I for update to authenticated using (%s) with check (%s)', recurso.nome, operador, operador);
    end if;
  end loop;
end $$;

-- Preserve the legacy insert surface and require the actual session author.
grant insert (id, tipo, empresa, numero_fogo, destino, pressao, carro, odometro,
  equipamento, situacao, observacao) on public.frota_registros to authenticated;
create policy frota_registro_autor on public.frota_registros
  as restrictive for insert to authenticated with check (
    operador = (select auth.uid())
    and (
      (select auth.jwt())->'app_metadata'->>'frota_perfil' = 'operador'
      or (select auth.jwt())->'app_metadata'->'frota_operador' = 'true'::jsonb
    )
  );
create policy frota_registro_insercao on public.frota_registros
  for insert to authenticated with check (operador = (select auth.uid()));

do $$
declare
  nome_view text;
  coluna record;
begin
  foreach nome_view in array array['contagem_pneus_view', 'estatisticas_sulco_view'] loop
    execute format('alter view public.%I set (security_invoker = true)', nome_view);
    execute format('revoke all on public.%I from public, anon, authenticated', nome_view);
    for coluna in select attname from pg_attribute
      where attrelid = format('public.%I', nome_view)::regclass and attnum > 0 and not attisdropped
    loop
      execute format('revoke all (%I) on public.%I from public, anon, authenticated', coluna.attname, nome_view);
    end loop;
    execute format('grant select on public.%I to authenticated', nome_view);
  end loop;
end $$;

-- These legacy endpoints run with the owner privileges and bypass table RLS.
-- Retain explicit backend access. Audit consumers before deployment.
grant execute on function public.dashboard_pneus_real_v3(), public.get_pneus_stats(),
  public.get_pneus_stats_definitivo() to service_role;
revoke execute on function public.dashboard_pneus_real_v3(), public.get_pneus_stats(),
  public.get_pneus_stats_definitivo() from public, anon, authenticated;

-- Keep the audited authenticated access for invoker functions and block anonymous callers.
grant execute on function public.atualizar_pneu_pos_inventario(), public.check_estoque_venculo(),
  public.contar_pneus_reforma(), public.contar_total_pneus(),
  public.mover_pneu_para_estoque(text,text) to authenticated, service_role;
revoke execute on function public.atualizar_pneu_pos_inventario(), public.check_estoque_venculo(),
  public.contar_pneus_reforma(), public.contar_total_pneus(),
  public.mover_pneu_para_estoque(text,text) from public, anon;

revoke all on sequence public.empresas_reformadoras_id_seq, public.equipamentos_id_seq,
  public.garagens_id_seq from public, anon;

create function public.registrar_coleta_frota_v2(
  pedido uuid, nota text, envio date, garagem integer, reformadora integer, linhas jsonb
) returns uuid
language plpgsql security invoker set search_path = ''
as $$
declare
  linha record;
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
    insert into public.itens_coleta (
      id_coleta, numero_fogo, medida, marca, modelo, desenho, dot, vida,
      valor_reforma, motivo_saida, status_item
    ) values (
      pedido, linha.fogo, linha.medida, linha.marca, linha.desenho, linha.desenho,
      linha.dot, linha.vida, linha.preco, linha.motivo, 'NA REFORMADORA'
    );
    insert into public.pneus (uid, "Emp", "Nr Pneu", medida, marca, dot, vida, desenho)
    values (
      linha.empresa || '-' || linha.fogo, linha.empresa, linha.fogo, linha.medida,
      linha.marca, coalesce(nullif(linha.dot, ''), '0000'), linha.vida, linha.desenho
    )
    on conflict ("Emp", "Nr Pneu") do update set
      medida = excluded.medida, marca = excluded.marca, dot = excluded.dot,
      vida = excluded.vida, desenho = excluded.desenho;
  end loop;
  return pedido;
end;
$$;

revoke all on function public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb)
  from public, anon;
grant execute on function public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb)
  to authenticated;

notify pgrst, 'reload schema';
commit;
