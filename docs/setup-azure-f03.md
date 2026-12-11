# Guia de configuração do Azure: F-03 (Azure SQL Database gratuito)

**Critério de aceite:** banco criado com a oferta gratuita ativa, três schemas (`stg`, `core`, `gold`) e alerta de saldo gratuito restante.

Limites da oferta (conferidos em 11/12/2026): por banco e por mês, 100.000 segundos de vCore, 32 GB de dados e 32 GB de backup. São até 10 bancos gratuitos por assinatura, sem SLA, e a oferta vale enquanto a assinatura existir. Fonte: [oferta gratuita do Azure SQL Database](https://learn.microsoft.com/azure/azure-sql/database/free-offer).

---

## Passo 1. Criar o banco pela página da oferta gratuita

1. Acesse `https://aka.ms/azuresqlhub` e, no painel **Create a database**, clique em **Start free**. Esse caminho já vem com a oferta aplicada. A oferta só vale para banco novo: um banco já existente não pode ser convertido.
2. Na aba **Básico**:
   - **Assinatura:** a sua. **Grupo de recursos:** `rg-olist-dev`.
   - **Nome do banco:** `sqldb-olist`.
   - **Servidor:** clique em **Criar novo**.
     - Nome: `sql-olist-dev-01`. Ele vira `sql-olist-dev-01.database.windows.net` e precisa ser único no mundo; se o nome estiver em uso, troque o sufixo.
     - Localização: a mesma região do grupo de recursos.
     - Autenticação: **Usar autenticação do Microsoft Entra e SQL**. Defina você mesmo como administrador do Microsoft Entra. Crie um login SQL (por exemplo `sqladmin`) e anote a senha num gerenciador de senhas, nunca no repositório. O login SQL facilita a conexão do Data Factory e do Power BI no começo. Na A-06 ele dá lugar à identidade gerenciada.
3. Confira o **Resumo de custo**: o **Custo estimado/mês** precisa mostrar **0**. Se não mostrar, a oferta não foi aplicada (região sem oferta ou caminho errado). Nesse caso, volte e não crie o banco.
4. Confira o **comportamento ao atingir o limite gratuito**: deve estar em **Pausar automaticamente o banco até o próximo mês** (Auto-pause). **Não escolha "Continuar usando com cobrança adicional"**: essa opção não pode ser desfeita.
5. Aba **Rede** (se aparecer; o caminho rápido cria o banco com o padrão e você ajusta no passo 2):
   - Método de conectividade: **Ponto de extremidade público**.
   - **Permitir que serviços e recursos do Azure acessem este servidor:** Sim (o Data Factory precisa disso).
   - **Adicionar endereço IP do cliente atual:** Sim (para o seu computador).
6. Aba **Marcas:** `projeto=olist-portfolio`, `ambiente=dev`, `dono=joao`, `custo=free-tier`.
7. **Revisar + criar** > **Criar**. Leva de 2 a 5 minutos.

## Passo 2. Conferir rede e firewall

Em **sql-olist-dev-01** (o servidor, não o banco) > **Segurança** > **Rede**:

- Acesso à rede pública: **Redes selecionadas**.
- Regras de firewall: uma regra com o IP do seu computador (botão **Adicionar o endereço IPv4 do cliente**).
- Exceções: marque **Permitir que serviços e recursos do Azure acessem este servidor**.
- **Salvar**.

> Se a sua internet trocar de IP, o Power BI e o SSMS vão dar erro de conexão. Basta voltar aqui e adicionar o IP novo. Registre isso no README (risco já listado no backlog).

## Passo 3. Conferir a oferta gratuita no banco

Abra **sqldb-olist** > **Visão geral**:

- Em **Valor mensal gratuito de vCore** aparece o saldo de segundos restantes.
- Em **Computação + armazenamento** (ou **Configurar**), confirme a camada **Uso Geral – Sem servidor** e o comportamento de **pausa automática** ao atingir o limite.

Pela linha de comando (opcional, Cloud Shell):

```bash
az sql db show -g rg-olist-dev -s sql-olist-dev-01 -n sqldb-olist \
  --query "{free:useFreeLimit, limite:freeLimitExhaustionBehavior, sku:sku.name}"
```

O esperado é `free: true` e `limite: AutoPause`.

## Passo 4. Criar os schemas

Escolha uma ferramenta: **SSMS**, a extensão **MSSQL do VS Code** ou o **Editor de consultas** do portal (banco > Editor de consultas).

- Servidor: `sql-olist-dev-01.database.windows.net`, banco `sqldb-olist`.
- Autenticação: Microsoft Entra (MFA) ou o login SQL.
- Rode [`sql/00_setup/001_schemas.sql`](../sql/00_setup/001_schemas.sql).
- Confira o resultado:

```sql
SELECT name FROM sys.schemas WHERE name IN ('stg','core','gold') ORDER BY name;
```

Devem voltar 3 linhas.

**Feche a conexão ao terminar.** Conexão aberta no SSMS, no VS Code ou no editor do portal impede a pausa e continua consumindo a cota. O banco só pausa após 15 minutos sem atividade, e esse tempo não pode ser alterado.

> Na primeira conexão do dia, o banco pode estar pausado e levar até um minuto para "acordar". Um primeiro erro de timeout é normal: tente de novo.

## Passo 5. Criar o alerta de saldo gratuito

1. **sqldb-olist** > **Monitoramento** > **Alertas** > **Criar** > **Regra de alerta**.
2. **Condição:** sinal **Free amount remaining** (Valor gratuito restante).
   - Tipo de limite: **Estático**. Operador: **Menor que**. Agregação: **Mínimo**. Valor: **10000** (10% da cota mensal).
   - Granularidade da agregação: 1 hora. Frequência de avaliação: 1 hora.
3. **Ações:** selecione o grupo de ações `ag-olist-dev` criado na F-02.
4. **Detalhes:** nome `alert-sqldb-olist-free-10pct`, severidade **2 – Aviso**, grupo de recursos `rg-olist-dev`.
5. **Revisar + criar** > **Criar**.

Dica: no mesmo lugar, dá para criar um segundo alerta em **50000** (50%) para ter um aviso mais cedo.

## Passo 6. Conferir o critério de aceite

- [ ] `sqldb-olist` com **Custo estimado/mês = 0**, oferta gratuita ativa e **pausa automática** ao atingir o limite.
- [ ] Firewall com o seu IP e acesso de serviços do Azure liberado.
- [ ] Schemas `stg`, `core` e `gold` criados (consulta do passo 4 retorna 3 linhas).
- [ ] Alerta em **Free amount remaining < 10.000** ligado ao `ag-olist-dev`.
- [ ] Nenhuma senha salva no repositório.
- [ ] Entrada no [diário de IA](diario-ia.md).

## Próximas histórias

- **F-04:** conectar o Claude Desktop ao Power BI Desktop pelo MCP.
- **F-05:** prova de ponta a ponta: um CSV no ADLS vai para uma tabela `stg` e é lido no Power BI.
