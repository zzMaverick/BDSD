-- PostgreSQL descartável do CI, após a 021 e os dados fictícios do 03.
-- Cada rodada parte da mesma massa. As funções usam os privilégios do papel ativo.
BEGIN;

CREATE FUNCTION pg_temp.conferir_linhas(comando text, esperadas integer DEFAULT 0)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    obtidas bigint;
BEGIN
    EXECUTE comando;
    GET DIAGNOSTICS obtidas = ROW_COUNT;
    IF obtidas <> esperadas THEN
        RAISE EXCEPTION '% esperava % linha(s), obteve % em %', current_user, esperadas, obtidas, comando;
    END IF;
EXCEPTION WHEN insufficient_privilege THEN
    -- Uma ACL ou WITH CHECK pode negar a operação. USING pode ocultar a linha.
    IF esperadas <> 0 THEN RAISE; END IF;
END
$$;

CREATE FUNCTION pg_temp.verificar_rls_public() RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    papel text;
    tabela text;
BEGIN
    -- Valida a ACL efetiva sem ler valores de credenciais. Esta função roda
    -- antes e depois das permissões do kit, sobre o mesmo banco descartável.
    FOREACH papel IN ARRAY ARRAY['svc_logistica', 'svc_transportadoras', 'svc_fornecimentos'] LOOP
        IF EXISTS (
            SELECT FROM pg_attribute a
            WHERE a.attrelid = 'public.empresa'::regclass AND a.attnum > 0 AND NOT a.attisdropped
              AND has_column_privilege(papel, a.attrelid, a.attnum, 'SELECT') IS DISTINCT FROM
                  (a.attname = 'id' OR (papel <> 'svc_fornecimentos'
                   AND a.attname IN ('nome_fantasia', 'razao_social', 'telefone')))
        ) THEN
            RAISE EXCEPTION 'Leitura por coluna fora da matriz da 021 para %.', papel;
        END IF;
    END LOOP;

    FOREACH tabela IN ARRAY ARRAY[
        'perfil', 'empresa', 'empresa_perfil', 'endereco', 'categoria_produto', 'produto',
        'processo_negociacao', 'negociacao_detalhe', 'negociacao_lance', 'negociacao_proposta',
        'fornecimento', 'demanda', 'pedido', 'transportadora', 'solicitacao_frete', 'cotacao_frete'
    ] LOOP
        IF NOT (SELECT relrowsecurity FROM pg_class WHERE oid = ('public.' || tabela)::regclass) THEN
            RAISE EXCEPTION 'RLS desativada em public.%', tabela;
        END IF;
    END LOOP;

    UPDATE public.endereco SET principal = true WHERE id = '20000000-0000-4000-8000-000000000001';

    SET LOCAL ROLE svc_fornecimentos;
    INSERT INTO public.empresa (id, razao_social, cnpj, email, senha_hash)
    VALUES ('10000000-0000-4000-8000-000000000004', 'Empresa CI', '00000000000004',
            'empresa-ci@b2b.test', '!IDENTITY_MANAGED!') ON CONFLICT DO NOTHING;
    INSERT INTO public.empresa_perfil (empresa_id, perfil_id)
    SELECT e.id, p.id FROM public.empresa e JOIN public.perfil p ON p.nome = 'FORNECEDOR'
    WHERE e.id = '10000000-0000-4000-8000-000000000004'
    ON CONFLICT (empresa_id, perfil_id) DO NOTHING;
    IF NOT FOUND THEN RAISE EXCEPTION 'Fornecimentos não vinculou o perfil'; END IF;
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.perfil SET ativo = false$q$);

    INSERT INTO public.endereco (empresa_id, tipo, principal, cidade, estado)
    VALUES ('10000000-0000-4000-8000-000000000004', 'ORIGEM', true, 'Goiânia', 'GO');
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.endereco SET cidade = 'Outra' WHERE principal$q$);
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.endereco (empresa_id, tipo, principal, cidade, estado)
        VALUES ('10000000-0000-4000-8000-000000000004', 'ENTREGA', true, 'Outra', 'GO')$q$);
    RESET ROLE;
    INSERT INTO public.endereco (empresa_id, tipo, principal)
    VALUES ('10000000-0000-4000-8000-000000000003', 'ORIGEM', true);
    SET LOCAL ROLE svc_fornecimentos;
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.endereco SET cidade = 'X', estado = 'GO', tipo = 'OUTRO'
        WHERE principal AND cidade IS NULL$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.endereco SET cidade = 'Goiânia', estado = 'GO'
        WHERE principal AND cidade IS NULL RETURNING id$q$, 1);
    SET LOCAL ROLE svc_mercado;
    PERFORM pg_temp.conferir_linhas('SELECT cidade, estado FROM public.endereco WHERE principal', 3);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.endereco SET cidade = 'X' WHERE principal$q$);

    SET LOCAL ROLE svc_demanda;
    INSERT INTO public.demanda (id, comprador_id, produto_id, quantidade_desejada)
    VALUES ('70000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000001',
            '40000000-0000-4000-8000-000000000001', 17);
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.demanda WHERE quantidade_desejada = 17', 1);
    PERFORM pg_temp.conferir_linhas('UPDATE public.fornecimento SET preco_unitario = 1');

    SET LOCAL ROLE svc_negociacao;
    PERFORM pg_temp.conferir_linhas($q$SELECT id FROM public.demanda
        WHERE id = '70000000-0000-4000-8000-000000000002'$q$, 1);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.demanda SET status = 'CANCELADA'$q$);
    INSERT INTO public.fornecimento (negociacao_id, fornecedor_id, produto_id, preco_unitario, quantidade_disponivel)
    VALUES ('50000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002',
            '40000000-0000-4000-8000-000000000001', 9, 10);
    INSERT INTO public.negociacao_lance (negociacao_id, comprador_id, usuario_id, valor, sequencia)
    VALUES ('50000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000001', 'ci', 10, 1);
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.negociacao_lance', 1);

    SET LOCAL ROLE svc_pedidos;
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.endereco WHERE principal', 3);
    INSERT INTO public.endereco (empresa_id, tipo, cidade, estado)
    VALUES ('10000000-0000-4000-8000-000000000001', 'ENTREGA', 'Anápolis', 'GO');
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.endereco (empresa_id, tipo, principal)
        VALUES ('10000000-0000-4000-8000-000000000001', 'ENTREGA', true)$q$);
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.endereco (empresa_id, tipo)
        VALUES ('10000000-0000-4000-8000-000000000001', 'COLETA')$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.endereco SET tipo = 'ENTREGA' WHERE principal$q$);

    SET LOCAL ROLE svc_transportadoras;
    INSERT INTO public.transportadora (id, empresa_id)
    VALUES ('10000000-0000-4000-8000-000000000004', '10000000-0000-4000-8000-000000000004');
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.transportadora (empresa_id)
        VALUES ('10000000-0000-4000-8000-000000000002')$q$);
    INSERT INTO public.cotacao_frete (id, solicitacao_frete_id, transportadora_id, valor_frete, status)
    SELECT id, 'a0000000-0000-4000-8000-000000000001', '90000000-0000-4000-8000-000000000001', 15, 'EMITIDA'
    FROM (VALUES ('b0000000-0000-4000-8000-000000000003'::uuid), ('b0000000-0000-4000-8000-000000000004')) c(id);
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.cotacao_frete
        (solicitacao_frete_id, transportadora_id, valor_frete, status)
        VALUES ('a0000000-0000-4000-8000-000000000001', '90000000-0000-4000-8000-000000000001', 15, 'VALIDA')$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.cotacao_frete SET status = 'VALIDA' WHERE status = 'EMITIDA'$q$);

    SET LOCAL ROLE svc_logistica;
    INSERT INTO public.endereco (empresa_id, tipo, cidade, estado, latitude, longitude) VALUES
        ('10000000-0000-4000-8000-000000000002', 'COLETA', 'Goiânia', 'GO', -16.68, -49.25),
        ('10000000-0000-4000-8000-000000000001', 'ENTREGA', 'Anápolis', 'GO', -16.32, -48.95);
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.endereco (empresa_id, tipo, principal, latitude, longitude)
        VALUES ('10000000-0000-4000-8000-000000000002', 'COLETA', true, -16.68, -49.25)$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.pedido SET status = 'CANCELADO'$q$);
    PERFORM pg_temp.conferir_linhas($q$SELECT e.razao_social, e.telefone FROM public.empresa e
        JOIN public.transportadora t ON t.empresa_id = e.id$q$, 2);
    PERFORM pg_temp.conferir_linhas($q$SELECT id FROM public.solicitacao_frete FOR UPDATE$q$, 1);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.solicitacao_frete SET status = 'COTADA'$q$, 1);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.solicitacao_frete SET observacoes = 'teste'$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.cotacao_frete SET status = 'INVALIDO'
        WHERE id = 'b0000000-0000-4000-8000-000000000003'$q$);
    PERFORM pg_temp.conferir_linhas($q$INSERT INTO public.cotacao_frete
        (solicitacao_frete_id, transportadora_id, valor_frete, status)
        VALUES ('a0000000-0000-4000-8000-000000000001', '90000000-0000-4000-8000-000000000001', 15, 'EMITIDA')$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.cotacao_frete SET status = 'VALIDA', valor_frete = 1
        WHERE id = 'b0000000-0000-4000-8000-000000000003'$q$);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.cotacao_frete SET status = 'VALIDA'
        WHERE id = 'b0000000-0000-4000-8000-000000000003'$q$, 1);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.cotacao_frete SET status = 'VIAGEM_RECUSADA'
        WHERE id = 'b0000000-0000-4000-8000-000000000003'$q$, 1);
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.cotacao_frete SET status = 'RECUSADA_TARDE'
        WHERE id = 'b0000000-0000-4000-8000-000000000004'$q$, 1);

    SET LOCAL ROLE svc_produtos;
    IF public.produto_tem_movimentacao('40000000-0000-4000-8000-000000000001') IS NOT TRUE THEN
        RAISE EXCEPTION 'Produto com movimentação foi considerado livre';
    END IF;
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.pedido');
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.demanda');
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.processo_negociacao');
    PERFORM pg_temp.conferir_linhas('SELECT id FROM public.fornecimento');
    PERFORM pg_temp.conferir_linhas($q$UPDATE public.produto SET nome = 'Não permitido'$q$);
    -- A primeira cotação do 03 não tem nenhuma FK que impeça a exclusão.
    PERFORM pg_temp.conferir_linhas($q$DELETE FROM public.cotacao_frete
        WHERE id = 'b0000000-0000-4000-8000-000000000001'$q$);
    INSERT INTO public.produto (categoria_id, nome) VALUES ('30000000-0000-4000-8000-000000000001', 'Produto CI');
    SET LOCAL ROLE svc_mercado;
    PERFORM pg_temp.conferir_linhas($q$SELECT id FROM public.produto WHERE nome = 'Produto CI'$q$, 1);
    PERFORM pg_temp.conferir_linhas('UPDATE public.fornecimento SET quantidade_disponivel = 0');

    FOREACH papel IN ARRAY ARRAY['svc_usuarios', 'identity_app', 'svc_produtos', 'svc_fornecimentos',
        'svc_demanda', 'svc_mercado', 'svc_negociacao', 'svc_pedidos', 'svc_logistica', 'svc_transportadoras']
    LOOP
        EXECUTE format('SET LOCAL ROLE %I', papel);
        IF papel <> 'svc_negociacao' THEN
            PERFORM pg_temp.conferir_linhas('SELECT id FROM public.negociacao_lance');
        END IF;
        IF papel <> 'svc_produtos' THEN
            PERFORM pg_temp.conferir_linhas($q$DELETE FROM public.produto WHERE nome = 'Produto CI'$q$);
        END IF;
        IF papel IN ('svc_usuarios', 'identity_app') THEN
            PERFORM pg_temp.conferir_linhas('SELECT id FROM public.empresa');
            PERFORM pg_temp.conferir_linhas('SELECT id FROM public.pedido');
            PERFORM pg_temp.conferir_linhas('SELECT id FROM public.demanda');
        END IF;
    END LOOP;
    SET LOCAL ROLE svc_produtos;
    PERFORM pg_temp.conferir_linhas($q$DELETE FROM public.produto WHERE nome = 'Produto CI'$q$, 1);
    RESET ROLE;
END
$$;

SAVEPOINT antes_do_kit;
SELECT pg_temp.verificar_rls_public();
ROLLBACK TO antes_do_kit;
\echo RLS do public validada com as permissões das migrations.

GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA public TO
    svc_usuarios, svc_produtos, svc_fornecimentos, svc_demanda, svc_mercado,
    svc_negociacao, svc_pedidos, svc_logistica, svc_transportadoras;
SELECT pg_temp.verificar_rls_public();
ROLLBACK;
\echo RLS do public validada após as concessões amplas da Infra.
