-- Rodar exclusivamente no PostgreSQL descartável do CI, após a fixture.
-- Tudo criado neste ensaio é revertido no final.
begin;
create table auth.users (id uuid primary key);
insert into auth.users values
  ('a6000000-0000-4000-8000-000000000001'),
  ('a6000000-0000-4000-8000-000000000002'),
  ('a6000000-0000-4000-8000-000000000003'),
  ('a6000000-0000-4000-8000-000000000004');
insert into public.garagens(id) values (91001),(91002),(91003);
\ir ../supabase/propostas/etapa-6-escopos.sql

insert into frota_acesso.escopos(empresa,garagem_id,ativo) values
  ('027',91001,true), ('27',91002,true), ('027',91002,true), ('027',91003,false);
insert into frota_acesso.vinculos(usuario,empresa,garagem_id,perfil,ativo) values
  ('a6000000-0000-4000-8000-000000000001','027',91001,'operador',true),
  ('a6000000-0000-4000-8000-000000000001','27',91002,'consulta',true),
  ('a6000000-0000-4000-8000-000000000001','027',91002,'operador',false),
  ('a6000000-0000-4000-8000-000000000001','027',91003,'operador',true),
  ('a6000000-0000-4000-8000-000000000002','027',91002,'operador',true),
  ('a6000000-0000-4000-8000-000000000003','027',91001,'financeiro',true);

-- Recurso artificial: demonstra o predicado RLS com política legada ampla.
-- Não simula as RPCs privilegiadas nem altera tabelas de negócio reais.
create table public.teste_escopo_etapa6 (
  id integer primary key, empresa text, garagem_id integer, descricao text
);
insert into public.teste_escopo_etapa6 values
  (1,'027',91001,'A'),(2,'27',91002,'B'),(3,'027',91002,'C'),
  (4,'027',91003,'D'),(5,'027',null,'Sem vínculo');
alter table public.teste_escopo_etapa6 enable row level security;
grant select,insert,update on public.teste_escopo_etapa6 to authenticated;
create policy legado_amplo on public.teste_escopo_etapa6
  for all to authenticated using (true) with check (true);
create policy leitura_por_escopo on public.teste_escopo_etapa6
  as restrictive for select to authenticated using (
    frota_acesso.perfil_no_escopo(empresa,garagem_id) in ('operador','supervisor','consulta')
  );
create policy insercao_por_escopo on public.teste_escopo_etapa6
  as restrictive for insert to authenticated with check (
    frota_acesso.perfil_no_escopo(empresa,garagem_id) = 'operador'
  );
create policy atualizacao_por_escopo on public.teste_escopo_etapa6
  as restrictive for update to authenticated using (
    frota_acesso.perfil_no_escopo(empresa,garagem_id) = 'operador'
  ) with check (
    frota_acesso.perfil_no_escopo(empresa,garagem_id) = 'operador'
  );

do $$
begin
  if has_schema_privilege('anon','frota_acesso','USAGE')
     or has_table_privilege('anon','frota_acesso.vinculos','SELECT')
     or has_function_privilege('anon','frota_acesso.perfil_no_escopo(text,integer)','EXECUTE') then
    raise exception 'Anon recebeu acesso ao catálogo';
  end if;
  if has_table_privilege('authenticated','frota_acesso.vinculos','INSERT')
     or has_table_privilege('authenticated','frota_acesso.vinculos','UPDATE')
     or has_table_privilege('authenticated','frota_acesso.vinculos','DELETE')
     or has_table_privilege('authenticated','frota_acesso.escopos','UPDATE') then
    raise exception 'Cliente recebeu permissão administrativa';
  end if;
end $$;

