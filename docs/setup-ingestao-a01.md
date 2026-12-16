# Guia A-01: estrutura de pastas da zona de pouso

**Critério de aceite:** contêiner criado com a hierarquia `olist/` e `bcb/`, particionada por data de carga.

A conta `stolistdev0001` e o contêiner `landing` já existem desde a F-05. Esta história define a **convenção de pastas** e cria a estrutura. Custo: zero (pastas vazias não ocupam espaço cobrável relevante).

---

## A convenção

```
landing/
├── olist/
│   └── load_date=2026-12-16/
│       ├── olist_customers_dataset.csv
│       ├── olist_orders_dataset.csv
│       └── ... (9 arquivos)
├── bcb/
│   ├── sgs_433_ipca/
│   │   └── load_date=2026-12-16/
│   │       └── sgs_433.json
│   └── sgs_1_dolar/
│       └── load_date=2026-12-16/
│           └── sgs_1.json
└── poc/
    └── poc_pedidos.csv          (prova de conceito da F-05)
```

Regras:

1. **Primeiro nível = fonte.** `olist` para o dataset da Olist, `bcb` para o Banco Central. Uma fonte nova ganha uma pasta nova.
2. **No `bcb`, segundo nível = série.** O nome junta o código da série no SGS e um apelido legível. Os códigos (433 para o IPCA mensal e 1 para o dólar de venda) ainda precisam ser confirmados na história A-03.
3. **Partição = data de carga**, no formato `load_date=AAAA-MM-DD`. É o dia em que o arquivo chegou ao Data Lake, não a data dos pedidos. O formato `chave=valor` é o padrão que as ferramentas de dados reconhecem como partição.
4. **Arquivos ficam como vieram da fonte.** Mesmo nome, mesmo conteúdo, sem edição. A limpeza acontece no banco, no schema `core`.
5. **Nada é sobrescrito.** Uma nova carga cria uma nova pasta `load_date=`. Assim dá para reprocessar ou comparar cargas.

Por que particionar por data de carga: o pipeline consegue apontar para "a carga de hoje" por parâmetro, cada execução fica rastreável, e as tabelas `stg` guardam de qual pasta veio cada linha (`_source_file`).

## Passo 1. Criar as pastas de primeiro nível

No portal: `stolistdev0001` > **Contêineres** > `landing`.

1. **+ Adicionar diretório** > `olist` > Salvar.
2. **+ Adicionar diretório** > `bcb` > Salvar.
3. Entre em `bcb` e crie `sgs_433_ipca` e `sgs_1_dolar`.

As pastas `load_date=...` não precisam ser criadas à mão: o upload da A-02 e os pipelines criam cada uma na hora da carga.

Alternativa pela linha de comando (Cloud Shell), se preferir:

```bash
for d in olist bcb/sgs_433_ipca bcb/sgs_1_dolar; do
  az storage fs directory create --name "$d" --file-system landing \
    --account-name stolistdev0001 --auth-mode login
done
```

O `--auth-mode login` usa a sua conta, e ser dono da assinatura não basta para ler e gravar dados. Se der erro de permissão, atribua a você mesmo a função **Colaborador de Dados do Storage Blob** na conta de armazenamento (o mesmo caminho do passo 4 da F-05, escolhendo **Usuário** em vez de identidade gerenciada).

## Passo 2. Conferir

No contêiner `landing` devem aparecer três pastas: `bcb`, `olist` e `poc`. Dentro de `bcb`, as duas pastas de série.

## Critério de aceite

- [ ] `landing/olist/` criada.
- [ ] `landing/bcb/sgs_433_ipca/` e `landing/bcb/sgs_1_dolar/` criadas.
- [ ] Convenção documentada (este arquivo).
- [ ] Print do contêiner salvo em `img\`.

---

## Prévia da A-02: os 9 CSVs da Olist

1. Baixe o dataset em <https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce> (precisa de conta no Kaggle; cerca de 45 MB compactado) e extraia em `data\olist\`, que fica fora do Git.
2. Em `landing/olist/`, crie o diretório `load_date=AAAA-MM-DD` com a data do dia e faça o upload dos 9 arquivos `.csv`.
3. Confira a contagem de linhas de cada arquivo contra a fonte. Esse é o critério de aceite da A-02.

Os 9 arquivos: `olist_customers_dataset`, `olist_geolocation_dataset`, `olist_order_items_dataset`, `olist_order_payments_dataset`, `olist_order_reviews_dataset`, `olist_orders_dataset`, `olist_products_dataset`, `olist_sellers_dataset` e `product_category_name_translation`.

Custo do upload: centavos de centavo. São cerca de 120 MB, a US$ 0,019 por GB ao mês.
