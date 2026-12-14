-- Proposta 24: projeções paginadas de decisões, em ensaio descartável.
-- NÃO aplicar em produção. Nenhuma nova permissão de escrita ou grant de tabela.
create function public.listar_correcoes_medicao_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 100,p_offset integer default 0)
returns table(id uuid,evento_id uuid,empresa text,garagem_id integer,fogo text,tipo text,original jsonb,proposto jsonb,
 estado text,solicitante uuid,motivo text,justificativa text,solicitado_em timestamptz,decidido_em timestamptz)
language sql stable security invoker set search_path='' as $fila$
 select r.id,r.evento_id,r.empresa,r.garagem_id,e.fogo,r.tipo,r.original,r.proposto,r.estado,r.solicitante,
 case when r.solicitante=auth.uid() or frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='supervisor' then r.motivo end,
 case when r.solicitante=auth.uid() or frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='supervisor' then r.justificativa end,
 r.solicitado_em,r.decidido_em
 from frota_acesso.correcoes_medicao r join public.pneu_eventos e on e.id=r.evento_id and e.empresa=r.empresa
 join frota_acesso.eventos_escopo m on m.evento_id=e.id and m.empresa=r.empresa and m.garagem_id=r.garagem_id
 where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 order by r.solicitado_em desc,r.id
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
$fila$;
-- A leitura não usa o validador de escrita (que adquire locks). Repete
-- condições de elegibilidade, incluindo revisões e solicitações invisíveis.
create function frota_acesso.medicoes_elegiveis(p_empresa text,p_garagem_id integer,p_limite integer,p_offset integer)
returns table(evento_id uuid,empresa text,garagem_id integer,fogo text,tipo text,dados_originais jsonb)
language sql stable security definer set search_path='' as $med$
 select e.id,m.empresa,m.garagem_id,e.fogo,e.tipo,e.dados
 from public.pneu_eventos e join frota_acesso.eventos_escopo m on m.evento_id=e.id and m.empresa=e.empresa
 join public.pneus p on p.uid=e.pneu_uid and p."Emp"=m.empresa
 join frota_acesso.pneus_escopo pm on pm.pneu_uid=p.uid and pm.empresa=m.empresa and pm.garagem_id=m.garagem_id
 join public.pneu_montagens mt on mt.pneu_uid=p.uid and mt.carro_id=e.carro_id and mt.posicao=e.posicao
 join frota_acesso.carros_escopo cm on cm.carro_id=mt.carro_id and cm.empresa=m.empresa and cm.garagem_id=m.garagem_id
 join frota_acesso.revisoes_medicao rv on rv.pneu_uid=p.uid
 join frota_acesso.medicoes_revisao mr on mr.evento_id=e.id and mr.revisao=rv.revisao
 where auth.uid() is not null and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='operador'
 and m.empresa=p_empresa and m.garagem_id=p_garagem_id and e.tipo in ('sulco','calibragem')
 and (e.tipo<>'sulco' or p.sulco_atual=(e.dados->>'mm')::numeric)
 and upper(btrim(coalesce(p.status_pneu,''))) not in ('SUCATA','NA REFORMADORA')
 and not exists(select from frota_acesso.correcoes_medicao r where r.evento_id=e.id and r.estado in ('pendente','aprovado'))
 order by e.ocorrido_em desc,e.id
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
$med$;
create function public.listar_medicoes_elegiveis_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 100,p_offset integer default 0)
returns table(evento_id uuid,empresa text,garagem_id integer,fogo text,tipo text,dados_originais jsonb)
language sql stable security invoker set search_path='' as $wmed$
 select * from frota_acesso.medicoes_elegiveis(p_empresa,p_garagem_id,p_limite,p_offset)
$wmed$;
create function public.listar_estornos_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 100,p_offset integer default 0)
returns table(id uuid,pagamento_id uuid,parcela_id uuid,nota_id uuid,empresa text,garagem_id integer,pagador uuid,solicitante uuid,
 motivo text,estado text,justificativa text,decisor uuid,antes jsonb,depois jsonb,solicitado_em timestamptz,decidido_em timestamptz)
