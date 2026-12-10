-- Testes da trilha de auditoria (migration 022). Banco descartável, depois do 03.
-- Tudo roda numa transação desfeita no fim: a base não muda.
\set ON_ERROR_STOP on
BEGIN;
SET LOCAL search_path = pg_catalog, pg_temp;

DO $teste$
DECLARE
    v_motorista uuid;
    v_reg record;
    v_qtd bigint;
    v_antes bigint;
    v_sqlstate text;
BEGIN
    -- 1. As 13 tabelas base continuam sem trigger de usuário (DR-BD-002 e 05).
    IF EXISTS (
        SELECT FROM auditoria.cobertura AS c
        JOIN pg_trigger AS g ON g.tgrelid = format('%I.%I', c.schema_nome, c.tabela_nome)::regclass
        WHERE c.classe = 'BASE' AND NOT g.tgisinternal) THEN
        RAISE EXCEPTION 'Há trigger em tabela base do DR-BD-002.';
    END IF;

    -- 2. Toda tabela monitorada tem o trigger ativo.
    IF EXISTS (SELECT FROM auditoria.cobertura WHERE situacao = 'TRIGGER AUSENTE OU DESABILITADO') THEN
        RAISE EXCEPTION 'Tabela monitorada sem trigger: %',
            (SELECT string_agg(schema_nome || '.' || tabela_nome, ', ')
             FROM auditoria.cobertura WHERE situacao = 'TRIGGER AUSENTE OU DESABILITADO');
    END IF;

    -- 3. Nenhum serviço lê ou grava a trilha, nem executa as funções de administração.
    IF EXISTS (
        SELECT FROM pg_roles AS r
        WHERE r.rolname LIKE 'svc\_%'
          AND (has_schema_privilege(r.oid, 'auditoria', 'USAGE')
               OR has_table_privilege(r.oid, 'auditoria.registro', 'SELECT, INSERT, UPDATE, DELETE')
               OR has_function_privilege(r.oid, 'auditoria.registrar()', 'EXECUTE')
               OR has_function_privilege(r.oid, 'auditoria.ativar(regclass, text)', 'EXECUTE'))) THEN
        RAISE EXCEPTION 'Um papel de serviço tem acesso à trilha de auditoria.';
    END IF;
    IF NOT has_table_privilege('auditoria_leitor', 'auditoria.registro', 'SELECT')
        OR has_table_privilege('auditoria_leitor', 'auditoria.registro', 'INSERT, UPDATE, DELETE') THEN
        RAISE EXCEPTION 'auditoria_leitor deveria só ler a trilha.';
    END IF;

    -- 4. Função SECURITY DEFINER com search_path fixo (slide 20).
    IF NOT EXISTS (SELECT FROM pg_proc WHERE oid = 'auditoria.registrar()'::regprocedure
                   AND prosecdef AND proconfig @> ARRAY['search_path=pg_catalog, pg_temp']) THEN
        RAISE EXCEPTION 'auditoria.registrar() deveria ser SECURITY DEFINER com search_path fixo.';
    END IF;

    -- 5. INSERT feito por um serviço é registrado com o login dele e dado pessoal oculto.
    SELECT max(id) INTO v_antes FROM auditoria.registro;
    v_antes := coalesce(v_antes, 0);
    SET LOCAL ROLE svc_transportadoras;
    INSERT INTO transportadoras.motorista (transportadora_id, nome, telefone, cnh_numero, cnh_categoria, cnh_validade)
    VALUES ('90000000-0000-4000-8000-000000000001', 'Motorista Auditoria', '62999990000', '12345678900', 'E', '2030-01-01')
    RETURNING id INTO v_motorista;
    UPDATE transportadoras.motorista SET nome = 'Motorista Auditoria 2' WHERE id = v_motorista;
    UPDATE transportadoras.motorista SET nome = 'Motorista Auditoria 2' WHERE id = v_motorista;  -- sem mudança
    DELETE FROM transportadoras.motorista WHERE id = v_motorista;
    RESET ROLE;

    SELECT * INTO v_reg FROM auditoria.registro
    WHERE id > v_antes AND tabela_nome = 'motorista' AND operacao = 'INSERT';
    IF v_reg IS NULL THEN RAISE EXCEPTION 'INSERT em motorista não foi registrado.'; END IF;
    IF v_reg.usuario_sessao <> session_user THEN
        RAISE EXCEPTION 'usuario_sessao deveria ser o login da conexão (%), veio %.', session_user, v_reg.usuario_sessao;
    END IF;
    IF v_reg.chave <> jsonb_build_object('id', v_motorista) THEN
        RAISE EXCEPTION 'Chave do registro incorreta: %', v_reg.chave;
    END IF;
    IF v_reg.dados_depois ->> 'cnh_numero' <> '[OCULTO]' OR v_reg.dados_depois ->> 'telefone' <> '[OCULTO]'
       OR v_reg.dados_depois ->> 'nome' <> 'Motorista Auditoria' THEN
        RAISE EXCEPTION 'Mascaramento incorreto: %', v_reg.dados_depois;
    END IF;

    SELECT count(*) INTO v_qtd FROM auditoria.registro
    WHERE id > v_antes AND tabela_nome = 'motorista' AND operacao = 'UPDATE';
    IF v_qtd <> 1 THEN RAISE EXCEPTION 'Esperado 1 UPDATE registrado (o repetido não muda nada), veio %.', v_qtd; END IF;
    SELECT * INTO v_reg FROM auditoria.registro
    WHERE id > v_antes AND tabela_nome = 'motorista' AND operacao = 'UPDATE';
    IF v_reg.colunas_alteradas <> ARRAY['nome'] OR v_reg.dados_antes ->> 'nome' <> 'Motorista Auditoria' THEN
        RAISE EXCEPTION 'UPDATE registrado com colunas ou estado anterior errados: % / %',
            v_reg.colunas_alteradas, v_reg.dados_antes ->> 'nome';
    END IF;
    IF NOT EXISTS (SELECT FROM auditoria.registro WHERE id > v_antes AND tabela_nome = 'motorista'
                   AND operacao = 'DELETE' AND dados_antes ->> 'nome' = 'Motorista Auditoria 2') THEN
        RAISE EXCEPTION 'DELETE em motorista não foi registrado com o estado anterior.';
    END IF;

    -- 6. Tabela de histórico: INSERT normal não vai para a trilha; UPDATE vai.
    SELECT max(id) INTO v_antes FROM auditoria.registro;
    INSERT INTO pedidos.pedido_historico (pedido_id, versao, status, reserva_situacao, origem, correlation_id, ocorrido_em)
    VALUES ('80000000-0000-4000-8000-000000000001', 99, 'CRIADO', 'PENDENTE', 'ci', 'ci-auditoria', now());
    UPDATE pedidos.pedido_historico SET status = 'ADULTERADO'
    WHERE pedido_id = '80000000-0000-4000-8000-000000000001' AND versao = 99;
    IF EXISTS (SELECT FROM auditoria.registro WHERE id > v_antes AND tabela_nome = 'pedido_historico' AND operacao = 'INSERT')
       OR NOT EXISTS (SELECT FROM auditoria.registro WHERE id > v_antes AND tabela_nome = 'pedido_historico'
                      AND operacao = 'UPDATE' AND dados_depois ->> 'status' = 'ADULTERADO') THEN
        RAISE EXCEPTION 'Modo ALTERACOES de pedidos.pedido_historico incorreto.';
    END IF;

    -- 7. A trilha não pode ser alterada nem apagada, nem pelo dono.
    BEGIN
        UPDATE auditoria.registro SET operacao = 'DELETE' WHERE id = (SELECT max(id) FROM auditoria.registro);
        RAISE EXCEPTION 'UPDATE na trilha foi aceito.' USING ERRCODE = 'P0099';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        DELETE FROM auditoria.registro;
        RAISE EXCEPTION 'DELETE na trilha foi aceito.' USING ERRCODE = 'P0099';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        TRUNCATE auditoria.registro;
        RAISE EXCEPTION 'TRUNCATE na trilha foi aceito.' USING ERRCODE = 'P0099';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;

    -- 8. Um serviço não consegue ler a trilha.
    BEGIN
        SET LOCAL ROLE svc_transportadoras;
        PERFORM 1 FROM auditoria.registro LIMIT 1;
        RAISE EXCEPTION 'svc_transportadoras leu a trilha.' USING ERRCODE = 'P0099';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    RESET ROLE;

    -- 9. Ativar tabela base sem modo explícito é recusado.
    BEGIN
        PERFORM auditoria.ativar('public.pedido');
        RAISE EXCEPTION 'auditoria.ativar aceitou tabela base sem modo explícito.' USING ERRCODE = 'P0099';
    EXCEPTION WHEN raise_exception THEN
        GET STACKED DIAGNOSTICS v_sqlstate = RETURNED_SQLSTATE;
    END;

    -- 10. TRUNCATE de tabela monitorada é registrado.
    SELECT max(id) INTO v_antes FROM auditoria.registro;
    TRUNCATE demanda.ocorrencia;
    IF NOT EXISTS (SELECT FROM auditoria.registro WHERE id > v_antes AND schema_nome = 'demanda'
                   AND tabela_nome = 'ocorrencia' AND operacao = 'TRUNCATE') THEN
        RAISE EXCEPTION 'TRUNCATE de demanda.ocorrencia não foi registrado.';
    END IF;

    -- 11. Tabela nova aparece como SEM_AUDITORIA e entra com auditoria.ativar().
    CREATE TABLE demanda.ci_tabela_nova (id int PRIMARY KEY, valor text);
    IF NOT EXISTS (SELECT FROM auditoria.cobertura WHERE tabela_nome = 'ci_tabela_nova' AND situacao = 'SEM_AUDITORIA') THEN
        RAISE EXCEPTION 'Tabela nova não apareceu como SEM_AUDITORIA.';
    END IF;
    PERFORM auditoria.ativar('demanda.ci_tabela_nova');
    INSERT INTO demanda.ci_tabela_nova VALUES (1, 'x');
    IF NOT EXISTS (SELECT FROM auditoria.registro WHERE tabela_nome = 'ci_tabela_nova' AND chave = '{"id": 1}') THEN
        RAISE EXCEPTION 'Tabela ativada depois não registrou o INSERT.';
    END IF;
