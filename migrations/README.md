# Migrations de integração

O runner usa os caminhos dos arquivos SQL e seus checksums em `public.schema_migrations`. Os arquivos numerados permanecem neste diretório e são executados em ordem de nome após `01_estrutura.sql` e `02_carga_perfis.sql`. Mudanças futuras usam novos números. O script de criação do banco, a carga fictícia, a auditoria e os testes de aceitação têm pontos de entrada próprios.

| Versão | Schema ou contrato | Objeto e dependência |
| --- | --- | --- |
| 001 | `usuarios` | DDL do Identity, histórico EF, RLS e papéis de aplicação |
| 002 | `usuarios` | Provisionamento de usuário sobre a 001 |
| 003 | `usuarios` | Permissões de runtime e verificação das roles |
| 004 | `usuarios` | SELECT do histórico EF para inicialização de `svc_usuarios` |
| 005 | `pedidos` | Histórico, auditoria e eventos. Referencia `public.pedido` |
| 006 | `public` | Extensões `negociacao_detalhe`, `negociacao_lance` e `negociacao_proposta` usadas pelo adaptador de Negociação |
| 007 | `demanda` | Detalhe, ocorrências e eventos sobre `public.demanda` |
| 008 | `fornecimentos` | Oferta publicada, vínculo com fornecimento negociado e eventos processados |
| 009 | `pedidos` | Pedido temporário, com FKs para negociação e fornecimento do baseline |
| 010 | `logistica`, `transportadoras` | Extensões, frota, entregas e eventos. As FKs usam as tabelas centrais de frete |
| 011 | `mercado` | Compatibilidade provisória com o adaptador e o histórico Alembic do Mercado |
| 012 | `produtos` | Peso unitário por `public.produto.id`. Pedidos e Logística leem esse peso |
| 013 | `fornecimentos` | Leitura de `fornecimentos.oferta` por Produtos |
| 014 | `negociacao` | Reserva, participação no leilão e eventos. Complementa a 006 e referencia o baseline |
| 015 | `public` | Permissões concedidas ao papel `identity_app` para cadastro comercial. A revisão está na issue #27 |
| 016 | `usuarios` → `public` | Carga pontual dos tenants e perfis disponíveis no momento da execução. A projeção contínua está em discussão na #27 |
| 017 | `usuarios` | Retira INSERT e UPDATE de `svc_usuarios` em `service_account`. Verifica privilégios efetivos, inclusive de coluna e herdados (#28) |
| 018 | `public` | Retira os privilégios diretos atribuídos a `identity_app` pela 015. Os privilégios de `svc_usuarios` concedidos pelo kit dependem da revisão com a Infra (#27) |
| 019 | `fornecimentos` | Permite que `svc_negociacao` grave o vínculo com a oferta publicada. O adaptador precisa fazer a gravação na transação do fornecimento (#13 e #25) |
| 020 | `usuarios` | Aceita `empresa_atualizada`, mantém os cinco tópicos anteriores e registra `20261208101733_AddEmpresaAtualizadaTopic` no histórico do EF Core. Aplicar antes do deploy do Identity com `AUTO_MIGRATE=false` (#27 e #30) |

As três tabelas da 006 mantêm o nome qualificado exigido pelo adaptador. A 017 pode ser repetida pelo runner. A revisão das permissões do kit e a ativação da política de RLS em integração exigem ensaios com os papéis e adaptadores dos serviços. [Inventário de permissões](../auditoria/permissoes_public.sql)
