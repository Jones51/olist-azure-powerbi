# powerbi

Projeto do Power BI Desktop salvo em formato **PBIP** com modelo semântico em **TMDL**.

## Como criar o projeto (história M-01)

1. No Power BI Desktop: Arquivo > Opções > Recursos de visualização prévia, ative **Armazenar modelo semântico usando o formato TMDL** e **Formato de relatório avançado do Power BI Project (PBIR)**, se ainda aparecerem como prévia na sua versão.
2. Conecte no Azure SQL Database (schema `gold`) em modo **Import**.
3. Arquivo > Salvar como > **Projeto do Power BI (*.pbip)**, nesta pasta, com o nome `OlistAnalytics`.

Resultado esperado:

```
powerbi/
├── OlistAnalytics.pbip
├── OlistAnalytics.Report/
├── OlistAnalytics.SemanticModel/
│   └── definition/        (arquivos .tmdl)
└── themes/                (tema JSON do relatório, história R-01)
```

O `.gitignore` da raiz já exclui `.pbi/localSettings.json` e `.pbi/cache.abf`, que são locais.
