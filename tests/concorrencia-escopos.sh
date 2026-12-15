#!/usr/bin/env bash
set -euo pipefail
# Somente no serviço PostgreSQL local e descartável do GitHub Actions.
# Nunca usar esta suíte em um banco real.
[[ "${GITHUB_ACTIONS:-}" == true && "${FROTA_TESTE_DESCARTAVEL:-}" == 1 && "${PGHOST:-}" == 127.0.0.1 && "${PGUSER:-}" == postgres ]] || {
  echo 'Teste de concorrência restrito ao serviço descartável da CI.' >&2; exit 1;
}
db="frota_ci_concorrencia_$$"
pasta=$(mktemp -d)
criado=0
primeiro=''
segundo=''
limpar() {
  local rc=$?
  if [[ -n "$primeiro" ]]; then kill "$primeiro" 2>/dev/null || true; wait "$primeiro" 2>/dev/null || true; fi
  if [[ -n "$segundo" ]]; then kill "$segundo" 2>/dev/null || true; wait "$segundo" 2>/dev/null || true; fi
  if [[ "$rc" != 0 ]]; then
    for arq in "$pasta"/*.log; do [[ ! -f "$arq" ]] || { echo "--- $arq"; cat "$arq"; }; done
  fi
  if [[ "$criado" == 1 ]]; then dropdb --force --maintenance-db=template1 "$db" || true; fi
  rm -rf "$pasta"
  exit "$rc"
}
trap limpar EXIT
createdb --maintenance-db=template1 --template=postgres "$db"
criado=1
consulta() { psql -X -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -d "$db" "$@"; }
consulta -q -f tests/concorrencia-escopos-fixture.sql >"$pasta/fixture.log" 2>&1

sessao() {
  printf "begin; set local statement_timeout='40s'; set local idle_in_transaction_session_timeout='60s'; set local role authenticated; set local request.jwt.claims='{\"sub\":\"%s\"}'; %s;" "$1" "$2"
}
esperar() {
  local sql=$1 descricao=$2
  for ((i=0;i<150;i++)); do
    if [[ "$(consulta -Atq -c "$sql")" == t ]]; then return 0; fi
    sleep 0.1
  done
  echo "Não foi observado: $descricao" >&2
  return 1
}
corrida() {
  local nome=$1 u1=$2 sql1=$3 u2=$4 sql2=$5 esperado=$6
  local app1="frota_${nome}_1" app2="frota_${nome}_2"
  local fifo="$pasta/$nome.fifo"
  mkfifo "$fifo"
  # Mantém o primeiro psql com uma transação aberta até observar o bloqueio.
  exec 9<>"$fifo"
  PGAPPNAME="$app1" psql -X -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -d "$db" -q -f - <"$fifo" >"$pasta/$nome-1.log" 2>&1 &
  primeiro=$!
  printf '%s\n' "$(sessao "$u1" "$sql1")" 'select 1 /* pronto */;' >&9
  esperar "select exists(select from pg_stat_activity where application_name='$app1' and state='idle in transaction' and query like '%pronto%')" "primeira transação aberta ($nome)"
  PGAPPNAME="$app2" psql -X -v ON_ERROR_STOP=1 -v VERBOSITY=verbose -d "$db" -q -c "$(sessao "$u2" "$sql2") commit;" >"$pasta/$nome-2.log" 2>&1 &
  segundo=$!
  esperar "select exists(select from pg_stat_activity b join pg_stat_activity a on a.pid=any(pg_blocking_pids(b.pid)) where b.application_name='$app2' and a.application_name='$app1')" "bloqueio real da segunda sessão ($nome)"
  printf '%s\n' 'commit;' '\q' >&9
  wait "$primeiro"
  primeiro=''
  exec 9>&-
  if [[ "$esperado" == sucesso ]]; then
    wait "$segundo"
  else
    if wait "$segundo"; then
      echo "A segunda operação foi aceita indevidamente: $nome" >&2; exit 1
    fi
    grep -q "ERROR:  $esperado:" "$pasta/$nome-2.log"
  fi
  segundo=''
  echo "Concorrência confirmada: $nome ($esperado)"
}
op1=a6920000-0000-4000-8000-000000000001
op2=a6920000-0000-4000-8000-000000000005
sup1=a6920000-0000-4000-8000-000000000002
sup2=a6920000-0000-4000-8000-000000000003
fin1=a6960000-0000-4000-8000-000000000001
fin2=a6960000-0000-4000-8000-000000000006
fin3=a6960000-0000-4000-8000-000000000002
aj1=a6920000-0000-4000-8000-000000000031
aj2=a6920000-0000-4000-8000-000000000033
cf=a6920000-0000-4000-8000-000000000021
est1=a6960000-0000-4000-8000-000000000051
pg=a6960000-0000-4000-8000-000000000041
solicitar="select public.solicitar_ajuste_estoque_escopo('$aj1','027',99201,'$cf','99201','Estoque','E6 Prateleira','Conferência física')"
corrida ajuste_duplicado "$op1" "$solicitar" "$op2" \
 "select public.solicitar_ajuste_estoque_escopo('a6920000-0000-4000-8000-000000000032','027',99201,'$cf','99201','Estoque','E6 Prateleira','Conferência física')" 23505
consulta -q -c "$(sessao "$op2" "select public.solicitar_ajuste_estoque_escopo('$aj2','027',99201,'$cf','99202','Estoque','E6 Prateleira','Conferência física')") commit;"
corrida saldo_desatualizado "$sup1" "select public.decidir_ajuste_estoque_escopo('$aj1','027',99201,true,'Verificado')" "$sup2" \
 "select public.decidir_ajuste_estoque_escopo('$aj2','027',99201,true,'Verificado')" 22023
