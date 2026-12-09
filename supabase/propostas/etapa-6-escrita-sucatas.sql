-- Candidato para banco descartável. NÃO aplicar em produção.
create table frota_acesso.sucatas_gravacoes (
 id uuid primary key, sucata_id uuid not null references public.pneu_sucatas(id),
 empresa text not null, garagem_id integer not null,
 acao text not null check(acao in ('analise','aprovar','baixar')),
 responsavel uuid not null, ocorrido_em timestamptz not null default clock_timestamp(),
 pedido jsonb not null, pneu_antes jsonb not null, pneu_depois jsonb not null,
 ficha_depois jsonb not null,
 unique(sucata_id,acao),
 foreign key(empresa,garagem_id) references frota_acesso.escopos(empresa,garagem_id)
);
alter table frota_acesso.sucatas_gravacoes enable row level security;
revoke all on frota_acesso.sucatas_gravacoes from public,anon,authenticated,service_role;

-- No candidato integrado, qualquer ficha aberta impede nova montagem/coleta.
-- A função continua exclusivamente de trigger, sem execução por clientes.
create or replace function public.bloquear_reuso_sucata() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.pneu_uid is not null then
  perform 1 from public.pneus where uid=new.pneu_uid for update;
  if exists(select from public.pneu_sucatas where pneu_uid=new.pneu_uid) then
   raise exception 'Pneu em processo de sucateamento ou baixado.' using errcode='22023';
  end if;
 end if;
 return new;
end $$;
revoke all on function public.bloquear_reuso_sucata() from public,anon,authenticated,service_role;

