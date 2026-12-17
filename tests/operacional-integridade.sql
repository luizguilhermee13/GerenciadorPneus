\echo 'Lote 25.2: movimentação, estoque e integridade'
begin;
set local role authenticated;
set local request.jwt.claims = '{"sub":"20000000-0000-4000-8000-000000000001","app_metadata":{"frota_perfil":"operador"}}';
do $$
declare
  c uuid := '10000000-0000-4000-8000-000000000001';
  instalado uuid := gen_random_uuid();
  retirada uuid := gen_random_uuid();
  pedido uuid := gen_random_uuid();
  conf uuid := gen_random_uuid();
  medicao uuid := gen_random_uuid();
begin
  if (select sistema from public.listar_escopos_estoque() where empresa='027' and garagem='CI garagem' and medida='275') is distinct from 3::bigint
    or (select sistema from public.listar_escopos_estoque() where empresa='27' and garagem is null and medida='275') is distinct from 1::bigint then
    raise exception 'Escopos não preservaram empresa ou garagem nula';
  end if;
  begin
    perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','001','instalacao',c,'DD',null,null,'CI',false);
    raise exception 'Movimento sem confirmação aceito';
  exception when invalid_parameter_value then null; end;
  perform public.registrar_movimento_confirmado(instalado,'027','001','instalacao',c,'DD',null,null,'CI',true);
  perform public.registrar_movimento_confirmado(instalado,'027','001','instalacao',c,'DD',null,null,'CI',true);
  if (select count(*) from public.pneu_eventos where id=instalado) <> 1
    or not exists(select from public.pneu_montagens where pneu_uid='027-001' and confirmado_por=auth.uid() and carro_id=c and posicao='DD')
    or not exists(select from public.pneus where uid='27-001' and posicao='DE') then
    raise exception 'Montagem, idempotência, autoria ou empresa incorreta';
  end if;
  begin
    perform public.registrar_movimento_confirmado(instalado,'027','001','instalacao',c,'DE',null,null,'CI',true);
    raise exception 'Reenvio divergente aceito';
  exception when invalid_parameter_value then null; end;
  begin
    update public.pneu_eventos set observacao='Alterada' where id=instalado;
    raise exception 'Operador alterou histórico';
  exception when insufficient_privilege then null; end;
  begin
    perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','002','instalacao',c,'DD',null,null,'CI',true);
    raise exception 'Posição duplicada aceita';
  exception when unique_violation then null; end;
  if not exists(select from public.pneus where uid='027-002' and posicao='ESTOQUE' and centro_custo='ESTOQUE')
    or exists(select from public.pneu_eventos where pneu_uid='027-002') then
    raise exception 'Falha de montagem deixou atualização parcial';
  end if;
  begin
    perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','002','instalacao','10000000-0000-4000-8000-000000000002','DE',null,null,'CI',true);
    raise exception 'Veículo inativo aceito';
  exception when invalid_parameter_value then null; end;
  begin
    perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','001','sulco',c,'DD',null,7.1234,'CI',true);
    raise exception 'Precisão inválida aceita';
  exception when invalid_parameter_value then null; end;
  perform public.registrar_movimento_confirmado(medicao,'027','001','sulco',c,'DD',null,7.125,'CI',true);
  if (select sulco_atual from public.pneus where uid='027-001') is distinct from 7.125::numeric then
    raise exception 'Sulco incorreto';
  end if;
  begin
    insert into public.estoque_conferencias_escopo(id,empresa,garagem,medida,sistema,fisico)
    values(conf,'027','CI garagem','275',3,3);
    raise exception 'Prévia desatualizada aceita';
  exception when invalid_parameter_value then null; end;
  insert into public.estoque_conferencias_escopo(id,empresa,garagem,medida,sistema,fisico,observacao)
  values(conf,'027','CI garagem','275',2,1,'Diferença física CI');
  if not exists(select from public.estoque_conferencias_escopo where id=conf and responsavel=auth.uid() and sistema=2 and fisico=1) then
    raise exception 'Conferência incorreta';
  end if;
  -- First item succeeds, second is mounted: the entire collection must roll back.
  begin
    perform public.registrar_coleta_frota_v2(pedido,'CI',current_date,1,1,
      '[{"empresa":"026","fogo":"001","preco":1},{"empresa":"027","fogo":"001","preco":1}]');
    raise exception 'Coleta de pneu montado aceita';
  exception when invalid_parameter_value then null; end;
  if exists(select from public.coletas where id=pedido)
    or exists(select from public.itens_coleta where id_coleta=pedido)
    or exists(select from public.pneus where uid='026-001')
    or not exists(select from public.pneu_montagens where pneu_uid='027-001')
    or (select medida from public.pneus where uid='027-001') is distinct from '275' then
    raise exception 'Rollback da coleta incompleto';
  end if;
  begin
    perform public.registrar_movimento_confirmado(retirada,'027','001','retirada',c,'DD',99999,null,'CI',true);
    raise exception 'Garagem inválida aceita';
  exception when invalid_parameter_value then null; end;
  perform public.registrar_movimento_confirmado(retirada,'027','001','retirada',c,'DD',2,null,'CI',true);
  if exists(select from public.pneu_montagens where pneu_uid='027-001')
    or not exists(select from public.pneus where uid='027-001' and posicao='ESTOQUE' and garagem='CI destino' and centro_custo='ESTOQUE')
    or (select count(*) from public.pneu_eventos where pneu_uid='027-001')<>3 then
    raise exception 'Retirada ou trilha de eventos incorreta';
  end if;
