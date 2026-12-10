# Entrega do Banco de Dados do Portal B2B

Situação registrada em 9 de dezembro de 2026 para a apresentação de 10 de dezembro.

## O que entregamos

| Entrega | Resultado registrado |
| --- | --- |
| Modelo relacional | Implementamos o modelo-base no PostgreSQL, com 13 tabelas, 107 colunas, chaves UUID, regras de integridade, carga de perfis e consultas de validação. O ensaio original em PostgreSQL 17.6 registrou **49 de 50 critérios da versão 1.0**. [Resultado e matriz](../RESULTADO_VALIDACAO.md) |
| Banco de integração | As migrations **001–020** foram reproduzidas em banco isolado. O workflow oficial validou o SQL em PostgreSQL 17.6 e aplicou a 017–020 ao RDS de integração em 8/12. [Mapa de migrations](../migrations/README.md) · [Execução oficial](https://github.com/zzMaverick/BDSD/actions/runs/48123956801) |
| Permissões do Identity | A 017 retirou INSERT e UPDATE de `svc_usuarios` em `usuarios.service_account` e preservou a leitura de login. A 018 retirou as concessões diretas de `identity_app` em `public.empresa`, `public.empresa_perfil` e `public.perfil`. [#28](https://github.com/zzMaverick/BDSD/issues/28) · [#27](https://github.com/zzMaverick/BDSD/issues/27) |
| Vínculo de oferta | A 019 concedeu INSERT a `svc_negociacao` na tabela que liga a oferta publicada ao fornecimento negociado. Em teste SQL com os papéis de serviço, Negociação gravou o vínculo e Pedidos usou o vínculo para criar o pedido temporário. [Teste do fluxo](../ci/verificar_fluxo_sql.sql) · [Migration 019](../migrations/019_permitir_vinculo_oferta_negociacao.sql) |
| Evento de empresa | A 020 adicionou `empresa_atualizada` aos tópicos aceitos na outbox e registrou a versão esperada no histórico do EF Core. Após o deploy, o login `svc_usuarios` leu esse registro no RDS. A conferência de dados após o deploy encontrou 3 empresas, 4 vínculos de perfil e correspondência por UUID para todos os tenants então existentes. [Migration 020](../migrations/020_permitir_evento_empresa_na_outbox.sql) · [Deploy oficial](https://github.com/zzMaverick/BDSD/actions/runs/48123956801) |
| Validação SQL integrada | A suíte local passou nos **47 critérios executados pelo verificador SQL** com as migrations. A branch inclui verificações de privilégios, fluxo de oferta e pedido e um inventário reaproveitável do catálogo. [Evidência do ensaio](../seguranca_lab/evidencias/isolamento_demanda_integrada.txt) · [Verificação de privilégios](../ci/verificar_permissoes.sql) · [Inventário de permissões](permissoes_public.sql) |
| Isolamento de Demanda | Em PostgreSQL 17rc1 local, dois compradores reutilizaram a mesma conexão e só acessaram os próprios dados em `public.demanda`, `demanda.detalhe` e `demanda.ocorrencia`. O teste comprovou leitura e escrita permitidas, bloqueio de acesso cruzado e zero linhas sem comprador associado. [Teste reproduzível](../ci/verificar_rls_demanda.sql) · [Evidência](../seguranca_lab/evidencias/isolamento_demanda_integrada.txt) |
| Revisão do DR-BD-002 | Publicamos a versão 1.1 da especificação na `main`, com o RNF-002 e o CA-050 alinhados ao banco compartilhado e ao controle de acesso por serviço. [PR #32](https://github.com/zzMaverick/BDSD/pull/32) |
