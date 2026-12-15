# Etapa 6.5 — Decisões de sucateamento

Candidato exclusivamente para CI descartável, não aplicar em produção. Cancela ficha em análise pelo próprio operador solicitante. Supervisor distinto do autor rejeita ficha em análise ou baixa pendente. Ambas as ações exigem justificativa, preservam ficha e trilha, não alteram o cadastro do pneu e liberam apenas o bloqueio causado pela ficha encerrada. Fichas baixadas não podem ser reabertas. Uma nova solicitação cria outra ficha, sem sobrescrever a anterior. Índice único parcial garante no máximo uma ficha ativa/baixada por pneu. A nova RPC exige UUID da ficha em toda transição, evitando decisões sobre solicitações posteriores; assinatura anterior revogada. Reenvio idêntico da mesma ação mantém resultado original.

Montagem, coleta, retorno, transferências e ajustes passam a ignorar exclusivamente fichas canceladas/rejeitadas; demais bloqueios permanecem. As funções substituídas são cópias da versão já ensaiada com modificação do filtro de ficha. A auditoria central existente inclui automaticamente as novas ações. Testes cobrem cancelamento, rejeição, histórico, nova ficha, autorização, decisão antiga, rollback, integração com montagem/retirada, coleta/retorno, transferência e baixa definitiva. Não realiza reversão de baixa, correção de medições, estorno financeiro ou aprovação de transferências em trânsito. A interface deverá exibir estados encerrados separadamente, usar ID da ficha e a nova RPC. Sem mudança de layout, Auth real ou banco de produção. Revisão de referências reais, concorrência, advisors e homologação ainda pendentes.

## Correções de medições

Veja [correções auditadas](etapa-6-correcoes-medicao.md).
