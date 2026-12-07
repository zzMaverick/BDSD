-- PROVISÓRIA. Carga de teste: copia as empresas do Identity (usuarios.tenant) para public.empresa,
-- com o mesmo id, para destravar os testes de integração na AWS. Oferta, demanda, pedido e
-- transportadora gravam o empresa_id do token, que é o id de usuarios.tenant, com FK para
-- public.empresa, e nenhum serviço grava em public.empresa ainda (#3, #7, #10, #16).
-- Adaptada de davicalvarenga/Sistema-MicServ-SD, docs/banco/04-carga-teste-empresas.sql.
--
-- A gravação contínua de public.empresa é do Identity, dono do dado, e ainda não foi combinada.
-- Esta carga copia só os tenants que existem quando roda; o runner aplica o arquivo uma vez.
-- Para copiar empresas cadastradas depois, rode o arquivo de novo com o usuário administrador:
-- ele só insere o que falta e não altera nem duplica nada.
--
-- Para cada tenant que ainda não está em public.empresa:
-- 1. public.empresa: mesmo id, CNPJ, razão social (cortada em 150 caracteres) e situação.
--    email e senha_hash são obrigatórios e o tenant não tem nenhum dos dois (o login é do
--    Identity): recebem <tenant_id>@identity.invalid e '!IDENTITY_MANAGED!', que não serve de senha.
-- 2. public.empresa_perfil: BUYER vira COMPRADOR, SUPPLIER vira FORNECEDOR e CARRIER vira
--    TRANSPORTADORA. TENANT_ADMIN não é perfil de empresa.
-- 3. public.endereco principal, para quem ainda não tem: latitude e longitude do tenant. O tenant
--    não guarda cidade nem UF; Goiânia/GO é DADO DE TESTE (tipo = 'CARGA_TESTE') e pode não bater
--    com as coordenadas. Quem quiser o endereço real troca a linha CARGA_TESTE da própria empresa.
--
-- Só lê o schema usuarios; não cria gatilho nem objeto nele. tenant_scope tem RLS forçada, e
-- app.auth_flow libera a leitura só dentro desta transação.
--
-- Para desfazer (só enquanto nenhuma oferta, demanda ou pedido apontar para essas empresas):
--   DELETE FROM public.endereco WHERE tipo = 'CARGA_TESTE';
--   DELETE FROM public.empresa_perfil WHERE empresa_id IN
--       (SELECT id FROM public.empresa WHERE email LIKE '%@identity.invalid');
--   DELETE FROM public.empresa WHERE email LIKE '%@identity.invalid';
BEGIN;

SELECT pg_catalog.set_config('app.auth_flow', 'true', true);

-- 1. Empresas
INSERT INTO public.empresa (id, razao_social, cnpj, email, senha_hash, status)
SELECT t.id,
       left(btrim(t.legal_name), 150),
       t.cnpj,
       t.id::text || '@identity.invalid',
       '!IDENTITY_MANAGED!',
       CASE t.status WHEN 'SUSPENDED' THEN 'SUSPENSA' ELSE 'ATIVA' END
FROM usuarios.tenant t
ON CONFLICT DO NOTHING;

-- 2. Perfis
INSERT INTO public.empresa_perfil (empresa_id, perfil_id, ativo)
SELECT s.tenant_id, p.id, s.is_active
FROM usuarios.tenant_scope s
JOIN public.perfil p ON p.nome = CASE s.scope WHEN 'BUYER' THEN 'COMPRADOR'
                                              WHEN 'SUPPLIER' THEN 'FORNECEDOR'
                                              WHEN 'CARRIER' THEN 'TRANSPORTADORA' END
JOIN public.empresa e ON e.id = s.tenant_id
ON CONFLICT (empresa_id, perfil_id) DO NOTHING;

-- 3. Endereço principal (cidade e UF de teste)
INSERT INTO public.endereco (empresa_id, tipo, cidade, estado, latitude, longitude, principal)
SELECT t.id, 'CARGA_TESTE', 'Goiânia', 'GO', t.geo_lat, t.geo_lng, TRUE
FROM usuarios.tenant t
JOIN public.empresa e ON e.id = t.id
WHERE NOT EXISTS (SELECT 1 FROM public.endereco x WHERE x.empresa_id = t.id AND x.principal);

-- Tenant que não entrou (CNPJ já usado por outra empresa em public.empresa) aparece no log do deploy.
DO $$
DECLARE
    faltando integer;
BEGIN
    SELECT count(*) INTO faltando
    FROM usuarios.tenant t
    WHERE NOT EXISTS (SELECT 1 FROM public.empresa e WHERE e.id = t.id);
    IF faltando > 0 THEN
        RAISE NOTICE '% tenant(s) não entraram em public.empresa: CNPJ já usado por outra empresa.', faltando;
    END IF;
END $$;

SELECT pg_catalog.set_config('app.auth_flow', '', true);

COMMIT;
