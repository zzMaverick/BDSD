-- Issue #3 - Autenticacao / Identity-Service
-- Configuracao das permissoes de runtime

BEGIN;

-- Acesso ao schema
GRANT USAGE ON SCHEMA usuarios TO identity_app;

-- Impedir exclusao pela role da aplicacao
REVOKE DELETE ON ALL TABLES IN SCHEMA usuarios
FROM identity_app;

-- Garantir que a role respeite as politicas RLS
ALTER ROLE identity_app NOBYPASSRLS;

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

        ALTER ROLE svc_usuarios NOBYPASSRLS;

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
    END IF;
END $$;

COMMIT;
