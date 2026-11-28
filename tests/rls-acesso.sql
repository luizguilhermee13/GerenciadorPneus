set role anon;
do $$
begin
  if has_column_privilege('public.pneus', 'uid', 'SELECT')
     or has_column_privilege('public.contagem_pneus_view', 'total', 'SELECT') then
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
  if (select count(*) from public.pneus) <> 1 then raise exception 'Consulta falhou'; end if;
  begin
    insert into public.pneus values ('27-002', '27', '002', '0000', 'Teste');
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
  insert into public.pneus values ('27-002', '27', '002', '0000', 'Teste') returning uid into gravado;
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
