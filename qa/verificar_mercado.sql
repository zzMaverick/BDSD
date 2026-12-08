\ir confirmar_banco_local.sql

BEGIN;

-- O kit da Infra já permite estas leituras. A concessão do ensaio expira no rollback.
GRANT SELECT ON public.produto, public.fornecimento, public.endereco TO svc_mercado;

UPDATE public.produto
SET unidade_medida = 'KG'
WHERE id = '40000000-0000-4000-8000-000000000001';

INSERT INTO fornecimentos.oferta (id, fornecedor_id, produto_id, preco_unitario, quantidade)
VALUES ('c0000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '40000000-0000-4000-8000-000000000001', 10.1234, 100);

INSERT INTO fornecimentos.fornecimento_oferta (fornecimento_id, oferta_id, negociacao_id)
VALUES ('60000000-0000-4000-8000-000000000001',
    'c0000000-0000-4000-8000-000000000001',
    '50000000-0000-4000-8000-000000000001');

SET LOCAL ROLE svc_mercado;

INSERT INTO mercado.produto (produto_id, nome, unidade, atualizado_em)
VALUES ('40000000-0000-4000-8000-000000000001', 'Nome anterior', 'KG', '2026-01-01 12:00Z');

INSERT INTO mercado.oferta (
    fornecimento_id, fornecedor_id, produto_id, unidade, preco, quantidade_disponivel,
    origem, criada_em, dados_atualizados_em, estoque_atualizado_em
) VALUES (
    '60000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000002',
    '40000000-0000-4000-8000-000000000001', 'KG', 9.50, 40.25,
    '{"cidade":"Goiânia","uf":"GO"}', '2026-01-01 11:00Z', '2026-01-01 12:00Z', '2026-01-01 13:00Z'
);

-- Reproduz as fontes usadas pelas leituras do adaptador híbrido.
DO $$
DECLARE
    produto record;
    oferta record;
BEGIN
    SELECT p.nome, p.unidade_medida, m.atualizado_em INTO STRICT produto
    FROM public.produto p
    LEFT JOIN mercado.produto m ON m.produto_id = p.id::text
    WHERE p.id = '40000000-0000-4000-8000-000000000001';

    IF produto.nome IS DISTINCT FROM 'Produto de demonstração'
        OR produto.unidade_medida IS DISTINCT FROM 'KG'
        OR produto.atualizado_em IS DISTINCT FROM timestamptz '2026-01-01 12:00Z' THEN
        RAISE EXCEPTION 'A leitura do produto perdeu o cadastro central ou a versão do evento.';
    END IF;

    SELECT f.preco_unitario, CASE WHEN f.ativo THEN f.quantidade_disponivel ELSE 0 END AS estoque,
           m.origem, m.criada_em, m.dados_atualizados_em, m.estoque_atualizado_em,
           v.oferta_id, m.quantidade_disponivel AS estoque_no_evento INTO STRICT oferta
    FROM public.fornecimento f
    LEFT JOIN mercado.oferta m ON m.fornecimento_id = f.id::text
    JOIN fornecimentos.fornecimento_oferta v ON v.fornecimento_id = f.id
    WHERE f.id = '60000000-0000-4000-8000-000000000001';

    IF oferta.preco_unitario IS DISTINCT FROM 10.1234
        OR oferta.estoque IS DISTINCT FROM 100
        OR oferta.origem IS DISTINCT FROM '{"cidade":"Goiânia","uf":"GO"}'::jsonb
        OR oferta.criada_em IS DISTINCT FROM timestamptz '2026-01-01 11:00Z'
        OR oferta.dados_atualizados_em IS DISTINCT FROM timestamptz '2026-01-01 12:00Z'
        OR oferta.estoque_atualizado_em IS DISTINCT FROM timestamptz '2026-01-01 13:00Z'
        OR oferta.oferta_id IS DISTINCT FROM uuid 'c0000000-0000-4000-8000-000000000001'
        OR oferta.estoque_no_evento IS DISTINCT FROM 40.25 THEN
        RAISE EXCEPTION 'A leitura perdeu preço, estoque, identidade ou atributos do evento.';
    END IF;
END
$$;

SELECT 'Mercado: cadastro central e dados do evento preservados. Os IDs de oferta e fornecimento são distintos.' AS resultado;
ROLLBACK;
