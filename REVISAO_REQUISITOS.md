# Revisão de Requisitos — RNF-002 e CA-050

## 1. Objetivo

Este documento registra a revisão dos requisitos relacionados à arquitetura e ao isolamento dos dados do Portal B2B, em resposta à issue #1, aberta pela equipe de QA.

## 2. Especificação original

A documentação inicial estabelece os seguintes requisitos:

- **RNF-002:** Integrar nove bancos com credenciais próprias e isolamento de domínios.
- **CA-050:** Nove bancos com credenciais próprias impedem acesso entre domínios.

Esses requisitos foram definidos na etapa inicial do projeto, antes das adequações arquiteturais realizadas durante a integração dos microsserviços.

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

Para considerar o CA-050 revisado como atendido, deverão ser verificadas as seguintes condições:

- Existência de credenciais próprias para cada microsserviço.
- Concessão de permissões conforme as responsabilidades de cada serviço.
- Execução bem-sucedida das operações autorizadas.
- Bloqueio efetivo das operações não autorizadas.
- Registro das evidências dos testes realizados.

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
- **Status da revisão:** Em revisão pela equipe de Banco de Dados.
- **Validação do critério revisado:** Pendente.

## 8. Histórico de revisão

| Data | Alteração | Responsável |
| --- | --- | --- |
| 09/12/2026 | Revisão proposta para o RNF-002 e o CA-050, visando à adequação dos requisitos à arquitetura adotada. | Equipe de Banco de Dados |
| 09/12/2026 | Atualização da especificação dos requisitos para adequação à arquitetura adotada, submetida à revisão da equipe de Banco de Dados. | Equipe de Banco de Dados |
