# Etapa 6.2 — Leitura de reformadora e sucateamento

Candidato de homologação (não aplicar em produção), após as quatro propostas anteriores.

## Coletas e retorno

- Mapear uma coleta por inteiro para um único par empresa/garagem confirmado. A FK do cabeçalho exige o ID da garagem de envio. A confirmação administrativa inclui nota, fornecedor, todos os itens e seu conteúdo; não inferir a origem histórica pela localização atual do pneu.
- Coletas vazias, mistas, itens legados sem identidade, fornecedor não confirmado, destino fora do par ou retorno sem destino identificado ficam bloqueados **por inteiro**, mesmo para supervisor com múltiplos vínculos. Isso é uma decisão conservadora de homologação, não uma política final de compartilhamento. Uma coleta válida pode incluir retorno para a própria garagem ou sucata.
- A função privada `frota_acesso.coleta_visivel` é SECURITY DEFINER exclusivamente para verificar a coleção completa, sem a filtragem circular das políticas RLS. Verifica auth.uid e vínculo operacional antes de examinar itens; retorna apenas booleano. Tem search_path vazio, execução revogada de anon/PUBLIC/service_role e grant explícito para authenticated. O schema não deve ser exposto na API. Revisar proprietário, privilégios, plano de execução e advisors em homologação. Nenhuma função pública SECURITY DEFINER é reaberta.
- A autorização não depende do mapeamento atual do pneu. A identidade vinculada ao item é revalidada contra o cadastro, sem retornar seus atributos atuais. A transferência entre garagens não reatribui a coleta histórica.
- Preços de reforma ficam fora da leitura operacional neste ensaio; futuras regras financeiras devem decidir sua disponibilidade. Itens e fichas de sucata não poderão ser consultados com select * enquanto houver campos restritos. Ajustar as consultas do frontend antes da ativação.

## Sucateamento

- Motivos e fornecedores são associados explicitamente a pares confirmados; não se presume catálogo global.
- Ficha de sucata tem associação histórica explícita; a FK exige a empresa da ficha. O responsável pela associação deve confirmar todo o snapshot, inclusive os totais de reformas de escopos anteriores, JSON e observações. Sem confirmação, não mapear.
- URL de foto não é liberada até revisar segurança do armazenamento; o resumo por vida/marca/motivo/região/mês/KM permanece invoker e só agrega fichas visíveis.
- Abertura, aprovação, baixa, gravação de retorno e correções permanecem bloqueadas. Próxima etapa de escrita deverá registrar e preservar escopo, validar origem/destino, separar solicitação/aprovação, impedir autoaprovação e manter os bloqueios de pneu montado/coleta aberta e concorrência.

## Testes

`tests/leitura-reformadora-escopos.sql` usa dados fictícios em PostgreSQL descartável e rollback. Cobre identidades 027/27, coleta mista, retorno cruzado, fornecedor desconhecido, registro legado, coleta vazia, escopo ausente, múltiplos vínculos, preços e fotos restritos, resumo, metadados legados e revogação. A fixture não valida PostgREST real, Storage, performance com volume real ou conteúdo cadastral real.

A interface atual e as migrations existentes não mudam. Financeiro, importações, histórico legado, gravações e homologação integrada ainda pendentes. Referência: https://supabase.com/docs/guides/database/postgres/row-level-security

## Sexto incremento

Veja [leitura financeira segregada](etapa-6-leitura-financeiro.md). Notas, itens, parcelas e catálogos são restritos ao perfil financeiro no par confirmado, sem reabrir escrita.
