# Guia F-05: prova de conceito de ponta a ponta

**Critério de aceite:** um CSV gravado no ADLS chega a uma tabela do Azure SQL e é lido no Power BI Desktop.

Esta história valida o caminho inteiro com um arquivo pequeno antes de investir na ingestão real. Os recursos criados aqui (storage e Data Factory) são os definitivos do projeto, então nada é jogado fora.

**Custo esperado:** menos de US$ 0,05. Cada execução de teste da cópia custa cerca de US$ 0,01 (1 atividade + 1 minuto com 2 DIU).

Arquivos de apoio já no projeto:

- `data\poc\poc_pedidos.csv`: 5 linhas de teste.
- `sql\00_setup\002_usuario_adf.sql`: acesso do Data Factory ao banco.
- `sql\stg\100_stg_poc_pedidos.sql`: tabela de destino.

---

## Passo 1. Criar a conta de armazenamento (ADLS Gen2)

1. Portal > **Contas de armazenamento** > **Criar**.
2. **Básico:**
   - Grupo de recursos: `rg-olist-dev`. Nome: `stolistdev01` (único no mundo; troque o sufixo se estiver em uso).
   - Região: a mesma do grupo.
   - Serviço primário: **Azure Data Lake Storage Gen2** (ou Armazenamento de Blobs do Azure).
   - Desempenho: **Standard**. Redundância: **LRS** (a mais barata).
3. **Avançado:** marque **Habilitar namespace hierárquico**. É isso que torna a conta um Data Lake Gen2, e **não dá para ligar depois**. Camada de acesso: **Hot**.
4. **Proteção de dados:** pode desmarcar a exclusão reversível de blobs e contêineres. Em um ambiente de estudo ela só acumula armazenamento.
5. **Marcas:** as mesmas quatro tags.
6. **Revisar + criar** > **Criar**.

## Passo 2. Criar o contêiner e subir o CSV

1. Abra `stolistdev01` > **Armazenamento de dados** > **Contêineres** > **+ Contêiner**. Nome: `landing`. Nível de acesso: **Privado**.
2. Dentro de `landing`, clique em **+ Adicionar diretório** e crie `poc`.
3. Entre em `poc` > **Carregar** > selecione `data\poc\poc_pedidos.csv`.

O caminho final é `landing/poc/poc_pedidos.csv`.

## Passo 3. Criar o Data Factory

1. Portal > **Data factories** > **Criar**.
2. Grupo de recursos: `rg-olist-dev`. Nome: `adf-olist-dev-01` (único no mundo). Região: a mesma. Versão: **V2**.
3. Aba **Configuração do Git:** marque **Configurar o Git mais tarde**. A integração com o GitHub entra quando o repositório existir.
4. **Marcas** > **Revisar + criar** > **Criar**.

O Data Factory parado não custa nada. Ele só cobra por execução.

> Se você usar outro nome para o Data Factory, troque `adf-olist-dev-01` dentro de `sql\00_setup\002_usuario_adf.sql`.

## Passo 4. Dar permissões à identidade gerenciada do Data Factory

O Data Factory tem uma identidade própria no Microsoft Entra, com o mesmo nome dele. Com ela, nenhuma senha entra no pipeline.

**No storage:**

1. `stolistdev01` > **Controle de acesso (IAM)** > **Adicionar** > **Adicionar atribuição de função**.
2. Função: **Colaborador de Dados do Storage Blob** (Storage Blob Data Contributor).
3. Atribuir acesso a: **Identidade gerenciada** > **Selecionar membros** > Data Factory > `adf-olist-dev-01`.
4. **Examinar + atribuir**. A permissão pode levar alguns minutos para valer.

**No banco:**

1. No VS Code, conecte em `sqldb-olist` com a sua conta **Microsoft Entra** (não com o login SQL, senão o comando falha).
2. Rode `sql\00_setup\002_usuario_adf.sql`.
3. Rode `sql\stg\100_stg_poc_pedidos.sql`.
4. Desconecte.

## Passo 5. Criar os linked services no Data Factory

Abra `adf-olist-dev-01` > **Iniciar o estúdio**. No menu lateral, **Gerenciar** (ícone de maleta) > **Serviços vinculados** > **+ Novo**.

**Storage:**

- Tipo: **Azure Data Lake Storage Gen2**. Nome: `ls_adls_olist`.
- Tipo de autenticação: **Identidade gerenciada atribuída pelo sistema**.
- Selecione a assinatura e a conta `stolistdev01`.
- **Testar conexão** > **Criar**.

**Banco:**

- Tipo: **Banco de Dados SQL do Azure**. Nome: `ls_sqldb_olist`.
- Servidor `sql-olist-dev-01`, banco `sqldb-olist`.
- Tipo de autenticação: **Identidade gerenciada atribuída pelo sistema**.
- **Testar conexão** > **Criar**. Se o banco estiver pausado, o primeiro teste pode falhar por tempo esgotado. Tente de novo depois de um minuto.

