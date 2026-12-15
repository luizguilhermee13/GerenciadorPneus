# Etapa 6 — Encerramento demonstrativo e critérios de homologação

## Decisão atual: NÃO ativar em produção

Referência validada: commit `6b9f254f81d05d4b30b576f2fe85596cc3c1e1a1`, [CI #52](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/48444579976), Vercel aprovado. As evidências abaixo se referem a essa revisão; o commit que introduz este checklist e o teste de isolamento de build exige nova CI. Não confundir build verde com autorização de mudança de banco.

## Evidências disponíveis

| Frente | Evidência de desenvolvimento | Limite |
|---|---|---|
| 6.1 permissões | testes/permissoes.test.mjs | produção mantém Consulta/Operador |
| 6.2 segregação | 22 propostas cumulativas e testes SQL por módulo | dados artificiais; contratos legados não adaptados integralmente |
| 6.3 administração | ensaios de vínculos, provisionamento e revogação | não cria contas Auth reais |
| 6.4 auditoria | consulta segregada e testes de trilha | não garante retenção imutável frente ao administrador do banco |
| 6.5 decisões | ajuste, sucata, medição e estorno testados em SQL | validar regras de negócio com responsáveis |
| 6.6 frontend | oito abas em /etapa-6 e testes unitários | simulador sem persistência, não substitui telas produtivas |
| 6.7 segurança | catálogo cumulativo, testes de navegador desktop/mobile e dez disputas SQL reais | fixture PostgreSQL 16, não Supabase Auth/PostgREST reais |

Novo controle de CI: manifesto e JS dos builds real e preview, marcadores do simulador ausentes no real, cliente real ausente no preview, canários fictícios de configuração não incorporados ao preview. Não equivale a scanner universal de segredos.

## Portões obrigatórios antes de homologar

Todos os itens abaixo permanecem ABERTOS até evidência explícita. Não marcar concluído por existir código ou documentação.

- [ ] Autorizar auditoria somente leitura do projeto atual. Confirmar schemas publicados, grants por coluna, políticas, funções, views, storage, integrações e exposição anônima anteriormente identificada; priorizar plano de contenção independente da Etapa 6.
- [ ] Criar/identificar projeto Supabase exclusivo de homologação, diferente do produtivo. Confirmar URL e referência do projeto antes de qualquer comando. Usar contas e dados sintéticos ou anonimizados autorizados. Não copiar credenciais, JWTs, usuários ou dados pessoais sem necessidade.
- [ ] Inventariar esquema real, dependências, tipos, triggers, funções legadas e extensões. Comparar com fixture. Revisar com advisors de segurança e desempenho no projeto autorizado.
- [ ] Reconciliar empresas e garagens por identificador confirmado, sem equiparar 027 e 27 ou inferir pelo nome. Mapear pneus, veículos, eventos, conferências, coletas, sucatas, importações e financeiro; separar registros ambíguos. Comparar totais e exceções antes/depois.
- [ ] Revisar conteúdo de snapshots, observações, colunas legadas, fotos/Storage, auditoria e justificativas de correção. Definir minimização e visibilidade por papel; não liberar JSON histórico indiscriminadamente.
- [ ] Aprovar matriz de perfis, separação de funções, regra de estorno com decisor distinto do pagador e solicitante, regras de recapagem/vida, coleta recusada e reversão limitada de importações. Proibir exclusão física de cadastro real sem aprovação.
- [ ] Converter propostas em migrações próprias para o esquema homologatório após revisão de dependências, privilégios e políticas. Não executar os arquivos de propostas diretamente em produção: revogam acessos legados e podem interromper telas.
- [ ] Adaptar todas as consultas, gravações, relatórios e exportações das telas existentes aos contratos segregados; substituir consultas demo_* por projeções reais autorizadas. Eliminar caminhos legados incompatíveis antes de liberar os novos perfis.
- [ ] Provisionar contas Auth de teste e validar backend confiável de gestão de acesso, recuperação administrativa e revogação de sessão. Nenhuma service_role/secret no frontend. Manter frota_acesso fora dos schemas expostos.
- [ ] Testar via HTTP/PostgREST com JWTs reais de homologação: 5 perfis, conta sem vínculo, metadados alterados, revogação, múltiplos pares, acesso direto, RPC antigas, operações de escrita, aprovação independente, histórico e retorno de erros.
- [ ] Testar volumes representativos, paginação, EXPLAIN, concorrência em transferências, importações e reformadora, recuperação de falhas e integração com fluxos externos. Validar telas em dispositivos reais.
- [ ] Executar ensaio de backup/restauração e plano de recuperação com métricas e responsáveis. Não restaurar cegamente um backup por cima de operações mais recentes.
- [ ] Registrar aceite funcional e técnico por responsável, versão exata do código/SQL, resultados e critérios de rollback. Sem aprovação explícita, não realizar merge que publique código incompatível, nem aplicar banco.

## Ativação futura (somente com autorização e homologação concluída)

1. Preparar janela de mudança e backup verificável, estabelecer pausa de gravações e procedimento de recuperação de mudanças ocorridas durante a janela.
2. Conferir projeto, versão, migrações e mapeamento, antes de executar qualquer instrução.
3. Coordenar alterações de banco e frontend compatíveis; bloquear acessos legados incompatíveis sem reabrir acessos anônimos.
4. Verificar perfis, totais por escopo, trilhas, fluxos críticos e métricas após ativação.
5. Se houver vazamento, perda de dados, erros persistentes ou divergências de inventário, suspender gravações e acionar recuperação revisada. Não improvisar rollback permissivo nem alterar RLS para contornar erros.

## Registro de aceite (preencher na homologação)

- Ambiente/referência do projeto:
- SHA do frontend e versão das migrações:
- Data, executor e aprovadores:
- Evidências de segurança, funcionalidade, dados e desempenho:
- Exceções e tratamento:
- Backup/restauração conferidos:
- Decisão GO/NO-GO e motivo:

Produção permanece intocada. Não há evidência de homologação real nesta entrega.

## Primeiro ensaio de integração HTTP (CI)

Após as dez disputas SQL, o banco clonado e descartável é acessado por PostgREST v16.7 em loopback, papel autenticador temporário sem privilégios elevados e segredo HS256 aleatório por execução. Exposição limitada a public. O teste usa adaptadores JavaScript reais sobre HTTP, JWTs sintéticos e verifica assinatura inválida, expiração, anonimato, metadados sem vínculo, consultas e RPCs antigas, campos restritos, acesso financeiro, quitação/estorno, revogação com o mesmo token e preservação do outro par. O servidor é removido antes de apagar a cópia. Referências: https://docs.postgrest.org/en/stable/references/configuration.html e https://docs.postgrest.org/en/v14/references/auth.html.

Este é um teste PostgREST de integração, não uma homologação do Supabase hospedado: não utiliza GoTrue/Auth real, gateway, Storage, schema real, políticas efetivas de produção ou tokens de usuários reais. A nova CI ainda precisa ser aprovada. O projeto ControlePneus-Frota não foi acessado para consultas SQL nem alterado; outro projeto de pneus está inativo e não foi escolhido automaticamente. Nenhum projeto remoto criado ou reativado. Os portões de homologação real continuam abertos.

## Ampliação dos contratos HTTP operacionais

A CI #54 aprovou o primeiro ensaio HTTP. A nova revisão usa os adaptadores JavaScript existentes para sucateamento (cancelar, nova ficha, aprovação independente, baixa, idempotência), correção de calibragem (evento real, preservação de valores originais, decisão independente) e ajustes (nova conferência após saldo alterado, visibilidade por papel, decisão e atualização de localização). Inclui dois adaptadores de leitura sem dependência do simulador: consultarMedicoesEscopo e listarAjustesEscopo. Os endpoints demo_* continuam exclusivos do preview; a API real deve rejeitá-los. Não foi realizada ligação das telas de produção a esses adaptadores nem criada projeção real de elegibilidade. A nova cobertura depende da execução CI. Nenhuma alteração em propostas SQL, dados remotos ou layout.

## Integração HTTP de logística e importações

A CI #55 aprovou sucateamento, medições e ajustes. Este incremento acrescenta adaptadores de transferência, histórico por par, envio/retorno da reformadora, importação e reversão limitada, sem ativar rotas ou alterar a matriz produtiva. O ensaio HTTP exercita transferência com autorização nos dois pares, ocultação do contraparte no histórico, lote de coleta inválido sem efeitos parciais, envio/retorno idempotentes, bloqueio de preço operacional, importação com zeros à esquerda e reversão de cadastro sintético intocado por supervisor. Histórico do lote preservado e identidade revertida não reutilizável. Reversão física permanece restrita à fixture; não é autorização para eliminar cadastros reais. Outros tipos de importação e regras de negócio permanecem cobertos pelos ensaios SQL existentes, não por esta nova cobertura HTTP. As telas reais ainda não usam os novos serviços. Aguardando CI; nenhuma alteração em propostas SQL ou projetos Supabase remotos.

## Consultas reais de sucateamento (proposta 23)

CI #56 aprovou a integração HTTP de logística e importações. A proposta 23 adiciona três RPCs paginadas: listar_sucatas_escopo, listar_motivos_sucata_escopo e listar_pneus_elegiveis_sucata_escopo. Fichas e motivos usam invoker e mapas do par; elegibilidade usa função privada definer com search_path vazio, papel operador e par exato, para excluir também bloqueios invisíveis por RLS. Retorna somente identidade do pneu e vida, não o motivo do bloqueio. A elegibilidade não reserva o pneu; a gravação revalida sob locks. A fila não inclui snapshot, foto ou trilha privada, nem inventa a última justificativa; exibe a observação original. O novo serviço consultarSucatasEscopo valida vínculo, par e paginação, sem fallback fictício. A proposta entra na fixture cumulativa HTTP e na auditoria de grants/revogação; os testes HTTP incluem pares simultâneos, motivos, paginação, elegibilidade antes/depois de cancelamento/baixa e revogação. Pendentes: testar bloqueios invisíveis adicionais, integrar à tela real, projeções de correções/estornos e homologação em Supabase isolado. Não aplicar proposta em produção. Nova CI pendente. Referência: https://supabase.com/docs/guides/database/functions.

## Lote de consultas reais: correções, estornos e ajustes (proposta 24)

CI #57 aprovou a proposta 23 de sucateamento. A proposta 24 acrescenta sete RPCs públicas de leitura, com paginação, grants explícitos, projeções reduzidas e autorização por par. Correções: fila conforme RLS existente, motivos/justificativas ocultados na nova projeção de terceiros, candidatos de revisão atual e histórico efetivo. Estornos: fila com valores e responsáveis necessários, parcelas abertas filtradas antes da paginação, reaproveitamento do resumo e pagamentos ativos. Ajustes: fila resumida, conferências com validade por composição das categorias, candidatos para uma conferência selecionada, excluindo ajustes invisíveis e demais bloqueios. Fogo de ajuste histórico pode ser nulo se o pneu não estiver mais visível no par; UID permanece. As duas consultas privadas de elegibilidade são somente leitura, definer com search_path vazio e papel operador; não reservam registros nem substituem as verificações transacionais de escrita. A máscara das justificativas vale para esta nova projeção, não altera os grants privados anteriores; revisar exposição e retenção na homologação. Adaptadores reais separados dos demos, sem ativação de telas produtivas. A CI cumulativa e HTTP passa a carregar 24 propostas; testes de visibilidade, saldo, paginação e revogação ampliados. Nova execução pendente. Nenhuma operação em projeto remoto.

## Lote de interfaces reutilizáveis e navegador HTTP

CI #58 aprovou a proposta 24. Os quatro componentes de decisão passam a receber cliente, identidade e função de consulta explicitamente; o preview injeta os adaptadores fictícios originais, sem alterar a sessão real. O modo de ensaio HTTP usa as consultas candidatas, paginação separada, indicadores por página, recarga e retry sem fallback demo. Ajustes usam conferência selecionada e validade por categorias. A entrada tests/etapa6-http.html é servida somente pelo Vite local da CI, fora do build publicado; Playwright encaminha chamadas RPC à API descartável com JWTs sintéticos assinados em Node. Teste após o ensaio HTTP anterior verifica paginação, erro e recuperação, par revogado, solicitação/cancelamento de sucata e consultas dos outros três módulos, sem qualquer chamada demo_ nesse fluxo. Não representa login Supabase hospedado, nem ativação nas telas produtivas. Não há alteração de dados remotos, migrações oficiais ou merge. A nova CI está pendente.

## Lote de logística em interfaces HTTP (proposta 25)

CI #59 aprovou as quatro interfaces de decisões. A proposta 25 inclui consultas paginadas de pneus, destinos, reformadoras, coletas, itens e histórico de importações por par; funções privadas de leitura retornam projeções reduzidas, respeitam o perfil confirmado e não expõem mapa privado, preço, assinatura ou snapshots. Destinos usam vínculo de operador e estoque confirmado; elegibilidade não reserva registros. Novas interfaces de ensaio usam os serviços de transferência, envio/retorno e importação/reversão. Nesta versão envio e retorno selecionam um pneu/item por ação; importação recebe CSV canônico colado, com prévia de até 500 cadastros de pneus ou veículos, sem conversão dos identificadores para número. Upload XLSX, importações de medições/notas e retornos recusados ainda não integrados nessa interface. Histórico indica possibilidade de solicitar reversão, não garantia de que o cadastro está intocado. Playwright cobre os fluxos com identidades sintéticas próprias, consulta de entrada no destino, erro de empresa na prévia e reversão independente. Catálogo cumulativo inclui 25 propostas. Sem ativação das telas produtivas ou projeto Supabase remoto. Nova CI pendente.

## Lote administrativo, relatórios e indicadores (proposta 26)

CI #62 aprovou logística. A proposta 26 acrescenta lista de veículos e indicadores agregados por par confirmado, invoker e RLS, sem novos grants de tabela. Estoque significa posição ESTOQUE sem localização adicional nem sucata/reformadora; as métricas não são categorias mutuamente exclusivas. O painel de ensaio usa RPCs de pneus, veículos, eventos, custos, parcelas, usuários, auditoria e resumos, com paginação, filtros de datas nos relatórios e sem fallback demo. Gestão de vínculos compartilhada recebe identidade e rótulos explicitamente; nomes de contas reais ainda não foram definidos, mostra UUID. Playwright verifica indicadores do escopo, frota segregada, relatório financeiro e filtro, revogação por administrador e preservação de outro par. A tela de veículos é consulta, não cadastro/edição/montagem. Nenhum acesso remoto nem ativação produtiva; CI pendente.

## Operações de pneus em interface HTTP (proposta 27)

CI #63 aprovou o painel. Este lote adiciona consultas paginadas de montagens e destinos, reaproveita pneus elegíveis e veículos, e integra formulários de instalação, retirada, sulco, calibragem e CORE de montado. A proposta 27 substitui o núcleo de escrita somente na fixture cumulativa, serializando pelo escopo e verificando estoque padrão confirmado, garagem/veículo ativo, sucata ativa, ajustes pendentes e coleta aberta inclusive vínculo legado ambíguo. A posição continua validada pela restrição existente. Instalação limitada ao estoque padrão neste ensaio; outros locais e regras reais devem ser revisados. O contrato atual não tem identificador idempotente; a UI bloqueia duplo envio e não repete automaticamente em falha; o operador deve conferir histórico e montagem. CORE fora de montagem não tem interface neste lote. Testes de navegador percorrem cinco operações e consulta de supervisor; ensaio HTTP rejeita montagem de pneu baixado. Não altera migrações produtivas ou ambiente remoto. CI pendente.

## Ampliação das importações CSV/XLSX

CI #64 aprovou operações. O ensaio de importação reutiliza as RPCs existentes para cinco tipos: pneus, veículos, sulco, calibragem (operador) e notas de um item/uma parcela (financeiro). Upload CSV/XLSX com seleção de aba, limite de 3 MB e 500 registros, cabeçalhos canônicos, prévia sem gravação, preservação de identificadores textuais ou formatados, rejeição de fórmulas e validação de valor total, data, posição e empresa. A garagem vem exclusivamente do vínculo no servidor; não há coluna de garagem inferida. A prévia é estrutural, não confirma a existência dos vínculos físicos ou do catálogo financeiro, validados transacionalmente no servidor. Reversão continua limitada a cadastros novos intocados. Testes unitários incluem workbook real e zeros/fórmulas; navegador acrescenta importações de medições montadas e nota financeira. Não altera o SQL, a produção ou as telas produtivas. Nova CI pendente.

## Consolidação da navegação em ambiente integrado de homologação

CI #66 aprovou a ampliação CSV/XLSX. O componente AmbienteEscopos reúne 17 módulos candidatos no ensaio local, com menu derivado de um único vínculo retornado pela API, seleção explícita empresa/garagem, revalidação em cada navegação e atualização manual de permissões. A troca desmonta a tela anterior; respostas antigas são descartadas e formulários não enviados são perdidos. Uma gravação já iniciada não é cancelada pelo navegador, permanecendo vinculada ao par original e validada no servidor. Sem fallback de identidade, perfil ou dados demo. Playwright verifica navegação mobile entre perfis de uma identidade, isolamento de empresas 027/27, revogação e preservação do outro vínculo. Testes unitários cobrem menu; builds publicados devem excluir esta interface. A entrada ainda usa JWT sintético no PostgREST descartável; integração com autenticação hospedada, configuração de homologação e migrações reais não ativadas. Próximos passos: revisar lacunas de escrita (conferências e notas manuais, cadastros/edições, idempotência), preparar configuração de homologação com proteção contra produção e validar todos os portões antes de publicação. Nova CI pendente.

## Conferências e notas financeiras manuais (proposta 28)

CI #67 aprovou a interface integrada. Este lote adiciona dois módulos: conferência de estoque (operador registra, supervisor consulta) e nota avulsa manual (financeiro), usando as RPCs de escrita já ensaiadas. A conferência consulta todas as categorias do local e medida, exige contagem explícita e registra divergências sem modificar pneus. A nota exige fornecedor e categoria do par, permite múltiplos itens e parcelas, compara valores em centavos e revalida no servidor. Catálogo paginado por par em nova RPC invoker, sem grants de tabela. Notas ligadas a coletas e edição de cadastros existentes ainda não têm interface candidata; novos cadastros continuam via importação. Testes de navegador verificam gravação, totais, visibilidade e autorização; unitário cobre arredondamento e vencimento. Sem alteração da main, produção ou Supabase remoto; CI pendente.

## Cadastros individuais e edição auditada (proposta 29)

CI #68 aprovou conferências/notas manuais. As telas integradas de pneus e veículos recebem busca exata, paginação e cadastro individual via importação de uma linha (mesmo histórico e regras de reversão de cadastro intocado). Edição limitada a marca/DOT e tipo/ano; não altera identificadores, escopo, localização, medida, vida, estado, sulco ou montagem. Pneu em sucata, ajuste ou coleta ativa não pode ser editado. A proposta 29 adiciona projeções invoker e edição privada definer com verificação do operador, lock do escopo/registro, revisão derivada de conteúdo e xmin, UUID idempotente e auditoria privada antes/depois. A auditoria administrativa expõe somente metadados da ação. A revisão é candidata e deve ser avaliada para o ambiente real. Teste de navegador cria e edita ambos os cadastros, preserva zeros e verifica segregação, autorização, payload restrito, reenvio idêntico e revisão desatualizada. Notas ligadas a coletas ainda pendentes. Sem alteração de produção, main ou Supabase remoto; CI pendente.

## Notas vinculadas a coletas (proposta 30)

CI #69 aprovou cadastros individuais. Financeiro recebe lista paginada de cobranças elegíveis, individual ou consolidada por serviço, em projeção mínima com escopo e fornecedor/categoria confirmados; coletas mistas, incompletas ou não confirmadas são excluídas. A UI reaproveita nota manual, fixa fornecedor, categoria, quantidade e vínculo e aceita múltiplas parcelas. Uma linha de serviço por nota vinculada neste ensaio. A proposta 30 reforça a prevenção de cobrança duplicada, inclusive dentro da mesma nota, e adota quantidade consolidada igual à contagem de serviços entregues (regra candidata a confirmar na homologação). Nenhum novo grant de tabela operacional; escrita revalida tudo no servidor. Testes cobrem seleção individual, persistência, conflitos individual/consolidado, acesso negado e validação de payload. A cobrança consolidada ainda deve receber teste positivo adicional e validação de regra de negócio. Sem alterações na produção ou main. CI pendente.

## Fechamento dos lotes e preparação da homologação

Referência anterior: CI #69 aprovada. CI #70 e Vercel correspondem à proposta 30; ao preparar este lote a Vercel estava aprovada e a CI ainda em andamento. Não considerar uma compilação Vercel como aprovação de todos os testes.

O manifesto `supabase/propostas/manifesto-etapa-6.json` registra as 30 propostas na ordem efetiva dos ensaios. Um teste sem acesso a banco compara inventário, duplicidade e ordem das duas fixtures. Não é instalador nem autorização para executar propostas remotamente. O ensaio HTTP/navegador acrescenta um escopo sintético independente para cobrança consolidada de dois serviços: rejeição de quantidade insuficiente, nota de R$ 140, fila vazia em ambas modalidades, recusa de cobrança individual posterior e saldo financeiro isolado. Nova CI pendente.

### Estado e limites dos módulos candidatos

| Frente | Implementação candidata | Pendência antes de liberar |
|---|---|---|
| Frota e estoque | Cadastro, edição descritiva, montagem, retirada, medições, conferências e ajustes | validar regras físicas, edição de dados sensíveis, locais e concorrência real |
| Logística | Transferência, coleta, retorno, sucata, rastreabilidade por eventos | ampliar operação multi-item da UI, recusas e regras de vida; histórico completo por pneu/veículo |
| Financeiro | Nota avulsa, cobrança por pneu ou consolidada, parcelas e estornos | nota vinculada multisserviço, gestão de catálogo, regra de quantidade consolidada e conciliação real |
| Dados | CSV/XLSX, cinco tipos, relatórios paginados | formatos reais, volumes, exportações e reconciliação |
| Administração | Perfis, vínculos, decisões e auditoria | Auth real, provisionamento, minimização de dados e recuperação administrativa |
| Interface | 19 módulos integrados no ensaio | adaptar navegação produtiva, validar UX e sessão hospedada sem misturar os ambientes |

### Próximo trabalho dependente de ambiente

1. Escolher/autorizar um projeto Supabase de homologação distinto do produtivo; confirmar referência explicitamente. Não reativar nem criar projeto automaticamente.
2. Autorizar inventário somente leitura do projeto atual separadamente; tratar exposição legada como frente prioritária, sem executar alteração sem aceite.
3. Comparar esquema real com a fixture e preparar migrações revisadas em branch, mapeamento de empresa/garagem e dados sintéticos, antes de conectar o frontend hospedado.
4. Testar Auth, RLS, catálogo de RPCs, volume, backup/restauração e todos os portões anteriores. Somente após aceite decidir integração produtiva e merge.

Nenhum projeto remoto consultado/alterado neste lote; nenhum merge. A homologação ainda não começou.

## Build de homologação independente

CI #71 (commit faa7ffb) aprovou a cobrança consolidada e o manifesto de 30 propostas. A nova entrada `homologacao.html` utiliza os 19 módulos integrados e o cliente Supabase dedicado, com autenticação por senha, verificação de identidade via getUser e autorização por vínculos consultados no servidor. Sessão apenas em memória, sem login demo nem fallback para a configuração legada. Uma renovação de sessão exige nova verificação de identidade e pode desmontar o módulo atual. O modo de homologação não roda no servidor dev nem na Vercel atual e usa saída separada. O guard bloqueia a referência produtiva conhecida, exige domínio HTTPS exato da referência explicitamente informada e chave publishable; não comprova por si só que a referência pertence a um ambiente seguro. Não aceita chave secret nem service_role.

Configuração local apenas após confirmação explícita da referência de teste e validação do esquema, políticas, contas e dados:
- FROTA_HOMOLOGACAO_AUTORIZADA=sim
- FROTA_HOMOLOGACAO_REF=<referência exclusiva autorizada>
- FROTA_HOMOLOGACAO_URL=https://<referência exclusiva autorizada>.supabase.co
- FROTA_HOMOLOGACAO_KEY=<chave publishable desse projeto>

Usar variáveis locais, sem commit de credenciais. `npm run build -- --mode estoque-homologacao` gera dist-homologacao. Após homologação autorizada, servir o artefato em localhost e abrir /homologacao.html. A CI compila com canários sintéticos sem conexão de rede ao Supabase; testa o guard e a separação entre os três builds. Login hospedado, sessão, revogação real, recuperação de conta e teste de navegador com Auth real continuam pendentes. Referências: https://supabase.com/docs/reference/javascript/auth-getuser e https://supabase.com/docs/reference/javascript/auth-onauthstatechange.

Nenhum projeto remoto criado, reativado, consultado ou alterado; a main e os builds padrão permanecem separados. A escolha do projeto de homologação e auditoria do ambiente produtivo somente leitura dependem de autorização explícita. Nova CI pendente.

## Preparação operacional — lote 13

A [CI #72](https://github.com/luizguilhermee13/GerenciadorPneus/actions/runs/49429766766) aprovou o commit `f6a79f4`. Antes de iniciar a homologação hospedada:

- [ ] Confirmar a referência do projeto isolado e registrar a autorização, sem credenciais no Git.
- [ ] Revisar a estrutura de teste e as 30 propostas na ordem do manifesto; não aplicar automaticamente as propostas de CI.
- [ ] Definir contas sintéticas por perfil e escopo, incluindo conta sem vínculo e conta revogada.
- [ ] Configurar as quatro variáveis de homologação descritas acima em `.env.estoque-homologacao.local`, somente no ambiente autorizado.
- [ ] Gerar o build dedicado com `npm run build -- --mode estoque-homologacao`. Para servir a saída já compilada, usar `npm run preview -- --outDir dist-homologacao --host 127.0.0.1` e abrir `/homologacao.html`. Não usar o modo de homologação no servidor dev nem publicar esse artefato na Vercel atual.
- [ ] Validar login, saída, ausência de vínculo, troca de escopo, revogação e fluxos críticos dos módulos com evidências sem tokens ou dados pessoais.
- [ ] Registrar aprovação ou bloqueios antes de considerar integração produtiva.

Os diretórios de saída dedicados passam a ser ignorados pelo Git para evitar inclusão acidental de artefatos locais. Isso não substitui inspeção de arquivos staged nem controles de publicação. Nenhuma alteração de código funcional, banco remoto ou main neste lote. A nova CI permanece pendente.

## Lote 14 — validação defensiva de identidade e comandos locais

A verificação de identidade do candidato agora rejeita sessão incompleta, resposta ausente, usuário divergente, anonimato (inclusive indicador ausente) e erro de rede sem liberar módulos. O token é encaminhado explicitamente a getUser. Testes unitários sintéticos cobrem esses cenários; é necessário confirmar o contrato do indicador is_anonymous com o Auth hospedado antes do aceite. Não há teste de login real neste lote.

Comandos locais: npm run test:homologacao, npm run build:homologacao e npm run preview:homologacao (abrir /homologacao.html). O ESLint ignora somente as saídas de build dedicadas adicionais, não os arquivos-fonte. Os comandos não instalam propostas SQL nem configuram projeto remoto. CI anterior do lote 13 estava em execução ao preparar este lote; nova CI pendente. Main e banco remoto não alterados.
