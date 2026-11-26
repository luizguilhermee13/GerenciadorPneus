# Gerenciador de Pneus

Sistema React e Vite integrado ao projeto Supabase ControlePneus-Frota. Inclui cadastro e pesquisa por empresa e fogo, inventários, análises de estoque, recapagem, registros de movimentação, pressão, odômetro e situação de equipamentos.

## Usar

A página inicial abre a frota. A opção **Demonstração** usa dados locais para experimentar os quatro módulos operacionais. No banco real, a empresa e o número de fogo identificam o pneu, inclusive quando começam com zero.

Para operar, abra um módulo e selecione **Primeiro acesso**. Cadastre seu e-mail e senha e confirme o e-mail quando solicitado. Um administrador deve autorizar o usuário confirmado. Depois saia e entre novamente para atualizar a sessão. No SQL Editor, substitua o marcador pelo UUID conferido em Authentication → Users:

```sql
update auth.users
set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb) || '{"frota_operador":true}'::jsonb
where id = '<UUID_DO_OPERADOR>'::uuid and email_confirmed_at is not null;
```

## Desenvolvimento

Com Node 22.14 ou posterior, instale as dependências com `npm ci` e execute `npm run dev`. A aplicação usa `VITE_SUPABASE_URL` e `VITE_SUPABASE_ANON_KEY`. Gere a distribuição com `npm run build`.

As migrações em `supabase/migrations` integram a estrutura existente de frota e recapagem. O cadastro real usa as colunas de texto `Emp` e `Nr Pneu` e mantém os identificadores históricos em `uid`. A coleta grava nota, itens e alterações nos cadastros na mesma transação. O controle de KM registra o odômetro do veículo.
