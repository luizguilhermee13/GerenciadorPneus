# Dados, permissões e indicadores

## Dicionário resumido

| Dados | Identidade e campos de referência |
|---|---|
| Pneus | `pneus.uid` é a chave persistente. `"Emp"` + `"Nr Pneu"` é a identidade de negócio em texto. Vida, situação, posição e localização são campos separados. |
| Frota | `carros.id` é o vínculo. Prefixo é texto em `numero_carro`. `status` é cadastral. `garagens` contém garagens cadastradas, sem afirmar presença física. |
| Operação | `pneu_montagens` associa UID, veículo e posição únicos. `pneu_eventos` registra operação, autor e instante. `pneu_classificacoes.core` guarda classificação explícita, e a ausência de linha significa desconhecida. |
| Estoque | `estoque_localizacoes` e `estoque_categorias` definem as regras. `estoque_conferencias` guarda um snapshot por data/local/garagem/medida com saldo, contagem e justificativa. |
| Reformadora | `coletas.id` liga cabeçalho e itens. `itens_coleta.pneu_uid` e `empresa_pneu` identificam itens novos. `recebido_em` e `recebido_por` registram novos retornos. As linhas antigas podem ter valores nulos. |
| Sucateamento | `pneu_motivos_sucata` é o catálogo. `pneu_sucatas` registra um fluxo por UID e preserva os dados do momento da decisão. |
| Financeiro | `fin_fornecedores`, `fin_categorias`, `fin_notas`, `fin_itens` e `fin_parcelas` separam cadastros, fato fiscal e pagamentos. Nota é única por empresa, fornecedor, série e número. Item faturado pode ligar-se uma vez a um item de coleta. |
| Importações | `frota_importacoes` registra lote concluído, tipo, arquivo, contagem, assinatura, autor e data. As linhas da planilha não são arquivadas na tabela. |
| Relatórios legados | `calibragem`, `movimentacoes`, `frota_registros`, `auditoria_inventario` e `equipamentos` mantêm seus campos originais. Históricos sem empresa/posição comprovadas continuam distinguidos. |

## Matriz dos perfis atuais

As migrações implementam a matriz no banco. O estado real do catálogo de
produção deve ser confirmado antes da implantação.

| Funcionalidade | Sem perfil / anônimo | Consulta | Operador |
|---|---|---|---|
| Painéis, históricos e relatórios da frota | Bloqueado | Ler e exportar | Ler e exportar |
| Cadastros, montagem e medições | Bloqueado | Ler | Registrar pelas operações permitidas |
| Conferência e configurações de estoque | Bloqueado | Ler e exportar | Configurar e gravar pelo fluxo validado |
| Coleta e retorno | Bloqueado | Ler | Enviar/receber por RPC. Correção direta apenas de DOT e fogo de item legado |
| Sucateamento | Bloqueado | Ler | Abrir, aprovar e baixar |
| Financeiro e importações | Bloqueado | Ler e exportar | Cadastrar, faturar, pagar e importar |
| Administração de usuários e metadados | Fora da aplicação | Fora da aplicação | Fora da aplicação |

O marcador booleano legado de operador segue aceito. Alterações de perfil
exigem renovar a sessão. Sem aprovação, os perfis continuam com o escopo
interno amplo do PR. Propostas para validação são separar Financeiro, Supervisor
(aprovador de baixa) e Administrador (configuração e perfis) e limitar leitura
e gravação por vínculos de empresa/garagem. Não foram concedidas permissões
novas para esses perfis.

## Auditoria e contenção

A auditoria administrativa anterior mostrou nove tabelas de negócio com RLS
desligado e privilégios anônimos de leitura e escrita. As duas views agregadas
também tinham grants públicos e três funções legadas `SECURITY DEFINER` eram
executáveis por `anon`. Esse é um risco crítico até confirmar se as correções
já estão ativas no catálogo real. A Etapa 5 não repetiu consultas em produção.

1. Em leitura administrativa autorizada, exporte estado de RLS, grants
   efetivos de tabela/coluna/função, opções de views e schemas publicados na
   Data API. Compare com a auditoria anterior e preserve o relatório.
2. Inventarie consumidores anônimos, legados e funções privilegiadas. Valide
   substituições com sessão ou backend autorizado primeiro. A migração de
   acesso remove os grants auditados e aplica `security_invoker` às views.
3. Depois de ensaiar, solicite autorização para ativação coordenada. Verifique
   que a API pública deixa de retornar os objetos protegidos. Teste os perfis
   autorizados e monitore falhas das integrações. A contenção precisa de janela
   própria. Não espere o restante da reforma do sistema para investigar a
   exposição confirmada anteriormente.

RPCs privilegiadas validam perfil e autoria no banco, fixam `search_path` e
qualificam tabelas. A suíte verifica que os objetos auditados da fixture e suas
funções privilegiadas ficam sem execução/leituras anônimas. O retorno usa locks
ordenados, exige item pendente e registra o autor, e o índice novo bloqueia
coleta aberta duplicada para pneus já identificados. O banco continua sendo a
autoridade para chamadas fora da interface. O envio pelo frontend passa pela RPC, mas o envio legado ainda depende de
grants diretos de INSERT para o operador em coletas/itens. Esses grants
permitem criar itens sem vínculo e, portanto, exigem inventário das integrações
antes de migrar para acesso exclusivo por RPC. O cadastro legado de pneus
também tem campos editáveis por operador; o gatilho protege a posição de
montagens confirmadas, mas não substitui um modelo de permissões por campo.
Código fora dos objetos auditados, funções de integrações, RLS real e grants
herdados ainda exigem nova auditoria em homologação.

A chave publicável ou `anon` é a única credencial Supabase aceita pela
configuração Vite. Retirar `.env` da versão atual não limpa commits anteriores.
A chave anteriormente usada é do tipo público. Se uma credencial privilegiada
tiver sido publicada fora dessa revisão, revogue-a e rotacione-a pelo painel.

## Indicadores

| Indicador | Fonte e interpretação |
|---|---|
| Total de pneus | Cadastro `pneus`, inclusive baixados. A posição legada no painel não demonstra uma montagem confirmada. |
| Estoque | Resumo legado considera posição ESTOQUE. Conferências usam configuração de local, garagem, medida e categoria, com prioridade da situação. |
| Instalados e CORE | Montagens confirmadas por UID e posição. CORE em uso exige classificação positiva e montagem. Sem classificação fica separado. CORE disponível exigirá validar o conceito de disponibilidade e os locais envolvidos. |
| Reformadora | Itens com estado NA REFORMADORA. Itens antigos não permitem deduplicação confiável por empresa/fogo. Retornos classificados por data de entrega. |
| Sucateados | Baixas confirmadas em `pneu_sucatas`; o cadastro legado rotulado como sucata não prova que houve baixa pelo fluxo atual. |
| Sulcos | Distribuição das montagens confirmadas em `pneus.sulco_atual`. Cada posição conta um pneu, mesmo com valor igual. Medição ausente não entra como zero. |
| Calibragem | Última data não futura de registro legado ou novo, para veículos com status cadastral ATIVO. Faixas 0–15, 16–30, acima de 30 e sem registro. Estado operante ainda não comprovado. |
| Divergências | Físico menos sistema por linha de um snapshot. Faltas e sobras não são compensadas entre categorias. |
| Custos | Soma dos itens da nota por emissão, sem repetir valores de coleta. Parcelas definem pago/a pagar. A média divide o custo pela quantidade faturada. Sem quantidade, não há média; sem custo e km correspondentes, CPK permanece indisponível. |
