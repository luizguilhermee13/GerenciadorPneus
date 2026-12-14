-- Proposta 25. Somente ensaio descartável; não é migração produtiva.
-- Reutiliza as restrições de sucateamento para disponibilidade física, com
-- exclusão adicional de pneus destinados a reforma/conserto na transferência.
create function frota_acesso.pneus_elegiveis_logistica(p_empresa text,p_garagem_id integer,p_transferencia boolean,p_limite integer,p_offset integer)
returns table(uid text,empresa text,garagem_id integer,fogo text,vida text)
language sql stable security definer set search_path='' as $elegiveis$
 select p.uid,p."Emp",m.garagem_id,p."Nr Pneu",p.vida
 from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 join frota_acesso.garagens_transferencia g on g.empresa=m.empresa and g.garagem_id=m.garagem_id and g.nome_legado=p.garagem
 where auth.uid() is not null and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='operador'
 and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 and exists(select from public.estoque_localizacoes l join frota_acesso.ajuste_locais a on a.nome=l.nome
   where a.empresa=m.empresa and a.garagem_id=m.garagem_id and l.nome='Estoque'
   and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE')
 and upper(btrim(p.posicao))='ESTOQUE' and p.localizacao is null
 and upper(btrim(coalesce(p.status_pneu,''))) not in ('SUCATA','NA REFORMADORA')
 and not exists(select from public.pneu_montagens x where x.pneu_uid=p.uid)
 and not exists(select from public.pneu_sucatas s where s.pneu_uid=p.uid and s.estado not in ('rejeitado','cancelado'))
 and not exists(select from frota_acesso.ajustes_estoque a where a.pneu_uid=p.uid and a.estado='pendente')
 and not exists(select from public.itens_coleta i where i.status_item='NA REFORMADORA'
   and (i.pneu_uid=p.uid or (i.pneu_uid is null and i.numero_fogo=p."Nr Pneu" and (i.empresa_pneu is null or i.empresa_pneu=p."Emp"))))
 and p_transferencia is not null
 and (not p_transferencia or upper(btrim(coalesce(p.status_pneu,''))) not in ('PARA REFORMAR','PARA CONSERTO'))
 order by p.uid
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$elegiveis$;

create function public.listar_pneus_logistica_escopo(p_empresa text,p_garagem_id integer,p_transferencia boolean,p_limite integer default 20,p_offset integer default 0)
returns table(uid text,empresa text,garagem_id integer,fogo text,vida text)
language sql stable security invoker set search_path='' as $a$
 select * from frota_acesso.pneus_elegiveis_logistica(p_empresa,p_garagem_id,p_transferencia,p_limite,p_offset)
$a$;
-- Destinos com vínculo de operador e estoque padrão habilitado. Não revela
-- garagens de outras empresas nem destinos não confirmados.
create function frota_acesso.destinos_transferencia(p_empresa text,p_garagem_id integer)
returns table(garagem_id integer)
language sql stable security definer set search_path='' as $b$
 select g.garagem_id from frota_acesso.garagens_transferencia g
 join frota_acesso.ajuste_locais a on a.empresa=g.empresa and a.garagem_id=g.garagem_id
 join public.estoque_localizacoes l on l.nome=a.nome
 where auth.uid() is not null and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='operador'
 and g.empresa=p_empresa and g.garagem_id<>p_garagem_id and frota_acesso.perfil_no_escopo(g.empresa,g.garagem_id)='operador'
 and l.nome='Estoque' and l.campo='posicao' and upper(btrim(l.valor))='ESTOQUE'
 order by g.garagem_id
$b$;
create function public.listar_destinos_transferencia_escopo(p_empresa text,p_garagem_id integer)
returns table(garagem_id integer)
language sql stable security invoker set search_path='' as $c$
 select * from frota_acesso.destinos_transferencia(p_empresa,p_garagem_id)
$c$;
create function public.listar_reformadoras_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 20,p_offset integer default 0)
returns table(id integer,empresa text,garagem_id integer)
language sql stable security invoker set search_path='' as $d$
 select r.id,m.empresa,m.garagem_id from public.empresas_reformadoras r
 join frota_acesso.reformadoras_escopo m on m.reformadora_id=r.id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id order by r.id
 limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$d$;
-- Mapa de coleta não tem grant direto. Definer privado valida par e toda
-- coleta por coleta_visivel; retorna apenas campos operacionais explícitos.
create function frota_acesso.listar_coletas(p_empresa text,p_garagem_id integer,p_limite integer,p_offset integer)
returns table(id uuid,empresa text,garagem_id integer,numero_nota text,data_envio date,reformadora_id integer,status text,retorno_habilitado boolean)
language sql stable security definer set search_path='' as $e$
 select c.id,m.empresa,m.garagem_id,c.numero_nota,c.data_envio,c.id_reformadora,c.status,
 (c.status='ABERTA' and frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='operador'
 and exists(select from frota_acesso.coletas_gravacoes a where a.coleta_id=c.id and a.acao='envio' and a.empresa=m.empresa and a.garagem_id=m.garagem_id))
 from public.coletas c join frota_acesso.coletas_escopo m on m.coleta_id=c.id
 where auth.uid() is not null and m.empresa=p_empresa and m.garagem_id=p_garagem_id and frota_acesso.coleta_visivel(c.id)
 order by c.data_envio desc nulls last,c.id limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$e$;
