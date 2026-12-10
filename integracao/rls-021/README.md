# RLS por serviço na integração

A [migration 021](../../migrations/021_rls_public_por_servico.sql) aplica a [matriz da issue #25](https://github.com/zzMaverick/BDSD/issues/25) às 16 tabelas de negócio de `public`. A [decisão da #27](https://github.com/zzMaverick/BDSD/issues/27#issuecomment-7572344442) atribui o cadastro de empresas e perfis a Fornecimentos. Esse serviço também cadastra a origem principal e completa cidade e UF quando faltam. Mercado e Pedidos podem consultar a origem.

As migrations 017 a 020 correspondem aos arquivos do [deploy de integração](https://github.com/zzMaverick/BDSD/actions/runs/48123956801). O runner confere os checksums. Preserve os arquivos já aplicados.

## Ordem de implantação

1. **Infra.** Aplique [infra-rls.patch](patches/infra-rls.patch) na raiz de [portal-b2b-kit-infra](https://github.com/Printf-PedroCardoso/portal-b2b-kit-infra) e atualize o script de permissões usado pelo runner antes da 021. O script antigo reaplica privilégios amplos ao final de cada deploy. A RLS continua filtrando linhas, mas a leitura por coluna se perde e serviços que leem empresas passam a ver também `senha_hash`.
2. **Produtos.** Prepare [produtos-rls.patch](patches/produtos-rls.patch) no [Sistema-MicServ-SD](https://github.com/davicalvarenga/Sistema-MicServ-SD/tree/cc9ca7b543946f62e83bfcfd0f29bc8707f454f2). O adaptador consulta `public.produto_tem_movimentacao(uuid)` para saber se há referências nas quatro tabelas protegidas e mantém a consulta a `fornecimentos.oferta`. Suspenda as requisições de Produtos durante a troca para evitar leituras incompletas pelo adaptador antigo.
3. **Banco.** Confira as migrations até a 020 no histórico e os nove logins de serviço. Execute a 021 pelo runner, uma única vez, com o proprietário das tabelas. Se encontrar políticas anteriores, a migration aborta para permitir revisão. As [instruções da 021](../../migrations/README.md#implantação-da-021) detalham permissões e pré-requisitos.
4. **Retomada.** Reinicie Produtos com o adaptador atualizado após a 021. Ele detecta a função na inicialização. Confira o [inventário de permissões](../../auditoria/permissoes_public.sql) e valide os acessos com as credenciais de cada serviço.

Para cada patch, execute `git apply --check /caminho/do/arquivo.patch` na raiz do projeto de destino e depois `git apply /caminho/do/arquivo.patch`. Os patches são arquivos de integração. O runner do BDSD não os executa.

## Correção de uma instalação que já recebeu a 021

A [migration 024](../../migrations/024_preservar_leitura_empresa.sql) recompõe as permissões de leitura de `public.empresa` para os três logins afetados e preserva a lista de colunas nas reaplicações do kit antigo. Logística e Transportadoras leem `id`, `nome_fantasia`, `razao_social` e `telefone`. Fornecimentos lê `id`. A verificação usa `has_column_privilege` e dispensa a consulta de valores sensíveis. Uma permissão herdada que sobreviva à correção dos privilégios diretos faz a transação falhar para revisão.

A atualização do script instalado na app1 está no [PR da Infra](https://github.com/Printf-PedroCardoso/portal-b2b-kit-infra/pull/18). A versão do adaptador que consulta a função da 021 está no [PR de Produtos](https://github.com/davicalvarenga/Sistema-MicServ-SD/pull/73). Após a publicação da imagem, confira `com_movimentacao` na consulta e na listagem de um produto com pedido conhecido. A [issue #34](https://github.com/zzMaverick/BDSD/issues/34) acompanha a implantação.

## Validação local

Na raiz do BDSD, com os binários do PostgreSQL 17.6, execute

```sh
python3 06_executar_testes.py --bin-dir /caminho/para/postgresql-17.6/bin --organizacao
```

O executor cria e encerra um cluster temporário. O [teste de RLS por serviço](../../ci/verificar_rls_public.sql) usa a massa fictícia do script 03, repete as operações após simular os privilégios amplos da Infra e desfaz as alterações. Execute-o apenas em banco descartável.

- A [suíte integrada](evidencias/testes-integrados.json) passou nos 47 critérios SQL, no fluxo de Mercado e nos ensaios de RLS. O isolamento por comprador usa papéis de laboratório e requer que o serviço assuma o papel da empresa em cada transação para ser adotado em integração.
- O [teste de leitura por login](evidencias/leituras-por-login.json) registra 288 verificações com nove logins, 16 tabelas com dados e dois cenários de permissões. Cada consulta tentou ler um identificador. “Sem privilégio” corresponde ao SQLSTATE 42501 e “zero linhas” indica que a consulta não expôs registros. Esse ensaio não verifica todas as colunas.
- O adaptador de Produtos foi testado com psycopg2, incluindo bloqueio de alteração e exclusão de produtos com movimentação. A migration também foi executada com um proprietário sem privilégios de superusuário.
