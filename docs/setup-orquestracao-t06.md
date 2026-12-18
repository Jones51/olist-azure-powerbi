# T-06: orquestração no Data Factory

Objetivo: um pipeline único que, em uma execução, atualiza `stg`, `core` e `gold` em ordem. Ele reaproveita os dois pipelines de carga que você já publicou e chama os procedimentos criados na T-01 e na camada `gold`.

![Flow of the pl_orchestrate_load pipeline: Olist load, Central Bank load, core procedure and gold procedure, in sequence](img/orchestration-pipeline.png)

O diagrama foi feito com a skill `diagram-design`. A origem editável é [`img/orchestration-pipeline.html`](img/orchestration-pipeline.html) e a versão vetorial é [`img/orchestration-pipeline.svg`](img/orchestration-pipeline.svg).

**Custo estimado:** cerca de US$ 0,20 por execução completa. Quase tudo vem das 11 cópias, que cobram no mínimo 1 minuto cada a US$ 0,25 por DIU-hora com 4 DIUs. As atividades de orquestração custam US$ 1 por 1.000 execuções, e os procedimentos usam a cota gratuita do banco. Preços conferidos na página oficial do Azure em 10/12/2026. Não há custo com o pipeline parado, porque ele não terá agendamento.

**Tempo estimado:** 20 minutos, mais uns 6 minutos de execução.

**Aviso:** o guia foi escrito pelo Claude e não foi executado pelo Claude no seu Data Factory. A conferência do passo 5 é o que valida.

## O que será criado

| Item | Nome | Função |
|---|---|---|
| Pipeline | `pl_orchestrate_load` | Chama as quatro etapas em sequência |
| Script SQL | `sql\00_setup\004_adf_procedure_permission.sql` | Dá ao Data Factory permissão explícita para executar os procedimentos |

Nenhum conjunto de dados ou serviço vinculado novo. O pipeline usa o `ls_sqldb_olist` que já existe.

## Passo 1. Permissão no banco

No VS Code, conectado ao **`sqldb-olist`**, execute `sql\00_setup\004_adf_procedure_permission.sql`.

O resultado da conferência deve ter duas linhas, `core` e `gold`, com `EXECUTE` e `GRANT`.

Por que isso basta: o Data Factory só recebe permissão de executar os procedimentos. Ele não precisa de permissão direta nas tabelas `core` e `gold`, porque quem lê e grava nelas é o procedimento.

> **Atalho.** O pipeline inteiro está pronto em `pipelines\adf\pipeline\pl_orchestrate_load.json`. Em vez de montar pela tela, crie um pipeline com o nome `pl_orchestrate_load`, clique em `{}`, cole o conteúdo do arquivo e clique em **OK**. Os passos 2 a 4 abaixo descrevem o mesmo resultado, feito pela tela.
>
> Se os objetos do Data Factory ainda estiverem com nomes em português, siga antes o roteiro [`migracao-nomes-ingles.md`](migracao-nomes-ingles.md).

## Passo 2. Criar o pipeline e o parâmetro

1. No estúdio do Data Factory, em **Autor**, crie um pipeline novo.
2. Em **Propriedades**, dê o nome `pl_orchestrate_load`.
3. Clique em uma área vazia da tela e abra a aba **Parâmetros**.
4. Clique em **Novo** e crie `load_date`, tipo **Cadeia de Caracteres**, valor padrão `2026-12-16`.

Esse valor é o nome da pasta `load_date=...` onde estão os arquivos no Data Lake.

## Passo 3. As duas cargas de staging

Em **Atividades**, abra o grupo **Geral** e arraste **Executar Pipeline** para a tela duas vezes.

**Primeira atividade**

1. Aba **Geral**: nome `Load_stg_olist`.
2. Aba **Configurações**: em **Pipeline invocado**, escolha `pl_load_stg_olist`.
3. Deixe marcada a opção **Aguardar conclusão**. Sem ela, a etapa seguinte começaria antes de a cópia terminar.
4. Em **Parâmetros**, vão aparecer `load_date` e `files`. Em `load_date`, use **Adicionar conteúdo dinâmico** e informe `@pipeline().parameters.load_date`. **Não mexa em `files`**: ele já vem com a lista dos 9 arquivos, que é o valor padrão do pipeline.

**Segunda atividade**

1. Aba **Geral**: nome `Load_stg_bcb`.
2. Aba **Configurações**: pipeline invocado `pl_load_stg_bcb`, com **Aguardar conclusão** marcada.
3. Em `load_date`, informe `@pipeline().parameters.load_date` por conteúdo dinâmico. Não mexa em `series`.

**Ligação entre as duas:** arraste a caixinha verde (✓) na borda direita de `Load_stg_olist` até `Load_stg_bcb`. A seta verde significa "só execute a próxima se esta terminar com sucesso".

Se o campo `files` ou `series` aparecer vazio em vez de preenchido, copie o valor padrão do pipeline de origem (aba Parâmetros dele) e cole.

