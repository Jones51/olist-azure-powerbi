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

## Power BI Service e Fabric (ADR-0006)

O case usa o teste do Fabric no tenant Entra próprio (60 dias pela documentação, sem custo). Durante o teste, Copilot, agentes de dados e funções de IA não funcionam. Ao fim, itens que não são do Power BI ficam inativos e os dados do OneLake são guardados por 7 dias. Detalhes e fontes em [`adr/0006-azure-base-service-fabric.md`](adr/0006-azure-base-service-fabric.md).

| Item | Preço (16/12/2026) | Fonte |
|---|---|---|
| Teste do Fabric (capacidade F4 ou F64, 1 TB no OneLake, licença equivalente a PPU) | Gratuito por 60 dias | [Learn](https://learn.microsoft.com/en-ca/fabric/fundamentals/fabric-trial) |
| Capacidade Fabric F2, pagamento por uso | US$ 0,36 / hora (US$ 0,18 / CU-hora); ~US$ 262,80 / mês ligada 24 h; pode ser pausada | [Eon, out/2026](https://www.eon.io/blog/microsoft-fabric-pricing) (a [página oficial](https://azure.microsoft.com/en-us/pricing/details/microsoft-fabric/) não exibia valores) |
| Capacidade Fabric F2, reserva de 1 ano | US$ 156,33 / mês | idem |
| OneLake (armazenamento) | US$ 0,023 / GB-mês | idem |
| Copilot e agentes de dados | Exigem capacidade paga F2 ou P1; não funcionam no teste | [Learn](https://learn.microsoft.com/en-us/fabric/enterprise/fabric-copilot-capacity) |

## Caminho alternativo (comparação para o case)

| Item | Preço | Fonte |
|---|---|---|
| Power BI Pro | US$ 14 / usuário-mês, cobrança anual (16/12/2026). Necessário para compartilhar depois do teste e para impor RLS/OLS a leitores, ver ADR-0005 | [Preços Power BI](https://www.microsoft.com/en/power-platform/products/power-bi/pricing) |
| Power BI Premium Per User | US$ 24 / usuário-mês, cobrança anual (16/12/2026) | idem |
| Capacidade Fabric (Copilot) | Ver a tabela acima: F2 a partir de ~US$ 156 a 263 / mês | |
| Assinatura do Claude | _a pesquisar na C-03_ | |
