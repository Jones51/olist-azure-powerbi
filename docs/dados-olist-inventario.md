# Inventário dos arquivos da Olist (história A-02)

Contagem feita em 16/12/2026 sobre os arquivos baixados do Kaggle em `data\olist\`, antes do upload para `landing/olist/load_date=.../`. Serve de referência para conferir cada etapa seguinte: Data Lake, tabelas `stg` e `core`.

| Arquivo | Tamanho (bytes) | Registros | Colunas |
|---|---:|---:|---:|
| `olist_customers_dataset.csv` | 9.033.957 | 99.441 | 5 |
| `olist_geolocation_dataset.csv` | 61.273.883 | 1.000.163 | 5 |
| `olist_order_items_dataset.csv` | 15.438.671 | 112.650 | 7 |
| `olist_order_payments_dataset.csv` | 5.777.138 | 103.886 | 5 |
| `olist_order_reviews_dataset.csv` | 14.451.670 | 99.224 | 7 |
| `olist_orders_dataset.csv` | 17.654.914 | 99.441 | 8 |
| `olist_products_dataset.csv` | 2.379.446 | 32.951 | 9 |
| `olist_sellers_dataset.csv` | 174.703 | 3.095 | 4 |
| `product_category_name_translation.csv` | 2.613 | 71 | 2 |
| **Total** | **126.186.995** | **1.550.922** | |

Registros não incluem a linha de cabeçalho.

## Como conferir o upload

No portal, abra `stolistdev0001` > `landing` > `olist` > `load_date=...`. A coluna **Tamanho** de cada arquivo deve bater com a tabela (o portal arredonda: 61,27 MB aparece como 58,43 MiB). Devem ser 9 arquivos, cerca de 120 MiB no total.

A contagem de registros dentro do Azure será conferida na A-05, quando os arquivos forem copiados para as tabelas `stg`: o total de linhas gravadas por tabela tem que ser igual ao desta tabela.

## Cuidados para a ingestão (A-05)

1. **`olist_order_reviews_dataset.csv` tem quebras de linha dentro de campos de texto.** São 99.224 registros em 104.719 linhas físicas. O conjunto de dados no Data Factory precisa de caractere de aspas `"` e de escape `"`, e a origem da cópia precisa tratar linhas múltiplas. Contar linhas do arquivo dá o número errado.
2. **`product_category_name_translation.csv` começa com BOM** (marca de codificação UTF-8). Sem tratar isso, o nome da primeira coluna chega com um caractere invisível.
3. **Nomes de coluna com erro de grafia na fonte:** `product_name_lenght` e `product_description_lenght`. Em `stg` ficam como vieram. A correção acontece em `core`.
4. **`olist_geolocation_dataset.csv` tem 1 milhão de linhas e muitas duplicatas** por prefixo de CEP. É o arquivo mais pesado e o candidato a deduplicação em `core`.
5. **Chaves que se repetem de propósito:** `customers` tem 99.441 linhas, uma por pedido, e não por cliente. O cliente único é `customer_unique_id`.

## Colunas por arquivo

- **customers:** customer_id, customer_unique_id, customer_zip_code_prefix, customer_city, customer_state
- **geolocation:** geolocation_zip_code_prefix, geolocation_lat, geolocation_lng, geolocation_city, geolocation_state
- **order_items:** order_id, order_item_id, product_id, seller_id, shipping_limit_date, price, freight_value
- **order_payments:** order_id, payment_sequential, payment_type, payment_installments, payment_value
- **order_reviews:** review_id, order_id, review_score, review_comment_title, review_comment_message, review_creation_date, review_answer_timestamp
- **orders:** order_id, customer_id, order_status, order_purchase_timestamp, order_approved_at, order_delivered_carrier_date, order_delivered_customer_date, order_estimated_delivery_date
- **products:** product_id, product_category_name, product_name_lenght, product_description_lenght, product_photos_qty, product_weight_g, product_length_cm, product_height_cm, product_width_cm
- **sellers:** seller_id, seller_zip_code_prefix, seller_city, seller_state
- **category_translation:** product_category_name, product_category_name_english
