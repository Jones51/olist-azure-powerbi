# R-08: camada de IA generativa no relatório

A cada carga, o pipeline envia a um modelo de linguagem os indicadores agregados de cada página e grava o texto devolvido em `gold.ai_insights`. O relatório mostra esse texto na faixa de insight. A pergunta central da página executiva é "estamos batendo a meta?", com a meta definida como a receita do mesmo período do ano anterior mais 10%.

```
gold (indicadores agregados)
   └─ gold.usp_get_ai_requests ──► Data Factory: pl_generate_ai_insights
                                      ├─ lê a chave no Key Vault (identidade gerenciada)
                                      ├─ chama a API do Gemini, uma vez por página
                                      └─ gold.usp_save_ai_insight ──► gold.ai_insights ──► Power BI
```

## Decisões

- **Fornecedor:** Gemini, pela API do Google AI Studio, com chave gratuita. O nome do modelo é parâmetro do pipeline (`model_name`), então trocar de modelo não exige mudar código. O padrão `gemini-3.8-flash` é o modelo dos exemplos da documentação oficial em novembro de 2026; confira em <https://aistudio.google.com/rate-limit> quais modelos e limites a sua chave tem no plano gratuito, porque a documentação não publica esses números.
- **O que sai do banco:** só números agregados de um dataset público (receita, pedidos, taxas, notas, nomes de categoria e estado). Nenhuma linha de pedido ou cliente. No plano gratuito o Google pode usar o conteúdo enviado para melhorar os produtos dele, o que não é problema para estes dados, mas seria para dados reais de clientes.
- **Chave:** fica somente no Azure Key Vault. Não vai para o repositório, para o chat nem para parâmetro de pipeline. O Data Factory lê com a identidade gerenciada, e a saída da leitura fica oculta no histórico.
- **Período do texto:** janeiro até o último mês completo (agosto de 2018) contra os mesmos meses do ano anterior, igual à medida `Data Cutoff Date` do modelo.
- **Quando o texto aparece:** na visão padrão de cada página (ano de 2018, todos os meses e sem filtro de categoria ou região). Com outra seleção, a faixa volta ao texto por regra (`... Insight Rule`), porque o texto da IA foi escrito para o período padrão e ficaria errado para um recorte diferente.
- **Custo:** a API é gratuita dentro dos limites. O Key Vault cobra por operação (US$ 0,03 por 10 mil, conforme `docs/custos.md`; valor não reconferido hoje, a página de preços não exibiu o número). São 1 leitura por execução.

## Passo 1: tabela e procedimentos no banco

1. No VS Code, conectado ao `sqldb-olist`, execute `sql/gold/320_gold_ai_insights.sql`.
2. O script termina com duas consultas. A primeira mostra os três pedidos que serão enviados. Leia a coluna `prompt_text` e compare com o relatório em 2018: receita R$ 7.385.906 contra R$ 3.113.000, atraso de 7,7% contra 3,5%, nota 4,30 no prazo e 2,24 com atraso. A segunda mostra `gold.ai_insights`, ainda vazia.

A permissão do Data Factory já existe: `EXECUTE` no schema `gold` (script 004) e escrita pela função `db_datawriter`.

## Passo 2: Key Vault com a chave

1. No portal, crie um **Cofre de chaves** no grupo `rg-olist-dev`, região East US, nome `kv-olist-dev-001` (o nome é global; se estiver em uso, acrescente um sufixo e use o mesmo nome no passo 3). Tipo de preço **Standard**. Em **Configuração de acesso**, mantenha **Controle de acesso baseado em função do Azure**.
2. No cofre, em **Controle de acesso (IAM)**, adicione duas atribuições de função:
   - **Responsável pelos Segredos do Cofre de Chaves** (Key Vault Secrets Officer) para o seu usuário, para poder criar o segredo.
   - **Usuário de Segredos do Cofre de Chaves** (Key Vault Secrets User) para a identidade gerenciada `adf-olist-dev-01`, para o pipeline poder ler. Na aba Membros, marque **Identidade gerenciada** e escolha o tipo Data Factory (V2).

   O caminho é o botão **Adicionar > Adicionar atribuição de função** (a aba Funções só lista as definições). Na busca de funções, pesquise por `Segredos`: o portal em português não encontra os nomes em inglês. Ser Proprietário da assinatura não dá acesso aos segredos; sem essas funções a leitura falha com `ForbiddenByRbac`.
