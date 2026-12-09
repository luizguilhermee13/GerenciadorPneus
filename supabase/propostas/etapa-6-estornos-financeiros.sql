-- Candidato para CI descartável. NÃO aplicar em produção.
-- Estorno lógico de quitação, não devolução bancária ou cancelamento fiscal.
create table frota_acesso.estornos_financeiros (
 id uuid primary key, pagamento_id uuid not null references frota_acesso.financeiro_gravacoes(id),
 parcela_id uuid not null references public.fin_parcelas(id),
 nota_id uuid not null references public.fin_notas(id),
 empresa text not null, garagem_id integer not null,
 pagador uuid not null, solicitante uuid not null, solicitado_em timestamptz not null default clock_timestamp(),
 motivo text not null check(length(btrim(motivo)) between 1 and 500),
 antes jsonb not null, estado text not null default 'pendente' check(estado in ('pendente','aprovado','rejeitado')),
 decisor uuid, decidido_em timestamptz, justificativa text, depois jsonb,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id),
 check((estado='pendente' and decisor is null and decidido_em is null and justificativa is null and depois is null)
 or (estado<>'pendente' and decisor is not null and decisor<>solicitante and decisor<>pagador
 and decidido_em is not null and length(btrim(justificativa)) between 1 and 500 and justificativa is not null
 and ((estado='aprovado' and depois is not null) or (estado='rejeitado' and depois is null))))
);
create unique index etapa6_estorno_por_pagamento on frota_acesso.estornos_financeiros(pagamento_id) where estado in ('pendente','aprovado');
create unique index etapa6_estorno_pendente_parcela on frota_acesso.estornos_financeiros(parcela_id) where estado='pendente';
create index etapa6_estorno_par on frota_acesso.estornos_financeiros(empresa,garagem_id,solicitado_em desc,id);
alter table frota_acesso.estornos_financeiros enable row level security;
revoke all on frota_acesso.estornos_financeiros from public,anon,authenticated,service_role;
grant select on frota_acesso.estornos_financeiros to authenticated;
create policy etapa6_estorno_leitura on frota_acesso.estornos_financeiros for select to authenticated using(
 frota_acesso.perfil_no_escopo(empresa,garagem_id)='financeiro' and frota_acesso.nota_visivel(nota_id)
);
-- Múltiplos pagamentos sucessivos são possíveis apenas após estorno aprovado.
-- O escritor continua serializado por escopo e parcela; histórico não é removido.
drop index frota_acesso.etapa6_fin_gravacao_parcela;
create index etapa6_fin_pagamentos_historico on frota_acesso.financeiro_gravacoes(parcela_id,id) where acao='pagamento';

create function frota_acesso.solicitar_estorno(p_id uuid,p_empresa text,p_garagem_id integer,p_pagamento uuid,p_motivo text)
returns uuid language plpgsql security definer set search_path='' as $$
declare g frota_acesso.financeiro_gravacoes%rowtype; r frota_acesso.estornos_financeiros%rowtype;
 p public.fin_parcelas%rowtype;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='financeiro'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_pagamento is null or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500
 then raise exception 'Dados inválidos.' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,70));
 select * into r from frota_acesso.estornos_financeiros where id=p_id;
 if found then
  if r.empresa=p_empresa and r.garagem_id=p_garagem_id and r.solicitante=auth.uid()
  and r.pagamento_id=p_pagamento and r.motivo=btrim(p_motivo) and frota_acesso.nota_visivel(r.nota_id)
  then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 select * into g from frota_acesso.financeiro_gravacoes x
 where x.id=p_pagamento and x.empresa=p_empresa and x.garagem_id=p_garagem_id and x.acao='pagamento';
 if not found or not frota_acesso.nota_visivel(g.nota_id) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from public.fin_notas n join frota_acesso.notas_escopo m on m.nota_id=n.id
 where n.id=g.nota_id and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of n for share of m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select * into p from public.fin_parcelas x where x.id=g.parcela_id and x.nota_id=g.nota_id for update;
 if not found or p.pago_em is null or p.pago_por is distinct from g.responsavel
 or to_jsonb(p) is distinct from g.resultado->'depois'
 or exists(select from frota_acesso.estornos_financeiros x where x.pagamento_id=g.id and x.estado in ('pendente','aprovado'))
 then raise exception 'Pagamento indisponível ou desatualizado.' using errcode='22023'; end if;
 insert into frota_acesso.estornos_financeiros(id,pagamento_id,parcela_id,nota_id,empresa,garagem_id,pagador,solicitante,motivo,antes)
 values(p_id,g.id,p.id,g.nota_id,p_empresa,p_garagem_id,g.responsavel,auth.uid(),btrim(p_motivo),to_jsonb(p));
 return p_id;
