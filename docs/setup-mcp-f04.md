# Guia F-04: conectar o Claude Desktop ao Power BI Desktop pelo MCP

**Critério de aceite:** o Claude lista as tabelas de um arquivo de teste aberto no Power BI Desktop.

Servidor usado: **Power BI Modeling MCP Server**, da Microsoft (pacote `@microsoft/powerbi-modeling-mcp`, licença MIT mais um EULA próprio). Ele roda localmente no seu computador e conversa com o modelo aberto no Power BI Desktop. Não precisa de Pro, PPU nem Fabric. Conferido em 11/12/2026 no [repositório oficial](https://github.com/microsoft/powerbi-modeling-mcp).

O que ele faz: lê e altera o **modelo semântico** (tabelas, colunas, medidas, relacionamentos, descrições) e executa consultas DAX. O que ele **não** faz: criar ou alterar páginas e visuais do relatório.

---

## Passo 1. Pré-requisitos

- Windows com **Power BI Desktop** instalado e atualizado.
- **Claude Desktop** instalado e logado na sua conta.
- **Node.js 18 ou superior.** Confira no PowerShell:

```powershell
node --version
npx --version
```

Se não tiver, instale a versão LTS em <https://nodejs.org> e feche e abra o PowerShell de novo.

## Passo 2. Criar um arquivo de teste no Power BI Desktop

1. Abra o Power BI Desktop > **Inserir dados** (Enter data).
2. Crie uma tabela pequena, por exemplo `Vendas` com as colunas `Produto` e `Valor` e duas ou três linhas. Clique em **Carregar**.
3. Salve como `teste-mcp.pbix` na pasta `data\` do projeto (ela é ignorada pelo Git).
4. **Deixe o arquivo aberto.** O servidor só enxerga modelos abertos no Desktop.

## Passo 3. Registrar o servidor no Claude Desktop

1. No Claude Desktop: **Configurações** > **Desenvolvedor** > **Editar configuração**. Isso abre o arquivo `claude_desktop_config.json` (fica em `%APPDATA%\Claude\`).
2. Adicione o bloco abaixo. Se o arquivo já tiver `mcpServers`, inclua só a entrada `powerbi-modeling` dentro dele, separando com vírgula.

```json
{
  "mcpServers": {
    "powerbi-modeling": {
      "command": "npx",
      "args": ["-y", "@microsoft/powerbi-modeling-mcp@latest", "--start"]
    }
  }
}
```

3. Salve o arquivo.
4. **Feche o Claude Desktop por completo** (ícone na bandeja do sistema > Sair) e abra de novo. Fechar só a janela não recarrega a configuração.
5. Em **Configurações > Desenvolvedor**, o servidor `powerbi-modeling` deve aparecer como em execução. Na caixa de mensagem, o botão de ferramentas deve listar as ferramentas do Power BI.

### Sobre o EULA

O pacote exige aceitar o EULA do "Power BI Authoring MCP Server". Leia o texto no repositório oficial. Se o servidor não iniciar por falta de aceite, e você concordar com os termos, acrescente `"--accepteula"` ao final da lista `args`. O aceite vale só para aquela execução e nada fica gravado.

### Modo somente leitura (opcional, bom para o primeiro teste)

Acrescente `"--readonly"` em `args` para o servidor não conseguir alterar nada. No modo padrão (`--readwrite`), ele pede confirmação antes da primeira alteração em cada modelo. Para o desenvolvimento do modelo (épico 4), você vai precisar do modo padrão.

## Passo 4. Testar

Com o `teste-mcp.pbix` aberto no Desktop, abra uma conversa nova no Claude Desktop e peça:

> Conecte ao arquivo 'teste-mcp' no Power BI Desktop e liste as tabelas e colunas do modelo.

O Claude vai pedir permissão para usar as ferramentas do `powerbi-modeling`. Autorize. O resultado esperado é a tabela `Vendas` com as duas colunas.

Teste extra, opcional, em modo padrão: peça para criar a medida `Total Vendas = SUM(Vendas[Valor])` e confira se ela aparece no Desktop.

## Passo 5. Problemas comuns

| Sintoma | Causa provável | O que fazer |
|---|---|---|
| Servidor aparece com erro ou não aparece | JSON inválido (vírgula, chave) | Valide o arquivo; em **Desenvolvedor**, abra os logs do servidor |
| `npx` não é reconhecido | Node.js não instalado ou fora do PATH | Instale o Node LTS e reinicie o Claude Desktop |
| Servidor encerra logo ao iniciar | EULA não aceito | Veja "Sobre o EULA" |
| "Nenhuma instância encontrada" | Nenhum arquivo aberto no Desktop | Abra o `.pbix` antes de pedir a conexão |
| Primeira inicialização lenta | `npx` baixando o pacote | Aguarde um a dois minutos na primeira vez |
| Claude não mostra as ferramentas | Claude Desktop não foi reiniciado por completo | Saia pela bandeja e abra de novo |

## Passo 6. Cuidados de uso

- **Faça backup ou commit antes de pedir alterações.** A recomendação é da própria Microsoft. No projeto, isso significa trabalhar em PBIP e revisar o diff no Git antes de aceitar.
- Revise todo DAX gerado. O backlog exige validar cada medida contra o schema `gold`.
- O servidor grava um log de auditoria local em `%LOCALAPPDATA%`. Ele serve de evidência para o diário de IA.
- O modelo de dados (nomes e amostras) é enviado ao Claude durante a conversa. Com dados públicos da Olist isso não é problema.

## Passo 7. Conferir o critério de aceite

- [ ] `powerbi-modeling` em execução no Claude Desktop.
- [ ] Claude listou as tabelas do `teste-mcp.pbix`.
- [ ] Print da conversa salvo em `docs\` (bom material para o case).
- [ ] Entrada no [diário de IA](diario-ia.md): a F-04 é o primeiro uso real da IA dentro da ferramenta.

## Alternativa: Claude Code na pasta do projeto

As skills instaladas em `.claude\skills\` são lidas pelo **Claude Code** aberto na pasta do projeto. Para ter o MCP também ali, crie um arquivo `.mcp.json` na raiz com o mesmo bloco `mcpServers` do passo 3. Assim, skills e MCP funcionam juntos na mesma sessão.

## Próxima história

**F-05:** prova de ponta a ponta. Um CSV gravado no ADLS chega a uma tabela do Azure SQL e é lido no Power BI Desktop. Ela exige criar a conta de armazenamento e o Data Factory.
