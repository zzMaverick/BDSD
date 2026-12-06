-- Issue #3 - Autenticacao / Identity-Service
-- Configuracao das permissoes de runtime
-- Nao altera BYPASSRLS: no RDS o executor nao e superusuario e o ALTER ROLE falha.
-- A migration so confere e aborta se alguma das roles puder ignorar a RLS (BYPASSRLS ou SUPERUSER).
-- Os privilegios de svc_usuarios so sao dados se a role ja existir: criada depois, reexecute esta migration.

BEGIN;

-- Acesso ao schema
GRANT USAGE ON SCHEMA usuarios TO identity_app;

-- Impedir exclusao pela role da aplicacao
REVOKE DELETE ON ALL TABLES IN SCHEMA usuarios
FROM identity_app;

-- A RLS so isola tenants se nenhuma das roles tiver BYPASSRLS
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname IN ('identity_app', 'svc_usuarios')
        AND (rolbypassrls OR rolsuper)
    ) THEN
        RAISE EXCEPTION
            'identity_app ou svc_usuarios ignora a RLS (BYPASSRLS ou SUPERUSER). Corrija a role antes desta migration.';
    END IF;
END $$;

-- Configurar a role de runtime quando existente
DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_roles
        WHERE rolname = 'svc_usuarios'
    ) THEN

        GRANT identity_app TO svc_usuarios;

        GRANT USAGE ON SCHEMA usuarios
        TO svc_usuarios;

        GRANT SELECT, INSERT, UPDATE
        ON ALL TABLES IN SCHEMA usuarios
        TO svc_usuarios;

        GRANT USAGE, SELECT
        ON ALL SEQUENCES IN SCHEMA usuarios
        TO svc_usuarios;

        REVOKE DELETE
        ON ALL TABLES IN SCHEMA usuarios
        FROM svc_usuarios;

    ELSE
        RAISE NOTICE
            'Role svc_usuarios inexistente. Permissoes de runtime nao aplicadas.';
    END IF;
END $$;
-- Restringir o acesso ao historico de migrations do EF Core
REVOKE ALL PRIVILEGES
ON TABLE usuarios."__EFMigrationsHistory"
FROM identity_app, PUBLIC;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'svc_usuarios'
    ) THEN
        REVOKE ALL PRIVILEGES
        ON TABLE usuarios."__EFMigrationsHistory"
        FROM svc_usuarios;

        -- O SchemaMigrator le o historico na subida para achar migrations pendentes.
        GRANT SELECT
        ON TABLE usuarios."__EFMigrationsHistory"
        TO svc_usuarios;
    END IF;
END $$;

COMMIT;
