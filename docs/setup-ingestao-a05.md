# Guia A-05: carga das tabelas de staging

**Critério de aceite:** uma tabela `stg` por arquivo, com data de carga e arquivo de origem, sem etapa manual.

Nesta história o Data Factory copia os 9 CSVs da Olist e os 2 JSON do Banco Central do Data Lake para o schema `stg` do Azure SQL. São dois pipelines, cada um com um laço que repete a mesma cópia para uma lista de arquivos.

**Custo esperado:** de US$ 0,20 a US$ 0,40 por carga completa (11 cópias de 1 a 3 minutos). É a etapa mais cara do projeto, então evite rodar várias vezes sem necessidade. A carga também consome parte da cota gratuita do banco; confira o saldo depois.

Arquivos de apoio já no projeto:

| Arquivo | O que faz |
|---|---|
| `sql\00_setup\003_permissao_adf_stg.sql` | Deixa o Data Factory limpar as tabelas `stg` |
| `sql\stg\110_stg_olist.sql` | Cria as 9 tabelas da Olist |
| `sql\stg\120_stg_bcb.sql` | Cria a tabela das séries do Banco Central |
| `sql\quality\900_confere_stg.sql` | Confere as contagens depois da carga |

## Decisões de desenho

1. **Tudo como texto em `stg`.** Todas as colunas são `NVARCHAR`. A cópia nunca falha por tipo, e os problemas de dados aparecem em `core`, onde são tratados e documentados.
2. **Mesmos nomes de coluna do CSV.** Assim o Data Factory liga origem e destino pelo nome, sem mapeamento manual. É o que permite um pipeline só para os 9 arquivos.
3. **Duas colunas de controle em toda tabela:** `_source_file` (caminho do arquivo no Data Lake, preenchido pelo pipeline) e `_load_date` (data e hora da carga, preenchida pelo banco).
4. **Carga completa a cada execução.** O pipeline limpa a tabela e grava tudo de novo. O dataset é estático, então carga incremental não se justifica.

---

## Passo 1. Preparar o banco

No VS Code, conectado em `sqldb-olist` com o login SQL de administrador, rode nesta ordem:

1. `sql\00_setup\003_permissao_adf_stg.sql`
2. `sql\stg\110_stg_olist.sql`
3. `sql\stg\120_stg_bcb.sql`

Confira com:

```sql
SELECT t.name FROM sys.tables t JOIN sys.schemas s ON s.schema_id = t.schema_id
WHERE s.name = 'stg' ORDER BY t.name;
```

Devem aparecer 11 tabelas: as 9 `olist_*`, a `bcb_sgs` e a `poc_pedidos`. Desconecte ao terminar.

Se preferir o editor de consultas do portal, apague as linhas `GO` antes de executar.

## Passo 2. Conjuntos de dados genéricos

No estúdio do Data Factory, crie três conjuntos de dados.

> **Ordem que evita erro.** Na tela de criação, deixe pasta, arquivo e tabela **em branco** e escolha **Importar esquema: Nenhum**. Depois de clicar em OK, crie os parâmetros na aba **Parâmetros** e só então preencha as expressões `@dataset()...` na aba **Conexão**, com "Adicionar conteúdo dinâmico". Se a expressão for digitada na tela de criação com o esquema em "Da conexão/repositório", aparece "Falha na importação do esquema: ... property 'arquivo' doesn't exist", porque o parâmetro ainda não existe. A aba Esquema desses conjuntos fica vazia, e isso é esperado.

**`ds_adls_landing_csv`** (Azure Data Lake Storage Gen2 > **DelimitedText**)

- Linked service: `ls_adls_olist`. Marque **Primeira linha como cabeçalho**. Importar esquema: **Nenhum**.
- Parâmetros: `pasta` e `arquivo` (Cadeia de caracteres).
- Caminho: `landing` / `@dataset().pasta` / `@dataset().arquivo`
- Aba **Conexão**: delimitador de coluna **Vírgula**, caractere de aspas **Aspas duplas (")** e **caractere de escape: Aspas duplas (")**. O padrão do escape é a barra invertida, e com ele o arquivo de avaliações é lido errado.

**`ds_adls_landing_json`** (Azure Data Lake Storage Gen2 > **JSON**)

