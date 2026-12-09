# Etapa 6.2 — Históricos legados e limite de homologação

Candidato exclusivo para CI descartável, fora das migrations. As tabelas auditoria_inventario, movimentacoes e calibragem possuem mapeamento histórico por registro e par confirmado. A confirmação deve abranger todo o conteúdo, inclusive referências e observações. Não inferir origem pelo carro/pneu atual, nome ou autor. Sem mapa, registro invisível; vínculo inativo bloqueia consulta.

A fixture representa auditoria e movimentação somente por ID. O ensaio concede SELECT apenas de ID e, para calibragem, id_carro e data_calibragem. Colunas não auditadas permanecem sem grant. A consulta completa da interface exige confirmar catálogo real e revisar detalhes JSON, observações, referências históricas e todos os demais campos antes de conceder leitura. Não reabrir a RPC de resumo de calibragem antes de resolver a consistência histórica. Equipamentos, pneus_limpeza e frota_registros ficam fechados no candidato.

O teste carrega todas as propostas anteriores na mesma transação, usa dados fictícios, verifica perfis, múltiplos vínculos, ausência de mapa, colunas não auditadas, escrita e revogação, e executa rollback. Não equivale à homologação de dados reais.

## Limite de entrega

Este PR contém as etapas 1–5 e candidatos de segurança da Etapa 6, ainda NÃO ativados. Não declarar a Etapa 6 finalizada apenas porque o CI passou. A implantação exige: confirmação do catálogo real em leitura autorizada, ambiente separado com Auth/PostgREST, política para coletas mistas, mapeamento histórico e configuração completa, segregação de todas as gravações e RPCs, gestão de usuários (6.3), auditoria (6.4), aprovação (6.5), frontend (6.6), homologação real (6.7). Nenhuma alteração em produção ou merge automático.

## Escrita operacional

Veja [primeiro ensaio de escrita operacional](etapa-6-escrita-operacao.md). A proposta registra eventos e escopos juntos e mantém as demais escritas fechadas.
