-- ==============================================================================
-- BDSD - Laboratório de segurança (Aula 09)
-- 01_rls_demanda.sql: isolamento por linha em public.demanda
--
-- O que faz: cada comprador vê e altera só as demandas da própria empresa.
-- O que NÃO faz: não cria nem altera tabela, coluna, índice, constraint ou
-- trigger do schema public. As 13 tabelas do DR-BD-002 ficam como estão.
--
-- Onde roda: banco de teste (clone), como pedem os slides 14 e 25.
-- Pode ser executado mais de uma vez.
-- ==============================================================================

BEGIN;

-- 1. Role de grupo, sem login (slide 6). Roles valem para o servidor inteiro.
DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'portal_comprador') THEN
        CREATE ROLE portal_comprador NOLOGIN;
    END IF;
END
$$;

-- 2. Vínculo "papel -> empresa", fora do public (slide 16: mapear a identidade
--    à empresa, em vez de confiar em variável de sessão).
CREATE SCHEMA IF NOT EXISTS seguranca;
REVOKE ALL ON SCHEMA seguranca FROM PUBLIC;

--    Sem FK para public.empresa de propósito: uma FK entre schemas criaria
--    gatilhos internos em public.empresa e passaria a impedir a exclusão de
--    empresas. O public tem de ficar exatamente como está.
CREATE TABLE IF NOT EXISTS seguranca.papel_empresa (
    papel      name NOT NULL PRIMARY KEY,
    empresa_id uuid NOT NULL
);
REVOKE ALL ON seguranca.papel_empresa FROM PUBLIC;

-- 3. Função que devolve a empresa de um papel (slides 16 e 20).
--    A política chama seguranca.empresa_do_papel(current_user): o papel em uso
--    é avaliado pelo próprio PostgreSQL, fora da função, e não pode ser
--    informado pelo cliente como uma variável de sessão.
--    SECURITY DEFINER: o comprador não lê a tabela de vínculo, só recebe a
--    empresa do papel que está usando.
--    A função só responde se o login real (session_user) puder assumir aquele
--    papel. Assim um login não descobre a empresa de outro, e o desenho serve
--    tanto para login direto quanto para pool de conexões com SET LOCAL ROLE.
--    search_path fixo para ninguém trocar os objetos que a função usa.
CREATE OR REPLACE FUNCTION seguranca.empresa_do_papel(p_papel name)
RETURNS uuid
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = pg_catalog, pg_temp
AS $$
    SELECT pe.empresa_id
      FROM seguranca.papel_empresa AS pe
      JOIN pg_catalog.pg_roles AS r ON r.rolname = pe.papel
     WHERE pe.papel = p_papel
       AND pg_catalog.pg_has_role(session_user, r.oid, 'SET')
$$;
REVOKE ALL ON FUNCTION seguranca.empresa_do_papel(name) FROM PUBLIC;

-- 4. Privilégio mínimo (slides 7 e 8): só o necessário, só em demanda.
GRANT USAGE ON SCHEMA seguranca TO portal_comprador;
GRANT EXECUTE ON FUNCTION seguranca.empresa_do_papel(name) TO portal_comprador;
GRANT USAGE ON SCHEMA public TO portal_comprador;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.demanda TO portal_comprador;

-- 5. RLS (slides 12, 13 e 15). FORCE sujeita também o dono da tabela.
ALTER TABLE public.demanda ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.demanda FORCE ROW LEVEL SECURITY;

-- No laboratório, o pool não pode usar o acesso direto da 021 entre duas
-- requisições. SET LOCAL ROLE passa a avaliar as políticas do comprador.
DROP POLICY IF EXISTS demanda_exigir_comprador_no_pool ON public.demanda;
CREATE POLICY demanda_exigir_comprador_no_pool ON public.demanda AS RESTRICTIVE
    USING (current_user <> 'svc_demanda') WITH CHECK (current_user <> 'svc_demanda');

-- 6. Políticas (slide 17): USING filtra o que se enxerga; WITH CHECK valida
--    o que se grava. Sem política aplicável, a linha é bloqueada.
DROP POLICY IF EXISTS demanda_comprador_select ON public.demanda;
DROP POLICY IF EXISTS demanda_comprador_insert ON public.demanda;
DROP POLICY IF EXISTS demanda_comprador_update ON public.demanda;
DROP POLICY IF EXISTS demanda_comprador_delete ON public.demanda;

CREATE POLICY demanda_comprador_select ON public.demanda
    FOR SELECT TO portal_comprador
    USING (comprador_id = seguranca.empresa_do_papel(current_user));

CREATE POLICY demanda_comprador_insert ON public.demanda
    FOR INSERT TO portal_comprador
    WITH CHECK (comprador_id = seguranca.empresa_do_papel(current_user));

CREATE POLICY demanda_comprador_update ON public.demanda
    FOR UPDATE TO portal_comprador
    USING (comprador_id = seguranca.empresa_do_papel(current_user))
    WITH CHECK (comprador_id = seguranca.empresa_do_papel(current_user));

CREATE POLICY demanda_comprador_delete ON public.demanda
    FOR DELETE TO portal_comprador
    USING (comprador_id = seguranca.empresa_do_papel(current_user));

COMMIT;