end $$;
set local request.jwt.claims = '{"sub":"20000000-0000-4000-8000-000000000002","app_metadata":{"frota_perfil":"consulta"}}';
do $$
begin
  if (select count(*) from public.pneu_eventos)<>3 then raise exception 'Consulta perdeu leitura'; end if;
  begin
    perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','002','instalacao','10000000-0000-4000-8000-000000000001','DD',null,null,'CI',true);
    raise exception 'Consulta movimentou';
  exception when insufficient_privilege then null; end;
  begin
    delete from public.pneu_eventos;
    raise exception 'Histórico excluível';
  exception when insufficient_privilege then null; end;
end $$;
set local request.jwt.claims = '{"sub":"20000000-0000-4000-8000-000000000002","user_metadata":{"frota_perfil":"operador"}}';
do $$
begin
  if exists(select from public.pneu_eventos) or exists(select from public.estoque_conferencias_escopo) then
    raise exception 'Metadados editáveis concederam acesso';
  end if;
end $$;
set local request.jwt.claims = '{"sub":"20000000-0000-4000-8000-000000000002","is_anonymous":true,"app_metadata":{"frota_perfil":"operador"}}';
do $$
begin
  if exists(select from public.pneu_eventos) or exists(select from public.listar_escopos_estoque()) then
    raise exception 'Anônimo autenticado recebeu dados';
  end if;
end $$;
reset role;
set local role anon;
do $$
begin
  if has_function_privilege('public.registrar_movimento_confirmado(uuid,text,text,text,uuid,text,integer,numeric,text,boolean)','EXECUTE')
    or has_table_privilege('public.pneu_eventos','SELECT') or has_table_privilege('public.estoque_conferencias_escopo','SELECT') then
    raise exception 'Anônimo recebeu privilégios';
  end if;
end $$;
rollback;
-- Assert the outer transaction restored the baseline, not only the error code.
do $$
begin
  if exists(select from public.pneu_eventos) or exists(select from public.pneu_montagens)
    or exists(select from public.estoque_conferencias_escopo)
    or not exists(select from public.pneus where uid='027-001' and posicao='ESTOQUE' and garagem='CI garagem') then
    raise exception 'Rollback externo incompleto';
  end if;
end $$;
