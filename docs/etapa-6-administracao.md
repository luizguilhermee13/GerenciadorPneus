# Etapa 6.3 — Administração de vínculos

Candidato de homologação exclusivamente em PostgreSQL descartável. Não aplicar em produção. Administrador ativo lista e gerencia vínculos não administrativos apenas no par confirmado. Uma conta Auth existente deve ser previamente habilitada no par por backend confiável para criação, reativação ou mudança de perfil. Não pesquisa emails globais nem expõe auth.users. Revoga vínculos legados sem habilitação, desde que preserve perfil. Proíbe autoalteração, atribuição de administrador e alteração de outro administrador. O bootstrap e a manutenção de administradores são reservados ao processo confiável; não existe RPC de cliente para isso.

RPCs públicas invoker delegam a funções privadas com checagem explícita de auth.uid e vínculo ativo. Revisão otimista impede alterações com lista antiga; UUID permite reenvio idêntico. Revogação é lógica e preserva histórico; autorização das propostas consulta vínculo atual. Lock exclusivo por par segue protocolo dos escritores anteriores. Trilha privada registra antes/depois, autor, alvo e motivo atomicamente. A consulta meus_vinculos_frota usa RLS e não aceita identidade de terceiros. Listagem administrativa retorna somente UUID, perfil, status, revisão e habilitação do par.

A habilitação não é o mecanismo de revogação de acesso vigente: o backend deve desativar também o vínculo na mesma transação quando retirar habilitação. O provisionamento confiável, criação de contas/convites, revogação global de sessões, recuperação administrativa, proteção de último administrador na manutenção confiável e auditoria global ainda precisam ser implementados. Não altera Auth real, metadados legados ou UI. O perfil atual de produção continua distinto do candidato. Testes cobrem escopo, papéis, autoalteração, revisão, reenvio, revogação, rollback, auditoria e isolamento. Homologação Auth/PostgREST, concorrência, catálogo real, owners/grants e advisors continuam pendentes.

## Provisionamento confiável

Veja [provisionamento e recuperação administrativa](etapa-6-provisionamento.md), candidato privado com papel dedicado e revogação atômica.
