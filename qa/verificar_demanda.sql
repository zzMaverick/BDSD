\ir confirmar_banco_local.sql
\ir ../ci/verificar_rls_demanda.sql

BEGIN;

-- Simula o serviço em um pool que pode assumir apenas os dois papéis fictícios.
GRANT comprador_a, comprador_b TO svc_demanda WITH INHERIT FALSE, SET TRUE;
SET LOCAL SESSION AUTHORIZATION svc_demanda;
SET LOCAL ROLE comprador_a;

DO $$
DECLARE
    alteradas integer;
BEGIN
    UPDATE public.demanda SET quantidade_desejada = 9
    WHERE id = '70000000-0000-4000-8000-000000000001';
    GET DIAGNOSTICS alteradas = ROW_COUNT;
    IF alteradas <> 1 THEN
        RAISE EXCEPTION 'O comprador A não conseguiu alterar a própria demanda.';
    END IF;

    UPDATE public.demanda SET quantidade_desejada = 9
    WHERE id = '70000000-0000-4000-8000-0000000000b0';
    GET DIAGNOSTICS alteradas = ROW_COUNT;
    IF alteradas <> 0 THEN
        RAISE EXCEPTION 'A política permitiu alteração na demanda do comprador B.';
    END IF;
END
$$;

SELECT current_user AS papel_da_transacao,
       has_schema_privilege(current_user, 'demanda', 'USAGE') AS acesso_ao_schema_do_adaptador,
       has_table_privilege(current_user, c.oid, 'SELECT') AS le_detalhe
FROM pg_catalog.pg_class c
JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'demanda' AND c.relname = 'detalhe';

SELECT 'Demanda: o comprador alterou a própria linha e a política protegeu a linha do outro comprador.' AS resultado;
ROLLBACK;
