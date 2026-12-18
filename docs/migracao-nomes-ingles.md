# Migração dos nomes para inglês

Objetivo: aplicar no Azure o padrão de nomes em inglês definido em [`naming-conventions.md`](naming-conventions.md). Os arquivos do repositório já estão no padrão novo. Este roteiro leva o banco, o Data Lake e o Data Factory para o mesmo estado, e termina com a execução da T-06, que serve de teste de ponta a ponta.

**Custo:** nenhum recurso novo. A execução completa do passo 4 custa cerca de US$ 0,20.

**Tempo estimado:** 40 minutos.

**Aviso:** os scripts e os arquivos JSON foram escritos pelo Claude e não foram executados no seu ambiente. A lógica do SQL é a mesma que você já executou e conferiu, só com nomes novos. Os arquivos JSON do Data Factory foram montados a partir dos guias e do código que você colou, não exportados do seu ambiente, então o passo 3 é o mais sujeito a ajuste.

**Nada se perde.** Os dados brutos no Data Lake e nas tabelas `stg` não são apagados. As tabelas `core` e `gold` são removidas e recriadas a partir da `stg` em menos de um minuto.

## Ordem

1. Data Lake: renomear uma pasta.
2. Banco: remover os objetos antigos, criar os novos, carregar e conferir.
3. Data Factory: atualizar 5 conjuntos de dados e 3 pipelines, e criar o orquestrador.
4. Executar o orquestrador e conferir. É a T-06.

Entre os passos 2 e 3, os pipelines publicados ficam desatualizados em relação ao banco. Não execute nenhum pipeline até terminar o passo 3.

## Passo 1. Data Lake

1. No portal, abra a conta `stolistdev0001` > **Navegador de armazenamento** > **Contêineres de blob** > `landing` > `bcb`.
2. Na pasta `sgs_1_dolar`, clique nos três pontos e escolha **Renomear**. Novo nome: `sgs_1_usd`.

Se a opção Renomear não aparecer, não crie uma pasta nova. Me avise, que eu ajusto o parâmetro do pipeline para o nome atual.

## Passo 2. Banco

No VS Code, conectado ao **`sqldb-olist`**, execute nesta ordem:

| Ordem | Arquivo | O que faz |
|---|---|---|
| 1 | `sql\migrations\001_rename_to_english.sql` | Remove tabelas, procedimentos, função e visão com nome em português. Renomeia a coluna `serie_codigo` da `stg.bcb_sgs` |
| 2 | `sql\core\200_core_tables.sql` | Recria `core.bcb_sgs` e cria `core.load_log` |
| 3 | `sql\core\210_core_procedures.sql` | Cria os procedimentos `core.usp_load_*` |
| 4 | `sql\gold\300_gold_tables.sql` | Cria as tabelas `gold` em inglês |
| 5 | `sql\gold\310_gold_procedures.sql` | Cria os procedimentos `gold.usp_load_*` |
| 6 | `sql\00_setup\004_adf_procedure_permission.sql` | Permite ao Data Factory executar os procedimentos |

O script 1 termina com uma conferência que **não deve devolver nenhuma linha**. Se devolver, é um objeto que ainda está com nome em português: me envie o resultado.

Depois, carregue e confira:

```sql
EXEC core.usp_load_all;
EXEC gold.usp_load_all;
```

Em seguida execute `sql\quality\910_check_core.sql` e `sql\quality\920_check_gold.sql`. Nos dois, a coluna `difference` deve estar toda zerada, com os mesmos números de antes. Isso prova que a troca de nomes não mudou nenhum dado.

Se algo falhar neste passo, pare aqui e me envie a mensagem. O Data Factory ainda não foi tocado.

## Passo 3. Data Factory

