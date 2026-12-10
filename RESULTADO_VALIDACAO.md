# Resultado histórico da validação do banco Portal B2B — DR-BD-002 v1.0

Execução real em PostgreSQL 17.6: **49 de 50 critérios atendidos (98%)**. O denominador permanece 50, com peso 1 por critério.

**CA-050 na versão 1.0 recebeu zero.** Naquele ensaio, o critério exigia nove bancos independentes por domínio. A validação da nova redação para o banco compartilhado tem roteiro próprio. [Revisão do CA-050](REVISAO_REQUISITOS.md)

| Objeto conferido no catálogo | Quantidade |
| --- | ---: |
| Tabelas de negócio em public | 13 |
| Colunas | 107 |
| Chaves primárias UUID | 13 |
| Unicidades adicionais | 5 |
| Chaves estrangeiras | 25 |
| CHECKs | 4 |
| Índices explícitos de apoio | 19 |
| Índices totais, incluindo PK e UNIQUE | 37 |

O verificador SQL comprovou 47 critérios. O executor comprovou CA-045 ao encerrar normalmente o servidor e reabrir o mesmo armazenamento, e CA-049 ao criar a base e executar os scripts no servidor nativo. CA-050 recebeu zero.

Na prova de persistência, os UUIDs dos registros de COMMIT e SAVEPOINT, o telefone confirmado, o saldo de fornecimento e o pedido mantiveram os valores após o reinício. As conexões de leitura foram independentes. Essa prova não representa teste de queda abrupta, recuperação após pane ou restauração de backup.

As descrições do ambiente e da adaptação de UID estão em `evidencias/AMBIENTE_VALIDACAO.md`. O log inclui um ERROR de unicidade deliberado no SAVEPOINT; o SQLSTATE 23505 foi conferido e a transação foi recuperada antes do COMMIT. Os demais erros negativos foram capturados e comparados aos códigos esperados.

O SHA-256 da especificação v1.0 no commit `c07e0e3` corresponde ao registrado na execução original. A matriz abaixo documenta aquele ensaio, com seus 50 critérios e o ambiente usado. [Especificação original](https://github.com/zzMaverick/BDSD/blob/c07e0e30fe1db32a1bdbac9a5a886779d75d7842/Requisitos_Originais.md) · [Metadados da execução](evidencias/resultado.json)

## Matriz de aceitação

| Critério | Requisito | Crítico | Resultado | Verificação |
| --- | --- | --- | --- | --- |
| CA-001 | RF-001 | Sim | Atendido | Contrato completo da tabela perfil |
| CA-002 | RF-001 | Sim | Atendido | Contrato completo da tabela empresa |
| CA-003 | RF-001 | Sim | Atendido | Contrato completo da tabela empresa_perfil |
| CA-004 | RF-001 | Sim | Atendido | Contrato completo da tabela endereco |
| CA-005 | RF-001 | Sim | Atendido | Contrato completo da tabela categoria_produto |
| CA-006 | RF-001 | Sim | Atendido | Contrato completo da tabela produto |
| CA-007 | RF-001 | Sim | Atendido | Contrato completo da tabela processo_negociacao |
| CA-008 | RF-001 | Sim | Atendido | Contrato completo da tabela fornecimento |
| CA-009 | RF-001 | Sim | Atendido | Contrato completo da tabela demanda |
| CA-010 | RF-001 | Sim | Atendido | Contrato completo da tabela pedido |
| CA-011 | RF-001 | Sim | Atendido | Contrato completo da tabela transportadora |
| CA-012 | RF-001 | Sim | Atendido | Contrato completo da tabela solicitacao_frete |
| CA-013 | RF-001 | Sim | Atendido | Contrato completo da tabela cotacao_frete |
| CA-014 | RF-001 | Sim | Atendido | As 13 tabelas têm chave primária UUID e geração automática utilizável |
| CA-015 | RN-001 | Não | Atendido | Perfil não aceita nome repetido |
| CA-016 | RN-001 | Sim | Atendido | Empresa não aceita email repetido |
| CA-017 | RN-001 | Sim | Atendido | Empresa não aceita CNPJ repetido |
| CA-018 | RN-001 | Não | Atendido | Empresa e perfil não admitem associação repetida |
| CA-019 | RN-001 | Não | Atendido | Uma empresa não tem duas linhas de transportadora |
| CA-020 | RN-002 | Não | Atendido | Associação com perfil inexistente é rejeitada |
| CA-021 | RN-002 | Não | Atendido | Demanda com comprador inexistente é rejeitada |
| CA-022 | RN-002 | Não | Atendido | Produto com categoria inexistente é rejeitado |
| CA-023 | RN-002 | Não | Atendido | Fornecimento com produto inexistente é rejeitado |
| CA-024 | RN-002 | Não | Atendido | Pedido com comprador inexistente é rejeitado |
| CA-025 | RN-002 | Não | Atendido | Solicitação com pedido inexistente é rejeitada |
| CA-026 | RN-002 | Não | Atendido | Cotação com transportadora inexistente é rejeitada |
| CA-027 | RN-002 | Não | Atendido | Demanda com cotação selecionada inexistente é rejeitada |
| CA-028 | RN-002 | Sim | Atendido | Exclusão de empresa referenciada é impedida |
| CA-029 | RN-003 | Não | Atendido | Empresa não aceita razão social nula |
| CA-030 | RN-003 | Não | Atendido | Pedido não aceita valor unitário nulo |
| CA-031 | RN-004 | Não | Atendido | Fornecimento aceita preço e saldo zero |
| CA-032 | RN-004 | Sim | Atendido | Fornecimento rejeita preço negativo |
| CA-033 | RN-004 | Sim | Atendido | Fornecimento rejeita saldo negativo |
| CA-034 | RN-004 | Não | Atendido | Demanda rejeita quantidade zero |
| CA-035 | RN-004 | Não | Atendido | Demanda rejeita quantidade negativa |
| CA-036 | RN-004 | Não | Atendido | Pedido rejeita quantidade zero |
| CA-037 | RF-002 | Não | Atendido | Preço de fornecimento conserva quatro casas decimais |
| CA-038 | RF-002 | Não | Atendido | Pedido conserva valores decimais informados sem cálculo implícito |
| CA-039 | RF-002 | Não | Atendido | Timestamp com fuso representa o instante informado |
| CA-040 | RF-002 | Não | Atendido | Empresa recebe status ATIVA e data por padrão |
| CA-041 | RF-002 | Não | Atendido | Campos booleanos recebem os padrões definidos |
| CA-042 | RF-003 | Sim | Atendido | COMMIT confirma inclusão válida |
| CA-043 | RF-003 | Sim | Atendido | ROLLBACK desfaz alterações da transação |
| CA-044 | RF-003 | Não | Atendido | SAVEPOINT permite tratar erro e concluir a transação |
| CA-045 | RF-003 | Sim | Atendido | Dados confirmados permanecem após fechar e reabrir o armazenamento |
| CA-046 | RF-004 | Não | Atendido | Consulta retorna os perfis de uma empresa |
| CA-047 | RF-004 | Não | Atendido | Consulta relaciona pedido com comprador fornecedor e produto |
| CA-048 | RF-004 | Não | Atendido | Consulta retorna cotações da solicitação ordenadas por valor |
| CA-049 | RNF-001 | Sim | Atendido | Criação e carga são comprovadas em servidor PostgreSQL nativo |
| CA-050 | RNF-002 | Sim | Não atendido | Nove bancos com credenciais próprias impedem acesso entre domínios |
