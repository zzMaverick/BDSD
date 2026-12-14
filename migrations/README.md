# Migrations de integração

O runner usa os caminhos dos arquivos SQL e seus checksums em `public.schema_migrations`. Os arquivos numerados permanecem neste diretório e são executados em ordem de nome após `01_estrutura.sql` e `02_carga_perfis.sql`. Mudanças futuras usam novos números. O script de criação do banco, a carga fictícia, a auditoria e os testes de aceitação têm pontos de entrada próprios.

| Versão | Schema ou contrato | Objeto e dependência |
| --- | --- | --- |
| 001 | `usuarios` | DDL do Identity, histórico EF, RLS e papéis de aplicação |
| 002 | `usuarios` | Provisionamento de usuário sobre a 001 |
| 003 | `usuarios` | Permissões de runtime e verificação das roles |
| 004 | `usuarios` | SELECT do histórico EF para inicialização de `svc_usuarios` |
| 005 | `pedidos` | Histórico, auditoria e eventos. Referencia `public.pedido` |
| 006 | `public` | Extensões `negociacao_detalhe`, `negociacao_lance` e `negociacao_proposta` usadas pelo adaptador de Negociação |
| 007 | `demanda` | Detalhe, ocorrências e eventos sobre `public.demanda` |
| 008 | `fornecimentos` | Oferta publicada, vínculo com fornecimento negociado e eventos processados |
| 009 | `pedidos` | Pedido temporário, com FKs para negociação e fornecimento do baseline |
| 010 | `logistica`, `transportadoras` | Extensões, frota, entregas e eventos. As FKs usam as tabelas centrais de frete |
| 011 | `mercado` | Compatibilidade provisória com o adaptador e o histórico Alembic do Mercado |
| 012 | `produtos` | Peso unitário por `public.produto.id`. Pedidos e Logística leem esse peso |
| 013 | `fornecimentos` | Leitura de `fornecimentos.oferta` por Produtos |
| 014 | `negociacao` | Reserva, participação no leilão e eventos. Complementa a 006 e referencia o baseline |
| 015 | `public` | Permissões concedidas ao papel `identity_app` para cadastro comercial. A revisão está na issue #27 |
| 016 | `usuarios` → `public` | Carga pontual dos tenants e perfis disponíveis no momento da execução. A projeção contínua está em discussão na #27 |
| 017 | `usuarios` | Retira INSERT e UPDATE de `svc_usuarios` em `service_account`. Verifica privilégios efetivos, inclusive de coluna e herdados (#28) |
| 018 | `public` | Retira os privilégios diretos atribuídos a `identity_app` pela 015. Os privilégios de `svc_usuarios` concedidos pelo kit dependem da revisão com a Infra (#27) |
| 019 | `fornecimentos` | Permite que `svc_negociacao` grave o vínculo com a oferta publicada. O adaptador precisa fazer a gravação na transação do fornecimento (#13 e #25) |
| 020 | `usuarios` | Aceita `empresa_atualizada`, mantém os cinco tópicos anteriores e registra `20261208101733_AddEmpresaAtualizadaTopic` no histórico do EF Core. Aplicar antes do deploy do Identity com `AUTO_MIGRATE=false` (#27 e #30) |
| 021 | `public` | [RLS por serviço](021_rls_public_por_servico.sql) nas 16 tabelas de negócio. Aplica a [matriz da #25](https://github.com/zzMaverick/BDSD/issues/25) e a [decisão de cadastro da #27](https://github.com/zzMaverick/BDSD/issues/27#issuecomment-7572344442) |
| 022 | `auditoria` | [Trilha de auditoria por trigger](022_trilha_auditoria.sql) (Aula 09, slides 7, 20 e 22). Registra INSERT, UPDATE, DELETE e TRUNCATE de todas as tabelas de negócio dos schemas de domínio e das extensões do `public`. Não altera colunas nem dados de nenhuma tabela. As 13 tabelas base do DR-BD-002 ficam fora |
| 023 | `auditoria` | [Proteção dos gatilhos](023_proteger_gatilhos_auditoria.sql). Recusa DDL que interrompa a trilha de linhas ou de TRUNCATE e identifica a tentativa no log do PostgreSQL (#35) |
| 024 | `public.empresa` | [Leitura por coluna](024_preservar_leitura_empresa.sql). Restabelece a lista da 021 para Logística, Transportadoras e Fornecimentos quando o kit concede leitura ampla. O teste de RLS confere a ACL efetiva antes e depois do GRANT do kit (#34) |
| 025 | `usuarios` | [Catálogo de funções de acesso](025_catalogo_funcoes_acesso.sql) e atribuição por tipo de usuário. Ver a seção abaixo |
| 026 | `public.produto` | SKU opcional com unicidade normalizada e bloqueio de nomes de produto duplicados |

## SKU e unicidade de produtos (026)

A migration 026 adiciona `public.produto.sku` (`VARCHAR(64)`, opcional para manter compatibilidade com os escritores existentes). O valor informado não pode ser vazio nem ter espaços nas extremidades. O índice `uq_produto_sku_normalizado` impede SKUs repetidos sem distinção de maiúsculas/minúsculas; vários produtos podem continuar sem SKU enquanto os serviços consumidores migram.

O índice `uq_produto_nome_normalizado` impede o cadastro de nomes iguais na mesma combinação de categoria e unidade de medida, após converter para minúsculas, remover espaços externos e reduzir espaços consecutivos a um. Unidade nula e unidade vazia são equivalentes. Nomes repetidos em categorias ou unidades diferentes são permitidos; acentos e pontuação continuam fazendo parte do nome. Os valores armazenados não são reescritos.

Antes de criar os índices, a migration confere nomes vazios e colisões já existentes. Se houver dados conflitantes, ela é revertida por inteiro e informa que o catálogo precisa ser consolidado preservando as referências de negociação, fornecimento, demanda e pedido. Nenhum produto é removido ou mesclado automaticamente.

## Funções de acesso por tipo de usuário (025)

Cada função do sistema (`dominio:acao`, por exemplo `pedido:visualizar`) é um registro em `usuarios.funcao_sistema`, com descrição. `usuarios.tipo_usuario_funcao` define quais funções cada tipo de usuário pode ter (`BUYER`, `SUPPLIER`, `CARRIER`, `TENANT_ADMIN`, os mesmos de `usuarios.role.scope`). O Identity continua lendo `usuarios.role.permissions` como antes, e os serviços continuam autorizando pelo `active_scope` do token.

- **Sem mudança de comportamento.** A 025 não altera nenhum papel, permissão ou token. Nenhum microsserviço precisa mudar.
- **Carga.** As 18 funções dos quatro papéis e o vocabulário já usado pelos serviços: `produtos:criar` (seed do Identity e produtos-service, comprador e fornecedor), `logistica:admin` (logistica-service, administrador) e `pedido:visualizar` também para fornecedor e administrador (API-04 a API-06 do pedidos-service). Funções encontradas em outros papéis da base são importadas com descrição a revisar.
- **Catálogo em dia.** Quando o Identity grava um papel com função ainda desconhecida, por migration EF ou carga como o `seed-demo.sql`, o banco aceita a gravação, registra a função com descrição a revisar e a atribui ao tipo do papel. Nada é recusado.
- **Consulta.** `SELECT * FROM usuarios.funcao_por_papel` lista as funções de cada papel com a descrição. `svc_usuarios` e `identity_app` só leem as três estruturas; nenhum outro serviço tem acesso.
- **Manutenção.** Descrições e atribuições são ajustadas por migration. Retirar de um tipo uma função ainda usada por algum papel é recusado com `23503`.
- **Auditoria.** As duas tabelas entram na trilha da 022, com os gatilhos protegidos pela 023.
- **Validação.** O CI roda [`ci/verificar_funcoes_acesso.sql`](../ci/verificar_funcoes_acesso.sql) depois da verificação da trilha de auditoria e desfaz tudo no fim.
- **Reversão.** Se for preciso desfazer, aplique em migration nova, como dono do schema. `auditoria.desativar()` vem antes do `DROP TABLE`, como exige a 023:

  ```sql
  BEGIN;
  DROP TRIGGER trg_role_registrar_funcoes ON usuarios.role;
  DROP VIEW usuarios.funcao_por_papel;
  SELECT auditoria.desativar('usuarios.tipo_usuario_funcao');
  SELECT auditoria.desativar('usuarios.funcao_sistema');
  DROP TABLE usuarios.tipo_usuario_funcao;
  DROP TABLE usuarios.funcao_sistema;
  DROP FUNCTION usuarios.registrar_funcoes_do_papel();
  DROP FUNCTION usuarios.impedir_retirada_funcao_em_uso();
  COMMIT;
  ```

## Implantação da 021

Consulte os [patches de Infra e Produtos e os testes da #25](../integracao/rls-021/README.md) antes de aplicar a migration.

Aplique uma vez após a 020, como proprietário das tabelas, com os nove logins de serviço provisionados. O SQL não cria credenciais. Se a base estiver sem logins, as políticas são criadas e os privilégios dos papéis ausentes precisam ser concedidos depois. A transação aborta se encontrar políticas preexistentes nas tabelas ou um serviço capaz de ignorar RLS. O proprietário mantém acesso para cargas e manutenção. A tabela de controle do runner fica fora do escopo.

1. **Infra.** Antes da 021, ajuste `database/permissions/01_roles_e_permissoes.sql` para pular as tabelas com RLS no GRANT geral. Reaplicá-lo não anula as políticas de linha, mas amplia as permissões de coluna. Por exemplo, Logística só precisa de id, nomes e telefone de empresa. Sem esse ajuste, volta a ler também `senha_hash`.
2. **Produtos.** Coordene a 021 com a atualização do adaptador e reinicie as instâncias de Produtos após a migration. O código precisa usar `public.produto_tem_movimentacao(p.id)` no lugar das consultas diretas a fornecimento, demanda, pedido e processo de negociação. A função devolve somente um booleano. Mantenha a consulta de oferta da 013. Durante a troca, suspenda as requisições de Produtos para evitar leituras incompletas pelo adaptador antigo.
3. **Validação.** Rode [os testes por serviço](../ci/verificar_rls_public.sql) depois do 03 em banco descartável. O teste repete os casos após simular os GRANTs da Infra e desfaz as alterações. Em integração, use o [inventário somente leitura](../auditoria/permissoes_public.sql). Os privilégios do catálogo são a primeira verificação. A visibilidade das linhas depende também das políticas.

### Decisões de acesso

- Fornecimentos consome o evento de empresa, insere empresa e vínculos de perfil e lê a carga fixa de perfis. A 018 continua válida. A 019 já concede a Negociação o vínculo entre fornecimento e oferta.
- Fornecimentos cria a origem principal e completa cidade e UF de um cadastro incompleto. Mercado e Pedidos leem a origem. Pedidos insere endereços de entrega. Logística insere endereços de coleta e entrega com coordenadas. Esses dois serviços não alteram o principal.
- Transportadoras cadastra a transportadora e emite cotações. Logística cria solicitações e só altera o status de solicitações e cotações. A matriz completa de leitura e escrita está no bloco `VALUES` da migration.
- O acesso de `svc_demanda` é por serviço. O isolamento por comprador permanece no laboratório e exige que o serviço assuma o papel de cada empresa por transação. O laboratório bloqueia a leitura pelo login do pool entre duas requisições.

## Trilha de auditoria (022)

Cada inserção, alteração ou exclusão nas tabelas monitoradas gera uma linha em `auditoria.registro`, gravada pelo próprio banco: os serviços não mudam código e não recebem nenhum privilégio no schema `auditoria`.

| Campo | Conteúdo |
| --- | --- |
| `ocorrido_em`, `transacao` | Data e hora da alteração e transação em que ocorreu |
| `schema_nome`, `tabela_nome`, `operacao` | Onde e o que foi feito (`INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, `EXPURGO`) |
| `usuario_sessao` | Login da conexão (`svc_pedidos`, `portal_admin`...), calculado pelo PostgreSQL |
| `aplicacao`, `endereco_cliente`, `correlacao` | `application_name`, IP do cliente e `app.correlation_id` informados pela conexão |
| `chave` | Chave primária da linha, em JSON |
| `dados_antes`, `dados_depois`, `colunas_alteradas` | Estado da linha antes e depois e colunas que mudaram |

**Cobertura.** `SELECT * FROM auditoria.cobertura` lista todas as tabelas do banco e a situação de cada uma:

- **Tabelas de negócio:** auditadas por completo.
- **Tabelas que já são histórico** (`usuarios.auth_audit_log`, `pedidos.audit_log`, `pedidos.pedido_historico`, `logistica.evento_rastreio`): só `UPDATE`, `DELETE` e `TRUNCATE`, porque inserir nelas é o uso normal e alterar é suspeito.
- **Controle técnico** (outbox, `processed_events`, `idempotency_keys`, relógio, versões de migration): fora.
- **13 tabelas base do DR-BD-002:** fora, porque o contrato proíbe trigger nelas e o `05` reprova.

**Tabela nova.** Aparece na cobertura como `SEM_AUDITORIA`. Inclua na migration que a cria:

```sql
SELECT auditoria.ativar('schema.tabela');
```

**Dados sensíveis.** O valor das colunas listadas em `auditoria.coluna_sensivel` (hashes de senha e de token, segredo de conta de serviço, CNH e telefones de motorista) é gravado como `"[OCULTO]"`. Para incluir uma coluna: `INSERT` nessa tabela e `SELECT auditoria.reaplicar()`.

**Consulta.** Conceda `auditoria_leitor` ao login pessoal de quem audita. Exemplo, histórico de um motorista:

```sql
SELECT ocorrido_em, usuario_sessao, operacao, colunas_alteradas, dados_antes, dados_depois
FROM auditoria.registro
WHERE schema_nome = 'transportadoras' AND tabela_nome = 'motorista'
  AND chave @> '{"id": "<uuid>"}'
ORDER BY id;
```

**Proteção.** `UPDATE`, `DELETE` e `TRUNCATE` em `auditoria.registro` são recusados, inclusive para o dono. A remoção por retenção só é feita por `auditoria.expurgar(data)`: exige no mínimo 90 dias e registra a própria operação. O schema fica com o runner, não com `portal_ddl`, para que o login de migração de um serviço não apague a trilha.

**Proteção dos gatilhos (023).** O runner administrativo recompõe os dois gatilhos de cada tabela cadastrada e guarda suas definições. Ao fim de um DDL que possa afetá-los, o banco compara o catálogo com essas definições. Uma divergência cancela o comando com SQLSTATE `42501`. A tentativa fica no log do PostgreSQL com a marca `BDSD_AUDITORIA_DDL_RECUSADO`, o login, o papel selecionado, o tipo de comando e a tabela. O log do servidor preserva a evidência após o rollback. O histórico de alterações de dados continua em `auditoria.registro`.

Para renomear ou remover uma tabela monitorada, o administrador usa `auditoria.desativar()` na mesma transação da mudança. Para manter a cobertura após uma renomeação, deve atualizar o cadastro de colunas sensíveis e chamar `auditoria.ativar()` com o novo nome e o modo anterior antes do commit. Para alterações comuns de coluna, a proteção continua ativa durante a migration.

No RDS, execute a 023 com a conta administrativa autorizada a criar event triggers. A instalação bloqueia as tabelas monitoradas enquanto recompõe seus gatilhos, com espera por lock limitada a cinco segundos. Preserve os logs do PostgreSQL conforme a retenção operacional. Antes de uma atualização de versão principal, siga as instruções da AWS para remover e restabelecer os event triggers. [Event triggers no RDS para PostgreSQL](https://docs.aws.amazon.com/AmazonRDS/latest/UserGuide/PostgreSQL.Concepts.General.FeatureSupport.EventTriggers.html)

**Limites.**

- O login gravado é o da conexão. Um `SET ROLE` dentro da sessão (por exemplo, `svc_usuarios` assumindo `identity_app`) aparece como `svc_usuarios`.
- Leituras (`SELECT`) não são registradas. Para isso, o slide 22 indica o pgAudit, que depende da Infra.
- Custo medido em PostgreSQL 16 com 20 mil linhas: cerca de 0,03 ms a mais por linha inserida e 0,06 ms por linha alterada.
- O registro cresce sem limite até alguém chamar `auditoria.expurgar`. A política de retenção precisa ser definida pela equipe.

**Validação.** O CI roda [`ci/verificar_auditoria.sql`](../ci/verificar_auditoria.sql) depois dos demais testes. Ele exercita registro por serviço, mascaramento, modo histórico, bloqueio da trilha, privilégios, `TRUNCATE` e ativação de tabela nova, e desfaz tudo no fim.
