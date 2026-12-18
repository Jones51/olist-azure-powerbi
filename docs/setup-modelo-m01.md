# M-01: importar o schema gold no Power BI e salvar em PBIP

**Critério de aceite:** o projeto abre do zero a partir do repositório, em modo Import.

Esta é a primeira história do Épico 4. Ela é feita à mão, sem IA: o Power BI Desktop precisa criar o projeto e a conexão. A partir da M-02 o Claude passa a alterar o modelo pelo MCP.

**Custo esperado:** zero. A importação consome alguns segundos da cota gratuita do Azure SQL e o Power BI Desktop é gratuito.

**Tempo:** cerca de 15 minutos. Se o banco estiver pausado, a primeira conexão demora até um minuto para acordá-lo.

## O que será criado

| Item | Nome | Onde |
|---|---|---|
| Projeto do Power BI | `OlistAnalytics.pbip` | `powerbi\` |
| Modelo semântico (TMDL) | `OlistAnalytics.SemanticModel\` | `powerbi\` |
| Relatório (PBIR) | `OlistAnalytics.Report\` | `powerbi\` |

Tabelas importadas (10), com o nome que cada uma terá no modelo:

| Tabela no banco | Nome no modelo | Linhas esperadas |
|---|---|---|
| `gold.dim_date` | `Date` | 1.096 |
| `gold.dim_customer` | `Customer` | 96.096 |
| `gold.dim_product` | `Product` | 32.951 |
| `gold.dim_seller` | `Seller` | 3.095 |
| `gold.dim_geography` | `Geography` | 19.177 |
| `gold.fact_orders` | `Orders` | 99.441 |
| `gold.fact_order_items` | `Order Items` | 112.650 |
| `gold.fact_payments` | `Payments` | 103.886 |
| `gold.fact_reviews` | `Reviews` | 99.224 |
| `gold.monthly_indicators` | `Monthly Indicators` | 36 |

A view `gold.vw_order_keys` **não** entra: ela só serve para a carga dentro do banco.

> **Por que nomes diferentes do banco?** No banco, `dim_` e `fact_` ajudam quem escreve SQL. No modelo semântico, quem lê é o usuário do relatório, e a prática recomendada é usar nomes de negócio, sem prefixo técnico. As colunas continuam com o nome do banco por enquanto; elas são organizadas em lote na M-07. Se você preferir manter `dim_date`, `fact_orders` e os demais, pule o passo 4 e me avise.

---

## Passo 1. Preparar o Power BI Desktop

1. Abra o Power BI Desktop com um arquivo em branco.
2. **Arquivo** > **Opções e configurações** > **Opções**.
3. Em **Global** > **Recursos de visualização**: se aparecerem na lista, marque **Armazenar o modelo semântico usando o formato TMDL** e **Armazenar relatórios usando o formato de metadados aprimorado (PBIR)**. Nas versões mais recentes eles podem já ser o padrão e não aparecer. Se marcar algum, o Desktop pede para reiniciar.
4. Em **Arquivo atual** > **Carregamento de dados**:
   - Desmarque **Data/hora automática**. O modelo tem a própria tabela de datas, e essa opção cria tabelas ocultas que engordam o arquivo.
   - Em **Relações**, desmarque **Detectar automaticamente novas relações após os dados serem carregados**. As relações serão criadas de forma controlada na M-02.
5. **OK**.

## Passo 2. Conectar no Azure SQL

1. **Página Inicial** > **Obter dados** > **Banco de Dados SQL do Azure**.
2. Servidor: `sql-olist-dev-01.database.windows.net`
3. Banco de dados: `sqldb-olist`
4. Modo de Conectividade de Dados: **Importar**.
5. **OK**. Se pedir credenciais, use a mesma forma que funcionou na F-05. Com login SQL, é a aba **Banco de dados**.

A senha fica guardada no Windows, nas credenciais do Power BI. Ela não vai para os arquivos do projeto nem para o Git.

## Passo 3. Escolher as tabelas

1. No **Navegador**, marque **Selecionar vários itens**.
2. Marque as 10 tabelas do schema `gold` listadas acima. Não marque `gold.vw_order_keys` nem nada de `stg` ou `core`.
3. Clique em **Transformar Dados** (e não em Carregar), para renomear antes de carregar.

## Passo 4. Renomear as consultas

No Power Query, as consultas chegam com nomes como `gold dim_date`. No painel **Consultas**, à esquerda, dê dois cliques em cada uma e renomeie conforme a coluna "Nome no modelo" da tabela acima.

Não aplique nenhuma outra transformação. Tipos, limpeza e chaves já vêm prontos da camada gold, e manter o Power Query vazio é parte do desenho: a regra de negócio fica em um lugar só, o banco.

Depois clique em **Fechar e Aplicar**. A carga leva menos de um minuto.

## Passo 5. Conferir a carga

1. Abra a **Exibição de tabela** (ícone de grade, à esquerda).
2. Clique em cada tabela e veja a contagem no rodapé ("Tabela: Orders (99.441 linhas)"). Compare com a coluna "Linhas esperadas".
3. Abra a **Exibição de modelo**: as 10 tabelas devem aparecer **sem nenhuma linha de relação** entre elas. Se aparecer alguma, apague. Elas voltam na M-02.

## Passo 6. Salvar como projeto

1. **Arquivo** > **Salvar como** > navegue até a pasta `powerbi` do projeto.
2. Em **Tipo**, escolha **Arquivos de projeto do Power BI (\*.pbip)**.
3. Nome: `OlistAnalytics`. **Salvar**.

A pasta deve ficar assim:

```
powerbi\
├── OlistAnalytics.pbip
├── OlistAnalytics.Report\
├── OlistAnalytics.SemanticModel\
│   └── definition\          arquivos .tmdl, um por tabela
└── themes\
```

Se dentro de `OlistAnalytics.SemanticModel` aparecer um único `model.bim` em vez da pasta `definition`, o formato TMDL não está ativo. Volte ao passo 1, item 3, e salve de novo.

## Passo 7. Testar o critério de aceite

1. Feche o Power BI Desktop.
2. Abra `powerbi\OlistAnalytics.pbip` com dois cliques.
3. As 10 tabelas devem aparecer com os dados. Clique em **Atualizar** na Página Inicial e confirme que termina sem erro.

## Passo 8. Fechar

No terminal, na pasta do projeto:

```
git status
```

Devem aparecer como novos o `.pbip` e as duas pastas. O arquivo `cache.abf`, que guarda os dados importados, **não** pode aparecer: o `.gitignore` já o exclui, e é isso que mantém os dados fora do repositório.

Me avise quando chegar aqui. Eu reviso os arquivos TMDL gerados, faço o commit e você dá o `git push`.

- [ ] 10 tabelas importadas, com as contagens esperadas.
- [ ] Nenhuma relação criada automaticamente.
- [ ] Projeto salvo em `powerbi\OlistAnalytics.pbip`, com modelo em TMDL.
- [ ] Projeto reabre e atualiza sem erro.

## Se der erro

| Erro | Causa provável | O que fazer |
|---|---|---|
| A conexão demora e depois falha por tempo esgotado | Banco pausado, acordando | Espere um minuto e tente de novo |
| `Cannot open server ... requested by the login. Client with IP address ... is not allowed` | Seu IP mudou e o firewall do servidor não o conhece | Portal > `sql-olist-dev-01` > Rede > **Adicionar o endereço IPv4 do cliente** > Salvar |
| O schema `gold` não aparece no Navegador | Conectou no banco `master` | Refaça a conexão informando `sqldb-olist` no campo Banco de dados |
| O Desktop usa uma credencial antiga e falha | Credencial salva de outra tentativa | Arquivo > Opções e configurações > Configurações da fonte de dados > selecione o servidor > Limpar Permissões |
| Não existe a opção `.pbip` em Salvar como | Versão antiga do Desktop | Atualize o Power BI Desktop pela Microsoft Store |

## Próximas histórias

- **M-02:** o Claude cria as relações do modelo estrela e marca `Date` como tabela de datas, pelo MCP, com o projeto aberto no Desktop.
- **M-03:** medidas base (receita, pedidos, ticket médio, frete, prazo, atraso, nota média), cada uma validada contra o `gold`.
