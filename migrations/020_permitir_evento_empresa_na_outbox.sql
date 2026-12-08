-- BDSD #27. Habilita o tópico do EV-06 na outbox existente do Identity.
BEGIN;

SET LOCAL lock_timeout = '5s';

ALTER TABLE usuarios.outbox_message
    DROP CONSTRAINT ck_outbox_message_topic,
    ADD CONSTRAINT ck_outbox_message_topic CHECK (topic IN (
        'empresa_cadastrada',
        'tenant_bloqueado',
        'usuario_bloqueado',
        'sessao_comprometida',
        'usuario_cadastrado',
        'empresa_atualizada'
    ));

COMMIT;
