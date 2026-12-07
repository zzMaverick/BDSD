-- public.empresa e public.empresa_perfil a partir do Identity, sem mudar o baseline.
-- O Identity grava a empresa em usuarios.tenant, e o id do tenant é o empresa_id do token, que
-- demanda, oferta, pedido e transportadora gravam com FK para public.empresa. Os gatilhos abaixo
-- espelham o tenant em public.empresa (mesmo id) e os escopos em public.empresa_perfil, na mesma
-- transação do Identity, então a empresa existe assim que o tenant existe.
-- email e senha_hash são obrigatórios em public.empresa e o tenant não tem nenhum dos dois: o
-- login fica no Identity, por usuário. Por isso email = <tenant_id>@identity.invalid e
-- senha_hash = '!IDENTITY_MANAGED!', que não é um hash e não serve para login.
-- As funções rodam como portal_ddl (SECURITY DEFINER), que recebe só o necessário em public.
BEGIN;

DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'portal_ddl') THEN
        CREATE SCHEMA integracao AUTHORIZATION portal_ddl;
        GRANT SELECT, INSERT, UPDATE, DELETE ON public.empresa TO portal_ddl;
        GRANT SELECT, INSERT, UPDATE, DELETE ON public.empresa_perfil TO portal_ddl;
        GRANT SELECT ON public.perfil TO portal_ddl;
        PERFORM pg_catalog.set_config('role', 'portal_ddl', true);
    ELSE
        CREATE SCHEMA integracao;
    END IF;
END $$;

-- Grava ou atualiza a empresa de um tenant. Valida antes, com SQLSTATE próprio de cada caso:
-- 23502 campo nulo, 23514 CNPJ ou status fora do formato, 22001 razão social acima de 150.
CREATE FUNCTION integracao.gravar_empresa(p_id uuid, p_cnpj text, p_legal_name text, p_status text)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $f$
DECLARE
    v_status varchar(20);
BEGIN
    IF p_id IS NULL OR p_cnpj IS NULL OR p_legal_name IS NULL OR p_status IS NULL THEN
        RAISE EXCEPTION 'tenant com campo nulo (id=%, cnpj=%, legal_name=%, status=%)',
            p_id, p_cnpj, p_legal_name, p_status USING ERRCODE = '23502';
    END IF;
    IF p_cnpj !~ '^[0-9]{14}$' THEN
        RAISE EXCEPTION 'CNPJ % do tenant % não tem 14 dígitos', p_cnpj, p_id USING ERRCODE = '23514';
    END IF;
    IF char_length(p_legal_name) > 150 THEN
        RAISE EXCEPTION 'razão social do tenant % tem % caracteres; public.empresa aceita até 150',
            p_id, char_length(p_legal_name) USING ERRCODE = '22001';
    END IF;
    v_status := CASE p_status WHEN 'ACTIVE' THEN 'ATIVA' WHEN 'SUSPENDED' THEN 'SUSPENSA' END;
    IF v_status IS NULL THEN
        RAISE EXCEPTION 'status % do tenant % não é ACTIVE nem SUSPENDED', p_status, p_id
            USING ERRCODE = '23514';
    END IF;

    INSERT INTO public.empresa (id, razao_social, cnpj, email, senha_hash, status)
    VALUES (p_id, p_legal_name, p_cnpj, p_id::text || '@identity.invalid', '!IDENTITY_MANAGED!', v_status)
    ON CONFLICT (id) DO UPDATE
        SET razao_social = EXCLUDED.razao_social, cnpj = EXCLUDED.cnpj, status = EXCLUDED.status;
END $f$;

-- Perfil do Banco para um escopo do Identity; TENANT_ADMIN não é perfil de empresa (NULL).
CREATE FUNCTION integracao.perfil_do_escopo(p_scope text)
RETURNS uuid
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $f$
DECLARE
    v_nome text;
    v_id   uuid;
BEGIN
    IF p_scope IS NULL THEN
        RAISE EXCEPTION 'escopo nulo' USING ERRCODE = '23502';
    END IF;
    IF p_scope = 'TENANT_ADMIN' THEN
        RETURN NULL;
    END IF;
    v_nome := CASE p_scope WHEN 'BUYER' THEN 'COMPRADOR' WHEN 'SUPPLIER' THEN 'FORNECEDOR'
                           WHEN 'CARRIER' THEN 'TRANSPORTADORA' END;
    IF v_nome IS NULL THEN
        RAISE EXCEPTION 'escopo % sem perfil correspondente', p_scope USING ERRCODE = '23514';
    END IF;
    SELECT id INTO v_id FROM public.perfil WHERE nome = v_nome;
    IF v_id IS NULL THEN
        RAISE EXCEPTION 'perfil % não está em public.perfil', v_nome USING ERRCODE = '23503';
    END IF;
    RETURN v_id;
