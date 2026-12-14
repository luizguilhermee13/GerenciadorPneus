-- Proposta 26: indicadores e veículos por escopo, somente CI descartável.
-- Não altera políticas, grants de tabelas ou operações de escrita.
create function public.listar_veiculos_escopo(p_empresa text,p_garagem_id integer,p_limite integer default 20,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,prefixo text,tipo text,ano integer,status text,montados bigint)
language sql stable security invoker set search_path='' as $v$
 select c.id,m.empresa,m.garagem_id,c.numero_carro::text,c.tipo::text,c.ano::integer,c.status::text,
 (select count(*) from public.pneu_montagens mt where mt.carro_id=c.id)
 from public.carros c join frota_acesso.carros_escopo m on m.carro_id=c.id
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
 order by c.numero_carro nulls last,c.id
 limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$v$;
create function public.indicadores_frota_escopo(p_empresa text,p_garagem_id integer)
returns jsonb language sql stable security invoker set search_path='' as $i$
 select case when frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id) in ('consulta','operador','supervisor') then
 jsonb_build_object('pneus',count(*),'estoque',count(*) filter(where upper(btrim(p.posicao))='ESTOQUE' and p.localizacao is null and upper(btrim(coalesce(p.status_pneu,''))) not in ('SUCATA','NA REFORMADORA')),
 'sucatas',count(*) filter(where upper(btrim(p.status_pneu))='SUCATA'),
 'reformadora',count(*) filter(where upper(btrim(p.status_pneu))='NA REFORMADORA'),
 'veiculos',(select count(*) from frota_acesso.carros_escopo c where c.empresa=p_empresa and c.garagem_id=p_garagem_id),
 'montados',count(*) filter(where exists(select from public.pneu_montagens mt where mt.pneu_uid=p.uid)))
 else null end
 from public.pneus p join frota_acesso.pneus_escopo m on m.pneu_uid=p.uid and m.empresa=p."Emp"
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id
$i$;
revoke all on function public.listar_veiculos_escopo(text,integer,integer,integer),public.indicadores_frota_escopo(text,integer) from public,anon,authenticated,service_role;
grant execute on function public.listar_veiculos_escopo(text,integer,integer,integer),public.indicadores_frota_escopo(text,integer) to authenticated;
