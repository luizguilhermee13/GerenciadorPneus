# Etapa 6.1 — Base de permissões e auditoria

Este incremento preserva a autorização atual (Consulta/Operador), centraliza a leitura de perfil da sessão e retira controles de gravação de telas legadas de inventário e revisão de pneus para Consulta. Os atalhos de cadastro e envio exclusivo de operador são ocultados para Consulta. As políticas no banco continuam sendo a autoridade; esconder botões não é uma barreira de segurança.

A leitura de `app_metadata` mantém o comportamento da migração vigente, inclusive o marcador booleano legado. Um marcador legado verdadeiro prevalece sobre o perfil textual; para revogar operador, a administração deverá remover ambos os privilégios. Não se usa `user_metadata`.

## Proposta testável (ainda não ativada)

| Perfil | Escopo inicial proposto |
|---|---|
| Administrador | Consultar/alterar acessos e consultar auditoria. Sem operação implícita ou autoalteração de privilégios. |
| Supervisor | Consultar/exportar operação, aprovar sucateamento, ajuste e correção sem autoaprovação. |
| Operador | Consultar/exportar e executar operação, abrir solicitações. |
| Financeiro | Consultar/exportar e registrar finanças. |
| Consulta | Consultar/exportar operação. Acesso financeiro depende de autorização futura. |

O módulo `src/services/permissoes.js` contém um avaliador **proposto**, não ligado à sessão real, às rotas ou às RPCs. Ele exige o par empresa/garagem confirmado, com códigos textuais exatos, recusa vínculos desconhecidos e não concede acesso global implícito. Testes unitários verificam a matriz, zeros à esquerda, separação de escopo e autoaprovação. Esses testes não demonstram segurança do banco. O simulador existente mantém os dois perfis atuais.

## Auditoria e próximos incrementos

A consulta administrativa `docs/auditoria-permissoes.sql` continua em transação somente leitura e passa a inventariar uso de schemas, privilégios adicionais de tabela e sequências. Antes de executar, confirme os schemas publicados na Data API e ajuste os filtros de catálogo. Grants efetivos são evidências para investigar, não prova de que uma tabela com RLS pode ser lida pela API. Não foi executada em produção nesta etapa.

1. Confirmar o catálogo real em leitura administrativa autorizada e preparar contenção prioritária da exposição anônima anteriormente observada.
2. Criar homologação isolada. Confirmar identidade de empresas/garagens e origem de cada vínculo; não atribuir registros ambíguos automaticamente.
3. Implementar vínculos e autorização no banco, revisar todas as políticas, grants de coluna, funções e RPCs; impedir acesso fora do escopo e escalonamento, inclusive chamadas diretas e integrações legadas.
4. Implementar administração de usuários em backend autorizado, autorização de cada atribuição (inclusive escopo/perfil do alvo), revogação e auditoria. A proposta JavaScript não executa nenhuma dessas operações.
5. Validar aprovações no banco, auditoria e segregação financeira; testar transações concorrentes, revogação, contas sem perfil e isolamento entre empresas.
6. Só então ativar os cinco perfis na interface e no ambiente real, após aprovar as regras. A migração de acesso atual não é modificada neste incremento.

Não houve alteração de esquema, migração ou usuário real. As etapas 6.2 em diante permanecem pendentes. O workflow do PR executará os testes unitários novos, os builds real e demonstrativo e a suíte SQL existente.

## Incremento da Etapa 6.2

Veja [catálogo de escopos](etapa-6-escopos.md) para o candidato SQL e o ensaio de isolamento no PostgreSQL descartável. Ainda não altera a autorização dos módulos nem as migrações existentes.

## Estado consolidado da Etapa 6

Os incrementos 6.2–6.7 já possuem propostas, interfaces demonstrativas e ensaios automatizados; as pendências acima descrevem o estado inicial. A integração e ativação reais continuam pendentes. Consulte o [checklist de homologação](etapa-6-homologacao.md) para evidências e portões de liberação. Não aplicar propostas em produção.
