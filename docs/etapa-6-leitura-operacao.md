# Etapa 6.2 — Montagens, CORE e históricos de operação

Terceiro incremento de homologação da leitura segregada. Os arquivos em propostas não são migrações aplicáveis ao ambiente real.

## Regras testáveis

- Montagens: leitura só quando os mapeamentos atuais do pneu e do veículo confirmam o mesmo par empresa/garagem. Ter acesso a ambos os pares não libera montagem inconsistente.
- Classificações CORE: leitura pelo escopo cadastral atual do pneu, inclusive se não estiver montado. Não altera o significado de CORE.
- Eventos de instalação, retirada, sulco, calibragem e CORE: mapeamento explícito por evento e empresa na data do fato. A empresa deve corresponder ao cadastro do evento (FK composta); garagem não é inferida pelo cadastro atual. Uma transferência cadastral não reatribui eventos históricos.
- A confirmação do escopo de um evento deve abranger seu conteúdo inteiro, incluindo referências ao veículo, observações e JSON. Eventos que envolvam vários escopos ou cuja origem não possa ser confirmada ficam inacessíveis até definir a regra apropriada. O modelo inicial admite um par por evento.
- O resumo de montagens existente é reaberto exclusivamente como SECURITY INVOKER; agrega somente as montagens visíveis. Resumo legado de calibragem e todas as RPCs de escrita permanecem fechados no ensaio.

## Validação

O workflow executa tests/leitura-operacao-escopos.sql após os ensaios anteriores, com rollback. A fixture cobre duas garagens da mesma empresa, outra empresa com código semelhante, usuário com acesso múltiplo, montagem cruzada, pneu sem mapa, classificação, históricos de garagem anterior, evento sem confirmação, tentativa de reatribuição, revogação e totais. Sem metadados legados como fonte de autoridade.

## Limites

O cadastro explícito de escopos históricos é responsabilidade de uma futura operação administrativa auditada. Nenhum preenchimento automático foi criado; antes de habilitar gravações deve existir uma transação segura para registrar evento e escopo juntos, validar referências cruzadas, transferências e integridade do conteúdo. A mudança de garagem na fixture não é uma RPC de transferência pronta.

As tabelas legadas de movimentações e calibragem não foram reabertas. Estoque, inventário, coletas, sucateamento, finanças e importações seguem pendentes. O banco real, a interface e as migrações vigentes não mudaram. Validação pelo CI não equivale a homologação de Supabase Auth, PostgREST e dados reais.

Referência: https://supabase.com/docs/guides/database/postgres/row-level-security

## Quarto incremento

Veja [leitura de estoque e conferências físicas](etapa-6-leitura-estoque.md). O ensaio usa o par confirmado na consulta de saldo e no histórico, com configurações explicitamente vinculadas. Mantém a escrita fechada.
