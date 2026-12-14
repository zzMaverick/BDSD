-- Testes somente em instalação ISOLADA com 01, 02 e 03 aplicados.
-- psql -X -v ON_ERROR_STOP=1 -v ambiente_teste=isolado -d portal_b2b -f 05_testes_aceitacao.sql
-- Este arquivo usa metacomandos psql; para pgAdmin, use psql ou o terminal PSQL Tool.
-- Acrescente -v escopo=integracao após aplicar 01, 02 e as migrations na base isolada.
\set ON_ERROR_STOP on
\if :{?ambiente_teste}
  SELECT :'ambiente_teste' = 'isolado' AS permitido \gset
\else
  \echo 'Informe -v ambiente_teste=isolado somente no servidor isolado de testes.'
  \quit 3
\endif
\if :permitido
\else
  \echo 'Execução recusada: ambiente_teste deve ser isolado.'
  \quit 3
\endif
\if :{?escopo}
\else
  \set escopo base
\endif
SELECT :'escopo' IN ('base', 'integracao') AS escopo_valido \gset
\if :escopo_valido
\else
  \echo 'Escopo inválido. Use base ou integracao.'
  \quit 3
\endif
SELECT :'escopo' = 'integracao' AS escopo_integracao \gset
SET TIME ZONE 'UTC';
SELECT current_database() AS banco, current_user AS usuario, pg_backend_pid() AS sessao,
       version() AS versao, current_setting('TimeZone') AS fuso;
