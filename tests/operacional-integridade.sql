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

\echo 'Lote 25.3: coleta, triagem, financeiro e importacao'
begin;
set local role authenticated;
set local request.jwt.claims = '{"sub":"20000000-0000-4000-8000-000000000001","app_metadata":{"frota_perfil":"operador"}}';
do $integrado$
declare
 c uuid := gen_random_uuid();
 a uuid := gen_random_uuid();
 n uuid := gen_random_uuid();
 f uuid;
 cat uuid;
 item uuid;
 nota jsonb;
 itens jsonb;
 parcelas jsonb;
 hoje date := (now() at time zone 'America/Sao_Paulo')::date;
 payload jsonb := '[{"empresa":"027","fogo":"003","medida":"275","dot":"0000","vida":"N","preco":10,"motivo":"REFORMA"}]';
begin
 perform public.registrar_coleta_frota_v2(c,'CI 25.3',hoje,1,1,payload);
 select id into strict item from public.itens_coleta where id_coleta=c and pneu_uid='027-003';
 insert into public.pneu_analises_sucata(id,pneu_uid,motivo) values(a,'027-003','CI');
 begin
  update public.pneu_analises_sucata set estado='favoravel',justificativa='CI' where id=a;
  raise exception 'Coleta aberta permitiu parecer favoravel';
 exception when invalid_parameter_value then null; end;
 insert into public.fin_fornecedores(nome) values('CI 25.3') returning id into f;
 select id into strict cat from public.fin_categorias where grupo='recapagem';
 nota:=jsonb_build_object('id',n,'numero','CI253','serie','01','emissao',hoje,'empresa','027','garagem','CI garagem','fornecedor_id',f,'coleta_id',c,'condicao','A vista','total',10);
 itens:=jsonb_build_array(jsonb_build_object('categoria_id',cat,'descricao','Recapagem','quantidade',1,'unitario',10,'coleta_item_id',item));
 parcelas:=jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',hoje,'valor',10));
 begin
  perform public.registrar_nota_pneu(nota,itens,parcelas);
  raise exception 'Item nao entregue faturado';
 exception when invalid_parameter_value then null; end;
 if exists(select from public.fin_notas where id=n) or exists(select from public.fin_itens where nota_id=n) or exists(select from public.fin_parcelas where nota_id=n) then
  raise exception 'Faturamento invalido deixou registros';
 end if;
 begin
  perform public.importar_lote_frota('pneus','ci253.csv','[{"empresa":"CI253","fogo":"0001"},{"empresa":"027","fogo":"003"}]');
  raise exception 'Importacao duplicada aceita';
 exception when unique_violation then null; end;
 if exists(select from public.pneus where "Emp"='CI253') or exists(select from public.frota_importacoes where arquivo='ci253.csv') then
  raise exception 'Importacao deixou registros parciais';
 end if;
 if not exists(select from public.pneu_analises_sucata where id=a and estado='analise' and criado_por=auth.uid()) or not exists(select from public.itens_coleta where id=item and status_item='NA REFORMADORA' and empresa_pneu='027') then
  raise exception 'Falhas alteraram coleta ou triagem';
 end if;

 -- Simulate the delivered status in the synthetic legacy fixture.
 update public.itens_coleta set status_item='ENTREGUE' where id=item;
 if not exists(select from public.itens_coleta where id=item and status_item='ENTREGUE') then
  raise exception 'Entrega nao registrada';
 end if;
 perform public.registrar_nota_pneu(nota,itens,parcelas);
 if (select sum(total) from public.fin_itens where nota_id=n) is distinct from 10::numeric then
  raise exception 'Custo individual divergente';
 end if;
 begin
  perform public.registrar_nota_pneu(nota||jsonb_build_object('id',gen_random_uuid(),'numero','CI253-DUP'),itens,parcelas);
  raise exception 'Cobranca individual duplicada aceita';
 exception when unique_violation then null; end;
 begin
  perform public.registrar_nota_pneu(nota||jsonb_build_object('id',gen_random_uuid(),'numero','CI253-CONS'),jsonb_build_array((itens->0)-'coleta_item_id'),parcelas);
  raise exception 'Cobranca consolidada conflitante aceita';
 exception when invalid_parameter_value then null; end;
 perform public.pagar_parcela_pneu((select id from public.fin_parcelas where nota_id=n),hoje);
 if not exists(select from public.fin_parcelas where nota_id=n and pago_em=hoje and pago_por=auth.uid()) then
  raise exception 'Pagamento sem rastreabilidade';
 end if;
 begin
  perform public.pagar_parcela_pneu((select id from public.fin_parcelas where nota_id=n),hoje);
  raise exception 'Pagamento duplicado aceito' using errcode='P7778';
 exception when raise_exception then null; end;
 update public.pneu_analises_sucata set estado='favoravel',justificativa='CI entregue' where id=a;
 if not exists(select from public.pneu_analises_sucata where id=a and estado='favoravel' and decidido_por=auth.uid()) then
  raise exception 'Parecer favoravel nao registrado';
 end if;
 begin
  perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','003','instalacao','10000000-0000-4000-8000-000000000001','DD',null,null,'CI',true);
  raise exception 'Montagem com parecer favoravel aceita';
 exception when invalid_parameter_value then null; end;
