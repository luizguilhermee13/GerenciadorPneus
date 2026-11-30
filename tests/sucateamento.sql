-- Apply after fixtures, baseline RLS and all feature migrations.
set role authenticated;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"consulta"}}';
do $$ begin
  begin
    perform public.registrar_sucata_pneu('27','001','analise',null,null,null);
    raise exception 'Consulta pode registrar sucata';
  exception when insufficient_privilege then null;
  end;
end $$;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}';

do $$
declare pedido uuid := gen_random_uuid();
begin
  perform public.registrar_coleta_frota_v2(pedido,'NF-3',current_date,1,1,
    '[{"empresa":"27","fogo":"001","dot":"0123","vida":"R8","motivo":"REFORMA"},
      {"empresa":"027","fogo":"001","dot":"0123","vida":"R9","motivo":"REFORMA"}]');
  if not exists(select from public.itens_coleta where id_coleta=pedido and pneu_uid='27-001' and empresa_pneu='27')
    or not exists(select from public.itens_coleta where id_coleta=pedido and pneu_uid='027-001' and empresa_pneu='027') then
    raise exception 'Coleta perdeu a empresa ou vínculo';
  end if;
  begin
    update public.itens_coleta set numero_fogo='outro' where id_coleta=pedido and pneu_uid='27-001';
    raise exception 'Vínculo pôde ser reescrito';
  exception when invalid_parameter_value then null;
  end;
  if not exists(select from public.itens_coleta where pneu_uid is null and empresa_pneu is null) then
    raise exception 'Itens legados foram associados sem confirmação';
  end if;
  insert into public.pneu_motivos_sucata values ('A1','Corte','Lateral','CORTE');
  perform public.registrar_sucata_pneu('27','001','analise',null,'Registro fictício',null);
  perform public.registrar_sucata_pneu('27','001','aprovar','A1',null,null);
  begin
    perform public.registrar_sucata_pneu('27','001','baixar',null,null,null);
    raise exception 'Baixa aceita com coleta aberta';
  exception when invalid_parameter_value then null;
  end;
  update public.itens_coleta set status_item='ENTREGUE' where id_coleta=pedido and pneu_uid='27-001';
  perform public.registrar_sucata_pneu('27','001','baixar',null,null,null);
  if not exists(select from public.pneus where uid='27-001' and status_pneu='SUCATA')
    or not exists(select from public.resumo_sucatas('vida') where grupo='R8' and quantidade=1) then
    raise exception 'Baixa não refletiu no cadastro e no resumo';
  end if;
  begin
    perform public.registrar_operacao_pneu('27','001','instalacao','fce52ca1-90d4-4684-8df9-188583b34c31','DD','{}',null);
    raise exception 'Montagem aceita após baixa';
  exception when invalid_parameter_value then null;
  end;
  begin
    perform public.registrar_coleta_frota_v2(gen_random_uuid(),'NF-BLOQ',current_date,1,1,'[{"empresa":"27","fogo":"001"}]');
    raise exception 'Coleta aceita após baixa';
  exception when invalid_parameter_value then null;
  end;
  if exists(select from public.coletas where numero_nota='NF-BLOQ') then
    raise exception 'Coleta bloqueada deixou cabeçalho';
  end if;
end $$;
reset role;
