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
    ('pneus_limpeza', false, true),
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

alter view public.contagem_pneus_view set (security_invoker = true);
revoke all on public.contagem_pneus_view from public, anon, authenticated;
do $$
declare
  coluna record;
begin
  for coluna in select attname from pg_attribute
    where attrelid = 'public.contagem_pneus_view'::regclass and attnum > 0 and not attisdropped
  loop
    execute format('revoke all (%I) on public.contagem_pneus_view from public, anon, authenticated', coluna.attname);
  end loop;
end $$;
grant select on public.contagem_pneus_view to authenticated;

notify pgrst, 'reload schema';
commit;