CREATE TEMP TABLE b2b_resultados (
  criterio text PRIMARY KEY, atendido boolean NOT NULL,
  esperado text NOT NULL, observado text NOT NULL
);
CREATE FUNCTION pg_temp.b2b_assert(criterio text, ok boolean, esperado text, observado text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  INSERT INTO pg_temp.b2b_resultados VALUES (criterio, coalesce(ok,false), esperado, coalesce(observado,'NULL'));
END $$;
CREATE FUNCTION pg_temp.b2b_assert_true(ok boolean, mensagem text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
 IF ok IS DISTINCT FROM TRUE THEN RAISE EXCEPTION '%', mensagem; END IF;
END $$;
-- A operação inválida é executada em subtransação. Somente o SQLSTATE
-- esperado é tratado; qualquer outro erro é propagado. Aceitação indevida falha.
CREATE FUNCTION pg_temp.b2b_espera_erro(comando text, esperado text)
RETURNS text LANGUAGE plpgsql AS $$
DECLARE estado text; restricao text;
BEGIN
 BEGIN
   EXECUTE comando;
 EXCEPTION WHEN OTHERS THEN
   GET STACKED DIAGNOSTICS estado=RETURNED_SQLSTATE, restricao=CONSTRAINT_NAME;
   IF estado<>esperado THEN RAISE; END IF;
   RETURN 'SQLSTATE='||estado||'; constraint='||coalesce(restricao,'');
 END;
 RAISE EXCEPTION 'Operação inválida foi aceita: %; esperado SQLSTATE %', comando, esperado;
END $$;
CREATE TEMP TABLE b2b_colunas_esperadas (
 tabela text, posicao integer, coluna text, tipo text, obrigatoria boolean, padrao text
);
INSERT INTO b2b_colunas_esperadas VALUES
('perfil',1,'id','uuid',true,'gen_random_uuid()'),
('perfil',2,'nome','character varying(50)',true,NULL),
('perfil',3,'descricao','character varying(255)',false,NULL),
('perfil',4,'ativo','boolean',true,'true'),
('empresa',1,'id','uuid',true,'gen_random_uuid()'),
('empresa',2,'razao_social','character varying(150)',true,NULL),
('empresa',3,'nome_fantasia','character varying(150)',false,NULL),
('empresa',4,'cnpj','character varying(14)',true,NULL),
('empresa',5,'email','character varying(150)',true,NULL),
('empresa',6,'telefone','character varying(20)',false,NULL),
('empresa',7,'senha_hash','character varying(255)',true,NULL),
('empresa',8,'status','character varying(20)',true,'''ATIVA''::character varying'),
('empresa',9,'data_cadastro','timestamp with time zone',true,'now()'),
('empresa_perfil',1,'id','uuid',true,'gen_random_uuid()'),
('empresa_perfil',2,'empresa_id','uuid',true,NULL),
('empresa_perfil',3,'perfil_id','uuid',true,NULL),
('empresa_perfil',4,'ativo','boolean',true,'true'),
('endereco',1,'id','uuid',true,'gen_random_uuid()'),
('endereco',2,'empresa_id','uuid',true,NULL),
('endereco',3,'tipo','character varying(30)',false,NULL),
('endereco',4,'logradouro','character varying(150)',false,NULL),
('endereco',5,'numero','character varying(20)',false,NULL),
('endereco',6,'bairro','character varying(100)',false,NULL),
('endereco',7,'cidade','character varying(100)',false,NULL),
('endereco',8,'estado','character varying(2)',false,NULL),
('endereco',9,'cep','character varying(8)',false,NULL),
('endereco',10,'latitude','numeric(10,8)',false,NULL),
('endereco',11,'longitude','numeric(11,8)',false,NULL),
('endereco',12,'principal','boolean',true,'false'),
('categoria_produto',1,'id','uuid',true,'gen_random_uuid()'),
('categoria_produto',2,'nome','character varying(100)',true,NULL),
('categoria_produto',3,'descricao','character varying(255)',false,NULL),
('categoria_produto',4,'ativa','boolean',true,'true'),
('produto',1,'id','uuid',true,'gen_random_uuid()'),
('produto',2,'categoria_id','uuid',true,NULL),
('produto',3,'nome','character varying(150)',true,NULL),
('produto',4,'descricao','character varying(255)',false,NULL),
('produto',5,'unidade_medida','character varying(30)',false,NULL),
('produto',6,'tipo_transporte_necessario','character varying(50)',false,NULL),
('produto',7,'ativo','boolean',true,'true'),
('processo_negociacao',1,'id','uuid',true,'gen_random_uuid()'),
('processo_negociacao',2,'produto_id','uuid',true,NULL),
('processo_negociacao',3,'modo','character varying(20)',false,NULL),
('processo_negociacao',4,'status','character varying(20)',true,'''ABERTO''::character varying'),
('processo_negociacao',5,'data_inicio','timestamp with time zone',true,'now()'),
('processo_negociacao',6,'data_fim','timestamp with time zone',false,NULL),
('processo_negociacao',7,'valor_reserva','numeric(18,4)',false,NULL),
('fornecimento',1,'id','uuid',true,'gen_random_uuid()'),
('fornecimento',2,'negociacao_id','uuid',true,NULL),
('fornecimento',3,'fornecedor_id','uuid',true,NULL),
('fornecimento',4,'produto_id','uuid',true,NULL),
('fornecimento',5,'preco_unitario','numeric(18,4)',true,NULL),
('fornecimento',6,'quantidade_disponivel','integer',true,NULL),
('fornecimento',7,'ativo','boolean',true,'true'),
('demanda',1,'id','uuid',true,'gen_random_uuid()'),
('demanda',2,'comprador_id','uuid',true,NULL),
('demanda',3,'produto_id','uuid',true,NULL),
('demanda',4,'quantidade_desejada','integer',true,NULL),
('demanda',5,'tipo_demanda','character varying(20)',false,NULL),
('demanda',6,'preco_maximo','numeric(18,4)',false,NULL),
('demanda',7,'frequencia','character varying(20)',false,NULL),
('demanda',8,'data_limite','date',false,NULL),
('demanda',9,'fornecedor_id','uuid',false,NULL),
('demanda',10,'preco_final','numeric(18,4)',false,NULL),
('demanda',11,'valor_total','numeric(18,4)',false,NULL),
('demanda',12,'frete_selecionado_id','uuid',false,NULL),
('demanda',13,'valor_frete','numeric(18,4)',false,NULL),
('demanda',14,'status_frete','character varying(20)',false,NULL),
('demanda',15,'solicitacao_frete_id','uuid',false,NULL),
('demanda',16,'fornecimento_id','uuid',false,NULL),
('demanda',17,'status','character varying(20)',false,NULL),
('demanda',18,'data_criacao','timestamp with time zone',true,'now()'),
('pedido',1,'id','uuid',true,'gen_random_uuid()'),
('pedido',2,'negociacao_id','uuid',true,NULL),
('pedido',3,'comprador_id','uuid',true,NULL),
('pedido',4,'fornecedor_id','uuid',true,NULL),
('pedido',5,'produto_id','uuid',true,NULL),
('pedido',6,'quantidade','integer',true,NULL),
('pedido',7,'valor_unitario','numeric(18,4)',true,NULL),
('pedido',8,'valor_total','numeric(18,4)',true,NULL),
('pedido',9,'valor_comissao','numeric(18,4)',false,NULL),
('pedido',10,'endereco_destino_id','uuid',false,NULL),
('pedido',11,'status','character varying(20)',false,NULL),
('pedido',12,'data_criacao','timestamp with time zone',true,'now()'),
('transportadora',1,'id','uuid',true,'gen_random_uuid()'),
('transportadora',2,'empresa_id','uuid',true,NULL),
('transportadora',3,'modal_transporte','character varying(30)',false,NULL),
('transportadora',4,'raio_atendimento','integer',false,NULL),
('transportadora',5,'cnh_antt','character varying(30)',false,NULL),
('transportadora',6,'avaliacao_media','numeric(3,2)',false,NULL),
('transportadora',7,'ativa','boolean',true,'true'),
('solicitacao_frete',1,'id','uuid',true,'gen_random_uuid()'),
('solicitacao_frete',2,'pedido_id','uuid',true,NULL),
('solicitacao_frete',3,'origem_id','uuid',true,NULL),
('solicitacao_frete',4,'destino_id','uuid',true,NULL),
('solicitacao_frete',5,'status','character varying(20)',false,NULL),
('solicitacao_frete',6,'data_solicitacao','timestamp with time zone',true,'now()'),
('solicitacao_frete',7,'data_limite','timestamp with time zone',false,NULL),
('solicitacao_frete',8,'observacoes','character varying(255)',false,NULL),
('cotacao_frete',1,'id','uuid',true,'gen_random_uuid()'),
('cotacao_frete',2,'solicitacao_frete_id','uuid',true,NULL),
('cotacao_frete',3,'transportadora_id','uuid',true,NULL),
('cotacao_frete',4,'valor_frete','numeric(18,4)',true,NULL),
('cotacao_frete',5,'prazo_entrega_dias','integer',false,NULL),
('cotacao_frete',6,'status','character varying(20)',false,NULL),
('cotacao_frete',7,'data_cotacao','timestamp with time zone',true,'now()'),
('cotacao_frete',8,'observacoes','character varying(255)',false,NULL);

-- A migration 026 estende o catálogo integrado; o escopo base mantém o contrato original.
INSERT INTO b2b_colunas_esperadas
SELECT 'produto',8,'sku','character varying(64)',false,NULL
WHERE :'escopo' = 'integracao';

CREATE TEMP TABLE b2b_fks_esperadas(tabela text,nome text,coluna text,destino text);
INSERT INTO b2b_fks_esperadas VALUES
('empresa_perfil','fk_empresa_perfil_empresa','empresa_id','empresa'),
('empresa_perfil','fk_empresa_perfil_perfil','perfil_id','perfil'),
('endereco','fk_endereco_empresa','empresa_id','empresa'),
('produto','fk_produto_categoria','categoria_id','categoria_produto'),
('processo_negociacao','fk_negociacao_produto','produto_id','produto'),
('fornecimento','fk_fornecimento_negociacao','negociacao_id','processo_negociacao'),
('fornecimento','fk_fornecimento_fornecedor','fornecedor_id','empresa'),
('fornecimento','fk_fornecimento_produto','produto_id','produto'),
('demanda','fk_demanda_comprador','comprador_id','empresa'),
('demanda','fk_demanda_produto','produto_id','produto'),
('demanda','fk_demanda_fornecedor','fornecedor_id','empresa'),
('demanda','fk_demanda_fornecimento','fornecimento_id','fornecimento'),
('pedido','fk_pedido_negociacao','negociacao_id','processo_negociacao'),
('pedido','fk_pedido_comprador','comprador_id','empresa'),
('pedido','fk_pedido_fornecedor','fornecedor_id','empresa'),
('pedido','fk_pedido_produto','produto_id','produto'),
('pedido','fk_pedido_endereco','endereco_destino_id','endereco'),
('transportadora','fk_transportadora_empresa','empresa_id','empresa'),
('solicitacao_frete','fk_solicitacao_pedido','pedido_id','pedido'),
('solicitacao_frete','fk_solicitacao_origem','origem_id','endereco'),
('solicitacao_frete','fk_solicitacao_destino','destino_id','endereco'),
('cotacao_frete','fk_cotacao_solicitacao','solicitacao_frete_id','solicitacao_frete'),
('cotacao_frete','fk_cotacao_transportadora','transportadora_id','transportadora'),
('demanda','fk_demanda_solicitacao_frete','solicitacao_frete_id','solicitacao_frete'),
('demanda','fk_demanda_frete_selecionado','frete_selecionado_id','cotacao_frete');

CREATE TEMP TABLE b2b_indices_esperados(
 tabela text,nome text,coluna text,unico boolean DEFAULT false,parcial boolean DEFAULT false
);
INSERT INTO b2b_indices_esperados(tabela,nome,coluna) VALUES
('empresa_perfil','idx_empresa_perfil_empresa','empresa_id'),
('empresa_perfil','idx_empresa_perfil_perfil','perfil_id'),
('endereco','idx_endereco_empresa','empresa_id'),
('produto','idx_produto_categoria','categoria_id'),
('processo_negociacao','idx_negociacao_produto','produto_id'),
('fornecimento','idx_fornecimento_negociacao','negociacao_id'),
('fornecimento','idx_fornecimento_fornecedor','fornecedor_id'),
('fornecimento','idx_fornecimento_produto','produto_id'),
('demanda','idx_demanda_comprador','comprador_id'),
('demanda','idx_demanda_produto','produto_id'),
('demanda','idx_demanda_fornecedor','fornecedor_id'),
('demanda','idx_demanda_fornecimento','fornecimento_id'),
('pedido','idx_pedido_negociacao','negociacao_id'),
('pedido','idx_pedido_comprador','comprador_id'),
('pedido','idx_pedido_fornecedor','fornecedor_id'),
('pedido','idx_pedido_produto','produto_id'),
('solicitacao_frete','idx_solicitacao_pedido','pedido_id'),
('cotacao_frete','idx_cotacao_solicitacao','solicitacao_frete_id'),
('cotacao_frete','idx_cotacao_transportadora','transportadora_id');

-- Os índices da 026 usam expressões, sem uma coluna direta na chave do índice.
\if :escopo_integracao
INSERT INTO b2b_indices_esperados VALUES
('produto','uq_produto_nome_normalizado',NULL,true,false),
('produto','uq_produto_sku_normalizado',NULL,true,true);
\endif

CREATE TEMP TABLE b2b_uniques_esperadas(tabela text,nome text,colunas text[]);
INSERT INTO b2b_uniques_esperadas VALUES
('perfil','perfil_nome_key',ARRAY['nome']::text[]),
('empresa','empresa_cnpj_key',ARRAY['cnpj']::text[]),
('empresa','empresa_email_key',ARRAY['email']::text[]),
('empresa_perfil','uq_empresa_perfil',ARRAY['empresa_id','perfil_id']::text[]),
('transportadora','transportadora_empresa_id_key',ARRAY['empresa_id']::text[]);

CREATE TEMP TABLE b2b_checks_esperados(tabela text,nome text,expressao text);
INSERT INTO b2b_checks_esperados VALUES
('fornecimento','ck_fornecimento_preco','preco_unitario>=0'),
('fornecimento','ck_fornecimento_quantidade','quantidade_disponivel>=0'),
('demanda','ck_demanda_quantidade','quantidade_desejada>0'),
('pedido','ck_pedido_quantidade','quantidade>0');

INSERT INTO b2b_checks_esperados
SELECT 'produto','ck_produto_nome_nao_vazio',NULL
WHERE :'escopo' = 'integracao';
INSERT INTO b2b_checks_esperados
SELECT 'produto','ck_produto_sku_nao_vazio',NULL
WHERE :'escopo' = 'integracao';

-- CA-001 a CA-013: compara cada coluna e todos os grupos de constraints/índices.
CREATE TEMP VIEW b2b_colunas_reais AS
 SELECT c.relname::text tabela,a.attnum::integer posicao,a.attname::text coluna,
 format_type(a.atttypid,a.atttypmod) tipo,a.attnotnull obrigatoria,
 pg_get_expr(d.adbin,d.adrelid) padrao
 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 JOIN pg_attribute a ON a.attrelid=c.oid AND a.attnum>0 AND NOT a.attisdropped
 LEFT JOIN pg_attrdef d ON d.adrelid=c.oid AND d.adnum=a.attnum
 WHERE n.nspname='public' AND c.relkind='r';
CREATE TEMP VIEW b2b_restricoes_reais AS
 SELECT c.relname::text tabela,k.*,
 ARRAY(SELECT a.attname::text FROM unnest(k.conkey) WITH ORDINALITY AS v(num,ord)
 JOIN pg_attribute a ON a.attrelid=k.conrelid AND a.attnum=v.num ORDER BY v.ord) colunas,
 d.relname::text destino, nd.nspname::text schema_destino,
 ARRAY(SELECT a.attname::text FROM unnest(k.confkey) WITH ORDINALITY AS v(num,ord)
 JOIN pg_attribute a ON a.attrelid=k.confrelid AND a.attnum=v.num ORDER BY v.ord) colunas_destino
 FROM pg_constraint k JOIN pg_class c ON c.oid=k.conrelid
 JOIN pg_namespace n ON n.oid=c.relnamespace
 LEFT JOIN pg_class d ON d.oid=k.confrelid
 LEFT JOIN pg_namespace nd ON nd.oid=d.relnamespace
 WHERE n.nspname='public';
CREATE TEMP VIEW b2b_indices_reais AS
 SELECT t.relname::text tabela,i.relname::text nome,
 a.attname::text coluna, x.indisunique AS unico, x.indpred IS NOT NULL AS parcial,
 x.indisvalid AND x.indisready AND x.indnkeyatts=1 AND x.indnatts=1
 AND am.amname='btree' AND x.indoption[0]=0 AS valido
 FROM pg_index x JOIN pg_class t ON t.oid=x.indrelid
 JOIN pg_namespace n ON n.oid=t.relnamespace
 JOIN pg_class i ON i.oid=x.indexrelid JOIN pg_am am ON am.oid=i.relam
 LEFT JOIN pg_attribute a ON a.attrelid=t.oid AND a.attnum=x.indkey[0]
 WHERE n.nspname='public' AND NOT EXISTS(SELECT 1 FROM pg_constraint k WHERE k.conindid=x.indexrelid);
CREATE FUNCTION pg_temp.b2b_contrato(t text) RETURNS boolean LANGUAGE sql AS $$
 SELECT
 NOT EXISTS ((SELECT * FROM b2b_colunas_esperadas WHERE tabela=t EXCEPT SELECT * FROM b2b_colunas_reais WHERE tabela=t)
 UNION ALL (SELECT * FROM b2b_colunas_reais WHERE tabela=t EXCEPT SELECT * FROM b2b_colunas_esperadas WHERE tabela=t))
 AND (SELECT count(*)=1 FROM b2b_restricoes_reais WHERE tabela=t AND contype='p' AND colunas=ARRAY['id'] AND convalidated AND NOT condeferrable)
 AND (SELECT count(*) FROM b2b_restricoes_reais WHERE tabela=t AND contype='u')=(SELECT count(*) FROM b2b_uniques_esperadas WHERE tabela=t)
 AND NOT EXISTS(SELECT 1 FROM b2b_uniques_esperadas e WHERE e.tabela=t AND NOT EXISTS(
 SELECT 1 FROM b2b_restricoes_reais a WHERE a.tabela=t AND a.contype='u' AND a.colunas=e.colunas
 AND a.convalidated AND NOT a.condeferrable AND (e.nome<>'uq_empresa_perfil' OR a.conname=e.nome)))
 AND (SELECT count(*) FROM b2b_restricoes_reais WHERE tabela=t AND contype='f')=(SELECT count(*) FROM b2b_fks_esperadas WHERE tabela=t)
 AND NOT EXISTS(SELECT 1 FROM b2b_fks_esperadas e WHERE e.tabela=t AND NOT EXISTS(
 SELECT 1 FROM b2b_restricoes_reais a WHERE a.tabela=t AND a.contype='f' AND a.conname=e.nome
 AND a.colunas=ARRAY[e.coluna] AND a.destino=e.destino AND a.schema_destino='public'
 AND a.colunas_destino=ARRAY['id'] AND a.confupdtype='a' AND a.confdeltype='a'
 AND NOT a.condeferrable AND NOT a.condeferred AND a.convalidated))
 AND (SELECT count(*) FROM b2b_restricoes_reais WHERE tabela=t AND contype='c')=(SELECT count(*) FROM b2b_checks_esperados WHERE tabela=t)
 AND NOT EXISTS(SELECT 1 FROM b2b_checks_esperados e WHERE e.tabela=t AND NOT EXISTS(
 SELECT 1 FROM b2b_restricoes_reais a WHERE a.tabela=t AND a.contype='c' AND a.conname=e.nome AND a.convalidated
 AND (e.expressao IS NULL OR regexp_replace(replace(pg_get_expr(a.conbin,a.conrelid),'::numeric',''),'[()[:space:]]','','g')=e.expressao)))
 AND (SELECT count(*) FROM b2b_indices_reais WHERE tabela=t)=(SELECT count(*) FROM b2b_indices_esperados WHERE tabela=t)
 AND NOT EXISTS(SELECT 1 FROM b2b_indices_esperados e WHERE e.tabela=t AND NOT EXISTS(
 SELECT 1 FROM b2b_indices_reais a WHERE a.tabela=t AND a.nome=e.nome AND a.valido
 AND a.coluna IS NOT DISTINCT FROM e.coluna AND a.unico=e.unico AND a.parcial=e.parcial))
 AND NOT EXISTS(SELECT 1 FROM pg_trigger g WHERE g.tgrelid=('public.'||t)::regclass AND NOT g.tgisinternal);
$$;


SELECT pg_temp.b2b_assert('CA-001',pg_temp.b2b_contrato('perfil'),'Contrato completo de perfil',CASE WHEN pg_temp.b2b_contrato('perfil') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-002',pg_temp.b2b_contrato('empresa'),'Contrato completo de empresa',CASE WHEN pg_temp.b2b_contrato('empresa') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-003',pg_temp.b2b_contrato('empresa_perfil'),'Contrato completo de empresa_perfil',CASE WHEN pg_temp.b2b_contrato('empresa_perfil') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-004',pg_temp.b2b_contrato('endereco'),'Contrato completo de endereco',CASE WHEN pg_temp.b2b_contrato('endereco') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-005',pg_temp.b2b_contrato('categoria_produto'),'Contrato completo de categoria_produto',CASE WHEN pg_temp.b2b_contrato('categoria_produto') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-006',pg_temp.b2b_contrato('produto'),'Contrato completo de produto',CASE WHEN pg_temp.b2b_contrato('produto') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-007',pg_temp.b2b_contrato('processo_negociacao'),'Contrato completo de processo_negociacao',CASE WHEN pg_temp.b2b_contrato('processo_negociacao') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-008',pg_temp.b2b_contrato('fornecimento'),'Contrato completo de fornecimento',CASE WHEN pg_temp.b2b_contrato('fornecimento') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-009',pg_temp.b2b_contrato('demanda'),'Contrato completo de demanda',CASE WHEN pg_temp.b2b_contrato('demanda') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-010',pg_temp.b2b_contrato('pedido'),'Contrato completo de pedido',CASE WHEN pg_temp.b2b_contrato('pedido') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-011',pg_temp.b2b_contrato('transportadora'),'Contrato completo de transportadora',CASE WHEN pg_temp.b2b_contrato('transportadora') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-012',pg_temp.b2b_contrato('solicitacao_frete'),'Contrato completo de solicitacao_frete',CASE WHEN pg_temp.b2b_contrato('solicitacao_frete') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

SELECT pg_temp.b2b_assert('CA-013',pg_temp.b2b_contrato('cotacao_frete'),'Contrato completo de cotacao_frete',CASE WHEN pg_temp.b2b_contrato('cotacao_frete') THEN 'Colunas, tipos, nulos, padrões, PK, UNIQUE, FKs, CHECKs e índices conferem' ELSE 'Divergência no catálogo' END);

CREATE TEMP VIEW b2b_tabelas_base AS
 SELECT DISTINCT tabela FROM b2b_colunas_esperadas;

-- O contrato base continua estrito. Na integração, a 006 tem uma lista
-- explícita de extensões no public e o runner pode criar seu próprio histórico.
WITH tabelas_public AS (
 SELECT c.relname::text AS tabela
 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
 WHERE n.nspname='public' AND c.relkind IN ('r', 'p', 'f')
), tabelas_extras AS (
 SELECT tabela FROM tabelas_public
 EXCEPT SELECT tabela FROM b2b_tabelas_base
)
SELECT pg_temp.b2b_assert_true(
 CASE WHEN :'escopo' = 'integracao' THEN
   (SELECT array_agg(tabela ORDER BY tabela)
    FROM tabelas_extras WHERE tabela <> 'schema_migrations')
   = ARRAY['negociacao_detalhe','negociacao_lance','negociacao_proposta']
 ELSE NOT EXISTS (SELECT 1 FROM tabelas_extras)
 END,
 'Tabelas adicionais em public divergentes do escopo ' || :'escopo');

SELECT pg_temp.b2b_assert_true(
 (SELECT count(*)=CASE WHEN :'escopo'='integracao' THEN 108 ELSE 107 END
  FROM b2b_colunas_reais JOIN b2b_tabelas_base USING (tabela))
 AND (SELECT count(*)=13 FROM b2b_restricoes_reais JOIN b2b_tabelas_base USING (tabela) WHERE contype='p')
 AND (SELECT count(*)=5 FROM b2b_restricoes_reais JOIN b2b_tabelas_base USING (tabela) WHERE contype='u')
 AND (SELECT count(*)=25 FROM b2b_restricoes_reais JOIN b2b_tabelas_base USING (tabela) WHERE contype='f')
 AND (SELECT count(*)=CASE WHEN :'escopo'='integracao' THEN 6 ELSE 4 END
      FROM b2b_restricoes_reais JOIN b2b_tabelas_base USING (tabela) WHERE contype='c')
 AND (SELECT count(*)=(SELECT count(*) FROM b2b_indices_esperados)
      FROM b2b_indices_reais JOIN b2b_tabelas_base USING (tabela))
 AND (SELECT count(*)=CASE WHEN :'escopo'='integracao' THEN 39 ELSE 37 END
      FROM pg_indexes i JOIN b2b_tabelas_base b ON b.tabela=i.tablename
      WHERE i.schemaname='public'),
 'Contagens das tabelas-base divergentes do contrato');

-- A migration 026 também protege o comportamento do catálogo integrado.
\if :escopo_integracao
BEGIN;
INSERT INTO public.produto (categoria_id, nome, sku)
VALUES ('30000000-0000-4000-8000-000000000001', 'Produto SKU CI', 'sku-ci-001');
DO $$
BEGIN
    PERFORM pg_temp.b2b_espera_erro(
        'INSERT INTO public.produto (categoria_id, nome, sku) VALUES (''30000000-0000-4000-8000-000000000001'', ''Outro produto SKU CI'', ''SKU-CI-001'')',
        '23505');
    PERFORM pg_temp.b2b_espera_erro(
        'INSERT INTO public.produto (categoria_id, nome, sku) VALUES (''30000000-0000-4000-8000-000000000001'', '' produto   DE demonstração '', ''sku-ci-002'')',
        '23505');
    PERFORM pg_temp.b2b_espera_erro(
        'INSERT INTO public.produto (categoria_id, nome, sku) VALUES (''30000000-0000-4000-8000-000000000001'', ''Produto SKU vazio'', '''')',
        '23514');
    PERFORM pg_temp.b2b_espera_erro(
        'INSERT INTO public.produto (categoria_id, nome) VALUES (''30000000-0000-4000-8000-000000000001'', ''   '')',
        '23514');
END
$$;
ROLLBACK;
\endif

-- CA-014: inclusão real com id omitido em TODAS as 13 tabelas.
-- NULL explícito em todos os opcionais, exceto nos obrigatórios com DEFAULT.
-- Dados e UUIDs do teste são temporários e desfeitos pelo ROLLBACK.
CREATE TEMP TABLE b2b_ids(tabela text PRIMARY KEY,id uuid NOT NULL);
BEGIN;
DO $$
DECLARE v uuid; pe uuid; e uuid; ep uuid; en uuid; ca uuid; pr uuid;
 ne uuid; fo uuid; de uuid; pd uuid; tr uuid; sf uuid; cf uuid;
BEGIN
 INSERT INTO public.perfil(nome,descricao) VALUES('TESTE_UUID',NULL) RETURNING id INTO pe;
 INSERT INTO public.empresa(razao_social,cnpj,email,senha_hash,nome_fantasia,telefone)
 VALUES('Empresa UUID','00000000000014','uuid@b2b.test','FICTICIO_NAO_UTILIZAVEL_PARA_LOGIN',NULL,NULL) RETURNING id INTO e;
 INSERT INTO public.empresa_perfil(empresa_id,perfil_id) VALUES(e,pe) RETURNING id INTO ep;
 INSERT INTO public.endereco(empresa_id,tipo,logradouro,numero,bairro,cidade,estado,cep,latitude,longitude)
 VALUES(e,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL) RETURNING id INTO en;
 INSERT INTO public.categoria_produto(nome,descricao) VALUES('Categoria UUID',NULL) RETURNING id INTO ca;
 INSERT INTO public.produto(categoria_id,nome,descricao,unidade_medida,tipo_transporte_necessario)
 VALUES(ca,'Produto UUID',NULL,NULL,NULL) RETURNING id INTO pr;
 INSERT INTO public.processo_negociacao(produto_id,modo,data_fim,valor_reserva)
 VALUES(pr,NULL,NULL,NULL) RETURNING id INTO ne;
 INSERT INTO public.fornecimento(negociacao_id,fornecedor_id,produto_id,preco_unitario,quantidade_disponivel)
 VALUES(ne,e,pr,0,0) RETURNING id INTO fo;
 INSERT INTO public.demanda(comprador_id,produto_id,quantidade_desejada)
 VALUES(e,pr,1) RETURNING id INTO de;
 INSERT INTO public.pedido(negociacao_id,comprador_id,fornecedor_id,produto_id,quantidade,valor_unitario,valor_total,valor_comissao,endereco_destino_id,status)
 VALUES(ne,e,e,pr,1,0,0,NULL,NULL,NULL) RETURNING id INTO pd;
 INSERT INTO public.transportadora(empresa_id,modal_transporte,raio_atendimento,cnh_antt,avaliacao_media)
 VALUES(e,NULL,NULL,NULL,NULL) RETURNING id INTO tr;
 INSERT INTO public.solicitacao_frete(pedido_id,origem_id,destino_id,status,data_limite,observacoes)
 VALUES(pd,en,en,NULL,NULL,NULL) RETURNING id INTO sf;
 INSERT INTO public.cotacao_frete(solicitacao_frete_id,transportadora_id,valor_frete,prazo_entrega_dias,status,observacoes)
 VALUES(sf,tr,0,NULL,NULL,NULL) RETURNING id INTO cf;
 INSERT INTO b2b_ids VALUES ('perfil',pe),('empresa',e),('empresa_perfil',ep),('endereco',en),
 ('categoria_produto',ca),('produto',pr),('processo_negociacao',ne),('fornecimento',fo),
 ('demanda',de),('pedido',pd),('transportadora',tr),('solicitacao_frete',sf),('cotacao_frete',cf);
 PERFORM pg_temp.b2b_assert_true((SELECT count(*)=13 AND count(DISTINCT id)=13 FROM b2b_ids), 'Falha na geração real de UUIDs');
 PERFORM pg_temp.b2b_assert_true((SELECT status='ABERTO' AND modo IS NULL AND data_fim IS NULL AND valor_reserva IS NULL FROM public.processo_negociacao WHERE id=ne), 'Padrões/NULL negociação');
 PERFORM pg_temp.b2b_assert_true((SELECT tipo_demanda IS NULL AND preco_maximo IS NULL AND frequencia IS NULL AND data_limite IS NULL
 AND fornecedor_id IS NULL AND preco_final IS NULL AND valor_total IS NULL AND frete_selecionado_id IS NULL AND valor_frete IS NULL
 AND status_frete IS NULL AND solicitacao_frete_id IS NULL AND fornecimento_id IS NULL AND status IS NULL
 FROM public.demanda WHERE id=de), 'Campos opcionais da demanda');
 PERFORM pg_temp.b2b_assert_true(
 (SELECT ativo FROM public.perfil WHERE id=pe) AND (SELECT ativo FROM public.empresa_perfil WHERE id=ep)
 AND NOT (SELECT principal FROM public.endereco WHERE id=en) AND (SELECT ativa FROM public.categoria_produto WHERE id=ca)
 AND (SELECT ativo FROM public.produto WHERE id=pr) AND (SELECT ativo FROM public.fornecimento WHERE id=fo)
 AND (SELECT ativa FROM public.transportadora WHERE id=tr), 'Padrões booleanos divergentes');
END $$;
SELECT tabela,id FROM b2b_ids ORDER BY tabela;
ROLLBACK;
SELECT pg_temp.b2b_assert('CA-014',true,'13 inclusões válidas com UUID automático e campos opcionais nulos','Incluído e consultado um registro em cada tabela; transação de sondagem desfeita');


-- CA-015: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-015',true,'Rejeitar com SQLSTATE 23505',pg_temp.b2b_espera_erro('INSERT INTO public.perfil(nome) VALUES(''COMPRADOR'')','23505'));

-- CA-016: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-016',true,'Rejeitar com SQLSTATE 23505',pg_temp.b2b_espera_erro('INSERT INTO public.empresa(razao_social,cnpj,email,senha_hash) VALUES(''Duplicada'',''00000000000916'',''compradora@b2b.test'',''FICTICIO_NAO_UTILIZAVEL_PARA_LOGIN'')','23505'));

-- CA-017: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-017',true,'Rejeitar com SQLSTATE 23505',pg_temp.b2b_espera_erro('INSERT INTO public.empresa(razao_social,cnpj,email,senha_hash) VALUES(''Duplicada'',''00000000000001'',''duplicada@b2b.test'',''FICTICIO_NAO_UTILIZAVEL_PARA_LOGIN'')','23505'));

-- CA-018: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-018',true,'Rejeitar com SQLSTATE 23505',pg_temp.b2b_espera_erro('INSERT INTO public.empresa_perfil(empresa_id,perfil_id,ativo) SELECT ''10000000-0000-4000-8000-000000000001'',id,FALSE FROM public.perfil WHERE nome=''COMPRADOR''','23505'));

-- CA-019: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-019',true,'Rejeitar com SQLSTATE 23505',pg_temp.b2b_espera_erro('INSERT INTO public.transportadora(empresa_id) VALUES(''10000000-0000-4000-8000-000000000003'')','23505'));

-- CA-020: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-020',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('INSERT INTO public.empresa_perfil(empresa_id,perfil_id) VALUES(''10000000-0000-4000-8000-000000000001'',''ffffffff-ffff-4fff-8fff-ffffffffffff'')','23503'));

-- CA-021: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-021',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('INSERT INTO public.demanda(comprador_id,produto_id,quantidade_desejada) VALUES(''ffffffff-ffff-4fff-8fff-ffffffffffff'',''40000000-0000-4000-8000-000000000001'',1)','23503'));

-- CA-022: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-022',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('INSERT INTO public.produto(categoria_id,nome) VALUES(''ffffffff-ffff-4fff-8fff-ffffffffffff'',''Categoria inexistente'')','23503'));

-- CA-023: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-023',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('UPDATE public.fornecimento SET produto_id=''ffffffff-ffff-4fff-8fff-ffffffffffff'' WHERE id=''60000000-0000-4000-8000-000000000001''','23503'));

-- CA-024: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-024',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('UPDATE public.pedido SET comprador_id=''ffffffff-ffff-4fff-8fff-ffffffffffff'' WHERE id=''80000000-0000-4000-8000-000000000001''','23503'));

-- CA-025: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-025',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('UPDATE public.solicitacao_frete SET pedido_id=''ffffffff-ffff-4fff-8fff-ffffffffffff'' WHERE id=''a0000000-0000-4000-8000-000000000001''','23503'));

-- CA-026: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-026',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('UPDATE public.cotacao_frete SET transportadora_id=''ffffffff-ffff-4fff-8fff-ffffffffffff'' WHERE id=''b0000000-0000-4000-8000-000000000001''','23503'));

