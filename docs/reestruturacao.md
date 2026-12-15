# Diagnóstico e etapas

Base de desenvolvimento: main com o PR #1 integrado. A planilha Essa Aqui.xlsx
foi lida somente como referência. A aba DashBoard tem resultados #REF! em
fórmulas antigas; a implementação usa as regras de contagem, sem copiar valores.
Conferência Pneus compara totais por categoria e data; Controle Localização
Pneus usa empresa, fogo e campos de localização. Histórico Calibragem separa
15 e 30 dias. Códigos da planilha são texto quando identificam um pneu.

| Funcionalidade | Diagnóstico antes da etapa 1 |
|---|---|
| Sessão, consulta/operador e RLS | Existente; a aplicação em produção depende da migração do PR #1 |
| Cadastro e pesquisa de pneus | Existente e testado em homologação local |
| Dashboard e gráficos | Existente, mas necessita melhoria; posição de montagem não comprova vínculo com veículo |
| Estoque e localização | Parcialmente implementados; filtro fixo e sem relatório físico |
| Inventário de posições por veículo | Existente; distinto de conferência física de estoque |
| Conferências por garagem, medida e categoria | Não implementadas; dependem de tabelas para configuração e snapshots |
| Sulcos por pneu e filtros básicos | Parcialmente implementados; falta histórico e vínculo com veículo/posição |
| Calibragem | Histórico parcial; detalhe por posição e pressão depende de schema |
| Frota | Consulta existente; cadastro, detalhes e vínculos precisam de desenvolvimento |
| Movimentações e KM | Históricos parciais; demonstração local distinta das operações reais |
| Reformadora | Envio/retorno existentes; histórico por empresa e indicadores anuais precisam de melhoria |
| Sucatas | Triagem parcial; baixa, motivos e histórico dependem de schema |
| Custos | Não implementado; depende de schema |
| CSV/Excel | Não implementado; etapa 1 inclui apenas exportação do relatório de conferência |

## Homologação da etapa 1

Aplique a migração da etapa 1 depois de validar a migração do PR #1.
Em Estoque e Inventário, um operador pode cadastrar localizações e regras exatas
de categoria, com valores alternativos separados por `|`. As primeiras regras que correspondem ao registro vencem (menor
prioridade numérica primeiro; desempate por nome). As regras são exemplos
genéricos editáveis e a coluna Sem classificação expõe casos que não casam.

Uma conferência cobre uma localização configurada, uma garagem e uma medida.
O saldo usa igualdade normalizada (maiúsculas e sem espaços nas extremidades).
A aplicação exige uma contagem explícita por categoria, inclusive zeros. Ao
confirmar, o banco recalcula o saldo e rejeita uma revisão que divergiu da
prévia. O histórico guarda nomes e quantidades como eram no momento da gravação.
A conferência não corrige o estoque automaticamente.

Na implantação, teste com áreas que usam nomes diferentes dos cadastros iniciais.
Valide o mapeamento com a borracharia. O indicador CORE aguarda um campo
estruturado. Indicadores de calibragem usam o cadastro atual e a data mais
recente por veículo ativo. Etapas posteriores devem confirmar os estados
operacionais e adicionar posição/pressão, detalhes de frota, movimentação
transacional, empresa nos itens de coleta, sucatas, custos e importações.

## Preview da Etapa 1

O preview da branch `feat/etapa-1-gestao-pneus` na Vercel usa uma fonte local
de dados fictícios e perfis de demonstração. Para reproduzir no computador,
execute `npm run dev -- --mode estoque-preview`. A compilação de produção
não inclui os dados nem a entrada de demonstração.

Entre como operador e abra **Estoque e inventário**. Selecione **Estoque**,
informe **Garagem Demo** e **275/80R22,5** e consulte o saldo. A categoria
**Novos** tem dois pneus no sistema. Informe 1 para ver uma falta, 2 para
conferir sem divergência ou 3 para ver uma sobra. Preencha também as demais
categorias, inclusive zeros. Grave, veja o histórico e exporte o CSV.
Use **Sair** e entre como consulta para confirmar as restrições visualmente.
Recarregar a página descarta toda a sessão e as mudanças do preview.

O preview serve à revisão visual e funcional. As políticas e as transações
SQL devem ser verificadas em PostgreSQL/Supabase de homologação.

## Ajustes da Etapa 1 e Etapa 2

- A conferência seleciona uma localização cadastrada, uma garagem e uma medida.
  Situação tem precedência sobre vida, posição e localização sem sobrescrever
  esses campos. O token de configuração `@REFORMA` na regra de vida reconhece
  `R1`, `R2`, `7REF` e demais números positivos. Regras personalizadas
  permanecem intactas. A justificativa por divergência é opcional, aparece no
  histórico/CSV e não produz ajuste no cadastro.
