# Roteiro de validação do ambiente demonstrativo

A evolução do GerenciadorPneus está em revisão no [PR #4](https://github.com/luizguilhermee13/GerenciadorPneus/pull/4). Este roteiro acompanha a revisão das cinco etapas, sem indicar que as mudanças já foram integradas à main.

## Ambiente de teste

Abra o [preview da Vercel](https://gerenciador-pneus-git-feat-et-9fdea4-luizguilhermee13s-projects.vercel.app). Utilize os perfis demonstrativos Operador e Consulta. Os dados são fictícios e as alterações são descartadas ao recarregar a página.

## Validação funcional

- [ ] Conferir indicadores, filtros e navegação em tela pequena.
- [ ] Gravar uma conferência de estoque com divergência e verificar histórico e CSV.
- [ ] Instalar e retirar um pneu de um veículo fictício; registrar sulco e calibragem e conferir o rastreio.
- [ ] Verificar envio e retorno de coleta; impedir o recebimento repetido do mesmo item.
- [ ] Testar análise, aprovação e baixa de sucata e verificar os bloqueios de operações posteriores.
- [ ] Lançar uma nota fictícia com múltiplos itens e parcelas, registrar um pagamento e conferir os totais.
- [ ] Importar um arquivo de exemplo válido e outro com inconsistências; conferir a recusa de duplicidades.
- [ ] Comparar os relatórios filtrados com as exportações.
- [ ] Entrar como Consulta e conferir a ausência dos controles de gravação.

## Registro de problemas

Ao encontrar um erro, anote o módulo, o perfil, a sequência de ações, o resultado esperado e o resultado observado. Use somente dados fictícios nas capturas de tela.

## Limites da validação

O preview não substitui a homologação em um Supabase separado. Antes de uma implantação real, ainda é necessário validar as migrações, permissões, integrações legadas, regras de negócio e procedimentos de backup e reversão. Não use o banco de produção para testar operações de escrita.

O [PR #4](https://github.com/luizguilhermee13/GerenciadorPneus/pull/4) permanece o local de revisão das alterações funcionais.
