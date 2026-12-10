# Banco de dados do Portal B2B

Implementação inicial do contrato DR-BD-002 v1.0. Alvo original: **PostgreSQL 17.6**, banco **portal_b2b**, schema **public**. A estrutura inicial contém 13 tabelas, 107 colunas, 13 PKs UUID, 5 unicidades adicionais, 4 CHECKs, 25 FKs e 19 índices de apoio.

**Validação histórica da versão 1.0: 49/50 critérios (98%).** Consulte `RESULTADO_VALIDACAO.md` e as evidências da entrega original. O CA-050 foi submetido à revisão documental para adequação à arquitetura adotada, e sua nova validação permanece pendente.

**Validação observada: 49/50 critérios (98%).** CA-050 permanece não atendido e é crítico. Consulte `RESULTADO_VALIDACAO.md` e as evidências; o resultado não aprova a arquitetura distribuída de nove bancos.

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

## Experimento isolado com todos os testes

O caminho recomendado é o executor Python. Ele usa um **cluster novo**, sem se conectar ao banco de trabalho do grupo. Requisitos adicionais: Python 3.9 ou superior e os binários `initdb`, `pg_ctl`, `psql` e `postgres` do PostgreSQL 17.6. Não são necessários pacotes pip. No Linux, execute com usuário sem privilégios de root.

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

Os resultados ficam em `teste_b2b_01/evidencias`. `execucao.log` registra as etapas e códigos de saída; `resultados_sql.csv` reúne os 47 critérios SQL; `matriz_aceitacao.csv` inclui os 50 critérios; `resultado.json` informa ambiente, valores anteriores/posteriores ao reinício e hashes dos arquivos executados. A execução retorna código 0 quando comprova 49 critérios e registra CA-050 como não atendido. Esse código indica sucesso da validação do escopo implementado, não aprovação dos 50 critérios.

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

## Resultado observado e limites

Nesta entrega, a execução em PostgreSQL 17.6 nativo comprovou CA-001 a CA-049, incluindo o contrato das 13 tabelas, inclusões automáticas de UUID, campos opcionais nulos, padrões, quatro casas decimais, erros 23505/23503/23502/23514, consultas e transações. CA-045 foi comprovado com encerramento normal e reabertura do servidor, sem alegação de recuperação após pane ou restauração de backup.

CA-050 recebeu zero. O contrato exige manter o modelo relacional único e suas FKs. Uma distribuição em nove bancos requer nova especificação dos contratos entre domínios, das projeções/validações e dos eventos. Criar schemas ou remover FKs não resolveria esse critério. A pendência é crítica e permanece explícita, mesmo com conformidade numérica de 98%.

Não foram acrescentados triggers, cálculos automáticos de total/comissão, validação de perfil por FK, baixa automática de estoque, validação de formato de CNPJ, domínio fechado de status, exclusividade de endereço principal ou unicidades que o documento não solicita. Permanecem lacunas de negócio já declaradas, como unidade de raio_atendimento, faixas de avaliação, coerência entre produtos/participantes e relação entre cotação selecionada e solicitação. O banco preserva o contrato explícito.

O ambiente usado aqui foi um contêiner com apenas o UID 0 mapeado. Para executar o PostgreSQL nativo nesse namespace, houve uma adaptação de UID limitada ao ambiente efêmero. Ela está descrita com transparência em `evidencias/AMBIENTE_VALIDACAO.md`, juntamente com a origem oficial da versão, o checksum, a configuração de compilação e o registro da correção de tipo no verificador CA-046 antes da execução válida. O adaptador não é carregado pelo executor entregue e não deve ser usado em produção.

O hash da especificação e os hashes dos scripts executados estão em `evidencias/resultado.json`. As evidências correspondem à geração e execução deste pacote. Os requisitos e o denominador de 50 critérios foram preservados; percentuais de experimentos anteriores não foram reutilizados.

## Schema usuarios (Identity-Service)

As migrations 001 a 004 criam o schema `usuarios` do `usuarios-service` (issues #3 e #15) e são as mesmas da `main`, já aplicadas no RDS: o DDL gerado pelo EF Core, a migration `AddUserProvisioning`, os privilégios de runtime e a leitura do histórico do EF Core pelo `svc_usuarios`. O serviço conecta como `svc_usuarios` e usa a role `identity_app` nas tabelas com RLS por tenant. A migration 003 aborta se uma das duas roles tiver `BYPASSRLS`. O `usuarios-service` não usa `public.empresa` nem `public.perfil`. O `seed-demo.sql` do Identity-Service não é aplicado.

## Schema demanda (demanda-service)

A migration 007 cria o schema `demanda` (issue #16) só com o que não existe no `public` nem pode ser calculado dele: destino, usuário criador, cancelamento e frequência em segundos (`detalhe`), ocorrências da recorrência, idempotência do consumidor e outbox. A demanda, o comprador, o produto e a empresa ficam no `public`; a unidade da demanda é `public.produto.unidade_medida`, e o próximo slot é calculado das ocorrências. `detalhe` e `ocorrencia` têm FK para `public.demanda`.

## Revisão dos requisitos — RNF-002 e CA-050

Em decorrência das adequações arquiteturais realizadas durante a integração dos microsserviços, foram revisados o RNF-002 e o CA-050, relacionados ao isolamento dos dados e ao controle de acesso por domínio. A revisão considera a arquitetura de banco lógico compartilhado adotada no projeto, preservando os objetivos de segurança e controle de acesso. A redação revisada está disponível na especificação [Requisitos do Banco de Dados](Requisitos_Originais.md). A justificativa técnica, o histórico da revisão e os critérios de validação estão registrados no documento [Revisão de Requisitos](REVISAO_REQUISITOS.md). A revisão documental está em análise pela equipe de Banco de Dados, e a validação do CA-050 revisado permanece pendente. Issue relacionada: #1.

## Referências técnicas

- psql e ON_ERROR_STOP: https://www.postgresql.org/docs/17/app-psql.html
- ROLLBACK TO SAVEPOINT: https://www.postgresql.org/docs/17/sql-rollback-to.html
- Distribuição oficial PostgreSQL 17.6: https://ftp.postgresql.org/pub/source/v17.6/
# BDSD