Os arquivos em `pipelines\adf\` têm a definição final de cada objeto. O caminho mais rápido é colar o conteúdo de cada um na visão de código do estúdio.

**Como atualizar um objeto**

1. Abra o objeto no estúdio do Data Factory.
2. Se o nome muda, troque primeiro o nome no painel **Propriedades**. O estúdio atualiza sozinho as referências a ele.
3. Clique no botão `{}` no canto superior direito.
4. Apague todo o conteúdo, cole o conteúdo do arquivo correspondente e clique em **OK**.

Faça os conjuntos de dados antes dos pipelines.

**Conjuntos de dados**

| Nome atual | Nome novo | Arquivo em `pipelines\adf\dataset\` |
|---|---|---|
| `ds_adls_landing_csv` | o mesmo | `ds_adls_landing_csv.json` |
| `ds_adls_landing_json` | o mesmo | `ds_adls_landing_json.json` |
| `ds_adls_landing_binario` | `ds_adls_landing_binary` | `ds_adls_landing_binary.json` |
| `ds_sql_stg_tabela` | `ds_sql_stg_table` | `ds_sql_stg_table.json` |
| `ds_http_bcb_sgs` | o mesmo | `ds_http_bcb_sgs.json` |

O que muda neles: os parâmetros `pasta`, `arquivo` e `tabela` passam a se chamar `folder`, `file` e `table`.

**Pipelines**

| Nome | Arquivo em `pipelines\adf\pipeline\` | O que muda |
|---|---|---|
| `pl_ingest_bcb_sgs` | `pl_ingest_bcb_sgs.json` | Parâmetros `series_code`, `series_folder`, `start_date`, `end_date`. Atividade `Copy_sgs_to_landing` |
| `pl_load_stg_olist` | `pl_load_stg_olist.json` | Parâmetro `files`, com itens `file` e `table`. Atividades `ForEach_file` e `Copy_csv_to_stg` |
| `pl_load_stg_bcb` | `pl_load_stg_bcb.json` | Itens `code` e `folder`, pasta `sgs_1_usd`, coluna adicional `series_code`. Atividades `Truncate_stg_bcb`, `ForEach_series` e `Copy_json_to_stg` |

**Pipeline novo, o orquestrador da T-06**

1. Crie um pipeline novo e dê o nome `pl_orchestrate_load` em **Propriedades**.
2. Clique em `{}`, cole o conteúdo de `pipelines\adf\pipeline\pl_orchestrate_load.json` e clique em **OK**.
3. Devem aparecer quatro atividades em linha, unidas por setas verdes: `Load_stg_olist`, `Load_stg_bcb`, `Load_core` e `Load_gold`.

**Validar e publicar**

1. Clique em **Validar tudo**. O esperado é nenhum erro.
2. Clique em **Publicar tudo**.

Três cuidados:

- Colar o arquivo substitui a definição inteira do objeto. Se você tinha ajustado algo à mão, como as unidades de integração de dados da cópia, vale o que está no arquivo. Os arquivos usam 4 unidades na cópia da Olist.
- Os serviços vinculados (`ls_adls_olist`, `ls_sqldb_olist`, `ls_http_bcb`) não mudam e não devem ser tocados.
- Se a visão de código recusar um arquivo ou a validação apontar erro, não force. Me envie a mensagem, e eu corrijo o arquivo. A alternativa é fazer pela tela, seguindo os guias `setup-ingestao-a03.md` e `setup-ingestao-a05.md`, que já estão com os nomes novos.

## Passo 4. Executar e conferir (T-06)

1. Abra o `pl_orchestrate_load`, clique em **Depurar** e confirme o `load_date`.
2. Na aba **Saída**, as quatro atividades devem terminar como **Bem-sucedido**. Leva cerca de 6 minutos.
3. No VS Code, confirme que o banco foi atualizado por esta execução:

```sql
SELECT table_name, stg_rows, core_rows, executed_at
FROM core.load_log
WHERE executed_at >= DATEADD(MINUTE, -30, SYSUTCDATETIME())
ORDER BY load_log_id;
```

Devem voltar 10 linhas com horário de agora, em UTC.

4. Execute `sql\quality\900_check_stg.sql` e `sql\quality\920_check_gold.sql`. A coluna `difference` deve estar toda zerada.

O detalhe de cada atividade do orquestrador está em [`setup-orquestracao-t06.md`](setup-orquestracao-t06.md).

## Passo 5. Fechar

1. Feche a conexão no VS Code.
2. Guarde em `img\` um print do orquestrador com as quatro atividades e um da aba Saída.
3. Registre no `docs\diario-ia.md` a decisão de padronizar em inglês e o que precisou de ajuste.
4. Rode `git push`.

## O que ficou de fora

- **A prova de conceito da F-05** continua com os nomes antigos: o pipeline `pl_poc_csv_to_sql`, os dois conjuntos de dados dele, a tabela `stg.poc_pedidos` e o arquivo `poc_pedidos.csv`. Ela não é mais usada. Sugiro apagar esses itens em vez de renomear, mas a decisão é sua.
- **O idioma dos guias.** Os guias em `docs\` continuam em português, com os nomes técnicos em inglês.
- **Os arquivos JSON ainda não são a integração Git do Data Factory.** Eles servem de referência e de atalho. Quando a integração Git for ligada, o próprio Data Factory passa a gravar nessa pasta.
