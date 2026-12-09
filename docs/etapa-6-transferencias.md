# Etapa 6.2 — Transferências de pneus entre garagens

Candidato SQL exclusivo para CI descartável, não aplicar em produção. Transferência direta individual de pneu disponível no estoque padrão entre duas garagens da mesma empresa. O operador precisa de vínculo ativo em ambos os pares; não permite transferência entre empresas, nem entre papéis mistos. A operação pressupõe confirmação física do remanejamento; não representa despacho, trânsito, aceite independente ou aprovação de supervisor. Esses fluxos devem ser avaliados antes do uso real.

Catálogo privado confirma nomes legados por ID (fixture não contém nome em garagens); não usa texto de destino vindo do cliente. Estoque deve estar habilitado nos dois pares. Bloqueia pneus montados, sucateados, aguardando reforma/conserto, com coleta aberta identificada ou ambígua, ajuste pendente e cadastro inconsistente. Atualiza somente garagem legada e mapa atual, preservando identidade e demais atributos. Grava registro interno completo e dois eventos de entrada/saída na mesma transação. Reenvio idêntico é idempotente; após revogação não retorna sucesso. Locks de escopo em ordem de ID, vínculo e pneu seguem protocolo dos escritores anteriores.

Histórico anterior permanece no escopo do fato. Registro integral de transferência e motivo ficam privados até implementação de auditoria autorizada. Cada lado consulta apenas sua projeção via RLS, sem nome/ID da contraparte, motivo livre ou snapshot integral. Não altera a central de relatórios atual. Os eventos históricos de transferência devem ser integrados posteriormente à rastreabilidade por pneu.

Testes SQL com rollback cobrem autorização dos dois pares, mesma empresa, disponibilidade, duplicidade, origem antiga, histórico, isolamento de leitura, rollback por falha de trilha e revogação. Teste concorrente de múltiplas sessões, confirmação cadastral real, revisão do catálogo, proprietários/grants, advisors e Auth/PostgREST pendentes. Não é migração oficial e não modifica frontend, main ou banco real. Próximo incremento: escrita da reformadora, preservando os bloqueios entre transferência, coleta e sucata.

## Reformadora

Veja [escrita segregada de coletas](etapa-6-escrita-reformadora.md), incluindo envio, retorno parcial/final e trilha privada.
