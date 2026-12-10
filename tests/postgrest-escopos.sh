#!/usr/bin/env bash
set -euo pipefail
# Somente a cópia descartável criada pela suíte de concorrência.
[[ "${GITHUB_ACTIONS:-}" == true && "${FROTA_TESTE_DESCARTAVEL:-}" == 1 && "${PGHOST:-}" == 127.0.0.1 && "${PGUSER:-}" == postgres ]] || exit 1
db="${1:-}"
[[ "$db" =~ ^frota_ci_concorrencia_[0-9]+$ ]] || { echo 'Banco descartável obrigatório.' >&2; exit 1; }
nome="frota-postgrest-ci-$$"
role="frota_ci_http_$$"
iniciado=0
limpar(){
  local rc=$?
  if [[ "$iniciado" == 1 ]]; then
    if [[ "$rc" != 0 ]]; then docker logs "$nome" 2>&1 || true; fi
    docker rm -f "$nome" >/dev/null || true
  fi
  # O papel é exclusivo do processo, não é proprietário de objetos.
  psql -X -v ON_ERROR_STOP=1 -d "$db" -q -c "drop role if exists $role" || true
  exit "$rc"
}
trap limpar EXIT
psql -X -v ON_ERROR_STOP=1 -d "$db" -q -c "create role $role login noinherit nosuperuser nocreatedb nocreaterole noreplication nobypassrls; grant anon,authenticated to $role;"
# Segredo aleatório exclusivo desta execução; não é uma chave Supabase.
export FROTA_HTTP_JWT_SECRET
FROTA_HTTP_JWT_SECRET=$(openssl rand -hex 32)
docker run -d --name "$nome" --network host \
  -e "PGRST_DB_URI=postgres://$role@127.0.0.1:5432/$db" \
  -e PGRST_DB_SCHEMAS=public -e PGRST_DB_ANON_ROLE=anon \
  -e "PGRST_JWT_SECRET=$FROTA_HTTP_JWT_SECRET" \
  -e PGRST_SERVER_HOST=127.0.0.1 -e PGRST_SERVER_PORT=33001 \
  postgrest/postgrest:v16.7 >/dev/null
iniciado=1
export FROTA_HTTP_TEST_URL=http://127.0.0.1:33001
node --test tests/postgrest-escopos.test.mjs
