-- Complemento da política de public.demanda para a instalação com a migration 007.
BEGIN;

GRANT USAGE ON SCHEMA demanda TO portal_comprador;
ALTER TABLE demanda.detalhe ENABLE ROW LEVEL SECURITY;
ALTER TABLE demanda.detalhe FORCE ROW LEVEL SECURITY;
ALTER TABLE demanda.ocorrencia ENABLE ROW LEVEL SECURITY;
ALTER TABLE demanda.ocorrencia FORCE ROW LEVEL SECURITY;

-- FOR ALL usa a mesma condição de USING como WITH CHECK na inclusão e alteração.
DROP POLICY IF EXISTS detalhe_do_comprador ON demanda.detalhe;
CREATE POLICY detalhe_do_comprador ON demanda.detalhe TO portal_comprador
    USING (EXISTS (
        SELECT FROM public.demanda AS d
        WHERE d.id = detalhe.demanda_id
          AND d.comprador_id = seguranca.empresa_do_papel(current_user)
    ));

DROP POLICY IF EXISTS ocorrencia_do_comprador ON demanda.ocorrencia;
CREATE POLICY ocorrencia_do_comprador ON demanda.ocorrencia TO portal_comprador
    USING (EXISTS (
        SELECT FROM public.demanda AS d
        WHERE d.id = ocorrencia.demanda_id
          AND d.comprador_id = seguranca.empresa_do_papel(current_user)
    ));

GRANT SELECT, INSERT, UPDATE, DELETE ON demanda.detalhe TO portal_comprador;
-- O contrato de recorrência consulta e registra slots. O histórico é preservado.
GRANT SELECT, INSERT ON demanda.ocorrencia TO portal_comprador;

COMMIT;
