-- Candidato de homologação exclusivo para CI descartável. NÃO aplicar em produção.
-- Histórico preservado, uma única ficha não encerrada (incluindo baixado).
alter table public.pneu_sucatas drop constraint pneu_sucatas_estado_check;
alter table public.pneu_sucatas add constraint etapa6_sucata_estado check(estado in ('analise','baixa_pendente','baixado','rejeitado','cancelado'));
alter table public.pneu_sucatas drop constraint pneu_sucatas_pneu_uid_key;
create unique index etapa6_sucata_ativa on public.pneu_sucatas(pneu_uid) where estado not in ('rejeitado','cancelado');
alter table frota_acesso.sucatas_gravacoes drop constraint sucatas_gravacoes_acao_check;
alter table frota_acesso.sucatas_gravacoes add constraint etapa6_sucata_acao check(acao in ('analise','aprovar','baixar','rejeitar','cancelar'));
-- Desativa assinatura antiga, que não distingue uma ficha antiga de uma nova.
revoke all on function public.registrar_sucata_pneu_escopo(uuid,text,integer,text,text,text,text),frota_acesso.registrar_sucata_escopo(uuid,text,integer,text,text,text,text) from public,anon,authenticated,service_role;
create or replace function public.bloquear_reuso_sucata() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 if new.pneu_uid is not null then
  perform 1 from public.pneus where uid=new.pneu_uid for update;
  if exists(select from public.pneu_sucatas where pneu_uid=new.pneu_uid and estado not in ('rejeitado','cancelado')) then
   raise exception 'Pneu em processo de sucateamento ou baixado.' using errcode='22023';
  end if;
 end if;
 return new;
end $$;

create or replace function frota_acesso.contexto_ajuste(p_empresa text,p_garagem_id integer,p_conferencia uuid,p_uid text,p_origem text,p_destino text)
returns jsonb language plpgsql security invoker set search_path='' as $$
declare
 pneu public.pneus%rowtype; cf public.estoque_conferencias%rowtype;
 a public.estoque_localizacoes%rowtype; b public.estoque_localizacoes%rowtype;
 saldo jsonb; esperado jsonb; diferenca bigint;
begin
 select c.* into cf from public.estoque_conferencias c join frota_acesso.conferencias_escopo m on m.conferencia_id=c.id
 where c.id=p_conferencia and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of c,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where p.uid=p_uid and m.empresa=p_empresa and m.garagem_id=p_garagem_id for update of p for share of m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_origem is null or p_destino is null or p_origem=p_destino
  or upper(btrim(pneu.medida)) is distinct from upper(btrim(cf.medida))
  or exists(select from public.pneu_montagens where pneu_uid=p_uid)
  or exists(select from public.pneu_sucatas where pneu_uid=p_uid and estado not in ('rejeitado','cancelado'))
  or upper(btrim(coalesce(pneu.status_pneu,'')))='SUCATA'
  or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
    and (i.pneu_uid=p_uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))) then
  raise exception 'Pneu indisponível para ajuste.' using errcode='22023'; end if;
 select l.* into a from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where l.nome=p_origem and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of l,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select l.* into b from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where l.nome=p_destino and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of l,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if (a.campo='posicao' and upper(btrim(a.valor))<>'ESTOQUE')
  or (b.campo='posicao' and upper(btrim(b.valor))<>'ESTOQUE')
  or (a.campo=b.campo and upper(btrim(a.valor))=upper(btrim(b.valor)))
  or (a.campo='posicao' and (upper(btrim(pneu.posicao)) is distinct from upper(btrim(a.valor)) or pneu.localizacao is not null))
  or (a.campo='localizacao' and (upper(btrim(pneu.localizacao)) is distinct from upper(btrim(a.valor)) or pneu.posicao is not null)) then
  raise exception 'Localização original incompatível.' using errcode='22023'; end if;
 select jsonb_agg(jsonb_build_object('categoria',x.categoria,'sistema',x.sistema) order by x.categoria),
  sum(x.fisico::bigint-x.sistema::bigint)
 into esperado,diferenca from jsonb_to_recordset(cf.linhas) x(categoria text,sistema integer,fisico integer);
 if not coalesce((cf.localizacao=p_destino and diferenca>0) or (cf.localizacao=p_origem and diferenca<0),false) then
  raise exception 'A conferência não sustenta este ajuste.' using errcode='22023'; end if;
 select jsonb_agg(to_jsonb(e) order by e.categoria) into saldo
 from public.estimar_estoque_escopo(p_empresa,p_garagem_id,cf.localizacao,cf.medida) e;
 if saldo is null or saldo is distinct from esperado then raise exception 'Saldo alterado. Realize nova conferência.' using errcode='22023'; end if;
 return jsonb_build_object('antes',jsonb_build_object('posicao',pneu.posicao,'localizacao',pneu.localizacao,
 'medida',pneu.medida,'vida',pneu.vida,'status_pneu',pneu.status_pneu,'garagem',pneu.garagem),
 'configuracao',jsonb_build_object('origem',to_jsonb(a),'destino',to_jsonb(b)));
