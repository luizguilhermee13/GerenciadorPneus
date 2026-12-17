# Lote 25 — primeira etapa de homologação operacional

Testes de contratos JavaScript entre movimentações, calibragem, inventário e quilometragem, com identificadores textuais e reenvios divergentes. A CI passa a descobrir todos os arquivos *.test.mjs em tests. Não são testes de integração real com PostgreSQL ou navegador.

Pendências: ampliar fixture SQL para as migrações posteriores, testar concorrência de montagem, cadastro de veículos, autenticação real e rollback integrado em ambiente descartável. Não executar migrations em produção. Nenhuma alteração funcional ou de layout nesta etapa.
