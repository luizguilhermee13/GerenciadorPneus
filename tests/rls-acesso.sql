set role anon;
do $$
begin
  if has_column_privilege('public.pneus', 'uid', 'SELECT')
     or has_column_privilege('public.contagem_pneus_view', 'total', 'SELECT')
     or has_table_privilege('public.estatisticas_sulco_view', 'SELECT')
     or has_sequence_privilege('public.garagens_id_seq', 'USAGE')
     or has_function_privilege('public.dashboard_pneus_real_v3()', 'EXECUTE')
     or has_function_privilege('public.contar_total_pneus()', 'EXECUTE')
     or has_function_privilege('public.registrar_coleta_frota_v2(uuid,text,date,integer,integer,jsonb)', 'EXECUTE') then
    raise exception 'Anon manteve acesso por coluna';
  end if;
end $$;

set role authenticated;
set request.jwt.claims = '{"user_metadata":{"frota_perfil":"operador"}}';
do $$
begin
  if exists(select from public.pneus) or exists(select from public.contagem_pneus_view where total > 0) then
    raise exception 'Usuário sem perfil recebeu dados';
  end if;
end $$;

set request.jwt.claims = '{"app_metadata":{"frota_perfil":"consulta"}}';
do $$
begin
  if has_function_privilege('public.get_pneus_stats()', 'EXECUTE') then
    raise exception 'Consulta consegue executar RPC privilegiada';
  end if;
  begin
    perform public.registrar_coleta_frota_v2(gen_random_uuid(), 'Sem acesso', current_date, 1, 1, '[]');
    raise exception 'Consulta conseguiu registrar coleta';
  exception when insufficient_privilege then null;
  end;
  if (select count(*) from public.pneus) <> 1 then raise exception 'Consulta falhou'; end if;
  begin
    insert into public.pneus (uid,"Emp","Nr Pneu",dot,marca) values ('27-002', '27', '002', '0000', 'Teste');
    raise exception 'Consulta conseguiu cadastrar';
  exception when insufficient_privilege then null;
  end;
  update public.pneus set marca = 'Indevida' where uid = '27-001';
  if found then raise exception 'Consulta conseguiu atualizar'; end if;
end $$;

set request.jwt.claims = '{"app_metadata":{"frota_perfil":"operador"}}';
do $$
declare gravado text;
begin
  insert into public.pneus (uid,"Emp","Nr Pneu",dot,marca) values ('27-002', '27', '002', '0000', 'Teste') returning uid into gravado;
  if gravado is distinct from '27-002' then raise exception 'Cadastro falhou'; end if;
  update public.pneus set marca = 'Atualizada' where uid = gravado returning marca into gravado;
  if gravado is distinct from 'Atualizada' then raise exception 'Atualização falhou'; end if;
  if (select total from public.contagem_pneus_view) <> 2 then raise exception 'View não agregou dados autorizados'; end if;
  begin
    delete from public.pneus where uid = '27-002';
    raise exception 'Operador conseguiu excluir';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;

set role authenticated;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}';
do $$
declare
  pedido uuid := gen_random_uuid();
  invalido uuid := gen_random_uuid();
  linhas jsonb := '[{"empresa":"27","fogo":"001","dot":"0123","marca":"Reforma","preco":525},
    {"empresa":"28","fogo":"001","dot":"","marca":"Outro pneu","preco":630}]';
begin
  insert into public.frota_registros (tipo, observacao) values ('equipamentos', 'Teste de integração');
  insert into public.pneus_limpeza default values;
  begin
    insert into public.frota_registros (tipo, operador) values ('equipamentos', gen_random_uuid());
    raise exception 'Operador conseguiu forjar a autoria';
  exception when insufficient_privilege then null;
  end;

  perform public.registrar_coleta_frota_v2(pedido, 'NF-01', current_date, 1, 1, linhas);
  perform public.registrar_coleta_frota_v2(pedido, 'NF-01', current_date, 1, 1, linhas);
  if (select count(*) from public.itens_coleta where id_coleta = pedido) <> 2
     or not exists(select from public.pneus where uid='27-001' and dot='0123' and marca='Reforma')
     or not exists(select from public.pneus where uid='28-001' and dot='0000') then
    raise exception 'Coleta não preservou UID, DOT, empresa ou idempotência';
  end if;

  begin
    perform public.registrar_coleta_frota_v2(invalido, 'Falha', current_date, 1, 1,
      '[{"empresa":"27","fogo":"099"},{"empresa":"27","fogo":""}]');
    raise exception 'Coleta inválida foi aceita';
  exception when invalid_parameter_value then null;
  end;
  if exists(select from public.coletas where id=invalido)
     or exists(select from public.itens_coleta where id_coleta=invalido)
     or exists(select from public.pneus where uid='27-099') then
    raise exception 'Coleta inválida deixou gravação parcial';
  end if;
end $$;
reset role;