end $$;

create or replace function frota_acesso.transferir_pneu(p_id uuid,p_empresa text,p_origem integer,p_destino integer,p_fogo text,p_motivo text)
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
  or exists(select from public.pneu_sucatas where pneu_uid=pneu.uid and estado not in ('rejeitado','cancelado'))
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

create or replace function frota_acesso.enviar_coleta(p_id uuid,p_empresa text,p_garagem_id integer,p_reformadora integer,p_nota text,p_data date,p_linhas jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 linha record; x jsonb; pneu public.pneus%rowtype; novo public.pneus%rowtype;
 antigo frota_acesso.coletas_gravacoes%rowtype; pedido_json jsonb; linhas_json jsonb;
 nome_garagem text; item uuid; trilha jsonb:='[]'::jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_data is null or p_data>(now() at time zone 'America/Sao_Paulo')::date
  or nullif(btrim(p_nota),'') is null or length(btrim(p_nota))>100
  or jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Informe a coleta.' using errcode='22023'; end if;
 if jsonb_array_length(p_linhas) not between 1 and 500 then raise exception 'Quantidade de itens inválida.' using errcode='22023'; end if;
 for x in select value from jsonb_array_elements(p_linhas) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Item inválido.' using errcode='22023'; end if;
  if jsonb_typeof(x->'fogo') is distinct from 'string' or nullif(btrim(x->>'fogo'),'') is null
   or x->>'fogo'<>btrim(x->>'fogo') or length(x->>'fogo')>100
   or jsonb_typeof(x->'motivo') is distinct from 'string' or x->>'motivo' not in ('REFORMA','CONSERTO')
   or (x-'fogo'-'motivo')<>'{}'::jsonb then raise exception 'Item inválido.' using errcode='22023'; end if;
 end loop;
 if (select count(distinct l->>'fogo') from jsonb_array_elements(p_linhas) l)<>jsonb_array_length(p_linhas)
 then raise exception 'Pneu repetido.' using errcode='22023'; end if;
 select jsonb_agg(value order by value->>'fogo') into linhas_json from jsonb_array_elements(p_linhas);
 pedido_json:=jsonb_build_object('nota',btrim(p_nota),'data',p_data,'reformadora',p_reformadora,'linhas',linhas_json);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,63));
 select * into antigo from frota_acesso.coletas_gravacoes where id=p_id;
 if found then
  if antigo.responsavel=auth.uid() and antigo.empresa=p_empresa and antigo.garagem_id=p_garagem_id
   and antigo.acao='envio' and antigo.coleta_id=p_id and antigo.pedido=pedido_json then return p_id; end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 if exists(select from public.coletas where id=p_id) then raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 perform 1 from frota_acesso.reformadoras_escopo m join public.empresas_reformadoras r on r.id=m.reformadora_id
 where m.reformadora_id=p_reformadora and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of m,r;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 select nome_legado into nome_garagem from frota_acesso.garagens_transferencia
 where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and l.nome='Estoque'
 and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
 if not found then raise exception 'Estoque não confirmado.' using errcode='42501'; end if;
 insert into public.coletas(id,numero_nota,data_envio,id_garagem,id_reformadora,status)
 values(p_id,btrim(p_nota),p_data,p_garagem_id,p_reformadora,'ABERTA');
 insert into frota_acesso.coletas_escopo values(p_id,p_empresa,p_garagem_id);
 for linha in select * from jsonb_to_recordset(linhas_json) l(fogo text,motivo text) order by fogo loop
  select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
  where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p."Nr Pneu"=linha.fogo
  for update of p for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if upper(btrim(pneu.posicao)) is distinct from 'ESTOQUE' or pneu.localizacao is not null or pneu.garagem is distinct from nome_garagem
   or upper(btrim(coalesce(pneu.status_pneu,''))) in ('SUCATA','NA REFORMADORA')
   or exists(select from public.pneu_montagens where pneu_uid=pneu.uid)
   or exists(select from public.pneu_sucatas where pneu_uid=pneu.uid and estado not in ('rejeitado','cancelado'))
   or exists(select from frota_acesso.ajustes_estoque where pneu_uid=pneu.uid and estado='pendente')
   or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
    and (i.pneu_uid=pneu.uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa)))) then
   raise exception 'Pneu indisponível para coleta.' using errcode='22023'; end if;
  insert into public.itens_coleta(id_coleta,pneu_uid,empresa_pneu,numero_fogo,medida,marca,modelo,desenho,dot,vida,motivo_saida,status_item)
  values(p_id,pneu.uid,p_empresa,pneu."Nr Pneu",pneu.medida,pneu.marca,pneu.desenho,pneu.desenho,pneu.dot,pneu.vida,linha.motivo,'NA REFORMADORA')
  returning id into item;
  update public.pneus set posicao=null,localizacao=null,status_pneu='NA REFORMADORA' where uid=pneu.uid returning * into novo;
  if not found or novo.posicao is not null or novo.localizacao is not null or novo.status_pneu is distinct from 'NA REFORMADORA'
   or (to_jsonb(novo)-'posicao'-'localizacao'-'status_pneu') is distinct from (to_jsonb(pneu)-'posicao'-'localizacao'-'status_pneu')
  then raise exception 'Cadastro alterado de modo inesperado.' using errcode='22023'; end if;
  trilha:=trilha||jsonb_build_array(jsonb_build_object('item',item,'uid',pneu.uid,'antes',to_jsonb(pneu),'depois',to_jsonb(novo)));
 end loop;
 insert into frota_acesso.coletas_gravacoes(id,coleta_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,p_id,p_empresa,p_garagem_id,'envio',auth.uid(),pedido_json,trilha);
 return p_id;