language sql stable security invoker set search_path='' as $est$
 select r.id,r.pagamento_id,r.parcela_id,r.nota_id,r.empresa,r.garagem_id,r.pagador,r.solicitante,
 r.motivo,r.estado,r.justificativa,r.decisor,
 jsonb_build_object('valor',r.antes->'valor','pago_em',r.antes->'pago_em','pago_por',r.antes->'pago_por'),
 case when r.depois is not null then jsonb_build_object('valor',r.depois->'valor','pago_em',r.depois->'pago_em','pago_por',r.depois->'pago_por') end,
 r.solicitado_em,r.decidido_em
 from frota_acesso.estornos_financeiros r
 where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 order by r.solicitado_em desc,r.id
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
$est$;
-- Filtrar em aberto ANTES da paginação.
create function public.listar_parcelas_abertas_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 100,p_offset integer default 0)
returns table(id uuid,nota_id uuid,empresa text,garagem_id integer,valor numeric,vencimento date,pago_em date)
language sql stable security invoker set search_path='' as $parc$
 select p.id,p.nota_id,m.empresa,m.garagem_id,p.valor,p.vencimento,p.pago_em
 from public.fin_parcelas p join frota_acesso.notas_escopo m on m.nota_id=p.nota_id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and p.pago_em is null
 order by p.vencimento,p.id
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
$parc$;
create function public.listar_ajustes_resumidos_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 100,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,conferencia_id uuid,pneu_uid text,fogo text,origem text,destino text,
 motivo text,estado text,solicitante uuid,justificativa_decisao text,depois jsonb)
language sql stable security invoker set search_path='' as $aj$
 select r.id,r.empresa,r.garagem_id,r.conferencia_id,r.pneu_uid,p."Nr Pneu",r.origem,r.destino,r.motivo,r.estado,r.solicitante,r.justificativa_decisao,
 case when r.depois is not null then jsonb_build_object('posicao',r.depois->'posicao','localizacao',r.depois->'localizacao') end
 from frota_acesso.ajustes_estoque r left join public.pneus p on p.uid=r.pneu_uid and p."Emp"=r.empresa
 where r.empresa=p_empresa and r.garagem_id=p_garagem_id
 order by r.solicitado_em desc,r.id
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
$aj$;
-- A validade compara categorias e quantidades, não apenas o total agregado.
create function public.listar_conferencias_ajuste_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 100,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,localizacao text,medida text,sistema bigint,fisico bigint,saldo_atual bigint,atualizada boolean)
language sql stable security invoker set search_path='' as $cf$
 with pagina as materialized (
 select c.id,m.empresa,m.garagem_id,c.localizacao,c.medida,c.linhas,c.criado_em
 from public.estoque_conferencias c join frota_acesso.conferencias_escopo m on m.conferencia_id=c.id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id) in ('operador','supervisor')
 order by c.criado_em desc,c.id
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
 )
 select c.id,c.empresa,c.garagem_id,c.localizacao,c.medida,x.sistema,x.fisico,y.sistema,
 coalesce(y.saldo=x.esperado,false)
 from pagina c
 cross join lateral (select sum(l.sistema) sistema,sum(l.fisico) fisico,
 jsonb_agg(jsonb_build_object('categoria',l.categoria,'sistema',l.sistema) order by l.categoria) esperado
 from jsonb_to_recordset(c.linhas) l(categoria text,sistema integer,fisico integer)) x
 cross join lateral (select sum(e.sistema) sistema,jsonb_agg(to_jsonb(e) order by e.categoria) saldo
 from public.estimar_estoque_escopo(p_empresa,p_garagem_id,c.localizacao,c.medida) e) y
 order by c.criado_em desc,c.id