end $$;
create function frota_acesso.decidir_estorno(p_id uuid,p_empresa text,p_garagem_id integer,p_aprovar boolean,p_justificativa text)
returns uuid language plpgsql security definer set search_path='' as $$
declare r frota_acesso.estornos_financeiros%rowtype; p public.fin_parcelas%rowtype;
 v_depois public.fin_parcelas%rowtype; v_estado text;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='financeiro'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select * into r from frota_acesso.estornos_financeiros where id=p_id and empresa=p_empresa and garagem_id=p_garagem_id for update;
 if not found or auth.uid() in (r.solicitante,r.pagador) or not frota_acesso.nota_visivel(r.nota_id)
 then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_aprovar is null or nullif(btrim(p_justificativa),'') is null or length(btrim(p_justificativa))>500
 then raise exception 'Justificativa obrigatória.' using errcode='22023'; end if;
 v_estado:=case when p_aprovar then 'aprovado' else 'rejeitado' end;
 if r.estado<>'pendente' then
  if r.estado=v_estado and r.decisor=auth.uid() and r.justificativa=btrim(p_justificativa) then return p_id; end if;
  raise exception 'Solicitação encerrada.' using errcode='22023'; end if;
 if p_aprovar then
  perform 1 from public.fin_notas n join frota_acesso.notas_escopo m on m.nota_id=n.id
  where n.id=r.nota_id and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of n for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  select * into p from public.fin_parcelas x where x.id=r.parcela_id and x.nota_id=r.nota_id for update;
  if not found or p.pago_em is null or p.pago_por is distinct from r.pagador
  or to_jsonb(p) is distinct from r.antes
  or not exists(select from frota_acesso.financeiro_gravacoes g where g.id=r.pagamento_id and g.acao='pagamento'
   and g.nota_id=r.nota_id and g.parcela_id=r.parcela_id and g.empresa=p_empresa and g.garagem_id=p_garagem_id and g.responsavel=r.pagador
   and g.resultado->'depois'=r.antes)
  then raise exception 'Pagamento desatualizado.' using errcode='22023'; end if;
  update public.fin_parcelas set pago_em=null,pago_por=null where id=r.parcela_id returning * into v_depois;
  if not found or v_depois.pago_em is not null or v_depois.pago_por is not null
  or (to_jsonb(v_depois)-'pago_em'-'pago_por') is distinct from (r.antes-'pago_em'-'pago_por')
  then raise exception 'Parcela alterada inesperadamente.' using errcode='22023'; end if;
 end if;
 update frota_acesso.estornos_financeiros set estado=v_estado,decisor=auth.uid(),decidido_em=clock_timestamp(),
 justificativa=btrim(p_justificativa),depois=case when p_aprovar then to_jsonb(v_depois) end where id=p_id;
 return p_id;
