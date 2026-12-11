# Guia de configuração do Azure: F-02 (grupo de recursos + alerta de orçamento)

Preços e limites conferidos em 10/12/2026 nas páginas oficiais listadas no fim. Preços em US$ de tabela; na fatura eles aparecem convertidos para a moeda da sua conta.

**Critério de aceite da F-02:** grupo de recursos criado e alerta de custo configurado com teto mensal definido.

---

## Passo 0. Saber qual assinatura você tem

No [portal do Azure](https://portal.azure.com), pesquise **Assinaturas** (Subscriptions) e abra a sua. Em **Visão geral**, veja o campo **Oferta** (Offer).

| Oferta | O que significa para o projeto |
|---|---|
| Free Trial (conta gratuita) | US$ 200 de crédito por 30 dias. Depois disso, a conta é desativada se você não migrar para pay-as-you-go. Sem migração, não há cobrança. |
| Pay-As-You-Go | Sem crédito, mas com os serviços gratuitos (12 meses para clientes novos e mais de 65 "sempre gratuitos"). Cobra o que passar disso. |
| Azure for Students Starter | **Não serve**: a oferta gratuita do Azure SQL Database não é suportada nela. |

O Azure SQL Database gratuito (100.000 segundos de vCore + 32 GB por mês, por banco, até 10 bancos por assinatura) vale durante toda a vida da assinatura, na maioria dos tipos de assinatura, e não depende do crédito de US$ 200.

> Se a sua assinatura for Free Trial, planeje migrar para pay-as-you-go antes dos 30 dias, senão o ambiente é desativado no meio do projeto. Com os cuidados deste guia, o custo esperado fica em centavos a poucos dólares por mês.

## Passo 1. Escolher uma região e usar só ela

Crie tudo na mesma região para não pagar tráfego entre regiões. Sugestão: **East US 2**. As tabelas de preço citadas abaixo estão em US$ de regiões dos EUA, e a diferença para **Brazil South** é pequena em valor absoluto neste volume de dados. Se preferir Brazil South pela narrativa do case, tudo funciona igual. Confira na criação do banco (F-03) se o resumo de custo mostra **US$ 0/mês**; se não mostrar, a região não tem a oferta gratuita.

## Passo 2. Registrar os provedores de recursos

Em **Assinaturas > sua assinatura > Configurações > Provedores de recursos**, confirme que estes estão como **Registered** (selecione e clique em **Registrar** se não estiverem):

- `Microsoft.Storage`
- `Microsoft.DataFactory`
- `Microsoft.Sql`
- `Microsoft.KeyVault`
- `Microsoft.Insights` (alertas de métrica)

Registrar não custa nada e evita erros ao criar os recursos nas próximas histórias.

## Passo 3. Criar o grupo de recursos

1. Pesquise **Grupos de recursos** > **Criar**.
2. **Assinatura:** a sua. **Grupo de recursos:** `rg-olist-dev`. **Região:** a escolhida no passo 1.
3. Aba **Marcas** (Tags): `projeto = olist-portfolio`, `ambiente = dev`, `dono = joao`, `custo = free-tier`.
4. **Revisar + criar** > **Criar**.

Grupos de recursos não têm custo. As tags permitem filtrar o custo do projeto na Análise de Custos.

Pela linha de comando (opcional, Azure CLI ou Cloud Shell):

```bash
az group create --name rg-olist-dev --location eastus2 \
  --tags projeto=olist-portfolio ambiente=dev dono=joao custo=free-tier
```

## Passo 4. Criar o orçamento com alertas

> Assinaturas recém-criadas podem levar até 48 horas para liberar os recursos de Gerenciamento de Custos. Se a opção não aparecer, volte depois.

1. Abra `rg-olist-dev` > menu **Gerenciamento de custos** > **Orçamentos** (Budgets) > **Adicionar**.
2. Confirme o escopo (o grupo de recursos).
3. **Nome:** `budget-olist-dev-mensal`.
4. **Período de redefinição:** Mensal.
5. **Data de expiração:** final de 2027 (o orçamento é apagado quando expira).
6. **Valor:** sugestão de **US$ 5** (ou o equivalente na moeda da sua conta, por exemplo R$ 30). É bem acima do custo esperado, então qualquer alerta indica algo fora do plano.
7. **Avançar** e configure as condições:

| Tipo | Limite | Para quê |
|---|---|---|
| Real | 50% | Aviso cedo |
| Real | 80% | Hora de investigar |
| Real | 100% | Teto atingido |
| Previsto | 100% | Avisa antes de acontecer, pela tendência |

8. **Destinatários de e-mail:** o seu e-mail. Adicione `azure-noreply@microsoft.com` aos remetentes confiáveis para o alerta não cair no spam.
9. (Opcional) **Gerenciar grupo de ações** > criar um grupo com **notificação por push do app do Azure**, para receber o alerta no celular.
10. **Criar**.

**Repita os passos 1 a 10 no escopo da assinatura** (Assinaturas > sua assinatura > Orçamentos) com o mesmo valor. Isso cobre qualquer recurso criado por engano fora do grupo.

### Limites do orçamento que você precisa saber

- **Orçamento só avisa, não bloqueia.** Ele não desliga recursos nem impede gastos.
- Os dados de custo chegam com 8 a 24 horas de atraso, e o orçamento é avaliado a cada 24 horas.
- A proteção dura de verdade vem de cada serviço: o Azure SQL gratuito com **pausa automática ao atingir o limite** (F-03) e o Data Factory, que só cobra quando executa.

## Passo 5. Conferir o critério de aceite

- [ ] `rg-olist-dev` existe, com as quatro tags.
- [ ] Orçamento mensal no grupo de recursos com 3 alertas reais e 1 previsto.
- [ ] Orçamento de segurança na assinatura.
- [ ] Teto mensal registrado em [`custos.md`](custos.md).

Registre também no [diário de IA](diario-ia.md) que este guia foi gerado com o Claude e o que você precisou ajustar.

---

## Quanto o projeto deve custar por mês

| Serviço | Preço de tabela | Uso esperado | Custo estimado |
|---|---|---|---|
| Azure SQL Database (oferta gratuita) | Grátis até 100.000 s de vCore e 32 GB por mês | Transformações e cargas do Power BI | US$ 0 com pausa automática |
| Data Factory: orquestração | US$ 1 por 1.000 execuções de atividade | ~30 atividades por carga completa | ~US$ 0,03 por carga |
| Data Factory: cópia | US$ 0,25 por DIU-hora, cobrado por minuto arredondado para cima | ~20 cópias de ~1 min com 4 DIU | ~US$ 0,33 por carga |
| Data Factory: Lookup, Get Metadata | US$ 0,005 por hora | Segundos | Desprezível |
| Data Factory: procedures (atividade externa) | US$ 0,00025 por hora | Segundos | Desprezível |
| ADLS Gen2, camada Hot, LRS | US$ 0,019 por GB/mês + US$ 0,05 por 10 mil escritas | ~0,2 GB | < US$ 0,01 |
| Key Vault Standard | US$ 0,03 por 10 mil operações | Algumas centenas | < US$ 0,01 |

**Total estimado:** cerca de US$ 0,40 por carga completa. Com 10 cargas no mês, uns US$ 4. Rodando poucas vezes, fica abaixo de US$ 1.

Para gastar menos no Data Factory:

- Fixe **Unidades de integração de dados (DIU) = 2** nas atividades de cópia (o padrão automático costuma usar 4). Arquivos de poucos MB não ficam mais lentos.
- Deixe gatilhos desligados durante o desenvolvimento e rode manualmente.
- Evite Mapping Data Flows: o cluster mínimo é de 8 vCores a US$ 0,274 por vCore-hora, cerca de US$ 2,19 por hora. A transformação deste projeto é feita em SQL justamente para evitar isso.
- Execuções de depuração (Debug) também contam como orquestração.

Para não estourar a cota gratuita do Azure SQL:

- O banco gratuito pausa sozinho após **15 minutos sem atividade** (não dá para mudar).
- Conexões abertas no SSMS, no VS Code ou no editor de consultas do portal impedem a pausa e consomem a cota. Feche-as ao terminar.
- No Power BI, use **Import**: o banco só é acordado na atualização.

## Prévia da F-03 (próxima história)

1. Acesse `aka.ms/azuresqlhub` > **Create a database** > **Start free**.
2. Use `rg-olist-dev`, crie o servidor `sql-olist-dev-01` na mesma região, banco `sqldb-olist`.
3. Confira que **Custo estimado/mês** mostra zero e que o comportamento ao atingir o limite é **Pausar automaticamente o banco até o próximo mês**. A outra opção (continuar com cobrança) **não pode ser revertida**.
4. Prefira autenticação Microsoft Entra. Libere no firewall só o IP do seu computador e marque "Permitir que serviços do Azure acessem este servidor" para o Data Factory.
5. Rode [`sql/00_setup/001_schemas.sql`](../sql/00_setup/001_schemas.sql).
6. Crie um alerta na métrica **Free amount remaining** abaixo de 10.000 segundos de vCore (10% da cota).

---

## Fontes oficiais (consultadas em 10/12/2026)

- Conta gratuita e pay-as-you-go: <https://azure.microsoft.com/pricing/purchase-options/azure-account>
- Oferta gratuita do Azure SQL Database (página atualizada em 06/11/2026): <https://learn.microsoft.com/azure/azure-sql/database/free-offer>
- Criar orçamentos e alertas: <https://learn.microsoft.com/azure/cost-management-billing/costs/tutorial-acm-create-budgets>
- Preços do Data Factory (pipelines): <https://azure.microsoft.com/pricing/details/data-factory/data-pipeline/>
- Preços do Data Lake Storage: <https://azure.microsoft.com/pricing/details/storage/data-lake/>
- Preços do Key Vault: <https://azure.microsoft.com/pricing/details/key-vault/>
- Calculadora de preços (para conferir na sua região e moeda): <https://azure.microsoft.com/pricing/calculator/>