- A Etapa 2 registra montagens confirmadas por UID, com uma posição por pneu e
  sem compartilhamento de posição pelo mesmo veículo. As posições iniciais
  (DD, DE, TDE, TDI, TEE e TEI) vêm da planilha e devem ser revisadas para
  veículos com outros arranjos. A identificação para gravar usa empresa e
  número de fogo como texto e preserva zeros. Instalação, retirada, atualização
  do cadastro e evento de rastreio usam uma transação.
- Sulco e calibragem usam a posição montada, registram data e responsável e
  preservam histórico. Sulco conta cada montagem, mesmo com medidas iguais.
  A retirada escreve o destino e a garagem escolhidos no cadastro, sem
  inferir situação ou vida. O cadastro antigo não pode sobrescrever a posição
  ou localização de uma montagem confirmada.
- CORE tem confirmação explícita por pneu e admite ausência de classificação.
  O indicador só conta CORE confirmado em posições confirmadas. O snapshot
  auditado não tem um campo confiável para CORE. A planilha contém “Pneu
  Correção”, mas seus dados não foram importados.
- O snapshot auditado da frota tem `carros.status` e `carros.uso`, sem campo
  comprovado equivalente à coluna **Operante** da planilha. As faixas 0–15,
  16–30 e acima de 30 dias usam os carros com status cadastral ATIVO e não
  são apresentadas como porcentagem de frota operante. Falta confirmar
  também presença física na garagem, que é diferente da garagem cadastrada.
- Montagens e eventos anteriores não são reconstruídos: `pneus.posicao`
  não contém o veículo; `movimentacoes` não identifica a empresa em seus
  registros. Valide o primeiro vínculo com a equipe. As consultas legadas
  permanecem acessíveis pelos links de histórico anterior. Revise integrações
  legadas que alteram a posição e mantenha a escrita de montagens no novo módulo.
- Aplique em homologação, na ordem, a migração de acesso, de conferência,
  `202611290002_regras_conferencia.sql` e `202611290003_operacao_pneus.sql`.
  Nenhuma introduz registros históricos da planilha. Use uma cópia do esquema
  real para confirmar gatilhos legados e permissões de cada integração.

### Teste no preview fictício

Entre como operador e abra **Frota → DEMO-1001**. Instale o pneu
`DEMO / 00001` em **TDE**. Registre sulco (por exemplo, 6,5 mm) e
calibragem (95 → 110 PSI). Clique no pneu para abrir o rastreio e descrevê-lo
como CORE. Volte ao veículo e retire o pneu para **Estoque**, **Garagem Demo**.
Confira o histórico e os resumos de sulco, calibragem, movimentações e CORE.
No estoque, informe uma contagem diferente e preencha a justificativa,
grave e confira o histórico ou CSV. O perfil de consulta visualiza resultados
sem registrar operações. Recarregar a página restaura a demonstração.

## Etapa 3 — coletas e sucateamento

- As novas coletas guardam UID e empresa de cada pneu em transação. Seus itens
  vinculados podem ser abertos no rastreio individual. Itens antigos continuam
  visíveis, com empresa não identificada. O mesmo número de fogo pode existir
  em empresas diferentes, por isso não há associação retroativa automática.
- Sucateamento tem filas de análise, baixa pendente e baixados. Registre primeiro
  o pneu, depois aprove com motivo cadastrado e confirme a baixa. A baixa muda
  a situação para `SUCATA` sem excluir cadastro ou históricos. É bloqueada
  para posições de montagem e coletas abertas com vínculo confirmado; o bloqueio
  também impede instalar ou enviar novamente um pneu já baixado.
- Confirme manualmente se existem coletas antigas não vinculadas antes da baixa.
  A quantidade de reformas confirmadas na ficha cobre apenas itens entregues
  vinculados com serviço REFORMA. A vida cadastrada é mantida sem limite de R4.
  O anexo opcional aceita uma URL HTTPS acessível aos operadores; não há upload.
- Os indicadores de baixas agrupam por vida, marca, medida, motivo, região,
  mês/ano e quilometragem em faixas de 10 mil km. A lista mostra até 20 grupos.
- Aplique em homologação as migrações `202611300001_rastreio_coletas.sql`
  e `202611300002_sucateamento.sql` após as etapas anteriores. Cadastre os
  códigos de motivo adotados pela operação antes de abrir o módulo para uso.
  Valide regras de autorização da baixa, mapeamento de motivos e tratamento de
  coletas sem empresa. O catálogo de motivos real não é importado da planilha.

No preview, em **Sucateamento**, envie `DEMO / 00003` para análise. Abra a
ficha, aprove com `DEMO-01` e confirme a baixa. O rastreio mostra a coleta
fictícia anterior e a ficha. Para testar novo envio manual, em **Reformadora**
use outro pneu fictício, por exemplo `DEMO / 00002`. OCR fica desativado no
preview.

## Etapa 4 — custos, importações e relatórios