end $$;

create or replace function frota_acesso.retornar_coleta(p_id uuid,p_empresa text,p_garagem_id integer,p_coleta uuid,p_data date,p_linhas jsonb)
returns integer language plpgsql security definer set search_path='' as $$
declare
 x jsonb; linha record; c public.coletas%rowtype; i public.itens_coleta%rowtype;
 pneu public.pneus%rowtype; novo public.pneus%rowtype; antigo frota_acesso.coletas_gravacoes%rowtype;
 pedido_json jsonb; linhas_json jsonb; nome_garagem text; trilha jsonb:='[]'::jsonb;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or p_coleta is null or p_data is null or p_data>(now() at time zone 'America/Sao_Paulo')::date
  or jsonb_typeof(p_linhas) is distinct from 'array' then raise exception 'Informe o retorno.' using errcode='22023'; end if;
 if jsonb_array_length(p_linhas) not between 1 and 500 then raise exception 'Quantidade de itens inválida.' using errcode='22023'; end if;
 for x in select value from jsonb_array_elements(p_linhas) loop
  if jsonb_typeof(x) is distinct from 'object' then raise exception 'Item inválido.' using errcode='22023'; end if;
  if jsonb_typeof(x->'id') is distinct from 'string' or x->>'id' !~ '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$'
   or jsonb_typeof(x->'sulco') is distinct from 'number' or (x->>'sulco') !~ '^[0-9]{1,3}(\.[0-9]{1,3})?$'
   or (x-'id'-'sulco')<>'{}'::jsonb then raise exception 'Item ou sulco inválido.' using errcode='22023'; end if;
 end loop;
 if (select count(distinct l->>'id') from jsonb_array_elements(p_linhas) l)<>jsonb_array_length(p_linhas)
 then raise exception 'Item repetido.' using errcode='22023'; end if;
 select jsonb_agg(value order by value->>'id') into linhas_json from jsonb_array_elements(p_linhas);
 pedido_json:=jsonb_build_object('data',p_data,'linhas',linhas_json);
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,63));
 select * into antigo from frota_acesso.coletas_gravacoes where id=p_id;
 if found then
  if antigo.responsavel=auth.uid() and antigo.empresa=p_empresa and antigo.garagem_id=p_garagem_id
   and antigo.acao='retorno' and antigo.coleta_id=p_coleta and antigo.pedido=pedido_json then return jsonb_array_length(antigo.resultado); end if;
  raise exception 'Identificador indisponível.' using errcode='42501'; end if;
 -- Só retornar coletas abertas por este candidato; não inferir situação legada.
 select h.* into c from public.coletas h join frota_acesso.coletas_escopo m on m.coleta_id=h.id
 join frota_acesso.reformadoras_escopo r on r.reformadora_id=h.id_reformadora and r.empresa=m.empresa and r.garagem_id=m.garagem_id
 where h.id=p_coleta and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 and exists(select from frota_acesso.coletas_gravacoes a where a.coleta_id=h.id and a.acao='envio' and a.empresa=m.empresa and a.garagem_id=m.garagem_id)
 for update of h for share of m,r;
 if not found or not frota_acesso.coleta_visivel(p_coleta) then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if c.status is distinct from 'ABERTA' or p_data<c.data_envio then raise exception 'Coleta ou data inválida.' using errcode='22023'; end if;
 select nome_legado into nome_garagem from frota_acesso.garagens_transferencia where empresa=p_empresa and garagem_id=p_garagem_id for share;
 if not found then raise exception 'Garagem não confirmada.' using errcode='22023'; end if;
 perform 1 from public.estoque_localizacoes l join frota_acesso.ajuste_locais m on m.nome=l.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and l.nome='Estoque'
 and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE' for share of l,m;
 if not found then raise exception 'Estoque não confirmado.' using errcode='42501'; end if;
 for linha in select * from jsonb_to_recordset(linhas_json) l(id uuid,sulco numeric) order by id loop
  select * into i from public.itens_coleta where id=linha.id and id_coleta=p_coleta for update;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if i.status_item is distinct from 'NA REFORMADORA' or i.empresa_pneu is distinct from p_empresa
    or i.motivo_saida not in ('REFORMA','CONSERTO') then raise exception 'Item não pendente.' using errcode='22023'; end if;
  select p.* into pneu from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
  where p.uid=i.pneu_uid and p."Nr Pneu"=i.numero_fogo and m.empresa=p_empresa and m.garagem_id=p_garagem_id
  for update of p for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if pneu.status_pneu is distinct from 'NA REFORMADORA' or pneu.posicao is not null or pneu.localizacao is not null
   or pneu.garagem is distinct from nome_garagem
   or exists(select from public.pneu_montagens where pneu_uid=pneu.uid)
   or exists(select from public.pneu_sucatas where pneu_uid=pneu.uid and estado not in ('rejeitado','cancelado'))
   or exists(select from frota_acesso.ajustes_estoque where pneu_uid=pneu.uid and estado='pendente')
   then raise exception 'Cadastro inconsistente para retorno.' using errcode='22023'; end if;
  update public.itens_coleta set status_item='ENTREGUE',data_entrega=p_data,destino_pneu=p_garagem_id::text,
   sulco=linha.sulco::text,recebido_em=clock_timestamp(),recebido_por=auth.uid() where id=i.id;
  update public.pneus set posicao='ESTOQUE',localizacao=null,status_pneu=null,sulco_atual=linha.sulco where uid=pneu.uid returning * into novo;
  if not found or novo.posicao is distinct from 'ESTOQUE' or novo.localizacao is not null or novo.status_pneu is not null
   or novo.sulco_atual is distinct from linha.sulco
   or (to_jsonb(novo)-'posicao'-'localizacao'-'status_pneu'-'sulco_atual') is distinct from (to_jsonb(pneu)-'posicao'-'localizacao'-'status_pneu'-'sulco_atual')
  then raise exception 'Cadastro alterado de modo inesperado.' using errcode='22023'; end if;
  trilha:=trilha||jsonb_build_array(jsonb_build_object('item',i.id,'uid',pneu.uid,'antes',to_jsonb(pneu),'depois',to_jsonb(novo)));
 end loop;
 if not exists(select from public.itens_coleta where id_coleta=p_coleta and status_item='NA REFORMADORA') then
  update public.coletas set status='FINALIZADA' where id=p_coleta;
 end if;
 insert into frota_acesso.coletas_gravacoes(id,coleta_id,empresa,garagem_id,acao,responsavel,pedido,resultado)
 values(p_id,p_coleta,p_empresa,p_garagem_id,'retorno',auth.uid(),pedido_json,trilha);
 return jsonb_array_length(trilha);
