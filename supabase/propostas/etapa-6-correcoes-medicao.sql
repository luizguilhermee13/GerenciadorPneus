-- Candidato de homologação, NÃO aplicar em produção.
-- Revisão monotônica por pneu; nenhum cliente pode gravá-la.
create table frota_acesso.revisoes_medicao (
 pneu_uid text primary key references public.pneus(uid) on delete cascade,
 revisao bigint not null check(revisao>0)
);
create table frota_acesso.medicoes_revisao (
 evento_id uuid primary key references public.pneu_eventos(id),
 revisao bigint not null
);
alter table frota_acesso.revisoes_medicao enable row level security;
alter table frota_acesso.medicoes_revisao enable row level security;
revoke all on frota_acesso.revisoes_medicao,frota_acesso.medicoes_revisao from public,anon,authenticated,service_role;
create function frota_acesso.marcar_revisao_medicao() returns trigger
language plpgsql security definer set search_path='' as $$
declare v_uid text; v_rev bigint;
begin
 -- Cada tabela tem um tipo de NEW distinto. Evitar resolver campos
 -- inexistentes na mesma expressão SQL, mesmo em ramos de CASE.
 if tg_table_name='pneus' then
  v_uid:=new.uid;
 elsif tg_table_name='pneu_eventos' then
  v_uid:=new.pneu_uid;
 else
  raise exception 'Tabela não suportada pela revisão de medição.' using errcode='22023';
 end if;
 insert into frota_acesso.revisoes_medicao as r(pneu_uid,revisao) values(v_uid,1)
 on conflict(pneu_uid) do update set revisao=r.revisao+1 returning revisao into v_rev;
 if tg_table_name='pneu_eventos' then
  if new.tipo in ('sulco','calibragem') then
   insert into frota_acesso.medicoes_revisao values(new.id,v_rev);
  end if;
 end if;
 return new;
end $$;
revoke all on function frota_acesso.marcar_revisao_medicao() from public,anon,authenticated,service_role;
create trigger etapa6_revisao_pneu after update on public.pneus for each row execute function frota_acesso.marcar_revisao_medicao();
create trigger etapa6_revisao_evento after insert on public.pneu_eventos for each row execute function frota_acesso.marcar_revisao_medicao();

