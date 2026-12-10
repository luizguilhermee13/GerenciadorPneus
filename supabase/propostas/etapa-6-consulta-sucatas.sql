-- Proposta 23: consultas reais de sucateamento. Apenas ensaio descartável.
-- NÃO aplicar em produção. Nenhum grant de tabela ou alteração de escrita.
-- Fichas mapeadas são filtradas pelo par, não pela garagem atual do pneu.
create function public.listar_sucatas_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,fogo text,estado text,motivo_codigo text,observacao text,
 criado_em timestamptz,criado_por uuid,aprovado_por uuid,baixado_por uuid)
language sql stable security invoker set search_path='' as $fila$
 select s.id,s.empresa,m.garagem_id,s.fogo,s.estado,s.motivo_codigo,s.observacao,s.criado_em,s.criado_por,s.aprovado_por,s.baixado_por
 from public.pneu_sucatas s join frota_acesso.sucatas_escopo m on m.sucata_id=s.id and m.empresa=s.empresa
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
 order by s.criado_em desc,s.id
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$fila$;

create function public.listar_motivos_sucata_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(codigo text,descricao text)
language sql stable security invoker set search_path='' as $motivos$
 select m.codigo,m.descricao
 from public.pneu_motivos_sucata m join frota_acesso.motivos_sucata_escopo e on e.codigo=m.codigo
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id
 order by m.codigo
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$motivos$;

-- O operador não pode ver ajustes alheios, fichas históricas não mapeadas
-- nem coletas recusadas pelo RLS. Uma consulta invoker de elegibilidade
-- poderia por isso indicar um pneu bloqueado. Verifica as mesmas restrições
-- da abertura de ficha, sem expor o motivo, outros pares ou dados privados.
-- A escrita continua revalidando tudo sob locks; esta lista não reserva pneus.
create function frota_acesso.pneus_elegiveis_sucata(p_empresa text,p_garagem_id integer,p_limite integer,p_offset integer)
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
 order by p.uid
 limit greatest(1,least(coalesce(p_limite,200),500)) offset greatest(0,coalesce(p_offset,0))
$elegiveis$;
revoke all on function frota_acesso.pneus_elegiveis_sucata(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.pneus_elegiveis_sucata(text,integer,integer,integer) to authenticated;
create function public.listar_pneus_elegiveis_sucata_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 200,p_offset integer default 0)
returns table(uid text,empresa text,garagem_id integer,fogo text,vida text)
language sql stable security invoker set search_path='' as $wrapper$
 select * from frota_acesso.pneus_elegiveis_sucata(p_empresa,p_garagem_id,p_limite,p_offset)
$wrapper$;
revoke all on function public.listar_sucatas_escopo(text,integer,integer,integer),
 public.listar_motivos_sucata_escopo(text,integer,integer,integer),
 public.listar_pneus_elegiveis_sucata_escopo(text,integer,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.listar_sucatas_escopo(text,integer,integer,integer),
 public.listar_motivos_sucata_escopo(text,integer,integer,integer),
 public.listar_pneus_elegiveis_sucata_escopo(text,integer,integer,integer) to authenticated;
