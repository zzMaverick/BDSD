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
| Isolamento de Demanda | Em PostgreSQL 17rc1 local, dois compradores reutilizaram a mesma conexão e só acessaram os próprios dados em `public.demanda`, `demanda.detalhe` e `demanda.ocorrencia`. O teste comprovou leitura e escrita permitidas, bloqueio de acesso cruzado e zero linhas sem comprador associado. A ativação no RDS está pendente. [Teste reproduzível](../ci/verificar_rls_demanda.sql) · [Evidência](../seguranca_lab/evidencias/isolamento_demanda_integrada.txt) |

## O que falta para concluir a integração

| Frente | Responsáveis e próximo resultado esperado |
| --- | --- |
| Permissões no `public` | Os grupos confirmam quem lê e grava cada tabela. A Auth confirmou que seu runtime usa somente `usuarios`. Com a matriz acordada, a Infra ajusta o script de deploy e Banco e QA conferem os acessos permitidos e bloqueados depois da reaplicação. [#25](https://github.com/zzMaverick/BDSD/issues/25) · [#23](https://github.com/zzMaverick/BDSD/issues/23) |
| Isolamento de Demanda no RDS | Demanda associa o comprador autenticado a cada transação. Os outros serviços confirmam as leituras necessárias. Banco, Infra e QA provisionam os papéis e validam o fluxo com os serviços antes da ativação. [#23](https://github.com/zzMaverick/BDSD/issues/23) |
| Recuperação | Banco e Infra restauram uma cópia em ambiente separado e registram a conferência dos dados para o QA. [#23](https://github.com/zzMaverick/BDSD/issues/23) |
| RNF-002 e CA-050 | O PR #32 atualiza a especificação para o banco compartilhado com controle por serviço. Após incorporar a revisão documental, o QA pode fechar a #1 com o commit de referência. A validação da versão 1.1 depende da matriz de acesso aplicada e testada. [PR #32](https://github.com/zzMaverick/BDSD/pull/32) · [#1](https://github.com/zzMaverick/BDSD/issues/1) · [#23](https://github.com/zzMaverick/BDSD/issues/23) |

A confirmação da criação de empresas por evento veio de Fornecimentos. A publicação e o consumo de `empresa_atualizada` seguem com Identity, Fornecimentos e Infra. O DDL correspondente já está no RDS. Negociação ainda precisa gravar o vínculo no adaptador para Pedidos consumir, e os times de Logística e Transportadoras conduzem a validação do frete. O Mercado confirmou seu serviço pronto no RDS e encerrou a solicitação do schema. [#27](https://github.com/zzMaverick/BDSD/issues/27) · [#30](https://github.com/zzMaverick/BDSD/issues/30) · [Vínculo no adaptador](https://github.com/brunnoalexcson/portal-b2b-mercado-negociacao-pedidos/issues/56) · [Frete](https://github.com/zzMaverick/BDSD/issues/8) · [Confirmação do Mercado](https://github.com/zzMaverick/BDSD/issues/12#issuecomment-7571098523)
