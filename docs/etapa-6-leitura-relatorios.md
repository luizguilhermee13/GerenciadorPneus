# Etapa 6.2 — Importações e relatórios (leitura segregada)

Candidato exclusivamente para ensaio no PostgreSQL descartável, após as seis propostas. Não é migração pronta e não altera frontend, produção ou migrations vigentes.

## Importações
O histórico legado guarda metadados, não as linhas originais nem os pares confirmados. Mapear somente lotes cujo conteúdo completo (inclusive nome do arquivo) e origem possam ser comprovados como pertencentes a um par. Lotes mistos e sem comprovação ficam ocultos, mesmo para o autor. Não inventar vínculos a partir de nomes. A FK de tipo impede reclassificar um lote de notas como operacional. Perfis consulta/operador/supervisor consultam lotes operacionais autorizados; financeiro consulta lotes de notas. A assinatura de deduplicação não é exposta. A RPC importar_lote_frota e toda escrita continuam bloqueadas.

## Relatórios
Quatro RPCs SECURITY INVOKER consultam exclusivamente o par pedido, respeitando RLS e os mapas atuais de pneus e históricos de eventos/notas. Pneus: localização, vida e sulco. Eventos: eventos novos, recorte por dia de São Paulo, escopo na data do fato. Financeiro: custos por item e parcelas por emissão, sem atribuir cobrança consolidada a um pneu. Limites 1–500, ordenação determinística e offset; paginação não garante snapshot consistente se houver alterações concorrentes. Não há novo SECURITY DEFINER. Resultado vazio pode significar ausência de dados ou ausência de vínculo; a interface futura deve validar o escopo antes de apresentar um resultado como completo.

## Integração pendente
A central de relatórios atual (src/services/relatorios.js) filtra parte dos resultados no cliente e combina tabelas legadas com novas; recapagens e sucatas usam select * em tabelas com colunas restritas; histórico individual combina custos e operação. Não a ativar com este candidato: adaptar consultas/seleção de escopo, não misturar domínios, remover dependência de dados legados até validação cadastral, distinguir acesso negado de relatório vazio e testar exportação CSV/Excel/PDF, inclusive segurança de fórmulas e revogação antes de reconsulta/exportação. Arquivos já exportados não podem ser revogados pelo RLS. Relatórios de coletas, sucatas, conferências e inventário legado precisam de adaptação específica. Custos por pneu ainda requerem regra financeira autorizada e identidade histórica. Nenhuma escrita/importação foi liberada, e o lote novo deverá registrar escopo atomicamente com seus registros.

## Teste
tests/leitura-relatorios-escopos.sql usa rollback e dados fictícios. Cobre histórico de lotes por perfil e tipo, assinatura restrita, ausência de mapa, tipo adulterado, dois códigos de empresa no mesmo ID de garagem, múltiplos vínculos, datas, paginação, histórico anterior a transferência, custos e parcelas, revogação e bloqueio de grants/RPCs. Não substitui homologação Auth/PostgREST e revisão de performance. Referência: https://supabase.com/docs/guides/database/postgres/row-level-security

## Oitavo incremento

Veja [históricos legados e limite de homologação](etapa-6-leitura-legados.md). O ensaio preserva o isolamento dos IDs e das colunas conhecidas; ainda não libera o conteúdo integral dos relatórios legados.
