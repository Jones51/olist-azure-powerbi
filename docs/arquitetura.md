# Arquitetura: como as peças se conectam

Estado em 11/12/2026, ao fim da fundação (histórias F-01 a F-05). Este documento é a base do diagrama final do case (história C-01).

![Arquitetura da fundação](img/arquitetura-fundacao.png)

Versão vetorial: [`img/arquitetura-fundacao.svg`](img/arquitetura-fundacao.svg).

## A hierarquia do Azure

O Azure organiza tudo em quatro níveis, de fora para dentro:

1. **Diretório (Microsoft Entra ID).** É onde vivem as identidades: a sua conta e também a identidade do Data Factory. Toda permissão do projeto aponta para alguma identidade daqui.
2. **Assinatura ("Assinatura New").** É a conta de cobrança. Ela já existia; não foi criada pelo projeto. Tudo que gera custo é faturado nela, e é nela que os provedores de recursos (`Microsoft.Sql`, `Microsoft.Storage` etc.) são registrados.
3. **Grupo de recursos (`rg-olist-dev`).** É uma pasta lógica, sem custo. Serve para agrupar os recursos do projeto, aplicar tags, dar permissões e medir o custo em um só lugar. Apagar o grupo apaga tudo o que está dentro dele.
4. **Recursos.** São os serviços de fato: a conta de armazenamento, o Data Factory, o servidor SQL com o banco, o grupo de ações e a regra de alerta.

## Os recursos e o papel de cada um

| Recurso | Nome | Papel |
|---|---|---|
| Conta de armazenamento (ADLS Gen2) | `stolistdev0001` | Zona de pouso. Guarda os arquivos brutos no contêiner `landing`, do jeito que chegaram da fonte. |
| Data Factory | `adf-olist-dev-01` | Orquestrador. Não guarda dados: ele move dados de um lugar para outro e dispara as etapas na ordem certa. |
| Servidor SQL lógico | `sql-olist-dev-01` | Porta de entrada do banco. Concentra o firewall, o administrador e o endereço de conexão. Não tem custo próprio. |
| Banco de dados SQL | `sqldb-olist` | Onde os dados são transformados e servidos, em três schemas: `stg` (bruto), `core` (limpo) e `gold` (modelo estrela). |
| Grupo de ações | `ag-olist-dev` | Lista de quem avisar (e-mail e push) quando um alerta dispara. |
| Regra de alerta | no banco | Avisa quando o saldo gratuito do banco fica abaixo de 10.000 segundos de vCore. |
| Orçamentos | um no grupo, um na assinatura | Avisam quando o gasto se aproxima do teto de R$ 10 por mês. Não bloqueiam gasto. |

## O fluxo dos dados

1. **Upload.** O arquivo CSV é enviado para `landing/poc/` na conta de armazenamento.
2. **Leitura.** O pipeline `pl_poc_csv_to_sql` do Data Factory lê o arquivo.
3. **Gravação.** A atividade Copiar dados limpa a tabela `stg.poc_pedidos` e grava as linhas no banco.
4. **Importação.** O Power BI Desktop conecta no banco e importa a tabela. No modo Import, o banco só é usado na atualização.
5. **IA.** O Claude, pelo servidor MCP local, lê e altera o modelo semântico aberto no Power BI Desktop.

Na prova de conceito, o total de 830,14 apareceu igual no CSV, no banco e no Power BI.

## Como os serviços se autenticam

Esta é a parte menos visível e a que mais dá erro.

- **Data Factory para o storage.** O Data Factory tem uma identidade gerenciada, criada automaticamente com o mesmo nome dele. Ela recebeu a função *Colaborador de Dados do Storage Blob* na conta de armazenamento. Isso é controle de acesso do Azure (RBAC).
- **Data Factory para o banco.** A mesma identidade virou um usuário dentro do banco (`CREATE USER ... FROM EXTERNAL PROVIDER`), com permissão de leitura e escrita. Isso é permissão do SQL, separada do RBAC.
- **Linked services.** São as "conexões salvas" do Data Factory. Cada um diz onde está o serviço e como autenticar. Os **conjuntos de dados** (datasets) apontam para um arquivo ou tabela específicos usando um linked service.
- **Você para o banco.** Passa por duas barreiras: o firewall do servidor, que só libera o seu IP, e o login (conta Entra ou login SQL).
- **Nenhuma senha no pipeline.** Por isso o Key Vault ainda não foi necessário.

## O que existe e o que falta

| Peça | Situação |
|---|---|
| Grupo de recursos, orçamentos e alertas | Feito (F-02) |
| Banco gratuito com schemas e alerta de saldo | Feito (F-03) |
| Claude conectado ao Power BI pelo MCP | Feito (F-04) |
| CSV do Data Lake até o Power BI | Feito (F-05) |
| Repositório público no GitHub | **Pendente (F-01)** |
| Integração Git do Data Factory | Pendente, depende do repositório |
| Pastas `olist/` e `bcb/` por data no contêiner | A-01 |
| Os 9 CSVs da Olist no Data Lake | A-02 |
| Pipeline da API do Banco Central | A-03 |
| Key Vault | A-06 (prioridade 2) |
| Schemas `core` e `gold` preenchidos | Épico 3 |
| Projeto PBIP definitivo | M-01 |
