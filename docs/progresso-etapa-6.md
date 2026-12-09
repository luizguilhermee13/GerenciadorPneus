# Acompanhamento da Etapa 6 — Segurança e controle de acesso

O desenvolvimento desta etapa continua na branch `feat/etapa-1-gestao-pneus`, no [PR #4](https://github.com/luizguilhermee13/GerenciadorPneus/pull/4). Este documento registra o estado do trabalho, sem incorporar as alterações funcionais à main.

## Incrementos publicados e testados

| Incremento | Commit |
| --- | --- |
| Centralização de permissões e matriz proposta | 7032ad9 |
| Catálogo de escopos por empresa e garagem | 9103973 |
| Leitura de pneus e veículos | 0cfe2e1 |
| Montagens, CORE e eventos | 46e339e |
| Estoque e conferências | 727fb1a |
| Reformadora e sucateamento | caa0557 |
| Financeiro | 5319e62 |
| Importações e consultas de relatórios | eded579 |
| Históricos legados e limitação de colunas | bfb44f3 |

A execução [Verificar frota #21](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/48192166956) foi concluída com sucesso no commit `bfb44f3`, assim como o deploy de preview da Vercel. Os ensaios de leitura usam PostgreSQL descartável, dados fictícios e rollback. O sucesso do CI não comprova segurança ou compatibilidade com o banco de produção.

## Estado da etapa

- 6.1: base de perfis e permissões validada.
- 6.2: candidatos de segregação de leitura testados; falta revisar catálogo real, colunas legadas, regras de coletas mistas, vínculos confirmados e operações de escrita.
- 6.3: gestão de usuários pendente.
- 6.4: auditoria parcial, integração pendente.
- 6.5: aprovações operacionais pendentes.
- 6.6: adaptação do frontend e demonstração pendentes.
- 6.7: homologação integrada com Auth, Data API, dados de teste e testes de regressão pendente.

## Próxima ação

Revisar os caminhos de escrita e implementar autorização transacional por escopo, com testes de negação, consistência, concorrência e revogação. Manter os candidatos SQL fora das migrações oficiais até concluir a revisão e homologação. Antes de qualquer implantação, confirmar a estrutura real do banco em leitura autorizada e aprovar a estratégia de transição e rollback.

Este registro não autoriza deploy das propostas, alteração de dados reais nem merge do PR. Nenhuma credencial ou informação operacional real é incluída.
