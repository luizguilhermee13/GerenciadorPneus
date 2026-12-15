# GerenciadorPneus

Sistema interno para rastrear pneus de frotas de ônibus, do estoque à
montagem, recapagem, baixa e controle de custos. O projeto também serve
como referência de estudo da integração entre uma aplicação React e
um banco PostgreSQL com políticas de acesso.

## Executar localmente

Requer Node.js 24 e npm. Docker ou PostgreSQL 16+ é útil para a suíte SQL.

```bash
npm ci
npm run dev -- --mode estoque-preview
```

O modo demonstrativo oferece os perfis Operador e Consulta e dados fictícios
em memória. Recarregar a página restaura o cenário inicial.

Para conectar o aplicativo a uma base de **homologação**, copie
[`.env.example`](.env.example) para `.env.local` e preencha a URL e a chave
publicável ou `anon` desse projeto. Execute `npm run dev` sem o modo de
demonstração. Configure as mesmas variáveis no ambiente de implantação
adequado. Use credenciais administrativas somente em ferramentas de backend.
Para preparar o projeto Supabase, siga o [roteiro de homologação](docs/homologacao.md).

## Arquitetura

| Caminho | Responsabilidade |
|---|---|
| `src/App.jsx` e `src/pages/router/` | Sessão, layout, navegação e carregamento de rotas |
| `src/pages/` | Fluxos e telas organizados por módulo |
| `src/services/` | Cliente Supabase, leitura paginada, importação, exportação e regras compartilhadas |
| `src/preview/` | Adaptador fictício usado somente no build de demonstração |
| `supabase/migrations/` | RLS, grants, índices, validações e transações PostgreSQL |
| `tests/` | Fixtures e testes JavaScript, SQL e de concorrência |
| `public/exemplos/` | Arquivos CSV e XLSX fictícios |

React Router controla a navegação, Supabase Auth gerencia sessão e renovação,
e a API usa a sessão corrente do usuário. A interface esconde ações de escrita
para o perfil de consulta. O banco reaplica os limites independentemente da
interface. As páginas financeiras, operacionais, de importação e relatório são
carregadas conforme a navegação. O suporte XLSX é carregado na primeira ação
que usa Excel. O OCR é uma integração externa separada e fica desativado no
preview fictício.

## Módulos e regras

- **Visão geral e estoque.** Conferência física por localização, garagem,
  medida e categoria. Divergências e justificativas permanecem no histórico,
  sem alterar a quantidade cadastrada.
- **Frota e operação.** Montagens confirmadas por veículo e posição,
  instalação, retirada, sulco, calibragem e classificação CORE explícita.
- **Reformadora e sucateamento.** Envio e retorno transacionais, itens
  vinculados por pneu e fluxo de análise, aprovação e baixa.
- **Custos e dados.** Fornecedores, notas, itens, parcelas, pagamentos,
  arquivos de importação e relatórios paginados com CSV, Excel e impressão.

O [manual e as regras das etapas](docs/reestruturacao.md) descrevem os fluxos.
O [dicionário e a matriz de acesso](docs/seguranca-e-dados.md) registram
fontes, limites de dados e a contenção prioritária.

## Verificações

```bash
npm run lint
npm run build
npm run build -- --mode estoque-preview
node --test tests/importacao.test.mjs
```

A suíte SQL deve rodar em uma base **descartável e vazia**. O
[workflow](.github/workflows/verificar-frota.yml) lista a ordem exata dos
arquivos e executa a regressão e o teste de duas sessões concorrentes. Veja a
[revisão técnica da Etapa 5](docs/revisao-tecnica.md) para métricas e pendências.
