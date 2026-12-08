-- Candidato de homologação, somente CI descartável após as seis propostas.
-- NÃO aplicar em produção. Não libera importações, exportação pelo frontend
-- ou outras escritas. Lotes antigos sem origem integral confirmada ficam fechados.
alter table public.frota_importacoes add constraint etapa6_lote_tipo unique(id,tipo);
create table frota_acesso.importacoes_escopo (
 lote_id uuid primary key,
 tipo text not null check(tipo in ('pneus','carros','sulco','calibragem','notas')),
 empresa text not null,
 garagem_id integer not null,
 foreign key(lote_id,tipo) references public.frota_importacoes(id,tipo),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
create index etapa6_importacao_par_idx on frota_acesso.importacoes_escopo(empresa,garagem_id,tipo);
alter table frota_acesso.importacoes_escopo enable row level security;
revoke all on frota_acesso.importacoes_escopo from public,anon,authenticated,service_role;
grant select on frota_acesso.importacoes_escopo to authenticated;
create policy etapa6_importacao_mapa on frota_acesso.importacoes_escopo for select to authenticated
 using (
   (tipo='notas' and frota_acesso.perfil_no_escopo(empresa,garagem_id)='financeiro')
   or (tipo in ('pneus','carros','sulco','calibragem')
     and frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor'))
 );
create policy etapa6_importacao_limite on public.frota_importacoes as restrictive for select to authenticated
 using (exists(select from frota_acesso.importacoes_escopo m
    where m.lote_id=frota_importacoes.id and m.tipo=frota_importacoes.tipo));
create policy etapa6_importacao_leitura on public.frota_importacoes for select to authenticated using(true);
-- Assinatura interna de deduplicação não é dado de relatório.
grant select(id,tipo,arquivo,quantidade,criado_em,criado_por) on public.frota_importacoes to authenticated;

-- RPCs de leitura usam RLS existente e filtram o par solicitado, mesmo quando
-- um usuário possui vários vínculos. Nenhuma função SECURITY DEFINER nova.
-- Limites de paginação explícitos: não retornar todo o banco em um único pedido.
create function public.relatorio_pneus_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(uid text,empresa text,fogo text,garagem_id integer,vida text,posicao text,localizacao text,sulco numeric,marca text,medida text,situacao text)
language sql stable security invoker set search_path='' as $$
 select p.uid,p."Emp",p."Nr Pneu",m.garagem_id,p.vida,p.posicao,p.localizacao,p.sulco_atual,p.marca,p.medida,p.status_pneu
 from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
 order by p.uid
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$$;
create function public.relatorio_eventos_escopo(p_empresa text,p_garagem_id integer,p_inicio date default null,p_fim date default null,p_limite integer default 200,p_offset integer default 0)
returns table(id uuid,pneu_uid text,empresa text,fogo text,garagem_id integer,carro_id uuid,posicao text,tipo text,ocorrido_em timestamptz,dados jsonb,responsavel uuid)
language sql stable security invoker set search_path='' as $$
 select e.id,e.pneu_uid,e.empresa,e.fogo,m.garagem_id,e.carro_id,e.posicao,e.tipo,e.ocorrido_em,e.dados,e.responsavel
 from public.pneu_eventos e join frota_acesso.eventos_escopo m on m.evento_id=e.id and m.empresa=e.empresa
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
   and (p_inicio is null or (e.ocorrido_em at time zone 'America/Sao_Paulo')::date>=p_inicio)
   and (p_fim is null or (e.ocorrido_em at time zone 'America/Sao_Paulo')::date<=p_fim)
 order by e.ocorrido_em desc,e.id
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$$;
create function public.relatorio_custos_escopo(p_empresa text,p_garagem_id integer,p_inicio date default null,p_fim date default null,p_limite integer default 200,p_offset integer default 0)
returns table(item_id uuid,nota_id uuid,numero text,serie text,emissao date,empresa text,garagem_id integer,fornecedor text,categoria text,descricao text,quantidade numeric,unitario numeric,total numeric)
language sql stable security invoker set search_path='' as $$
 select i.id,n.id,n.numero,n.serie,n.emissao,n.empresa,m.garagem_id,f.nome,c.nome,i.descricao,i.quantidade,i.unitario,i.total
 from public.fin_itens i join public.fin_notas n on n.id=i.nota_id
 join frota_acesso.notas_escopo m on m.nota_id=n.id and m.empresa=n.empresa
 join public.fin_fornecedores f on f.id=n.fornecedor_id
 join public.fin_categorias c on c.id=i.categoria_id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
   and (p_inicio is null or n.emissao>=p_inicio) and (p_fim is null or n.emissao<=p_fim)
 order by n.emissao desc,i.id
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$$;
create function public.relatorio_parcelas_escopo(p_empresa text,p_garagem_id integer,p_inicio date default null,p_fim date default null,p_limite integer default 200,p_offset integer default 0)
returns table(parcela_id uuid,nota_id uuid,numero text,serie text,emissao date,empresa text,garagem_id integer,fornecedor text,ordem integer,vencimento date,pago_em date,valor numeric)
language sql stable security invoker set search_path='' as $$
 select p.id,n.id,n.numero,n.serie,n.emissao,n.empresa,m.garagem_id,f.nome,p.ordem,p.vencimento,p.pago_em,p.valor
 from public.fin_parcelas p join public.fin_notas n on n.id=p.nota_id
 join frota_acesso.notas_escopo m on m.nota_id=n.id and m.empresa=n.empresa
 join public.fin_fornecedores f on f.id=n.fornecedor_id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
   and (p_inicio is null or n.emissao>=p_inicio) and (p_fim is null or n.emissao<=p_fim)
 order by n.emissao desc,p.id
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$$;
revoke all on function public.relatorio_pneus_escopo(text,integer,integer,integer),
 public.relatorio_eventos_escopo(text,integer,date,date,integer,integer),
 public.relatorio_custos_escopo(text,integer,date,date,integer,integer),
 public.relatorio_parcelas_escopo(text,integer,date,date,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.relatorio_pneus_escopo(text,integer,integer,integer),
 public.relatorio_eventos_escopo(text,integer,date,date,integer,integer),
 public.relatorio_custos_escopo(text,integer,date,date,integer,integer),
 public.relatorio_parcelas_escopo(text,integer,date,date,integer,integer) to authenticated;
