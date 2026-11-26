-- Fixture exclusiva de um banco descartável, executada pelo workflow do PR.
create role anon;
create role authenticated;
create schema auth;
create function auth.uid() returns uuid language sql as $$
  select '00000000-0000-4000-8000-000000000001'::uuid
$$;
create function auth.jwt() returns jsonb language sql as $$
  select jsonb_build_object('app_metadata',jsonb_build_object('frota_operador',current_setting('teste.operador', true)))
$$;
grant usage on schema auth to authenticated;
create table public.pneus(empresa text, numero_fogo text, posicao text, primary key(empresa,numero_fogo));
create table public.carros(numero_carro integer primary key);
insert into public.pneus values ('27','00123','ESTOQUE'),('28','00123','DE');
insert into public.carros values (1001);
grant select, update(posicao) on public.pneus to authenticated;
grant select on public.carros to authenticated;
\ir ../supabase/migrations/202611260001_operacoes_frota.sql

set role authenticated;
set teste.operador = 'true';
insert into public.frota_registros(tipo,empresa,numero_fogo,destino) values ('movimentacoes','27','00123','DD');
insert into public.frota_registros(tipo,empresa,numero_fogo,pressao) values ('calibragem','27','00123',105);
insert into public.frota_registros(tipo,carro,odometro) values ('controle-km','1001',8000);
insert into public.frota_registros(tipo,equipamento,situacao) values ('equipamentos','MAN-01','Em uso');
do $$
begin
  if (select count(*) from public.frota_registros) <> 4
    or (select origem from public.frota_registros where tipo='movimentacoes') <> 'ESTOQUE'
    or (select posicao from public.pneus where empresa='27') <> 'DD'
    or (select posicao from public.pneus where empresa='28') <> 'DE' then
    raise exception 'Falha no histórico ou na atualização de posição.';
  end if;
  begin
    insert into public.frota_registros(tipo,carro,odometro) values ('controle-km','1001',7999);
    raise exception using errcode='XX000', message='Aceitou odômetro regressivo.';
  exception when raise_exception then
    if sqlerrm <> 'Leitura inferior à anterior.' then raise; end if;
  end;
end;
$$;
set teste.operador = 'false';
do $$
begin
  if exists(select 1 from public.frota_registros) then raise exception 'Leitura indevida.'; end if;
  begin
    insert into public.frota_registros(tipo,empresa,numero_fogo,destino) values ('movimentacoes','27','00123','X');
    raise exception 'Inserção indevida.';
  exception when insufficient_privilege then null;
  end;
  if (select posicao from public.pneus where empresa='27') <> 'DD' then raise exception 'A posição não foi revertida.'; end if;
end;
$$;