create table frota_acesso.correcoes_medicao (
 id uuid primary key, evento_id uuid not null references public.pneu_eventos(id),
 empresa text not null, garagem_id integer not null,
 tipo text not null check(tipo in ('sulco','calibragem')),
 original jsonb not null, proposto jsonb not null, revisao bigint not null,
 motivo text not null, solicitante uuid not null, solicitado_em timestamptz not null default clock_timestamp(),
 estado text not null default 'pendente' check(estado in ('pendente','aprovado','rejeitado')),
 decisor uuid, decidido_em timestamptz, justificativa text,
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id),
 check((estado='pendente' and decisor is null and decidido_em is null and justificativa is null)
 or (estado<>'pendente' and decisor is not null and decisor<>solicitante and decidido_em is not null and justificativa is not null))
);
create unique index etapa6_correcao_unica on frota_acesso.correcoes_medicao(evento_id) where estado in ('pendente','aprovado');
create index etapa6_correcao_par on frota_acesso.correcoes_medicao(empresa,garagem_id,solicitado_em desc,id);
alter table frota_acesso.correcoes_medicao enable row level security;
revoke all on frota_acesso.correcoes_medicao from public,anon,authenticated,service_role;
grant select on frota_acesso.correcoes_medicao to authenticated;
create policy etapa6_correcao_leitura on frota_acesso.correcoes_medicao for select to authenticated using(
 frota_acesso.perfil_no_escopo(empresa,garagem_id)='supervisor'
 or (frota_acesso.perfil_no_escopo(empresa,garagem_id)='operador' and solicitante=auth.uid())
 or (estado='aprovado' and frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador'))
);

-- Validação compartilhada: somente medição mais recente criada após esta
-- proposta, montagem e escopo ainda iguais, sem alterações posteriores.
create function frota_acesso.validar_correcao(p_empresa text,p_garagem_id integer,p_evento uuid)
returns bigint language plpgsql security invoker set search_path='' as $$
declare e public.pneu_eventos%rowtype; p public.pneus%rowtype; v_rev bigint;
begin
 select x.* into e from public.pneu_eventos x join frota_acesso.eventos_escopo m on m.evento_id=x.id and m.empresa=x.empresa
 where x.id=p_evento and m.empresa=p_empresa and m.garagem_id=p_garagem_id and x.tipo in ('sulco','calibragem');
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select x.* into p from public.pneus x join frota_acesso.pneus_escopo m on m.pneu_uid=x.uid and m.empresa=x."Emp"
 join public.pneu_montagens mt on mt.pneu_uid=x.uid join frota_acesso.carros_escopo cm on cm.carro_id=mt.carro_id
 where x.uid=e.pneu_uid and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 and cm.empresa=p_empresa and cm.garagem_id=p_garagem_id and mt.carro_id=e.carro_id and mt.posicao=e.posicao
 for update of x for share of m,mt,cm;
 if not found then raise exception 'Montagem indisponível.' using errcode='22023'; end if;
 select r.revisao into v_rev from frota_acesso.revisoes_medicao r join frota_acesso.medicoes_revisao m on m.revisao=r.revisao
 where r.pneu_uid=p.uid and m.evento_id=e.id;
 if not found or (e.tipo='sulco' and p.sulco_atual is distinct from (e.dados->>'mm')::numeric)
 or upper(btrim(coalesce(p.status_pneu,''))) in ('SUCATA','NA REFORMADORA')
 then raise exception 'Medição desatualizada; realize nova medição.' using errcode='22023'; end if;
 return v_rev;
end $$;
revoke all on function frota_acesso.validar_correcao(text,integer,uuid) from public,anon,authenticated,service_role;

create function frota_acesso.solicitar_correcao(p_id uuid,p_empresa text,p_garagem_id integer,p_evento uuid,p_dados jsonb,p_motivo text)
returns uuid language plpgsql security definer set search_path='' as $$
declare e public.pneu_eventos%rowtype; r frota_acesso.correcoes_medicao%rowtype; v_rev bigint; v_original jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos s join frota_acesso.vinculos v using(empresa,garagem_id)
 where s.empresa=p_empresa and s.garagem_id=p_garagem_id and s.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of s for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_evento is null or jsonb_typeof(p_dados) is distinct from 'object'
 or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500
 then raise exception 'Dados inválidos.' using errcode='22023'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,69));
 select * into r from frota_acesso.correcoes_medicao where id=p_id;
 if found then
  if r.empresa=p_empresa and r.garagem_id=p_garagem_id and r.solicitante=auth.uid() and r.evento_id=p_evento and r.proposto=p_dados and r.motivo=btrim(p_motivo)
  then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 v_rev:=frota_acesso.validar_correcao(p_empresa,p_garagem_id,p_evento);
 select * into e from public.pneu_eventos where id=p_evento;
 if e.tipo='sulco' then
  if (p_dados-'mm')<>'{}'::jsonb or jsonb_typeof(p_dados->'mm') is distinct from 'number'
  or (p_dados->>'mm') !~ '^[0-9]{1,3}(\.[0-9]{1,3})?$'
  then raise exception 'Sulco inválido.' using errcode='22023'; end if;
  v_original:=jsonb_build_object('mm',e.dados->'mm');
 else
  if (p_dados-'antes'-'depois')<>'{}'::jsonb or jsonb_typeof(p_dados->'antes') is distinct from 'number'
  or jsonb_typeof(p_dados->'depois') is distinct from 'number'
  or (p_dados->>'antes') !~ '^[0-9]{1,4}(\.[0-9]{1,3})?$'
  or (p_dados->>'depois') !~ '^[0-9]{1,4}(\.[0-9]{1,3})?$'
  or (p_dados->>'depois')::numeric<=0 then raise exception 'Pressão inválida.' using errcode='22023'; end if;
  v_original:=jsonb_build_object('antes',e.dados->'antes','depois',e.dados->'depois');
 end if;
 if v_original=p_dados then raise exception 'Nenhuma alteração.' using errcode='22023'; end if;
 insert into frota_acesso.correcoes_medicao(id,evento_id,empresa,garagem_id,tipo,original,proposto,revisao,motivo,solicitante)
 values(p_id,p_evento,p_empresa,p_garagem_id,e.tipo,v_original,p_dados,v_rev,btrim(p_motivo),auth.uid());
 return p_id;
