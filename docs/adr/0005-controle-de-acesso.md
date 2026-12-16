# ADR-0005: Controle de acesso em três camadas, com RLS testado no Desktop

- **Data:** 2026-12-11
- **Status:** aceita (aprovada pelo Joao em 2026-12-11)

## Contexto
O case precisa mostrar controle de acesso por usuário (quem vê quais dados), mas usa apenas o Power BI Desktop gratuito. Na licença gratuita não há compartilhamento, e o RLS/OLS do modelo só é imposto no serviço do Power BI, para quem tem acesso de leitura (Viewer). Quem recebe o arquivo do relatório abre o modelo inteiro. O modelo está em modo Import (ADR-0004), então a segurança do banco vale para a carga, não para o leitor do relatório.

## Alternativas consideradas
| Alternativa | Prós | Contras | Custo |
|---|---|---|---|
| RLS/OLS no modelo, criado e testado no Desktop com "Exibir como" | Mostra a técnica completa, versionada no PBIP; pronto para publicar | Não é imposto a terceiros sem publicação | Zero |
| RLS no Azure SQL + DirectQuery com conta Entra de cada usuário | Imposto de verdade mesmo na licença gratuita | Consome a cota gratuita do banco a cada interação; contraria o ADR-0004 | Zero de licença |
| Um modelo/arquivo por público (parâmetro na carga) | Simples; indicado pela Microsoft para poucos filtros estáticos | Conteúdo duplicado; não escala | Zero |
| Power BI Pro | RLS/OLS imposto no serviço, com grupos Entra | Licença para autor e para cada leitor | US$ 14/usuário/mês |
| Premium Per User | Igual ao Pro, com recursos de capacidade | Idem, mais caro | US$ 24/usuário/mês |
| Capacidade Fabric F64+ | Leitores com licença gratuita | Fora da escala do case | Capacidade dedicada |

## Decisão
Implementar três camadas: (1) Azure RBAC com menor privilégio e identidade gerenciada; (2) Azure SQL com autenticação Microsoft Entra, papel de leitura restrito ao schema `gold` e uma política de RLS de demonstração; (3) papéis de RLS (estático e dinâmico com `USERPRINCIPALNAME()`) e OLS no modelo semântico, testados no Desktop com "Exibir como". A validação no serviço com Pro ou avaliação gratuita fica como opcional (história S-10).

## Consequências
- O case demonstra a técnica e deixa explícito que a imposição a terceiros exige Pro, PPU ou capacidade.
- A tabela de mapeamento usuário x estado passa a fazer parte do schema `gold` e do modelo.
- Regras: um papel por usuário, filtro em dimensões, sem `LOOKUPVALUE`, vazio para usuário desconhecido, grupos Entra em vez de pessoas.
- Monitorar: desempenho com RLS (Performance Analyzer) e consumo da cota do banco se o caminho DirectQuery for demonstrado.

Fontes (consultadas em 11/12/2026):
- https://learn.microsoft.com/en-us/fabric/security/service-admin-row-level-security
- https://learn.microsoft.com/en-us/power-bi/guidance/rls-guidance
- https://learn.microsoft.com/en-us/fabric/security/service-admin-object-level-security
- https://learn.microsoft.com/en-us/sql/relational-databases/security/row-level-security
- https://learn.microsoft.com/en-us/power-bi/fundamentals/service-features-license-type
- https://www.microsoft.com/en-us/power-platform/products/power-bi/pricing
