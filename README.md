# Banco de dados do Portal B2B

Implementação inicial do contrato DR-BD-002 v1.0. Alvo original: **PostgreSQL 17.6**, banco **portal_b2b**, schema **public**. A estrutura inicial contém 13 tabelas, 107 colunas, 13 PKs UUID, 5 unicidades adicionais, 4 CHECKs, 25 FKs e 19 índices de apoio.

**Resultado histórico da versão 1.0: 49/50 critérios (98%).** O CA-050 daquela versão recebeu zero. A validação do CA-050 da versão 1.1 está pendente. [Resultado da versão 1.0](RESULTADO_VALIDACAO.md) · [Roteiro de validação da versão 1.1](REVISAO_REQUISITOS.md#5-critérios-de-validação)

## Arquivos

| Arquivo | Finalidade |
| --- | --- |
| 00_criar_banco.sql | Criação do banco fora de transação, conectado a outro banco. |
| 01_estrutura.sql | Tabelas, constraints e índices, em uma transação. |
| 02_carga_perfis.sql | Somente COMPRADOR, FORNECEDOR e TRANSPORTADORA, com UUID e ativo gerados por padrão. |
| 03_dados_demonstracao.sql | Massa fictícia relacionada, para uma instalação isolada. |
| 04_consultas_validacao.sql | Q-001, Q-002, Q-003 e inspeção do catálogo Q-004. |
| 05_testes_aceitacao.sql | Verificador psql para 47 critérios, erros SQLSTATE e transações. |
| 06_executar_testes.py | Cria um cluster nativo novo, executa os scripts e comprova persistência após reinício. |
| Requisitos_Originais.md | Especificação dos requisitos do banco de dados, com revisão documentada. |
| REVISAO_REQUISITOS.md | Justificativa técnica, histórico e critérios de validação da revisão do RNF-002 e do CA-050. |
| RESULTADO_VALIDACAO.md | Resultado observado e matriz dos 50 critérios. |
| evidencias/ | Logs, CSV de resultados, metadados, hashes e descrição do ambiente. |
| SHA256SUMS.txt | Hashes do conteúdo entregue, sem incluir o próprio arquivo de hashes. |

Não é necessário instalar pgcrypto para gen_random_uuid() no alvo especificado. Não há dependência de frontend, API, ORM, Kafka ou um portal previamente instalado.

## Instalação do banco do grupo

Requisitos: servidor PostgreSQL 17.6 acessível, cliente psql, um usuário com permissão para criar banco e objetos, e uma **base nova**. Os comandos a seguir são executados no terminal, dentro da pasta extraída. Substitua `seu_usuario` pelo usuário da sua instalação. Quando houver solicitação de senha, use a credencial local; nenhuma senha real acompanha os arquivos.

1. Conecte ao banco administrativo `postgres` e crie `portal_b2b`, fora de uma transação:

```sh
psql -X -v ON_ERROR_STOP=1 -h localhost -U seu_usuario -d postgres -f 00_criar_banco.sql
```

2. Conecte ao banco recém-criado e instale a estrutura:

```sh
psql -X -v ON_ERROR_STOP=1 -h localhost -U seu_usuario -d portal_b2b -f 01_estrutura.sql
```

3. Na mesma base, aplique os três perfis iniciais:

```sh
psql -X -v ON_ERROR_STOP=1 -h localhost -U seu_usuario -d portal_b2b -f 02_carga_perfis.sql
```

A estrutura e a carga usam BEGIN/COMMIT. ON_ERROR_STOP interrompe a execução quando há erro. Não use a opção `-1`/`--single-transaction` para reunir a criação do banco com os demais scripts. Se uma etapa falhar, interrompa o fluxo e confira a mensagem. Não anuncie conclusão das etapas seguintes.

A instalação não é idempotente. Rodar novamente a criação, a estrutura ou a carga pode falhar por banco, objetos ou unicidades já existentes. Nenhum script de instalação apaga, limpa ou migra uma base anterior. Se `portal_b2b` já existir, utilize outro servidor/cluster novo para esta instalação, preservando a base existente.

Os arquivos 00 a 04 contêm SQL para execução na conexão indicada. O arquivo 05 contém também metacomandos específicos de psql e não deve ser colado no Query Tool do pgAdmin. Use psql ou o PSQL Tool do pgAdmin para esse arquivo.

## Experimento isolado da versão 1.0

O executor Python reproduz o ensaio do modelo inicial com os critérios da versão 1.0. Para reproduzir o pacote histórico com os mesmos arquivos e hashes, use a [revisão original](https://github.com/zzMaverick/BDSD/tree/c07e0e30fe1db32a1bdbac9a5a886779d75d7842).

O executor usa um **cluster novo**, separado do banco de trabalho do grupo. Requisitos adicionais: Python 3.9 ou superior e os binários `initdb`, `pg_ctl`, `psql` e `postgres` do PostgreSQL 17.6. Não são necessários pacotes pip. No Linux, execute com usuário sem privilégios de root.

Windows, usando PowerShell e ajustando a pasta de instalação se necessário:

```powershell
py .\06_executar_testes.py --bin-dir "C:\Program Files\PostgreSQL\17\bin" --work-dir ".\teste_b2b_01"
```

Linux, ajustando a pasta dos binários:

```sh
python3 06_executar_testes.py --bin-dir /usr/lib/postgresql/17/bin --work-dir ./teste_b2b_01
```

A pasta de trabalho informada precisa **não existir**. O executor recusa pasta existente, confere a versão 17.6, escolhe uma porta local temporária, cria o banco portal_b2b no cluster novo e aplica 00 a 05. Depois fecha normalmente o servidor, reabre o armazenamento, compara os dados confirmados e encerra o servidor. O cluster fica preservado na pasta de trabalho para inspeção; não há remoção automática.

O isolamento de teste usa escuta somente em 127.0.0.1 e autenticação trust no cluster local descartável. Ele não configura hospedagem ou credenciais de produção. As variáveis de conexão PostgreSQL herdadas são removidas do processo de teste; host, porta, banco e usuário são definidos explicitamente.

Os resultados ficam em `teste_b2b_01/evidencias`. `execucao.log` registra as etapas e códigos de saída; `resultados_sql.csv` reúne os 47 critérios SQL; `matriz_aceitacao.csv` inclui os 50 critérios; `resultado.json` informa ambiente, valores anteriores/posteriores ao reinício e hashes dos arquivos executados. A execução retorna código 0 quando comprova 49 critérios e registra CA-050 como não atendido. Esse resultado corresponde à versão 1.0. A matriz gerada pelo executor usa a redação histórica do CA-050.

O teste de SAVEPOINT produz deliberadamente um erro de unicidade. Somente essa instrução suspende ON_ERROR_STOP. O verificador salva o SQLSTATE, executa ROLLBACK TO SAVEPOINT, exige 23505, corrige a inserção e conclui com COMMIT. Um erro diferente ou a aceitação indevida fazem o teste falhar. Os demais testes negativos usam subtransações e propagam qualquer SQLSTATE diferente do esperado.

## Demonstração manual em um servidor de testes

Use um **servidor/cluster separado**, com a instalação nova de 00, 01 e 02 já concluída. Não rode 03 ou 05 na base de trabalho do grupo. Nos comandos abaixo, `localhost` precisa apontar para seu servidor isolado; acrescente `-p` com a porta desse servidor se ela for diferente de 5432.

```sh
psql -X -v ON_ERROR_STOP=1 -h localhost -U seu_usuario -d portal_b2b -f 03_dados_demonstracao.sql
psql -X -v ON_ERROR_STOP=1 -h localhost -U seu_usuario -d portal_b2b -f 04_consultas_validacao.sql
psql -X -v ON_ERROR_STOP=1 -v ambiente_teste=isolado -h localhost -U seu_usuario -d portal_b2b -f 05_testes_aceitacao.sql
```

O marcador `ambiente_teste=isolado` é uma confirmação operacional exigida pelo verificador; não cria isolamento por si mesmo. O isolamento real é fornecido pelo servidor separado ou pelo executor 06. Não use o marcador para liberar execução em uma base de trabalho.

A massa possui três empresas, dois perfis para a compradora, quatro associações no total, dois endereços, categoria, produto, negociação, fornecimento de 10.1234 com saldo 100, demanda de 5, pedido de 50.6170, transportadora, solicitação e duas cotações da mesma transportadora de 9.0000 e 8.0000. Os CNPJs e e-mails @b2b.test são fictícios. O valor de senha_hash é um marcador identificado como não utilizável para login.

Em Q-001, a compradora aparece com dois perfis. Em Q-002, comprador e fornecedor aparecem separados, sem senha_hash. Em Q-003, o frete 8.0000 aparece antes de 9.0000. Q-004 mostra os tipos, padrões, nulidade, constraints e 37 índices totais; 19 deles são os índices explícitos, 13 vêm das PKs e 5 das unicidades.

O arquivo 05 não é uma carga de uso real: ele deixa dois perfis adicionais de teste, TESTE_COMMIT e TESTE_SAVEPOINT, e altera o telefone da compradora para 62911110044 para comprovar confirmação. O saldo de fornecimento retorna a 100. Os perfis adicionais existem somente na execução experimental; o arquivo 02 continua inserindo exatamente os três perfis obrigatórios. Para repetir o experimento, use outro cluster novo.

## Resultado histórico da versão 1.0

Nesta entrega, a execução em PostgreSQL 17.6 nativo comprovou CA-001 a CA-049, incluindo o contrato das 13 tabelas, inclusões automáticas de UUID, campos opcionais nulos, padrões, quatro casas decimais, erros 23505/23503/23502/23514, consultas e transações. CA-045 foi comprovado com encerramento normal e reabertura do servidor, sem alegação de recuperação após pane ou restauração de backup.

CA-050 recebeu zero na versão 1.0, que exigia nove bancos independentes. A situação da versão 1.1 é acompanhada na [revisão de requisitos](REVISAO_REQUISITOS.md).

Não foram acrescentados triggers, cálculos automáticos de total/comissão, validação de perfil por FK, baixa automática de estoque, validação de formato de CNPJ, domínio fechado de status, exclusividade de endereço principal ou unicidades que o documento não solicita. Permanecem lacunas de negócio já declaradas, como unidade de raio_atendimento, faixas de avaliação, coerência entre produtos/participantes e relação entre cotação selecionada e solicitação. O banco preserva o contrato explícito.

O ambiente usado aqui foi um contêiner com apenas o UID 0 mapeado. Para executar o PostgreSQL nativo nesse namespace, houve uma adaptação de UID limitada ao ambiente efêmero. Ela está descrita com transparência em `evidencias/AMBIENTE_VALIDACAO.md`, juntamente com a origem oficial da versão, o checksum, a configuração de compilação e o registro da correção de tipo no verificador CA-046 antes da execução válida. O adaptador não é carregado pelo executor entregue e não deve ser usado em produção.

O hash da especificação original e os hashes dos scripts executados estão em [evidencias/resultado.json](evidencias/resultado.json). O relatório e a matriz registram o resultado observado na versão 1.0.

## Schema usuarios (Identity-Service)

As migrations 001 a 004 criam o schema `usuarios` do `usuarios-service` (issues #3 e #15) e são as mesmas da `main`, já aplicadas no RDS: o DDL gerado pelo EF Core, a migration `AddUserProvisioning`, os privilégios de runtime e a leitura do histórico do EF Core pelo `svc_usuarios`. O serviço conecta como `svc_usuarios` e usa a role `identity_app` nas tabelas com RLS por tenant. A migration 003 aborta se uma das duas roles tiver `BYPASSRLS`. O `usuarios-service` não usa `public.empresa` nem `public.perfil`. O `seed-demo.sql` do Identity-Service não é aplicado.

## Schema demanda (demanda-service)

A migration 007 cria o schema `demanda` (issue #16) só com o que não existe no `public` nem pode ser calculado dele: destino, usuário criador, cancelamento e frequência em segundos (`detalhe`), ocorrências da recorrência, idempotência do consumidor e outbox. A demanda, o comprador, o produto e a empresa ficam no `public`; a unidade da demanda é `public.produto.unidade_medida`, e o próximo slot é calculado das ocorrências. `detalhe` e `ocorrencia` têm FK para `public.demanda`.

## SKU e unicidade de produtos

A [migration 026](migrations/026_sku_e_unicidade_produto.sql) adiciona o campo opcional `public.produto.sku`, único sem distinção de maiúsculas/minúsculas. Também impede nomes vazios e nomes duplicados após normalizar caixa e espaços dentro da mesma categoria e unidade de medida. A migration aborta se encontrar colisões no catálogo existente, sem apagar ou mesclar produtos.

## RLS por serviço no banco integrado

A [migration 021](migrations/021_rls_public_por_servico.sql) protege as 16 tabelas de negócio de `public`. O [guia da issue #25](integracao/rls-021/README.md) reúne os ajustes de Infra e Produtos, a ordem de implantação e os resultados dos testes. O isolamento de compradores por empresa permanece no laboratório.

Para validar as migrations e as políticas em um PostgreSQL 17.6 descartável, execute na raiz do repositório

```sh
python3 06_executar_testes.py --bin-dir /caminho/para/postgresql-17.6/bin --organizacao
```

## Trilha de auditoria

A [migration 022](migrations/022_trilha_auditoria.sql) registra no schema `auditoria` quem inseriu, alterou ou apagou dados de negócio, quando, e o estado antes e depois, seguindo a Aula 09 (slides 7, 20 e 22). As tabelas existentes não foram alteradas, e as 13 tabelas base do DR-BD-002 ficam fora porque o contrato proíbe trigger nelas. Consulta, cobertura, dados ocultos e limites estão em [migrations/README.md](migrations/README.md#trilha-de-auditoria-022).

## Funções de acesso por tipo de usuário

A [migration 025](migrations/025_catalogo_funcoes_acesso.sql) cadastra cada função do sistema (por exemplo, `pedido:visualizar`) como registro independente em `usuarios.funcao_sistema` e a atribui aos tipos de usuário em `usuarios.tipo_usuario_funcao`. Nenhum papel, permissão ou token muda; funções novas gravadas pelo Identity entram no catálogo automaticamente. Uso, inclusão de funções e reversão estão em [migrations/README.md](migrations/README.md#funções-de-acesso-por-tipo-de-usuário-025).

## Revisão dos requisitos — RNF-002 e CA-050

Na versão 1.1, o banco compartilhado `portal_b2b` usa credenciais próprias por serviço, com acesso definido por domínio. A validação do CA-050 exige comprovar as operações permitidas e o bloqueio das demais com os logins dos serviços. O roteiro liga a revisão documental da #1 à validação das permissões acompanhada na #23. [Especificação 1.1](Requisitos_Originais.md) · [Revisão e critérios de teste](REVISAO_REQUISITOS.md)

## Referências técnicas

- psql e ON_ERROR_STOP: https://www.postgresql.org/docs/17/app-psql.html
- ROLLBACK TO SAVEPOINT: https://www.postgresql.org/docs/17/sql-rollback-to.html
- Distribuição oficial PostgreSQL 17.6: https://ftp.postgresql.org/pub/source/v17.6/
# BDSD