-- CA-027: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-027',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('UPDATE public.demanda SET frete_selecionado_id=''ffffffff-ffff-4fff-8fff-ffffffffffff'' WHERE id=''70000000-0000-4000-8000-000000000001''','23503'));

-- CA-028: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-028',true,'Rejeitar com SQLSTATE 23503',pg_temp.b2b_espera_erro('DELETE FROM public.empresa WHERE id=''10000000-0000-4000-8000-000000000001''','23503'));

-- CA-029: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-029',true,'Rejeitar com SQLSTATE 23502',pg_temp.b2b_espera_erro('UPDATE public.empresa SET razao_social=NULL WHERE id=''10000000-0000-4000-8000-000000000001''','23502'));

-- CA-030: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-030',true,'Rejeitar com SQLSTATE 23502',pg_temp.b2b_espera_erro('UPDATE public.pedido SET valor_unitario=NULL WHERE id=''80000000-0000-4000-8000-000000000001''','23502'));

-- CA-032: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-032',true,'Rejeitar com SQLSTATE 23514',pg_temp.b2b_espera_erro('UPDATE public.fornecimento SET preco_unitario=-0.0001 WHERE id=''60000000-0000-4000-8000-000000000001''','23514'));

-- CA-033: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-033',true,'Rejeitar com SQLSTATE 23514',pg_temp.b2b_espera_erro('UPDATE public.fornecimento SET quantidade_disponivel=-1 WHERE id=''60000000-0000-4000-8000-000000000001''','23514'));

