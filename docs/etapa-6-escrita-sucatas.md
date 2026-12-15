# Etapas 6.2, 6.4 e 6.5 — Sucateamento segregado

Candidato exclusivamente para CI descartável. Não aplicar em produção. Operador solicita análise de pneu cadastrado em estoque padrão confirmado; supervisor ativo diferente do solicitante aprova motivo cadastrado no mesmo par; operador diferente do aprovador executa baixa. O solicitante pode executar a baixa após aprovação independente. Verifica vínculo ativo, mapa do pneu, garagem confirmada, estoque, montagem, coleta aberta inclusive identidade legada ambígua, ajuste pendente e snapshots. Fichas legadas não avançam sem reconciliação. Cada ação exige motivo/observação conforme a fase, UUID idempotente e trilha privada com responsável e antes/depois. Baixa muda status para SUCATA e conserva a localização física; retirada física posterior não foi implementada. Registro de análise não inclui totais de reformas de outros escopos. Foto e valores continuam restritos.

No candidato integrado, a função de trigger existente bloqueia montagem/coleta também nas fichas em análise ou aprovadas, não somente baixadas. Transferência, ajuste e envio já bloqueiam qualquer ficha. O bloqueio é conservador: cancelamento/rejeição e reabertura auditada devem ser definidos antes da ativação; não há baixa de pneu montado, em coleta ou fora do estoque padrão. Mudanças de cadastro ou motivo exigem revisão, não sobrescrita silenciosa. A trilha privada não é a auditoria global da etapa 6.4.

Testes com rollback: perfis e escopos, motivo alheio, autoaprovação e baixa pelo aprovador mesmo após mudança de perfil, duplicidade, reenvio, bloqueio de montagem/envio/transferência, falha tardia e rollback, resumo e revogação. Não substitui teste multi-sessão, revisão de schemas, triggers e dados reais, owners/grants/advisors e homologação Auth/PostgREST. Frontend, migrations vigentes e banco de produção preservados.

## Financeiro

Veja [lançamentos e pagamentos segregados](etapa-6-escrita-financeiro.md).
