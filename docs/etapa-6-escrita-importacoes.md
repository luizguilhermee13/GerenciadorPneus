# Etapa 6.2 — Importações segregadas e reversão limitada

Candidato SQL exclusivo para CI descartável. Não aplicar em produção. Operador importa pneus, carros e medições; financeiro importa notas. Cada linha exige empresa textual exata e o lote inteiro usa um único par confirmado. Não aceita UID, garagem ou papel arbitrário do cliente. Preserva zeros de fogo e prefixo, valida identidade e catálogos; usa RPCs operacionais e financeiras já ensaiadas, registra mapa e trilha atômicos. Medições do dia em montagem confirmada. UUID permite reenvio idêntico; assinatura de conteúdo por par bloqueia duplicação mesmo com nome de arquivo diferente. Não é assinatura criptográfica de autenticidade. Dados de origem ficam privados.

Reversão experimental somente de cadastros novos de pneus/carros intactos, por supervisor diferente do autor. Verifica snapshot, mapa atual, dependências FK, referências legadas conhecidas e ausência de conferências mapeadas no par. Trigger marca qualquer atualização ou exclusão do cadastro, inclusive alteração restaurada. Não apaga lote nem trilha; não reutiliza identidade revertida. Não permite reversão de medições, notas ou lotes legados. Correções de medições e estornos financeiros exigem fluxo específico. O estado de reversão permanece na trilha privada até criar projeção segura e integrar a UI.

A fixture não representa todas as referências reais (especialmente inventário e movimentações legados). Portanto a reversão física NÃO está aprovada para produção. É necessário revisar referências não-FK, triggers, concorrência, estado de uso, limites de lote e privilégios reais; decidir se o produto deve usar inativação em vez de exclusão. Não altera frontend, main, migrations oficiais ou banco real. Testes descartáveis cobrem os cinco tipos, duplicidade, rollback de lote, escopos, perfis, medições repetidas, autoaprovação, alteração restaurada, reversão e revogação.

## Administração

Veja [administração de vínculos](etapa-6-administracao.md).
