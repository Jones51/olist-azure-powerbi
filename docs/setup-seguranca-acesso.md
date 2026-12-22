# Controle de acesso por perfil: do banco ao Power BI Service

Histórias S-01, S-04, S-05, S-07 e S-10 (Épico 8) e V-01 a V-03 (Épico 9). Desenho aprovado no [ADR-0005](adr/0005-controle-de-acesso.md).

## 1. Matriz de acesso (S-01)

Perfis fictícios. A regra é sempre o menor acesso que permite o trabalho.

| Perfil | Quem é | O que vê | Como é imposto |
|---|---|---|---|
| Diretoria | Executivos e dono do dado | Todas as regiões e o texto de IA | Papel `All Data` no modelo, acesso de Visualizador no workspace ou no app |
| Gerente regional | Um gestor por região | Só os clientes das regiões dele; o texto de IA é substituído pelo texto por regra | Papel `Regional Manager` (RLS dinâmico), Visualizador |
| Exemplo estático | Público fixo de uma região | Só a região Sudeste | Papel `Southeast Region` (RLS estático), Visualizador |
| Autor do relatório | Quem desenvolve | Tudo, pode editar | Colaborador ou Membro no workspace Dev. O RLS não se aplica a ele |
| Administrador | Dono do workspace | Tudo, gerencia acesso | Administrador do workspace |
| Pipeline de dados | Data Factory | Grava em `stg`, executa `core` e `gold` | Identidade gerenciada, sem senha |
| Atualização do modelo | Power BI Service | Lê só o schema `gold` | Usuário de banco `pbi_service_reader`, só com SELECT |

O perfil de analista sem colunas de identificação (OLS, história S-06) fica para a próxima rodada.

## 2. Como o acesso é decidido

São quatro camadas, da mais ampla para a mais fina:

1. **Workspace**: quem entra e com qual função. Administrador, Membro e Colaborador editam e **não passam pelo RLS**. Só o Visualizador é filtrado.
2. **App ou permissão no item**: como os leitores recebem o relatório sem ganhar acesso ao workspace.
3. **RLS no modelo**: quais linhas cada leitor vê. Vale para o relatório, para o Analisar no Excel e para qualquer consulta ao modelo.
4. **Banco**: quem lê e quem grava em cada schema.

Regras adotadas, seguindo a orientação da Microsoft:

- O filtro fica na dimensão (`Geography`), nunca nos fatos, e chega aos quatro fatos pelas relações.
- Um papel por usuário. Papéis se somam: quem está em dois vê a união dos dois.
- Papéis recebem **grupos de segurança do Entra**, não pessoas. Grupos do Microsoft 365 não são aceitos em papéis.
- No papel dinâmico, quem não está na tabela de mapeamento não vê nenhuma linha.
- O mapeamento usuário por região fica no banco (`gold.user_region_access`), versionado, e não digitado no relatório.
- O texto de IA é nacional. Por isso a tabela `AI Insights` é bloqueada (`FALSE()`) nos papéis regionais, e a faixa de insight cai no texto calculado por regra, que respeita o filtro.

## 3. O que já está no modelo

Criado pelo Claude via MCP em 20/12/2026, com o Desktop aberto.

| Papel | Tabela | Filtro DAX |
|---|---|---|
| `All Data` | nenhuma | sem filtro |
| `Regional Manager` | `Geography` | `Geography[Region] IN CALCULATETABLE ( VALUES ( 'User Access'[Region] ), 'User Access'[User Principal Name] = USERPRINCIPALNAME() )` |
| | `User Access` | `'User Access'[User Principal Name] = USERPRINCIPALNAME()` |
| | `AI Insights` | `FALSE()` |
| `Southeast Region` | `Geography` | `Geography[Region] = "Southeast"` |
| | `AI Insights` e `User Access` | `FALSE()` |

Tabela nova e oculta: `User Access`, lida de `gold.user_region_access`.

