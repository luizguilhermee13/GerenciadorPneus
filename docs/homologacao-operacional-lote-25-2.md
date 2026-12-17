# Lote 25.2 — PostgreSQL descartável

A CI conserva a suíte de acesso inicial e cria outra base local, `frota_operacional_ci`, para aplicar as oito migrações de 15/12 com as respectivas verificações SQL, sem conexão com Supabase. A fixture representa o schema legado mínimo esperado pelos scripts de dezembro; não é dump de produção nem replay cumulativo da migração alternativa de novembro.

- Testes integrados: identidade empresa/fogo, zeros à esquerda, montagem, sulco, retirada, estoque por escopo, idempotência e reenvio divergente, saldo desatualizado, autoria e permissões, coleta com pneu montado e rollback de gravações.
- Concorrência: duas conexões PostgreSQL, posição veicular disputada, espera de lock confirmada por pg_stat_activity, uma montagem/evento e preservação do pneu perdedor.
- As migrações também executam seus testes existentes de sucata, financeiro e importação.
- A fixture usa claims sintéticos e funções legadas mínimas; autenticação HTTP, produção, segregação multiempresa e cobertura completa de todas as corridas continuam pendentes.

Nenhuma migração de negócio ou layout foi alterada; a execução é exclusiva da CI local (127.0.0.1). Se houver regressão, investigar o SQLSTATE e a migração reportada pelo psql, sem aplicar ajustes em produção.
