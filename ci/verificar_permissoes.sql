-- Confere pelo catálogo que cada svc_* usa o próprio schema, sem CREATE, e que não entra no
-- schema de outro serviço (fora das leituras combinadas nas migrations). Roda no CI depois das
-- migrations e pode rodar no RDS, só com leitura do catálogo. Falha com a lista do que diverge.
DO $$
DECLARE
    divergencias text[] := '{}';
    r record;
BEGIN
    FOR r IN
        SELECT * FROM (VALUES
            ('svc_usuarios', 'usuarios'), ('svc_pedidos', 'pedidos'),
            ('svc_negociacao', 'negociacao'), ('svc_demanda', 'demanda'),
            ('svc_fornecimentos', 'fornecimentos'), ('svc_mercado', 'mercado'),
            ('svc_produtos', 'produtos'), ('svc_logistica', 'logistica'),
            ('svc_transportadoras', 'transportadoras')
        ) AS esperado(papel, esquema)
    LOOP
        IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = r.papel) THEN
            divergencias := divergencias || format('%s não existe', r.papel);
        ELSIF NOT EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = r.esquema) THEN
            divergencias := divergencias || format('schema %s não existe', r.esquema);
        ELSE
            IF NOT has_schema_privilege(r.papel, r.esquema, 'USAGE') THEN
                divergencias := divergencias || format('%s sem USAGE em %s', r.papel, r.esquema);
            END IF;
            IF has_schema_privilege(r.papel, r.esquema, 'CREATE') THEN
                divergencias := divergencias || format('%s com CREATE em %s', r.papel, r.esquema);
            END IF;
        END IF;
    END LOOP;

    -- Nenhum svc_* entra nos schemas de outro serviço, salvo as leituras combinadas.
    FOR r IN
        SELECT p.rolname AS papel, n.nspname AS esquema
        FROM pg_roles p
        CROSS JOIN pg_namespace n
        WHERE p.rolname LIKE 'svc\_%'
          AND n.nspname IN ('usuarios', 'pedidos', 'negociacao', 'demanda', 'fornecimentos',
                            'mercado', 'produtos', 'logistica', 'transportadoras')
          AND n.nspname <> substr(p.rolname, 5)
          AND has_schema_privilege(p.rolname, n.nspname, 'USAGE')
          AND (p.rolname, n.nspname) NOT IN (
              ('svc_mercado', 'fornecimentos'), ('svc_negociacao', 'fornecimentos'),
              ('svc_pedidos', 'fornecimentos'), ('svc_produtos', 'fornecimentos'),
              ('svc_pedidos', 'produtos'), ('svc_logistica', 'produtos'),
              ('svc_logistica', 'transportadoras'), ('svc_transportadoras', 'logistica'))
    LOOP
        divergencias := divergencias || format('%s com USAGE em %s', r.papel, r.esquema);
    END LOOP;

    IF cardinality(divergencias) > 0 THEN
        RAISE EXCEPTION 'Permissões divergentes: %', array_to_string(divergencias, '; ');
    END IF;
    RAISE NOTICE 'Permissões dos svc_* conferidas.';
END $$;