END
$teste$;

\echo 'Trilha de auditoria validada: registro por serviço, mascaramento, modo histórico, bloqueio, privilégios e cobertura.'
-- #35: contrato de DDL do dono e de escrita do serviço, em uma tabela
-- criada e descartada nesta transação. Exige a proteção já instalada.
DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_event_trigger
                   WHERE evtname = 'proteger_gatilhos_auditoria' AND evtenabled = 'A') THEN
        RAISE EXCEPTION 'A proteção de DDL da migration 023 precisa estar ativa.';
    END IF;
END
$$;
SET LOCAL SESSION AUTHORIZATION portal_ddl;
CREATE TABLE transportadoras.ci_integridade_trilha (id integer PRIMARY KEY, valor text);
GRANT SELECT, INSERT, UPDATE ON transportadoras.ci_integridade_trilha TO svc_transportadoras;
RESET SESSION AUTHORIZATION;
SELECT auditoria.ativar('transportadoras.ci_integridade_trilha');

SET LOCAL SESSION AUTHORIZATION portal_ddl;
ALTER TABLE transportadoras.ci_integridade_trilha ADD COLUMN observacao text;
DO $dono$
BEGIN
    BEGIN
        ALTER TABLE transportadoras.ci_integridade_trilha DISABLE TRIGGER USER;
        RAISE EXCEPTION 'A proteção deveria ter recusado desligar a auditoria.';
    EXCEPTION WHEN insufficient_privilege THEN
        IF SQLERRM NOT LIKE 'DDL recusado:%ci_integridade_trilha%' THEN RAISE; END IF;
    END;
    BEGIN
        DROP TRIGGER zz_auditoria ON transportadoras.ci_integridade_trilha;
        RAISE EXCEPTION 'A proteção deveria ter preservado o gatilho de linha.';
    EXCEPTION WHEN insufficient_privilege THEN
        IF SQLERRM NOT LIKE 'DDL recusado:%ci_integridade_trilha%' THEN RAISE; END IF;
    END;
    BEGIN
        DROP TRIGGER zz_auditoria_truncate ON transportadoras.ci_integridade_trilha;
        RAISE EXCEPTION 'A proteção deveria ter preservado o gatilho de TRUNCATE.';
    EXCEPTION WHEN insufficient_privilege THEN
        IF SQLERRM NOT LIKE 'DDL recusado:%ci_integridade_trilha%' THEN RAISE; END IF;
    END;
