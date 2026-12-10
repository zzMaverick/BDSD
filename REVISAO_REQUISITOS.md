# Revisão de Requisitos — RNF-002 e CA-050

## 1. Objetivo

Este documento registra a revisão dos requisitos relacionados à arquitetura e ao isolamento dos dados do Portal B2B, em resposta à issue #1, aberta pela equipe de QA.

## 2. Especificação original

A documentação inicial estabelece os seguintes requisitos:

- **RNF-002:** Integrar nove bancos com credenciais próprias e isolamento de domínios.
- **CA-050:** Nove bancos com credenciais próprias impedem acesso entre domínios.

Essa redação consta na versão 1.0 do DR-BD-002 e foi usada pelo QA ao abrir a #1. A validação histórica registrou 49 de 50 critérios, com CA-050 não atendido. [Especificação v1.0](https://github.com/zzMaverick/BDSD/blob/c07e0e30fe1db32a1bdbac9a5a886779d75d7842/Requisitos_Originais.md) · [Resultado histórico](RESULTADO_VALIDACAO.md) · [Issue #1](https://github.com/zzMaverick/BDSD/issues/1)

## 3. Contexto e justificativa

Durante o desenvolvimento e a integração dos microsserviços, foram realizadas adequações arquiteturais conforme as necessidades do projeto e a flexibilidade concedida pelo professor à equipe.

A arquitetura adotada utiliza um banco lógico compartilhado, denominado `portal_b2b`, hospedado no Amazon RDS, com organização dos dados em schemas, credenciais próprias por serviço e controle de acesso por meio de roles e permissões do PostgreSQL.

A adoção dessa arquitetura busca facilitar a integração entre os microsserviços, a administração do banco de dados e o gerenciamento das alterações estruturais por meio de migrations versionadas.

Dessa forma, a revisão do RNF-002 e do CA-050 busca adequar a documentação à arquitetura implementada, preservando os objetivos de segurança, integridade e controle de acesso aos dados.

## 4. Requisitos revisados

### RNF-002 — Controle de acesso por domínio

Utilizar um banco de dados lógico compartilhado, com credenciais próprias por serviço e permissões específicas de acesso aos dados, conforme as responsabilidades de cada domínio.

### CA-050 — Validação do controle de acesso

Verificar que cada microsserviço possui credenciais próprias e consegue executar somente as operações autorizadas sobre os schemas e tabelas necessários ao seu funcionamento, conforme a matriz de permissões estabelecida.

## 5. Critérios de validação

Em um ambiente de teste com as migrations e o script de permissões da Infra aplicados, Banco e QA verificam o acesso com o login de cada microsserviço.

1. Conferir as credenciais por serviço e a matriz aprovada de leitura e escrita por tabela. Incluir as tabelas compartilhadas de `public` e os schemas de domínio.
2. Executar operações autorizadas e tentativas de acesso indevido. Na Auth, por exemplo, a consulta ao histórico do Identity em `usuarios` deve funcionar, e o acesso a dados de negócio em `public` deve ser recusado.
3. Nas tabelas com RLS, conferir quais linhas uma identidade autorizada consegue ler ou alterar. Em Demanda, usar dois compradores e verificar o isolamento ao reutilizar a conexão.
4. Reaplicar o script da Infra e conferir se os privilégios efetivos continuam de acordo com a matriz. Registrar o ambiente, a revisão aplicada, o papel, a operação, o resultado esperado e o observado.

O CA-050 da versão 1.1 é atendido quando os testes demonstram os acessos permitidos e recusam os demais. A execução e as evidências são acompanhadas na [issue #23](https://github.com/zzMaverick/BDSD/issues/23).

## 6. Impactos da revisão

A revisão substitui a obrigatoriedade de nove bancos independentes pelo controle de acesso por serviço dentro da arquitetura de banco lógico compartilhado.

A alteração preserva os objetivos de segurança e isolamento dos dados, adequando os mecanismos utilizados para seu atendimento à arquitetura atual do projeto.

Os demais requisitos não são alterados por esta revisão.

Os resultados históricos dos testes de aceitação serão preservados, garantindo a rastreabilidade da especificação original e das decisões tomadas durante o desenvolvimento.

O atendimento ao critério revisado depende da validação das permissões efetivamente implementadas no banco de dados.

## 7. Situação da revisão

- **Issue relacionada:** #1.
- **Equipe responsável:** Banco de Dados.
- **Equipe solicitante:** QA.
- **Arquitetura adotada:** Banco lógico compartilhado.
- **Revisão documental** Em análise no [PR #32](https://github.com/zzMaverick/BDSD/pull/32). Após a incorporação, o QA pode referenciar o commit para fechar a #1.
- **Validação do critério revisado** Pendente na [issue #23](https://github.com/zzMaverick/BDSD/issues/23).

## 8. Histórico de revisão

| Data | Alteração | Responsável |
| --- | --- | --- |
| 09/12/2026 | Revisão proposta para o RNF-002 e o CA-050, visando à adequação dos requisitos à arquitetura adotada. | Equipe de Banco de Dados |
| 09/12/2026 | Atualização da especificação dos requisitos para adequação à arquitetura adotada, submetida à revisão da equipe de Banco de Dados. | Equipe de Banco de Dados |
