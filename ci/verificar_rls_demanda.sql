-- Reaproveita a política da dev após a aceitação no banco descartável do CI.
\ir ../seguranca_lab/01_rls_demanda.sql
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

-- Reproduz o SELECT do kit só para observar a cobertura do papel atual do serviço.
BEGIN;
GRANT SELECT ON public.demanda TO svc_demanda;
SET LOCAL ROLE svc_demanda;
SELECT current_user AS papel_atual, count(*) AS demandas_visiveis_sem_identidade_do_comprador
FROM public.demanda;
ROLLBACK;
