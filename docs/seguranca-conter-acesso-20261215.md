# Contenção inicial de acesso — 15/12/2026

Projeto autorizado: ControlePneus-Frota. Nenhum outro projeto deve receber esta migração.

Migração remota registrada: 20261215205328_conter_acesso_anonimo_frota. O SQL correspondente está em supabase/migrations. Não reaplicar indiscriminadamente nem executar outras propostas automaticamente.

Evidências do catálogo antes/depois: 11 relações públicas com grants anônimos passaram a zero; 8 funções com EXECUTE anônimo passaram a zero. As 14 relações mantêm grant de SELECT para authenticated; 9 funções mantêm EXECUTE para authenticated. Contagens antes/depois: 7093 pneus e 544 veículos.

Limites: RLS continua habilitada em apenas 3 das 12 tabelas; ainda há permissões amplas para authenticated. Grants não garantem acesso efetivo via RLS. Não foram testados login real, integrações anônimas externas, Storage, políticas por perfil ou escopo, acesso por JWT anônimo autenticado, nem o fluxo completo no navegador. A revogação de anon pode afetar consumidores externos que dependiam de acesso sem login. Não restaurar grants públicos como solução automática.

Próxima etapa: revisar papéis de aplicação, políticas e dependências das funções, ensaiar RLS e segregação em ambiente descartável, validar esquema real e compatibilidade com o PR #4. O banco do outro projeto não deve ser utilizado.

A consulta de auditoria em docs/auditoria-acesso-atual.sql permite repetir a verificação sem modificar registros.
