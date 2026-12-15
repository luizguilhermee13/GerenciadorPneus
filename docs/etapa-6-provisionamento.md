# Etapa 6.3 — Provisionamento confiável

Candidato exclusivamente para CI descartável. Não aplicar em produção. Papel SQL NOLOGIN dedicado, sem atribuição aos papéis anon, authenticated ou service_role. Somente EXECUTE da função privada e USAGE do schema; nenhum grant direto às tabelas privadas. Não há RPC pública. O futuro backend precisará de identidade de conexão própria, controlada fora do navegador e sem compartilhamento de senha ou chave. Não foi criada conexão real.

A função recebe UUID da conta Auth existente, par confirmado, ação, revisões esperadas de habilitação e vínculo, referência de chamado e motivo. Habilitar apenas autoriza o administrador local a atribuir perfil; não cria nem reativa vínculo. Desabilitar revoga vínculo na mesma transação. Ação administrativa explícita permite bootstrap ou recuperação, com registro de antes/depois. Não permite desabilitar o último administrador ativo do par pelo fluxo controlado. A garantia não cobre ações diretas do proprietário, exclusão externa de contas Auth ou desativação de escopo; esses caminhos precisam de governança e teste separado. Trilha registra session_user da conexão e referência de chamado; o backend ainda deverá autenticar o responsável humano e validar a referência. UUID e revisões evitam repetição e sobrescrita desatualizada. Locks do escopo coordenam com operações existentes.

Os testes simulam bootstrap, habilitação sem privilégio, atribuição por administrador local, revogação isolada, reabilitação sem reativação, proteção do último administrador, revisão obsoleta, grants e rollback por falha de auditoria. Criação/convite de conta pelo Auth Admin API e revogação de sessões globais ainda não estão implementados; a autorização do candidato usa vínculo vigente, não claims legados. Não se altera Auth real nem se escreve diretamente em auth.users fora da fixture. Antes de ativar: definir backend, aprovação administrativa externa, auditoria global, proteção de credenciais, teste Auth/PostgREST e multi-sessão, owners/grants/advisors e inventário do ambiente real.

## Auditoria central

Veja [consulta central segregada](etapa-6-auditoria.md).
