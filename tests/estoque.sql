update public.pneus set posicao = 'Estoque', garagem = 'Garagem teste',
  medida = '275/80R22,5', vida = 'NOVO' where uid = '27-001';

set role anon;
do $$
begin
  if has_function_privilege('public.estimar_estoque(text,text,text)', 'EXECUTE')
    or has_table_privilege('public.estoque_conferencias', 'SELECT') then
    raise exception 'Acesso anônimo ao estoque';
  end if;
end $$;

set role authenticated;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"consulta"}}';
do $$
begin
  if (select sistema from public.estimar_estoque('Estoque',' garagem teste ','275/80R22,5') where categoria='Novos') is distinct from 1 then
    raise exception 'Contagem ausente';
  end if;
  begin
    perform public.registrar_conferencia_estoque(gen_random_uuid(),'Estoque','Garagem teste','275/80R22,5','', '[]');
    raise exception 'Consulta pode gravar conferência';
  exception when insufficient_privilege then null;
  end;
end $$;

set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}';
do $$
declare idempotencia uuid := gen_random_uuid();
  contagem jsonb;
begin
  select jsonb_agg(to_jsonb(s) || jsonb_build_object('fisico', 0)) into contagem
  from public.estimar_estoque('Estoque','Garagem teste','275/80R22,5') s;
  perform public.registrar_conferencia_estoque(idempotencia,'Estoque','Garagem teste','275/80R22,5','teste',contagem);
  perform public.registrar_conferencia_estoque(idempotencia,'Estoque','Garagem teste','275/80R22,5','reenvio',contagem);
  if (select count(*) from public.estoque_conferencias) <> 1 or not exists (
    select from public.estoque_conferencias
    where id = idempotencia and observacao='teste'
      and linhas @> '[{"categoria":"Novos","sistema":1,"fisico":0}]'
  ) then
    raise exception 'O histórico não preservou a divergência original';
  end if;
  begin
    perform public.registrar_conferencia_estoque(gen_random_uuid(),'Estoque','Garagem teste','275/80R22,5','', '[]');
    raise exception 'Prévia incompleta foi aceita';
  exception when invalid_parameter_value then null;
  end;
  begin
    insert into public.estoque_conferencias (id, localizacao, garagem, medida, observacao, linhas)
    values (gen_random_uuid(),'Estoque','Garagem teste','275/80R22,5','', '[]');
    raise exception 'Operador consegue forjar snapshot';
  exception when insufficient_privilege then null;
  end;
end $$;
reset role;
