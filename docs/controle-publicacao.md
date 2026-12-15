# Controle de publicação e homologação

## Candidato aprovado em CI

- Branch: `feat/etapa-1-gestao-pneus`.
- Commit: `0c58987c54869608ca817c06e5f782c460a0c9d2`.
- [GitHub Actions aprovado](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/49430808392).
- [PR #4](https://github.com/luizguilhermee13/GerenciadorPneus/pull/4): integração ainda pendente.

A aprovação de CI valida os ensaios automatizados, não a compatibilidade com o banco produtivo hospedado. Não executar propostas ou migrações remotamente apenas com base no resultado da compilação.

## Critérios para integração

- [ ] Identificar projeto Supabase de homologação distinto do produtivo.
- [ ] Revisar diferenças de esquema e permissões e preparar migrações compatíveis.
- [ ] Validar autenticação, escopos, fluxos críticos e recuperação com dados de teste.
- [ ] Conferir a integração com os commits exclusivos da main e validar o build resultante.
- [ ] Registrar aceite e plano de publicação e rollback.

Este registro não ativa módulos, modifica o banco nem autoriza migrações. O candidato permanece na branch indicada até que os critérios de integração sejam atendidos.
