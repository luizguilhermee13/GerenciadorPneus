set role authenticated;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"consulta"}}';
do $$ begin
  begin
    perform public.receber_coleta_frota('[]',current_date,'1');
    raise exception 'Consulta gravou retorno';
  exception when insufficient_privilege then null; end;
end $$;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}';
do $$
declare pedido uuid := gen_random_uuid();
  dia date := (now() at time zone 'America/Sao_Paulo')::date;
  item uuid;
begin
  perform public.registrar_coleta_frota_v2(pedido,'ETAPA5',dia,1,1,'[{"empresa":"27","fogo":"R7","motivo":"REFORMA"}]');
  select id into item from public.itens_coleta where id_coleta=pedido;
  begin
    update public.itens_coleta set status_item='ENTREGUE' where id=item;
    raise exception 'Alterou situação sem RPC';
  exception when insufficient_privilege then null; end;
  begin
    perform public.registrar_coleta_frota_v2(gen_random_uuid(),'ETAPA5-DUP',dia,1,1,'[{"empresa":"27","fogo":"R7"}]');
    raise exception 'Abriu duas coletas para o pneu';
  exception when unique_violation then null; end;
  begin
    perform public.receber_coleta_frota(jsonb_build_array(jsonb_build_object('id',item),jsonb_build_object('id',item)),dia,'1');
    raise exception 'Baixa repetida foi aceita';
  exception when invalid_parameter_value then null; end;
  if (select status_item from public.itens_coleta where id=item)<>'NA REFORMADORA' then
    raise exception 'Retorno foi aplicado parcialmente';
  end if;
  if public.receber_coleta_frota(jsonb_build_array(jsonb_build_object('id',item,'valor',10)),dia,'1') <> 1 then
    raise exception 'Retorno não confirmou o item';
  end if;
  if not exists(select from public.itens_coleta where id=item and status_item='ENTREGUE' and recebido_por=auth.uid()) then
    raise exception 'Retorno sem rastreio';
  end if;
end $$;

reset role;
set role anon;
do $$ begin
  if exists(select from pg_class c join pg_namespace n on n.oid=c.relnamespace
    where n.nspname='public' and c.relkind in ('r','p','v','m')
    and (has_any_column_privilege(c.oid,'SELECT,INSERT,UPDATE') or has_table_privilege(c.oid,'DELETE'))) then
    raise exception 'Objeto de dados com acesso anônimo na fixture';
  end if;
  if exists(select from pg_proc p join pg_namespace n on n.oid=p.pronamespace
    where n.nspname='public' and p.prosecdef and has_function_privilege(p.oid,'EXECUTE')) then
    raise exception 'Função SECURITY DEFINER executável por anon';
  end if;
end $$;
reset role;
