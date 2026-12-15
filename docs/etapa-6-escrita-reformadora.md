# Etapa 6.2 — Escrita segregada da reformadora

Candidato exclusivo para CI descartável, após as propostas anteriores. Não é migration de produção. As RPCs públicas invoker chamam núcleos privados com autorização explícita, auth.uid, search_path vazio e grants restritos. Operador ativo no par exato. A coleta é de uma empresa e garagem; reformadora e estoque padrão confirmados no par.

Envio: apenas pneus já cadastrados em estoque, identificados por empresa e fogo, sem montagem, sucata, coleta aberta (inclusive ambiguidade legada) ou ajuste pendente. O banco captura atributos atuais, não aceita preço ou sobrescrita de cadastro. Registra cabeçalho, mapa, itens, situação NA REFORMADORA e trilha privada atomicamente. Remove posição do estoque. Lotes mistos, duplicados e inválidos são revertidos por inteiro.

Retorno: somente coletas criadas pelo novo fluxo, para a mesma garagem confirmada. Recebe itens pendentes com sulco medido; preserva identidade, vida e demais dados, registra data, responsável, status ENTREGUE, destino e volta ao estoque. Fecha cabeçalho quando não houver itens pendentes. Recebimento parcial permanece aberto. Preço, recusas, sucata no retorno, mudança de destino, vida após recapagem e reconciliação de coletas legadas ficam pendentes. A proposta não deve ser ativada antes de resolver essas regras e o efeito no indicador por vida.

UUID idempotente apenas para mesma identidade, par, coleta e pedido normalizado. Locks exclusivos de escopo, pneu e coleta seguem protocolo dos escritores anteriores. A trilha privada contém snapshots integrais, sem grant de leitura para clientes. Não libera preço nem novas permissões de escrita direta. Testes usam rollback e cobrem autorização, lote misto, duplicidade, recebimento parcial/final, dados de cadastro preservados, reenvio, negação, ausência de preço e revogação.

Ainda faltam testes concorrentes em duas sessões, confirmação de triggers e colunas reais, catálogo de nomes e estados, revisão de proprietários/grants, advisors e homologação Auth/PostgREST; a interface atual segue inalterada. Não utilizar em produção. Referência: https://supabase.com/docs/guides/database/postgres/row-level-security

## Sucateamento

Veja [sucateamento segregado](etapa-6-escrita-sucatas.md), com aprovação independente, baixa e proteção contra reutilização.
