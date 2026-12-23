# Como interpretar a análise de performance

Guia para repetir à mão a análise registrada em `baseline.md`. São duas perguntas diferentes, cada uma com a sua ferramenta:

| Pergunta | Ferramenta | Arquivo |
|---|---|---|
| Qual visual demora e em que etapa? | Performance Analyzer (Power BI Desktop) | `perf-baseline.json` |
| O que ocupa memória no modelo? | VertiPaq Analyzer (DAX Studio) | `model-baseline.vpax` |

## 1. Performance Analyzer: onde o tempo é gasto

No Desktop: guia **Otimizar > Performance Analyzer**, depois **Iniciar gravação** e **Atualizar visuais**. Faça isso uma vez por página.

Cada visual aparece com o tempo total e, ao expandir, três parcelas:

| Parcela | O que é | Se for a maior, o problema está em |
|---|---|---|
| **Consulta DAX** | Tempo que o motor levou para calcular os números | Medida ou modelo (relações, cardinalidade, colunas pesadas) |
| **Exibição visual** | Tempo para desenhar o resultado na tela | Visual com pontos demais, visual personalizado, imagens |
| **Outros** | Espera na fila enquanto os outros visuais rodam | Quantidade de visuais na página |

Como ler:

1. Ordene pela duração total e olhe os três primeiros. A referência do projeto é 1 segundo por visual.
2. Abra o mais lento e veja qual parcela domina. É isso que diz onde mexer.
3. Se for a **Consulta DAX**, clique em **Copiar consulta** e cole no DAX Studio para investigar (seção 3).
4. Se for **Outros** em quase todos, a página tem visuais demais. Aqui cada página tem mais de 30 elementos, e foi por isso que visuais com 20 ms de DAX apareceram com 400 a 900 ms no total.

Neste relatório, só um visual tinha a consulta DAX como parcela relevante: "Review score by delivery delay", com 163 a 354 ms.

Para abrir o `perf-baseline.json` à mão, ele é uma lista de eventos. Os que interessam têm o nome `Visual Container Lifecycle` (um por visual, com início e fim) e, ligados a ele pelo `parentId`, `Execute DAX Query` e `Render`. Na prática é mais fácil ler o painel do Desktop; o arquivo serve como evidência e para comparar depois.

## 2. VertiPaq Analyzer: o que pesa no modelo

No DAX Studio, conectado ao arquivo aberto no Desktop: **Advanced > View Metrics**. Para guardar o resultado, **Advanced > Export Metrics** gera o `.vpax`, que pode ser reaberto depois com **Advanced > Import Metrics**.

Abas e colunas que importam:

| Onde | Coluna | Como ler |
|---|---|---|
| Tables | **Total Size** e **% DB** | Quais tabelas concentram a memória |
| Columns | **Cardinality** | Quantidade de valores distintos. É o que mais encarece uma coluna |
| Columns | **Dictionary** | Lista dos valores distintos. Cresce muito em texto longo |
| Columns | **Data** | Os índices de cada linha, já comprimidos |
| Columns | **Hier Size** | Hierarquia usada pelo Excel. Dispensável em coluna oculta |
| Columns | **Encoding** | `HASH` usa dicionário, `VALUE` guarda o número direto e não tem dicionário |
| Columns | **% DB** | Participação da coluna no modelo inteiro |

Como ler:

1. Na aba **Columns**, ordene por **Total Size** e olhe as dez primeiras.
2. Para cada uma, pergunte: é usada em medida, relação ou visual? Se não for, remova.
3. Se for usada e for texto com cardinalidade alta, veja se dá para trocar por um inteiro.
4. Chave inteira com `HASH` e dicionário grande é candidata a codificação por valor.

Neste modelo, a regra do passo 2 achou cinco identificadores em texto sem uso (17,5 MB de 63,3 MB). O motivo do peso é sempre o mesmo: cada `order_id` é um texto de 32 caracteres com quase 100 mil valores distintos, então o dicionário sozinho passa de 4 MB.

## 3. DAX Studio, Server Timings: por que uma consulta é lenta

Use quando o Performance Analyzer apontar a Consulta DAX como parcela dominante.

1. Cole a consulta copiada do Performance Analyzer.
2. Ligue **Server Timings** e rode com **Clear Cache then Run**, para não medir resultado em cache.
3. Leia os dois totais:

| Parcela | O que é | Como reduzir |
|---|---|---|
| **SE** (storage engine) | Leitura das colunas comprimidas. Roda em paralelo | Menos cardinalidade, menos colunas, relações mais simples |
| **FE** (formula engine) | Lógica do DAX, linha a linha, em uma única thread | Reescrever a medida: evitar iteradores sobre muitas linhas, `FILTER` em tabela inteira, `IF` dentro de `SUMX` |

Também vale olhar a quantidade de **SE Queries**. Muitas consultas pequenas costumam indicar uma medida que itera em vez de agregar.

## 4. Ordem de trabalho

1. Medir e guardar a linha de base (os dois arquivos).
2. Mudar uma coisa de cada vez.
3. Medir de novo com os mesmos passos e conferir que os números de negócio não mudaram.
4. Registrar o antes e depois.