## Passo 4. Os dois procedimentos

No grupo **Geral**, arraste **Procedimento armazenado** para a tela duas vezes.

**Terceira atividade**

1. Aba **Geral**: nome `Load_core`. Em **Tempo limite**, troque `0.12:00:00` por `0.00:10:00`, que são 10 minutos. A carga leva menos de 1 minuto, e um limite curto evita que algo travado fique consumindo a cota do banco.
2. Aba **Configurações**: serviço vinculado `ls_sqldb_olist`.
3. Em **Nome do procedimento armazenado**, escolha `[core].[usp_load_all]` na lista. Se a lista não carregar, marque **Editar** e digite `core.usp_load_all`.
4. Não há parâmetros para preencher.

**Quarta atividade**

1. Aba **Geral**: nome `Load_gold`, tempo limite `0.00:10:00`.
2. Aba **Configurações**: serviço vinculado `ls_sqldb_olist`, procedimento `[gold].[usp_load_all]`.

**Ligações:** arraste a caixinha verde de `Load_stg_bcb` até `Load_core`, e a de `Load_core` até `Load_gold`. O pipeline deve ficar com quatro caixas em linha, unidas por três setas verdes.

## Passo 5. Validar, depurar e conferir

1. Clique em **Validar**. O esperado é "O pipeline foi validado".
2. Clique em **Depurar** e confirme o `load_date`.
3. Acompanhe na aba **Saída**. Devem aparecer as quatro atividades com status **Bem-sucedido**, mais as atividades internas dos dois pipelines de carga. A execução inteira leva cerca de 6 minutos.
4. No VS Code, execute esta consulta para confirmar que o banco foi atualizado por esta execução:

```sql
SELECT table_name, stg_rows, core_rows, executed_at
FROM core.load_log
WHERE executed_at >= DATEADD(MINUTE, -30, SYSUTCDATETIME())
ORDER BY load_log_id;
```

Devem voltar 10 linhas com horário de agora. O horário está em UTC, 3 horas à frente de Brasília.

5. Execute `sql\quality\920_check_gold.sql`. A coluna `difference` deve continuar toda zerada. É a prova de que o caminho automático produz o mesmo resultado que a execução manual.

## Passo 6. Publicar e fechar

1. Clique em **Publicar tudo**.
2. **Não crie gatilho.** A fonte da Olist é estática, então o pipeline roda sob demanda. Um agendamento só geraria custo.
3. Feche a conexão no VS Code.
4. Guarde em `img\` um print da tela do pipeline com as quatro atividades e um da aba Saída com tudo bem-sucedido.
5. Registre a história em `docs\diario-ia.md` e rode `git push`.

## Se der erro

| Erro | Causa provável | O que fazer |
|---|---|---|
| "BadRequest" sem mensagem ao depurar | Expressão sem `@` em algum campo | Confira os dois campos `load_date` das atividades Executar Pipeline |
| `ForEach_file` ou `ForEach_series` falha com `the result of the evaluation of 'foreach' expression ... is of type 'String'` | A atividade Executar Pipeline entrega o parâmetro do tipo Matriz como texto | Nos pipelines filhos, use `@json(string(pipeline().parameters.files))` e `@json(string(pipeline().parameters.series))` no campo Itens, e deixe `files` e `series` fora da chamada. Aconteceu na primeira execução, em 17/12/2026 |
| `Load_stg_olist` falha logo no começo, com erro de conexão ou tempo esgotado | Banco pausado, acordando | Espere um minuto e depure de novo |
| `The EXECUTE permission was denied on the object 'usp_load_all'` | Passo 1 não foi executado no banco certo | Rodar o script 004 no `sqldb-olist` |
| `Could not find stored procedure` | Nome digitado sem o schema | Usar `core.usp_load_all` e `gold.usp_load_all` |
| `Load_core` ou `Load_gold` falha com mensagem do SQL | Regra de dados violada | Me envie a mensagem. As tabelas ficam como estavam, por causa da transação |
| A execução dura muito mais que 10 minutos | Cópia aguardando recurso do Azure | Normal em horários de pico. Só as cópias demoram, os procedimentos são rápidos |

## O que fica de fora, de propósito

- **A chamada à API do Banco Central** (`pl_ingest_bcb_sgs`) não entra no orquestrador. As séries de 2016 a 2018 não mudam, então não há motivo para baixá-las de novo a cada carga. Se um dia o período for ampliado, ela vira a primeira etapa.
- **Verificações de qualidade que interrompem o pipeline** são a história T-02, de prioridade 2. Hoje a conferência é manual, pelo script 920.

## Próximas histórias

- **Épico 4 (M-01 em diante):** conectar o Power BI Desktop ao `gold` e montar o modelo semântico com o Claude via MCP.
- **T-02, T-07 e T-08 (P2):** qualidade automática, recriação do banco só pelos scripts e dicionário de dados.