set local role authenticated;
set local request.jwt.claims = '{"sub":"a6000000-0000-4000-8000-000000000001","user_metadata":{"frota_perfil":"administrador"}}';
do $$
begin
  if frota_acesso.perfil_no_escopo('027',91001) is distinct from 'operador'
     or frota_acesso.perfil_no_escopo('27',91002) is distinct from 'consulta'
     or frota_acesso.perfil_no_escopo('27',91001) is not null
     or frota_acesso.perfil_no_escopo('027',91002) is not null
     or frota_acesso.perfil_no_escopo('027',91003) is not null
     or frota_acesso.perfil_no_escopo('027',null) is not null
     or frota_acesso.perfil_no_escopo('*',91001) is not null then
    raise exception 'Falha no par empresa/garagem ou em vínculo inativo';
  end if;
  if exists (select from frota_acesso.vinculos where usuario <> auth.uid())
     or (select count(*) from frota_acesso.escopos) <> 2 then
    raise exception 'Catálogo revelou escopos alheios/inativos';
  end if;
  if (select array_agg(id order by id) from public.teste_escopo_etapa6) is distinct from array[1,2] then
    raise exception 'RLS retornou registros fora do escopo';
  end if;
  update public.teste_escopo_etapa6 set descricao='OK' where id=1;
  if not found then raise exception 'Operador não atualizou registro próprio'; end if;
  update public.teste_escopo_etapa6 set descricao='Indevido' where id in (2,3,4,5);
  if found then raise exception 'Operador atualizou fora do escopo ou em perfil consulta'; end if;
  begin
    update public.teste_escopo_etapa6 set garagem_id=91002 where id=1;
    raise exception 'Transferência indevida de escopo';
  exception when insufficient_privilege then null;
  end;
  begin
    insert into public.teste_escopo_etapa6 values (6,'027',91002,'Indevido');
    raise exception 'Inserção fora do escopo';
  exception when insufficient_privilege then null;
  end;
  insert into public.teste_escopo_etapa6 values (7,'027',91001,'Permitido');
  begin
    update frota_acesso.vinculos set perfil='administrador' where usuario=auth.uid();
    raise exception 'Cliente alterou seu próprio perfil';
  exception when insufficient_privilege then null;
  end;
end $$;

set local request.jwt.claims = '{"sub":"a6000000-0000-4000-8000-000000000002"}';
do $$
begin
  if (select array_agg(id order by id) from public.teste_escopo_etapa6) is distinct from array[3] then
    raise exception 'Segundo usuário recebeu dados do primeiro';
  end if;
end $$;
set local request.jwt.claims = '{"sub":"a6000000-0000-4000-8000-000000000003"}';
do $$
begin
  if frota_acesso.perfil_no_escopo('027',91001) is distinct from 'financeiro'
     or exists (select from public.teste_escopo_etapa6) then
    raise exception 'Financeiro recebeu recurso operacional';
  end if;
end $$;
set local request.jwt.claims = '{"sub":"a6000000-0000-4000-8000-000000000004","app_metadata":{"frota_perfil":"operador","frota_operador":true}}';
do $$
begin
  if exists (select from public.teste_escopo_etapa6)
     or frota_acesso.perfil_no_escopo('027',91001) is not null then
    raise exception 'Metadados substituíram vínculo explícito';
  end if;
end $$;
set local request.jwt.claims = '{}';
do $$
begin
  if exists (select from public.teste_escopo_etapa6) then
    raise exception 'Sessão sem identidade recebeu dados';
  end if;
end $$;

reset role;
update frota_acesso.vinculos set ativo=false
where usuario='a6000000-0000-4000-8000-000000000001' and empresa='027' and garagem_id=91001;
set local role authenticated;
set local request.jwt.claims = '{"sub":"a6000000-0000-4000-8000-000000000001","app_metadata":{"frota_perfil":"operador"}}';
do $$
begin
  if frota_acesso.perfil_no_escopo('027',91001) is not null
     or (select array_agg(id order by id) from public.teste_escopo_etapa6) is distinct from array[2] then
    raise exception 'Revogação não teve efeito com sessão antiga';
  end if;
end $$;
reset role;
rollback;