-- CA-034: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-034',true,'Rejeitar com SQLSTATE 23514',pg_temp.b2b_espera_erro('UPDATE public.demanda SET quantidade_desejada=0 WHERE id=''70000000-0000-4000-8000-000000000001''','23514'));

-- CA-035: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-035',true,'Rejeitar com SQLSTATE 23514',pg_temp.b2b_espera_erro('UPDATE public.demanda SET quantidade_desejada=-1 WHERE id=''70000000-0000-4000-8000-000000000001''','23514'));

-- CA-036: preparação = massa 03; operação = comando abaixo; observa SQLSTATE real.
SELECT pg_temp.b2b_assert('CA-036',true,'Rejeitar com SQLSTATE 23514',pg_temp.b2b_espera_erro('UPDATE public.pedido SET quantidade=0 WHERE id=''80000000-0000-4000-8000-000000000001''','23514'));

-- CA-031: operação válida, consulta do estado intermediário e restauração.
BEGIN;
UPDATE public.fornecimento SET preco_unitario=0,quantidade_disponivel=0 WHERE id='60000000-0000-4000-8000-000000000001';
SELECT pg_temp.b2b_assert_true((SELECT preco_unitario=0 AND quantidade_disponivel=0 FROM public.fornecimento WHERE id='60000000-0000-4000-8000-000000000001'),'Zero válido foi recusado');
ROLLBACK;
SELECT pg_temp.b2b_assert('CA-031',true,'Preço e saldo zero aceitos','UPDATE válido e SELECT retornou 0 e 0 antes de ROLLBACK');
SELECT pg_temp.b2b_assert('CA-037',preco_unitario=10.1234 AND scale(preco_unitario)=4,'Preço decimal 10.1234 com escala 4',preco_unitario::text) FROM public.fornecimento WHERE id='60000000-0000-4000-8000-000000000001';
BEGIN;
UPDATE public.pedido SET valor_unitario=12.3456,valor_total=7.8901 WHERE id='80000000-0000-4000-8000-000000000001';
SELECT pg_temp.b2b_assert_true((SELECT valor_unitario=12.3456 AND valor_total=7.8901 AND scale(valor_unitario)=4 AND scale(valor_total)=4 FROM public.pedido WHERE id='80000000-0000-4000-8000-000000000001'),'Valores foram recalculados ou perderam precisão');
ROLLBACK;
SELECT pg_temp.b2b_assert('CA-038',true,'Preservar 12.3456 e 7.8901 sem recálculo','Valores exatos conferidos na linha; cenário desfeito');
BEGIN;
UPDATE public.empresa SET data_cadastro='2026-10-18 18:00:00-03' WHERE id='10000000-0000-4000-8000-000000000001';
SELECT pg_temp.b2b_assert_true((SELECT data_cadastro=TIMESTAMPTZ '2026-10-18 21:00:00+00' FROM public.empresa WHERE id='10000000-0000-4000-8000-000000000001'),'Instante com fuso divergente');
ROLLBACK;
SELECT pg_temp.b2b_assert('CA-039',true,'18:00 -03 = 21:00 UTC','Instante inserido e consultado; equivalência confirmada em UTC');
BEGIN;
INSERT INTO public.empresa(razao_social,cnpj,email,senha_hash) VALUES('Padrões','00000000000040','padroes@b2b.test','FICTICIO_NAO_UTILIZAVEL_PARA_LOGIN');
SELECT pg_temp.b2b_assert_true((SELECT status='ATIVA' AND data_cadastro=now() AND nome_fantasia IS NULL AND telefone IS NULL FROM public.empresa WHERE email='padroes@b2b.test'),'Status/data/NULL padrão divergentes');
ROLLBACK;
SELECT pg_temp.b2b_assert('CA-040',true,'ATIVA e NOW() com campos opcionais NULL','INSERT sem status/data seguido de SELECT na mesma transação');
SELECT pg_temp.b2b_assert('CA-041',true,'TRUE em ativo/ativa; FALSE em endereco.principal','Todos os booleanos conferidos nos registros novos da sondagem CA-014');
-- CA-042: a consulta de confirmação acontece DEPOIS de COMMIT.
BEGIN;
INSERT INTO public.perfil(nome,descricao) VALUES('TESTE_COMMIT','Registro confirmado por CA-042');
COMMIT;
SELECT pg_temp.b2b_assert('CA-042',count(*)=1,'Inclusão válida persiste após COMMIT','Registros encontrados após COMMIT: '||count(*)) FROM public.perfil WHERE nome='TESTE_COMMIT';
-- CA-043: preserva os valores anteriores em tabela temporária fora da transação.
CREATE TEMP TABLE b2b_antes AS SELECT e.telefone,f.quantidade_disponivel
FROM public.empresa e CROSS JOIN public.fornecimento f WHERE e.id='10000000-0000-4000-8000-000000000001' AND f.id='60000000-0000-4000-8000-000000000001';
BEGIN;
UPDATE public.empresa SET telefone='TELEFONE_TESTE' WHERE id='10000000-0000-4000-8000-000000000001';
UPDATE public.fornecimento SET quantidade_disponivel=23 WHERE id='60000000-0000-4000-8000-000000000001';
SELECT pg_temp.b2b_assert_true((SELECT telefone='TELEFONE_TESTE' FROM public.empresa WHERE id='10000000-0000-4000-8000-000000000001') AND (SELECT quantidade_disponivel=23 FROM public.fornecimento WHERE id='60000000-0000-4000-8000-000000000001'),'Alterações intermediárias não observadas');
ROLLBACK;
SELECT pg_temp.b2b_assert('CA-043',e.telefone IS NOT DISTINCT FROM a.telefone AND f.quantidade_disponivel=a.quantidade_disponivel,
 'Telefone e saldo voltam aos valores anteriores', 'telefone='||coalesce(e.telefone,'NULL')||'; saldo='||f.quantidade_disponivel)
