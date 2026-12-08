# Etapa 6.2 — Leitura de estoque e conferências físicas

Candidato de homologação, não é migração pronta para produção. Depende dos ensaios de catálogo, frota e operação. Não modifica as migrations vigentes, nem o frontend.

- O novo estimar_estoque_escopo recebe empresa textual, ID de garagem, localização e medida. Não utiliza o nome legado da garagem para autorizar ou agregar. A seleção exige o vínculo ativo, limita pneus e regras ao par pedido, preserva a precedência de status sobre vida, o reconhecimento de R7/R8 e outras vidas reformadas e a categoria Sem classificação.
- As categorias e localizações configuradas têm mapeamentos explícitos por par. Não disponibilizar regras particulares de outros pares; se houver múltiplos vínculos, a RPC ainda restringe as regras ao par solicitado. O cadastro administrativo futuro deverá confirmar o conjunto completo e correto de regras por par antes de permitir contagens reais; não há preenchimento automático.
- Uma chamada não autorizada ou com localização não confirmada retorna zero linhas; uma chamada autorizada e configurada sem pneus retorna linhas com saldo zero. A futura interface deve distinguir estes resultados.
- Conferências históricas têm mapeamento explícito por snapshot. Como o cadastro legado guarda apenas nome de garagem, o responsável pela confirmação deve verificar a origem de todas as linhas e observações. Snapshots mistos ou sem origem comprovada não recebem mapeamento; não os dividir nem recalcular automaticamente. Mudanças atuais de escopo não alteram o histórico.
- Todas as escritas continuam bloqueadas, incluindo a RPC privilegiada de registrar conferência, edição de regras, alteração de escopo e ajustes. A RPC antiga por nome permanece bloqueada. A tabela legada auditoria_inventario permanece fechada: a fixture não representa seu conteúdo real.
- Próximo passo de estoque: regra de provisionamento e versionamento das configurações, validação do snapshot e gravação transacional do escopo, proteção da transferência, aprovação de ajustes e segregação do inventário legado após confirmar sua estrutura. Não há segregação completa de escrita nem integração da interface neste incremento.

## Teste automatizado

tests/leitura-estoque-escopos.sql usa o PostgreSQL descartável do CI e rollback. Cobre códigos 027/27, mesmo ID de garagem com empresas diferentes, nomes de garagem idênticos, múltiplos vínculos, regras exclusivas, precedência de status, reforma acima de R4, medida/localização, pneu sem mapa, estoque vazio, histórico misto, tentativa de escrita e revogação. Não utiliza credenciais reais nem acessa Supabase de produção.

Antes de deploy, verificar permissões e configuração da Data API na homologação e testar Auth/PostgREST, performance e consistência dos dados. Referência de RLS: https://supabase.com/docs/guides/database/postgres/row-level-security

## Quinto incremento

Veja [leitura da reformadora e sucateamento](etapa-6-leitura-reformadora.md). Mantém fechadas as coletas mistas ou sem confirmação e não libera gravações.
