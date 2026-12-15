-- Proposta 28. Catálogos financeiros de leitura para a interface manual.
-- Sem novos grants de tabela, sem migração produtiva.
create function public.listar_catalogo_financeiro_escopo(p_empresa text,p_garagem_id integer,p_tipo text,p_limite integer default 20,p_offset integer default 0)
returns table(id uuid,empresa text,garagem_id integer,nome text)
language sql stable security invoker set search_path='' as $cat$
 select q.id,q.empresa,q.garagem_id,q.nome from (
  select f.id,m.empresa,m.garagem_id,f.nome::text from public.fin_fornecedores f
   join frota_acesso.fornecedores_fin_escopo m on m.fornecedor_id=f.id
   where p_tipo='fornecedor' and m.empresa=p_empresa and m.garagem_id=p_garagem_id
  union all
  select c.id,m.empresa,m.garagem_id,c.nome::text from public.fin_categorias c
   join frota_acesso.categorias_fin_escopo m on m.categoria_id=c.id
   where p_tipo='categoria' and m.empresa=p_empresa and m.garagem_id=p_garagem_id
 ) q
 where frota_acesso.perfil_no_escopo(p_empresa,p_garagem_id)='financeiro'
 order by q.nome,q.id limit greatest(1,least(coalesce(p_limite,20),200)) offset greatest(0,coalesce(p_offset,0))
$cat$;
revoke all on function public.listar_catalogo_financeiro_escopo(text,integer,text,integer,integer) from public,anon,authenticated,service_role;
grant execute on function public.listar_catalogo_financeiro_escopo(text,integer,text,integer,integer) to authenticated;
