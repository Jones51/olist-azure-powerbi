# ADR-0006: Azure como base dos dados, Power BI Service para publicação e Fabric só para comparação

- **Data:** 2026-12-16
- **Status:** aceita (aprovada pelo Joao em 2026-12-16)

## Contexto
O case foi desenhado 100% no Azure (ADF, ADLS Gen2 e Azure SQL gratuito com `stg`, `core` e `gold`), com o Power BI Desktop gratuito. Em 16/12/2026 o Joao criou um tenant Microsoft Entra próprio e ativou o teste do Microsoft Fabric, que inclui o Power BI Service. O objetivo do case é mostrar as práticas atuais de um projeto de dados, com custo justificado. A pergunta: continuar 100% Azure, migrar tudo para o Fabric ou combinar.

Fatos que pesam na decisão (fontes ao fim):

- **Teste do Fabric:** 60 dias pela documentação atual. Capacidade F4 ou F64, 1 TB no OneLake, até 3 bancos SQL e uma licença individual equivalente ao Premium Per User.
- **IA no teste:** Copilot, agentes de dados e funções de IA **não** funcionam na capacidade de avaliação. O Copilot exige uma capacidade paga F2 ou P1, no mínimo.
- **Fim do teste:** o workspace volta para o modo Pro. Itens que não são do Power BI (Lakehouse, notebooks, pipelines) ficam inativos, e os dados no OneLake ficam guardados por 7 dias, depois podem ser apagados. Itens do Power BI continuam, mas compartilhar exige Pro.
- **Custo depois do teste:** F2 a US$ 0,36 por hora (US$ 0,18 por CU-hora), cerca de US$ 262,80 por mês ligada 24 horas, ou US$ 156,33 por mês com reserva de 1 ano. OneLake a US$ 0,023 por GB-mês. Power BI Pro a US$ 14 e PPU a US$ 24 por usuário/mês. O teto atual do projeto é R$ 10 por mês.
- **Dois diretórios:** a assinatura Azure e o banco `sqldb-olist` estão no diretório da conta Microsoft pessoal. O Fabric e o Power BI Service estão no tenant novo. O Service não autentica no banco com uma conta do tenant novo sem configuração extra.

## Alternativas consideradas
| Alternativa | Prós | Contras | Custo |
|---|---|---|---|
| Continuar 100% Azure, só Desktop | Permanente, custo perto de zero, nada a refazer | Nada publicado; RLS/OLS não imposto a terceiros; sem ciclo de vida (Git do workspace, Dev → Prod) | ~US$ 0 |
| **Híbrido: Azure como base, Service para publicação, Fabric em épico de comparação** | Mantém o que já funciona; adiciona publicação, Git do workspace, pipeline de implantação, atualização agendada e RLS imposto; compara Fabric com números reais | Um épico a mais; o que é do Fabric deixa de rodar após o teste; acesso entre tenants a resolver | US$ 0 durante o teste; depois, Pro se quiser manter o compartilhamento |
| Migrar tudo para o Fabric (Lakehouse/Warehouse, Data Factory do Fabric, Direct Lake) | Plataforma mais atual, um só SaaS, Direct Lake, OneLake | Refazer ingestão e transformação; o case para de funcionar em 60 dias; IA nativa indisponível no teste | F2 ~US$ 263/mês (ou pausada por hora) após o teste |

## Decisão
Manter o Azure como base permanente dos dados. Publicar o modelo semântico e o relatório no Power BI Service do tenant novo, com integração Git, pipeline de implantação Dev → Prod, atualização agendada e RLS imposto a usuários de teste. Usar o Fabric em um épico curto de comparação (atalho do OneLake, uma tabela gold no Lakehouse ou Warehouse, Direct Lake contra Import, consumo de CU), documentado como dependente do período de teste. A IA do case continua sendo o Claude com o servidor MCP; o Copilot entra só como alternativa de custo.

**Acesso do Service ao Azure SQL (entre tenants):** começar com um login SQL contido, só de leitura no schema `gold`, exclusivo para o Power BI, com a senha guardada só na credencial da fonte de dados do Service. Liberar no firewall do servidor a opção que permite acesso de serviços do Azure. Melhoria registrada: trocar por uma conta convidada do tenant novo no diretório pessoal, com autenticação Microsoft Entra, para eliminar a senha.

## Consequências
- O backlog ganha o Épico 9 (Power BI Service e comparação com Fabric). A história S-10 passa de opcional a obrigatória, com usuários e grupos de teste no tenant novo.
- A ordem de trabalho muda por causa do prazo do teste: terminar core e gold, publicar, validar RLS no Service e então fazer a comparação com o Fabric, tudo antes do fim dos 60 dias.
- Nada do que já foi feito se perde. Fundação, ingestão e `core` seguem iguais.
- O `CLAUDE.md` deixa de proibir Fabric e Power BI Service: eles passam a ser permitidos dentro deste escopo.
- Monitorar: data de término do teste no portal (Governança > Capacidades > Avaliação), consumo da cota gratuita do banco pelas atualizações agendadas e qualquer custo inesperado.
- Fora de escopo enquanto não houver decisão de gasto: capacidade F2 paga, Copilot e agentes de dados.

Fontes (consultadas em 16/12/2026):
- Teste do Fabric: https://learn.microsoft.com/en-ca/fabric/fundamentals/fabric-trial
- Capacidade do Copilot no Fabric: https://learn.microsoft.com/en-us/fabric/enterprise/fabric-copilot-capacity
- Preços do Fabric (página oficial sem valores visíveis na consulta): https://azure.microsoft.com/en-us/pricing/details/microsoft-fabric/
- Preços do Fabric por região, out/2026 (fonte secundária): https://www.eon.io/blog/microsoft-fabric-pricing
- Preços do Power BI: https://www.microsoft.com/en/power-platform/products/power-bi/pricing