END $f$;

-- Grava o perfil de um escopo com o ativo do escopo.
CREATE FUNCTION integracao.gravar_perfil(p_tenant_id uuid, p_scope text, p_ativo boolean)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $f$
DECLARE
    v_perfil uuid;
BEGIN
    IF p_tenant_id IS NULL OR p_ativo IS NULL THEN
        RAISE EXCEPTION 'escopo com campo nulo (tenant_id=%, is_active=%)', p_tenant_id, p_ativo
            USING ERRCODE = '23502';
    END IF;
    v_perfil := integracao.perfil_do_escopo(p_scope);
    IF v_perfil IS NOT NULL THEN
        INSERT INTO public.empresa_perfil (empresa_id, perfil_id, ativo)
        VALUES (p_tenant_id, v_perfil, p_ativo)
        ON CONFLICT (empresa_id, perfil_id) DO UPDATE SET ativo = EXCLUDED.ativo;
    END IF;
END $f$;

CREATE FUNCTION integracao.tenant_para_empresa() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $f$
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.id IS DISTINCT FROM OLD.id THEN
        RAISE EXCEPTION 'id do tenant % não pode mudar', OLD.id USING ERRCODE = '23514';
    END IF;
    PERFORM integracao.gravar_empresa(NEW.id, NEW.cnpj::text, NEW.legal_name::text, NEW.status::text);
    RETURN NULL;
END $f$;

-- O Identity não apaga tenants (nem tem DELETE na tabela). Se alguém apagar um por manutenção,
-- a empresa sai junto; se ela já tiver demanda, pedido, endereço ou outra referência, a FK
-- recusa (23503) e o DELETE do tenant é desfeito.
CREATE FUNCTION integracao.tenant_apagado() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $f$
BEGIN
    DELETE FROM public.empresa_perfil WHERE empresa_id = OLD.id;
    DELETE FROM public.empresa WHERE id = OLD.id;
    RETURN NULL;
END $f$;

-- INSERT e UPDATE gravam o perfil do escopo novo; DELETE, ou UPDATE que troca escopo ou tenant,
-- apaga o perfil do escopo antigo. (tenant_id, scope) é único em tenant_scope.
CREATE FUNCTION integracao.escopo_para_perfil() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = pg_catalog, pg_temp AS $f$
DECLARE
    v_perfil uuid;
BEGIN
    IF TG_OP = 'DELETE' OR (TG_OP = 'UPDATE' AND (NEW.tenant_id, NEW.scope) IS DISTINCT FROM (OLD.tenant_id, OLD.scope)) THEN
        v_perfil := integracao.perfil_do_escopo(OLD.scope);
        IF v_perfil IS NOT NULL THEN
            DELETE FROM public.empresa_perfil WHERE empresa_id = OLD.tenant_id AND perfil_id = v_perfil;
        END IF;
    END IF;
    IF TG_OP IN ('INSERT', 'UPDATE') THEN
        PERFORM integracao.gravar_perfil(NEW.tenant_id, NEW.scope::text, NEW.is_active);
    END IF;
    RETURN NULL;
END $f$;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA integracao FROM PUBLIC;

-- Os gatilhos ficam com o dono das tabelas do Identity (o executor das migrations).
RESET ROLE;

CREATE TRIGGER tenant_para_empresa
    AFTER INSERT OR UPDATE ON usuarios.tenant
    FOR EACH ROW EXECUTE FUNCTION integracao.tenant_para_empresa();

CREATE TRIGGER tenant_apagado
    AFTER DELETE ON usuarios.tenant
    FOR EACH ROW EXECUTE FUNCTION integracao.tenant_apagado();

CREATE TRIGGER escopo_para_perfil
    AFTER INSERT OR UPDATE OR DELETE ON usuarios.tenant_scope
    FOR EACH ROW EXECUTE FUNCTION integracao.escopo_para_perfil();

-- Carga dos tenants que já existem. tenant_scope tem RLS forçada, inclusive para o dono;
-- app.auth_flow libera a leitura só nesta transação.
SELECT integracao.gravar_empresa(id, cnpj::text, legal_name::text, status::text) FROM usuarios.tenant;
SELECT pg_catalog.set_config('app.auth_flow', 'true', true);
SELECT integracao.gravar_perfil(tenant_id, scope::text, is_active) FROM usuarios.tenant_scope;
SELECT pg_catalog.set_config('app.auth_flow', '', true);

COMMIT;
