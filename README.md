Projeto feito para automatizar e agilizar processos do dia a dia na minha rotina de trabalho, tudo que está sendo desenvolvido nele eu utilizo planilhas com a extensão AppScript para automatizar,mas estou mesclando um pouco do conhecimento que tenho com a minha rotina de trabalho.

Estrutura do projeto

src/pages/
├── Cadastro/
│ ├── CadastroCarros.jsx
│ ├── CadastroPneus.jsx
│ ├── Pesquisa.jsx
├── Calibragem/
│ ├── Calibragem.jsx
│ ├── Atualizar.jsx

│ ├── Grafico.jsx
│ ├── Historico.jsx

│ ├── Imprimir.jsx

├── Carros/
│ ├── CarrosInfo.jsx

├── Components/
│ ├── CarrosInfo.jsx

│ ├── CardNavegacao.jsx

│ ├── GraficoGenerico.jsx

│ ├── Header.jsx

│ ├── Sidebar.jsx

│ ├── TabelaGenerica.jsx

├── Equipamentos/
│ ├── Equipamentos.jsx

├── Home/
│ ├── Home.jsx
├── Movimentacoes/
│ ├── Atualizar.jsx

│ ├── Grafico.jsx

│ ├── Historico.jsx

│ ├── Movimentacoes.jsx

├── NumeroFogo/
│ ├── NumeroFogo.jsx

├── Pneus/
│ ├── PneusInfo.jsx
├── Reformadora/

│ ├── components/

│ ├── ├── CabecalhoColeta.jsx

│ ├── ├── ResumoColeta.jsx

│ ├── ├── TabelaPneus.jsx

│ ├── hooks/

│ ├── ├── useColeta.js

│ ├── utils/

│ ├── ├── formatadores.js

│ ├── ├── validacoes.js
│ ├── ReformadoraHome.jsx
│ ├── Coleta.jsx

│ ├── ColetaFeitas.jsx

│ ├── DadosImportantes.jsx

│ ├── HistoricoPneusRef.jsx

│ ├── PneusEntregues.jsx

│ ├── PneusNaReformadora.jsx

├── router/
│ ├── routes.jsx

## Autenticação e homologação

A aplicação usa Supabase Auth com e-mail e senha. No projeto de homologação,
provisione as contas pelo painel ou pela API administrativa. Configure
`app_metadata.frota_perfil` como `consulta` ou `operador` no servidor. Uma
conta sem perfil fica bloqueada até a liberação. O marcador booleano legado
`app_metadata.frota_operador` continua aceito. Após mudar o perfil, renove a
sessão para receber o JWT atualizado.

Os dois perfis leem a frota inteira. Esta versão pressupõe um ambiente interno
com um único escopo de acesso. Para segregar empresas ou garagens, defina os
vínculos e acrescente políticas por linha antes de liberar essas contas.
As operações de cadastro, auditoria e recapagem exigem o perfil operador.

Use `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` do projeto de homologação.
A chave administrativa nunca deve ser colocada em variáveis `VITE_*`.
Aplique `supabase/migrations/202611280001_acesso_frota.sql` primeiro a uma
cópia de homologação com as tabelas, views, funções legadas e sequências existentes. A migração pressupõe
PostgreSQL 15 ou superior e é transacional. Se faltar algum objeto esperado,
corrija a diferença de schema antes de aplicar a migração.

Antes da publicação, confira permissões, políticas preexistentes, sequências
ligadas às tabelas, views e funções de API, incluindo o acesso das integrações
legadas. A migração restringe as duas views agregadas e retira o acesso de
cliente às três RPCs legadas com `SECURITY DEFINER`, preservando a execução
para `service_role`. Migre consumidores dessas RPCs para consultas de sessão
ou integrações de backend autorizadas antes da troca. A inserção existente
em `frota_registros` mantém os privilégios por coluna e exige a autoria da sessão.
A inserção em `pneus_limpeza` permanece disponível para operadores.
Valide com uma conta de cada perfil e confirme a recusa de uma chamada
anônima, leitura autorizada, cadastro e edição de um pneu de teste e os fluxos
de inventário e recapagem. Coordene a ativação da migração com a entrega da
versão autenticada para evitar interrupção do frontend antigo.

O teste SQL usa PostgreSQL descartável, conforme o workflow
`verificar-frota.yml`. A demonstração no menu usa dados locais no navegador.
Os históricos operacionais mantêm as consultas atuais. O formulário
experimental de operações do PR original fica disponível na demonstração.

O envio de coleta depende da RPC `registrar_coleta_frota_v2`, instalada pela
mesma migração. Ela grava cabeçalho, itens e pneus numa única transação usando
o índice único existente em `("Emp", "Nr Pneu")` e preserva UIDs legados.
Em homologação, verifique o comportamento do gatilho de estoque, chaves
estrangeiras, histórico e integrações OCR. Códigos de empresa são texto:
`27` e `027` existem no esquema real e permanecem distintos. Os itens da
coleta continuam guardando apenas o número de fogo, conforme o esquema atual;
use o par empresa/fogo ao atualizar o cadastro de pneus.

## Configuração e consolidação técnica (Lote 24)

Para desenvolvimento, use Node.js 24 e `npm ci`. Configure as variáveis de
`.env.example` no ambiente autorizado; use apenas a chave pública anon ou
publishable, nunca service_role ou secret. O build e o cliente verificam o tipo
de chave e a URL. Não publique novas configurações locais. A retirada do
`.env` já rastreado exige confirmação das variáveis no ambiente de publicação.

Validação: `npm run lint`, `node --test tests/*.test.mjs`, `npm run build`.
O workflow também executa o teste SQL de permissões em PostgreSQL descartável.
Veja [Lote 24](docs/seguranca-consolidacao-lote-24.md) para auditoria, limites e
pendências; não execute migrações históricas em produção automaticamente.
