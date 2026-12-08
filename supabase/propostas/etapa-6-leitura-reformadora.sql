-- Candidato exclusivamente para o PostgreSQL descartável. Após propostas anteriores.
-- NÃO aplicar em produção. Nenhuma operação de escrita é reaberta.
-- A coleta é indivisível neste primeiro ensaio: cabeçalho e todos os itens
-- devem pertencer a um único par confirmado. Não inferir pela garagem atual.
alter table public.coletas add constraint etapa6_coleta_garagem unique(id,id_garagem);
create table frota_acesso.coletas_escopo (
  coleta_id uuid primary key,
  empresa text not null,
  garagem_id integer not null,
  foreign key (coleta_id,garagem_id) references public.coletas(id,id_garagem),
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create table frota_acesso.reformadoras_escopo (
  reformadora_id integer not null references public.empresas_reformadoras(id),
  empresa text not null,
  garagem_id integer not null,
  primary key (reformadora_id,empresa,garagem_id),
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table public.pneu_sucatas add constraint etapa6_sucata_empresa unique(id,empresa);
create table frota_acesso.sucatas_escopo (
  sucata_id uuid primary key,
  empresa text not null,
  garagem_id integer not null,
  foreign key (sucata_id,empresa) references public.pneu_sucatas(id,empresa),
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create table frota_acesso.motivos_sucata_escopo (
  codigo text not null references public.pneu_motivos_sucata(codigo),
  empresa text not null,
  garagem_id integer not null,
  primary key (codigo,empresa,garagem_id),
  foreign key (empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_coleta_par_idx on frota_acesso.coletas_escopo(empresa,garagem_id);
create index etapa6_reformadora_par_idx on frota_acesso.reformadoras_escopo(empresa,garagem_id);
create index etapa6_sucata_par_idx on frota_acesso.sucatas_escopo(empresa,garagem_id);
create index etapa6_motivo_par_idx on frota_acesso.motivos_sucata_escopo(empresa,garagem_id);
create index etapa6_item_coleta_idx on public.itens_coleta(id_coleta);

-- O catálogo de coletas não fica diretamente legível: a existência de uma
-- coleta recusada não deve aparecer em seu mapeamento.
alter table frota_acesso.coletas_escopo enable row level security;
revoke all on frota_acesso.coletas_escopo from public,anon,authenticated,service_role;
do $$
declare t text;
begin
  foreach t in array array['reformadoras_escopo','sucatas_escopo','motivos_sucata_escopo'] loop
    execute format('alter table frota_acesso.%I enable row level security',t);
    execute format('revoke all on frota_acesso.%I from public, anon, authenticated, service_role',t);
    execute format('grant select on frota_acesso.%I to authenticated',t);
    execute format($p$create policy etapa6_mapa_leitura on frota_acesso.%I for select to authenticated
      using (frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'))$p$,t);
  end loop;
end $$;

-- Exceção estritamente de leitura em schema NÃO exposto: precisa verificar
-- TODOS os itens, inclusive os invisíveis por RLS, sem recursão cabeçalho/item.
-- Não retorna dados nem quantidades. Autoriza pelo usuário da sessão antes
-- de examinar os itens. O proprietário deve ter acesso integral no ensaio.
create function frota_acesso.coleta_visivel(p_id uuid)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare par record;
begin
  if auth.uid() is null then return false; end if;
  select m.empresa,m.garagem_id into par
  from frota_acesso.coletas_escopo m
  join public.coletas c on c.id=m.coleta_id and c.id_garagem=m.garagem_id
  join frota_acesso.reformadoras_escopo r on r.reformadora_id=c.id_reformadora
    and r.empresa=m.empresa and r.garagem_id=m.garagem_id
  where m.coleta_id=p_id
    and frota_acesso.perfil_no_escopo(m.empresa,m.garagem_id) in ('consulta','operador','supervisor');
  if not found then return false; end if;
  return exists(select from public.itens_coleta i where i.id_coleta=p_id)
    and not exists(
      select from public.itens_coleta i
      where i.id_coleta=p_id and (
        i.empresa_pneu is distinct from par.empresa or i.pneu_uid is null
        or not exists(select from public.pneus p where p.uid=i.pneu_uid
          and p."Emp"=i.empresa_pneu and p."Nr Pneu"=i.numero_fogo)
        or i.status_item is null
        or i.status_item not in ('NA REFORMADORA','ENTREGUE','RECUSADO')
        or (i.destino_pneu is not null and i.destino_pneu not in (par.garagem_id::text,'SUCATA'))
        or (i.status_item in ('ENTREGUE','RECUSADO') and i.destino_pneu is null)
      )
    );
end $$;
revoke all on function frota_acesso.coleta_visivel(uuid) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.coleta_visivel(uuid) to authenticated;

drop policy frota_acesso on public.coletas;
drop policy frota_acesso on public.itens_coleta;
drop policy frota_acesso on public.empresas_reformadoras;
create policy etapa6_coleta_limite on public.coletas as restrictive for select to authenticated
  using (frota_acesso.coleta_visivel(id));
create policy etapa6_item_limite on public.itens_coleta as restrictive for select to authenticated
  using (frota_acesso.coleta_visivel(id_coleta));
create policy etapa6_reformadora_limite on public.empresas_reformadoras as restrictive for select to authenticated
  using (exists(select from frota_acesso.reformadoras_escopo m where m.reformadora_id=empresas_reformadoras.id));
-- O snapshot da sucata contém dados históricos e totais de reformas.
-- Confirmar o conteúdo COMPLETO (incluindo JSON e observações) antes de mapear;
-- registros com origem mista ou duvidosa permanecem ocultos.
create policy etapa6_sucata_limite on public.pneu_sucatas as restrictive for select to authenticated
  using (exists(select from frota_acesso.sucatas_escopo m where m.sucata_id=pneu_sucatas.id and m.empresa=pneu_sucatas.empresa));
create policy etapa6_motivo_limite on public.pneu_motivos_sucata as restrictive for select to authenticated
  using (exists(select from frota_acesso.motivos_sucata_escopo m where m.codigo=pneu_motivos_sucata.codigo));
do $$
declare t text;
begin
  foreach t in array array['coletas','itens_coleta','empresas_reformadoras','pneu_sucatas','pneu_motivos_sucata'] loop
    execute format('create policy etapa6_leitura on public.%I for select to authenticated using (true)',t);
  end loop;
end $$;
grant select on public.coletas,public.empresas_reformadoras,public.pneu_motivos_sucata to authenticated;
-- Não expor preços nem URLs de foto enquanto acesso financeiro e mídia
-- não estiverem definidos. Select * dessas duas tabelas não é autorizado.
grant select(id,id_coleta,numero_fogo,medida,marca,modelo,desenho,dot,vida,motivo_saida,
  data_entrega,sulco,destino_pneu,status_item,pneu_uid,empresa_pneu,recebido_em,recebido_por)
  on public.itens_coleta to authenticated;
grant select(id,pneu_uid,empresa,fogo,estado,motivo_codigo,dados,observacao,
  criado_em,criado_por,aprovado_em,aprovado_por,baixado_em,baixado_por)
  on public.pneu_sucatas to authenticated;
alter function public.resumo_sucatas(text) security invoker;
revoke all on function public.resumo_sucatas(text) from public,anon;
grant execute on function public.resumo_sucatas(text) to authenticated;