END
$dono$;
RESET SESSION AUTHORIZATION;
SET LOCAL SESSION AUTHORIZATION svc_transportadoras;
INSERT INTO transportadoras.ci_integridade_trilha (id, valor) VALUES (1, 'inicial');
UPDATE transportadoras.ci_integridade_trilha SET valor = 'final' WHERE id = 1;
RESET SESSION AUTHORIZATION;

DO $registro$
BEGIN
    IF (SELECT count(*) FROM auditoria.registro
        WHERE schema_nome = 'transportadoras' AND tabela_nome = 'ci_integridade_trilha'
          AND usuario_sessao = 'svc_transportadoras' AND operacao = 'UPDATE'
          AND dados_antes->>'valor' = 'inicial' AND dados_depois->>'valor' = 'final') <> 1 THEN
        RAISE EXCEPTION 'O UPDATE do login do serviço deveria gerar exatamente um registro.';
    END IF;
END
$registro$;
-- A manutenção autorizada precisa continuar funcionando inclusive na repetição.
SELECT auditoria.ativar('transportadoras.ci_integridade_trilha', 'ALTERACOES');
SELECT auditoria.desativar('transportadoras.ci_integridade_trilha');
DROP TABLE transportadoras.ci_integridade_trilha;
\echo 'Proteção DDL validada com o dono da tabela e o login de serviço.'
ROLLBACK;
