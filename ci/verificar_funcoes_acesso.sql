-- Valida a migration 025: catálogo de funções de acesso e atribuição por tipo de usuário.
-- Roda em banco descartável depois das migrations. Tudo é desfeito no fim.
\set ON_ERROR_STOP on
BEGIN;

CREATE FUNCTION pg_temp.espera_erro(p_comando text, p_sqlstate text, p_caso text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    EXECUTE p_comando;
    RAISE EXCEPTION 'Caso "%" foi aceito; esperado SQLSTATE %.', p_caso, p_sqlstate USING ERRCODE = 'P0099';
EXCEPTION
    WHEN SQLSTATE 'P0099' THEN RAISE;
    WHEN OTHERS THEN
        IF SQLSTATE <> p_sqlstate THEN
            RAISE EXCEPTION 'Caso "%": esperado SQLSTATE %, veio % (%).', p_caso, p_sqlstate, SQLSTATE, SQLERRM;
        END IF;
END
$$;

DO $$
DECLARE
    v_qtd int;
BEGIN
    -- 1. Catálogo carregado e coerente com os papéis existentes.
    SELECT count(*) INTO v_qtd FROM usuarios.funcao_sistema;
    IF v_qtd < 20 THEN
        RAISE EXCEPTION 'Catálogo incompleto: % funções (mínimo 20).', v_qtd;
    END IF;

    IF EXISTS (SELECT 1 FROM usuarios.funcao_sistema WHERE dominio || ':' || acao <> codigo) THEN
        RAISE EXCEPTION 'Domínio e ação não correspondem ao código.';
    END IF;

    IF EXISTS (SELECT 1
                 FROM usuarios.role r
                CROSS JOIN LATERAL unnest(r.permissions) AS p(codigo)
                WHERE NOT EXISTS (SELECT 1 FROM usuarios.tipo_usuario_funcao t
                                   WHERE t.tipo_usuario = r.scope AND t.funcao_codigo = p.codigo)) THEN
        RAISE EXCEPTION 'Há papel com função fora do catálogo do seu tipo.';
    END IF;

    -- 2. Fidelidade ao projeto: nenhum papel foi alterado pela 025.
    IF NOT EXISTS (SELECT 1 FROM usuarios.role WHERE name = 'BUYER_OPERATOR'
                      AND permissions = '{demanda:criar,demanda:listar,leilao:participar,pedido:visualizar}'::text[])
       OR NOT EXISTS (SELECT 1 FROM usuarios.role WHERE name = 'SUPPLIER_SALES'
                      AND permissions = '{estoque:atualizar,fornecimento:publicar,leilao:lance,pedido:confirmar}'::text[])
       OR NOT EXISTS (SELECT 1 FROM usuarios.role WHERE name = 'CARRIER_DISPATCHER'
                      AND permissions = '{frete:cotar,frete:visualizar,transportadora:configurar}'::text[])
       OR NOT EXISTS (SELECT 1 FROM usuarios.role WHERE name = 'GROUP_MANAGER'
                      AND permissions = '{mapa:visualizar,membro:listar,membro:vincular,tenant:criar,tenant:listar,usuario:criar,usuario:suspender}'::text[]) THEN
        RAISE EXCEPTION 'A 025 alterou papéis do Identity.';
    END IF;

    IF EXISTS (SELECT 1 FROM usuarios.funcao_sistema WHERE codigo IN ('pedido:criar', 'pedido:cancelar')) THEN
        RAISE EXCEPTION 'O catálogo não deve trazer funções de pedido que o pedidos-service não implementa.';
    END IF;

    -- 3. Vocabulário dos serviços já em andamento.
    IF (SELECT count(*) FROM usuarios.tipo_usuario_funcao
         WHERE (tipo_usuario, funcao_codigo) IN (('BUYER', 'produtos:criar'), ('SUPPLIER', 'produtos:criar'),
                                                 ('TENANT_ADMIN', 'logistica:admin'),
                                                 ('SUPPLIER', 'pedido:visualizar'), ('TENANT_ADMIN', 'pedido:visualizar'))) <> 5 THEN
        RAISE EXCEPTION 'Atribuições de produtos, logística ou pedidos ausentes do catálogo.';
    END IF;

    -- 4. Carga do seed-demo.sql do Identity continua aceita (produtos:criar no BUYER_OPERATOR).
    UPDATE usuarios.role
       SET permissions = array_cat(permissions, '{produtos:criar}'::text[])
     WHERE name = 'BUYER_OPERATOR' AND NOT (permissions @> '{produtos:criar}');
    IF NOT FOUND THEN RAISE EXCEPTION 'A carga do seed-demo.sql foi recusada.'; END IF;

    -- 5. Função nova vinda do Identity é aceita e registrada, sem bloquear.
    INSERT INTO usuarios.role (id, name, scope, permissions, created_at)
    VALUES (gen_random_uuid(), 'CI_PAPEL_NOVO', 'CARRIER', '{frete:cotar,relatorio:exportar}', now());
    IF NOT EXISTS (SELECT 1 FROM usuarios.tipo_usuario_funcao
                    WHERE tipo_usuario = 'CARRIER' AND funcao_codigo = 'relatorio:exportar')
       OR NOT EXISTS (SELECT 1 FROM usuarios.funcao_sistema
                       WHERE codigo = 'relatorio:exportar' AND descricao LIKE 'Registrada automaticamente%') THEN
        RAISE EXCEPTION 'Função nova do papel não foi registrada no catálogo.';
    END IF;

    UPDATE usuarios.role SET scope = 'SUPPLIER' WHERE name = 'CI_PAPEL_NOVO';
    IF NOT EXISTS (SELECT 1 FROM usuarios.tipo_usuario_funcao
                    WHERE tipo_usuario = 'SUPPLIER' AND funcao_codigo = 'frete:cotar') THEN
        RAISE EXCEPTION 'Troca de tipo do papel não atualizou o catálogo.';
    END IF;

    -- 6. Manutenção do catálogo (equipe de BD).
    PERFORM pg_temp.espera_erro(
        $q$DELETE FROM usuarios.tipo_usuario_funcao WHERE tipo_usuario = 'BUYER' AND funcao_codigo = 'pedido:visualizar'$q$,
        '23503', 'retirar do tipo uma função ainda usada por papel');

    PERFORM pg_temp.espera_erro(
        $q$UPDATE usuarios.tipo_usuario_funcao SET tipo_usuario = 'CARRIER'
            WHERE tipo_usuario = 'BUYER' AND funcao_codigo = 'pedido:visualizar'$q$,
        '23503', 'mover para outro tipo uma função ainda usada por papel');

    PERFORM pg_temp.espera_erro(
        $q$DELETE FROM usuarios.funcao_sistema WHERE codigo = 'pedido:visualizar'$q$,
        '23503', 'excluir função atribuída (FK ON DELETE RESTRICT)');

    PERFORM pg_temp.espera_erro(
        $q$INSERT INTO usuarios.funcao_sistema (codigo, descricao) VALUES ('Pedido-Ver', 'formato inválido')$q$,
        '23514', 'código fora do formato dominio:acao');

    PERFORM pg_temp.espera_erro(
        $q$INSERT INTO usuarios.tipo_usuario_funcao (tipo_usuario, funcao_codigo) VALUES ('VISITANTE', 'pedido:visualizar')$q$,
        '23514', 'tipo de usuário inexistente');

    -- Atribuição sem uso pode ser retirada.
    DELETE FROM usuarios.tipo_usuario_funcao WHERE tipo_usuario = 'TENANT_ADMIN' AND funcao_codigo = 'logistica:admin';
    IF NOT FOUND THEN RAISE EXCEPTION 'Retirada de atribuição sem uso foi recusada.'; END IF;

    -- 7. Trilha de auditoria (022/023) cobre as tabelas novas e a gravação automática.
    IF EXISTS (SELECT 1 FROM auditoria.cobertura
                WHERE schema_nome = 'usuarios'
                  AND tabela_nome IN ('funcao_sistema', 'tipo_usuario_funcao')
                  AND situacao <> 'AUDITADA') THEN
        RAISE EXCEPTION 'Tabelas do catálogo fora da trilha de auditoria.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM auditoria.registro
                    WHERE schema_nome = 'usuarios' AND tabela_nome = 'tipo_usuario_funcao'
                      AND operacao = 'INSERT' AND dados_depois->>'funcao_codigo' = 'relatorio:exportar') THEN
        RAISE EXCEPTION 'Registro automático de função não foi auditado.';
    END IF;