create function frota_acesso.registrar_sucata_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_fogo text,p_acao text,p_motivo text,p_observacao text)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 pneu public.pneus%rowtype; novo public.pneus%rowtype;
 ficha public.pneu_sucatas%rowtype; motivo public.pneu_motivos_sucata%rowtype;
 anterior frota_acesso.sucatas_gravacoes%rowtype;
 base frota_acesso.sucatas_gravacoes%rowtype;
 v_perfil_exigido text; nome_garagem text; pedido_json jsonb; id_ficha uuid;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_acao is null or p_acao not in ('analise','aprovar','baixar') then raise exception 'Ação inválida.' using errcode='22023'; end if;
 v_perfil_exigido:=case when p_acao='aprovar' then 'supervisor' else 'operador' end;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil=v_perfil_exigido
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or nullif(btrim(p_fogo),'') is null or length(p_fogo)>100
  or nullif(btrim(p_observacao),'') is null or length(btrim(p_observacao))>500
  or (p_acao='aprovar' and (nullif(btrim(p_motivo),'') is null or length(p_motivo)>30))
  or (p_acao<>'aprovar' and p_motivo is not null) then
  raise exception 'Informe os dados da ação.' using errcode='22023'; end if;
 pedido_json:=jsonb_build_object('fogo',p_fogo,'motivo',p_motivo,'observacao',btrim(p_observacao));
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,64));
 select * into anterior from frota_acesso.sucatas_gravacoes where id=p_id;
 if found then
  if anterior.empresa=p_empresa and anterior.garagem_id=p_garagem_id and anterior.acao=p_acao
   and anterior.responsavel=auth.uid() and anterior.pedido=pedido_json then return anterior.sucata_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;

 select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p."Nr Pneu"=p_fogo for update of p for share of m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 -- Confirmar identidade e autorização da ficha ANTES de checar configuração.
 select * into ficha from public.pneu_sucatas where pneu_uid=pneu.uid for update;
 if p_acao<>'analise' then
  if ficha.id is null or not exists(select from frota_acesso.sucatas_escopo m
    where m.sucata_id=ficha.id and m.empresa=p_empresa and m.garagem_id=p_garagem_id) then
   raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 end if;
 select nome_legado into nome_garagem from frota_acesso.garagens_transferencia where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and l.nome='Estoque'
 and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
 if not found then raise exception 'Estoque não confirmado.' using errcode='42501'; end if;
 if upper(btrim(pneu.posicao)) is distinct from 'ESTOQUE' or pneu.localizacao is not null
  or pneu.garagem is distinct from nome_garagem
  or upper(btrim(coalesce(pneu.status_pneu,''))) in ('SUCATA','NA REFORMADORA')
  or exists(select from public.pneu_montagens where pneu_uid=pneu.uid)
  or exists(select from frota_acesso.ajustes_estoque where pneu_uid=pneu.uid and estado='pendente')
  or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
   and (i.pneu_uid=pneu.uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))) then
  raise exception 'Pneu indisponível para sucateamento.' using errcode='22023'; end if;
 if p_acao='analise' then
  if ficha.id is not null then raise exception 'Já existe ficha de sucata.' using errcode='22023'; end if;
  -- Não incluir totais de reformas históricos de outros pares.
  insert into public.pneu_sucatas(pneu_uid,empresa,fogo,estado,dados,observacao,criado_por)
  values(pneu.uid,p_empresa,pneu."Nr Pneu",'analise',
   jsonb_build_object('vida',pneu.vida,'marca',pneu.marca,'medida',pneu.medida,'dot',pneu.dot,'km',pneu.km_rodada,'garagem',nome_garagem),
   btrim(p_observacao),auth.uid()) returning id into id_ficha;
  insert into frota_acesso.sucatas_escopo values(id_ficha,p_empresa,p_garagem_id);
 else
  id_ficha:=ficha.id;
  -- Fichas legadas não entram na transição sem reconciliação.
  select * into base from frota_acesso.sucatas_gravacoes a where a.sucata_id=ficha.id
   and a.empresa=p_empresa and a.garagem_id=p_garagem_id
   and a.acao=case when p_acao='aprovar' then 'analise' else 'aprovar' end;
  if not found or base.pneu_depois is distinct from to_jsonb(pneu) or base.ficha_depois is distinct from to_jsonb(ficha) then
   raise exception 'Ficha ou cadastro desatualizado.' using errcode='22023'; end if;
  if p_acao='aprovar' then
   if ficha.criado_por=auth.uid() then raise exception 'Autoaprovação proibida.' using errcode='42501'; end if;
   if ficha.estado<>'analise' then raise exception 'Transição inválida.' using errcode='22023'; end if;
   select m.* into motivo from public.pneu_motivos_sucata m join frota_acesso.motivos_sucata_escopo e on e.codigo=m.codigo
   where e.empresa=p_empresa and e.garagem_id=p_garagem_id and m.codigo=p_motivo for share of m,e;
   if not found then raise exception 'Motivo não autorizado.' using errcode='42501'; end if;
   update public.pneu_sucatas set estado='baixa_pendente',motivo_codigo=motivo.codigo,
    dados=dados||jsonb_build_object('motivo',motivo.descricao,'regiao',motivo.regiao,'motivo_sistema',motivo.motivo_sistema),
    aprovado_em=clock_timestamp(),aprovado_por=auth.uid() where id=id_ficha;
  else
   if ficha.aprovado_por=auth.uid() then raise exception 'Aprovador não pode executar a baixa.' using errcode='42501'; end if;
   if ficha.estado<>'baixa_pendente' or ficha.aprovado_por is null or ficha.aprovado_por=ficha.criado_por then
    raise exception 'Transição inválida.' using errcode='22023'; end if;
   select m.* into motivo from public.pneu_motivos_sucata m join frota_acesso.motivos_sucata_escopo e on e.codigo=m.codigo
   where e.empresa=p_empresa and e.garagem_id=p_garagem_id and m.codigo=ficha.motivo_codigo for share of m,e;
   if not found or ficha.dados->>'motivo' is distinct from motivo.descricao
    or ficha.dados->>'regiao' is distinct from motivo.regiao or ficha.dados->>'motivo_sistema' is distinct from motivo.motivo_sistema then
    raise exception 'Motivo de sucata desatualizado.' using errcode='22023'; end if;
   update public.pneus set status_pneu='SUCATA' where uid=pneu.uid returning * into novo;
   if not found or novo.status_pneu is distinct from 'SUCATA'
    or (to_jsonb(novo)-'status_pneu') is distinct from (to_jsonb(pneu)-'status_pneu') then
    raise exception 'Cadastro alterado de modo inesperado.' using errcode='22023'; end if;
   update public.pneu_sucatas set estado='baixado',baixado_em=clock_timestamp(),baixado_por=auth.uid() where id=id_ficha;
  end if;
 end if;
 select * into ficha from public.pneu_sucatas where id=id_ficha;
 select * into novo from public.pneus where uid=pneu.uid;
 insert into frota_acesso.sucatas_gravacoes(id,sucata_id,empresa,garagem_id,acao,responsavel,pedido,pneu_antes,pneu_depois,ficha_depois)
 values(p_id,id_ficha,p_empresa,p_garagem_id,p_acao,auth.uid(),pedido_json,to_jsonb(pneu),to_jsonb(novo),to_jsonb(ficha));
 return id_ficha;
end $$;
revoke all on function frota_acesso.registrar_sucata_escopo(uuid,text,integer,text,text,text,text) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.registrar_sucata_escopo(uuid,text,integer,text,text,text,text) to authenticated;
create function public.registrar_sucata_pneu_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_fogo text,p_acao text,p_motivo text,p_observacao text)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.registrar_sucata_escopo(p_id,p_empresa,p_garagem_id,p_fogo,p_acao,p_motivo,p_observacao)
$$;
revoke all on function public.registrar_sucata_pneu_escopo(uuid,text,integer,text,text,text,text) from public,anon,authenticated,service_role;
grant execute on function public.registrar_sucata_pneu_escopo(uuid,text,integer,text,text,text,text) to authenticated;