$cf$;
-- Candidatos de UMA conferência. Sem locks e sem exposição de fichas ou
-- ajustes alheios; confirmação de escrita continua obrigatória.
create function frota_acesso.ajustes_elegiveis(p_empresa text,p_garagem_id integer,p_conferencia uuid,p_limite integer,p_offset integer)
returns table(conferencia uuid,empresa text,garagem_id integer,fogo text,origem text,destino text)
language sql stable security definer set search_path='' as $cand$
 with cf as materialized (
 select c.id,c.localizacao,c.medida,c.linhas
 from public.estoque_conferencias c join frota_acesso.conferencias_escopo m on m.conferencia_id=c.id
 where c.id=p_conferencia and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 and auth.uid() is not null and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='operador'
 ), valida as materialized (
 select c.*,x.diferenca from cf c
 cross join lateral (select sum(l.fisico::bigint-l.sistema::bigint) diferenca,
 jsonb_agg(jsonb_build_object('categoria',l.categoria,'sistema',l.sistema) order by l.categoria) esperado
 from jsonb_to_recordset(c.linhas) l(categoria text,sistema integer,fisico integer)) x
 cross join lateral (select jsonb_agg(to_jsonb(e) order by e.categoria) saldo
 from public.estimar_estoque_escopo(p_empresa,p_garagem_id,c.localizacao,c.medida) e) y
 where x.diferenca<>0 and y.saldo=x.esperado
 ), locais as materialized (
 select l.nome,l.campo,upper(btrim(l.valor)) valor
 from public.estoque_localizacoes l join frota_acesso.ajuste_locais a on a.nome=l.nome
 where a.empresa=p_empresa and a.garagem_id=p_garagem_id
 and (l.campo='localizacao' or (l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE'))
 )
 select c.id,m.empresa,m.garagem_id,p."Nr Pneu",a.nome,b.nome
 from valida c join frota_acesso.pneus_escopo m on m.empresa=p_empresa and m.garagem_id=p_garagem_id
 join public.pneus p on p.uid=m.pneu_uid and p."Emp"=m.empresa
 join locais a on ((a.campo='posicao' and upper(btrim(p.posicao))=a.valor and p.localizacao is null)
 or (a.campo='localizacao' and upper(btrim(p.localizacao))=a.valor and p.posicao is null))
 join locais b on b.nome<>a.nome and (a.campo<>b.campo or a.valor<>b.valor)
 where upper(btrim(p.medida))=upper(btrim(c.medida))
 and ((c.localizacao=a.nome and c.diferenca<0) or (c.localizacao=b.nome and c.diferenca>0))
 and upper(btrim(coalesce(p.status_pneu,''))) not in ('SUCATA','NA REFORMADORA')
 and not exists(select from public.pneu_montagens x where x.pneu_uid=p.uid)
 and not exists(select from public.pneu_sucatas s where s.pneu_uid=p.uid and s.estado not in ('rejeitado','cancelado'))
 and not exists(select from frota_acesso.ajustes_estoque r where r.pneu_uid=p.uid and r.estado='pendente')
 and not exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
 and (i.pneu_uid=p.uid or (i.pneu_uid is null and i.numero_fogo=p."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p_empresa))))
 order by p.uid,a.nome,b.nome
 limit greatest(1,least(coalesce(p_limite,100),200)) offset greatest(0,coalesce(p_offset,0))
$cand$;
create function public.listar_ajustes_elegiveis_escopo(p_empresa text,p_garagem_id integer,p_conferencia uuid,p_limite integer default 100,p_offset integer default 0)
returns table(conferencia uuid,empresa text,garagem_id integer,fogo text,origem text,destino text)
language sql stable security invoker set search_path='' as $wcand$
 select * from frota_acesso.ajustes_elegiveis(p_empresa,p_garagem_id,p_conferencia,p_limite,p_offset)
$wcand$;
revoke all on function frota_acesso.medicoes_elegiveis(text,integer,integer,integer),frota_acesso.ajustes_elegiveis(text,integer,uuid,integer,integer),
 public.listar_correcoes_medicao_escopo(text,integer,integer,integer),public.listar_medicoes_elegiveis_escopo(text,integer,integer,integer),
 public.listar_estornos_escopo(text,integer,integer,integer),public.listar_parcelas_abertas_escopo(text,integer,integer,integer),
 public.listar_ajustes_resumidos_escopo(text,integer,integer,integer),public.listar_conferencias_ajuste_escopo(text,integer,integer,integer),
 public.listar_ajustes_elegiveis_escopo(text,integer,uuid,integer,integer) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.medicoes_elegiveis(text,integer,integer,integer),frota_acesso.ajustes_elegiveis(text,integer,uuid,integer,integer),
 public.listar_correcoes_medicao_escopo(text,integer,integer,integer),public.listar_medicoes_elegiveis_escopo(text,integer,integer,integer),
 public.listar_estornos_escopo(text,integer,integer,integer),public.listar_parcelas_abertas_escopo(text,integer,integer,integer),
 public.listar_ajustes_resumidos_escopo(text,integer,integer,integer),public.listar_conferencias_ajuste_escopo(text,integer,integer,integer),
 public.listar_ajustes_elegiveis_escopo(text,integer,uuid,integer,integer) to authenticated;
