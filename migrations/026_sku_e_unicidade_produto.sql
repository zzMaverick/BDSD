-- Issue: SKU e prevenção de produtos duplicados no catálogo.
-- O nome continua sendo armazenado como informado; o índice aplica a normalização
-- somente para comparar: caixa baixa, espaços externos removidos e espaços internos
-- consecutivos reduzidos a um espaço.
BEGIN;

LOCK TABLE public.produto IN ACCESS EXCLUSIVE MODE;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM public.produto
        WHERE nome ~ '^[[:space:]]*$'
    ) THEN
        RAISE EXCEPTION
            'Migration 026 abortada: o catálogo contém nomes de produto vazios ou somente com espaços.';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM public.produto
        GROUP BY lower(btrim(regexp_replace(nome, '[[:space:]]+', ' ', 'g')))
        HAVING count(*) > 1
    ) THEN
        RAISE EXCEPTION
            'Migration 026 abortada: há produtos com nomes iguais após normalização de caixa e espaços. Consolide os registros preservando as referências e reaplique a migration.';
    END IF;
END
$$;

ALTER TABLE public.produto
    ADD COLUMN sku VARCHAR(64),
    ADD CONSTRAINT ck_produto_nome_nao_vazio
        CHECK (nome !~ '^[[:space:]]*$'),
    ADD CONSTRAINT ck_produto_sku_nao_vazio
        CHECK (sku IS NULL OR (sku <> '' AND sku = btrim(sku)));

CREATE UNIQUE INDEX uq_produto_nome_normalizado
    ON public.produto (
        lower(btrim(regexp_replace(nome, '[[:space:]]+', ' ', 'g')))
    );

CREATE UNIQUE INDEX uq_produto_sku_normalizado
    ON public.produto (upper(btrim(sku)))
    WHERE sku IS NOT NULL;

COMMENT ON COLUMN public.produto.sku IS
    'SKU opcional do catálogo; valores informados são únicos sem distinção de maiúsculas/minúsculas.';

COMMENT ON INDEX public.uq_produto_nome_normalizado IS
    'Impede nomes de produto repetidos após normalizar caixa e sequências de espaços em branco.';

COMMENT ON INDEX public.uq_produto_sku_normalizado IS
    'Impede SKUs repetidos sem distinção de maiúsculas/minúsculas.';

COMMIT;
