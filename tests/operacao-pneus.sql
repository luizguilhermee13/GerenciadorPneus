insert into public.carros (id, garagem_nome)
values ('fce52ca1-90d4-4684-8df9-188583b34c31', 'Garagem teste');
insert into public.pneus (uid,"Emp","Nr Pneu",dot,vida,posicao,garagem)
values ('027-001','027','001','0000','NOVO','ESTOQUE','Garagem teste');

set role anon;
do $$ begin
  if has_table_privilege('public.pneu_montagens', 'SELECT')
    or has_function_privilege('public.registrar_operacao_pneu(text,text,text,uuid,text,jsonb,text)', 'EXECUTE') then
    raise exception 'Acesso anônimo à operação de pneus';
  end if;
end $$;

set role authenticated;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"consulta"}}';
do $$
begin
  begin
    perform public.registrar_operacao_pneu('27','001','core',null,null,'{"core":true}',null);
    raise exception 'Perfil consulta pode classificar pneu';
  exception when insufficient_privilege then null;
  end;
end $$;

set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}';
do $$
declare carro uuid := 'fce52ca1-90d4-4684-8df9-188583b34c31';
begin
  perform public.registrar_operacao_pneu('27','001','instalacao',carro,'DD','{}',null);
  begin
    perform public.registrar_operacao_pneu('027','001','instalacao',carro,'DD','{}',null);
    raise exception 'Posição ocupada aceita';
  exception when unique_violation then null;
  end;
  perform public.registrar_operacao_pneu('027','001','instalacao',carro,'DE','{}',null);
  perform public.registrar_operacao_pneu('27','001','sulco',carro,'DD','{"mm":4,"km":2000}',null);
  perform public.registrar_operacao_pneu('027','001','sulco',carro,'DE','{"mm":4}',null);
  perform public.registrar_operacao_pneu('27','001','calibragem',carro,'DD','{"antes":95,"depois":110}',null);
  perform public.registrar_operacao_pneu('27','001','core',null,null,'{"core":true}',null);
  if public.resumo_pneus_montados() <> '{"montados":2,"core":1,"sem_classificacao":1,"sulcos":[{"mm":4,"quantidade":2}]}'::jsonb then
    raise exception 'Resumo perdeu uma posição ou classificação';
  end if;
  begin
    perform public.registrar_operacao_pneu('27','001','calibragem',carro,'DE','{"antes":95,"depois":110}',null);
    raise exception 'Calibragem em posição incorreta aceita';
  exception when invalid_parameter_value then null;
  end;
  begin
    update public.pneus set posicao = 'ESTOQUE' where uid = '27-001';
    raise exception 'Cadastro legado invalidou montagem';
  exception when invalid_parameter_value then null;
  end;
  perform public.registrar_operacao_pneu('27','001','retirada',carro,'DD','{"destino":"Estoque","garagem":"Garagem teste"}','Teste');
  if exists(select from public.pneu_montagens where pneu_uid='27-001')
    or not exists(select from public.pneus where uid='27-001' and posicao='ESTOQUE' and sulco_atual=4)
    or (select count(*) from public.pneu_eventos where pneu_uid='27-001') <> 5 then
    raise exception 'Retirada ou histórico inconsistente';
  end if;
end $$;
reset role;
