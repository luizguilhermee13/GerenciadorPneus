# Revisão técnica — Etapa 5

## Correções

- O retorno da reformadora usava atualizações separadas e podia gravar parte do
  lote. A RPC agora valida perfil, data, destino, estado e autoria em transação.
  As operações concorrentes travam linhas em ordem estável. A escrita direta
  fica restrita às correções legadas de DOT e fogo; fogo de item vinculado
  continua protegido. A coleta aberta por UID tem índice único parcial.
- Listas da reformadora usavam o limite padrão da API. A leitura por cursor
  passa a carregar o recorte completo. Os indicadores pedem apenas as colunas
  usadas, consultam os três recortes em paralelo e agregam a evolução em uma
  passagem. A função pura fica em `src/pages/Reformadora/indicadores.js`.
- Conferências e relatórios compartilham o exportador que neutraliza texto
  interpretável como fórmula. A navegação compartilhada ganhou pular para o
  conteúdo, foco visível, Escape no menu móvel e respeito à preferência por
  movimento reduzido. Telas antigas mantiveram seus fluxos.
- O cliente Axios legado e três dependências sem referência foram removidos.
  Dependências restantes foram atualizadas com correções compatíveis. O
  build recusa chaves Supabase administrativas em `VITE_SUPABASE_ANON_KEY`.
  As configurações reais saíram da árvore corrente do Git. O preview usa
  dados fictícios; o build real depende do ambiente, com mensagem de erro
  visível se a configuração de conexão estiver ausente.

## Medições e testes

- Calibragem saiu de três fluxos de paginação no navegador para uma RPC. A
  fixture de 5.000 veículos ativos e 15.000 registros legados teve cerca de
  2.235.000 bytes de projeções JSON contra 81 bytes do resultado agregado.
  A projeção não mede compressão, tempo de rede ou o catálogo de produção.
  O teste confirmou os três grupos de idade. Foram adicionados índices
  alinhados às datas por veículo e ao tipo de evento.
- A evolução da reformadora passou de uma varredura por dia/mês para uma
  passagem por recorte. Um teste de 6.200 itens confirma a contagem.
- O chunk Excel permaneceu adiado e ficou perto de 937 kB minificados
  (271 kB gzip), contra cerca de 939 kB antes. A diferença é pequena. Mantivemos
  a biblioteca para preservar datas e máscaras simples de zeros. Uma troca
  exige comparar arquivos reais e custo total de leitura/escrita.
- `npm audit` após a atualização retornou zero alertas conhecidos no
  registry consultado. O ponto de partida registrava 17 alertas em
  `npm audit --omit=dev`. Esses resultados são do momento da execução.
- A base SQL descartável usa PostgreSQL 16 com os campos relevantes da
  auditoria. Os testes em PostgREST local, JWTs fictícios, SQL e Chromium
  demonstrativo não equivalem a testar Supabase Auth, gatilhos e integrações
  no projeto de homologação do usuário.

## Pendências priorizadas

| Peso | Pendência |
|---|---|
| Crítica | Confirmar a exposição anônima no catálogo vigente, ensaiar e autorizar a contenção. A evidência anterior não prova o estado de hoje. |
| Alta | Montar homologação separada, validar permissões reais de tabelas/views/RPC, integrações legadas, backup/reversão e atualizar variáveis da Vercel antes da mudança. |
| Alta | Inventariar os consumidores de INSERT direto em coletas/itens e os campos editáveis do cadastro. Confirmar se podem ser movidos a RPCs e grants restritos por coluna. |
| Alta | Aprovar segregação por empresa/garagem e quais pessoas podem ver finanças, autorizar baixa e administrar perfis. A Etapa 5 mantém a política existente. |
| Alta | Resolver classificação de frota operante, CORE disponível, custeio por intervalo de quilometragem e vínculos legados ambíguos com fatos verificáveis. |
| Média | Separar visualizações maiores remanescentes (painel da reformadora, envio, inventário) em seções nas próximas revisões. A padronização compartilhada não reescreve telas antigas. |
| Média | Adotar paginação renderizada por recorte no financeiro e catálogos grandes, e comparar tempos em homologação. As leituras já não truncam na primeira página, mas agregações do financeiro ainda usam memória do navegador. |
| Média | Validar arquivos Transnet e requisitos de importação histórica e fiscal detalhada antes de expandir os formatos. |
| Baixa | Avaliar alternativas menores para XLSX, gestos móveis específicos e testes automatizados adicionais de acessibilidade. |

## Importação — formatos que precisam de validação

Os limites atuais de até 500 registros e 3 MB deixam o lote atômico e
revisável. Para volumes maiores, ensaie filas com pré-validação, lotes
independentes, idempotência e resumo explícito do que foi gravado. Evite
divisão silenciosa e marque cada linha rejeitada.

Para notas com vários itens/parcelas, a tela já é suportada. Antes de
implementar importação agrupada, obtenha exemplos fictícios ou anonimizados
com identificação da nota, empresa, fornecedor, emissão, serviço, item e
chave/ordem das parcelas, inclusive cabeçalhos repetidos e arredondamento.
Medições históricas ainda precisam de datas confiáveis e do histórico de
montagem na data; não devem sobrescrever o sulco atual.

Para Transnet, envie amostras com cabeçalhos reais para cadastro de pneus,
veículos, sulco, calibragem e notas. Inclua delimitadores e codificação do CSV,
máscaras XLSX, formato de data, unidade monetária e de pressão, códigos com
zero à esquerda, UIDs existentes, combinações repetidas, valores vazios e
um exemplo de situação/posição protegida. Um mapa reutilizável deve ser
versionado por tipo de relatório e revisado quando os cabeçalhos mudarem.
Hoje o fluxo sugere aliases reconhecidos, permite ajuste manual e exporta
inconsistências. Ainda não persiste mapas personalizados.

## Prontidão

- **Demonstração** pronta para revisão com dados fictícios.
- **Homologação** código, migrações e roteiro preparados. A validação num
  Supabase separado ainda está pendente.
- **Produção** aguarda auditoria, contenção autorizada, validação dos
  perfis e integrações, ensaio de reversão e sua autorização explícita.
