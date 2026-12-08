-- Inventário somente leitura. Execute com psql -XqAt -v ON_ERROR_STOP=1.
-- O mesmo script descreve a integração e a reprodução local do repositório.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;

WITH relacoes AS (
    SELECT c.oid, n.nspname AS esquema, c.relname AS nome, c.relkind AS tipo,
           pg_get_userbyid(c.relowner) AS dono,
           c.relrowsecurity AS rls, c.relforcerowsecurity AS force_rls
    FROM pg_catalog.pg_class c
    JOIN pg_catalog.pg_namespace n ON n.oid = c.relnamespace
    WHERE c.relkind IN ('r', 'p', 'f', 'v', 'm')
      AND n.nspname NOT IN ('pg_catalog', 'information_schema')
      AND n.nspname !~ '^pg_(toast|temp)'
),
papeis AS (
    SELECT oid, rolname, rolcanlogin, rolsuper, rolbypassrls
    FROM pg_catalog.pg_roles
    WHERE rolname LIKE 'svc\_%' OR rolname IN ('identity_app', 'portal_ddl')
)
SELECT jsonb_build_object(
    'capturado_em', statement_timestamp(),
    'banco', current_database(),
    'usuario', current_user,
    'versao', current_setting('server_version'),
    'somente_leitura', current_setting('transaction_read_only'),
    'tls', (SELECT version FROM pg_catalog.pg_stat_ssl WHERE pid = pg_backend_pid()),
    'esquemas', (SELECT jsonb_agg(nspname ORDER BY nspname) FROM pg_catalog.pg_namespace),
    'relacoes', coalesce((
        SELECT jsonb_agg(
            jsonb_build_object(
                'esquema', r.esquema, 'nome', r.nome, 'tipo', r.tipo,
                'dono', r.dono, 'rls', r.rls, 'force_rls', r.force_rls,
                'colunas', (
                    SELECT jsonb_agg(
                        jsonb_build_object(
                            'nome', a.attname, 'tipo', format_type(a.atttypid, a.atttypmod),
                            'not_null', a.attnotnull, 'padrao', pg_get_expr(d.adbin, d.adrelid),
                            'identidade', a.attidentity, 'gerada', a.attgenerated
                        ) ORDER BY a.attnum
                    )
                    FROM pg_catalog.pg_attribute a
                    LEFT JOIN pg_catalog.pg_attrdef d ON d.adrelid = a.attrelid AND d.adnum = a.attnum
                    WHERE a.attrelid = r.oid AND a.attnum > 0 AND NOT a.attisdropped
                ),
                'restricoes', coalesce((
                    SELECT jsonb_object_agg(k.conname, pg_get_constraintdef(k.oid))
                    FROM pg_catalog.pg_constraint k WHERE k.conrelid = r.oid
                ), '{}'::jsonb),
                'indices', coalesce((
                    SELECT jsonb_object_agg(i.indexrelid::regclass::text, pg_get_indexdef(i.indexrelid))
                    FROM pg_catalog.pg_index i WHERE i.indrelid = r.oid
                ), '{}'::jsonb)
            ) ORDER BY r.esquema, r.nome
        )
        FROM relacoes r
    ), '[]'::jsonb),
    'papeis', coalesce((
        SELECT jsonb_agg(to_jsonb(p) - 'oid' ORDER BY p.rolname) FROM papeis p
    ), '[]'::jsonb),
    'politicas', coalesce((
        SELECT jsonb_agg(jsonb_build_object(
            'esquema', schemaname, 'tabela', tablename, 'politica', policyname,
            'papeis', roles, 'comando', cmd, 'permissiva', permissive
        ) ORDER BY schemaname, tablename, policyname)
        FROM pg_catalog.pg_policies
        WHERE schemaname IN (SELECT esquema FROM relacoes)
    ), '[]'::jsonb),
    'privilegios_efetivos', coalesce((
        SELECT jsonb_agg(jsonb_build_object(
            'papel', p.rolname, 'esquema', r.esquema, 'relacao', r.nome,
            'uso_schema', has_schema_privilege(p.oid, r.esquema, 'USAGE'),
            'select', has_table_privilege(p.oid, r.oid, 'SELECT'),
            'insert', has_table_privilege(p.oid, r.oid, 'INSERT'),
            'update', has_table_privilege(p.oid, r.oid, 'UPDATE'),
            'delete', has_table_privilege(p.oid, r.oid, 'DELETE')
        ) ORDER BY p.rolname, r.esquema, r.nome)
        FROM papeis p CROSS JOIN relacoes r
    ), '[]'::jsonb)
);

ROLLBACK;
