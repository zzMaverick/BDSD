-- Executado após a massa fictícia do 03 no PostgreSQL descartável do CI.
BEGIN;

SET LOCAL ROLE svc_usuarios;
DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM usuarios."__EFMigrationsHistory"
        WHERE migration_id = '20261208101733_AddEmpresaAtualizadaTopic'
          AND product_version = '10.0.13'
    ) THEN
        RAISE EXCEPTION 'O Identity não encontra a migration EF da #30.';
    END IF;
END
$$;

SET LOCAL ROLE identity_app;

INSERT INTO usuarios.outbox_message (id, topic, partition_key, headers, payload, created_at)
SELECT gen_random_uuid(), topico, '10000000-0000-4000-8000-000000000001', '{}', '{}', now()
FROM unnest(ARRAY[
    'empresa_cadastrada', 'tenant_bloqueado', 'usuario_bloqueado',
    'sessao_comprometida', 'usuario_cadastrado', 'empresa_atualizada'
]) AS evento(topico);

DO $$
DECLARE
    restricao text;
BEGIN
    BEGIN
        INSERT INTO usuarios.outbox_message (id, topic, partition_key, headers, payload, created_at)
        VALUES (gen_random_uuid(), 'topico_fora_do_contrato',
            '10000000-0000-4000-8000-000000000001', '{}', '{}', now());
        RAISE EXCEPTION 'A outbox aceitou um tópico fora do contrato.';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS restricao = CONSTRAINT_NAME;
        IF restricao <> 'ck_outbox_message_topic' THEN
            RAISE;
        END IF;
    END;
END
$$;

RESET ROLE;

-- O kit da Infra fornece este acesso ao public. A concessão aqui expira no rollback.
GRANT SELECT, INSERT ON public.fornecimento TO svc_negociacao;

SET LOCAL ROLE svc_fornecimentos;
INSERT INTO fornecimentos.oferta (id, fornecedor_id, produto_id, preco_unitario, quantidade)
VALUES ('b0000000-0000-4000-8000-000000000001',
    '10000000-0000-4000-8000-000000000002',
    '40000000-0000-4000-8000-000000000001', 10.1234, 100);

SET LOCAL ROLE svc_negociacao;
WITH fornecimento AS (
    INSERT INTO public.fornecimento
        (negociacao_id, fornecedor_id, produto_id, preco_unitario, quantidade_disponivel)
    VALUES ('50000000-0000-4000-8000-000000000001',
        '10000000-0000-4000-8000-000000000002',
        '40000000-0000-4000-8000-000000000001', 10.1234, 100)
    RETURNING id, negociacao_id
)
SELECT id AS fornecimento_id, negociacao_id FROM fornecimento \gset

-- O gatilho da 008 consulta o fornecimento em outro comando da transação.
INSERT INTO fornecimentos.fornecimento_oferta (fornecimento_id, oferta_id, negociacao_id)
VALUES (:'fornecimento_id', 'b0000000-0000-4000-8000-000000000001', :'negociacao_id');

SET LOCAL ROLE svc_pedidos;
INSERT INTO pedidos.pedido_temporario
    (negociacao_id, fornecimento_id, quantidade, reserva_situacao, correlation_id)
VALUES (:'negociacao_id', (
    SELECT fornecimento_id FROM fornecimentos.fornecimento_oferta
    WHERE oferta_id = 'b0000000-0000-4000-8000-000000000001'
      AND negociacao_id = :'negociacao_id'
), 5, 'PENDENTE', 'ci-vinculo-oferta');

ROLLBACK;