end $$;
create function frota_acesso.decidir_correcao(p_id uuid,p_empresa text,p_garagem_id integer,p_aprovar boolean,p_justificativa text)
returns uuid language plpgsql security definer set search_path='' as $$
declare r frota_acesso.correcoes_medicao%rowtype; e public.pneu_eventos%rowtype; v_rev bigint; v_estado text;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos s join frota_acesso.vinculos v using(empresa,garagem_id)
 where s.empresa=p_empresa and s.garagem_id=p_garagem_id and s.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='supervisor'
 for update of s for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select * into r from frota_acesso.correcoes_medicao where id=p_id and empresa=p_empresa and garagem_id=p_garagem_id for update;
 if not found or r.solicitante=auth.uid() then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_aprovar is null or nullif(btrim(p_justificativa),'') is null or length(btrim(p_justificativa))>500
 then raise exception 'Justificativa obrigatória.' using errcode='22023'; end if;
 v_estado:=case when p_aprovar then 'aprovado' else 'rejeitado' end;
 if r.estado<>'pendente' then
  if r.estado=v_estado and r.decisor=auth.uid() and r.justificativa=btrim(p_justificativa) then return p_id; end if;
  raise exception 'Solicitação encerrada.' using errcode='22023'; end if;
 if p_aprovar then
  v_rev:=frota_acesso.validar_correcao(p_empresa,p_garagem_id,r.evento_id);
  if v_rev<>r.revisao then raise exception 'Medição desatualizada.' using errcode='22023'; end if;
  select * into e from public.pneu_eventos where id=r.evento_id;
  if r.tipo='sulco' then
   update public.pneus set sulco_atual=(r.proposto->>'mm')::numeric where uid=e.pneu_uid;
  end if;
 end if;
 update frota_acesso.correcoes_medicao set estado=v_estado,decisor=auth.uid(),decidido_em=clock_timestamp(),justificativa=btrim(p_justificativa) where id=p_id;
 return p_id;
end $$;
revoke all on function frota_acesso.solicitar_correcao(uuid,text,integer,uuid,jsonb,text),frota_acesso.decidir_correcao(uuid,text,integer,boolean,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.solicitar_correcao(uuid,text,integer,uuid,jsonb,text),frota_acesso.decidir_correcao(uuid,text,integer,boolean,text) to authenticated;
create function public.solicitar_correcao_medicao_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_evento uuid,p_dados jsonb,p_motivo text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.solicitar_correcao(p_id,p_empresa,p_garagem_id,p_evento,p_dados,p_motivo)
$$;
create function public.decidir_correcao_medicao_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_aprovar boolean,p_justificativa text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.decidir_correcao(p_id,p_empresa,p_garagem_id,p_aprovar,p_justificativa)
$$;
-- Projeção operacional: evento original + valores efetivos, sem edição histórica.
create function public.medicoes_corrigidas_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(evento_id uuid,tipo text,ocorrido_em timestamptz,dados_originais jsonb,dados_efetivos jsonb,correcao_id uuid)
language sql stable security invoker set search_path='' as $$
 select e.id,e.tipo,e.ocorrido_em,e.dados,e.dados||coalesce(r.proposto,'{}'::jsonb),r.id
 from public.pneu_eventos e join frota_acesso.eventos_escopo m on m.evento_id=e.id and m.empresa=e.empresa
 left join frota_acesso.correcoes_medicao r on r.evento_id=e.id and r.estado='aprovado' and r.empresa=m.empresa and r.garagem_id=m.garagem_id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and e.tipo in ('sulco','calibragem')
 order by e.ocorrido_em desc,e.id limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$$;
revoke all on function public.solicitar_correcao_medicao_escopo(uuid,text,integer,uuid,jsonb,text),public.decidir_correcao_medicao_escopo(uuid,text,integer,boolean,text),public.medicoes_corrigidas_escopo(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.solicitar_correcao_medicao_escopo(uuid,text,integer,uuid,jsonb,text),public.decidir_correcao_medicao_escopo(uuid,text,integer,boolean,text),public.medicoes_corrigidas_escopo(text,integer,integer,integer) to authenticated;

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