Validado por consulta DAX com o papel `Southeast Region`: receita de 2018 de R$ 4.894.010,58 e 37.684 pedidos, iguais à linha da região Sudeste sem filtro, e a faixa de insight mostra o texto por regra.

## 4. Passo a passo de hoje

### Passo 1: tabela de mapeamento no banco (S-04)

1. Descubra o domínio do seu tenant do Fabric: é o que vem depois do `@` no login que você usa em app.powerbi.com.
2. Abra `sql/gold/330_gold_user_region_access.sql`, troque `contoso.onmicrosoft.com` pelo seu domínio e, em `@own_upn`, troque `NULL` pelo seu login completo entre aspas, por exemplo `N'voce@seudominio.onmicrosoft.com'`. Isso serve para o teste no Service.
3. Execute. A primeira conferência lista quatro usuários (três gerentes e você). A segunda deve voltar vazia.
4. Não salve o arquivo com o seu domínio. Feche sem salvar.

### Passo 2: atualizar e salvar o modelo

1. No Desktop, no painel Dados, clique com o botão direito em `User Access` (use "exibir ocultos" se não aparecer) e escolha **Atualizar dados**.
2. Salve com Ctrl+S. Me avise aqui: eu valido o papel dinâmico por consulta antes de você testar.

### Passo 3: testar no Desktop (S-07)

Em **Modelagem > Exibir como**:

| Teste | Marque | Resultado esperado na Executive Overview, 2018 |
|---|---|---|
| Estático | `Southeast Region` | Receita R$ 4,89 Mi, 37.684 pedidos, só Southeast no gráfico de regiões, faixa sem "AI insight" |
| Dinâmico, uma região | `Outro usuário` = `manager.south@seudominio` e `Regional Manager` | Receita R$ 1,06 Mi, 7.441 pedidos, só South |
| Dinâmico, duas regiões | `Outro usuário` = `manager.north@seudominio` e `Regional Manager` | Receita R$ 0,97 Mi, 5.719 pedidos, North e Northeast |
| Usuário sem mapeamento | `Outro usuário` = `ninguem@seudominio` e `Regional Manager` | Tudo em branco |
| Diretoria | `All Data` | Receita R$ 7,39 Mi e faixa com "AI insight" |

