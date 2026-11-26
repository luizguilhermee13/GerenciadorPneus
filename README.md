# Gerenciador de Pneus

Aplicação React e Vite para acompanhar pneus de frota, coletas para recapagem, inventários e registros de operação.

## Rodar o projeto

Com Node 22.14 ou posterior, rode `npm ci` e `npm run dev`. Abra o endereço exibido no terminal. O cliente usa as variáveis existentes `VITE_SUPABASE_URL` (URL do projeto) e `VITE_SUPABASE_ANON_KEY` (chave pública). Para gerar a versão de distribuição, rode `npm run build`.

Em **Início → Demonstração**, experimente os quatro novos módulos. Use a empresa **27**, o fogo **00123** e o carro **1001**. A demonstração grava somente no navegador. As outras áreas da página inicial acessam as tabelas reais do projeto configurado.

## Usar os registros no Supabase

1. Em uma cópia de teste do banco da frota, aplique `supabase/migrations/202611260001_operacoes_frota.sql` uma vez. O arquivo cria uma tabela de histórico, índices, políticas e um gatilho. As tabelas existentes `public.pneus` (empresa, numero_fogo, posicao) e `public.carros` (numero_carro) são pré-requisitos.
2. Em Authentication, identifique o UUID de um usuário autorizado. Um administrador pode executar o comando abaixo no SQL Editor, substituindo o marcador pelo UUID correto. Depois, entre novamente pelo formulário do módulo para renovar a sessão.

   ```sql
   update auth.users
   set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"frota_operador":true}'::jsonb
   where id = '<UUID_DO_OPERADOR>'::uuid;
   ```

3. O operador precisa ter acesso de leitura aos carros e pneus da sua frota e de atualização à posição em pneus. O gatilho respeita as políticas existentes nessas tabelas. O histórico novo é compartilhado entre operadores autorizados desta frota.
4. Abra **Movimentações** e registre a nova posição de um pneu da base de teste. Confira a posição em **Pneus → Busca Geral**. A mudança de posição e seu histórico são gravados juntos. Em **Calibragem**, registre a pressão medida. Em **Controle de KM**, informe o odômetro do veículo (leituras decrescentes são recusadas). Em **Equipamentos**, use o mesmo identificador para acompanhar mudanças de situação. Cada módulo inclui histórico paginado e impressão da página atual.

A movimentação atualiza o campo de posição do cadastro. O controle de KM registra o odômetro do veículo. A quilometragem individual de um pneu depende do histórico de instalação e retirada, e este fluxo não a calcula.
