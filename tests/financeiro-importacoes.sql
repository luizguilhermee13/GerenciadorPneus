set role anon;
do $$ begin
  if has_function_privilege('public.importar_lote_frota(text,text,jsonb)','EXECUTE')
    or has_table_privilege('public.fin_notas','SELECT') then raise exception 'Acesso anônimo'; end if;
end $$;
reset role;
alter table public.carros add column numero_carro text, add column tipo text, add column ano integer;
update public.carros set numero_carro='001' where id='fce52ca1-90d4-4684-8df9-188583b34c31';

set role authenticated;
set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"consulta"}}';
do $$ begin
  begin
    perform public.importar_lote_frota('pneus','teste','[]');
    raise exception 'Perfil consulta pode importar';
  exception when insufficient_privilege then null; end;
  begin
    perform public.registrar_nota_pneu('{}','[]','[]');
    raise exception 'Perfil consulta pode lançar nota';
  exception when insufficient_privilege then null; end;
  begin
    insert into public.fin_fornecedores(nome) values('Bloqueado');
    raise exception 'Perfil consulta pode cadastrar fornecedor';
  exception when insufficient_privilege then null; end;
end $$;

set request.jwt.claims = '{"sub":"28ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}';
do $$
declare
  fornecedor uuid;
  categoria uuid;
  categoria_recapagem uuid;
  notas jsonb;
  itens jsonb;
  parcelas jsonb;
  nota uuid;
  primeira uuid;
  coleta uuid;
  coleta_item uuid;
  data_local date := (now() at time zone 'America/Sao_Paulo')::date;
  operacao jsonb;
begin
  insert into public.fin_fornecedores(nome,documento) values ('Fornecedor teste','0001') returning id into fornecedor;
  select id into categoria from public.fin_categorias where grupo='pneu';
  select id into categoria_recapagem from public.fin_categorias where grupo='recapagem';
  notas:=jsonb_build_object('numero','0003','serie','01','emissao',data_local,'empresa','027','garagem','Teste','condicao','2x','fornecedor_id',fornecedor,'total',20.01);
  itens:=jsonb_build_array(jsonb_build_object('descricao','Linha 1','categoria_id',categoria,'quantidade',1,'unitario',10.005),
    jsonb_build_object('descricao','Linha 2','categoria_id',categoria,'quantidade',2,'unitario',5));
  parcelas:=jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',data_local,'valor',10.01),
    jsonb_build_object('ordem',2,'vencimento',data_local+30,'valor',10));
  begin
    perform public.registrar_nota_pneu(notas,itens,'[]');
    raise exception 'Gravou nota sem parcelas';
  exception when raise_exception then
    if sqlerrm='Gravou nota sem parcelas' then raise; end if;
  end;
  nota:=public.registrar_nota_pneu(notas,itens,parcelas);
  if (select count(*) from public.fin_itens where nota_id=nota)<>2 then raise exception 'Perdeu item'; end if;
  begin
    perform public.registrar_nota_pneu(notas,itens,parcelas);
    raise exception 'Duplicou nota';
  exception when unique_violation then null; end;
  select id into primeira from public.fin_parcelas where nota_id=nota and ordem=1;
  perform public.pagar_parcela_pneu(primeira,data_local);
  begin
    perform public.pagar_parcela_pneu(primeira,data_local);
    raise exception 'Duplicou pagamento';
  exception when raise_exception then
    if sqlerrm='Duplicou pagamento' then raise; end if;
  end;
  if public.resumo_financeiro_pneus() <> '{"mes":20.01,"aberto":10.00}'::jsonb then raise exception 'Resumo incorreto'; end if;
  select id_coleta,id into coleta,coleta_item from public.itens_coleta where pneu_uid='27-001' and status_item='ENTREGUE' limit 1;
  if coleta_item is null then raise exception 'Fixture sem item entregue'; end if;
  notas:=notas||jsonb_build_object('numero','0004','empresa','27','coleta_id',coleta,'total',10);
  itens:=jsonb_build_array(jsonb_build_object('descricao','Recapagem','categoria_id',categoria_recapagem,
    'quantidade',1,'unitario',10,'coleta_item_id',coleta_item));
  parcelas:=jsonb_build_array(jsonb_build_object('ordem',1,'vencimento',data_local,'valor',10));
  perform public.registrar_nota_pneu(notas,itens,parcelas);
  begin
    perform public.registrar_nota_pneu(notas||'{"numero":"0005"}',itens,parcelas);
    raise exception 'Faturou o mesmo item duas vezes';
  exception when unique_violation then null; end;
  begin
    perform public.registrar_nota_pneu(notas||'{"numero":"0006"}',
      jsonb_build_array((itens->0) - 'coleta_item_id'),parcelas);
    raise exception 'Consolidou serviço que já foi faturado individualmente';
  exception when invalid_parameter_value then null; end;
  if exists(select from public.fin_notas where numero='0005') then raise exception 'Registro financeiro parcial'; end if;

  begin
    perform public.importar_lote_frota('pneus','p.csv','[{"empresa":"000","fogo":"00007"},{"empresa":"27","fogo":"001"}]');
    raise exception 'Importou cadastro existente';
  exception when unique_violation then null; end;
  if exists(select from public.pneus where uid='000-00007') or exists(select from public.frota_importacoes where arquivo='p.csv') then
    raise exception 'Importação parcial';
  end if;

  perform public.importar_lote_frota('pneus','valido.csv','[{"empresa":"000","fogo":"00007","dot":"0010"}]');
  if not exists(select from public.pneus where uid='000-00007' and "Nr Pneu"='00007' and dot='0010') then raise exception 'Perdeu zeros'; end if;
  perform public.importar_lote_frota('carros','carros.xlsx','[{"prefixo":"0009","ano":"2020"}]');
  if not exists(select from public.carros where numero_carro='0009') then raise exception 'Perdeu prefixo';end if;
  operacao:=jsonb_build_object('empresa','027','fogo','001','prefixo','001','posicao','DE','data',data_local);
  perform public.importar_lote_frota('sulco','s.csv',jsonb_build_array(operacao||'{"mm":"7.5"}'));
  perform public.importar_lote_frota('calibragem','c.csv',jsonb_build_array(operacao||'{"antes":"99","depois":"110"}'));
  begin
    perform public.importar_lote_frota('sulco','reenvio.csv',jsonb_build_array(operacao||'{"mm":"7.5"}'));
    raise exception 'Importou lote repetido';
  exception when unique_violation then null; end;
  if (select count(*) from public.pneu_eventos where pneu_uid='027-001' and tipo='sulco')<>2 then raise exception 'Sulco não integrado'; end if;
  perform public.importar_lote_frota('notas','n.csv',jsonb_build_array(jsonb_build_object(
    'numero','NF-CSV','emissao',data_local,'vencimento',data_local,'empresa','027','garagem','Teste','condicao','À vista',
    'fornecedor','Fornecedor teste','categoria','Compra de pneus novos','descricao','Pneu teste','quantidade','1','unitario','20','total','20')));
  if not exists(select from public.fin_notas where numero='NF-CSV' and total=20) then raise exception 'Nota CSV ausente'; end if;
end $$;
reset role;