Tire um print de cada teste e salve em `img\` como `rls-southeast.png`, `rls-manager-south.png`, `rls-manager-north.png`, `rls-no-mapping.png`.

### Passo 4: acesso de leitura para o Service (V-02)

1. No portal do Azure, em `sql-olist-dev-01` > **Rede**, marque **Permitir que serviços e recursos do Azure acessem este servidor** e salve.
2. Abra `sql/00_setup/005_powerbi_reader.sql`, troque o texto da senha por uma senha forte, execute no banco `sqldb-olist` e feche sem salvar. A conferência deve mostrar uma linha: SELECT no schema `gold`.

### Passo 5: workspace e publicação (V-01 e V-03)

1. Em app.powerbi.com, com a conta do tenant do Fabric: **Workspaces > Novo workspace**, nome `Olist Analytics [Dev]`, descrição "Olist portfolio case: development workspace", modo de licença **Avaliação**.
2. No Desktop, entre com a mesma conta (canto superior direito) e use **Página Inicial > Publicar**, escolhendo esse workspace.
3. No Service, no modelo semântico `OlistAnalytics`: **Configurações > Credenciais da fonte de dados > Editar credenciais**. Método **Básico**, usuário `pbi_service_reader`, a senha do passo 4, nível de privacidade **Organizacional**.
4. Clique em **Atualizar agora** e confirme no histórico que concluiu sem erro.

### Passo 6: papéis no Service (S-10)

1. No workspace, passe o mouse no modelo semântico, **Mais opções (...) > Segurança**.
2. Em `Regional Manager`, adicione o seu próprio usuário e salve.
3. Ainda em `Regional Manager`, **Mais opções (...) > Testar como função**. Como o seu login está mapeado para South, o relatório deve mostrar só South (receita R$ 1,06 Mi em 2018). Print: `img\service-test-as-role.png`.
4. No cabeçalho, em **Agora exibindo como**, troque para `Southeast Region` e depois para `All Data` e confira os mesmos números do passo 3.

Esse teste prova a regra sem precisar de outras contas. Lembre que, abrindo o relatório normalmente, você vê tudo, porque é Administrador do workspace.

### Passo 7 (opcional, se sobrar tempo): leitor de verdade

1. No Entra do tenant do Fabric, crie o usuário `manager.southeast` e o grupo de segurança `sg-olist-regional-managers` com ele dentro.
2. No workspace, **Gerenciar acesso**: adicione o grupo como **Visualizador**.
3. Em **Segurança** do modelo, adicione o grupo ao papel `Regional Manager`.
4. Entre em uma janela anônima com `manager.southeast` e abra o relatório. Ele deve ver só Southeast. Se o Service pedir licença para esse usuário, inicie a avaliação gratuita nele; eu não confirmei em fonte se a capacidade de avaliação dispensa isso.

## 5. Resultado dos testes (21/12/2026)

Todos os testes passaram, no Desktop e no Service. Números da página Executive Overview com o ano de 2018.

| Onde | Teste | Resultado | Evidência |
|---|---|---|---|
| Desktop | `Southeast Region` | R$ 4,89 Mi, só Southeast, insight por regra | `img/rls-southeast.png` |
| Desktop | `Regional Manager` como `manager.south` | R$ 1,06 Mi, só South | `img/rls-manager-south.png` |
| Desktop | `Regional Manager` como `manager.north` | R$ 971,05 Mil, North e Northeast | `img/rls-manager-north.png` |
| Desktop | `Regional Manager` com login sem mapeamento | Tudo em branco | `img/rls-no-mapping.png` |
| Desktop | `All Data` | R$ 7,39 Mi, com o texto de IA | `img/rls-all.png` |
| Service | "Test as role" em `Regional Manager`, com o login do administrador mapeado para South | R$ 1,06 Mi, só South | `img/service-test-as-role.png` |
| Service | Visualizador que ainda não estava em nenhum papel | "Access denied", relatório não abre | `img/service-no-role-access-denied.png` |
| Service | `manager.southeast`, Visualizador por grupo e no papel `Regional Manager` | R$ 4,89 Mi, só Southeast, insight por regra | `img/rls-services-manager-southeast-account.png` |

O que o teste no Service ensinou:

- Dar acesso ao workspace não basta. Enquanto o leitor não está em um papel, o relatório responde "Access denied".
- O leitor de teste abriu o relatório com licença gratuita, porque o workspace está na capacidade de avaliação do Fabric. Em um workspace Pro ele precisaria de licença Pro.
- Marcar só "Outro usuário" no "Exibir como" do Desktop não aplica regra nenhuma. É preciso marcar também o papel.
- Nas capturas, o domínio do tenant foi coberto antes de ir para o repositório.

## 6. O que muda em produção

- Workspaces separados de Dev e Prod, com pipeline de implantação. Leitores só no Prod, por **app** com públicos por grupo.
- Acesso sempre por grupos do Entra, com um dono por grupo e revisão periódica.
- A tabela de mapeamento passa a ser alimentada pelo sistema de RH ou de vendas, não por script.
- Rótulos de confidencialidade e bloqueio de exportação para dados sensíveis.
- Login do Service no banco por identidade do Entra no lugar de usuário e senha, quando os dois estiverem no mesmo tenant.

Fontes (consultadas em 20/12/2026): [RLS no Power BI Service](https://learn.microsoft.com/en-us/fabric/security/service-admin-row-level-security) e [orientações de RLS](https://learn.microsoft.com/en-us/power-bi/guidance/rls-guidance).
