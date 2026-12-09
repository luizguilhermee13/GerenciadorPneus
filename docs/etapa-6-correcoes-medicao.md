# Etapa 6.5 — Correções auditadas de medições

Candidato exclusivamente para CI descartável. Operador solicita correção de sulco (mm, sem alterar km) ou calibragem (pressões anterior/posterior); supervisor distinto decide. Registro original permanece intacto. Aprovação de sulco atualiza apenas o sulco atual; calibragem corrige a projeção histórica, sem alterar cadastro ou equipamento. Rejeição mantém dados existentes. Revisões monotônicas por pneu capturam alterações e eventos posteriores, inclusive medições com valor igual. Somente eventos novos capturados pelo candidato, na montagem atual e sem operação posterior, são elegíveis. Histórico antigo ou desatualizado exige nova medição ou processo específico. Reenvio idêntico preserva resultado; correção aprovada não é reaberta.

RLS limita solicitações e decisões ao par; consultas operacionais mostram originais e valores efetivos via nova RPC, sem modificar eventos. A auditoria central registra solicitação e decisão. Os relatórios existentes precisam consumir a projeção efetiva antes da ativação. A versão é conservadora e bloqueia inclusive eventos posteriores não relacionados à medição; mudanças externas de mapeamento que não passem pelos escritores, alterações diretas de montagem e manutenção privilegiada precisam de controles complementares. Não inclui correção de km, reversão financeira, edição de histórico legado ou homologação em Auth/PostgREST real. Testes cobrem aprovação, rejeição, escopo, autoaprovação, original preservado, reenvio e medição posterior de mesmo valor. Produção, migrations vigentes e frontend preservados.

## Estornos financeiros

Veja [estornos auditados de quitação](etapa-6-estornos-financeiros.md).
