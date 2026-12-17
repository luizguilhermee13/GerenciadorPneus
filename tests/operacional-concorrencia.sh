#!/usr/bin/env bash
set -euo pipefail
# Only target the workflow's local disposable database, never a configured remote.
psql_ci=(psql -X -h 127.0.0.1 -p 5432 -U postgres -d frota_operacional_ci -v ON_ERROR_STOP=1)
export CI_RACE_DIR
CI_RACE_DIR="$(mktemp -d)"
a= b=
cleanup() {
  touch "$CI_RACE_DIR/release"
  [[ -z "$a" ]] || kill "$a" 2>/dev/null || true
  [[ -z "$b" ]] || kill "$b" 2>/dev/null || true
  rm -rf "$CI_RACE_DIR"
}
trap cleanup EXIT
# Session A installs and holds the transaction open until B is observed waiting.
PGAPPNAME=frota_ci_a "${psql_ci[@]}" >"$CI_RACE_DIR/a.log" 2>&1 <<'SQL' &
begin;
set local statement_timeout='30s';
set local role authenticated;
set local request.jwt.claims='{"sub":"20000000-0000-4000-8000-000000000001","app_metadata":{"frota_perfil":"operador"}}';
select public.registrar_movimento_confirmado('30000000-0000-4000-8000-000000000001','027','002','instalacao','10000000-0000-4000-8000-000000000001','DD',null,null,'Concorrência A',true);
\! touch "$CI_RACE_DIR/ready"; for i in $(seq 1 300); do test ! -f "$CI_RACE_DIR/release" || exit 0; sleep 0.1; done; exit 1
commit;
SQL
a=$!
for i in $(seq 1 100); do
  [[ ! -f "$CI_RACE_DIR/ready" ]] || break
  kill -0 "$a" 2>/dev/null || { cat "$CI_RACE_DIR/a.log"; exit 1; }
  sleep 0.1
done
[[ -f "$CI_RACE_DIR/ready" ]] || { cat "$CI_RACE_DIR/a.log"; exit 1; }
PGAPPNAME=frota_ci_b "${psql_ci[@]}" >"$CI_RACE_DIR/b.log" 2>&1 <<'SQL' &
begin;
set local statement_timeout='30s';
set local role authenticated;
set local request.jwt.claims='{"sub":"20000000-0000-4000-8000-000000000002","app_metadata":{"frota_perfil":"operador"}}';
do $$
begin
  begin
    perform public.registrar_movimento_confirmado('30000000-0000-4000-8000-000000000002','027','003','instalacao','10000000-0000-4000-8000-000000000001','DD',null,null,'Concorrência B',true);
    raise exception 'Segunda montagem concorrente aceita';
  exception when unique_violation then null; end;
end $$;
commit;
SQL
b=$!
blocked=false
for i in $(seq 1 100); do
  if [[ "$("${psql_ci[@]}" -Atc "select exists(select from pg_stat_activity where application_name='frota_ci_b' and wait_event_type='Lock')")" == t ]]; then
    blocked=true
    break
  fi
  kill -0 "$b" 2>/dev/null || break
  sleep 0.1
done
touch "$CI_RACE_DIR/release"
if ! wait "$a"; then cat "$CI_RACE_DIR/a.log"; exit 1; fi
a=
if ! wait "$b"; then cat "$CI_RACE_DIR/b.log"; exit 1; fi
b=
[[ "$blocked" == true ]] || { echo 'Sessões não concorreram pelo lock'; exit 1; }
"${psql_ci[@]}" <<'SQL'
do $$
begin
  if (select count(*) from public.pneu_montagens where carro_id='10000000-0000-4000-8000-000000000001' and posicao='DD')<>1
     or not exists(select from public.pneu_montagens where pneu_uid='027-002' and posicao='DD')
     or not exists(select from public.pneu_eventos where id='30000000-0000-4000-8000-000000000001' and pneu_uid='027-002')
     or exists(select from public.pneu_eventos where pneu_uid='027-003')
     or not exists(select from public.pneus where uid='027-003' and posicao='ESTOQUE' and centro_custo='ESTOQUE') then
    raise exception 'Concorrência deixou montagem duplicada ou alteração parcial';
  end if;
end $$;
SQL
echo 'Concorrência real verificada: uma montagem, um evento e rollback do perdedor'
