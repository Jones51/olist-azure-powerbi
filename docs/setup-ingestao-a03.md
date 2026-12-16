# Guia A-03: pipeline da API do Banco Central (IPCA e dólar)

**Critério de aceite:** uma execução manual grava as duas séries, para o período de 2016 a 2018, no Data Lake.

Esta é a primeira ingestão por API do projeto. O Data Factory chama a API pública do Banco Central (SGS) e grava a resposta em JSON, sem alterar nada, na zona de pouso.

**Custo esperado:** cerca de US$ 0,02 por execução (1 atividade e 1 minuto de cópia). Com os testes, menos de US$ 0,10.

## A API, conferida em 16/12/2026

Endereço: `https://api.bcb.gov.br/dados/serie/bcdata.sgs.<código>/dados?formato=json&dataInicial=DD/MM/AAAA&dataFinal=DD/MM/AAAA`

| Série | Código | Frequência | Registros em 2016–2018 | Exemplo |
|---|---|---|---|---|
| IPCA, variação mensal (%) | **433** | Mensal | 36 | `{"data":"01/01/2016","valor":"1.27"}` |
| Dólar americano, venda (R$) | **1** | Diária (dias úteis) | cerca de 750 | `{"data":"04/01/2016","valor":"4.0387"}` |

Pontos de atenção:

- Não precisa de chave nem de cadastro.
- A resposta é uma lista com dois campos, `data` (texto no formato DD/MM/AAAA) e `valor` (texto com ponto decimal). A conversão de tipos fica para o banco.
- Séries diárias aceitam no máximo 10 anos por consulta. O nosso intervalo tem 3.
- O IPCA vem como variação percentual do mês. O índice acumulado para deflacionar a receita será calculado no schema `gold` (história T-05).

Os códigos batem com a convenção de pastas da A-01 (`sgs_433_ipca` e `sgs_1_dolar`).

---

## Passo 1. Linked service HTTP

No estúdio do Data Factory: **Gerenciar** > **Serviços vinculados** > **+ Novo** > **HTTP**.

- Nome: `ls_http_bcb`
- URL base: `https://api.bcb.gov.br/`
- Tipo de autenticação: **Anônimo**
- **Testar conexão** > **Criar**

## Passo 2. Conjunto de dados de origem (a API)

**Autor** > **Conjuntos de dados** > **+ Novo conjunto de dados** > **HTTP** > formato **Binário**.

- Nome: `ds_http_bcb_sgs`. Linked service: `ls_http_bcb`.
- Aba **Parâmetros**: crie `relative_url` (Cadeia de caracteres).
- Aba **Conexão**, campo **URL relativa**: clique em **Adicionar conteúdo dinâmico** e coloque `@dataset().relative_url`

O formato Binário copia a resposta byte a byte, sem interpretar o JSON. É o que queremos na zona de pouso.

## Passo 3. Conjunto de dados de destino (o Data Lake)

**+ Novo conjunto de dados** > **Azure Data Lake Storage Gen2** > formato **Binário**.

- Nome: `ds_adls_landing_binario`. Linked service: `ls_adls_olist`.
- Aba **Parâmetros**: crie `pasta` e `arquivo` (ambos Cadeia de caracteres).
- Aba **Conexão**, caminho do arquivo:
  - Sistema de arquivos: `landing`
  - Diretório: `@dataset().pasta`
  - Nome do arquivo: `@dataset().arquivo`

Este conjunto de dados é genérico e será reaproveitado por outras ingestões.

## Passo 4. O pipeline

**+** > **Pipeline**. Nome: `pl_ingest_bcb_sgs`.

**Parâmetros do pipeline** (clique na área em branco da tela e abra a aba **Parâmetros**):

| Nome | Tipo | Valor padrão |
|---|---|---|
| `serie_codigo` | String | `433` |
| `serie_pasta` | String | `sgs_433_ipca` |
| `data_inicial` | String | `01/01/2016` |
| `data_final` | String | `31/12/2018` |