FROM public.empresa e CROSS JOIN public.fornecimento f CROSS JOIN b2b_antes a WHERE e.id='10000000-0000-4000-8000-000000000001' AND f.id='60000000-0000-4000-8000-000000000001';
-- CA-044: SAVEPOINT real. Apenas a instrução de erro esperado suspende ON_ERROR_STOP.
BEGIN;
UPDATE public.empresa SET telefone='62911110044' WHERE id='10000000-0000-4000-8000-000000000001';
SAVEPOINT ponto_correcao;
\set ON_ERROR_STOP off
INSERT INTO public.perfil(nome) VALUES('COMPRADOR');
\set estado_observado :SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK TO SAVEPOINT ponto_correcao;
SELECT pg_temp.b2b_assert_true(:'estado_observado'='23505','SAVEPOINT: SQLSTATE inesperado ou operação inválida aceita');
INSERT INTO public.perfil(nome,descricao) VALUES('TESTE_SAVEPOINT','Correção após unicidade');
COMMIT;
SELECT pg_temp.b2b_assert('CA-044',(SELECT telefone='62911110044' FROM public.empresa WHERE id='10000000-0000-4000-8000-000000000001') AND (SELECT count(*)=1 FROM public.perfil WHERE nome='TESTE_SAVEPOINT'),
 '23505, ROLLBACK TO SAVEPOINT, correção e COMMIT; preservar alteração anterior','SQLSTATE='||:'estado_observado'||'; telefone e perfil corrigido consultados após COMMIT');


