# Etapa 6.2 — Primeiro ensaio de escrita operacional

Candidato exclusivamente para CI descartável, após as propostas de leitura. Não é migration de produção. Reusa a lógica de instalação, retirada, sulco, calibragem e CORE da migração 202611290003 com checagens explícitas de escopo.

A RPC pública registrar_operacao_pneu_escopo é SECURITY INVOKER e chama um núcleo SECURITY DEFINER em frota_acesso (schema não exposto). O núcleo autoriza diretamente auth.uid e vínculo operador ativo no par exato; não aceita papel ou identidade do cliente. Revoga execução anônima, mantém a RPC antiga e escritas diretas bloqueadas. A função exige que pneu e veículo atual/destino pertençam ao mesmo par; até CORE verifica a montagem real. Retirada usa localização confirmada no mesmo par; não realiza transferência entre garagens. O nome legado deriva do veículo confirmado e não concede acesso. A instalação bloqueia baixa, status sucata e coleta aberta identificada; identidade de coletas legadas sem UID ainda precisa de revisão.

Bloqueios de linha protegem vínculo, escopo, mapeamentos e pneu durante a transação; evento e mapa histórico são gravados juntos. A restrição de posição única e triggers vigentes permanecem. O teste cobre sucesso das cinco operações, negação por perfil/empresa/garagem, vínculo múltiplo, montagem cruzada, registro sem mapa, destino indevido, tentativa de bypass pela função privada, falha de evento com rollback e revogação. Não realiza teste concorrente específico deste candidato ainda; futuros fluxos de transferência, envio e aprovação devem adotar a mesma ordem de bloqueios, testar concorrência e erros de retry.

Antes de ativar: revisar proprietário e grants do núcleo, confirmar schemas expostos, executar advisors e testes Auth/PostgREST em homologação; validar campos reais e nomes cadastrais, regras de coleta/baixa e snapshots. O frontend e as migrations vigentes seguem intactos. Coletas/retornos, conferências, ajustes, sucatas, financeiro, importações, administração, auditoria e aprovações continuam pendentes de escrita segregada. Nenhuma alteração em produção.

## Conferências de estoque

Veja [escrita segregada de conferências](etapa-6-escrita-estoque.md), com validação do saldo, snapshot e vínculo histórico atômico. Ajustes de estoque permanecem fechados.
