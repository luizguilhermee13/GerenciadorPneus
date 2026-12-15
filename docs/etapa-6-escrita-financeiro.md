# Etapa 6.2 — Escrita segregada do financeiro

Candidato exclusivamente para CI descartável. Não aplicar em produção. Perfil financeiro ativo no par exato, fornecedores e categorias previamente confirmados. Nome legado de garagem vem do catálogo privado; não do cliente. Notas, itens, parcelas e mapa são gravados atomicamente, após validação de valores, precisão, totais e identidade. Reutiliza regras da migration financeira contra cobrança individual/consolidada conflitante e duplicidade. Coletas exigem fornecedor/reformadora confirmados, mesmo par e todos os itens entregues; serviço individual deve corresponder ao item e ser unitário. Validação final usa nota_visivel, que verifica o conteúdo inteiro e impede coleta mista. Não altera preço operacional, cadastro de pneus ou dados da reformadora.

Quitação registra data e responsável, não realiza pagamento bancário. Não permite regravar parcela paga nem data anterior à emissão ou futura. Reenvio idêntico por UUID e identidade; novo pedido não altera lançamento já gravado. Trilha privada de notas e pagamentos, sem SELECT para cliente. Bloqueios de escopo, nota/coleta e parcela seguem protocolo dos escritores anteriores. Sem grants diretos de escrita; RPCs públicas invoker e núcleos privilegiados privados com checagem explícita.

Cadastro de fornecedores/categorias compartilhados, estorno, cancelamento, cobrança de retorno recusado, alteração de vida, vínculo com valores operacionais e reconciliação de dados legados permanecem pendentes. Confirmação de fornecedores/reformadoras depende de catálogo administrativo. Teste cobre totais, escopos, perfis, cobrança conflitante, coleta mista, idempotência, quitação, rollback por falha de trilha e revogação. Ainda falta homologação multi-sessão, Auth/PostgREST, proprietários, grants e advisors. Nenhuma alteração de interface, migrations vigentes ou banco real.

## Importações

Veja [importações segregadas e reversão limitada](etapa-6-escrita-importacoes.md).
