# Contexto para o Claude

Projeto de portfólio do Joao: dados da Olist no Azure, relatório no Power BI Desktop gratuito, IA via Claude. Converse e escreva em português.

## Arquitetura fixa
- Ingestão: Azure Data Factory + ADLS Gen2 (contêiner de pouso com pastas `olist/` e `bcb/` por data de carga).
- Transformação: Azure SQL Database na oferta gratuita, schemas `stg` (bruto), `core` (limpo) e `gold` (estrela).
- Power BI: modo Import a partir do schema `gold`, projeto salvo em PBIP com modelo em TMDL, pasta `powerbi/`.
- Sem Databricks, sem Fabric, sem Power BI Pro/PPU.

## Regras
- Nunca escreva segredos (senhas, chaves, connection strings) em arquivos do repositório.
- Scripts SQL devem ser reexecutáveis (`CREATE OR ALTER`, `IF NOT EXISTS`) e numerados na ordem de execução.
- Toda medida DAX nova precisa de descrição em português, pasta de exibição e formato.
- Toda medida deve ser validada contra o schema `gold` antes de ser aceita.
- Ao fechar uma tarefa com ajuda de IA, registre uma entrada em `docs/diario-ia.md`.
- Ao trabalhar com o banco, feche as conexões ao terminar: conexões abertas impedem a pausa automática e consomem a cota gratuita.

## Skills disponíveis em `.claude/skills/`
- `pbi-requirements-gathering`: levantamento de requisitos.
- `pbir-report-builder`: cria páginas e visuais escrevendo PBIR JSON num PBIP já salvo pelo Desktop.
- `pbip-dependency-analyzer`: medidas e colunas não usadas, análise de impacto.
