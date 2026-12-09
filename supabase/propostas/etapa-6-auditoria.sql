-- Candidato para CI descartável. NÃO aplicar em produção.
-- Projeção central somente de metadados de auditoria; não expõe snapshots,
-- justificativas, valores, informações da contraparte ou conteúdo de arquivos.
create index etapa6_audit_acessos on frota_acesso.acessos_gravacoes(empresa,garagem_id,ocorrido_em desc,id);
create index etapa6_audit_provisionamento on frota_acesso.provisionamento_gravacoes(empresa,garagem_id,ocorrido_em desc,id);
create index etapa6_audit_coletas on frota_acesso.coletas_gravacoes(empresa,garagem_id,ocorrido_em desc,id);
create index etapa6_audit_sucatas on frota_acesso.sucatas_gravacoes(empresa,garagem_id,ocorrido_em desc,id);
create index etapa6_audit_financeiro on frota_acesso.financeiro_gravacoes(empresa,garagem_id,ocorrido_em desc,id);
create index etapa6_audit_importacoes on frota_acesso.importacoes_gravacoes(empresa,garagem_id,lote_id);
create index etapa6_audit_ajustes on frota_acesso.ajustes_estoque(empresa,garagem_id,solicitado_em desc,id);

create function frota_acesso.consultar_auditoria(p_empresa text,p_garagem_id integer,p_modulo text,p_inicio timestamptz,p_fim timestamptz,p_limite integer,p_offset integer)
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
revoke all on function frota_acesso.consultar_auditoria(text,integer,text,timestamptz,timestamptz,integer,integer) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.consultar_auditoria(text,integer,text,timestamptz,timestamptz,integer,integer) to authenticated;
create function public.consultar_auditoria_frota_escopo(p_empresa text,p_garagem_id integer,p_modulo text default null,p_inicio timestamptz default null,p_fim timestamptz default null,p_limite integer default 100,p_offset integer default 0)
returns table(chave text,modulo text,acao text,empresa text,garagem_id integer,ocorrido_em timestamptz,responsavel uuid,origem_responsavel text)
language sql stable security invoker set search_path='' as $$
 select * from frota_acesso.consultar_auditoria(p_empresa,p_garagem_id,p_modulo,p_inicio,p_fim,p_limite,p_offset)
$$;
revoke all on function public.consultar_auditoria_frota_escopo(text,integer,text,timestamptz,timestamptz,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.consultar_auditoria_frota_escopo(text,integer,text,timestamptz,timestamptz,integer,integer) to authenticated;
