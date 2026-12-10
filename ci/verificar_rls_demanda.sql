-- Reaproveita a política da dev após a aceitação no banco descartável do CI.
\ir ../seguranca_lab/01_rls_demanda.sql
\ir ../seguranca_lab/11_rls_detalhe_ocorrencia.sql
\ir ../seguranca_lab/08_papeis_e_view.sql
\ir ../seguranca_lab/03_identidades_e_dados_lab.sql

SET SESSION AUTHORIZATION servico_pool;

BEGIN READ ONLY;
SET LOCAL ROLE comprador_a;
DO $$
BEGIN
    IF (SELECT array_agg(DISTINCT comprador_id) FROM public.demanda)
        IS DISTINCT FROM ARRAY['10000000-0000-4000-8000-000000000001'::uuid] THEN
        RAISE EXCEPTION 'Comprador A deve enxergar somente as demandas da sua empresa.';
    END IF;
END
$$;
COMMIT;

DO $$
BEGIN
    IF current_user <> 'servico_pool' OR has_table_privilege(current_user, 'public.demanda', 'SELECT') THEN
        RAISE EXCEPTION 'O pool manteve a identidade ou os privilégios do comprador.';
    END IF;
END
$$;

BEGIN READ ONLY;
SET LOCAL ROLE comprador_b;
DO $$
BEGIN
    IF (SELECT array_agg(DISTINCT comprador_id) FROM public.demanda)
        IS DISTINCT FROM ARRAY['10000000-0000-4000-8000-0000000000b0'::uuid] THEN
        RAISE EXCEPTION 'Comprador B deve enxergar somente as demandas da sua empresa.';
    END IF;
END
$$;
COMMIT;

RESET SESSION AUTHORIZATION;

-- Reproduz os privilégios da Infra no banco descartável e usa o login do serviço.
BEGIN;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.demanda TO svc_demanda;
GRANT comprador_a, comprador_b TO svc_demanda WITH INHERIT FALSE, SET TRUE;
SET LOCAL SESSION AUTHORIZATION svc_demanda;
SET LOCAL ROLE comprador_a;
DO $$
DECLARE
    propria constant uuid := '70000000-0000-4000-8000-000000000001';
    alheia constant uuid := '70000000-0000-4000-8000-0000000000b0';
BEGIN
    UPDATE public.demanda SET quantidade_desejada = 9 WHERE id = propria;
    IF NOT FOUND THEN RAISE EXCEPTION 'A não conseguiu atualizar a própria demanda'; END IF;
    UPDATE public.demanda SET quantidade_desejada = 9 WHERE id = alheia;
    IF FOUND THEN RAISE EXCEPTION 'A alterou a demanda de B'; END IF;

    INSERT INTO demanda.detalhe (demanda_id, cidade, uf, criado_por_usuario)
        VALUES (propria, 'Goiânia', 'GO', 'teste-a');
    UPDATE demanda.detalhe SET cidade = 'Anápolis' WHERE demanda_id = propria;
    IF NOT FOUND THEN RAISE EXCEPTION 'A não conseguiu atualizar o próprio detalhe'; END IF;
    INSERT INTO demanda.ocorrencia (demanda_id, slot) VALUES (propria, 1);
    IF NOT EXISTS (SELECT FROM public.demanda d JOIN demanda.detalhe x ON x.demanda_id = d.id
                   JOIN demanda.ocorrencia o ON o.demanda_id = d.id
                   WHERE d.id = propria AND x.cidade = 'Anápolis' AND o.slot = 1) THEN
        RAISE EXCEPTION 'A não recuperou a demanda com detalhe e ocorrência';
    END IF;

    BEGIN
        UPDATE demanda.detalhe SET demanda_id = alheia WHERE demanda_id = propria;
        RAISE EXCEPTION 'A transferiu seu detalhe para B';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        INSERT INTO demanda.detalhe (demanda_id, cidade, uf, criado_por_usuario)
            VALUES (alheia, 'Teste', 'GO', 'teste-a');
        RAISE EXCEPTION 'A inseriu um detalhe na demanda de B';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    BEGIN
        INSERT INTO demanda.ocorrencia (demanda_id, slot) VALUES (alheia, 2);
        RAISE EXCEPTION 'A registrou uma ocorrência na demanda de B';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END
$$;
\echo Comprador A gravou e consultou seus dados. As três escritas em demanda alheia foram recusadas.

RESET ROLE;
SAVEPOINT requisicao_b;
SET LOCAL ROLE comprador_b;
DO $$
DECLARE
    propria constant uuid := '70000000-0000-4000-8000-0000000000b0';
    alheia constant uuid := '70000000-0000-4000-8000-000000000001';
BEGIN
    INSERT INTO demanda.detalhe (demanda_id, cidade, uf, criado_por_usuario)
        VALUES (propria, 'Palmas', 'TO', 'teste-b');
    INSERT INTO demanda.ocorrencia (demanda_id, slot) VALUES (propria, 1);
    IF (SELECT array_agg(demanda_id) FROM demanda.detalhe) IS DISTINCT FROM ARRAY[propria]
       OR (SELECT array_agg(demanda_id) FROM demanda.ocorrencia) IS DISTINCT FROM ARRAY[propria] THEN
        RAISE EXCEPTION 'A leitura direta de B deve retornar apenas seu detalhe e sua ocorrência';
    END IF;
    UPDATE demanda.detalhe SET cidade = 'Teste' WHERE demanda_id = alheia;
    IF FOUND THEN RAISE EXCEPTION 'B alterou o detalhe de A'; END IF;
    DELETE FROM demanda.detalhe WHERE demanda_id = alheia;
    IF FOUND THEN RAISE EXCEPTION 'B apagou o detalhe de A'; END IF;
    DELETE FROM demanda.detalhe WHERE demanda_id = propria;
    IF NOT FOUND THEN RAISE EXCEPTION 'B não conseguiu excluir seu próprio detalhe'; END IF;
END
$$;
ROLLBACK TO requisicao_b;
\echo Comprador B leu apenas suas linhas na mesma conexão. O detalhe de A ficou protegido.

DO $$
BEGIN
    IF current_user <> 'svc_demanda' OR EXISTS (SELECT FROM public.demanda)
       OR EXISTS (SELECT FROM demanda.detalhe) OR EXISTS (SELECT FROM demanda.ocorrencia) THEN
        RAISE EXCEPTION 'O pool sem identidade de comprador conservou acesso aos dados';
    END IF;
END
$$;
ROLLBACK;
\echo Login do serviço sem comprador voltou a enxergar zero linhas nas três tabelas.
