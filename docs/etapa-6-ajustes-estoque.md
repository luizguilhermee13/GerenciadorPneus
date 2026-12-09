# Etapas 6.2 e 6.5 — Candidato de ajustes de estoque

Ensaio exclusivo do PostgreSQL descartável. Não aplicar em produção. Um ajuste corrige a localização de um pneu cadastrado dentro do mesmo par. Não cria, exclui, baixa, transfere ou altera vida/status. Somente locais explicitamente habilitados no catálogo privado, com posição ESTOQUE ou localização confirmada.

Operador ativo solicita com motivo e conferência do par, divergência líquida compatível e medida correspondente. O banco verifica saldo atual, identidade, montagem, sucata e coleta aberta (inclusive identidade legada ambígua por fogo). Não altera estoque na solicitação. Supervisor ativo diferente do solicitante decide; mudança de perfil não permite autoaprovação. Aprovação revalida saldo, estado do pneu e configuração original. Alteração e decisão com antes/depois, autores, motivo e horário são atômicas. Rejeição não modifica cadastro. Reenvio idêntico é idempotente. Apenas uma solicitação pendente por pneu. RLS restringe fila ao supervisor do par ou ao próprio operador. Sem grants diretos de escrita.

A divergência agregada é evidência contextual, não prova de identidade física ou de categoria: supervisor deve confirmar fisicamente o pneu. Esta proposta é conservadora e não corrige todas as divergências. Mudança de saldo exige nova conferência; não aplica lote automaticamente. Não habilitar locais de manutenção ou sucata como destino de ajuste. Provisionamento e versionamento do catálogo, tratamento de alterações que retornem ao estado anterior (ABA), reversão e trilha de auditoria global ainda pendentes.

Núcleos SECURITY DEFINER privados verificam auth.uid e vínculo ativo; wrappers públicos invoker. Schema privado não exposto. Testes SQL com rollback cobrem criação, reenvio, escopo, perfis, duplicidade, saldo alterado, autoaprovação após mudança de perfil, aprovação/rejeição e revogação. Locks de escopo e pneu seguem protocolo anterior; teste concorrente multi-sessão e revisão de proprietários, advisors e Auth/PostgREST ainda necessários. Frontend e migrations vigentes preservados.

## Transferências

Veja [transferências segregadas](etapa-6-transferencias.md). Operação separada, com vínculo ativo nas duas garagens, histórico preservado e gravação atômica.
