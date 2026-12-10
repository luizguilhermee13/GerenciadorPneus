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

## Evolução desde o registro anterior

| Frente | Entrega na branch de desenvolvimento |
| --- | --- |
| Escritas segregadas | Operações de pneus, estoque, transferências, reformadora, sucatas, financeiro e importações |
| Administração | Vínculos, revogação, provisionamento e recuperação administrativa |
| Auditoria e decisões | Consulta centralizada, ajustes de estoque, correções de medições, sucateamento e estornos |
| Frontend demonstrativo | Cinco perfis, seleção de empresa/garagem e fluxos de decisão com dados fictícios |
| Segurança e regressão | Auditoria cumulativa de grants/RLS, testes desktop/mobile, dez cenários de concorrência e isolamento dos builds |
| Integração HTTP | JWTs sintéticos e API PostgREST descartável, contratos financeiros, administrativos, operacionais, logística e importações |

A fase demonstrativa foi aprovada na [CI #53](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/48445419473). A [CI #56](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/48448382745), no commit `fe430cf`, aprovou a integração HTTP de logística e importações, além das regressões anteriores. O commit mais recente, `50c2508`, acrescenta consultas paginadas e elegibilidade de sucateamento na proposta SQL 23; [CI #57](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/48449315127): em execução no momento deste registro.

## Estado atual da etapa

- 6.1 a 6.7: fase demonstrativa implementada e validada nos cenários cobertos pela CI #53.
- Integração HTTP dos contratos principais: aprovada até a CI #56 em ambiente descartável.
- Consultas reais de sucateamento: implementadas como proposta, com validação conforme CI #57.
- Consultas reais de correções, ajustes e estornos, conexão às telas existentes e adaptação dos demais módulos: pendentes.
- Homologação com Supabase separado, Auth real, reconciliação de dados, revisão de regras de negócio e migrações: pendentes.
- Publicação definitiva: não autorizada.

## Próxima sessão

1. Conferir a conclusão da CI #57 e corrigir eventuais falhas.
2. Implementar projeções e adaptadores de consulta de correções de medições e estornos financeiros.
3. Continuar a substituição das dependências do simulador e validar os contratos com a API descartável.
4. Preparar a integração em ambiente homologatório separado e cumprir os portões documentados no [checklist de homologação da branch](https://github.com/luizguilhermee13/GerenciadorPneus/blob/50c2508bbc91552bf756d497e08e190e0b7aa85c/docs/etapa-6-homologacao.md).

O PR #4 permanece aberto e não mesclado. Este commit na main é exclusivamente documental, sem código funcional, migrações, credenciais ou alterações no Supabase. O êxito da CI não comprova segurança nem prontidão do ambiente produtivo.
