# Custos do projeto

Tabela viva de custos (fechada na história C-03). Preços de tabela em US$, conferidos na data indicada. Detalhes e fontes em [`setup-azure-f02.md`](setup-azure-f02.md).

## Teto e alertas

| Item | Valor |
|---|---|
| Teto mensal (orçamento) | R$ 10 no grupo de recursos e R$ 10 na assinatura (validade até 28/02/2027) |
| Alertas | 50%, 80%, 100% real e 100% previsto |

## Preços de referência (10/12/2026)

| Serviço | Preço | Fonte |
|---|---|---|
| Azure SQL Database, oferta gratuita | 100.000 s de vCore + 32 GB de dados + 32 GB de backup por mês, por banco | [Learn](https://learn.microsoft.com/azure/azure-sql/database/free-offer) |
| Data Factory, orquestração | US$ 1 / 1.000 execuções | [Preços ADF](https://azure.microsoft.com/pricing/details/data-factory/data-pipeline/) |
| Data Factory, cópia (Azure IR) | US$ 0,25 / DIU-hora | idem |
| Data Factory, atividade de pipeline | US$ 0,005 / hora | idem |
| Data Factory, atividade externa | US$ 0,00025 / hora | idem |
| Data Factory, Data Flow | US$ 0,274 / vCore-hora, mínimo 8 vCores (não usado) | idem |
| ADLS Gen2 Hot LRS | US$ 0,019 / GB-mês; US$ 0,05 / 10 mil escritas | [Preços ADLS](https://azure.microsoft.com/pricing/details/storage/data-lake/) |
| Key Vault Standard | US$ 0,03 / 10 mil operações | [Preços Key Vault](https://azure.microsoft.com/pricing/details/key-vault/) |
| Power BI Desktop | Gratuito | |

## Custo real por mês

| Mês | Data Factory | Storage | Key Vault | Azure SQL | Total | Observação |
|---|---|---|---|---|---|---|
| | | | | | | |

## Caminho alternativo (comparação para o case)

| Item | Preço | Fonte |
|---|---|---|
| Power BI Pro / PPU | _a pesquisar na C-03_ | |
| Capacidade Fabric (Copilot) | _a pesquisar na C-03_ | |
| Assinatura do Claude | _a pesquisar na C-03_ | |