end $integrado$;
rollback;
do $integrado$
begin
 if exists(select from public.coletas where numero_nota='CI 25.3') or exists(select from public.fin_fornecedores where nome='CI 25.3') or exists(select from public.pneu_analises_sucata where pneu_uid='027-003') then
  raise exception 'Rollback integrado incompleto';
 end if;
end $integrado$;

\echo 'Lote 25.3: regressao de indisponibilidade e historico'
begin;
set local role authenticated;
set local request.jwt.claims = '{"sub":"20000000-0000-4000-8000-000000000001","app_metadata":{"frota_perfil":"operador"}}';
do $baixa$
declare
 c uuid := '10000000-0000-4000-8000-000000000001';
 montagem uuid := gen_random_uuid();
 retirada uuid := gen_random_uuid();
 a uuid := gen_random_uuid();
 situacao text;
begin
 perform public.registrar_movimento_confirmado(montagem,'027','001','instalacao',c,'DD',null,null,'CI',true);
 begin
  update public.pneus set status_pneu='SUCATA' where uid='027-001';
  raise exception 'Baixa direta de montagem confirmada aceita';
 exception when invalid_parameter_value then null; end;
 perform public.registrar_movimento_confirmado(retirada,'027','001','retirada',c,'DD',1,null,'CI',true);
 foreach situacao in array array['SUCATA','BAIXADO','PARA REFORMAR','PARA CONSERTO'] loop
  -- Model each persisted legacy status; this is not a test of the UI disposal workflow.
  update public.pneus set status_pneu=situacao where uid='027-001';
  begin
   perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','001','instalacao',c,'DD',null,null,'CI',true);
   raise exception 'Instalacao indevida: %',situacao;
  exception when invalid_parameter_value then null; end;
  if exists(select from public.pneu_montagens where pneu_uid='027-001') or (select count(*) from public.pneu_eventos where pneu_uid='027-001')<>2 then
   raise exception 'Bloqueio alterou montagem ou historico';
  end if;
 end loop;
 insert into public.pneu_analises_sucata(id,pneu_uid,motivo) values(a,'027-002','CI');
 update public.pneu_analises_sucata set estado='rejeitada',justificativa='CI' where id=a;
 perform public.registrar_movimento_confirmado(gen_random_uuid(),'027','002','instalacao',c,'DD',null,null,'CI',true);
 if not exists(select from public.pneu_analises_sucata where id=a and estado='rejeitada' and decidido_por=auth.uid()) or not exists(select from public.pneu_montagens where pneu_uid='027-002' and carro_id=c) then
  raise exception 'Parecer rejeitado bloqueou pneu livre ou perdeu historico';
 end if;
end $baixa$;
rollback;
do $baixa$
begin
 if exists(select from public.pneu_eventos) or exists(select from public.pneu_montagens) or exists(select from public.pneu_analises_sucata) or not exists(select from public.pneus where uid='027-001' and status_pneu is null and posicao='ESTOQUE') then
  raise exception 'Rollback de indisponibilidade incompleto';
 end if;
end $baixa$;
