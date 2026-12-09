# Etapa 6.2 — Escrita segregada de conferências de estoque

Candidato SQL exclusivamente para banco descartável, após as propostas anteriores. Não é migration de produção. A RPC pública registrar_conferencia_estoque_escopo (SECURITY INVOKER) chama núcleo privilegiado no schema privado frota_acesso, não exposto na Data API. Exige auth.uid e vínculo operador ativo no par exato. A função antiga e a escrita direta continuam bloqueadas.

- Recalcula o saldo usando a mesma consulta segregada de leitura, incluindo precedência de status, vidas reformadas e categoria sem classificação. Exige localização e pelo menos uma categoria confirmada no par.
- Valida todas as linhas, tipos numéricos inteiros não negativos, limites e categorias únicas. Não descarta linhas inválidas. Rejeita saldo divergente da prévia. Preserva contagem física e justificativa como snapshot; não modifica os pneus.
- Grava responsável da sessão, conferência e mapa do par atomicamente. UUID de reenvio só é aceito para o mesmo usuário, par e conteúdo canônico (ordem das linhas irrelevante); não sobrescreve o original nem aceita reuso de UUID de outro escopo ou legado.
- A fixture não possui nome no catálogo garagens; o campo legado garagem recebe o ID convertido em texto. A futura interface deve obter o nome no catálogo real, sem confiar em texto fornecido pelo cliente.
- Bloqueia o escopo FOR UPDATE, enquanto a RPC de operação anterior bloqueia FOR SHARE. Isso serializa conferências com os escritores que seguem o protocolo. Bloqueia vínculo e configurações existentes durante a transação. Não é garantia de concorrência global: futuros escritores, transferências e provisionamento de mapas/configurações devem respeitar a mesma ordem e o protocolo; testar duas sessões, alterações de configuração e retries antes de ativar.

O teste tests/escrita-estoque-escopos.sql usa dados fictícios e rollback. Cobre divergência, saldo desatualizado, linha inválida, duplicidade, reenvio, par diferente, local não autorizado, usuário sem vínculo, perfis, revogação, ausência de alteração no estoque e grants. Não realiza teste concorrente específico nem homologação Auth/PostgREST. Revisar proprietários, grants e advisors em ambiente separado antes do deploy.

Ajustes efetivos de estoque, reversões, transferências e aprovações ainda não são implementados neste incremento: exigem uma solicitação com identificação dos pneus, motivo, validação do saldo atual, decisão de supervisor diferente do solicitante e auditoria transacional. Não converter divergência em alteração automática de estoque. Interface e migrations vigentes permanecem intactas.

Referência: https://supabase.com/docs/guides/database/postgres/row-level-security

## Ajustes de estoque

Veja [solicitação e aprovação de ajustes](etapa-6-ajustes-estoque.md): correção individual de localização, com aprovação independente e auditoria do antes/depois. Não libera os demais tipos de ajuste.