end $$;
revoke all on function frota_acesso.solicitar_estorno(uuid,text,integer,uuid,text),frota_acesso.decidir_estorno(uuid,text,integer,boolean,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.solicitar_estorno(uuid,text,integer,uuid,text),frota_acesso.decidir_estorno(uuid,text,integer,boolean,text) to authenticated;
create function public.solicitar_estorno_financeiro_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_pagamento uuid,p_motivo text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.solicitar_estorno(p_id,p_empresa,p_garagem_id,p_pagamento,p_motivo)
$$;
create function public.decidir_estorno_financeiro_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_aprovar boolean,p_justificativa text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.decidir_estorno(p_id,p_empresa,p_garagem_id,p_aprovar,p_justificativa)
$$;
revoke all on function public.solicitar_estorno_financeiro_escopo(uuid,text,integer,uuid,text),public.decidir_estorno_financeiro_escopo(uuid,text,integer,boolean,text) from public,anon,authenticated,service_role;
grant execute on function public.solicitar_estorno_financeiro_escopo(uuid,text,integer,uuid,text),public.decidir_estorno_financeiro_escopo(uuid,text,integer,boolean,text) to authenticated;

-- Identifica o pagamento ativo sem liberar a trilha privada inteira.
create function frota_acesso.listar_pagamentos_ativos(p_empresa text,p_garagem_id integer,p_limite integer,p_offset integer)
returns table(pagamento_id uuid,parcela_id uuid,nota_id uuid,pago_em date,pago_por uuid,valor numeric,estorno_pendente boolean)
language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id) is distinct from 'financeiro'
 then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 return query select g.id,p.id,g.nota_id,p.pago_em,p.pago_por,p.valor,
 exists(select from frota_acesso.estornos_financeiros r where r.pagamento_id=g.id and r.estado='pendente')
 from frota_acesso.financeiro_gravacoes g join public.fin_parcelas p on p.id=g.parcela_id and p.nota_id=g.nota_id
 join frota_acesso.notas_escopo m on m.nota_id=g.nota_id and m.empresa=g.empresa and m.garagem_id=g.garagem_id
 where g.empresa=p_empresa and g.garagem_id=p_garagem_id and g.acao='pagamento'
 and frota_acesso.nota_visivel(g.nota_id) and p.pago_em is not null and p.pago_por=g.responsavel and to_jsonb(p)=g.resultado->'depois'
 and not exists(select from frota_acesso.estornos_financeiros r where r.pagamento_id=g.id and r.estado='aprovado')
 order by g.ocorrido_em desc,g.id limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0));
end $$;
revoke all on function frota_acesso.listar_pagamentos_ativos(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.listar_pagamentos_ativos(text,integer,integer,integer) to authenticated;
create function public.listar_pagamentos_ativos_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(pagamento_id uuid,parcela_id uuid,nota_id uuid,pago_em date,pago_por uuid,valor numeric,estorno_pendente boolean)
language sql stable security invoker set search_path='' as $$
 select * from frota_acesso.listar_pagamentos_ativos(p_empresa,p_garagem_id,p_limite,p_offset)
$$;
revoke all on function public.listar_pagamentos_ativos_escopo(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.listar_pagamentos_ativos_escopo(text,integer,integer,integer) to authenticated;

create or replace function frota_acesso.pagar_parcela_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_parcela uuid,p_data date)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 v_nota public.fin_notas%rowtype; v_parcela public.fin_parcelas%rowtype; v_depois public.fin_parcelas%rowtype;
 v_anterior frota_acesso.financeiro_gravacoes%rowtype; v_pedido jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='financeiro'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_parcela is null or p_data is null or p_data>(now() at time zone 'America/Sao_Paulo')::date
 then raise exception 'Dados de pagamento inválidos.' using errcode='22023'; end if;
 select n.* into v_nota from public.fin_notas n join frota_acesso.notas_escopo m on m.nota_id=n.id
 join public.fin_parcelas p on p.nota_id=n.id
 where p.id=p_parcela and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of n for share of m;
 if not found or not frota_acesso.nota_visivel(v_nota.id) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 v_pedido:=jsonb_build_object('parcela',p_parcela,'data',p_data);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,65));
 select * into v_anterior from frota_acesso.financeiro_gravacoes where id=p_id;
 if found then
  if v_anterior.responsavel=auth.uid() and v_anterior.empresa=p_empresa and v_anterior.garagem_id=p_garagem_id
   and v_anterior.acao='pagamento' and v_anterior.parcela_id=p_parcela and v_anterior.pedido=v_pedido then
    if exists(select from frota_acesso.estornos_financeiros r where r.pagamento_id=p_id and r.estado='aprovado')
    then raise exception 'Pagamento estornado; use um novo identificador.' using errcode='22023'; end if;
    return p_parcela;
  end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 select * into v_parcela from public.fin_parcelas where id=p_parcela and nota_id=v_nota.id for update;
 if not found or v_parcela.pago_em is not null or v_parcela.pago_por is not null or p_data<v_nota.emissao
 then raise exception 'Parcela ou data indisponível.' using errcode='22023'; end if;
 if exists(select from frota_acesso.financeiro_gravacoes g where g.parcela_id=p_parcela and g.acao='pagamento'
  and not exists(select from frota_acesso.estornos_financeiros r where r.pagamento_id=g.id and r.estado='aprovado'))
 then raise exception 'Trilha de pagamento inconsistente.' using errcode='22023'; end if;
 update public.fin_parcelas set pago_em=p_data,pago_por=auth.uid() where id=p_parcela returning * into v_depois;
 if not found or v_depois.pago_em is distinct from p_data or v_depois.pago_por is distinct from auth.uid()
 or (to_jsonb(v_depois)-'pago_em'-'pago_por') is distinct from (to_jsonb(v_parcela)-'pago_em'-'pago_por')
 then raise exception 'Parcela alterada inesperadamente.' using errcode='22023'; end if;
 insert into frota_acesso.financeiro_gravacoes(id,nota_id,parcela_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,v_nota.id,p_parcela,p_empresa,p_garagem_id,'pagamento',auth.uid(),v_pedido,jsonb_build_object('antes',to_jsonb(v_parcela),'depois',to_jsonb(v_depois)));
 return p_parcela;
