# Homologação e implantação

## 1. Criar o ambiente separado

1. Em **New project** no Supabase, crie um projeto como
   `gerenciadorpneus-homologacao`. Anote a referência do projeto, a região e
   a forma de conexão. Use credenciais exclusivas e mantenha o projeto
   separado de produção em todos os clientes e no provedor de deploy.
2. Com aprovação e acesso administrativo de leitura, use a [consulta de auditoria](auditoria-permissoes.sql) e levante o catálogo
   original em **SQL Editor**. Registre versão, extensões, schemas expostos,
   tabelas, colunas, índices, políticas, ACLs, funções, views e gatilhos.
   Exporte apenas estrutura. Por exemplo, em um cliente PostgreSQL
   compatível com a versão do servidor:

   ```bash
   pg_dump --schema-only --no-owner --schema=public --file=estrutura-public.sql
   ```

   Configure a conexão do cliente fora do arquivo pelo painel **Connect**.
   Revise o SQL e inclua schemas auxiliares identificados na auditoria. Remova
   credenciais, endpoints de produção, assinaturas de webhooks, cron jobs e
   outras integrações ativas. Guarde o catálogo original de privilégios
   separado para comparação. Não copie registros, usuários, Storage, senhas,
   tokens ou dados de produção.
3. No projeto de homologação, habilite as extensões necessárias, confira os
   papéis e schemas gerenciados e restaure o SQL revisado. Use PostgreSQL 15
   ou superior para `security_invoker` nas views. Não sobrescreva estruturas
   gerenciadas de Auth, Storage ou extensões. Compare o catálogo de destino
   com o inventário revisado antes de aplicar migrações.
4. No **SQL Editor** de homologação ou por um executor de migrações apontado
   para esse projeto, aplique os arquivos listados abaixo na ordem indicada.
   Execute cada arquivo integralmente, com parada no primeiro erro. O
   SQL termina com COMMIT. Não execute parte de um arquivo deixando
   alterar privilégios sem concluir as políticas correspondentes.

## 2. Ordem das migrações

| Ordem | Arquivo | Efeito |
|---|---|---|
| 1 | `202611280001_acesso_frota.sql` | Auth, RLS, fechamento de grants e RPC de envio |
| 2 | `202611290001_conferencia_estoque.sql` | Configurações, prévia e snapshots de estoque |
| 3 | `202611290002_regras_conferencia.sql` | Precedência de situação, vidas de reforma e justificativa |
| 4 | `202611290003_operacao_pneus.sql` | Montagens, eventos, CORE e proteção do cadastro vinculado |
| 5 | `202611300001_rastreio_coletas.sql` | Identidade do pneu no item de coleta |
| 6 | `202611300002_sucateamento.sql` | Motivos, fluxo de baixa e bloqueios |
| 7 | `202611300003_financeiro.sql` | Fornecedores, notas, itens, parcelas e pagamento |
| 8 | `202611300004_importacoes.sql` | Importação transacional e auditoria de lote |
| 9 | `202611300005_consolidacao.sql` | Retorno atômico, auditoria, índice de coletados pendentes e resumo de calibragem |

Antes do passo 9, verifique em leitura se há UID vinculado com duas coletas
abertas na cópia. O índice novo rejeita duplicidades preexistentes. Não apague
ou remapeie históricos para forçar a migração. Se a revisão real confirmar
integrações que atualizam situação diretamente, migre-as para a RPC ou
aprove uma adaptação antes de retirar o grant antigo.

```sql
begin read only;
select pneu_uid, count(*)
from public.itens_coleta
where pneu_uid is not null and status_item = 'NA REFORMADORA'
group by pneu_uid having count(*) > 1;
rollback;
```

## 3. Contas, configuração e dados fictícios

1. Em **Authentication → Users**, crie três usuários de teste com e-mail e
   senha. Use uma conta sem perfil, uma para leitura e outra para operação.
   Se o sistema só aceitar usuários internos, desative cadastro público.
   Configure Site URL e Redirect URLs do ambiente quando usar fluxos que
   dependam de redirecionamento.
2. No backend administrativo do **projeto de homologação**, use o UUID de
   cada conta visto no painel para atribuir o perfil:
   `supabaseAdmin.auth.admin.updateUserById(id, { app_metadata: { frota_perfil: "consulta", frota_operador: false } })`.
   Use `operador` para a terceira conta. Preserve metadados necessários;
   não configure autorização em `user_metadata`. Faça login novamente para
   obter o token atualizado. Nunca envie a chave administrativa ao navegador.
3. Crie registros fictícios com as relações necessárias. Inclua garagens,
   dois ônibus, dois pneus com o mesmo fogo em empresas diferentes,
   DOT com zeros, um pneu sem medição, montagem confirmada, nota parcelada,
   coleta antiga sem vínculo e dois registros com o mesmo sulco. Inclua
   categorias, reformadora e motivos fictícios. Os exemplos do repositório
   são para ensaio, jamais para importação automática em produção.
4. Configure no frontend `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY` da
   homologação. A chave pode ser publicável ou anon legada. Confira nos
   logs de rede que o app está apontando para a referência correta. O
   preview público deste PR já usa um simulador em memória; use uma
   implantação autenticada distinta se quiser apontar para homologação.

## 4. Checklist de aceite e implantação

- [ ] Anônimo e conta sem perfil não leem nem gravam os objetos esperados.
- [ ] Consulta pode ver e exportar e recebe recusa de gravação no banco.
- [ ] Operador registra montagem, retirada, sulco, calibragem, coleta,
  retorno, sucata, despesas e importações pelos fluxos autorizados.
- [ ] Duas sessões concorrentes não gravam o mesmo retorno. Uma linha inválida
  não deixa o lote parcialmente recebido.
- [ ] Valide planilhas/Transnet, OCR com fotos fictícias, webhooks e
  integrações, com destinos autorizados de homologação.
- [ ] Valide gatilhos legados, coletas antigas sem empresa, indicadores sem
  informação, RLS/grants efetivos e plano de segregação financeira.
- [ ] Revise as configurações da Vercel que passarão a fornecer as variáveis
  públicas, pois o arquivo com a configuração local saiu do Git.
- [ ] Capture o catálogo, backup, referência do app, responsáveis pela
  janela, critérios de interrupção e quem aprova a reversão.
- [ ] Ensaie toda a reversão numa cópia. Peça autorização explícita para
  qualquer alteração em produção ou merge na main.

## 5. Backup e reversão

Faça backup do estado a restaurar e preserve o dump de schema/grants e
inventário das migrações. Verifique disponibilidade e retenção de backups/PITR
no plano escolhido. Confira a restauração em projeto separado, inclusive
as configurações que não pertencem ao banco. Não use backups de produção com
registros reais para alimentar a homologação.

Falhas antes do COMMIT pedem ROLLBACK. Depois, interrompa novas gravações e
use uma versão autenticada compatível, ou corrija a mudança com uma migração
revisada. O frontend anterior que atualiza retorno por tabela pode precisar
ficar em manutenção até a versão compatível. Se necessário, restaure em
projeto separado, compare schema e dados e reconcilie gravações posteriores.
Restaurar grants antigos pode reabrir acesso anônimo; solicite autorização
específica. Não use a recuperação completa só para reverter permissões.
