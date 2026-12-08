\set ON_ERROR_STOP on

DO $$
BEGIN
    IF current_database() <> 'portal_b2b_qa'
        OR inet_server_addr() IS DISTINCT FROM inet '127.0.0.1' THEN
        RAISE EXCEPTION 'Execute este ensaio no cluster descartável criado pelo executor 06.';
    END IF;
END
$$;