CREATE TEMP VIEW b2b_q001 AS
SELECT e.id AS empresa_id, e.razao_social, p.nome AS perfil
FROM public.empresa e
JOIN public.empresa_perfil ep ON ep.empresa_id=e.id
JOIN public.perfil p ON p.id=ep.perfil_id
WHERE ep.ativo=TRUE
ORDER BY e.razao_social, p.nome;

SELECT pg_temp.b2b_assert('CA-046',(SELECT count(*)=2 AND array_agg(perfil::text ORDER BY perfil)=ARRAY['COMPRADOR','FORNECEDOR'] FROM b2b_q001 WHERE empresa_id='10000000-0000-4000-8000-000000000001'),'Compradora com 2 perfis ativos','Resultado da consulta Q-001 comparado aos dados conhecidos');

CREATE TEMP VIEW b2b_q002 AS
SELECT pe.id AS pedido_id, c.razao_social AS comprador,
       f.razao_social AS fornecedor, pr.nome AS produto,
       pe.quantidade, pe.valor_unitario, pe.valor_total
FROM public.pedido pe
JOIN public.empresa c ON c.id=pe.comprador_id
JOIN public.empresa f ON f.id=pe.fornecedor_id
JOIN public.produto pr ON pr.id=pe.produto_id
ORDER BY pe.id;

