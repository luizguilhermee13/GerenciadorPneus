-- Proposta 27. Operações em ensaio descartável, nunca em produção.
create or replace function frota_acesso.registrar_operacao_escopo(
  p_empresa text, p_garagem_id integer, p_fogo text, p_tipo text, p_carro uuid, p_posicao text,
  p_dados jsonb, p_observacao text
) returns uuid
language plpgsql security definer set search_path = '' as $$
declare
  pneu public.pneus%rowtype;
  montagem public.pneu_montagens%rowtype;
  destino public.estoque_localizacoes%rowtype;
  evento uuid;
  dados jsonb;
  garagem_confirmada text;
  carro_confirmado uuid;
begin
  -- Bloqueia revogação e mudança de perfil concorrentes até o fim da transação.
  if auth.uid() is null then
    raise exception 'Operação não autorizada.' using errcode='42501';
  end if;
  perform 1 from frota_acesso.escopos e
    join frota_acesso.vinculos v using (empresa,garagem_id)
    where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo
      and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
    for update of e for share of v;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  if p_tipo is null or p_tipo not in ('instalacao','retirada','sulco','calibragem','core')
    or jsonb_typeof(p_dados) is distinct from 'object' then
    raise exception 'Operação inválida.' using errcode = '22023';
  end if;

  select p.* into pneu from public.pneus p
    join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
    where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p."Nr Pneu"=p_fogo
    for update of p for share of m;
  if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  select * into montagem from public.pneu_montagens where pneu_uid=pneu.uid;
  -- Validar também o veículo da montagem real, inclusive para CORE.
  carro_confirmado := case when p_tipo='instalacao' then p_carro else montagem.carro_id end;
  if montagem.carro_id is not null and p_tipo='instalacao' then
    raise exception 'Operação não autorizada.' using errcode='42501';
  end if;
  if carro_confirmado is not null then
    select c.garagem_nome into garagem_confirmada from public.carros c
      join frota_acesso.carros_escopo m on m.carro_id=c.id
      where c.id=carro_confirmado and m.empresa=p_empresa and m.garagem_id=p_garagem_id
      for share of c,m;
    if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
  end if;
  -- Serializa com os demais escritores de estoque, sucata e reformadora.
  if p_tipo='instalacao' then
    if not exists(select from public.carros c join frota_acesso.garagens_transferencia g
       on g.empresa=p_empresa and g.garagem_id=p_garagem_id and g.nome_legado=c.garagem_nome
       where c.id=p_carro and upper(btrim(c.status))='ATIVO')
     or not exists(select from frota_acesso.garagens_transferencia g where g.empresa=p_empresa and g.garagem_id=p_garagem_id and g.nome_legado=pneu.garagem)
     or not exists(select from public.estoque_localizacoes l join frota_acesso.ajuste_locais a on a.nome=l.nome
       where a.empresa=p_empresa and a.garagem_id=p_garagem_id and l.nome='Estoque' and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE')
     or upper(btrim(pneu.posicao)) is distinct from 'ESTOQUE' or pneu.localizacao is not null
     or upper(btrim(coalesce(pneu.status_pneu,''))) in ('SUCATA','NA REFORMADORA','PARA REFORMAR','PARA CONSERTO')
     or exists(select from public.pneu_sucatas s where s.pneu_uid=pneu.uid and s.estado not in ('rejeitado','cancelado'))
     or exists(select from frota_acesso.ajustes_estoque a where a.pneu_uid=pneu.uid and a.estado='pendente')
     or exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
        and (i.pneu_uid=pneu.uid or (i.pneu_uid is null and i.numero_fogo=pneu."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa))))
    then raise exception 'Pneu ou veículo indisponível para montagem.' using errcode='22023'; end if;
  end if;
  if p_tipo = 'instalacao' then
    if montagem.pneu_uid is not null or p_carro is null or p_posicao is null then
      raise exception 'Selecione veículo e posição de um pneu sem montagem registrada.' using errcode = '22023';
    end if;
    insert into public.pneu_montagens values (pneu.uid, p_carro, p_posicao);
    dados := jsonb_build_object('posicao_anterior', pneu.posicao, 'localizacao_anterior', pneu.localizacao);
    update public.pneus set posicao = p_posicao, localizacao = null,
      garagem = coalesce((select garagem_nome from public.carros where id = p_carro), garagem)
      where uid = pneu.uid;
  elsif p_tipo = 'core' then
    if jsonb_typeof(p_dados->'core') is distinct from 'boolean' then
      raise exception 'Informe se o pneu é CORE.' using errcode = '22023';
    end if;
    insert into public.pneu_classificacoes values (pneu.uid, (p_dados->>'core')::boolean)
      on conflict (pneu_uid) do update set core = excluded.core;
    dados := jsonb_build_object('core', (p_dados->>'core')::boolean);
    p_carro := montagem.carro_id;
    p_posicao := montagem.posicao;
  else
    if montagem.pneu_uid is null or montagem.carro_id is distinct from p_carro
      or montagem.posicao is distinct from p_posicao then
      raise exception 'A montagem atual não corresponde à posição selecionada.' using errcode = '22023';
    end if;
    case p_tipo
      when 'retirada' then
        select l.* into destino from public.estoque_localizacoes l
          join frota_acesso.localizacoes_estoque_escopo m on m.nome=l.nome
          where l.nome=p_dados->>'destino' and m.empresa=p_empresa and m.garagem_id=p_garagem_id
          for share of l,m;
        if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
        -- Sem transferência neste candidato. ID do par é a autoridade;
        -- o nome do veículo serve somente para compatibilidade cadastral.
        if nullif(btrim(garagem_confirmada),'') is null
           or (p_dados ? 'garagem' and p_dados->>'garagem' is distinct from garagem_confirmada)
           or (p_dados ? 'garagem_id' and p_dados->>'garagem_id' is distinct from p_garagem_id::text) then
          raise exception 'Destino fora do escopo ou não confirmado.' using errcode='42501';
        end if;
        delete from public.pneu_montagens where pneu_uid = pneu.uid;
        update public.pneus set
          posicao = case when destino.campo = 'posicao' then destino.valor end,
          localizacao = case when destino.campo = 'localizacao' then destino.valor end,
          garagem = garagem_confirmada
          where uid = pneu.uid;
        dados := jsonb_build_object('destino', destino.nome, 'garagem', garagem_confirmada, 'garagem_id', p_garagem_id);
      when 'sulco' then
        if jsonb_typeof(p_dados->'mm') is distinct from 'number'
          or (p_dados->>'mm')::numeric < 0
          or (p_dados ? 'km' and (jsonb_typeof(p_dados->'km') is distinct from 'number' or (p_dados->>'km')::numeric < 0)) then
          raise exception 'Informe sulco em mm e quilometragem válida.' using errcode = '22023';
        end if;
        update public.pneus set sulco_atual = (p_dados->>'mm')::numeric,
          km_rodada = coalesce((p_dados->>'km')::numeric, km_rodada) where uid = pneu.uid;
        dados := jsonb_strip_nulls(jsonb_build_object('mm', p_dados->'mm', 'km', p_dados->'km'));
      when 'calibragem' then
        if jsonb_typeof(p_dados->'antes') is distinct from 'number'
          or jsonb_typeof(p_dados->'depois') is distinct from 'number'
          or (p_dados->>'antes')::numeric < 0 or (p_dados->>'depois')::numeric <= 0 then
          raise exception 'Informe pressões anterior e atual em PSI.' using errcode = '22023';
        end if;
        dados := jsonb_build_object('antes', p_dados->'antes', 'depois', p_dados->'depois');
    end case;
  end if;
  insert into public.pneu_eventos
    (pneu_uid, empresa, fogo, carro_id, posicao, responsavel, tipo, dados, observacao)
  values
    (pneu.uid, pneu."Emp", pneu."Nr Pneu", p_carro, p_posicao, auth.uid(), p_tipo,
      dados || jsonb_build_object('marca', pneu.marca, 'medida', pneu.medida,
        'desenho', pneu.desenho, 'vida', pneu.vida, 'garagem_id_origem', p_garagem_id),
      coalesce(p_observacao, ''))
  returning id into evento;
  insert into frota_acesso.eventos_escopo(evento_id,empresa,garagem_id)
    values(evento,p_empresa,p_garagem_id);
  return evento;
end $$;

create function public.listar_montagens_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 20,p_offset integer default 0)
returns table(uid text,empresa text,garagem_id integer,fogo text,carro_id uuid,prefixo text,posicao text,sulco numeric,core boolean)
language sql stable security invoker set search_path='' as $m$
 select p.uid,pm.empresa,pm.garagem_id,p."Nr Pneu",c.id,c.numero_carro::text,mt.posicao,p.sulco_atual,coalesce(cl.core,false)
 from public.pneu_montagens mt join public.pneus p on p.uid=mt.pneu_uid
 join frota_acesso.pneus_escopo pm on pm.pneu_uid=p.uid and pm.empresa=p."Emp"
 join public.carros c on c.id=mt.carro_id
 join frota_acesso.carros_escopo cm on cm.carro_id=c.id and cm.empresa=pm.empresa and cm.garagem_id=pm.garagem_id
 left join public.pneu_classificacoes cl on cl.pneu_uid=p.uid
 where pm.empresa=p_empresa and pm.garagem_id=p_garagem_id
 order by c.numero_carro nulls last,c.id,mt.posicao
 limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$m$;
create function public.listar_locais_retirada_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 20,p_offset integer default 0)
returns table(nome text,empresa text,garagem_id integer)
language sql stable security invoker set search_path='' as $l$
 select l.nome,m.empresa,m.garagem_id
 from public.estoque_localizacoes l join frota_acesso.localizacoes_estoque_escopo m on m.nome=l.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='operador'
 order by l.nome limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$l$;
revoke all on function public.listar_montagens_escopo(text,integer,integer,integer),public.listar_locais_retirada_escopo(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.listar_montagens_escopo(text,integer,integer,integer),public.listar_locais_retirada_escopo(text,integer,integer,integer) to authenticated;