**Atividade:** arraste **Copiar dados** e dê o nome `Copy_sgs_para_landing`.

Aba **Origem**:

- Conjunto de dados: `ds_http_bcb_sgs`
- Parâmetro `relative_url` (conteúdo dinâmico):

```
@concat('dados/serie/bcdata.sgs.', pipeline().parameters.serie_codigo, '/dados?formato=json&dataInicial=', pipeline().parameters.data_inicial, '&dataFinal=', pipeline().parameters.data_final)
```

- Método de solicitação: **GET**

Aba **Coletor**:

- Conjunto de dados: `ds_adls_landing_binario`
- Parâmetro `pasta`:

```
@concat('bcb/', pipeline().parameters.serie_pasta, '/load_date=', formatDateTime(convertFromUtc(utcnow(), 'E. South America Standard Time'), 'yyyy-MM-dd'))
```

- Parâmetro `arquivo`:

```
@concat('sgs_', pipeline().parameters.serie_codigo, '.json')
```

A expressão da pasta usa a data de Brasília, e não a UTC, para a pasta não virar o dia às 21h.

## Passo 5. Executar as duas séries

1. Clique em **Depurar**. O painel mostra os parâmetros com os valores padrão (IPCA). Confirme com **OK**.
2. Clique em **Depurar** de novo e troque: `serie_codigo` = `1` e `serie_pasta` = `sgs_1_dolar`.
3. As duas execuções devem terminar como **Bem-sucedido**.
4. **Publicar tudo.**

## Passo 6. Conferir

No portal, em `landing/bcb/`:

| Caminho | Tamanho esperado |
|---|---|
| `sgs_433_ipca/load_date=AAAA-MM-DD/sgs_433.json` | cerca de 1,4 KB |
| `sgs_1_dolar/load_date=AAAA-MM-DD/sgs_1.json` | cerca de 29 KB |

Abra cada arquivo (clique nele > **Editar**) e confira:

- IPCA: começa em `{"data":"01/01/2016","valor":"1.27"}` e termina em `{"data":"01/12/2018","valor":"0.15"}`.
- Dólar: começa em `{"data":"04/01/2016","valor":"4.0387"}` e termina em `{"data":"31/12/2018","valor":"3.8748"}`.

## Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| Erro 404 na origem | URL relativa montada errada | Abra a entrada da atividade na aba Saída e confira a URL final. Ela não deve começar com `/` |
| Erro 403 ou 406 | A API recusou a chamada sem cabeçalho | Na aba Origem, em **Cabeçalhos adicionais**, coloque `Accept: application/json` |
| Arquivo gravado com HTML dentro | A API devolveu página de erro | Rode de novo após alguns minutos; a API do Banco Central tem instabilidades |
| Erro 403 no coletor | Permissão do Data Factory no storage | Confira a função Colaborador de Dados do Storage Blob (F-05, passo 4) |
| Pasta criada em lugar errado | Barra a mais na expressão de `pasta` | A expressão não deve começar nem terminar com `/` |

Este guia foi escrito a partir da documentação e do formato real da API, mas o pipeline não foi executado antes de chegar a você. Se alguma tela ou expressão se comportar diferente, mande o print.

## Critério de aceite

- [ ] `sgs_433.json` com 36 registros de 2016 a 2018.
- [ ] `sgs_1.json` com cerca de 750 registros de 2016 a 2018.
- [ ] Pipeline `pl_ingest_bcb_sgs` publicado.
- [ ] Prints em `img\` e entrada no diário de IA.

## Depois desta história

- **A-04 (prioridade 2):** rodar as duas séries em uma execução só, com uma lista de séries e um gatilho agendado.
- **A-05 (prioridade 1):** copiar os arquivos do Data Lake para as tabelas `stg`, com os cuidados listados em [`dados-olist-inventario.md`](dados-olist-inventario.md).
- **Integração Git do Data Factory:** com o repositório no ar, dá para versionar os pipelines em `/pipelines/adf`. Vale fazer antes da A-05, quando o número de pipelines cresce.