SELECT pg_temp.b2b_assert('CA-047',(SELECT count(*)=1 AND bool_and(comprador='Compradora Exemplo B2B' AND fornecedor='Fornecedora Exemplo B2B' AND produto='Produto de demonstração' AND quantidade=5 AND valor_unitario=10.1234 AND valor_total=50.6170) FROM b2b_q002 WHERE pedido_id='80000000-0000-4000-8000-000000000001'),'Pedido com comprador, fornecedor, produto e valores corretos','Resultado da consulta Q-002 comparado aos dados conhecidos');

CREATE TEMP TABLE b2b_q003(ordem bigint GENERATED ALWAYS AS IDENTITY,solicitacao_id uuid,cotacao_id uuid,transportadora text,valor_frete numeric(18,4),prazo_entrega_dias integer);
INSERT INTO b2b_q003(solicitacao_id,cotacao_id,transportadora,valor_frete,prazo_entrega_dias)
SELECT s.id AS solicitacao_id, c.id AS cotacao_id,
       e.razao_social AS transportadora, c.valor_frete, c.prazo_entrega_dias
FROM public.solicitacao_frete s
JOIN public.cotacao_frete c ON c.solicitacao_frete_id=s.id
JOIN public.transportadora t ON t.id=c.transportadora_id
JOIN public.empresa e ON e.id=t.empresa_id
ORDER BY s.id, c.valor_frete, c.id;