| Etapa | Entregas preservadas e verificadas |
|---|---|
| 1 | Visão geral, estoque, conferência, categorias, justificativas e histórico |
| 2 | Montagem, retirada, sulco, calibragem, CORE e rastreio por pneu |
| 3 | Coleta transacional e seu vínculo, triagem e baixa de sucata |
| 4 | Notas, parcelas, fornecedores, categorias, importação validada e central de relatórios |

### Regras e decisões de homologação

1. Aplique as migrações anteriores, depois `202611300003_financeiro.sql` e
   `202611300004_importacoes.sql` em uma cópia de homologação. O schema de
   origem já possui cadastro de pneus/veículos, coletas e itens, montagem e
   eventos, mas não notas, parcelas nem auditoria de importação.
2. A identificação fiscal usa empresa, fornecedor, série e número, com texto
   para preservar zeros. Valide com a área financeira se é preciso incluir
   filial/CNPJ emitente, chave NF-e, crédito ou nota cancelada. O sistema
   guarda somente parcelas integralmente pagas e ainda não modela pagamento
   parcial, estorno, desconto, tributos ou conciliação bancária.
3. O banco arredonda o total de cada item para dois dígitos decimais, soma os
   itens e exige igualdade com o total declarado e com as parcelas. A
   distribuição pelo formulário reparte os centavos restantes nas primeiras
   parcelas; vencimentos são informados pelo operador. O dashboard usa data de
   emissão para despesas e situação das parcelas dessas notas para pago e
   em aberto. Vencido é anterior a hoje, e próximo inclui hoje até sete dias
   à frente no calendário de São Paulo. O filtro de categoria não reparte
   parcelas de notas com várias categorias. Médias são custo dividido por
   quantidade faturada na categoria.
4. Um vínculo individual deve apontar para um item entregue da mesma coleta,
   empresa e serviço, no máximo uma vez. Nota consolidada pode vincular só a
   coleta. Custos de coleta operacionais não são somados às notas no
   financeiro. Na mesma coleta e grupo (recapagem ou conserto), uma cobrança
   consolidada bloqueia outra nota do mesmo grupo e não pode ser misturada
   com itens individuais. Valide a política com notas parciais legítimas,
   o tratamento de notas sem vínculo e eventual regra de rateio. CPK segue indisponível: faltam
   custos completos e intervalos rastreáveis de quilômetros do mesmo pneu.
5. A importação é atômica, em lotes de 1 a 500 registros e até 3 MB no
   frontend. Pneus e veículos são somente inseridos. O UID do pneu é preservado
   se informado, caso contrário usa empresa-número de fogo. Montagens e
   históricos não são substituídos. Sulcos/calibragens só aceitam registros
   do dia para posições montadas confirmadas e usam a RPC operacional.
   A planilha financeira inicial aceita uma nota com um item e uma parcela por
   linha, com fornecedor/categoria cadastrados; múltiplos itens/parcelas são
   cadastrados em Custos. Fórmulas em células mapeadas são rejeitadas, e macros
   não são executadas. XLSX preserva texto e máscaras simples de zeros; se os
   zeros já se perderam na origem, solicite o arquivo com os códigos em texto.
6. Relatórios usam a sessão e RLS. A tela divide a visualização em páginas,
   enquanto CSV, XLSX e impressão/PDF do navegador usam todo o recorte
   consultado. Caminhos de leitura paginam por chave; nenhuma chave
   administrativa está no frontend. Campos legados sem empresa/garagem só
   aparecem onde o filtro permite. Fórmulas são neutralizadas em texto
   exportado. Para muito volume, filtre antes de imprimir.
7. Confirme antes da implantação se custos precisam de perfil financeiro
   separado ou segregação por empresa. A política atual é a mesma da frota:
   Consulta lê os dados autorizados do projeto inteiro e Operador registra;
   usuários sem perfil não têm acesso. Valide acessos, integridade dos dados
   legados e o impacto em integrações com permissões reais em homologação.

### Testes no preview

- **Custos:** entre como operador, cadastre um fornecedor e lance uma nota
  fictícia com dois itens de R$ 60 e R$ 40. Declare R$ 100, crie duas
  parcelas, distribua os valores e grave. Abra a nota, confirme um pagamento
  com data válida e confira os valores em aberto, pagos e por categoria.
  Para verificar vínculo, a coleta fictícia `DEMO-01` tem o pneu
  `DEMO / 00003` entregue em reforma.
- **Importações:** baixe o CSV ou o Excel na tela. A aba Inconsistências tem
  duplicidade e campo obrigatório ausente. Valide antes de confirmar. Reenvie
  o CSV importado e confira que aparece duplicidade. A aba Veículos usa um
  prefixo com zeros. Para sulco/calibragem, use a data corrente e uma posição
  existente, por exemplo DEMO / 00006, DEMO-1001, DD.
- **Relatórios:** escolha Custos com pneus ou Histórico individual, aplique
  filtros e gere o relatório. Compare CSV, Excel e impressão com o total de
  registros. Entre como Consulta e confirme leitura/exportação sem botões de
  gravação. Os dados do preview são fictícios e reiniciam ao recarregar.
