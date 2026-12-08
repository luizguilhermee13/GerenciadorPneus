-- Candidato de homologação exclusivamente para banco descartável.
-- Executar após as três propostas anteriores, dentro de transação revertida.
-- Não reabre escrita, ajustes, nem as RPCs legadas por nome de garagem.

-- Uma localização ou categoria configurada pode conter informação particular.
-- Liberar apenas as regras explicitamente confirmadas para cada par.
create table frota_acesso.localizacoes_estoque_escopo (
  nome text not null references public.estoque_localizacoes(nome),
  empresa text not null,
  garagem_id integer not null,
  primary key (nome,empresa,garagem_id),
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create table frota_acesso.categorias_estoque_escopo (
  nome text not null references public.estoque_categorias(nome),
  empresa text not null,
  garagem_id integer not null,
  primary key (nome,empresa,garagem_id),
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
-- Snapshots antigos não têm empresa nem ID de garagem. Só associar quando
-- TODO o conteúdo, inclusive contagens agregadas e observações, for confirmado
-- como pertencente ao mesmo par. Não atribuir por nome ou por autor.
create table frota_acesso.conferencias_escopo (
  conferencia_id uuid primary key references public.estoque_conferencias(id),
  empresa text not null,
  garagem_id integer not null,
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_local_escopo_idx on frota_acesso.localizacoes_estoque_escopo(empresa,garagem_id);
create index etapa6_categoria_escopo_idx on frota_acesso.categorias_estoque_escopo(empresa,garagem_id);
create index etapa6_conferencia_escopo_idx on frota_acesso.conferencias_escopo(empresa,garagem_id);

do $$
declare t text;
begin
  foreach t in array array['localizacoes_estoque_escopo','categorias_estoque_escopo','conferencias_escopo'] loop
    execute format('alter table frota_acesso.%I enable row level security',t);
    execute format('revoke all on frota_acesso.%I from public, anon, authenticated, service_role',t);
    execute format('grant select on frota_acesso.%I to authenticated',t);
    execute format($p$create policy etapa6_mapa_leitura on frota_acesso.%I for select to authenticated
      using (frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'))$p$,t);
  end loop;
end $$;

create policy etapa6_local_limite on public.estoque_localizacoes as restrictive for select to authenticated
  using (exists(select from frota_acesso.localizacoes_estoque_escopo m where m.nome=estoque_localizacoes.nome));
create policy etapa6_categoria_limite on public.estoque_categorias as restrictive for select to authenticated
  using (exists(select from frota_acesso.categorias_estoque_escopo m where m.nome=estoque_categorias.nome));
create policy etapa6_conferencia_limite on public.estoque_conferencias as restrictive for select to authenticated
  using (exists(select from frota_acesso.conferencias_escopo m where m.conferencia_id=estoque_conferencias.id));
create policy etapa6_local_leitura on public.estoque_localizacoes for select to authenticated using (true);
create policy etapa6_categoria_leitura on public.estoque_categorias for select to authenticated using (true);
create policy etapa6_conferencia_leitura on public.estoque_conferencias for select to authenticated using (true);
grant select on public.estoque_localizacoes, public.estoque_categorias, public.estoque_conferencias to authenticated;

-- Reutiliza classificação e precedência da migração 202611290002, mas
-- seleciona exclusivamente o par indicado. Um usuário com vários vínculos
-- não mistura pneus ou regras de outros pares. Sem acesso retorna zero linhas,
-- não uma falsa contagem de estoque zerado. Saldo válido sem pneus retorna
-- categorias confirmadas com zero. Nunca usa o nome legado da garagem.
create function public.estimar_estoque_escopo(p_empresa text, p_garagem_id integer, p_local text, p_medida text)
returns table(categoria text, sistema integer)
language sql stable security invoker set search_path = '' as $$
  with saldo as (
    select coalesce(c.nome, 'Sem classificação') as nome, count(*)::integer as total
    from public.pneus p
    join frota_acesso.pneus_escopo pe on pe.pneu_uid=p.uid
      and pe.empresa=p."Emp" and pe.empresa=p_empresa and pe.garagem_id=p_garagem_id
    join public.estoque_localizacoes l on l.nome = p_local
      and upper(btrim(case l.campo when 'posicao' then p.posicao else p.localizacao end))
          = upper(btrim(l.valor))
    left join lateral (
      select regra.nome from public.estoque_categorias regra
      join frota_acesso.categorias_estoque_escopo ce on ce.nome=regra.nome
        and ce.empresa=p_empresa and ce.garagem_id=p_garagem_id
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
    where upper(btrim(p.medida)) = upper(btrim(p_medida))
    group by 1
  ), categorias as (
    select c.nome from public.estoque_categorias c
    join frota_acesso.categorias_estoque_escopo ce on ce.nome=c.nome
      and ce.empresa=p_empresa and ce.garagem_id=p_garagem_id
    union all
    select 'Sem classificação' from public.estoque_localizacoes where nome = p_local
  )
  select categorias.nome, coalesce(saldo.total, 0)
  from categorias
  left join saldo on saldo.nome = categorias.nome
  where frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id) in ('consulta','operador','supervisor')
    and nullif(btrim(p_medida),'') is not null
    and exists (select from frota_acesso.localizacoes_estoque_escopo le
      where le.nome=p_local and le.empresa=p_empresa and le.garagem_id=p_garagem_id)
  order by categorias.nome
$$;
revoke all on function public.estimar_estoque_escopo(text,integer,text,text) from public, anon, authenticated, service_role;
grant execute on function public.estimar_estoque_escopo(text,integer,text,text) to authenticated;
