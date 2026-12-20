# R-06: navegação, dica de ferramenta e acessibilidade

Estado em 20/12/2026. Tudo abaixo é aplicado por `scripts/build_report.py` (função `accessibility` e página `pg90TooltipDetail`), então vale para as três páginas e para as próximas.

## O que foi feito

| Item | Como ficou |
|---|---|
| Navegação | Botões no cabeçalho das três páginas, com a página atual destacada (feito na R-03) |
| Texto alternativo | Todo visual com dado ou ação tem texto alternativo em inglês: botões, filtros, título, indicadores, variações, minigráficos, faixa de insight, gráficos e tabelas |
| Ordem de tabulação | Segue a ordem de leitura: navegação, filtros, título, indicadores (valor, variação e tendência de cada um), insight, gráficos e rodapé. Formas decorativas ficam por último |
| Dica de ferramenta | Página oculta `Tooltip: detail` (320 x 240) ligada aos gráficos de barras: ao passar o mouse, mostra receita, pedidos, taxa de atraso, dias de entrega e nota do item |
| Contraste | Medido pela fórmula do WCAG 2.1; dois textos corrigidos (tabela abaixo) |

## Contraste medido

O mínimo do WCAG AA é 4,5:1 para texto e 3:1 para elementos gráficos.

| Par | Razão | Situação |
|---|---|---|
| Título branco sobre a faixa escura (`#0F172A`) | 17,9 | Ok |
| Valores e títulos (`#0F172A`) sobre branco | 17,9 | Ok |
| Legendas e subtítulos (`#64748B`) sobre branco | 4,8 | Ok |
| Botão inativo (`#CBD5E1` sobre `#1E293B`) | 9,9 | Ok |
| Botão ativo: branco sobre `#257DE0` | 4,1 | Corrigido: fundo `#1B6AC9` |
| Rodapé: `#94A3B8` sobre o fundo `#F1F5F9` | 2,3 | Corrigido: texto `#475569` (6,9) |
| Texto de alerta em vermelho (`#DC3C3D`) sobre branco | 4,4 | Pendente: a cor vem de medidas do modelo; trocar por um vermelho mais escuro só para texto |
| Barras e linhas em azul (`#257DE0`) sobre branco | 4,1 | Ok (elemento gráfico) |
| Barras cinza (`#CBD5E1`) e linha do ano anterior (`#94A3B8`) sobre branco | 1,5 e 2,6 | Aceito: o cinza é o recuo proposital do que não é destaque, e toda barra tem rótulo de valor em texto escuro |

A cor nunca é o único sinal: as variações trazem seta e sinal, e as tabelas trazem o número ao lado da cor.

## Como conferir no Desktop

1. Abrir `powerbi\OlistAnalytics.pbip`. Deve existir uma quarta página, oculta, chamada `Tooltip: detail`.
2. Passar o mouse sobre uma barra em qualquer gráfico de barras: a dica deve mostrar os cinco indicadores daquele item.
3. Em **Exibição > Seleção > Ordem de tabulação**, conferir a sequência descrita acima.
4. Selecionar um gráfico e abrir **Formato > Geral > Texto Alt** para ver o texto.
5. Opcional: no painel Seleção, ocultar da ordem de tabulação as formas e os textos dos botões (itens `NavPill` e `NavText`), que são decorativos.

## Se algo não abrir

A página de dica de ferramenta é a parte nova e não testada. Para voltar ao estado anterior: `git checkout -- powerbi/OlistAnalytics.Report/definition/pages` e mover a pasta `pg90TooltipDetail` para `data\_to_delete`.