- Linked service: `ls_adls_olist`. Importar esquema: **Nenhum**.
- Parâmetros: `pasta` e `arquivo`.
- Caminho: `landing` / `@dataset().pasta` / `@dataset().arquivo`

**`ds_sql_stg_tabela`** (Banco de Dados SQL do Azure)

- Linked service: `ls_sqldb_olist`. Importar esquema: **Nenhum**.
- Parâmetro: `tabela`.
- Na aba **Conexão**, marque **Inserir manualmente** (ou **Editar**) no campo da tabela. Esquema: `stg`. Tabela: `@dataset().tabela`

## Passo 3. Pipeline da Olist

Crie o pipeline `pl_load_stg_olist`.

**Parâmetros do pipeline:**

| Nome | Tipo | Valor padrão |
|---|---|---|
| `load_date` | String | a data da pasta do upload, por exemplo `2026-12-16` |
| `arquivos` | Array | a lista abaixo |

```json
[
  {"arquivo": "olist_customers_dataset.csv", "tabela": "olist_customers"},
  {"arquivo": "olist_geolocation_dataset.csv", "tabela": "olist_geolocation"},
  {"arquivo": "olist_order_items_dataset.csv", "tabela": "olist_order_items"},
  {"arquivo": "olist_order_payments_dataset.csv", "tabela": "olist_order_payments"},
  {"arquivo": "olist_order_reviews_dataset.csv", "tabela": "olist_order_reviews"},
  {"arquivo": "olist_orders_dataset.csv", "tabela": "olist_orders"},
  {"arquivo": "olist_products_dataset.csv", "tabela": "olist_products"},
  {"arquivo": "olist_sellers_dataset.csv", "tabela": "olist_sellers"},
  {"arquivo": "product_category_name_translation.csv", "tabela": "olist_category_translation"}
]
```

**Atividade ForEach** (em **Iteração e condicionais**). Nome: `ForEach_arquivo`.

- Aba **Configurações** > **Itens**: `@pipeline().parameters.arquivos`
- Marque **Sequencial**. Uma cópia por vez é mais leve para o banco gratuito.
- Clique no lápis dentro do ForEach para editar as atividades internas.

**Dentro do ForEach: Copiar dados.** Nome: `Copy_csv_para_stg`.

Aba **Origem**:

- Conjunto de dados: `ds_adls_landing_csv`
- `pasta`: `@concat('olist/load_date=', pipeline().parameters.load_date)`
- `arquivo`: `@item().arquivo`
- Em **Colunas adicionais**, clique em **+ Novo**. Nome: `_source_file`. Valor (conteúdo dinâmico):

```
@concat('landing/olist/load_date=', pipeline().parameters.load_date, '/', item().arquivo)
```

Aba **Coletor**:

- Conjunto de dados: `ds_sql_stg_tabela`
- `tabela`: `@item().tabela`
- Script de pré-cópia: `@concat('TRUNCATE TABLE stg.', item().tabela)`
- Opção de tabela: **Nenhum**

Aba **Mapeamento**: deixe vazia. Não clique em Importar esquemas. Sem mapeamento, as colunas são ligadas pelo nome.

Aba **Configurações**: unidades de integração de dados em **4** (ou 2 com valor personalizado).

## Passo 4. Pipeline do Banco Central

Crie o pipeline `pl_load_stg_bcb`.

**Parâmetros do pipeline:**

| Nome | Tipo | Valor padrão |
|---|---|---|
| `load_date` | String | a data da pasta gravada na A-03, por exemplo `2026-12-16` |
| `series` | Array | a lista abaixo |

```json
[
  {"codigo": "433", "pasta": "sgs_433_ipca"},
  {"codigo": "1", "pasta": "sgs_1_dolar"}
]
```

**Primeira atividade: Script** (em **Geral**). Nome: `Limpa_stg_bcb`.

- Linked service: `ls_sqldb_olist`. Tipo: **NonQuery**. Script: `TRUNCATE TABLE stg.bcb_sgs`

A limpeza fica fora do laço porque as duas séries vão para a mesma tabela.

**Segunda atividade: ForEach**, ligada pela seta verde à atividade Script. Nome: `ForEach_serie`.

- **Itens**: `@pipeline().parameters.series`. Marque **Sequencial**.

**Dentro do ForEach: Copiar dados.** Nome: `Copy_json_para_stg`.

Aba **Origem**:

- Conjunto de dados: `ds_adls_landing_json`
- `pasta`: `@concat('bcb/', item().pasta, '/load_date=', pipeline().parameters.load_date)`
- `arquivo`: `@concat('sgs_', item().codigo, '.json')`
- **Colunas adicionais**, duas linhas:
  - `serie_codigo` = `@item().codigo`
  - `_source_file` = `@concat('landing/bcb/', item().pasta, '/load_date=', pipeline().parameters.load_date, '/sgs_', item().codigo, '.json')`

Aba **Coletor**:

- Conjunto de dados: `ds_sql_stg_tabela`, com `tabela` = `bcb_sgs`
- Script de pré-cópia: vazio

Aba **Mapeamento**: deixe vazia. Os campos `data` e `valor` do JSON têm o mesmo nome das colunas da tabela.

## Passo 5. Executar e publicar

1. Em cada pipeline, clique em **Validar** e depois em **Depurar**.
2. `pl_load_stg_olist` deve mostrar 9 cópias bem-sucedidas. A do arquivo de geolocalização, com 1 milhão de linhas, é a mais demorada e pode levar alguns minutos.
3. `pl_load_stg_bcb` deve mostrar o script e 2 cópias.
4. **Publicar tudo.**

Se uma cópia falhar no meio, corrija e rode de novo. O pipeline limpa cada tabela antes de gravar, então repetir não duplica dados.

## Passo 6. Conferir

Rode `sql\quality\900_confere_stg.sql` no VS Code. A coluna `diferenca` deve estar zerada em todas as linhas:

| Tabela | Registros esperados |
|---|---:|
| olist_customers | 99.441 |
| olist_geolocation | 1.000.163 |
| olist_order_items | 112.650 |
| olist_order_payments | 103.886 |
| olist_order_reviews | 99.224 |
| olist_orders | 99.441 |
| olist_products | 32.951 |
| olist_sellers | 3.095 |
| olist_category_translation | 71 |
| bcb_sgs, série 433 | 36 |

A segunda consulta do script mostra as duas séries do Banco Central, a do dólar com cerca de 750 registros.

Depois, no portal, veja em `sqldb-olist` > **Visão geral** quanto sobrou do saldo gratuito do mês.

## Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| `olist_order_reviews` com mais de 99.224 linhas, ou erro de número de colunas | Caractere de escape errado no conjunto de dados CSV | Em `ds_adls_landing_csv`, coloque aspas duplas no caractere de escape |
| `Cannot find the object ... or you do not have permissions` | Permissão de `TRUNCATE` não concedida | Rode `003_permissao_adf_stg.sql` |
| `Column ... does not exist in the sink` ou coluna inválida | Nome de coluna do CSV diferente da tabela | Confira se a tabela foi criada pelo script, sem alteração de nomes |
| Coluna `product_category_name` não encontrada na tabela de tradução | Marca BOM no início do arquivo | Me mande o erro; a saída é mapear essa tabela manualmente |
| Tempo esgotado na primeira cópia | Banco pausado, acordando | Rode de novo |
| `bcb_sgs` com `data` e `valor` nulos | O JSON não foi lido como lista de objetos | Na origem, em **Mapeamento**, importe o esquema e ligue `data` e `valor` manualmente |
| Cópia da geolocalização muito lenta | Banco gratuito com pouca capacidade | Aguarde; é esperado levar alguns minutos |

Como na A-03, este pipeline foi desenhado a partir da documentação e do que já funcionou na F-05, mas não foi executado antes de chegar a você. Os dois pontos com mais chance de surpresa são o arquivo de tradução (BOM) e a leitura do JSON.

## Critério de aceite

- [ ] 10 tabelas `stg` carregadas, com `diferenca` zerada na conferência.
- [ ] `_source_file` e `_load_date` preenchidos em todas.
- [ ] Os dois pipelines publicados e executados sem etapa manual.
- [ ] Prints em `img\`, custo anotado em `custos.md` e entrada no diário de IA.

## Depois desta história

Com `stg` carregado, o Épico 2 tem as histórias de prioridade 1 concluídas. O caminho segue para o **Épico 3 (Transformação)**, começando pela T-01: tipar, limpar e deduplicar em `core`. Ficam como prioridade 2 a A-04 (gatilho e uma execução só para as séries) e a A-06 (Key Vault).
