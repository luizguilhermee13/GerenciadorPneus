#!/usr/bin/env bash
set -euo pipefail

# Run ONLY against the disposable fixture after consolidacao.sql.
consulta() {
  if [[ -n "${GP_TEST_DB_CONTAINER:-}" ]]; then
    docker exec -i "$GP_TEST_DB_CONTAINER" psql -X -v ON_ERROR_STOP=1 -U postgres "$@"
  else
    psql -X -v ON_ERROR_STOP=1 "$@"
  fi
}
perfil="SET ROLE authenticated; SET request.jwt.claims="
conta1='{"sub":"29ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}'
conta2='{"sub":"30ac51ca-f4a8-4262-97e8-5b2b2ac6061a","app_metadata":{"frota_perfil":"operador"}}'
data="(now() at time zone 'America/Sao_Paulo')::date"
consulta -Atq -c "$perfil '$conta1'; select public.registrar_coleta_frota_v2('f27cb859-73fc-468f-8758-267e529711c1','ETAPA5-CONCORRENTE',$data,1,1,'[{\"empresa\":\"27\",\"fogo\":\"R8\"}]');" >/dev/null
item=$(consulta -Atq -c "select id from public.itens_coleta where id_coleta='f27cb859-73fc-468f-8758-267e529711c1';")
[[ "$item" =~ ^[0-9a-f-]{36}$ ]]
pasta=$(mktemp -d)
trap 'rm -rf "$pasta"' EXIT
retorno="select public.receber_coleta_frota('[{\"id\":\"$item\"}]',$data,'1');"
consulta -q -c "begin; $perfil '$conta1'; $retorno select pg_sleep(2); commit;" >"$pasta/primeiro" 2>&1 &
primeiro=$!
# Poll for the transaction to hold an open connection waiting in PgSleep.
for tentativa in {1..40}; do
  if [[ $(consulta -Atq -c "select count(*) from pg_stat_activity where pid <> pg_backend_pid() and wait_event='PgSleep' and query like '%$item%'") == 1 ]]; then break; fi
  sleep 0.05
done
if consulta -q -c "$perfil '$conta2'; $retorno" >"$pasta/segundo" 2>&1; then
  wait "$primeiro"
  echo 'Dois usuários receberam o mesmo item.' >&2
  exit 1
fi
wait "$primeiro"
grep -q 'não está pendente' "$pasta/segundo"
[[ $(consulta -Atq -c "select recebido_por from public.itens_coleta where id='$item'") == '29ac51ca-f4a8-4262-97e8-5b2b2ac6061a' ]]
echo 'Uma confirmação e uma recusa em duas sessões concorrentes.'
