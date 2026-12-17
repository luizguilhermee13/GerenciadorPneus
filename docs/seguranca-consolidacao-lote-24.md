# Lote 24 — Segurança e consolidação (17/12/2026)

Base conferida no GitHub: 1c9cc77635a84da4d3dee465c45fe05e8ef3a404. ZIP da main comparado por SHA Git de cada blob. PR #4 (0c58987) consultado como referência; sem merge nem execução de propostas SQL.

## Código

- Validação compartilhada de URL e chave pública Supabase antes de compilar e criar o cliente. JWT legado deve declarar role anon e, para domínio Supabase hospedado, corresponder ao projeto. Chaves publishable aceitas; chaves administrativas e valores inválidos rejeitados sem imprimir seu conteúdo. Isso é uma barreira contra erro de configuração, não uma validação criptográfica do JWT nem substituto de RLS.
- Perfis centralizados: Consulta e Operador, com precedência da flag booleana legada, somente app_metadata, bloqueio de conta anônima no cliente. Autorização efetiva permanece no banco.
- Removidos serviços REST sem consumidores no código atual, que consultavam relação legada e enviavam a chave pública como Bearer.
- Configurações locais ignoradas e exemplo sem valores reais. O .env já rastreado contém chave anon pública; mantém-se provisoriamente para preservar o deploy. Antes de removê-lo, configurar e testar as variáveis no provedor de publicação e CI. Ignorar o arquivo não deixa de rastreá-lo; não reescrever histórico.
- Novos testes de configuração e perfis incorporados à CI. Nenhuma alteração de layout, dados ou migrations.

## Auditoria remota somente leitura

Projeto confirmado: ControlePneus-Frota (ghbbleysmtkwuwuoiexq). Consulta de catálogo: 22/22 tabelas públicas com RLS ativo, zero relações públicas com grants de tabela ao anon, zero funções públicas executáveis por anon, zero funções SECURITY DEFINER públicas, 7 triggers não internos; 7.093 pneus e 544 veículos. São verificações de catálogo, não teste de autorização de ponta a ponta.
Advisor: 24 objetos descobríveis via GraphQL autenticado e proteção de senhas vazadas desligada. Não prova exposição de linhas; revisar antes de modificar grants. Perfis continuam globais; nenhuma segregação nova.
Histórico remoto: 10 migrações, incluindo 20261126221459 e 20261126221508 ausentes do diretório local; 202611280001 está na main mas não no histórico remoto. Não reaplicar automaticamente. As oito migrações de 15/12 constam em ambos. Revisar dependências e baseline em homologação.
Não foram executadas operações de escrita, migrations, logins ou testes sobre registros produtivos. Nenhum outro Supabase foi acessado.

## Próximos portões

1. Confirmar variáveis no deploy, retirar .env rastreado sem force push e testar publicação. Revisar histórico sem expor valores.
2. Validar autenticação real e RLS por perfil, políticas e grants privados, GraphQL e Storage, integração HTTP/navegador em ambiente de homologação autorizado.
3. Conciliar histórico de migrações e testar concorrência, escrita e rollback; aproveitar propostas de escopos do PR individualmente, somente após compatibilização.
4. Confirmar montagens fisicamente; nunca inferir vínculos históricos. Continuar retorno de coletas, baixa, estornos e equipamentos nos lotes posteriores.

Rollback de código: novo commit de reversão na main, sem force push. Não há migração nova a reverter.

## Dependências e validações
A auditoria inicial de dependências de produção registrou 14 alertas (1 crítico,
11 altos, 2 moderados). Axios e Sharp não possuíam consumidores após a retirada
dos serviços legados. Removidos ambos; `npm audit fix` sem --force atualizou
versões compatíveis (Vite 7.3.8, React Router 7.18.8) e retornou zero alertas no
momento da execução. Isso não certifica ausência de vulnerabilidades futuras.
O lockfile é parte da entrega.
