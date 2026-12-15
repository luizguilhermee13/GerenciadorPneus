# Lote 17 — compatibilidade de indicadores e coletas (15/12/2026)

Projeto autorizado: ControlePneus-Frota. Migração remota registrada: 20261215210059_compatibilizar_indicadores_e_coleta_v2. Não aplicar em outro projeto.

A main chamava registrar_coleta_frota_v2, ausente no banco. A nova RPC usa SECURITY INVOKER, autorização de operador, identidade por empresa/fogo, gravação transacional, validação de preço, limite de 500 itens, rejeição de pares repetidos e conferência de reenvio por UUID e conteúdo. O vínculo usa o UID retornado pelo banco, sem renumerar pneus. A auditoria encontrou 60 UIDs diferentes da concatenação empresa-fogo e nenhum par duplicado. Novas coletas têm vínculo explícito; itens históricos permanecem sem vínculo até reconciliação autorizada. Não inferir empresa de itens históricos pelo fogo isolado. Não se alterou a interface de retorno da recapadora nem a regra de mudança de posição física.

Três funções de contagem/indicadores foram corrigidas para consultar public.pneus, mantendo assinaturas e formatos; os quatro avisos de search_path mutável desapareceram. Duas funções legadas com referências a colunas antigas ainda exigem revisão semântica: atualizar_pneu_pos_inventario (sem trigger ativo encontrado) e mover_pneu_para_estoque. Não foram reescritas para evitar movimentos físicos indevidos.

Verificações transacionais: claims sintéticos de Consulta, sem perfil e Operador; contagens coerentes, bloqueio de escrita, criação e reenvio idêntico de coleta sintética, rejeição de reenvio divergente, proteção de vínculo e rollback intencional do ensaio. Não houve persistência de registros de teste. Após migração: 7093 pneus, 544 veículos, 12 tabelas RLS, zero itens vinculados, RPC sem EXECUTE anônimo.

Pendências: teste pelo navegador com sessão real; revisão das regras de alteração de cadastro e posição, reconciliação dos itens antigos, contratos restantes, segregação por empresa e garagem e integração dos módulos candidatos. Avisos restantes do advisor: descoberta de 14 objetos por GraphQL autenticado e proteção de senhas vazadas desabilitada. Não houve mudança de layout ou operação em outro projeto.
