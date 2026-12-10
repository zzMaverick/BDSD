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
| 021 | `public` | [RLS por serviço](021_rls_public_por_servico.sql) nas 16 tabelas de negócio. Aplica a [matriz da #25](https://github.com/zzMaverick/BDSD/issues/25) e a [decisão de cadastro da #27](https://github.com/zzMaverick/BDSD/issues/27#issuecomment-7572344442) |

## Implantação da 021

Consulte os [patches de Infra e Produtos e os testes da #25](../integracao/rls-021/README.md) antes de aplicar a migration.

Aplique uma vez após a 020, como proprietário das tabelas, com os nove logins de serviço provisionados. O SQL não cria credenciais. Se a base estiver sem logins, as políticas são criadas e os privilégios dos papéis ausentes precisam ser concedidos depois. A transação aborta se encontrar políticas preexistentes nas tabelas ou um serviço capaz de ignorar RLS. O proprietário mantém acesso para cargas e manutenção. A tabela de controle do runner fica fora do escopo.

1. **Infra.** Antes da 021, ajuste `database/permissions/01_roles_e_permissoes.sql` para pular as tabelas com RLS no GRANT geral. Reaplicá-lo não anula as políticas de linha, mas amplia as permissões de coluna. Por exemplo, Logística só precisa de id, nomes e telefone de empresa. Sem esse ajuste, volta a ler também `senha_hash`.
2. **Produtos.** Coordene a 021 com a atualização do adaptador e reinicie as instâncias de Produtos após a migration. O código precisa usar `public.produto_tem_movimentacao(p.id)` no lugar das consultas diretas a fornecimento, demanda, pedido e processo de negociação. A função devolve somente um booleano. Mantenha a consulta de oferta da 013. Durante a troca, suspenda as requisições de Produtos para evitar leituras incompletas pelo adaptador antigo.
3. **Validação.** Rode [os testes por serviço](../ci/verificar_rls_public.sql) depois do 03 em banco descartável. O teste repete os casos após simular os GRANTs da Infra e desfaz as alterações. Em integração, use o [inventário somente leitura](../auditoria/permissoes_public.sql). Os privilégios do catálogo são a primeira verificação. A visibilidade das linhas depende também das políticas.

### Decisões de acesso

- Fornecimentos consome o evento de empresa, insere empresa e vínculos de perfil e lê a carga fixa de perfis. A 018 continua válida. A 019 já concede a Negociação o vínculo entre fornecimento e oferta.
- Fornecimentos cria a origem principal e completa cidade e UF de um cadastro incompleto. Mercado e Pedidos leem a origem. Pedidos insere endereços de entrega. Logística insere endereços de coleta e entrega com coordenadas. Esses dois serviços não alteram o principal.
- Transportadoras cadastra a transportadora e emite cotações. Logística cria solicitações e só altera o status de solicitações e cotações. A matriz completa de leitura e escrita está no bloco `VALUES` da migration.
- O acesso de `svc_demanda` é por serviço. O isolamento por comprador permanece no laboratório e exige que o serviço assuma o papel de cada empresa por transação. O laboratório bloqueia a leitura pelo login do pool entre duas requisições.
