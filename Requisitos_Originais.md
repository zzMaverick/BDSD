# Requisitos completos para gerar o banco de dados do Portal B2B
- **Versão** 1.1
- **Última revisão** 09/12/2026
- **Responsável** Equipe de Banco de Dados

A versão 1.1 revisa o RNF-002 e o CA-050 para a arquitetura do banco compartilhado. [Especificação v1.0 usada na validação original](https://github.com/zzMaverick/BDSD/blob/c07e0e30fe1db32a1bdbac9a5a886779d75d7842/Requisitos_Originais.md) · [Histórico e roteiro de validação](REVISAO_REQUISITOS.md)

**Documento preenchido para uso direto em uma IA LLM.** Este arquivo contém a especificação necessária para gerar o modelo relacional de referência do Portal B2B. Não é o modelo em branco. As definições de campos, FKs, índices, carga e testes estão neste próprio arquivo; a geração não depende de anexar o SQL original, um JSON, um PDF ou arquivos da conversa.

**Identificação:** DR-BD-002. **Versão:** 1.0. **Data:** 18 de outubro de 2026. **Responsabilidade:** grupo de banco de dados. **Produto:** scripts SQL para PostgreSQL 17.6, com instruções de execução e testes. **Idioma da documentação:** português.

## 1 Instrução principal para a IA

Implemente o banco de dados especificado neste documento. Entregue os arquivos completos e executáveis, incluindo tabelas, chaves, restrições, índices, carga inicial, dados fictícios, consultas e testes. Use as definições deste arquivo como contrato, sem depender de esclarecimentos ou anexos para os campos já definidos. Não responda apenas com uma explicação ou pseudocódigo.

Caso identifique uma regra comercial que não esteja definida, registre a lacuna no README e preserve o contrato explícito. Não acrescente por conta própria campos, tabelas, triggers ou constraints que mudem o comportamento aqui solicitado. Quando houver erro de implementação, corrija o código sem reduzir os requisitos ou alterar testes para aceitar o erro.

## 2 Problema e escopo do produto

O Portal B2B conecta empresas compradoras, fornecedoras e transportadoras. O banco guarda cadastros, perfis, endereços, catálogo, negociações, ofertas, demandas, pedidos, solicitações e cotações de frete. Os módulos de aplicação utilizam essas informações para executar o negócio.

O produto desta especificação é **um banco relacional denominado portal_b2b, no schema public, com exatamente 13 tabelas de negócio e 107 colunas**. Ele corresponde ao modelo relacional de referência fornecido ao grupo. A estrutura deve poder ser criada em uma base nova, sem depender de frontend, API, ORM ou da instalação anterior do portal.

O desenho geral do portal prevê nove serviços com bancos próprios. Essa distribuição é uma exigência de integração registrada na seção 13; ela ainda não é implementada pelo modelo relacional único descrito aqui. Não declarar um schema ou uma tabela como se fosse um banco independente, nem remover FKs do contrato para aparentar a distribuição. A avaliação do requisito de isolamento permanece separada do código relacional solicitado.

Não fazem parte desta geração: telas, backend de aplicação, login, validação de tokens, Kafka em execução, matching, lances de leilão, cálculo de comissão, pagamentos, ERP, notificações ou painéis de monitoramento. Não criar dados ou regras desses componentes sem especificação.

## 3 Convenções técnicas obrigatórias

- SGBD alvo: PostgreSQL 17.6. Usar SQL compatível com essa versão.
- Banco: portal_b2b. Schema das tabelas: public.
- Nomes físicos: minúsculos em snake_case, exatamente como neste documento.
- Todas as 13 tabelas possuem id UUID, PRIMARY KEY, NOT NULL e DEFAULT gen_random_uuid(). Não substituir por SERIAL, BIGINT ou CTID.
- DECIMAL e NUMERIC são equivalentes; manter a precisão e a escala declaradas. Não utilizar FLOAT ou DOUBLE PRECISION para os valores decimais especificados.
- INT e INTEGER são equivalentes. As quantidades desta versão são inteiras.
- TIMESTAMPTZ significa TIMESTAMP WITH TIME ZONE. Usar NOW() nos padrões definidos e configurar a sessão dos scripts de demonstração para UTC.
- O marcador Nenhum na coluna Padrão significa ausência de cláusula DEFAULT, não a string 'Nenhum'. A nulidade permanece a indicada na tabela.
- Campos opcionais aceitam NULL. Não inserir automaticamente texto vazio, zero ou uma data arbitrária para preencher campos sem valor.
- As unicidades são aplicadas pelo banco. Não normalizar e-mail, CNPJ ou nomes implicitamente, nem criar comparação sem distinção de maiúsculas nesta versão.
- Valores textuais de status, modo, frequência e tipo não têm domínio ENUM ou CHECK de lista nesta versão. Só aplicar os padrões explicitamente definidos.
- gen_random_uuid() deve funcionar na versão alvo. Não exigir a instalação de pgcrypto apenas para essa função.
- Não incluir DROP DATABASE, DROP SCHEMA, DROP TABLE, TRUNCATE ou limpeza automática de uma base existente nos arquivos de instalação.
- A criação da base deve ficar separada da transação de criação das tabelas. A estrutura deve usar BEGIN e COMMIT. Em erro, o executor deve interromper e não anunciar instalação concluída.

## 4 Entidades e dicionário de dados

A coluna Nulo define se NULL é permitido. A coluna Regra identifica PK ou unicidade simples; as FKs, a unicidade composta e os CHECKs são detalhados nas seções seguintes. Não inferir restrições adicionais a partir da descrição do campo.

### 4.1 perfil

**Finalidade:** Catálogo dos papéis que uma empresa pode exercer no portal.

Uma empresa pode possuir mais de um perfil por meio de empresa_perfil. Os três perfis iniciais estão definidos na seção de carga.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `nome` | `VARCHAR(50)` | Não | Nenhum | UNIQUE | Nome do registro. |
| `descricao` | `VARCHAR(255)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Descrição opcional. |
| `ativo` | `BOOLEAN` | Não | `TRUE` | Ver FKs e CHECKs quando aplicável | Indica se o registro está ativo. |

### 4.2 empresa

**Finalidade:** Dados cadastrais e identificador estável das empresas participantes.

CNPJ e e-mail possuem unicidade separada. O banco armazena o hash recebido da aplicação; não realiza login nem calcula hash de senha.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `razao_social` | `VARCHAR(150)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Razão social da empresa. |
| `nome_fantasia` | `VARCHAR(150)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Nome fantasia da empresa. |
| `cnpj` | `VARCHAR(14)` | Não | Nenhum | UNIQUE | Identificador cadastral textual com até 14 caracteres. |
| `email` | `VARCHAR(150)` | Não | Nenhum | UNIQUE | E-mail cadastral da empresa. |
| `telefone` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Telefone textual, sem máscara obrigatória. |
| `senha_hash` | `VARCHAR(255)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Hash já produzido pelo módulo de autenticação. |
| `status` | `VARCHAR(20)` | Não | `'ATIVA'` | Ver FKs e CHECKs quando aplicável | Situação textual do registro. |
| `data_cadastro` | `TIMESTAMPTZ` | Não | `NOW()` | Ver FKs e CHECKs quando aplicável | Instante do cadastro da empresa. |

### 4.3 empresa_perfil

**Finalidade:** Associação entre empresas e perfis.

O mesmo par empresa e perfil não pode ser repetido, inclusive quando uma associação existente está inativa.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `empresa_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa à qual o registro pertence. |
| `perfil_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Perfil associado à empresa. |
| `ativo` | `BOOLEAN` | Não | `TRUE` | Ver FKs e CHECKs quando aplicável | Indica se o registro está ativo. |

### 4.4 endereco

**Finalidade:** Endereços vinculados às empresas.

O modelo permite vários endereços por empresa. principal tem padrão FALSE; não existe restrição que imponha somente um endereço principal por empresa.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `empresa_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa à qual o registro pertence. |
| `tipo` | `VARCHAR(30)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Classificação textual do endereço. |
| `logradouro` | `VARCHAR(150)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Nome do logradouro. |
| `numero` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Número textual do endereço. |
| `bairro` | `VARCHAR(100)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Bairro do endereço. |
| `cidade` | `VARCHAR(100)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Cidade do endereço. |
| `estado` | `VARCHAR(2)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Sigla textual do estado, até dois caracteres. |
| `cep` | `VARCHAR(8)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Código postal textual, até oito caracteres. |
| `latitude` | `DECIMAL(10,8)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Coordenada de latitude. |
| `longitude` | `DECIMAL(11,8)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Coordenada de longitude. |
| `principal` | `BOOLEAN` | Não | `FALSE` | Ver FKs e CHECKs quando aplicável | Indica endereço marcado como principal. |

### 4.5 categoria_produto

**Finalidade:** Categorias utilizadas para organizar o catálogo.

O nome da categoria é obrigatório, mas não é único neste contrato.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `nome` | `VARCHAR(100)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Nome do registro. |
| `descricao` | `VARCHAR(255)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Descrição opcional. |
| `ativa` | `BOOLEAN` | Não | `TRUE` | Ver FKs e CHECKs quando aplicável | Indica se o registro está ativo. |

### 4.6 produto

**Finalidade:** Itens do catálogo de produtos.

Preço e saldo pertencem ao fornecimento, não ao produto. Cada produto exige uma categoria existente.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `categoria_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Categoria do produto. |
| `nome` | `VARCHAR(150)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Nome do registro. |
| `descricao` | `VARCHAR(255)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Descrição opcional. |
| `unidade_medida` | `VARCHAR(30)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Unidade textual usada na comercialização. |
| `tipo_transporte_necessario` | `VARCHAR(50)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Descrição textual do transporte requerido pelo produto. |
| `ativo` | `BOOLEAN` | Não | `TRUE` | Ver FKs e CHECKs quando aplicável | Indica se o registro está ativo. |

### 4.7 processo_negociacao

**Finalidade:** Registro de um processo de negociação associado a um produto.

O registro usa o nome processo_negociacao. Não criar tabelas de lances ou executar regras de leilão não especificadas.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `produto_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Produto ao qual o registro se refere. |
| `modo` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Modalidade textual da negociação. |
| `status` | `VARCHAR(20)` | Não | `'ABERTO'` | Ver FKs e CHECKs quando aplicável | Situação textual do registro. |
| `data_inicio` | `TIMESTAMPTZ` | Não | `NOW()` | Ver FKs e CHECKs quando aplicável | Instante de abertura do processo. |
| `data_fim` | `TIMESTAMPTZ` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Instante de encerramento, quando informado. |
| `valor_reserva` | `DECIMAL(18,4)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Valor de reserva informado pelo módulo responsável. |

### 4.8 fornecimento

**Finalidade:** Oferta de um fornecedor para um produto, vinculada a um processo de negociação.

Preço e saldo são obrigatórios e não negativos. O fornecedor é uma referência à empresa; a FK não comprova que essa empresa possui perfil FORNECEDOR.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `negociacao_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Processo de negociação relacionado. |
| `fornecedor_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa indicada como fornecedora. |
| `produto_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Produto ao qual o registro se refere. |
| `preco_unitario` | `DECIMAL(18,4)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Preço unitário do fornecimento. |
| `quantidade_disponivel` | `INT` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Saldo inteiro disponível no fornecimento. |
| `ativo` | `BOOLEAN` | Não | `TRUE` | Ver FKs e CHECKs quando aplicável | Indica se o registro está ativo. |

### 4.9 demanda

**Finalidade:** Necessidade de compra e referências ao fornecimento e ao frete quando definidos.

Comprador, produto e quantidade são obrigatórios; os campos de resultado e frete podem permanecer nulos. Não criar automaticamente solicitação de frete ou pedido.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `comprador_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa indicada como compradora. |
| `produto_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Produto ao qual o registro se refere. |
| `quantidade_desejada` | `INT` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Quantidade inteira solicitada na demanda. |
| `tipo_demanda` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Classificação textual da demanda. |
| `preco_maximo` | `DECIMAL(18,4)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Preço máximo informado para a demanda. |
| `frequencia` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Periodicidade textual, sem recorrência executada pelo banco. |
| `data_limite` | `DATE` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Data limite da demanda. |
| `fornecedor_id` | `UUID` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa indicada como fornecedora. |
| `preco_final` | `DECIMAL(18,4)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Preço final informado pelo módulo de negociação. |
| `valor_total` | `DECIMAL(18,4)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Total informado pelo módulo responsável. |
| `frete_selecionado_id` | `UUID` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Cotação de frete selecionada, quando houver. |
| `valor_frete` | `DECIMAL(18,4)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Valor de frete informado. |
| `status_frete` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Situação textual do frete. |
| `solicitacao_frete_id` | `UUID` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Solicitação de frete relacionada. |
| `fornecimento_id` | `UUID` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Fornecimento relacionado à demanda. |
| `status` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Situação textual do registro. |
| `data_criacao` | `TIMESTAMPTZ` | Não | `NOW()` | Ver FKs e CHECKs quando aplicável | Instante de criação do registro. |

### 4.10 pedido

**Finalidade:** Registro do pedido e dos valores informados pelo módulo responsável.

Comprador, fornecedor, produto e negociação são obrigatórios. O modelo não calcula o total ou a comissão automaticamente e não impõe coerência aritmética entre eles.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `negociacao_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Processo de negociação relacionado. |
| `comprador_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa indicada como compradora. |
| `fornecedor_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Empresa indicada como fornecedora. |
| `produto_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Produto ao qual o registro se refere. |
| `quantidade` | `INT` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Quantidade inteira do pedido. |
| `valor_unitario` | `DECIMAL(18,4)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Valor unitário informado para o pedido. |
| `valor_total` | `DECIMAL(18,4)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Total informado pelo módulo responsável. |
| `valor_comissao` | `DECIMAL(18,4)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Comissão informada, sem cálculo automático. |
| `endereco_destino_id` | `UUID` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Endereço de destino do pedido, quando informado. |
| `status` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Situação textual do registro. |
| `data_criacao` | `TIMESTAMPTZ` | Não | `NOW()` | Ver FKs e CHECKs quando aplicável | Instante de criação do registro. |

### 4.11 transportadora

**Finalidade:** Dados de transporte de uma empresa.

A coluna empresa_id é única: uma empresa pode ter no máximo um registro nesta tabela. O registro não comprova autorização para operar como transportadora.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `empresa_id` | `UUID` | Não | Nenhum | UNIQUE | Empresa à qual o registro pertence. |
| `modal_transporte` | `VARCHAR(30)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Modal de transporte informado. |
| `raio_atendimento` | `INT` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Raio de atendimento inteiro; a unidade não está definida neste contrato. |
| `cnh_antt` | `VARCHAR(30)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Registro textual fornecido para a transportadora. |
| `avaliacao_media` | `DECIMAL(3,2)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Avaliação numérica, sem faixa adicional imposta. |
| `ativa` | `BOOLEAN` | Não | `TRUE` | Ver FKs e CHECKs quando aplicável | Indica se o registro está ativo. |

### 4.12 solicitacao_frete

**Finalidade:** Solicitação de transporte vinculada a um pedido e a dois endereços.

Origem e destino são referências à tabela endereco. Não exigir que sejam diferentes nem que pertençam a determinado participante sem uma nova regra.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `pedido_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Pedido que originou a solicitação. |
| `origem_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Endereço de origem. |
| `destino_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Endereço de destino. |
| `status` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Situação textual do registro. |
| `data_solicitacao` | `TIMESTAMPTZ` | Não | `NOW()` | Ver FKs e CHECKs quando aplicável | Instante de criação da solicitação. |
| `data_limite` | `TIMESTAMPTZ` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Instante limite informado para a solicitação de frete. |
| `observacoes` | `VARCHAR(255)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Observações textuais opcionais. |

### 4.13 cotacao_frete

**Finalidade:** Proposta de frete de uma transportadora para uma solicitação.

O modelo não impõe unicidade do par solicitação e transportadora. Também não escolhe a cotação vencedora nem executa entrega automaticamente.

| Campo | Tipo | Nulo | Padrão | Regra | Significado |
| --- | --- | --- | --- | --- | --- |
| `id` | `UUID` | Não | `gen_random_uuid()` | PRIMARY KEY | Identificador estável do registro. |
| `solicitacao_frete_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Solicitação de frete relacionada. |
| `transportadora_id` | `UUID` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Transportadora autora da cotação. |
| `valor_frete` | `DECIMAL(18,4)` | Não | Nenhum | Ver FKs e CHECKs quando aplicável | Valor de frete informado. |
| `prazo_entrega_dias` | `INT` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Prazo de entrega informado em dias. |
| `status` | `VARCHAR(20)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Situação textual do registro. |
| `data_cotacao` | `TIMESTAMPTZ` | Não | `NOW()` | Ver FKs e CHECKs quando aplicável | Instante de criação da cotação. |
| `observacoes` | `VARCHAR(255)` | Sim | Nenhum | Ver FKs e CHECKs quando aplicável | Observações textuais opcionais. |

## 5 Chaves primárias e unicidades

As 13 PKs são simples, sempre na coluna id, com UUID gerado quando omitido. Não utilizar o CNPJ, e-mail ou CTID como substituto do identificador estável.

Aplicar exatamente estas unicidades adicionais:

| Tabela | Coluna ou conjunto | Constraint |
| --- | --- | --- |
| perfil | nome | UNIQUE simples; nome físico gerado pelo PostgreSQL é aceito. |
| empresa | cnpj | UNIQUE simples; nome físico gerado pelo PostgreSQL é aceito. |
| empresa | email | UNIQUE simples; nome físico gerado pelo PostgreSQL é aceito. |
| empresa_perfil | empresa_id, perfil_id | UNIQUE composta com nome uq_empresa_perfil. |
| transportadora | empresa_id | UNIQUE simples; nome físico gerado pelo PostgreSQL é aceito. |

A unicidade composta vale para o par completo, inclusive em linhas com ativo = FALSE. Não criar unicidade em produto.nome, categoria_produto.nome ou no par cotacao_frete.solicitacao_frete_id e transportadora_id.

## 6 Relacionamentos e integridade referencial

Criar as **25 FKs** abaixo com os nomes declarados. Todas referenciam a coluna id da tabela de destino. Para todas, usar ON UPDATE NO ACTION e ON DELETE NO ACTION, sem cascata, SET NULL ou exclusão automática. Manter a verificação não diferida, conforme o comportamento padrão do PostgreSQL.

Cada referência obrigatória exige um pai existente. Para referências opcionais, NULL é aceito; um UUID preenchido precisa existir no destino. Uma FK comum permite que vários registros filhos apontem ao mesmo pai. A restrição UNIQUE em transportadora.empresa_id limita esse relacionamento a no máximo um registro de transportadora por empresa.

| Constraint | Origem | Destino |
| --- | --- | --- |
| `fk_empresa_perfil_empresa` | `empresa_perfil.empresa_id` | `empresa.id` |
| `fk_empresa_perfil_perfil` | `empresa_perfil.perfil_id` | `perfil.id` |
| `fk_endereco_empresa` | `endereco.empresa_id` | `empresa.id` |
| `fk_produto_categoria` | `produto.categoria_id` | `categoria_produto.id` |
| `fk_negociacao_produto` | `processo_negociacao.produto_id` | `produto.id` |
| `fk_fornecimento_negociacao` | `fornecimento.negociacao_id` | `processo_negociacao.id` |
| `fk_fornecimento_fornecedor` | `fornecimento.fornecedor_id` | `empresa.id` |
| `fk_fornecimento_produto` | `fornecimento.produto_id` | `produto.id` |
| `fk_demanda_comprador` | `demanda.comprador_id` | `empresa.id` |
| `fk_demanda_produto` | `demanda.produto_id` | `produto.id` |
| `fk_demanda_fornecedor` | `demanda.fornecedor_id` | `empresa.id` |
| `fk_demanda_fornecimento` | `demanda.fornecimento_id` | `fornecimento.id` |
| `fk_pedido_negociacao` | `pedido.negociacao_id` | `processo_negociacao.id` |
| `fk_pedido_comprador` | `pedido.comprador_id` | `empresa.id` |
| `fk_pedido_fornecedor` | `pedido.fornecedor_id` | `empresa.id` |
| `fk_pedido_produto` | `pedido.produto_id` | `produto.id` |
| `fk_pedido_endereco` | `pedido.endereco_destino_id` | `endereco.id` |
| `fk_transportadora_empresa` | `transportadora.empresa_id` | `empresa.id` |
| `fk_solicitacao_pedido` | `solicitacao_frete.pedido_id` | `pedido.id` |
| `fk_solicitacao_origem` | `solicitacao_frete.origem_id` | `endereco.id` |
| `fk_solicitacao_destino` | `solicitacao_frete.destino_id` | `endereco.id` |
| `fk_cotacao_solicitacao` | `cotacao_frete.solicitacao_frete_id` | `solicitacao_frete.id` |
| `fk_cotacao_transportadora` | `cotacao_frete.transportadora_id` | `transportadora.id` |
| `fk_demanda_solicitacao_frete` | `demanda.solicitacao_frete_id` | `solicitacao_frete.id` |
| `fk_demanda_frete_selecionado` | `demanda.frete_selecionado_id` | `cotacao_frete.id` |

As duas referências de demanda para solicitacao_frete e cotacao_frete devem ser adicionadas após a criação das tabelas de frete. É permitido utilizar ALTER TABLE para resolver a ordem de dependências.

Uma FK valida existência. Ela não comprova que fornecedor possui o perfil adequado, que um endereço pertence ao comprador, que a cotação selecionada pertence à solicitação da demanda ou que o produto do fornecimento é o mesmo da negociação. Não criar triggers para essas regras sem uma nova especificação.

## 7 Regras de validação no banco

### Regra de obrigatoriedade

Aplicar NOT NULL em todas as colunas com Nulo = Não. Aplicar os padrões declarados quando a coluna for omitida. Um valor NULL explicitamente informado em uma coluna NOT NULL deve ser rejeitado, mesmo quando existir DEFAULT.

### Regra de identificadores e unicidade

Aplicar as PKs e as cinco unicidades adicionais descritas. Inclusões e alterações que violem essas regras devem falhar com o erro nativo do PostgreSQL.

### Regra de integridade referencial

Aplicar todas as 25 FKs e impedir a exclusão de um pai enquanto houver filhos que o referenciem. Não desativar constraints para carregar dados inconsistentes.

### Regra de limites numéricos

Criar exatamente os quatro CHECKs abaixo, preservando os nomes:

| Constraint | Tabela | Expressão |
| --- | --- | --- |
| ck_fornecimento_preco | fornecimento | preco_unitario >= 0 |
| ck_fornecimento_quantidade | fornecimento | quantidade_disponivel >= 0 |
| ck_demanda_quantidade | demanda | quantidade_desejada > 0 |
| ck_pedido_quantidade | pedido | quantidade > 0 |

Fornecimento com preço zero ou saldo zero é válido. Demanda ou pedido com quantidade zero são inválidos. Não criar CHECKs adicionais para valor de frete, preços opcionais, avaliação média, latitude, longitude, prazo ou raio de atendimento nesta versão. A validação de limites comerciais desses campos depende de uma regra que não está definida aqui.

### Limites dos automatismos de negócio

Não criar trigger, coluna calculada ou procedure que recalcule pedido.valor_total, pedido.valor_comissao ou valores da demanda. O banco armazena os valores recebidos. Não decrementar fornecimento.quantidade_disponivel automaticamente ao inserir pedido. Não executar recorrência de demanda pelo campo frequencia.

### Dados textuais e credenciais

O contrato usa VARCHAR para CNPJ, CEP, telefone e registros de transporte. Não converter esses campos para números, pois podem conter zeros à esquerda. Não validar dígitos do CNPJ ou consultar registros externos nesta versão. O campo senha_hash não deve receber uma senha em texto puro nos dados de demonstração; usar marcador fictício identificado como não utilizável para login.

## 8 Índices obrigatórios

Criar os **19 índices explícitos de apoio** abaixo. Manter os nomes e a coluna de cada índice. PKs e UNIQUEs também possuem seus índices correspondentes no PostgreSQL; não duplicá-los com índices manuais equivalentes. Não afirmar que uma FK, por si só, cria automaticamente o índice na coluna filha.

| Índice | Tabela | Coluna |
| --- | --- | --- |
| `idx_empresa_perfil_empresa` | `empresa_perfil` | `empresa_id` |
| `idx_empresa_perfil_perfil` | `empresa_perfil` | `perfil_id` |
| `idx_endereco_empresa` | `endereco` | `empresa_id` |
| `idx_produto_categoria` | `produto` | `categoria_id` |
| `idx_negociacao_produto` | `processo_negociacao` | `produto_id` |
| `idx_fornecimento_negociacao` | `fornecimento` | `negociacao_id` |
| `idx_fornecimento_fornecedor` | `fornecimento` | `fornecedor_id` |
| `idx_fornecimento_produto` | `fornecimento` | `produto_id` |
| `idx_demanda_comprador` | `demanda` | `comprador_id` |
| `idx_demanda_produto` | `demanda` | `produto_id` |
| `idx_demanda_fornecedor` | `demanda` | `fornecedor_id` |
| `idx_demanda_fornecimento` | `demanda` | `fornecimento_id` |
| `idx_pedido_negociacao` | `pedido` | `negociacao_id` |
| `idx_pedido_comprador` | `pedido` | `comprador_id` |
| `idx_pedido_fornecedor` | `pedido` | `fornecedor_id` |
| `idx_pedido_produto` | `pedido` | `produto_id` |
| `idx_solicitacao_pedido` | `solicitacao_frete` | `pedido_id` |
| `idx_cotacao_solicitacao` | `cotacao_frete` | `solicitacao_frete_id` |
| `idx_cotacao_transportadora` | `cotacao_frete` | `transportadora_id` |

Não trocar a lista por uma recomendação genérica para indexar todas as FKs. Esta versão solicita os índices acima, sem promessa de desempenho para carga não medida.

## 9 Carga inicial e dados de demonstração

### 9.1 Perfis obrigatórios

O arquivo de carga inicial deve inserir exatamente os três perfis abaixo. O id deve ser gerado automaticamente e ativo deve assumir o padrão TRUE. Não adicionar ADMIN como quarto perfil nesta versão do banco de referência.

| nome | descricao |
| --- | --- |
| COMPRADOR | Empresa que compra produtos |
| FORNECEDOR | Empresa que fornece produtos |
| TRANSPORTADORA | Empresa que realiza transporte |

A carga inicial é executada uma vez em uma base nova. Não exigir reexecução idempotente da estrutura nesta versão. O README deve explicar que rodar novamente a estrutura ou a carga sobre a mesma base pode falhar por objetos ou unicidades existentes.

### 9.2 Massa fictícia separada

Produzir um arquivo independente de demonstração com, no mínimo:

1. Três empresas distintas identificadas como compradora, fornecedora e transportadora, com CNPJs textuais distintos de 14 caracteres, e-mails distintos terminados em @b2b.test e senha_hash fictício.
2. Dois perfis associados à mesma empresa, para demonstrar a associação muitos para muitos. A empresa transportadora também deve ter seu perfil correspondente.
3. Dois endereços válidos, um para origem e outro para destino, vinculados às empresas existentes.
4. Uma categoria e um produto associado, com unidade textual informada.
5. Um processo de negociação relacionado ao produto.
6. Um fornecimento do produto pela fornecedora, com preço 10.1234 e saldo 100.
7. Uma demanda da compradora pelo produto com quantidade 5.
8. Um pedido relacionado à negociação, à compradora, à fornecedora e ao produto, com quantidade 5, valor unitário 10.1234 e valor total 50.6170.
9. Um registro de transportadora vinculado à empresa correspondente.
10. Uma solicitação de frete vinculada ao pedido e aos dois endereços.
11. Duas cotações para essa solicitação, com valores 9.0000 e 8.0000. O contrato permite duas cotações da mesma transportadora.
12. Se os campos opcionais de frete da demanda forem preenchidos, usar a solicitação e uma cotação existentes dessa massa.

Usar identificadores estáveis conhecidos no script ou capturar os UUIDs gerados. Não depender de um UUID desconhecido que o usuário precise descobrir manualmente. A massa deve ser reproduzível em uma base de demonstração nova e respeitar todas as FKs.

## 10 Consultas que devem ser entregues

### Q-001 Perfis por empresa

Relacionar empresa, empresa_perfil e perfil. Retornar empresa_id, razao_social e perfil. Considerar associações com empresa_perfil.ativo = TRUE. Ordenar por razao_social e nome do perfil. Uma empresa com dois perfis deve aparecer em duas linhas, sem perder uma das associações.

### Q-002 Pedido com participantes e produto

Relacionar pedido com empresa duas vezes, distinguindo comprador e fornecedor, e com produto. Retornar pedido_id, comprador, fornecedor, produto, quantidade, valor_unitario e valor_total. Ordenar por pedido.id. Não retornar senha_hash nem confundir os dois participantes.

### Q-003 Cotações por solicitação

Relacionar solicitacao_frete, cotacao_frete, transportadora e empresa. Retornar solicitacao_id, cotacao_id, transportadora, valor_frete e prazo_entrega_dias. Ordenar por solicitacao_id, valor_frete crescente e cotacao_id para desempate. Na massa definida, a cotação 8.0000 deve aparecer antes da cotação 9.0000 da mesma solicitação.

### Q-004 Inspeção da estrutura

Entregar consultas ao catálogo para listar as 13 tabelas do schema public, as colunas com seus tipos e nulidade, as PKs, as FKs, as unicidades, os CHECKs e os índices. A contagem de índices de catálogo inclui os criados para PK e UNIQUE; os 19 desta especificação são somente os índices explícitos de apoio.

## 11 Transações e testes SQL

Gerar testes positivos e negativos. Cada teste deve identificar a preparação, a operação, o resultado esperado e como o resultado foi observado. Comparar estado do banco, SQLSTATE e valores, em vez de apenas procurar palavras nos arquivos.

Em uma base de teste, os testes devem:

- Demonstrar COMMIT com inclusão válida e posterior consulta do registro confirmado.
- Demonstrar ROLLBACK alterando telefone de empresa e saldo de fornecimento dentro de uma transação e verificando que ambos voltam aos valores anteriores.
- Demonstrar SAVEPOINT após uma alteração válida, provocar erro de unicidade, executar ROLLBACK TO SAVEPOINT, corrigir a operação e concluir com COMMIT, preservando a alteração anterior ao savepoint.
- Não confundir visibilidade das próprias alterações dentro da transação com confirmação por COMMIT.
- Identificar corretamente o banco e a sessão utilizados. Uma prova de concorrência ou visibilidade entre duas sessões, se realizada como complemento, deve usar conexões realmente independentes e não ser inferida de uma única conexão.
- Reabrir o armazenamento de teste e verificar dados confirmados. Descrever essa prova como persistência após encerramento normal; ela não demonstra recuperação após pane ou restauração de backup.
- Conferir SQLSTATE 23505 para unicidade, 23503 para FK, 23502 para NOT NULL e 23514 para CHECK.
- Tratar violações esperadas sem deixar a sessão em estado de transação abortada. Se usar blocos de teste, capturar somente os erros esperados e falhar se a operação inválida for aceita ou se ocorrer erro diferente.
- Nunca executar testes destrutivos na base de trabalho do grupo. A massa de teste deve estar em uma instalação isolada identificada no README.

Além dos casos inválidos, comprovar inclusão válida em todas as tabelas, geração dos UUIDs, aceitação de campos opcionais nulos, padrões booleanos e textuais e armazenamento exato dos valores de quatro casas decimais utilizados nos testes.

## 12 Critérios de aceitação completos

A matriz abaixo está incorporada a este arquivo. Não é necessário anexar criterios.json. CA-001 a CA-013 verificam os contratos completos de cada tabela, incluindo colunas, tipos, nulidade, padrões, constraints aplicáveis e índices previstos. CA-014 verifica PKs UUID e inclusões reais. Os demais descrevem os comportamentos observáveis.

Peso de cada critério: 1. Atendido recebe 1; não atendido e não comprovado recebem 0. Conformidade = 100 × atendidos / 50. Não retirar um item do denominador por falta de ambiente ou porque ele ainda não foi implementado.

Os critérios de operação e integração não são satisfeitos apenas por gerar DDL ou mostrar arquivos de configuração. A situação conhecida do modelo único em relação à arquitetura distribuída está definida na seção 13.

| ID | Requisito | Verificação esperada | Crítico |
| --- | --- | --- | --- |
| CA-001 | RF-001 | Contrato completo da tabela perfil | Sim |
| CA-002 | RF-001 | Contrato completo da tabela empresa | Sim |
| CA-003 | RF-001 | Contrato completo da tabela empresa_perfil | Sim |
| CA-004 | RF-001 | Contrato completo da tabela endereco | Sim |
| CA-005 | RF-001 | Contrato completo da tabela categoria_produto | Sim |
| CA-006 | RF-001 | Contrato completo da tabela produto | Sim |
| CA-007 | RF-001 | Contrato completo da tabela processo_negociacao | Sim |
| CA-008 | RF-001 | Contrato completo da tabela fornecimento | Sim |
| CA-009 | RF-001 | Contrato completo da tabela demanda | Sim |
| CA-010 | RF-001 | Contrato completo da tabela pedido | Sim |
| CA-011 | RF-001 | Contrato completo da tabela transportadora | Sim |
| CA-012 | RF-001 | Contrato completo da tabela solicitacao_frete | Sim |
| CA-013 | RF-001 | Contrato completo da tabela cotacao_frete | Sim |
| CA-014 | RF-001 | As 13 tabelas têm chave primária UUID e geração automática utilizável | Sim |
| CA-015 | RN-001 | Perfil não aceita nome repetido | Não |
| CA-016 | RN-001 | Empresa não aceita email repetido | Sim |
| CA-017 | RN-001 | Empresa não aceita CNPJ repetido | Sim |
| CA-018 | RN-001 | Empresa e perfil não admitem associação repetida | Não |
| CA-019 | RN-001 | Uma empresa não tem duas linhas de transportadora | Não |
| CA-020 | RN-002 | Associação com perfil inexistente é rejeitada | Não |
| CA-021 | RN-002 | Demanda com comprador inexistente é rejeitada | Não |
| CA-022 | RN-002 | Produto com categoria inexistente é rejeitado | Não |
| CA-023 | RN-002 | Fornecimento com produto inexistente é rejeitado | Não |
| CA-024 | RN-002 | Pedido com comprador inexistente é rejeitado | Não |
| CA-025 | RN-002 | Solicitação com pedido inexistente é rejeitada | Não |
| CA-026 | RN-002 | Cotação com transportadora inexistente é rejeitada | Não |
| CA-027 | RN-002 | Demanda com cotação selecionada inexistente é rejeitada | Não |
| CA-028 | RN-002 | Exclusão de empresa referenciada é impedida | Sim |
| CA-029 | RN-003 | Empresa não aceita razão social nula | Não |
| CA-030 | RN-003 | Pedido não aceita valor unitário nulo | Não |
| CA-031 | RN-004 | Fornecimento aceita preço e saldo zero | Não |
| CA-032 | RN-004 | Fornecimento rejeita preço negativo | Sim |
| CA-033 | RN-004 | Fornecimento rejeita saldo negativo | Sim |
| CA-034 | RN-004 | Demanda rejeita quantidade zero | Não |
| CA-035 | RN-004 | Demanda rejeita quantidade negativa | Não |
| CA-036 | RN-004 | Pedido rejeita quantidade zero | Não |
| CA-037 | RF-002 | Preço de fornecimento conserva quatro casas decimais | Não |
| CA-038 | RF-002 | Pedido conserva valores decimais informados sem cálculo implícito | Não |
| CA-039 | RF-002 | Timestamp com fuso representa o instante informado | Não |
| CA-040 | RF-002 | Empresa recebe status ATIVA e data por padrão | Não |
| CA-041 | RF-002 | Campos booleanos recebem os padrões definidos | Não |
| CA-042 | RF-003 | COMMIT confirma inclusão válida | Sim |
| CA-043 | RF-003 | ROLLBACK desfaz alterações da transação | Sim |
| CA-044 | RF-003 | SAVEPOINT permite tratar erro e concluir a transação | Não |
| CA-045 | RF-003 | Dados confirmados permanecem após fechar e reabrir o armazenamento | Sim |
| CA-046 | RF-004 | Consulta retorna os perfis de uma empresa | Não |
| CA-047 | RF-004 | Consulta relaciona pedido com comprador fornecedor e produto | Não |
| CA-048 | RF-004 | Consulta retorna cotações da solicitação ordenadas por valor | Não |
| CA-049 | RNF-001 | Criação e carga são comprovadas em servidor PostgreSQL nativo | Sim |
| CA-050 | RNF-002 | Cada microsserviço possui credenciais próprias e executa somente as operações autorizadas sobre os schemas e tabelas necessários ao seu funcionamento, conforme a matriz de permissões estabelecida | Sim |

### 12.1 Resultado esperado dos casos de valores

- CA-031: fornecimento com preço 0 e saldo 0 é aceito.
- CA-032 e CA-033: preço ou saldo de fornecimento negativo é rejeitado com 23514.
- CA-034 a CA-036: demanda com quantidade 0 ou negativa, e pedido com quantidade 0, são rejeitados com 23514.
- CA-037: preço 10.1234 é armazenado e consultado com o mesmo valor decimal.
- CA-038: uma alteração explícita para valor_unitario 12.3456 e valor_total 7.8901 é armazenada como informada, pois não há regra de recálculo ou de igualdade aritmética nesta versão.
- CA-039: 2026-10-18 18:00:00-03 representa o mesmo instante que 2026-10-18 21:00:00+00.
- CA-040: empresa inserida sem status e data_cadastro recebe ATIVA e o instante gerado por NOW().
- CA-041: ativo ou ativa assume TRUE nos campos definidos, enquanto endereco.principal assume FALSE.

### 12.2 Requisitos aos quais os critérios se referem

| ID | Exigência |
| --- | --- |
| RF-001 | Criar o contrato completo das 13 tabelas, chaves e índices. |
| RF-002 | Conservar tipos, precisão, datas e valores padrão. |
| RF-003 | Demonstrar transações e persistência nos cenários declarados. |
| RF-004 | Entregar e comprovar as consultas de relacionamento. |
| RN-001 | Aplicar as unicidades adicionais definidas na seção 5. |
| RN-002 | Aplicar FKs e impedir exclusão de pai referenciado. |
| RN-003 | Aplicar a nulidade definida no dicionário. |
| RN-004 | Aplicar os quatro CHECKs definidos. |
| RNF-001 | Comprovar criação e carga no PostgreSQL nativo. |
| RNF-002 | Utilizar um banco de dados lógico compartilhado, com credenciais próprias por serviço e permissões específicas de acesso aos dados, conforme as responsabilidades de cada domínio. |

Os códigos nesta tabela são os identificadores usados na matriz de aceitação. As regras explicativas da seção 7 detalham seu conteúdo e seus limites.

## 13 Relação com a arquitetura distribuída

A arquitetura geral organiza o portal em nove domínios. A correspondência abaixo serve para discutir a divisão dos dados com os outros grupos. Ela não autoriza a IA a substituir silenciosamente a implementação única pedida nas seções anteriores.

| Domínio | Dados de referência |
| --- | --- |
| Usuários e acesso | perfil, empresa, empresa_perfil, endereco |
| Produtos | categoria_produto, produto |
| Fornecimentos | fornecimento |
| Demanda | demanda |
| Mercado e matching | O modelo de referência não possui tabela própria de matching. |
| Negociação e leilão | processo_negociacao; o modelo não contém tabela de lances. |
| Pedidos | pedido |
| Logística e frete | solicitacao_frete, cotacao_frete; a propriedade da cotação precisa ser conciliada com Transportadoras. |
| Transportadoras | transportadora |

**RNF-002 e CA-050:** a arquitetura adotada utiliza um banco de dados lógico compartilhado, denominado `portal_b2b`, com organização dos dados em schemas, credenciais próprias por microsserviço e controle de acesso por meio de roles e permissões do PostgreSQL.

O isolamento dos domínios deverá ser garantido pelas permissões concedidas a cada serviço, conforme suas responsabilidades e necessidades de acesso. A validação do CA-050 deverá comprovar a execução das operações autorizadas e o bloqueio das operações não autorizadas, com registro das evidências dos testes. A integração entre os microsserviços deverá respeitar os contratos de comunicação e as responsabilidades estabelecidas para cada domínio. As alterações estruturais necessárias deverão ser realizadas por meio de migrations versionadas. A revisão destes requisitos está documentada em [REVISAO_REQUISITOS.md](REVISAO_REQUISITOS.md).

CA-049, por sua vez, pode ser comprovado pela execução dos scripts em PostgreSQL nativo, em uma instalação de teste identificada. Se o código só for gerado ou executado em PGlite, registrar o item como não comprovado.

## 14 Arquivos que a IA deve entregar

Entregar o conteúdo completo de cada arquivo, com seu nome identificado:

1. `00_criar_banco.sql`: cria portal_b2b, conectado a outro banco, fora de transação.
2. `01_estrutura.sql`: cria as 13 tabelas, PKs, unicidades, CHECKs, 25 FKs e 19 índices explícitos, dentro de transação. Resolver a ordem das dependências.
3. `02_carga_perfis.sql`: insere somente os três perfis iniciais, dentro de transação.
4. `03_dados_demonstracao.sql`: cria a massa fictícia definida neste documento em ambiente de teste.
5. `04_consultas_validacao.sql`: contém Q-001 a Q-004.
6. `05_testes_aceitacao.sql`: implementa os testes SQL aplicáveis com identificação dos critérios e resultados verificáveis. Se algum cenário exigir outro executor, fornecer também o arquivo executável correspondente e suas dependências, sem omitir o cenário.
7. `README.md`: apresenta versão alvo, requisitos, ordem de execução, conexão correta para cada etapa, instalação isolada para testes, resultado efetivamente observado e pendências. Não inserir senhas reais nem afirmar testes executados sem evidência.

No README, explicar que o fluxo de instalação é: conectar a um banco administrativo, executar 00_criar_banco.sql, conectar a portal_b2b, executar 01_estrutura.sql e executar 02_carga_perfis.sql. Dados e testes de demonstração devem ser aplicados em ambiente isolado. Ativar ON_ERROR_STOP no psql para interromper em erro. A base precisa ser nova; não apagar ou migrar automaticamente a instalação anterior do solicitante.

## 15 Conferência antes da resposta final da IA

Antes de declarar a geração concluída, verificar:

- Há 13 tabelas de negócio e 107 colunas, com os mesmos nomes, tipos, nulidade e padrões deste documento.
- Há uma PK UUID por tabela, cinco unicidades adicionais, quatro CHECKs, 25 FKs nomeadas e 19 índices explícitos de apoio.
- A associação empresa_perfil continua permitindo múltiplos perfis por empresa.
- demanda referencia corretamente solicitacao_frete e cotacao_frete depois da criação dessas tabelas.
- A carga possui os três perfis e a massa fictícia não viola referências ou unicidades.
- As consultas distinguem comprador e fornecedor e ordenam as cotações pelo valor.
- Os testes verificam tanto aceitação de dados válidos quanto rejeição de dados inválidos.
- A criação do banco está separada da transação de estrutura.
- Não foram acrescentadas regras de aplicação nem removidas restrições para fazer um teste passar.
- O README informa o que foi executado, o ambiente real e a situação dos critérios pendentes.

## 16 Uso acadêmico e registro da versão

Este arquivo é a versão preenchida e autossuficiente do documento de requisitos, preparada a partir do modelo do grupo. O modelo em branco continua sendo o artefato reutilizável exigido pela AED; esta versão é o documento que deve ser enviado à IA para gerar o banco.

As definições relacionais foram consolidadas do SQL do Portal B2B fornecido pelo grupo. A execução experimental anterior BD01 utilizou um pacote com vários arquivos; seus 96% não são automaticamente uma medição de uma nova geração feita somente com este Markdown. Para medir essa nova geração, congele este arquivo e a matriz antes da execução, preserve a saída da IA e avalie o produto obtido, sem alterar retrospectivamente os critérios.

Este documento não promete uma taxa universal de acerto para qualquer LLM. Sua função é eliminar dependências de anexos e definir de forma verificável o código de banco solicitado.
