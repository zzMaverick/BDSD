-- Issues #23 (QA) e #13 (Negociação). Corrige a 006, que pôs no public três tabelas que não são
-- do modelo do professor: o public volta a ter só as 13 tabelas do contrato DR-BD-002.
-- negociacao_detalhe, negociacao_lance e negociacao_proposta mudam para o schema negociacao, com
-- os mesmos dados, colunas, FKs e índices. O negociacao-service passa a usar negociacao.<tabela>.
-- Só o svc_negociacao acessa essas tabelas; leitura por outro serviço entra numa migration nova,
-- quando for combinada na #13.
-- O schema negociacao não pode existir antes: uma execução sobre ele aborta sem mudar nada.
-- Se portal_ddl existir, ele fica dono do schema e das tabelas.
BEGIN;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_namespace WHERE nspname = 'negociacao') THEN
        RAISE EXCEPTION 'O schema negociacao já existe. Migration recusada.' USING ERRCODE = '55000';
    END IF;
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'portal_ddl') THEN
        CREATE SCHEMA negociacao AUTHORIZATION portal_ddl;
    ELSE
        CREATE SCHEMA negociacao;
    END IF;
END $$;

ALTER TABLE public.negociacao_detalhe SET SCHEMA negociacao;
ALTER TABLE public.negociacao_lance SET SCHEMA negociacao;
ALTER TABLE public.negociacao_proposta SET SCHEMA negociacao;

-- Os GRANTs de tabela vêm junto na mudança de schema. Na AWS, o script da Infra tinha dado DML
-- nelas a todos os svc_*, então tudo é revogado e só o svc_negociacao recebe acesso de novo.
DO $$
DECLARE
    r record;
BEGIN
    REVOKE ALL ON negociacao.negociacao_detalhe, negociacao.negociacao_lance,
        negociacao.negociacao_proposta FROM PUBLIC;
    FOR r IN SELECT rolname FROM pg_roles WHERE rolname LIKE 'svc\_%' LOOP
        EXECUTE format('REVOKE ALL ON negociacao.negociacao_detalhe, negociacao.negociacao_lance, '
                       'negociacao.negociacao_proposta FROM %I', r.rolname);
    END LOOP;

    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'svc_negociacao') THEN
        GRANT USAGE ON SCHEMA negociacao TO svc_negociacao;
        GRANT SELECT, INSERT, UPDATE ON negociacao.negociacao_detalhe, negociacao.negociacao_lance,
            negociacao.negociacao_proposta TO svc_negociacao;
    ELSE
        RAISE NOTICE 'svc_negociacao não existe; reexecute os GRANTs depois de criá-la.';
    END IF;

    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'portal_ddl') THEN
        ALTER TABLE negociacao.negociacao_detalhe OWNER TO portal_ddl;
        ALTER TABLE negociacao.negociacao_lance OWNER TO portal_ddl;
        ALTER TABLE negociacao.negociacao_proposta OWNER TO portal_ddl;
    END IF;
END $$;

COMMIT;