end $$;

create or replace function frota_acesso.registrar_sucata_decisao(p_id uuid,p_empresa text,p_garagem_id integer,p_fogo text,p_acao text,p_motivo text,p_observacao text,p_ficha uuid)
returns uuid language plpgsql security definer set search_path='' as $$
declare
 pneu public.pneus%rowtype; novo public.pneus%rowtype;
 ficha public.pneu_sucatas%rowtype; motivo public.pneu_motivos_sucata%rowtype;
 anterior frota_acesso.sucatas_gravacoes%rowtype;
 base frota_acesso.sucatas_gravacoes%rowtype;
 v_perfil_exigido text; nome_garagem text; pedido_json jsonb; id_ficha uuid;
begin
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_acao is null or p_acao not in ('analise','aprovar','baixar','rejeitar','cancelar') then raise exception 'Ação inválida.' using errcode='22023'; end if;
 v_perfil_exigido:=case when p_acao in ('aprovar','rejeitar') then 'supervisor' else 'operador' end;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo and v.usuario=auth.uid() and v.ativo and v.perfil=v_perfil_exigido
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or (p_acao='analise' and p_ficha is not null) or (p_acao<>'analise' and p_ficha is null) or nullif(btrim(p_fogo),'') is null or length(p_fogo)>100
  or nullif(btrim(p_observacao),'') is null or length(btrim(p_observacao))>500
  or (p_acao='aprovar' and (nullif(btrim(p_motivo),'') is null or length(p_motivo)>30))
  or (p_acao<>'aprovar' and p_motivo is not null) then
  raise exception 'Informe os dados da ação.' using errcode='22023'; end if;
 pedido_json:=jsonb_build_object('ficha',p_ficha,'fogo',p_fogo,'motivo',p_motivo,'observacao',btrim(p_observacao));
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
 select * into ficha from public.pneu_sucatas where pneu_uid=pneu.uid and estado not in ('rejeitado','cancelado') for update;
 if p_acao<>'analise' then
  if ficha.id is distinct from p_ficha or not exists(select from frota_acesso.sucatas_escopo m
    where m.sucata_id=ficha.id and m.empresa=p_empresa and m.garagem_id=p_garagem_id) then
   raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 end if;
 -- Cancelamento do autor antes da aprovação; rejeição independente de análise
 -- ou baixa pendente. Não modifica o pneu nem apaga a ficha.
 if p_acao in ('rejeitar','cancelar') then
  if p_acao='cancelar' and (ficha.criado_por<>auth.uid() or ficha.estado<>'analise') then
   raise exception 'Cancelamento não autorizado.' using errcode='42501'; end if;
  if p_acao='rejeitar' and ficha.criado_por=auth.uid() then
   raise exception 'Autodecisão proibida.' using errcode='42501'; end if;
  if ficha.estado not in ('analise','baixa_pendente')
   or upper(btrim(coalesce(pneu.status_pneu,'')))='SUCATA'
  then raise exception 'Ficha indisponível para encerramento.' using errcode='22023'; end if;
  select * into base from frota_acesso.sucatas_gravacoes a where a.sucata_id=ficha.id
   and a.empresa=p_empresa and a.garagem_id=p_garagem_id
   and a.acao=case when ficha.estado='analise' then 'analise' else 'aprovar' end;
  if not found or base.ficha_depois is distinct from to_jsonb(ficha) then
   raise exception 'Ficha desatualizada ou legada.' using errcode='22023'; end if;
  id_ficha:=ficha.id;
  update public.pneu_sucatas set estado=case when p_acao='rejeitar' then 'rejeitado' else 'cancelado' end
   where id=id_ficha returning * into ficha;
  insert into frota_acesso.sucatas_gravacoes(id,sucata_id,empresa,garagem_id,acao,responsavel,pedido,pneu_antes,pneu_depois,ficha_depois)
   values(p_id,id_ficha,p_empresa,p_garagem_id,p_acao,auth.uid(),pedido_json,to_jsonb(pneu),to_jsonb(pneu),to_jsonb(ficha));
  return id_ficha;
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
revoke all on function frota_acesso.registrar_sucata_decisao(uuid,text,integer,text,text,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.registrar_sucata_decisao(uuid,text,integer,text,text,text,text,uuid) to authenticated;
create function public.registrar_sucata_pneu_decisao_escopo(p_id uuid,p_empresa text,p_garagem_id integer,p_fogo text,p_acao text,p_motivo text,p_observacao text,p_ficha uuid)
returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.registrar_sucata_decisao(p_id,p_empresa,p_garagem_id,p_fogo,p_acao,p_motivo,p_observacao,p_ficha)
$$;
revoke all on function public.registrar_sucata_pneu_decisao_escopo(uuid,text,integer,text,text,text,text,uuid) from public,anon,authenticated,service_role;
grant execute on function public.registrar_sucata_pneu_decisao_escopo(uuid,text,integer,text,text,text,text,uuid) to authenticated;
