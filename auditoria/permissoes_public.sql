-- Inventário para validar a matriz de acesso com a Infra e os serviços.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;

SELECT papel.rolname AS papel,
       tabela.relname AS tabela,
       has_schema_privilege(papel.oid, esquema.oid, 'USAGE') AS uso_schema,
       has_any_column_privilege(papel.oid, tabela.oid, 'SELECT') AS le,
       has_any_column_privilege(papel.oid, tabela.oid, 'INSERT') AS insere,
       has_any_column_privilege(papel.oid, tabela.oid, 'UPDATE') AS atualiza,
       has_table_privilege(papel.oid, tabela.oid, 'DELETE') AS exclui,
       tabela.relrowsecurity AS rls
FROM pg_catalog.pg_roles papel
CROSS JOIN pg_catalog.pg_class tabela
JOIN pg_catalog.pg_namespace esquema ON esquema.oid = tabela.relnamespace
WHERE esquema.nspname = 'public'
  AND tabela.relkind IN ('r', 'p', 'v', 'm', 'f')
  AND (left(papel.rolname, 4) = 'svc_' OR papel.rolname = 'identity_app')
ORDER BY papel, tabela;

SELECT pg_get_userbyid(padrao.defaclrole) AS criador,
       COALESCE(esquema.nspname, '(global)') AS schema,
       CASE WHEN acl.grantee = 0 THEN 'PUBLIC' ELSE pg_get_userbyid(acl.grantee) END AS papel,
       acl.privilege_type AS privilegio
FROM pg_catalog.pg_default_acl padrao
CROSS JOIN LATERAL aclexplode(padrao.defaclacl) acl
LEFT JOIN pg_catalog.pg_namespace esquema ON esquema.oid = padrao.defaclnamespace
WHERE padrao.defaclobjtype IN ('r', 'S')
  AND (padrao.defaclnamespace = 0 OR esquema.nspname = 'public')
ORDER BY criador, schema, papel, privilegio;

ROLLBACK;