## Passo 6. Criar o pipeline de cópia

1. Menu **Autor** (lápis) > **+** > **Pipeline**. Nome: `pl_poc_csv_to_sql`.
2. Arraste a atividade **Copiar dados** para a tela. Nome: `Copy_poc_pedidos`.
3. Aba **Origem** > **+ Novo** conjunto de dados:
   - **Azure Data Lake Storage Gen2** > formato **DelimitedText**. Nome: `ds_adls_poc_pedidos`.
   - Linked service: `ls_adls_olist`. Caminho: `landing` / `poc` / `poc_pedidos.csv`.
   - Marque **Primeira linha como cabeçalho**. Importar esquema: **Da conexão/repositório**.
4. Aba **Coletor** > **+ Novo** conjunto de dados:
   - **Banco de Dados SQL do Azure**. Nome: `ds_sql_stg_poc_pedidos`.
   - Linked service: `ls_sqldb_olist`. Tabela: `stg.poc_pedidos`.
   - Em **Script de pré-cópia**, coloque `TRUNCATE TABLE stg.poc_pedidos;`. Assim, rodar de novo não duplica as linhas.
5. Aba **Mapeamento** > **Importar esquemas**. Confira os quatro pares de colunas. A coluna `_load_date` fica sem mapeamento, porque o banco a preenche sozinho.
6. Aba **Configurações:** em **Unidades de integração de dados**, troque **Automático** por **2**.
7. Clique em **Depurar** (Debug) na barra superior e acompanhe na aba **Saída**. O status esperado é **Êxito**, com 5 linhas lidas e 5 gravadas.
8. Clique em **Publicar tudo** para salvar o pipeline no Data Factory.

## Passo 7. Conferir no banco

```sql
SELECT COUNT(*) AS linhas, SUM(order_value) AS total FROM stg.poc_pedidos;
```

Esperado: 5 linhas e total **830.14**. Desconecte ao terminar.

## Passo 8. Ler no Power BI Desktop

1. **Obter dados** > **Banco de Dados SQL do Azure**.
2. Servidor: `sql-olist-dev-01.database.windows.net`. Banco: `sqldb-olist`. Modo: **Importar**.
3. Autenticação: **Conta Microsoft** (entre com a conta do Azure) ou **Banco de dados** (login SQL).
4. No navegador, marque `stg.poc_pedidos` > **Carregar**.
5. Monte um cartão com a soma de `order_value` e confira os **830,14**.
6. Salve como `data\poc-f05.pbix`. Esse arquivo é só da prova; o projeto PBIP definitivo nasce na M-01.

Opcional, para juntar com a F-04: peça ao Claude para conectar a esse arquivo e criar a medida `Total Pedidos = SUM(poc_pedidos[order_value])`.

## Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| Teste do linked service do storage falha com 403 | Função IAM ainda propagando ou atribuída na identidade errada | Aguarde 5 minutos e confira a atribuição no IAM do storage |
| `Login failed for user '<token-identified principal>'` | Usuário do ADF não criado no banco | Rode `002_usuario_adf.sql` conectado com Entra |
| `CREATE USER ... FROM EXTERNAL PROVIDER` falha | Você está conectado com o login SQL | Reconecte com a conta Microsoft Entra |
| Erro de firewall no ADF | Exceção de serviços do Azure desmarcada | Servidor SQL > Rede > marque a exceção |
| Tempo esgotado na primeira tentativa | Banco pausado, acordando | Tente de novo após um minuto |
| Power BI não conecta | IP do computador mudou | Servidor SQL > Rede > adicione o IP atual |
| Erro de conversão de tipo na cópia | Mapeamento não importado | Aba Mapeamento > Importar esquemas |

## Conferir o critério de aceite

- [ ] `landing/poc/poc_pedidos.csv` no ADLS.
- [ ] Pipeline `pl_poc_csv_to_sql` com execução de depuração em **Êxito**, 5 linhas.
- [ ] `stg.poc_pedidos` com 5 linhas e total 830.14.
- [ ] Power BI Desktop mostrando os mesmos 830,14.
- [ ] Prints do pipeline e do cartão salvos em `docs\` (material para o case).
- [ ] Entrada no [diário de IA](diario-ia.md) e custo anotado em [custos.md](custos.md).

## Próximas histórias

- **F-06:** diário de uso de IA. O modelo já existe em `docs\diario-ia.md`; falta só preencher as entradas da F-01 à F-05.
- Depois disso, começa o **Épico 2 (Ingestão)**: A-01 estrutura as pastas do contêiner `landing` e A-02 carrega os 9 CSVs da Olist.
