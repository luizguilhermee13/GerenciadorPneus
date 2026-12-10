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
