-- Candidato exclusivo para o PostgreSQL descartável. NÃO aplicar em produção.
-- Depende das propostas de leitura e escrita operacional.
-- A conferência é um snapshot: não modifica pneus nem autoriza ajustes.
create function frota_acesso.registrar_conferencia_escopo(
 p_id uuid,p_empresa text,p_garagem_id integer,p_local text,p_medida text,p_observacao text,p_linhas jsonb
) returns uuid language plpgsql security definer set search_path='' as $$
declare
 saldo jsonb;
 registrado jsonb;
 normalizado jsonb;
 linha jsonb;
 anterior public.estoque_conferencias%rowtype;
begin
 -- Escritores operacionais já bloqueiam o mesmo escopo FOR SHARE.
 -- A conferência usa FOR UPDATE para serializar a captura de saldo com eles.
 -- Novos escritores e administradores de mapas devem seguir esse protocolo.
 if auth.uid() is null then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from frota_acesso.escopos e join frota_acesso.vinculos v using(empresa,garagem_id)
 where e.empresa=p_empresa and e.garagem_id=p_garagem_id and e.ativo
   and v.usuario=auth.uid() and v.ativo and v.perfil='operador'
 for update of e for share of v;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 if p_id is null or nullif(btrim(p_medida),'') is null or length(p_medida)>100
    or nullif(btrim(p_local),'') is null or length(p_local)>255
    or length(coalesce(p_observacao,''))>1000
    or jsonb_typeof(p_linhas) is distinct from 'array' then
   raise exception 'Informe o escopo e a contagem.' using errcode='22023';
 end if;
 if jsonb_array_length(p_linhas) not between 1 and 501 then
   raise exception 'Quantidade de categorias inválida.' using errcode='22023';
 end if;
 -- Validar TODAS as linhas; nunca descartar silenciosamente uma inválida.
 for linha in select value from jsonb_array_elements(p_linhas) loop
   if jsonb_typeof(linha) is distinct from 'object'
     or jsonb_typeof(linha->'categoria') is distinct from 'string'
     or nullif(btrim(linha->>'categoria'),'') is null
     or jsonb_typeof(linha->'sistema') is distinct from 'number'
     or jsonb_typeof(linha->'fisico') is distinct from 'number'
     or (linha->>'sistema') !~ '^[0-9]{1,10}$'
     or (linha->>'fisico') !~ '^[0-9]{1,10}$'
     or (linha ? 'justificativa' and jsonb_typeof(linha->'justificativa') not in ('string','null'))
     or length(coalesce(linha->>'justificativa',''))>500 then
     raise exception 'Linha de conferência inválida.' using errcode='22023';
   end if;
   if (linha->>'sistema')::numeric>2147483647 or (linha->>'fisico')::numeric>2147483647 then
     raise exception 'Contagem acima do limite.' using errcode='22023';
   end if;
 end loop;
 select jsonb_agg(jsonb_build_object('categoria',l.categoria,'sistema',l.sistema) order by l.categoria),
        jsonb_agg(jsonb_build_object('categoria',l.categoria,'sistema',l.sistema,'fisico',l.fisico,
          'justificativa',coalesce(l.justificativa,'')) order by l.categoria)
 into registrado,normalizado
 from jsonb_to_recordset(p_linhas) l(categoria text,sistema integer,fisico integer,justificativa text);
 if (select count(distinct l.categoria) from jsonb_to_recordset(p_linhas) l(categoria text))
    <>jsonb_array_length(p_linhas) then
   raise exception 'Categoria duplicada.' using errcode='22023';
 end if;

 -- Idempotência por UUID: somente a mesma identidade, par e conteúdo.
 -- UUID já ocupado por outro usuário/par ou por legado sem mapa não é reutilizado.
 perform pg_advisory_xact_lock(hashtextextended(p_id::text,19));
 select * into anterior from public.estoque_conferencias where id=p_id;
 if found then
   if anterior.responsavel=auth.uid() and exists(
       select from frota_acesso.conferencias_escopo m where m.conferencia_id=p_id
         and m.empresa=p_empresa and m.garagem_id=p_garagem_id)
      and anterior.localizacao=p_local and anterior.medida=btrim(p_medida)
      and anterior.observacao=coalesce(p_observacao,'') and anterior.linhas=normalizado then
     return p_id;
   end if;
   raise exception 'Identificador indisponível para esta conferência.' using errcode='42501';
 end if;

 perform 1 from public.estoque_localizacoes l join frota_acesso.localizacoes_estoque_escopo m on m.nome=l.nome
 where l.nome=p_local and m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of l,m;
 if not found then raise exception 'Operação não autorizada.' using errcode='42501'; end if;
 perform 1 from public.estoque_categorias c join frota_acesso.categorias_estoque_escopo m on m.nome=c.nome
 where m.empresa=p_empresa and m.garagem_id=p_garagem_id for share of c,m;
 if not found then raise exception 'Configure as categorias do escopo.' using errcode='22023'; end if;
 select jsonb_agg(to_jsonb(e) order by e.categoria) into saldo
 from public.estimar_estoque_escopo(p_empresa,p_garagem_id,p_local,p_medida) e;
 if saldo is null or saldo is distinct from registrado then
   raise exception 'A contagem ou o saldo mudou. Atualize a prévia.' using errcode='22023';
 end if;

 -- Na fixture garagens só tem ID. Guardar a referência textual do ID, não
 -- um nome recebido do cliente; a UI futura exibirá o nome do catálogo validado.
 insert into public.estoque_conferencias(id,responsavel,localizacao,garagem,medida,observacao,linhas)
 values(p_id,auth.uid(),p_local,p_garagem_id::text,btrim(p_medida),coalesce(p_observacao,''),normalizado);
 insert into frota_acesso.conferencias_escopo(conferencia_id,empresa,garagem_id)
 values(p_id,p_empresa,p_garagem_id);
 return p_id;
end $$;
revoke all on function frota_acesso.registrar_conferencia_escopo(uuid,text,integer,text,text,text,jsonb) from public,anon,authenticated,service_role;
grant execute on function frota_acesso.registrar_conferencia_escopo(uuid,text,integer,text,text,text,jsonb) to authenticated;
create function public.registrar_conferencia_estoque_escopo(
 p_id uuid,p_empresa text,p_garagem_id integer,p_local text,p_medida text,p_observacao text,p_linhas jsonb
) returns uuid language sql security invoker set search_path='' as $$
 select frota_acesso.registrar_conferencia_escopo(p_id,p_empresa,p_garagem_id,p_local,p_medida,p_observacao,p_linhas)
$$;
revoke all on function public.registrar_conferencia_estoque_escopo(uuid,text,integer,text,text,text,jsonb) from public,anon,authenticated,service_role;
grant execute on function public.registrar_conferencia_estoque_escopo(uuid,text,integer,text,text,text,jsonb) to authenticated;
