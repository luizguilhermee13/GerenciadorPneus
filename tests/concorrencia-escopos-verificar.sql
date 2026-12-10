-- Verifica os resultados persistidos após os commits das sessões.
do $final$ begin
 if (select count(*) from frota_acesso.ajustes_estoque where empresa='027' and garagem_id=99201)<>2
 or not exists(select from frota_acesso.ajustes_estoque where id='a6920000-0000-4000-8000-000000000031' and estado='aprovado' and decisor='a6920000-0000-4000-8000-000000000002' and depois->>'localizacao'='E6 PRATELEIRA')
 or not exists(select from frota_acesso.ajustes_estoque where id='a6920000-0000-4000-8000-000000000033' and estado='rejeitado' and decisor='a6920000-0000-4000-8000-000000000003' and depois is null)
 or not exists(select from public.pneus where uid='e6-aj-A' and posicao is null and localizacao='E6 PRATELEIRA')
 or not exists(select from public.pneus where uid='e6-aj-B' and posicao='ESTOQUE')
 or (select count(*) from frota_acesso.estornos_financeiros where empresa='027' and garagem_id=99601)<>1
 or not exists(select from frota_acesso.estornos_financeiros where id='a6960000-0000-4000-8000-000000000051' and estado='aprovado' and decisor='a6960000-0000-4000-8000-000000000006' and depois->>'pago_em' is null)
 or not exists(select from public.fin_parcelas where nota_id='a6960000-0000-4000-8000-000000000031' and pago_em is null and pago_por is null and valor=100)
 or (select count(*) from frota_acesso.financeiro_gravacoes where nota_id='a6960000-0000-4000-8000-000000000031' and acao='pagamento')<>1
 then raise exception 'Estado final concorrente incorreto'; end if;
end $final$;
set role authenticated;
set request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000001"}';
do $saldo$ begin
 if public.resumo_financeiro_escopo('027',99601) is distinct from '{"mes":100,"aberto":100}'::jsonb
 or exists(select from public.listar_pagamentos_ativos_escopo('027',99601))
 then raise exception 'Saldo final incorreto'; end if;
end $saldo$;
reset role;
set role authenticated;
set request.jwt.claims='{"sub":"a6960000-0000-4000-8000-000000000005"}';
do $trilha$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99601) where acao in ('estorno_solicitado','estorno_aprovado'))<>2
 then raise exception 'Trilha financeira duplicada ou ausente'; end if;
end $trilha$;
reset role;
-- Resultados operacionais: uma ficha, uma baixa, nenhuma alteração após
-- encerramento; medição original e revisão mais recente preservadas.
do $operacao$ begin
 if (select count(*) from public.pneu_sucatas where pneu_uid='e6-sc-A')<>1
 or not exists(select from public.pneu_sucatas where pneu_uid='e6-sc-A' and estado='baixado'
   and criado_por='a6950000-0000-4000-8000-000000000001'
   and aprovado_por='a6950000-0000-4000-8000-000000000002'
   and baixado_por='a6950000-0000-4000-8000-000000000001')
 or not exists(select from public.pneus where uid='e6-sc-A' and status_pneu='SUCATA')
 or (select count(*) from frota_acesso.sucatas_gravacoes where empresa='027' and garagem_id=99501)<>3
 or (select count(*) from frota_acesso.correcoes_medicao where empresa='027' and garagem_id=99501)<>2
 or not exists(select from frota_acesso.correcoes_medicao where id='a6950000-0000-4000-8000-000000000051'
   and estado='aprovado' and original='{"mm":8}'::jsonb and proposto='{"mm":7}'::jsonb
   and decisor='a6950000-0000-4000-8000-000000000002')
 or not exists(select from frota_acesso.correcoes_medicao where id='a6950000-0000-4000-8000-000000000052'
   and estado='rejeitado' and decisor='a6950000-0000-4000-8000-000000000003')
 or not exists(select from public.pneus where uid='e6-sc-B' and sulco_atual=6 and km_rodada=1000)
 or (select count(*) from public.pneu_eventos where pneu_uid='e6-sc-B' and tipo='sulco')<>3
 then raise exception 'Estado final operacional concorrente incorreto'; end if;
end $operacao$;
set role authenticated;
set request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000001"}';
do $medicoes$ begin
 if not exists(select from public.medicoes_corrigidas_escopo('027',99501)
  where dados_originais->>'mm'='8' and dados_efetivos->>'mm'='7' and dados_efetivos->>'km'='1000')
 or (select count(*) from public.medicoes_corrigidas_escopo('027',99501)
  where dados_originais->>'mm'='6' and dados_efetivos->>'mm'='6' and correcao_id is null)<>2
 then raise exception 'Histórico original ou efetivo incorreto'; end if;
end $medicoes$;
reset role;
set role authenticated;
set request.jwt.claims='{"sub":"a6950000-0000-4000-8000-000000000006"}';
do $auditoria$ begin
 if (select count(*) from public.consultar_auditoria_frota_escopo('027',99501,'sucata'))<>3
 or (select count(*) from public.consultar_auditoria_frota_escopo('027',99501,'operacao') where acao like 'correcao_%')<>4
 then raise exception 'Trilha operacional concorrente incompleta ou duplicada'; end if;
end $auditoria$;
reset role;