SELECT pg_temp.b2b_assert('CA-048',(SELECT array_agg(valor_frete ORDER BY ordem)=ARRAY[8.0000,9.0000]::numeric[] AND count(*)=2 FROM b2b_q003 WHERE solicitacao_id='a0000000-0000-4000-8000-000000000001'),'Mesma solicitação com 8.0000 antes de 9.0000','Resultado da consulta Q-003 comparado aos dados conhecidos');

-- Complemento Q-001: associação inativa deve desaparecer do resultado.
BEGIN;
UPDATE public.empresa_perfil SET ativo=FALSE WHERE empresa_id='10000000-0000-4000-8000-000000000001'
 AND perfil_id=(SELECT id FROM public.perfil WHERE nome='FORNECEDOR');
SELECT pg_temp.b2b_assert_true((SELECT count(*)=1 FROM b2b_q001 WHERE empresa_id='10000000-0000-4000-8000-000000000001'),'Q-001 incluiu associação inativa');
ROLLBACK;
-- CA-045 exige reinício real do servidor: 06_executar_testes.py, não uma simulação SQL.
-- CA-049 é registrado pelo executor nativo a partir da instalação e da versão efetiva.
-- CA-050 permanece não atendido: este contrato implementa um único banco.
SELECT criterio,atendido,esperado,observado FROM b2b_resultados ORDER BY criterio;
\copy (SELECT criterio,atendido,esperado,observado FROM b2b_resultados ORDER BY criterio) TO 'resultados_sql.csv' WITH (FORMAT csv, HEADER true, ENCODING 'UTF8')
SELECT pg_temp.b2b_assert_true((SELECT count(*)=47 AND bool_and(atendido) FROM b2b_resultados),'Um ou mais critérios SQL falharam; consulte resultados_sql.csv');