3. Em **Objetos > Segredos**, clique em **Gerar/Importar**, nome `gemini-api-key`, e cole a chave do Google AI Studio no campo de valor. A atribuição de função pode levar alguns minutos para valer.

## Passo 3: pipeline no Data Factory

Crie o pipeline `pl_generate_ai_insights`. O JSON de referência está em `pipelines/adf/pipeline/pl_generate_ai_insights.json`; o caminho mais rápido é criar um pipeline vazio com esse nome, abrir o código (ícone `{}`) e colar o conteúdo. Se preferir montar na tela:

**Parâmetros:** `model_name` (String, padrão `gemini-3.8-flash`) e `key_vault_secret_url` (String, padrão `https://kv-olist-dev-001.vault.azure.net/secrets/gemini-api-key`).

1. **Web `Get_gemini_key`**: URL `@concat(pipeline().parameters.key_vault_secret_url, '?api-version=7.5')`, método GET, autenticação **Identidade Gerenciada Atribuída pelo Sistema**, recurso `https://vault.azure.net`. Na aba Geral, marque **Saída segura**.
2. **Pesquisa `Get_requests`**: conjunto de dados `ds_sql_stg_table` (parâmetro `table` = `bcb_sgs`, só para apontar a conexão), **Usar consulta: Procedimento armazenado**, `[gold].[usp_get_ai_requests]`, e desmarque **Somente a primeira linha**.
3. **ForEach `ForEach_page`**: marque **Sequencial**; itens `@activity('Get_requests').output.value`. Dentro dele:
   - **Web `Call_model`**: URL `@concat('https://generativelanguage.googleapis.com/v1beta/models/', pipeline().parameters.model_name, ':generateContent')`, método POST, corpo `@json(item().request_body)`, cabeçalhos `Content-Type` = `application/json` e `x-goog-api-key` = `@activity('Get_gemini_key').output.value`. Na aba Geral, marque **Entrada segura** (esconde o cabeçalho com a chave) e 1 nova tentativa com intervalo de 60 segundos.
   - **Procedimento armazenado `Save_insight`**: serviço vinculado `ls_sqldb_olist`, `[gold].[usp_save_ai_insight]`, parâmetros (todos String): `page_name` = `@item().page_name`, `insight_text` = `@activity('Call_model').output.candidates[0].content.parts[0].text`, `model_name` = `@pipeline().parameters.model_name`, `period_label` = `@item().period_label`.

Depure o pipeline. Com sucesso, `SELECT * FROM gold.ai_insights` devolve três linhas. Publique.

Depois, no `pl_orchestrate_load`, acrescente uma atividade **Executar Pipeline** `Generate_ai_insights` depois de `Load_gold`, chamando `pl_generate_ai_insights`. Se a IA falhar (limite do plano gratuito, por exemplo), a carga dos dados já terminou e os textos anteriores continuam na tabela.

## Passo 4: relatório

O modelo já tem a tabela `AI Insights` e as medidas `Overview Insight`, `Sales Insight` e `Delivery Insight` leem dela. Abra o `OlistAnalytics.pbip` e atualize os dados. Nas três páginas, com o ano em 2018 e sem outros filtros, a faixa de insight deve começar com "AI insight ·".

## Se algo falhar

- `Get_requests` com `SqlFailedToConnect` e "timeout already expired": o banco estava pausado (oferta gratuita com pausa automática) e leva cerca de um minuto para voltar. Execute de novo. Por isso a atividade tem 2 novas tentativas com intervalo de 60 segundos.
- `Get_gemini_key` com 403: a função do passo 2 ainda não propagou ou foi dada à identidade errada.
- `Call_model` com 400: o modelo escolhido não aceita `thinkingConfig`. Troque `model_name` por um modelo listado na sua chave ou remova esse trecho em `gold.usp_get_ai_requests`.
- `Call_model` com 404: nome de modelo inexistente. `Call_model` com 429: limite do plano gratuito, tente de novo em um minuto.
- `Save_insight` falha com "incomplete sentence": o modelo cortou a frase no limite de saída; o texto anterior é mantido. Execute o pipeline de novo ou aumente `maxOutputTokens` em `gold.usp_get_ai_requests` (o limite também conta os tokens de raciocínio do modelo; com 1.000 a primeira execução cortou um texto, por isso está em 4.000).
- `Save_insight` falha com "empty text": o modelo devolveu texto vazio; o texto anterior é mantido.

Este fluxo foi escrito a partir da documentação e ainda não foi executado.