create function public.listar_coletas_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 20,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,numero_nota text,data_envio date,reformadora_id integer,status text,retorno_habilitado boolean)
language sql stable security invoker set search_path='' as $f$
 select * from frota_acesso.listar_coletas(p_empresa,p_garagem_id,p_limite,p_offset)
$f$;
create function frota_acesso.listar_itens_coleta(p_empresa text,p_garagem_id integer,p_coleta uuid,p_limite integer,p_offset integer)
returns table(id uuid,empresa text,garagem_id integer,coleta_id uuid,fogo text,motivo text,status text,sulco text)
language sql stable security definer set search_path='' as $g$
 select i.id,m.empresa,m.garagem_id,i.id_coleta,i.numero_fogo,i.motivo_saida,i.status_item,i.sulco::text
 from public.itens_coleta i join frota_acesso.coletas_escopo m on m.coleta_id=i.id_coleta
 where auth.uid() is not null and m.empresa=p_empresa and m.garagem_id=p_garagem_id and m.coleta_id=p_coleta and frota_acesso.coleta_visivel(m.coleta_id)
 order by i.id limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$g$;
create function public.listar_itens_coleta_escopo(p_empresa text,p_garagem_id integer,p_coleta uuid,p_limite integer default 20,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,coleta_id uuid,fogo text,motivo text,status text,sulco text)
language sql stable security invoker set search_path='' as $h$
 select * from frota_acesso.listar_itens_coleta(p_empresa,p_garagem_id,p_coleta,p_limite,p_offset)
$h$;
-- Histórico inclui estado de reversão, sem assinatura, payload ou snapshots.
-- "reversao_solicitavel" indica tipo/autor/estado, NÃO garante cadastro intocado.
create function frota_acesso.listar_importacoes(p_empresa text,p_garagem_id integer,p_limite integer,p_offset integer)
returns table(id uuid,empresa text,garagem_id integer,tipo text,arquivo text,quantidade integer,criado_em timestamptz,revertido_em timestamptz,reversao_solicitavel boolean)
language sql stable security definer set search_path='' as $i$
 select l.id,m.empresa,m.garagem_id,l.tipo,l.arquivo,l.quantidade,l.criado_em,g.revertido_em,
 coalesce(g.lote_id is not null and g.revertido_em is null and g.autor<>auth.uid()
 and l.tipo in ('pneus','carros') and frota_acesso.perfil_no_escopo(m.empresa,m.garagem_id)='supervisor',false)
 from public.frota_importacoes l join frota_acesso.importacoes_escopo m on m.lote_id=l.id and m.tipo=l.tipo
 left join frota_acesso.importacoes_gravacoes g on g.lote_id=l.id and g.empresa=m.empresa and g.garagem_id=m.garagem_id
 where auth.uid() is not null and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 and ((l.tipo='notas' and frota_acesso.perfil_no_escopo(m.empresa,m.garagem_id)='financeiro')
 or (l.tipo in ('pneus','carros','sulco','calibragem') and frota_acesso.perfil_no_escopo(m.empresa,m.garagem_id) in ('consulta','operador','supervisor')))
 order by l.criado_em desc,l.id limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$i$;
create function public.listar_importacoes_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 20,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,tipo text,arquivo text,quantidade integer,criado_em timestamptz,revertido_em timestamptz,reversao_solicitavel boolean)
language sql stable security invoker set search_path='' as $j$
 select * from frota_acesso.listar_importacoes(p_empresa,p_garagem_id,p_limite,p_offset)
$j$;
revoke all on function frota_acesso.pneus_elegiveis_logistica(text,integer,boolean,integer,integer),
 public.listar_pneus_logistica_escopo(text,integer,boolean,integer,integer),
 frota_acesso.destinos_transferencia(text,integer),
 public.listar_destinos_transferencia_escopo(text,integer),
 public.listar_reformadoras_escopo(text,integer,integer,integer),
 frota_acesso.listar_coletas(text,integer,integer,integer),
 public.listar_coletas_escopo(text,integer,integer,integer),
 frota_acesso.listar_itens_coleta(text,integer,uuid,integer,integer),
 public.listar_itens_coleta_escopo(text,integer,uuid,integer,integer),
 frota_acesso.listar_importacoes(text,integer,integer,integer),
 public.listar_importacoes_escopo(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.pneus_elegiveis_logistica(text,integer,boolean,integer,integer),
 public.listar_pneus_logistica_escopo(text,integer,boolean,integer,integer),
 frota_acesso.destinos_transferencia(text,integer),
 public.listar_destinos_transferencia_escopo(text,integer),
 public.listar_reformadoras_escopo(text,integer,integer,integer),
 frota_acesso.listar_coletas(text,integer,integer,integer),
 public.listar_coletas_escopo(text,integer,integer,integer),
 frota_acesso.listar_itens_coleta(text,integer,uuid,integer,integer),
 public.listar_itens_coleta_escopo(text,integer,uuid,integer,integer),
 frota_acesso.listar_importacoes(text,integer,integer,integer),
 public.listar_importacoes_escopo(text,integer,integer,integer) to authenticated;
