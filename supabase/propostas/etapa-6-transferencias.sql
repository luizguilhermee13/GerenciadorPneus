-- Ensaio exclusivamente em banco descartável. NÃO aplicar em produção.
-- Transferência individual, mesma empresa, operador ativo nos DOIS pares.
-- Catálogo de nomes legados explicitamente validado: a fixture não possui
-- garagens.nome. Nunca recebe nome de garagem livre do cliente.
create table frota_acesso.garagens_transferencia (
 empresa text not null, garagem_id integer not null,
 nome_legado text not null check(length(btrim(nome_legado)) between 1 and 255 and nome_legado=btrim(nome_legado)),
 primary key(empresa,garagem_id),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table frota_acesso.garagens_transferencia enable row level security;
revoke all on frota_acesso.garagens_transferencia from public,anon,authenticated,service_role;

-- Registro completo interno, não legível diretamente por clientes.
create table frota_acesso.transferencias (
 id uuid primary key, empresa text not null, origem integer not null, destino integer not null,
 pneu_uid text not null, fogo text not null, responsavel uuid not null,
 motivo text not null check(length(btrim(motivo)) between 1 and 500),
 ocorrido_em timestamptz not null default clock_timestamp(),
 antes jsonb not null, depois jsonb not null,
 check(origem<>destino),
 foreign key(empresa,origem) references frota_acesso.escopos(empresa,garagem_id),
 foreign key(empresa,destino) references frota_acesso.escopos(empresa,garagem_id),
 foreign key(pneu_uid,empresa) references public.pneus(uid,"Emp")
);
alter table frota_acesso.transferencias enable row level security;
revoke all on frota_acesso.transferencias from public,anon,authenticated,service_role;

-- Histórico projetado por lado. Sem motivo livre, outro ID de garagem ou
-- snapshots da contraparte. O UUID liga os lados só para quem pode ler ambos.
create table frota_acesso.transferencias_eventos (
 transferencia_id uuid not null references frota_acesso.transferencias(id),
 empresa text not null, garagem_id integer not null, lado text not null check(lado in ('saida','entrada')),
 pneu_uid text not null, fogo text not null, ocorrido_em timestamptz not null,
 primary key(transferencia_id,lado),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id),
 foreign key(pneu_uid,empresa) references public.pneus(uid,"Emp")
);
create index etapa6_transf_eventos_par on frota_acesso.transferencias_eventos(empresa,garagem_id,ocorrido_em desc,transferencia_id);
alter table frota_acesso.transferencias_eventos enable row level security;
revoke all on frota_acesso.transferencias_eventos from public,anon,authenticated,service_role;
grant select on frota_acesso.transferencias_eventos to authenticated;
create policy etapa6_transf_eventos_leitura on frota_acesso.transferencias_eventos for select to authenticated using(
 frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('consulta','operador','supervisor')
);

