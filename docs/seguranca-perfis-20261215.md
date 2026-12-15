# Lote 16 — RLS e perfis legados (15/12/2026)
Projeto autorizado: ControlePneus-Frota. Não aplicar em outro projeto.
Migração registrada no Supabase: 20261215205822_proteger_perfis_legados_frota.

- RLS: 12 de 12 tabelas (antes 3). Nove tabelas operacionais permitem leitura a Consulta e Operador, e escrita a Operador, dentro dos grants existentes. Três tabelas operacionais anteriormente restritas mantêm política de operador. A política ampla anterior de pneus foi removida. Os perfis usam app_metadata, não user_metadata; contas anônimas e sem perfil ficam bloqueadas. TRUNCATE foi retirado de authenticated nas nove tabelas.
- Duas views e três funções de indicadores agora respeitam privilégios do invocador e RLS; nenhuma função pública permanece SECURITY DEFINER.
- A migração passou pelas verificações SQL com claims sintéticos na mesma transação: leitura de Consulta, bloqueio SELECT FOR UPDATE para Consulta, rejeição de conta sem perfil com metadados de usuário manipulados, rejeição de conta anônima, view/RPC sem acesso a pneus e SELECT FOR UPDATE para Operador legado. Não houve DML de registros nem criação de contas.
- Contagens pós-migração: 7093 pneus e 544 veículos. A única conta real existente tem perfil Operador e flag legada verdadeira.
- Advisors: permanecem 4 alertas de search_path mutável, 14 avisos de descoberta de objetos por GraphQL autenticado e proteção de senha vazada desabilitada. Não equivale a auditoria de segurança completa.

Limites: perfis ainda globais; segregação por empresa/garagem não ativada. A função dashboard_pneus_real_v3 referencia relação legada inexistente e ainda precisa revisão; outras funções antigas referenciam colunas incompatíveis. O teste de bloqueio de linhas não prova todas as operações de escrita. Login real, HTTP, navegador e fluxos completos ainda pendentes; claims podem ficar desatualizados até refresh. Não executar automaticamente a coleção de propostas da etapa 6. Nenhum outro banco alterado.

Referência: https://supabase.com/docs/guides/database/postgres/row-level-security
