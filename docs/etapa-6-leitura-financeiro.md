# Etapa 6.2 — Leitura segregada do financeiro

Candidato exclusivo de homologação, fora de migrations. A matriz proposta reserva financeiro.ler ao perfil financeiro, no par confirmado. Administrador, supervisor, operador e consulta não ganham acesso financeiro implícito.

Fornecedores e categorias têm mapas explícitos por empresa e garagem. Nota exige mapa confirmado, empresa correspondente, fornecedor e categorias no mesmo par e somas de itens e parcelas compatíveis. Confirmação administrativa inclui observações e conteúdo integral. Não inferir escopo pelo nome da garagem.

Notas vinculadas a coletas exigem mapa da coleta no mesmo par, reformadora confirmada, todos os pneus identificados na mesma empresa e destinos compatíveis. Cobrança individual requer item entregue, quantidade unitária, mesmo vínculo e serviço correspondente. Coletas mistas e documentos incompletos não são liberados; custos consolidados não são automaticamente atribuídos a pneus.

A função privada nota_visivel é SECURITY DEFINER para verificar todo o documento sem recursão RLS. Exige auth.uid e vínculo financeiro antes de validar os filhos e retorna apenas booleano. Schema não exposto, search_path vazio, grants explícitos. Revisar proprietário, advisors e desempenho antes de ativar. Financeiro não recebe leitura operacional direta. Resumo existente agrega documentos visíveis; resumo_financeiro_escopo retorna NULL para acesso negado e zeros para escopo autorizado vazio.

O teste usa rollback, dados fictícios, empresas 027/27 com mesmo ID e nome de garagem, documentos completos/incompletos, fornecedor e categoria indevidos, coleta válida/mista, totais, perfis, múltiplos vínculos e revogação. Lançamento, pagamento, cadastros e importações continuam fechados. Não altera frontend, migrations vigentes nem banco real.

Pendências: provisionamento auditado, documentos compartilhados, custos por pneu, relatórios, exportações, escrita e aprovação de pagamentos, integração de frontend e homologação Auth/PostgREST real. Referência: https://supabase.com/docs/guides/database/postgres/row-level-security

## Sétimo incremento

Veja [importações e relatórios segregados](etapa-6-leitura-relatorios.md). Inclui histórico de lotes confirmados e quatro consultas paginadas por par, sem ativação da interface.
