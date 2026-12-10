BEGIN READ ONLY;

DO $$
DECLARE
    acesso record;
BEGIN
    FOR acesso IN
        SELECT * FROM (VALUES
            ('svc_usuarios', 'usuarios', 'user_account'),
            ('svc_produtos', 'produtos', 'produto_detalhe'),
            ('svc_fornecimentos', 'fornecimentos', 'oferta'),
            ('svc_demanda', 'demanda', 'detalhe'),
            ('svc_mercado', 'mercado', 'produto'),
            ('svc_negociacao', 'negociacao', 'negociacao'),
            ('svc_pedidos', 'pedidos', 'pedido_temporario'),
            ('svc_logistica', 'logistica', 'entrega'),
            ('svc_transportadoras', 'transportadoras', 'viagem')
        ) AS esperado(papel, esquema, tabela)
    LOOP
        IF NOT has_schema_privilege(acesso.papel, acesso.esquema, 'USAGE')
            OR NOT has_table_privilege(acesso.papel, format('%I.%I', acesso.esquema, acesso.tabela), 'SELECT')
            OR NOT has_table_privilege(acesso.papel, format('%I.%I', acesso.esquema, acesso.tabela), 'INSERT')
            OR has_schema_privilege(acesso.papel, acesso.esquema, 'CREATE') THEN
            RAISE EXCEPTION 'Privilégios de runtime incorretos em %.% para %',
                acesso.esquema, acesso.tabela, acesso.papel;
        END IF;
    END LOOP;

    IF has_schema_privilege('svc_logistica', 'pedidos', 'USAGE')
        OR has_table_privilege('svc_logistica', 'pedidos.pedido_temporario', 'SELECT') THEN
        RAISE EXCEPTION 'A Logística consegue ler tabelas internas de Pedidos.';
    END IF;

    IF NOT has_table_privilege('svc_usuarios', 'usuarios."__EFMigrationsHistory"', 'SELECT') THEN
        RAISE EXCEPTION 'O login do Identity perdeu a leitura do histórico do EF Core.';
    END IF;

    IF NOT has_table_privilege('svc_usuarios', 'usuarios.service_account', 'SELECT')
        OR NOT has_table_privilege('identity_app', 'usuarios.service_account', 'SELECT')
        OR has_any_column_privilege('svc_usuarios', 'usuarios.service_account', 'INSERT')
        OR has_any_column_privilege('svc_usuarios', 'usuarios.service_account', 'UPDATE')
        OR has_any_column_privilege('identity_app', 'usuarios.service_account', 'INSERT')
        OR has_any_column_privilege('identity_app', 'usuarios.service_account', 'UPDATE') THEN
        RAISE EXCEPTION 'Privilégios efetivos de usuarios.service_account divergentes da #28.';
    END IF;

    IF has_table_privilege('identity_app', 'public.empresa', 'SELECT, INSERT, UPDATE')
        OR has_table_privilege('identity_app', 'public.empresa_perfil', 'SELECT, INSERT, UPDATE')
        OR has_table_privilege('identity_app', 'public.perfil', 'SELECT') THEN
        RAISE EXCEPTION 'O papel identity_app manteve privilégios da migration 015.';
    END IF;

    IF NOT has_table_privilege('svc_negociacao', 'fornecimentos.fornecimento_oferta', 'SELECT')
        OR NOT has_table_privilege('svc_negociacao', 'fornecimentos.fornecimento_oferta', 'INSERT')
        OR has_table_privilege('svc_negociacao', 'fornecimentos.fornecimento_oferta', 'UPDATE, DELETE')
        OR NOT has_table_privilege('svc_pedidos', 'fornecimentos.fornecimento_oferta', 'SELECT') THEN
        RAISE EXCEPTION 'Privilégios do vínculo oferta–fornecimento divergentes da #25.';
    END IF;
END
$$;

ROLLBACK;
