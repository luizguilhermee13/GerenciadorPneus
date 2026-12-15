-- Execute only in the disposable database after the integration suite.
begin;
insert into public.carros(id,numero_carro,status)
select md5('volume-carro-'||n)::uuid,'volume-'||n,'ATIVO' from generate_series(1,5000) n;
insert into public.calibragem(id_carro,data_calibragem)
select md5('volume-carro-'||n)::uuid,(now() at time zone 'America/Sao_Paulo')::date
  - ((n-1)%3*16 + d)
from generate_series(1,5000) n cross join generate_series(0,2) d;
set role authenticated;
set request.jwt.claims='{"app_metadata":{"frota_perfil":"consulta"}}';
with bruto as (
  select sum(bytes) bytes from (
    select octet_length(jsonb_agg(to_jsonb(c))::text) bytes
      from (select id from public.carros where status='ATIVO') c
    union all
    select octet_length(jsonb_agg(to_jsonb(h))::text) from (select id,id_carro,data_calibragem from public.calibragem) h
  ) t
)
select bruto.bytes as bytes_aproximados_antes,
  octet_length(public.resumo_calibragem_frota()::text) as bytes_depois,
  public.resumo_calibragem_frota() as resultado
from bruto;
do $$ begin
 if (public.resumo_calibragem_frota()->>'total')::integer <> 5000
  or (public.resumo_calibragem_frota()->>'ate15')::integer < 1666
  or (public.resumo_calibragem_frota()->>'ate30')::integer < 1666
  or (public.resumo_calibragem_frota()->>'acima30')::integer < 1666 then
  raise exception 'Agregação de volume incorreta';
 end if;
end $$;
rollback;