END
$$;

-- 8. O login do Identity grava papéis normalmente e só lê o catálogo.
SET LOCAL ROLE svc_usuarios;
DO $$
BEGIN
    UPDATE usuarios.role SET permissions = permissions || '{mapa:exportar}'::text[] WHERE name = 'GROUP_MANAGER';
    IF NOT FOUND THEN RAISE EXCEPTION 'svc_usuarios não conseguiu gravar papel.'; END IF;
    IF NOT EXISTS (SELECT 1 FROM usuarios.funcao_por_papel
                    WHERE papel = 'GROUP_MANAGER' AND funcao = 'mapa:exportar') THEN
        RAISE EXCEPTION 'Função gravada por svc_usuarios não entrou no catálogo.';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM usuarios.funcao_por_papel
                    WHERE papel = 'BUYER_OPERATOR' AND funcao = 'pedido:visualizar'
                      AND descricao = 'Visualizar pedidos, detalhe e histórico') THEN
        RAISE EXCEPTION 'A view não traz a descrição de pedido:visualizar.';
    END IF;
    PERFORM pg_temp.espera_erro(
        $q$INSERT INTO usuarios.funcao_sistema (codigo, descricao) VALUES ('pedido:apagar', 'x')$q$,
        '42501', 'svc_usuarios gravando direto no catálogo');
    PERFORM pg_temp.espera_erro(
        $q$DELETE FROM usuarios.tipo_usuario_funcao$q$,
        '42501', 'svc_usuarios apagando atribuições');
END
$$;
RESET ROLE;

-- 9. Nenhum outro serviço enxerga o catálogo.
DO $$
DECLARE
    v_papel text;
BEGIN
    FOR v_papel IN SELECT rolname FROM pg_roles WHERE rolname LIKE 'svc\_%' AND rolname <> 'svc_usuarios' LOOP
        IF has_table_privilege(v_papel, 'usuarios.funcao_sistema', 'SELECT')
           OR has_table_privilege(v_papel, 'usuarios.tipo_usuario_funcao', 'SELECT') THEN
            RAISE EXCEPTION '% não deveria acessar o catálogo de funções.', v_papel;
        END IF;
    END LOOP;
END
$$;

ROLLBACK;
\echo 'Catálogo de funções validado: carga, papéis inalterados, registro automático, manutenção, auditoria e privilégios.'
