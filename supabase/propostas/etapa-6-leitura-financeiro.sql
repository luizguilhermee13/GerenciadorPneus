-- Ensaio descartável após propostas anteriores. NÃO aplicar em produção.
-- Somente financeiro no par confirmado; sem escrita.
alter table public.fin_notas add constraint etapa6_nota_empresa unique(id,empresa);
create table frota_acesso.notas_escopo (
 nota_id uuid primary key,
 empresa text not null, garagem_id integer not null,
 foreign key(nota_id,empresa) references public.fin_notas(id,empresa),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create table frota_acesso.fornecedores_fin_escopo (
 fornecedor_id uuid not null references public.fin_fornecedores(id),
 empresa text not null, garagem_id integer not null,
 primary key(fornecedor_id,empresa,garagem_id),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create table frota_acesso.categorias_fin_escopo (
 categoria_id uuid not null references public.fin_categorias(id),
 empresa text not null, garagem_id integer not null,
 primary key(categoria_id,empresa,garagem_id),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_nota_par_idx on frota_acesso.notas_escopo(empresa,garagem_id);
create index etapa6_fin_forn_par_idx on frota_acesso.fornecedores_fin_escopo(empresa,garagem_id);
create index etapa6_fin_cat_par_idx on frota_acesso.categorias_fin_escopo(empresa,garagem_id);
alter table frota_acesso.notas_escopo enable row level security;
revoke all on frota_acesso.notas_escopo from public,anon,authenticated,service_role;
do $$
declare t text;
begin
 foreach t in array array['fornecedores_fin_escopo','categorias_fin_escopo'] loop
  execute format('alter table frota_acesso.%I enable row level security',t);
  execute format('revoke all on frota_acesso.%I from public,anon,authenticated,service_role',t);
  execute format('grant select on frota_acesso.%I to authenticated',t);
  execute format($p$create policy etapa6_fin_mapa on frota_acesso.%I for select to authenticated
   using (frota_acesso.perfil_no_escopo(empresa,garagem_id)='financeiro')$p$,t);
 end loop;
end $$;

-- Definer privado, somente booleano: inspeciona TODOS os filhos sem recursão
-- RLS. Autoriza primeiro o usuário. Confirmação cadastral cobre todo o conteúdo.
create function frota_acesso.nota_visivel(p_id uuid)
returns boolean language plpgsql stable security definer set search_path='' as $$
declare n record;
begin
 if auth.uid() is null then return false; end if;
 select f.*,m.garagem_id into n
 from public.fin_notas f join frota_acesso.notas_escopo m on m.nota_id=f.id and m.empresa=f.empresa
 join frota_acesso.fornecedores_fin_escopo fo on fo.fornecedor_id=f.fornecedor_id
   and fo.empresa=m.empresa and fo.garagem_id=m.garagem_id
 where f.id=p_id and frota_acesso.perfil_no_escopo(m.empresa,m.garagem_id)='financeiro';
 if not found then return false; end if;
 -- Notas de coleta exigem confirmação independente do mesmo par;
 -- não se concede ao financeiro acesso direto à tabela operacional.
 if n.coleta_id is not null then
  if not exists(
   select from frota_acesso.coletas_escopo m
   join public.coletas c on c.id=m.coleta_id and c.id_garagem=m.garagem_id
   join frota_acesso.reformadoras_escopo r on r.reformadora_id=c.id_reformadora
     and r.empresa=m.empresa and r.garagem_id=m.garagem_id
   where m.coleta_id=n.coleta_id and m.empresa=n.empresa and m.garagem_id=n.garagem_id
  ) or not exists(select from public.itens_coleta i where i.id_coleta=n.coleta_id)
    or exists(select from public.itens_coleta i where i.id_coleta=n.coleta_id and (
      i.empresa_pneu is distinct from n.empresa or i.pneu_uid is null
      or not exists(select from public.pneus p where p.uid=i.pneu_uid
        and p."Emp"=i.empresa_pneu and p."Nr Pneu"=i.numero_fogo)
      or i.status_item is null or i.status_item not in ('NA REFORMADORA','ENTREGUE','RECUSADO')
      or (i.destino_pneu is not null and i.destino_pneu not in (n.garagem_id::text,'SUCATA'))
      or (i.status_item in ('ENTREGUE','RECUSADO') and i.destino_pneu is null)
    )) then return false; end if;
 end if;
 if exists(select from public.fin_itens i where i.nota_id=n.id and (
   not exists(select from frota_acesso.categorias_fin_escopo ca where ca.categoria_id=i.categoria_id
     and ca.empresa=n.empresa and ca.garagem_id=n.garagem_id)
   or (i.coleta_item_id is not null and (
     i.quantidade is distinct from 1::numeric or not exists(
       select from public.itens_coleta ic join public.fin_categorias cat on cat.id=i.categoria_id
       where ic.id=i.coleta_item_id and ic.id_coleta=n.coleta_id and ic.empresa_pneu=n.empresa
         and ic.pneu_uid is not null and ic.status_item='ENTREGUE'
         and ((cat.grupo='recapagem' and upper(btrim(ic.motivo_saida))='REFORMA')
           or (cat.grupo='conserto' and upper(btrim(ic.motivo_saida))='CONSERTO'))
     )
   ))
 )) then return false; end if;
 return (select sum(i.total) from public.fin_itens i where i.nota_id=n.id) is not distinct from n.total
    and (select sum(p.valor) from public.fin_parcelas p where p.nota_id=n.id) is not distinct from n.total;
end $$;
revoke all on function frota_acesso.nota_visivel(uuid) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.nota_visivel(uuid) to authenticated;
create policy etapa6_nota_mapa on frota_acesso.notas_escopo for select to authenticated
 using (frota_acesso.nota_visivel(nota_id));
grant select on frota_acesso.notas_escopo to authenticated;

create policy etapa6_fin_fornecedor_limite on public.fin_fornecedores as restrictive for select to authenticated
 using (exists(select from frota_acesso.fornecedores_fin_escopo m where m.fornecedor_id=fin_fornecedores.id));
create policy etapa6_fin_categoria_limite on public.fin_categorias as restrictive for select to authenticated
 using (exists(select from frota_acesso.categorias_fin_escopo m where m.categoria_id=fin_categorias.id));
create policy etapa6_fin_nota_limite on public.fin_notas as restrictive for select to authenticated
 using (frota_acesso.nota_visivel(id));
create policy etapa6_fin_item_limite on public.fin_itens as restrictive for select to authenticated
 using (frota_acesso.nota_visivel(nota_id));
create policy etapa6_fin_parcela_limite on public.fin_parcelas as restrictive for select to authenticated
 using (frota_acesso.nota_visivel(nota_id));
do $$
declare t text;
begin
 foreach t in array array['fin_fornecedores','fin_categorias','fin_notas','fin_itens','fin_parcelas'] loop
  execute format('create policy etapa6_fin_leitura on public.%I for select to authenticated using (true)',t);
  execute format('grant select on public.%I to authenticated',t);
 end loop;
end $$;
alter function public.resumo_financeiro_pneus() security invoker;
revoke all on function public.resumo_financeiro_pneus() from public,anon;
grant execute on function public.resumo_financeiro_pneus() to authenticated;
create function public.resumo_financeiro_escopo(p_empresa text,p_garagem_id integer)
returns jsonb language sql stable security invoker set search_path='' as $$
 select case when frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='financeiro' then
  jsonb_build_object(
   'mes',coalesce((select sum(n.total) from public.fin_notas n join frota_acesso.notas_escopo m on m.nota_id=n.id
     where m.empresa=p_empresa and m.garagem_id=p_garagem_id
       and n.emissao>=date_trunc('month',now() at time zone 'America/Sao_Paulo')::date
       and n.emissao<(date_trunc('month',now() at time zone 'America/Sao_Paulo')+interval '1 month')::date),0),
   'aberto',coalesce((select sum(p.valor) from public.fin_parcelas p join frota_acesso.notas_escopo m on m.nota_id=p.nota_id
     where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p.pago_em is null),0))
 else null end
$$;
revoke all on function public.resumo_financeiro_escopo(text,integer) from public,anon,authenticated,service_role;
grant execute on function public.resumo_financeiro_escopo(text,integer) to authenticated;
