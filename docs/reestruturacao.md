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
