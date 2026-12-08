# Etapa 6.2 — Ensaio de leitura segregada de pneus e veículos

## Escopo implementado

A proposta `supabase/propostas/etapa-6-leitura-frota.sql` utiliza as tabelas operacionais do schema de testes das etapas 1–5 e o catálogo da primeira parte da Etapa 6.2. Cria mapeamentos privados por UID do pneu (com empresa textual confirmada) e ID do veículo, ambos associados a um par empresa/garagem autorizado. Os nomes legados de garagem não definem autorização. A FK composta impede associar um pneu a empresa diferente de seu cadastro. A ausência de vínculo bloqueia a leitura.

As políticas RLS aplicam o limite aos registros de pneus, veículos e garagens. As duas views da fixture executam com `security_invoker` para que as contagens respeitem a mesma restrição. Consulta, operador e supervisor podem ler os escopos concedidos. Os demais perfis não ganham leitura operacional por padrão. Os usuários não podem alterar mapeamentos.

## Contenção durante o ensaio

Não basta limitar SELECT em pneus: RPCs SECURITY DEFINER podem contornar RLS, incluindo operações, retornos de coletas, sucateamento, estoque e importações. Outras tabelas, grants de coluna e agregados também podem vazar dados. Por isso este ensaio revoga a superfície pública do banco **descartável** e libera somente as tabelas e views testadas. Inclusive operadores ficam sem escrita. Os módulos não integrados são bloqueados intencionalmente apenas no ensaio.

O teste `tests/leitura-frota-escopos.sql` usa dados fictícios, verifica os acessos por múltiplas contas e pares (inclusive 027 versus 27 e nomes idênticos de garagem), registros sem mapeamento, escopos desativados, grants de coluna, tentativa de escrita, mapeamento incorreto, contagens e bloqueio de RPC privilegiada. Ao final executa rollback. A suíte existente continua executando antes do ensaio.

## Limites e próximos passos

- **Não é uma migração pronta. Não executar em produção.** O SQL fica fora de migrations e o frontend segue utilizando o modelo atual. Nenhuma permissão real foi alterada.
- A fixture representa apenas parte do catálogo real. Confirmar tipos de identificadores, colunas, funções, schemas expostos, grants efetivos e definições de views antes do deploy. O teste SQL não simula PostgREST, Storage, Realtime ou uma sessão Auth real.
- O mapeamento é uma atribuição administrativa de escopo, não uma prova de localização física. Transferência de pneu/veículo exige transação autorizada que atualize cadastro e mapeamento e preserve o histórico. Não permitir gravações reais antes disso.
- Próximos incrementos: leitura das montagens e classificações com consistência do par; política de histórico vinculada ao escopo no instante do evento; coletas mistas; estoque; finanças; importação; reescrita de RPCs e aprovações. Avaliar cada caminho de acesso antes de reabrir grants.
- O provisionamento administrativo, a revogação completa em sessões já abertas e a homologação do sistema real continuam pendentes.

## Terceiro incremento

Veja [montagens, CORE e históricos de operação](etapa-6-leitura-operacao.md). O ensaio acrescenta a leitura por escopo das tabelas da Etapa 2 e o resumo invoker, sem habilitar operações de escrita.
