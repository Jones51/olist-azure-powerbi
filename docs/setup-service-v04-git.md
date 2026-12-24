# Integração Git do workspace de desenvolvimento com o GitHub (V-04)

Critério do backlog: uma alteração feita no Service vira commit, e um commit do PBIP aparece no workspace.

## 1. Onde isso entra

Hoje o caminho é: Desktop publica em `Olist Analytics [Dev]`, e o pipeline leva para `Olist Analytics [Prod]`. O repositório recebe os mesmos arquivos por `git push`, mas o Service não sabe disso. Com a integração Git, o workspace de desenvolvimento passa a estar ligado a uma branch do repositório:

| Sentido | Ação | Onde |
|---|---|---|
| Workspace para o Git | **Commit** no painel Source control | Service |
| Git para o workspace | **Update all** no painel Source control | Service |

Produção não é ligada ao Git. Ela continua recebendo conteúdo só pelo pipeline de implantação.

## 2. Decisões e motivos

**Branch separada, não a `main`.** O workspace é ligado a uma branch nova, `workspace-dev`, criada a partir da `main`. O Service grava os arquivos do jeito dele, e na primeira sincronização não dá para saber de antemão o tamanho da diferença. Em uma branch separada, isso vira um diff para revisar e um pull request, sem risco para a `main`.

**Primeira sincronização do workspace para o Git.** O workspace e a pasta `powerbi` do repositório já têm o modelo e o relatório. Nesse caso o Fabric pergunta qual lado prevalece. A escolha é o workspace, porque:

- o sentido contrário reescreve os itens do workspace, e o modelo de lá tem o que o Git não guarda: dados carregados, credencial e membros dos papéis de RLS;
- o pipeline de implantação emparelha os itens de Dev e Prod. Se os itens de Dev fossem recriados, esse emparelhamento poderia se perder;
- o que o Service gravar na branch pode ser revisto e desfeito com Git.

Eu não consegui confirmar na documentação como o Fabric casa itens de mesmo nome dos dois lados na primeira conexão. Por isso a escolha é a de menor risco, não a mais elegante.

**Token restrito.** O acesso ao GitHub é por token pessoal de escopo fino, limitado a este repositório. O token fica guardado só na conexão do Fabric. Não vai para o chat nem para o repositório.

## 3. Pré-requisitos

1. **Configuração do tenant.** Em app.powerbi.com: engrenagem > **Admin portal** > **Tenant settings**. Procure por "Git" e habilite:
   - *Users can synchronize workspace items with their Git repositories*
   - *Users can synchronize workspace items with GitHub repositories*

   Pode levar alguns minutos para valer.
2. **Ser administrador do workspace** `Olist Analytics [Dev]` (já é).
3. **Repositório sincronizado.** `git status` limpo e `git push` feito, para a branch nova nascer do estado atual.

## 4. Criar o token no GitHub

1. No GitHub: foto do perfil > **Settings** > **Developer settings** > **Personal access tokens** > **Fine-grained tokens** > **Generate new token**.
2. Nome: `fabric-olist-dev`. Expiração: 60 dias, que cobre o período de avaliação do Fabric.
3. **Repository access:** *Only select repositories* > `olist-azure-powerbi`.
4. **Repository permissions:** **Contents** em *Read and write*. O GitHub marca *Metadata: Read-only* sozinho. Nada mais.
5. Gere e copie o token. Ele só aparece uma vez.

A permissão *Contents: Read and write* é a que eu lembro da documentação da Microsoft para token de escopo fino. A página consultada hoje não trazia esse trecho. Se o Fabric recusar o token, o erro costuma dizer o que falta.

## 5. Conectar o workspace

1. No workspace `Olist Analytics [Dev]`: **Workspace settings** > **Git integration**.
2. Provedor: **GitHub**. Em conta, **Add account**: nome de exibição `github-olist`, cole o token e, se pedir a URL do repositório, informe `https://github.com/Jones51/olist-azure-powerbi`.
3. Clique em **Connect**.
4. Repositório: `olist-azure-powerbi`.
5. Branch: **+ New Branch**, nome `workspace-dev`, baseada em `main`.
6. Git folder: `powerbi`.
7. Clique em **Connect and sync**.
8. Quando perguntar qual conteúdo prevalece, escolha o do **workspace** (a opção que envia o workspace para o Git). **Se a tela não oferecer essa escolha, ou se mostrar algum aviso de conflito ou de itens duplicados, pare e mande um print antes de confirmar.**

Ao terminar, os dois itens devem aparecer com o estado **Synced**.

## 6. Conferir o que o Service gravou

No seu terminal:

```
git fetch origin
git diff --stat main origin/workspace-dev -- powerbi
```

Mande o resultado. O esperado é diferença só de formato nos arquivos do modelo e do relatório. Eu reviso antes de qualquer merge.

## 7. Teste 1: alteração no Service vira commit

1. No workspace de Dev, abra o modelo semântico em **Open data model** (edição na web).
2. Mude a descrição de uma medida, por exemplo acrescente um ponto final na descrição de `Revenue`.
3. De volta ao workspace, o ícone **Source control** mostra 1 alteração. Abra, marque o item, escreva "Test: edit from the service" e clique em **Commit**.
4. No GitHub, a branch `workspace-dev` deve ter um commit novo com essa mensagem.

Print: `img\service-git-commit.png`, com o painel Source control antes do commit.

## 8. Teste 2: commit do PBIP aparece no workspace

1. No terminal: `git checkout workspace-dev` e `git pull`.
2. Abra o `.pbip` no Desktop, desfaça a mudança do teste 1 e salve.
3. `git commit -am "Test: edit from the PBIP"` e `git push`.
4. No workspace, o ícone **Source control** mostra 1 atualização. Abra **Updates** e clique em **Update all**.
5. Abra o modelo na web e confira que a descrição voltou.

Print: `img\service-git-update.png`, com a aba Updates antes de atualizar.

Ao final, `git checkout main` para voltar à branch principal.

## 9. Como fica o fluxo

| Etapa | Antes | Com a integração |
|---|---|---|
| Levar uma mudança do Desktop para Dev | Publicar pelo Desktop | `git push` na `workspace-dev` e **Update all** no workspace |
| Registrar no repositório | `git push` na `main` | Pull request de `workspace-dev` para `main` |
| Levar para produção | Pipeline de implantação | Igual |

Os dois caminhos para Dev continuam funcionando. O ponto de atenção é não misturar: publicar pelo Desktop com a integração ligada faz o workspace ficar com alterações não commitadas, que precisam de um Commit no painel.

## 10. O que o Git não guarda

Dados, credenciais da fonte, membros dos papéis de RLS, agendamento de atualização e permissões do workspace não vão para o repositório. É o mesmo conjunto que o pipeline de implantação não copia.

## 11. Desfazer

- Desligar: **Workspace settings** > **Git integration** > **Disconnect workspace**. O conteúdo do workspace fica como está.
- Apagar a branch `workspace-dev` no GitHub, se não for usar.
- Revogar o token em **Settings > Developer settings** no GitHub.

## Fontes

Consultadas em 23/12/2026, em cópias armazenadas de 09 e 20/12/2026:

- Primeiros passos: https://learn.microsoft.com/en-us/fabric/cicd/git-integration/git-get-started
- Processo, permissões e limites: https://learn.microsoft.com/en-us/fabric/cicd/git-integration/git-integration-process