corrida estorno_duplicado "$fin1" "select public.solicitar_estorno_financeiro_escopo('$est1','027',99601,'$pg','Quitação incorreta')" "$fin2" \
 "select public.solicitar_estorno_financeiro_escopo('a6960000-0000-4000-8000-000000000052','027',99601,'$pg','Quitação incorreta')" 22023
decisao="select public.decidir_estorno_financeiro_escopo('$est1','027',99601,true,'Verificado')"
corrida estorno_conflitante "$fin2" "$decisao" "$fin3" \
 "select public.decidir_estorno_financeiro_escopo('$est1','027',99601,false,'Verificado')" 22023
# Repetição exata em duas sessões distintas: um único efeito e uma única trilha.
rejeicao="select public.decidir_ajuste_estoque_escopo('$aj2','027',99201,false,'Saldo alterado')"
corrida repeticao_idempotente "$sup2" "$rejeicao" "$sup2" "$rejeicao" sucesso
# Sucateamento: duas solicitações para o mesmo pneu, depois baixa versus rejeição.
scop1=a6950000-0000-4000-8000-000000000001
scop2=a6950000-0000-4000-8000-000000000004
scsup1=a6950000-0000-4000-8000-000000000002
scsup2=a6950000-0000-4000-8000-000000000003
sc1=a6950000-0000-4000-8000-000000000031
sc2=a6950000-0000-4000-8000-000000000032
sc3=a6950000-0000-4000-8000-000000000033
sc4=a6950000-0000-4000-8000-000000000034
corrida sucata_duplicada "$scop1" \
 "select public.registrar_sucata_pneu_decisao_escopo('$sc1','027',99501,'99501','analise',null,'Inspeção física',null)" "$scop2" \
 "select public.registrar_sucata_pneu_decisao_escopo('$sc2','027',99501,'99501','analise',null,'Inspeção física',null)" 22023
ficha=$(consulta -Atq -c "select sucata_id from frota_acesso.sucatas_gravacoes where id='$sc1'")
[[ "$ficha" =~ ^[0-9a-f-]{36}$ ]]
consulta -q -c "$(sessao "$scsup1" "select public.registrar_sucata_pneu_decisao_escopo('$sc3','027',99501,'99501','aprovar','E6-A','Conferido','$ficha')") commit;"
corrida baixa_contra_rejeicao "$scop1" \
 "select public.registrar_sucata_pneu_decisao_escopo('$sc4','027',99501,'99501','baixar',null,'Conferido','$ficha')" "$scsup2" \
 "select public.registrar_sucata_pneu_decisao_escopo('a6950000-0000-4000-8000-000000000035','027',99501,'99501','rejeitar',null,'Rever','$ficha')" 22023

# Correção: duas decisões conflitantes sobre um mesmo evento.
carro=a6950000-0000-4000-8000-000000000011
cor1=a6950000-0000-4000-8000-000000000051
cor2=a6950000-0000-4000-8000-000000000052
consulta -q -c "$(sessao "$scop1" "select public.registrar_operacao_pneu_escopo('027',99501,'99502','sulco','$carro','DD','{\"mm\":8,\"km\":1000}',null)") commit;"
evento=$(consulta -Atq -c "select id from public.pneu_eventos where pneu_uid='e6-sc-B' and tipo='sulco' and dados->>'mm'='8'")
[[ "$evento" =~ ^[0-9a-f-]{36}$ ]]
corrida correcao_duplicada "$scop1" \
 "select public.solicitar_correcao_medicao_escopo('$cor1','027',99501,'$evento','{\"mm\":7}','Erro de digitação')" "$scop2" \
 "select public.solicitar_correcao_medicao_escopo('a6950000-0000-4000-8000-000000000053','027',99501,'$evento','{\"mm\":6}','Erro de digitação')" 23505
corrida decisao_correcao "$scsup1" \
 "select public.decidir_correcao_medicao_escopo('$cor1','027',99501,true,'Conferido')" "$scsup2" \
 "select public.decidir_correcao_medicao_escopo('$cor1','027',99501,false,'Rever')" 22023

# Uma medição posterior com o mesmo valor também invalida a revisão anterior.
consulta -q -c "$(sessao "$scop1" "select public.registrar_operacao_pneu_escopo('027',99501,'99502','sulco','$carro','DD','{\"mm\":6}',null)") commit;"
evento2=$(consulta -Atq -c "select id from public.pneu_eventos where pneu_uid='e6-sc-B' and tipo='sulco' and dados->>'mm'='6'")
[[ "$evento2" =~ ^[0-9a-f-]{36}$ ]]
consulta -q -c "$(sessao "$scop1" "select public.solicitar_correcao_medicao_escopo('$cor2','027',99501,'$evento2','{\"mm\":5}','Erro de digitação')") commit;"
corrida revisao_medicao "$scop2" \
 "select public.registrar_operacao_pneu_escopo('027',99501,'99502','sulco','$carro','DD','{\"mm\":6}',null)" "$scsup1" \
 "select public.decidir_correcao_medicao_escopo('$cor2','027',99501,true,'Conferido')" 22023
consulta -q -c "$(sessao "$scsup2" "select public.decidir_correcao_medicao_escopo('$cor2','027',99501,false,'Revisão desatualizada')") commit;"

consulta -q -f tests/concorrencia-escopos-verificar.sql
echo 'Todos os bloqueios e invariantes concorrentes conferidos.'
bash tests/postgrest-escopos.sh "$db"
