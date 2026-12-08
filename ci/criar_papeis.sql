-- Papéis sem senha para o PostgreSQL descartável do CI.
CREATE ROLE portal_ddl NOLOGIN;
CREATE ROLE svc_usuarios LOGIN;
CREATE ROLE svc_produtos LOGIN;
CREATE ROLE svc_fornecimentos LOGIN;
CREATE ROLE svc_demanda LOGIN;
CREATE ROLE svc_mercado LOGIN;
CREATE ROLE svc_negociacao LOGIN;
CREATE ROLE svc_pedidos LOGIN;
CREATE ROLE svc_logistica LOGIN;
CREATE ROLE svc_transportadoras LOGIN;
