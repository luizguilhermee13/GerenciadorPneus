# Etapa 6.2 — Catálogo de escopos (primeiro incremento)

## Implementado como candidato de homologação

- Schema privado `frota_acesso` (não publicar na Data API).
- Catálogo de pares empresa/garagem confirmado explicitamente, sem conceder acesso global por padrão.
- Vínculo de usuário Auth com perfil por par; um usuário pode ser operador em um par e consulta em outro.
- Códigos de empresa textuais, garagem identificada pela chave de `public.garagens`. Confirmar o tipo real de ID e os cadastros antes da migração definitiva.
- Vínculos e escopos nascem inativos. Sem grants de escrita para clientes. Provisionamento administrativo ainda não implementado.
- RLS no catálogo: usuário consulta somente seus vínculos ativos e respectivos pares ativos.
- Função invoker `frota_acesso.perfil_no_escopo`: devolve perfil ou NULL; consulta vínculos no banco em vez de depender de claims editáveis ou desatualizadas. Mudanças confirmadas ficam visíveis nas próximas instruções/snapshots, não em transações antigas já iniciadas.

O candidato fica em `supabase/propostas/etapa-6-escopos.sql`, **fora de migrations**, deliberadamente. Não executar em produção. A suíte `tests/escopos.sql` carrega o candidato no PostgreSQL descartável e desfaz a transação, com dados fictícios. Testa permissões diretas, leitura/insert/update com RLS restritiva mesmo diante de uma política permissiva antiga, isolamento, vínculo desativado, tentativa de alterar perfil e revogação. A tabela protegida no teste é artificial; a autorização dos módulos existentes continua igual.

## Mapeamento necessário para adoção real

| Recurso | Identidade/escopo a confirmar |
|---|---|
| Pneus | UID persistente, empresa textual e garagem validada; nome legado não prova vínculo. |
| Veículos e montagens | ID do veículo e par confirmado; conferir empresa e garagem em registros de montagem. |
| Estoque e conferências | Localização, garagem, empresa da contagem e snapshots históricos; não inferir empresa pelo nome da garagem. |
| Coletas/itens | Cabeçalho por garagem e item por empresa/UID; coletas mistas exigem regra explícita. Não expor cabeçalho/total de outro escopo. |
| Sucatas/eventos/históricos | Escopo no instante do fato e autoria; não atribuir todo histórico pela garagem atual do pneu. |
| Financeiro | Empresa da nota e vínculo autorizado dos itens; não inferir garagem de nota com múltiplos itens. |
| Importações, relatórios e views | Escopo de cada linha e agregação; lote misto e registro sem origem comprovada não recebem acesso implícito. |

Não preencher vínculos automaticamente a partir de nomes ou de dados ambíguos. Antes de ativar, mapear os objetos e consumidores reais, revisar todas as RPCs SECURITY DEFINER (que podem ignorar RLS), permissões diretas, triggers, views e transferências entre escopos. Validar leitura e escrita por origem e destino, controle financeiro, isolamento de agregados, migração de usuários e revogação. Não alterar somente as políticas de SELECT: isso não protege a superfície de gravação.

A escolha de um perfil por par é uma proposta técnica para revisão. Combinações de funções dentro de um mesmo par, acesso administrativo global e acesso a registros históricos sem vínculo ainda precisam de regra explícita. A Etapa 6.2 não está concluída até integrar todas as tabelas/RPCs, ensaiar em homologação e validar a migração. Não há alteração de banco real neste incremento.

## Segundo incremento

Veja [ensaio de leitura segregada da frota](etapa-6-leitura-frota.md). A integração inicial utiliza as tabelas de pneus e veículos do schema descartável, com mapeamento explícito e bloqueio de superfícies ainda não segregadas. Não ativar esse ensaio em produção.