end $$;
create or replace function frota_acesso.consultar_auditoria(p_empresa text,p_garagem_id integer,p_modulo text,p_inicio timestamptz,p_fim timestamptz,p_limite integer,p_offset integer)
returns table(chave text,modulo text,acao text,empresa text,garagem_id integer,ocorrido_em timestamptz,responsavel uuid,origem_responsavel text)
language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or not exists(
 select from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid()
 and v.ativo and v.perfil='administrador'
 ) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_modulo is not null and p_modulo not in ('operacao','estoque','transferencia','reformadora','sucata','financeiro','importacao','acesso','provisionamento')
 or (p_inicio is not null and p_fim is not null and p_inicio>=p_fim)
 then raise exception 'Filtro inválido.' using errcode='22023'; end if;
 return query
 with eventos(k,m,a,emp,g,t,u,o) as (
 select 'operacao:'||e.id::text,'operacao',e.tipo,s.empresa,s.garagem_id,e.ocorrido_em,e.responsavel,'usuario'
 from public.pneu_eventos e join frota_acesso.eventos_escopo s on s.evento_id=e.id and s.empresa=e.empresa
 where s.empresa=p_empresa and s.garagem_id=p_garagem_id
 union all
 select 'correcao:'||r.id::text||':solicitacao','operacao','correcao_solicitada',r.empresa,r.garagem_id,r.solicitado_em,r.solicitante,'usuario'
 from frota_acesso.correcoes_medicao r where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 union all
 select 'correcao:'||r.id::text||':decisao','operacao','correcao_'||r.estado,r.empresa,r.garagem_id,r.decidido_em,r.decisor,'usuario'
 from frota_acesso.correcoes_medicao r where r.empresa=p_empresa and r.garagem_id=p_garagem_id and r.estado<>'pendente'
 union all
 select 'conferencia:'||c.id::text,'estoque','conferencia',s.empresa,s.garagem_id,c.criado_em,c.responsavel,'usuario'
 from public.estoque_conferencias c join frota_acesso.conferencias_escopo s on s.conferencia_id=c.id
 where s.empresa=p_empresa and s.garagem_id=p_garagem_id
 union all
 select 'ajuste:'||j.id::text||':solicitacao','estoque','ajuste_solicitado',j.empresa,j.garagem_id,j.solicitado_em,j.solicitante,'usuario'
 from frota_acesso.ajustes_estoque j where j.empresa=p_empresa and j.garagem_id=p_garagem_id
 union all
 select 'ajuste:'||j.id::text||':decisao','estoque','ajuste_'||j.estado,j.empresa,j.garagem_id,j.decidido_em,j.decisor,'usuario'
 from frota_acesso.ajustes_estoque j where j.empresa=p_empresa and j.garagem_id=p_garagem_id and j.estado in ('aprovado','rejeitado')
 union all
 select 'transferencia:'||t.transferencia_id::text||':'||t.lado,'transferencia',t.lado,t.empresa,t.garagem_id,t.ocorrido_em,x.responsavel,'usuario'
 from frota_acesso.transferencias_eventos t join frota_acesso.transferencias x on x.id=t.transferencia_id and x.empresa=t.empresa
 where t.empresa=p_empresa and t.garagem_id=p_garagem_id
 and ((t.lado='saida' and x.origem=t.garagem_id) or (t.lado='entrada' and x.destino=t.garagem_id))
 union all
 select 'reformadora:'||c.id::text,'reformadora',c.acao,c.empresa,c.garagem_id,c.ocorrido_em,c.responsavel,'usuario'
 from frota_acesso.coletas_gravacoes c where c.empresa=p_empresa and c.garagem_id=p_garagem_id
 union all
 select 'sucata:'||s.id::text,'sucata',s.acao,s.empresa,s.garagem_id,s.ocorrido_em,s.responsavel,'usuario'
 from frota_acesso.sucatas_gravacoes s where s.empresa=p_empresa and s.garagem_id=p_garagem_id
 union all
 select 'financeiro:'||f.id::text,'financeiro',f.acao,f.empresa,f.garagem_id,f.ocorrido_em,f.responsavel,'usuario'
 from frota_acesso.financeiro_gravacoes f where f.empresa=p_empresa and f.garagem_id=p_garagem_id
 union all
 select 'estorno:'||r.id::text||':solicitacao','financeiro','estorno_solicitado',r.empresa,r.garagem_id,r.solicitado_em,r.solicitante,'usuario'
 from frota_acesso.estornos_financeiros r where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 union all
 select 'estorno:'||r.id::text||':decisao','financeiro','estorno_'||r.estado,r.empresa,r.garagem_id,r.decidido_em,r.decisor,'usuario'
 from frota_acesso.estornos_financeiros r where r.empresa=p_empresa and r.garagem_id=p_garagem_id and r.estado<>'pendente'
 union all
 select 'importacao:'||g.lote_id::text||':registro','importacao','registro',g.empresa,g.garagem_id,i.criado_em,g.autor,'usuario'
 from frota_acesso.importacoes_gravacoes g join public.frota_importacoes i on i.id=g.lote_id
 where g.empresa=p_empresa and g.garagem_id=p_garagem_id
 union all
 select 'importacao:'||g.lote_id::text||':reversao','importacao','reversao',g.empresa,g.garagem_id,g.revertido_em,g.revertido_por,'usuario'
 from frota_acesso.importacoes_gravacoes g where g.empresa=p_empresa and g.garagem_id=p_garagem_id and g.revertido_em is not null
 union all
 select 'acesso:'||a.id::text,'acesso',case when a.antes is null then 'atribuicao' when a.depois->>'ativo'='false' then 'revogacao' else 'alteracao' end,a.empresa,a.garagem_id,a.ocorrido_em,a.autor,'usuario'
 from frota_acesso.acessos_gravacoes a where a.empresa=p_empresa and a.garagem_id=p_garagem_id
 union all
 select 'provisionamento:'||p.id::text,'provisionamento',p.pedido->>'acao',p.empresa,p.garagem_id,p.ocorrido_em,null::uuid,'backend'
 from frota_acesso.provisionamento_gravacoes p where p.empresa=p_empresa and p.garagem_id=p_garagem_id
 )
 select z.k,z.m,z.a,z.emp,z.g,z.t,z.u,z.o from eventos z
 where (p_modulo is null or z.m=p_modulo)
 and (p_inicio is null or z.t>=p_inicio) and (p_fim is null or z.t<p_fim)
 order by z.t desc,z.k
 limit greatest(1,least(coalesce(p_limite,100),500)) offset greatest(0,coalesce(p_offset,0));
end $$;