create function frota_acesso.transferir_pneu(p_id uuid,p_empresa text,p_origem integer,p_destino integer,p_fogo text,p_motivo text)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 pneu public.pneus%rowtype; novo public.pneus%rowtype;
 anterior frota_acesso.transferencias%rowtype;
 g integer; nome_origem text; nome_destino text; instante timestamptz;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_origem is null or p_destino is null or p_origem=p_destino
  or nullif(btrim(p_fogo),'') is null or nullif(btrim(p_motivo),'') is null or length(btrim(p_motivo))>500 then
  raise exception 'Informe origem, destino, pneu e motivo.' using errcode='22023'; end if;
 -- Ordem determinística para transferências opostas; locks exclusivos
 -- compatíveis com as conferências e ajustes já propostos.
 for g in select unnest(array[p_origem,p_destino]) order by 1 loop
  perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
   where e.empresa=p_empresa and e.garagem_id=g and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
   for update of e for share of v;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 end loop;
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,62));
 select * into anterior from frota_acesso.transferencias where id=p_id;
 if found then
  if anterior.responsavel=auth.uid() and anterior.empresa=p_empresa and anterior.origem=p_origem
    and anterior.destino=p_destino and anterior.fogo=p_fogo and anterior.motivo=btrim(p_motivo) then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;

 select nome_legado into nome_origem from frota_acesso.garagens_transferencia
 where empresa=p_empresa and garagem_id=p_origem for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 select nome_legado into nome_destino from frota_acesso.garagens_transferencia
 where empresa=p_empresa and garagem_id=p_destino for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 -- Nesta modalidade só o estoque padrão está habilitado nos dois lados.
 for g in select unnest(array[p_origem,p_destino]) order by 1 loop
  perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
   where m.empresa=p_empresa and m.garagem_id=g and l.nome='Estoque'
    and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
  if not found then raise exception 'Estoque não habilitado para transferência.' using errcode='42501'; end if;
 end loop;
 select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where m.empresa=p_empresa and m.garagem_id=p_origem and p."Nr Pneu"=p_fogo
 for update of p,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if upper(btrim(pneu.posicao)) is distinct from 'ESTOQUE' or pneu.localizacao is not null
  or pneu.garagem is distinct from nome_origem
  or upper(btrim(coalesce(pneu.status_pneu,''))) in ('SUCATA','PARA REFORMAR','PARA CONSERTO','NA REFORMADORA')
  or exists(select from public.pneu_montagens where pneu_uid=pneu.uid)
  or exists(select from public.pneu_sucatas where pneu_uid=pneu.uid)
  or exists(select from frota_acesso.ajustes_estoque where pneu_uid=pneu.uid and estado='pendente')
  or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
   and (i.pneu_uid=pneu.uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))) then
  raise exception 'Pneu indisponível para transferência.' using errcode='22023'; end if;
 update public.pneus set garagem=nome_destino where uid=pneu.uid returning * into novo;
 if not found or novo.garagem is distinct from nome_destino
  or (to_jsonb(novo)-'garagem') is distinct from (to_jsonb(pneu)-'garagem') then
  raise exception 'Cadastro alterado de modo inesperado.' using errcode='22023'; end if;
 update frota_acesso.pneus_escopo set garagem_id=p_destino
 where pneu_uid=pneu.uid and empresa=p_empresa and garagem_id=p_origem;
 if not found then raise exception 'Vínculo desatualizado.' using errcode='22023'; end if;
 instante:=clock_timestamp();
 insert into frota_acesso.transferencias(id,empresa,origem,destino,pneu_uid,fogo,responsavel,motivo,ocorrido_em,antes,depois)
 values(p_id,p_empresa,p_origem,p_destino,pneu.uid,pneu."Nr Pneu",auth.uid(),btrim(p_motivo),instante,
 jsonb_build_object('garagem',pneu.garagem,'posicao',pneu.posicao),
 jsonb_build_object('garagem',novo.garagem,'posicao',novo.posicao));
 insert into frota_acesso.transferencias_eventos(transferencia_id,empresa,garagem_id,lado,pneu_uid,fogo,ocorrido_em)
 values(p_id,p_empresa,p_origem,'saida',pneu.uid,pneu."Nr Pneu",instante),
       (p_id,p_empresa,p_destino,'entrada',pneu.uid,pneu."Nr Pneu",instante);
 -- Eventos operacionais, coletas e conferências anteriores ficam intactos.
 return p_id;
end $$;
revoke all on function frota_acesso.transferir_pneu(uuid,text,integer,integer,text,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.transferir_pneu(uuid,text,integer,integer,text,text) to authenticated;
create function public.transferir_pneu_escopo(p_id uuid,p_empresa text,p_origem integer,p_destino integer,p_fogo text,p_motivo text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.transferir_pneu(p_id,p_empresa,p_origem,p_destino,p_fogo,p_motivo)
$$;
create function public.listar_transferencias_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns setof frota_acesso.transferencias_eventos language sql stable security invoker set search_path='' as $$
 select t.* from frota_acesso.transferencias_eventos t where t.empresa=p_empresa and t.garagem_id=p_garagem_id
 order by t.ocorrido_em desc,t.transferencia_id,t.lado
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$$;
revoke all on function public.transferir_pneu_escopo(uuid,text,integer,integer,text,text),public.listar_transferencias_escopo(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.transferir_pneu_escopo(uuid,text,integer,integer,text,text),public.listar_transferencias_escopo(text,integer,integer,integer) to authenticated;
