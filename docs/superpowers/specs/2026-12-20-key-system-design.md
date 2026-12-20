# Frutuoso HUB — Key System / Loader (design)

Data: 2026-12-20

## Objetivo
Recriar 1:1 o "OUROBOROS | Loader" (tela ao vivo no cliente, dump em
`C:\Users\Frutuoso\AppData\Local\Real\workspace\FrutuosoHUB\ouro_loader_dump.txt`)
como o sistema de keys do Frutuoso HUB, com validação remota de key e carga
da Library a partir do GitHub.

## Decisões (confirmadas com o usuário)
- Validação: lista remota em JSON (`keys.json` no repo NickolasFrutuoso/FrutuosoHUB).
- "Load script": valida a key e carrega `Library.lua` do GitHub (raw).
- Escopo visual: tudo — abas Home, Purchase e Settings + Console flutuante.
- Marca/links: por ora iguais aos do OUROBOROS; todos os textos/links ficam na
  tabela `BRAND` e no topo de `CONFIG`, marcados com `TODO`.

## Layout (medido do dump, janela 880×627, centro da tela)
- ScreenGui: IgnoreGuiInset, DisplayOrder 1000, ResetOnSpawn=false, ZIndexBehavior Sibling.
- Overlay preto 55% (BackgroundTransparency 0.45) cobrindo a tela.
- Janela: CanvasGroup 880×627, raio 14, UIStroke #242424 1px, fundo #161616 com
  UIGradient vertical (branco → #8C8C8C), ClipsDescendants.
- Cabeçalho 60px: `OUROBOROS` (BuilderSans Bold 16, #ECECEC) | divisor 1×16 #242424 |
  `Loader` (Regular 14, #5C5C5C); linha #1C1C1C embaixo.
- Abas 46px: Home / Purchase / Settings (Medium 14; ativa #ECECEC + sublinhado 2px,
  inativa #5C5C5C), ScrollingFrame horizontal gap 24.
- Rodapé 52px: `Ouroboros Hub` (Medium 13) | divisor | `getouroboros.xyz` (Regular 13)
  + botão `discord.gg/synapsex` (pill 32px, raio 8, fundo #1B1B1B).
- Home (ScrollingFrame padding 16, gap 12): colunas 60% / 40% (gap 12)
  - Esquerda: card do jogo (ícone 64 raio 10, título 22 Bold, pills 12),
    card Access key (selo `Key required`, descrição, input 46px raio 8 fundo #0F0F0F
    com TextBox + Hide/Delete, botões `Load script` (claro, raio 8, gradiente) e
    `Get a key` (escuro 140px), status 13px), rodapé `ENTER Load script`.
  - Direita: card Discord (ícone 44 redondo, nome + convite, linha online/members,
    botão `Join the Discord`), card Session (avatar 40 redondo, nome + @user,
    linhas Executor / Container / Place ID com divisor 1px).
- Purchase: título 22 Bold, cards Monthly/Lifetime (preço 34 Bold, botão claro 44px),
  Payment Methods (pills Stripe/PayPal/Bitcoin/Litecoin), `Open a Ticket`, copyright.
- Settings: linhas 52px (fundo #131313 raio 8) com toggle 40×22 (ON: trilho #ECECEC,
  botão #161616 à direita).
- Console: CanvasGroup 300×300 oculta à esquerda (AnchorPoint 1,0.5, x -472),
  header `Console` + contador + Copy/Clear, lista de logs; F2 abre/fecha.
- Fonte: BuilderSans (Bold/Medium/Regular) via Font.new.
- Paleta: #161616 janela, #131313 cards, #1B1B1B pills, #0F0F0F input, #1C1C1C linhas,
  #242424 strokes, #ECECEC texto claro, #8C8C8C muted, #5C5C5C dim, #AAAAAA soft,
  #0C0C0C texto em botão claro; erro: #E06C6C (nossa adição).

## Comportamentos
- "Load script" (ou ENTER): normaliza a key, baixa `keys.json` (com cache-bust),
  valida; se ok, baixa `Library.lua`, executa e fecha o Loader; erros vão para o
  status e para o Console. Barra indeterminada de 2px dentro do botão enquanto carrega.
- "Get a key": copia `BRAND.KeyLink` e escreve "Key link copied. Open it in your browser."
- Hide/Show: mascara o campo com `•` (# de bullets = tamanho da key).
- Delete: limpa o campo e a key salva.
- Play Intro: anima entrada (UIScale 0.965→1, fade do CanvasGroup e overlay).
- Show Username: alterna nome/@handle da sessão entre reais e "Hidden".
- Key e preferências salvas em `FrutuosoLoader/key.txt` e `FrutuosoLoader/prefs.json`.
- Console (F2): log com horário; Copy copia, Clear limpa.
- Botões do Discord copiam o convite; botões de compra mostram aviso de indisponível.

## Formato do keys.json
```json
{ "keys": ["FRUTU-XXXX-XXXX-XXXX-XXXX", { "key": "FRUTU-YYYY-YYYY", "expires": 1790000000 }] }
```
Também aceita array simples ou mapa `{"CHAVE": true}`.

## Fora de escopo
- Pagamentos reais, abrir navegador (executor não tem API padrão — copiamos o link).
- Validação no servidor do jogo (tudo é client-side, como no Ouroboros).

## Ajustes após a primeira versão (2026-12-20)
- Cabeçalho: texto `OUROBOROS` trocado pela logo do Frutuoso (`rbxassetid://98507253428744`, 102×34, fallback em texto `FRUTUOSO`) e botão `X` (31×31, raio 6) no canto direito.
- Popup de confirmação de fechamento: backdrop (preto 50%) + card 360×altura automática, fundo #161616 raio 14 com UIStroke #242424, texto 13 Regular muted, botões `Cancel` (escuro #131313 + stroke) e `Close` (claro #ECECEC com gradiente), mesmo padrão dos botões da Home. Fecha com Cancel, clique no backdrop, Esc ou Confirmar (confirmar chama cleanup()).
- Aba `Purchase` desativada (`addTabButton("Purchase", 2)` comentado); página segue construída e oculta.

## Ajustes 2 (2026-12-20): marca Frutuoso + tudo dinâmico
- `BRAND` sem nenhum texto do Ouroboros: Frutuoso / Frutuoso HUB / github.com/NickolasFrutuoso/FrutuosoHUB / discord.gg/frutuoso (TODO convite real) / KeyLink = URL do repo (TODO link próprio) / © 2026 Frutuoso. Logo do Discord = `rbxassetid://72895946939278` (a mesma do card de Discord da Library).
- Executor + versão lidos do cliente: `identifyexecutor()` (retorna nome, versão) → `getexecutorversion()` / `getexecutorname()` como fallback; sem versão fixa.
- Place ID já era `game.PlaceId`.
- Linha `online / members` do card do Discord: busca ao vivo em `discord.com/api/v10/invites/<código>?with_counts=true`; fica oculta se o convite não existir. `AddDiscordTab` da Library ganhou o mesmo comportamento quando `Online`/`Members` não são passados (pills só aparecem com resposta válida); defaults de `AddDiscordTab` e dos links de exemplo agora são do Frutuoso, e `Example.lua` aponta `LIB_URL` para o repo real.

## Ajustes 3 (2026-12-20): intermediário (Dispatcher)
- `Dispatcher.lua` (novo): carregado pelo Loader depois da key aceita. Lê `game.PlaceId`; se o jogo está em `GAMES` (Blade Odyssey 136167497667219 → `games/blade_odyssey.lua`) baixa e executa o script do jogo; senão mostra o aviso "This game isn't supported yet" (`FrutuosoNotice`, mesmo tema do Loader: janela 880×627, header com logo + X, rodapé, card do jogo com ícone/nome dinâmicos + badge "Unsupported game" + "Place ID <id>" + Game ID + Close, e card do Discord à direita com texto para indicar o jogo + Join the Discord). Jogo suportado com script 404 → mesma tela em "Script temporarily unavailable". `clearNotices()` no início do `main()` evita aviso antigo sobreposto.
- Loader: `CONFIG.LibraryUrl` virou `CONFIG.DispatcherUrl`; o `Load script` baixa/roda o Dispatcher (`=FrutuosoDispatcher`) e fecha o Loader. `httpGetRetry` agora rejeita corpo começando com `404`.
- Logo/fallback (Loader e Dispatcher): o fallback em texto virou filho do ImageLabel do logo e some quando `IsLoaded` vira true — antes o fallback após 5s escondia a imagem e ela nunca mais carregava em client desfocado (assets só carregam com a janela renderizando).

## Ajustes 4 (2026-12-20): tela "Unsupported game" refeita pela referência (Downloads\Loader - Unsupported game.png)
- Layout replicado no tema Frutuoso (BuilderSans, #161616/#131313/#1B1B1B/#242424/#ECECEC/#8C8C8C + tom de alerta #E06C6C): header com logo | Loader, selo `Connected` (ponto #7EC99B) e X (31px, margem 22); sem abas.
- Conteúdo: padding 21/23/22/23; card esquerdo 517px e card direito 297px (gap 20), altura total (447→472 no nosso 627).
  - Esquerdo: ícone 80 (raio 12) + nome do jogo 20 Bold + pills (status com ponto + `Roblox`), caixa de aviso (#1B1B1B, raio 8, pad 15/18) com título 15 Bold e descrição 13 em 2 linhas, divisor + linha `Place ID` (valor 13 Medium + botão `Copy` 64×26 com ícone de dois quadradinhos), divisor + linha `Script status` (`Unavailable` em #E06C6C), botões na base: `Request this game` (claro, 341×42) e `Close` (escuro, 116×42).
  - Direito: `Frutuoso Community` (logo F 44 redondo), convite, parágrafo em 3 linhas, 3 passos numerados (círculos 20px), botão `Join the Discord` claro 247×42 na base.
  - Rodapé: `Frutuoso HUB | github.com/...` + `Supported games load automatically` à direita.
- `Request this game` e `Join the Discord` copiam o convite (texto vira "Link copied!" por 1,4s); `Copy` copia o Place ID ("Copied!"); X e Close fecham.
- Sem linha de online/membros neste card (a referência não tem).

## Ajustes 5 (2026-12-20): tela "Unsupported game" compacta (altura automática)
- Antes: cards com altura fixa (1,0 no card) e botões/ações presos em `Position y = 405` → sobrava um vazio grande entre `Script status` e os botões.
- Agora: card esquerdo com `Size (0, 517, 0, 0)` + `AutomaticSize.Y`, `UIPadding` 20/24/20/24 e `UIListLayout` vertical (gap 16, SortOrder LayoutOrder): 1) topo do jogo, 2) caixa de aviso (também auto-altura), 3) bloco de detalhes com divisor + `Place ID` (44) + divisor + `Script status` (22), 4) ações (`Request this game` 341×42 + `Close` 116×42) 16 px abaixo do bloco → 20 px medidos da linha de texto até os botões.
- Card direito: `UIListLayout` vertical (topo, texto, 3 passos) + espaçador transparente + botão `Join the Discord`; depois do layout o script iguala a altura do card esquerdo (`Size (0, 297, 0, leftH)`), cresce o espaçador para o botão do Discord ficar com a mesma folga de 20 px na base (alinhado ao `Request this game`) e aplica `win.Size = (880, 60 + 21 + leftH + 22 + 52)` — janela deixa de ser 880×627 fixa e fica ~880×508.
- O ajuste roda em `task.spawn` reaplicando enquanto `leftCard.AbsoluteSize.Y` mudar (~1,2 s): o `AutomaticSize` só fecha depois dos primeiros frames (medição das fontes; ex.: 346 → 353 px).
- Medições ao vivo: card esquerdo 517×353, direito 297×353, janela 880×508, folga status→botões 20 px, botões→base 20 px, botões de baixo alinhados; Copy/Request/Join/Close testados.

## Ajustes 6 (2026-12-20): imagem do jogo com canto + contorno do tema
- Novo helper `styleGameImage(imageObject)` (Loader.lua, Dispatcher.lua, noliar_extras.lua → Library.lua): adiciona `UICorner` e `UIStroke` com os valores do tema.
  - Loader/Dispatcher: `RADIUS = 10` (mesmo raio dos cards), `outline(img, COL.Stroke, 0, 1)` → #242424, 1px, ApplyStrokeMode.Border, transparência 0.
  - Library/Home: `UICorner` 6 (mesmo raio dos `Card()` da Home) + `UIStroke` PAINT_LINE #242427, 1px, Border.
- Aplicado em: `gameIconBox`/imagem do card do jogo da Home do Loader (64×64, caixa `round(10)` + `ClipsDescendants = true`), `iconBox`/imagem do card do aviso no Dispatcher (80×80, caixa `round(10)`), `Thumb` do GameCard da Home da Library (46×46, antes raio 4 sem contorno).
- Conferido no cliente: Loader 64×64 corner 10 + stroke rgb(36,36,36) th 1 Border; Dispatcher 80×80 idem; Library Home 46×46 corner 6 + stroke rgb(36,36,39) th 1 Border.

## Ajustes 7 (2026-12-20): Loader compacto (sem abas/Settings) + intro de carregamento
- Removidos: `tabBar`/`tabScroll`/`addTabButton`/`TabButtons`/`Pages`/`selectTab`/`State.tab`, a página Settings inteira (`settingsPage`, `addToggleRow`, toggles Play Intro/Show Username), o botão `discord.gg/frutuoso` do rodapé (→ `<TextLabel>` `v0.1` com `COL.Dim`, 20 px da borda) e a pill `github.com/...` do card do jogo.
- Home agora é `Frame` com `AutomaticSize.Y` em `y = 60` (sem `ScrollingFrame`/`CanvasSize` fixo). A janela ganhou altura automática: loop `task.spawn` (~1,5 s) mede `homePage.AbsoluteSize.Y` e aplica `win.Size = (880, 60 + homeH + 52)`; o rodapé (ancorado embaixo) fica 16 px abaixo da dica ENTER. O mesmo loop cresce o `keySpacer` (spacer invisível dentro do `keyCard`) pelo delta `rightCol − leftCol` para as duas colunas terminarem na mesma base. Medido: win 880×551, colunas 371/371, base dos cards 642/642, dica→rodapé 16 px, rodapé colado na base.
- Intro de carregamento (`introOpen`/`introSetStage`/`introClose`/`destroyIntro`/`restoreMainWindow`): `CanvasGroup` 320×184 no centro, `ZIndex` 5; anel 84×84 (`round 42`, `UIStroke` 2px, `UIGradient` filho do stroke com `Transparency` 1→0→1 e `Rotation` tween linear 0→360 em loop, cancelado no destroy); logo `BRAND.DiscordLogo` 52×52 recortada em círculo; trilho 200×6 `COL.Input` + preenchimento `COL.Light` (tween Sine 0,3 s); status `COL.Muted` 13. Fluxo no `startLoad`: key OK → `saveKey` → `introOpen` (janela `GroupTransparency → 1`, intro `→ 0`) → `Checking key...` 0.18 → `Verifying game...` 0.36 → `Fetching script...` 0.55 (download real do Dispatcher) → `Loading script...` 0.82 (0,18 s + loadstring) → `Done` 1 → fade out 0,22 s → `destroyIntro()` → `xpcall(chunk)` → `cleanup()`. Falha em download/compile/runtime: `introClose` + `restoreMainWindow` + mensagem de erro existente. Key inválida: nenhuma intro (fluxo antigo).
- Testado ao vivo: Home 880×551 sem abas, `v0.1` no rodapé, 1 pill no card do jogo, colunas alinhadas; intro com estágios/fill (0.25→0.51→0.77→1) e `Rotation` do gradiente 36→85→134→…→334→22 (loop); fluxo de sucesso (Dispatcher → aviso), key inválida (sem intro) e falha simulada com URL 404 do Dispatcher (intro fecha, janela volta com "Load failed. Try again.").

## Ajustes 8 (2026-12-20): links do GitHub fora da UI + intro cobre a execução do script
- Removido o link do GitHub da interface: `BRAND.HubUrl` e o label/divisor dele no rodapé do Loader e do Dispatcher (rodapé do Loader fica `Frutuoso HUB` + `v0.1`; do aviso fica `Frutuoso HUB` + `Supported games load automatically`). `BRAND.KeyLink` passou a ser `https://discord.gg/frutuoso` (o `Get a key` copia o convite). As URLs técnicas (`CONFIG.KeyListUrl`/`DispatcherUrl`, `ScriptUrl`) continuam apontando para o raw do repositório — são invisíveis na UI e necessárias para baixar keys/Dispatcher/scripts.
- Intro agora cobre a carga inteira: `introOpen` → `Checking key...` (0,32 s) → `Verifying game...` (0,32 s) → `Fetching script...` (download do Dispatcher) → `Loading script...` (0,25 s + `loadstring`) → `xpcall(chunk)` (Dispatcher baixa e roda o script do jogo, ou mostra o aviso, ainda com a intro na tela) → `Done` (0,35 s) → fade out 0,24 s → `destroyIntro` → `cleanup`. Erro de runtime agora também faz `introClose` + `restoreMainWindow`. Medido no cliente: estágios em 0,04 / 0,37 / 0,70 / 0,73 / 2,37 s e loader fechando em ~3 s (o Dispatcher levou ~1,6 s tentando baixar `games/blade_odyssey.lua`).
- Guarda de abertura: `loaderReadyAt = os.clock() + 0.8`; o atalho ENTER/Return em `InputBegan` é ignorado nos primeiros 0,8 s (evita que o Enter enviado pelo executor ao rodar o script dispare o `startLoad` sozinho logo que o loader abre).

## Ajustes 9 (2026-12-20): hint ENTER dentro do card Access key + linhas de informação
- `shortcutRow` (badge `ENTER` + `Load script`) saiu da Home e virou filho do `keyCard` (LayoutOrder 10), separado do conteúdo por uma divisória `1 px COL.Stroke` (LayoutOrder 9); a Home ficou só com o `Columns`.
- Card Access key ganhou linhas no estilo `infoRow` do card Session (a função `infoRow` foi movida para antes da Home): `Key status` (LayoutOrder 6; `Not checked` em `COL.Muted`, depois `Valid` em `COL.Success` — novo `rgb(126,201,155)` — ou `Invalid` em `COL.Error`, via `setKeyStatus`, atualizado nos mesmos pontos da validação real: `okList` falhou → `Not checked`, key rejeitada → `Invalid`, key aceita → `Valid`; digitar/`Delete` volta para `Not checked`) e `Script version` (LayoutOrder 7, valor `BRAND.Version`, nova constante `v0.1` usada também no rodapé). `Last updated` foi omitido (não existe data no código nem na resposta do servidor).
- Alinhamento das colunas: o loop de layout agora calcula a altura natural de cada coluna (`leftCol − keySpacer`, `rightCol − (discordSpacer + 14)`) e iguala as duas: se a direita for maior, cresce o `keySpacer` (card da key); se o card da key for maior (caso atual: 457 vs 371), cresce o `discordSpacer` invisível colocado antes do `Join the Discord` (LayoutOrder 2; botão passou a LayoutOrder 3), que fica ancorado na base do card do Discord. Medido: win 880×601, colunas 457/457, bases 703/703, `keySpacer` 0, `discordSpacer` 72, card do Discord 220, Session 225 (natural), gap cards→rodapé 16 px, rodapé colado na base.
- Testado ao vivo: `Key status` inicial `Not checked` (140,140,140); digitar/Delete → `Not checked`; key inválida → `Invalid` (224,108,108); key válida → `Valid` (126,201,155) já com a intro na tela; `Script version` = `v0.1`; hint dentro do `keyCard`.

## Ajustes 10 (2026-12-20): sem rodapé, sem hint ENTER, frase no card do Discord
- Removidos: o rodapé inteiro (`footer`, linha divisória, `footerLeft`, label `Frutuoso HUB`, `VersionLabel` `v0.1`), o `keySpacer`, a divisória do hint e o `shortcutRow` (badge `ENTER` + `Load script`) do card Access key, e o `discordSpacer`. Nada no código referencia esses elementos; o atalho ENTER continua igual (`textBox.FocusLost` com `enterPressed` e o `InputBegan` de Return chamam `startLoad`).
- Altura da janela: `win.Size = (880, 60 + homePage.AbsoluteSize.Y)` — o padding inferior de 16 px vem do `UIPadding` do `homePage` (mesmo das laterais). Medido: janela 880×490, topo/lados/baixo = 16 px.
- Card do Discord: novo `TextLabel` (LayoutOrder 2) entre o cabeçalho e o botão — `Get updates, report bugs and request new games.`, 13 px, `FONT_REG`, `COL.Muted`, `TextXAlignment.Left`, `TextWrapped = true`, `AutomaticSize.Y`, `Size (1,0,0,0)`; ficou em 1 linha (13 px) com o gap 14 do card de cada lado (cabeçalho→texto e texto→botão).
- Alinhamento sem espaçadores: a coluna direita (Discord 161 + 12 + Session 225 = 398) passou a bater com a esquerda (gameCard 96 + 12 + keyCard 290 = 398) usando `infoRow` com parâmetro de altura — 28 px nas duas linhas do card Access key e 30 px no Session; o loop de layout agora só cuida da altura da janela. Medido: colunas 398/398, bases 700/700.
- Testado ao vivo: sem `Footer` nem label `ENTER`; `Hide`/`Show` mascara; key inválida → `Key status` `Invalid` (224,108,108); `Delete` → `Not checked`; texto do Discord presente e com 1 linha.

## Ajustes 11 (2026-12-20): intro no início do loader (não mais no Load script)
- Reestruturação: as antigas infos dinâmicas viraram funções `detectExecutor()`, `detectGame()`, `loadSession()`; toda a construção da UI (janela/Home + comportamentos + wiring + init + API getter) foi envolvida em `buildHome = function() ... end`; `homeWin`/`homeScale` ficam em upvalues para o `revealHome()`. A janela nasce `Visible = false, GroupTransparency = 1`.
- Nova intro (`introBuild()` executada no topo do arquivo, logo depois do overlay): card `LoadIntro` 320×184 (CanvasGroup ZIndex 5) com anel (`UIGradient` no `UIStroke`, spin em loop), logo F, barra 200×6, status `Initializing...` e botão `IntroCloseButton` (X 26×26 → `cleanup()`; `cleanup` agora faz `introCancelled = true` + `destroyIntro()`). `runIntro(onFinished)` roda as 5 etapas em `task.spawn`: `Initializing...` 0.20 (nada), `Detecting executor...` 0.40 (`detectExecutor`), `Identifying game...` 0.65 (`detectGame`, rede), `Loading session...` 0.85 (`loadSession`), `Building interface...` 1.00 (`buildHome`, monta a Home oculta); cada work em `pcall` com `warn` se falhar; ≥0,40 s por etapa, ≥2,0 s no total; depois fade out 0,22 s, `destroyIntro()` (cancela spin/fill), `revealHome()` (Visible=true, UIScale 0.965→1, GroupTransparency 1→0 em 0,30 s). O arquivo termina com `runIntro(revealHome)`.
- `startLoad` reescrito sem intro: `setLoadButton(true, "Checking...")` (botão `Active = false`), na key OK vira `"Loading..."`, em qualquer erro `setLoadButton(false)` → `"Load script"`; removidos `progressTrack`/`progressFill`/`startLoadingAnim`/`stopLoadingAnim`, `setBadge("Checking…")` e o status "Checking key…". `State.homeReady` (false até `revealHome`) bloqueia `startLoad` antes da Home aparecer. Removidos `introOpen`/`introClose`/`restoreMainWindow` e o bloco "Intro (Play Intro)" da inicialização.
- Medido no cliente: etapas em 0,00 / 0,42 / 0,80 / 1,21 / 1,62 s, fill 0→0,20→0,40→0,65→0,85→1,00, intro some em 2,26 s, Home faz fade in (gt 1→0 em ~0,3 s) já com 880×490; `Load script` com key válida: botão `Checking...` (0,00–0,19 s) → `Loading...` (0,21–1,82 s) → loader fecha e o aviso aparece, sem intro; key inválida: volta a `Load script`/`Active=true` + `Key status = Invalid`; X durante a intro destrói GUI/API/cleanup sem a task recriar nada depois.

## Ajustes 12 (2026-12-20): Key status fixo ON, sem linha de status, "Copied Link" no Get a key
- `Key status` agora é sempre `ON` em `COL.Success` (rgb 126,201,155): `infoRow(keyCard, 5, "Key status", "ON", 32)`; removidos `setKeyStatus` e as 5 chamadas (não muda mais para Not checked/Valid/Invalid).
- Removida a linha `statusLabel` do card Access key (o texto que aparecia abaixo dos botões conforme a ação). `setStatus(text, color)` virou no-op para não mexer no resto da lógica; o retorno visual fica no próprio botão (`Checking...`/`Loading...` + `Active=false`) e no badge (`Key required`/`Invalid key`/`Key valid`).
- Layout: para as colunas continuarem fechando com a linha removida, o `keyCard` passou de `gap = 10` para `gap = 13` e as duas `infoRow` do card passaram de 28 para 32 px — medido: keyCard 290, colunas 398/398, janela 880×490.
- `Get a key`: ao clicar copia o link (inalterado) e dispara a animação "Copied Link": texto vira `Copied Link`, `UIScale` pulsa 1.06 → 1 (Quint 0,24 s) e, após 1,4 s, o texto volta para `Get a key` (token `getKeyToken` evita reset de um clique anterior atropelar o mais novo).
- Testado ao vivo: `ON` verde (126,201,155), sem label de status; `Get a key` → texto `Copied Link` com pulso e volta após 1,6 s; key inválida → botão volta a `Load script`/`Active=true` e badge `Invalid key` mantendo `Key status` `ON`.

## Ajustes 13 (2026-12-20): tela de aviso do Dispatcher sem rodapé, sem selo e botão junto aos passos
- Removidos do `FrutuosoNotice`: o rodapé inteiro (`footer`, divisória, `footerLeft` + label `Frutuoso HUB`, label `Supported games load automatically`) e o selo do cabeçalho (`connBadge`, `onlineDot`, label `Connected`) — o X ficou sozinho em `Position (1, -22, 0.5, 0)`.
- `content` virou `Frame` com `AutomaticSize.Y` (Sem `Size (1,0,1,-112)`) e `pad(content, 21, 23, 23, 23)`: 23 px embaixo = mesmo padding das laterais (as laterais dessa tela são 23). A janela agora fecha em `win.Size = (880, 60 + 21 + leftH + 23)` → 880×457 (era 880×508 com rodapé de 52).
- Card direito: removido o `rightSpacer`; `btnJoin` passou a `LayoutOrder = 4`, logo abaixo dos passos (gap 16 do UIListLayout → 20 px medidos do texto do passo 3 até o botão). O loop pós-layout continua igualando `rightCard` à altura de `leftCard` (353), então a sobra (~76 px) fica como padding no pé do card do Discord.
- Medido: win 880×457; cards 517×353 e 297×353, bases 676/676; folga cards→janela 23 = laterais 23; topo 21; sem `Footer` e sem labels `Connected`. Fluxo local (placeId forçado p/ não suportado) e Dispatcher não tocam na Home do Loader.

## Ajustes 14 (2026-12-20): "Join the Discord" ancorado na base, alinhado aos botões do card esquerdo
- `rightCard` deixou de ter UIListLayout próprio: o conteúdo (header, texto, passos) agora vive em `rightStack` (`Frame` com `AutomaticSize.Y` + `UIListLayout` gap 16, `LayoutOrder` 1..3) e o `btnJoin` é filho direto de `rightCard` com `AnchorPoint = Vector2.new(0, 1)`, `Position = UDim2.new(0, 0, 1, 0)`, `Size = (1, 0, 0, 42)` — o `UIPadding 20/24/20/24` do card posiciona a base 20 px acima da borda e 24 px das laterais (largura 249), igual aos botões do card esquerdo. `rightCard` sem `AutomaticSize` (altura vem do loop = `leftCard.AbsoluteSize.Y`).
- Medido: win 880×457; cards 517×353 / 297×353 (bases 676/676); `Request this game`/`Close`/`Join the Discord` todos com base 656 e altura 42; folga até a base do card 20/20; sobra passo 3 → botão 76 px (é o espaço que empurra o botão para a base).
- Nenhuma linha, texto ou botão novo; lógica de Request this game / Close / Copy / Join the Discord intocada.

## Ajustes 15 (2026-12-20): script do jogo games/blade_odyssey.lua (v1)
- Criado `games/blade_odyssey.lua` (1928 linhas) com a Library do Frutuoso HUB: janela 960×570, abas Home, Farm, Bounties, Progressão, Relíquias, Teleport, Player, Config. Loader 100% key → Dispatcher → `ScriptUrl` já apontando para esse arquivo.
- Farm: lista clicável de mobs (11) e bosses (11) (catálogo de BountyConfig + MobTemplates + Workspace), tipo de TP (Atrás/Na frente/Acima/Girando), distância/altura/giro, Auto M1 via `Modules.HoldAttack.setAuto`, viagem automática por `RequestTeleport` (`Workspace.Portals`), posicionamento root-to-root + Humanoid Physics + CanCollide reafirmado (receita do AutoFarm). Medido ao vivo: Viajando→Ancient Tree, atrás do Redmane a 6.0 studs, HP 198000, 2 abates + 360 gold em 18 s.
- Bounties: `BountyRequest` Get/Accept(index)/Claim(QuestId); aceita a oferta de maior Gold entre as permitidas (dropdown "Bounties a ignorar"), troca o alvo do farm e resgata ao completar. Testado: aceitou Redmane (6K), progresso 0/40→5/40 em 10 s.
- Progressão: Traits (`TraitRequest` Get / Reroll slot+keepIds; 1 cristal ou 2500 gold; Para quando o trait atual está na lista "manter"), Raças (`RequestRacesInfo`, `RollRandomRace` até alvo, `RequestRaceChange` direto), Golden Quests + Battle Pass (`RequestGoldenQuests`, `RequestClaimGoldenQuest(id)`, folder `Remotes.BattlePass.ClaimAllTiers`).
- Relíquias: `VoidDealerRequest` Get/Buy/Open (auto comprar ofertas ≤ Traces; vai para Neon Oasis e para 5 studs do Void Dealer antes de transacionar — servidor rejeita longe); labels de estoque/Traces; "Abrir relíquias prontas".
- Teleport: dropdown de ilhas (portais do `Workspace.Portals` liberados por nível) e de NPCs/estações (`Workspace.Interactables` + Merchants; posições só existem se a ilha estiver carregada — Trait Altar tem fallback 940,12,-893).
- Player: nível, ouro, ouro/h (tracker), raça, arma/fruta/power, abates, tempo de sessão; ESP mobs/bosses via `Drawing` (texto nome HP distância); Anti-AFK (`VirtualUser` no `Idled`).
- Headless: `PlayerGui.FrutuosoBladeState.FrutuosoBladeControl` (ResetOnSpawn=false) — Status/Catalog/Select/Start/Pause/Configure/Refresh/Unload; `getgenv().__FrutuosoBladeControl`.
- Verificado ao vivo: carrega sem erro de console; 8 abas; catálogo 11 mobs + 11 bosses; farm Redmane com M1 + ouro; bounty auto; `Refresh` traz ofertas/estoque/cristais; reload via `live_reload` ok (um erro interno transitório da Library "attempt to index nil with 'Color'" ao derrubar a instância antiga, sem efeito).
- Pendências para próxima passada: auto Boss Rush/Dungeon/World Boss/Void Portal, compra em mercadores, auto-skills (sequências por arma), auto-equipar acessórios, Forja.

## Ajustes 16 (2026-12-20): farm — morte rápida, watchdog, respawn limitado, hold preservado
- `isTargetDead(model, humanoid)` (Health<=0, HumanoidState Dead, atributos/filhos Dead/DeadTag, ou model/humanoid sem pai): usada no bloco de abate do `farmStep` e na validação do `Heartbeat` (no lugar de `th.Health > 0`).
- Watchdog anti-travamento: `S.lastHP` / `S.stuckAt`; HP do alvo inalterado por > 3 s → alvo solto (nil em targetModel/Hum/Root, `releaseMotion()`, status "Alvo travado") e o loop procura outro; reset (`lastHP=nil`, `stuckAt=os.clock()`) ao adquirir alvo, limpar alvo, `selectTarget` e `setRunning(true)`.
- "Aguardando respawn" agora limitado a 3 s via `S.waitingSince` (cadáver na pasta não prende mais o loop; ao passar de 3 s vai para `travelTick` se `autoTravel`, senão "Sem alvo"). `waitingSince` é limpo ao achar alvo, ao sumir o modelo e no hop de spawners.
- `ensureTool`: removidos os dois `pcall(function() Hold.setAuto(false) end)` antes de `EquipTool` — trocar de arma não derruba mais o Auto M1.
- (Da rodada anterior, mantido) hop entre `Workspace.Spawners.<Ilha>` do mob a cada 0,55 s quando não há alvo vivo; Auto M1 não é mais desligado no abate.
- Medido ao vivo (Redmane, 45 s): 6 abates, intervalos 5.3 / 5.8 / 9.5 / 5.3 / 9.2 s, +630 gold; o watchdog disparou 1x ("Alvo travado" 6.36 s) e reacertou o alvo em 0.1 s; hold manteve `true` na troca de alvo (antes ficava `false` e rearmava a 1 s). Sem erros no console.

## Ajustes 17 (2026-12-20): farm — alvo fantasma em ClientMobs (causa raiz), blacklist + diagnóstico
- CAUSA RAIZ: `Workspace.ClientMobs` são cópias client-side dos mobs (sempre "vivas": 10/10, 13/13) que NÃO perdem HP quando atacadas. Quando todo Redmane real de `Mobs` estava morto, `findAliveTarget` escolhia o fantasma mais próximo de ClientMobs e ficava colado 12-18 s com HP 198000.
- `S.folderOrder = { "Mobs", "ClientMobs" }`: `findAliveTarget` varre as pastas nessa ordem e usa a primeira que tiver alvo vivo (fora da blacklist); ClientMobs só como fallback. `isTargetDead` movido para antes de `findAliveTarget` e usado lá também.
- Blacklist: `S.badTargets[model] = os.clock() + 15` quando HP não muda por 1,5 s com `S.holdOn` e dist <= `S.distance + 3`; `findAliveTarget` ignora e limpa expirados; limpa no `selectTarget` e no `setRunning`.
- Diagnóstico: `diagStuck()` → `print("[Frutuoso Farm][diag] ...")` + `S.reason` + `S.diagLog` (exposto no `Status`), com nome, pasta, Health/MaxHealth, GetState(), tool, S.holdOn, Hold.isAuto(), distância 3D, S.distance/altura, e contagem viva/total por pasta (`folderStats`). Watchdog com `S.stuckLogged` (loga 1x por travada em 1,5 s; solta em 3 s).
- PROVA (40 s forçado `folderOrder = {ClientMobs, Mobs}`): 0 abates, 21 logs, todos `Redmane (ClientMobs) hp=198000/198000 state=Running tool=Void Hunter holdOn=true isAuto=true dist=6.0 | Mobs 8-13/10-13 vivos . ClientMobs 13/13 vivos`.
- Padrão (Mobs primeiro): 60 s → 35 abates, +1998 gold, intervalos 0,5-2,2 s (1 log fantasma de fallback); 30 s → 18 abates, +1170 gold, 2 logs fantasma.
- Testes (a)(b)(c) do M1 (22 s cada, Mobs primeiro): base 18/25 s; dist=3 → 15 abates; repositionEps=0.5 → 13 abates + 2 diags; reholdOnSwitch=true → 15 abates — nada disso mudou o resultado (o M1 já acerta o alvo real a 6 studs com holdOn=true e tool equipada); ficaram como opções (`Configure{repositionEps=, reholdOnSwitch=, folderOrder=}`) com padrão 0/false/{Mobs,ClientMobs}.

## Ajustes 18 (2026-12-20): farm — posicionamento por chão real (peito a peito) em vez de pés a pés
- Problema: `heightCorrection = h.HipHeight + root.Size.Y/2 - th.HipHeight - tr.Size.Y/2` alinhava os pés do jogador aos pés do mob; com mob maior que o jogador a correção ficava negativa e o root ia para baixo do terreno (só funcionava como Titan).
- Base: `MAX_RISE = 8` (constante no topo) e `groundYAt(x, z, fromY, character)` com um único `GROUND_RAY = RaycastParams.new()` (`FilterType.Exclude`), ignorando character + `Workspace.Mobs` + `Workspace.ClientMobs`, raio de fromY+3 para baixo, comprimento 500.
- Heartbeat: `local ch, h, root = body()`; primeiro só o horizontal (`flatPos`/`lookFlat` por farmType), depois `rootAboveGround = h.HipHeight + root.Size.Y/2`, `ground = groundYAt(flatPos.X, flatPos.Z, tr.Position.Y, ch)`, `y = tr.Position.Y` → `y = math.max(y, ground + rootAboveGround + 0.5)` se houver chão → `+ max(S.height, 4)` em "Acima" ou `+ S.height` nos demais → `y = math.min(y, ground + rootAboveGround + MAX_RISE)`. `dest = (flatPos.X, y, flatPos.Z)`; `look = (lookFlat.X, dest.Y, lookFlat.Z)`. `th.HipHeight`/`tr.Size.Y` não são mais usados.
- Slider "Altura": `Min` passou de -10 para 0 (Default 0, Max 30).
- Debug: `S.lastDest` / `S.lastGroundY` expostos no `Status` (destY e ground(Y) para conferência).
- Medido ao vivo (Redmane, Bandit, Titan Fruit, Colossal Titan):
  (a) normal x Redmane: rootY 9.5 = mobY 9.5, ground 6.2, pés 2.33 acima do chão, HP 90414→31242→0, kills +.
  (b) normal x Bandit: rootY 10.2-10.6 = mobY, ground 7.6, pés 1.57-1.97 acima, HP 133, kills +.
  (c) Titan Fruit x Bandit: root 12x12x6, rootY 14.1 = ground 7.6 + 6 + 0.5, pés 0.49 acima do chão, kills +.
  (d) Colossal Titan (mobY 42, ground 12): normal → rootY 21.0 (= ground+1+MAX_RISE), pés 7.98, HP 1.899M→1.388M (M1 acerta); Titan → rootY 26.0 (= ground+6+MAX_RISE), HP 2.608M→2.558M.

## Ajustes 19 (2026-12-20): farm — armas & skills, multi-select de mobs/bosses com prioridade de boss, script em inglês
- **Armas & skills (nova groupbox "Weapons & Skills" na aba Farm)**: armas possuídas = filhos de `ReplicatedStorage.Skills` presentes em `Player.Inventory` ou `Player.Backpack` (mais `CurrentWeapon/CurrentFruit/CurrentPower`) → 21 armas no teste; dropdown `Weapon (equip on select)` chama `equipWeapon`: se o tool está na mochila usa `Humanoid:EquipTool`, senão `RS.Events.Remotes.Weapons.RequestEquipWeapon:FireServer(nome)` e re-tenta `EquipTool` após 1 s; skills = filhos de `Player.AvailableSkills` com atributo `SkillLevel > 0` que existem em `RS.Skills[arma]`, ordenadas por nível (Z/X/C/V) → dropdown multi `SkillSelect`; botão **Refresh weapons & skills** (`refreshWeapons()` + label "Weapon: <arma> · Skills: N · refreshed" por 1,6 s); checkbox **Auto Skills** (`S.weapon.auto`, 1 cast a cada `S.weapon.delay` = 0,6 s, round-robin com `S.weapon.idx` pulando skills em `Player.SkillsOnCooldown` cujo `.Value` (epoch `os.time()`) ainda é futuro; cast = `RS.Events.Remotes.RequestSkillUse:FireServer(skill, true)`; só com o tool do `S.weapon.current` na mão). Checkbox **Auto Attack (M1)** (`ui.autoAttack`) espelhado com o `ui.m1Toggle` do FarmBox via `setAutoM1(v, from)` com flag `S._syncM1` (SetValue dispara Callback → sem guard daria loop). Dropdown só é sincronizado no load com `S.weapon.silent = true` (SetValue também dispara Callback). `Status` expõe `weapon, weaponList, weaponSkills, weaponSelected, weaponAuto, weaponCasts`. `Configure{weapon=, skillsAuto=, skills=, skillsDelay=, autoM1=}`.
- **Multi-select mobs + bosses**: `S.selected` (dict nome→true); clique na linha chama `toggleTarget` (owner: `selected = S.selected[name] == true`); `priorityList()` ordena por `BOSS_NAMES` primeiro (de `rebuildNameSets`) e nível decrescente; `selectedTarget` = alvo atual. Em `farmStep`, sem alvo: percorre `priorityList()` buscando o primeiro com modelo vivo; se nenhum, faz `hopTick` nos spawners de cada alvo na ordem de prioridade; depois "Waiting for respawn" (máx 3 s) + `travelTick` no alvo de maior prioridade. `S.hop.name` invalida o cache de spawners ao trocar de alvo; `S.selectedTarget = nil` zera a seleção (farm é pausado). `Select{targets={...}}` e `Configure{targets={...}}` para testes headless; `Select "Nome"` continua selecionando um só.
- **Script todo em inglês**: todos os literais de UI/status/log/comentários traduzidos (`Atrás→Behind`, `Na frente→In front`, `Acima→Above`, `Girando→Orbit`, `Viajando→Traveling`, `Aguardando respawn→Waiting for respawn`, `Alvo travado→Target stuck`, `Abates→Kills`, `Ouro→Gold`, etc.); ids de opções renomeados (`FarmMode, Distance, Height, OrbitSpeed, FarmEnabled, AutoTravel, RaceTarget`); zero acentos restantes no arquivo.
- Medido ao vivo: weaponList 21 armas; `Configure{weapon='Shadow Monarch Greatsword'}` → `CurrentWeapon=Shadow Monarch Greatsword`, tool na mão idem, skills `[Thunder Blessing:10, Static Ruin:20]`; volta para Void Hunter → skills `[Hoarfrost Rend:10, Rime Tempest:20, Judgment Cut:30, Stage Domination:40]`. Auto Skills (Void Hunter, 3 skills, 14 s vs Bandit): 20 casts, cooldown presente em 32/35 amostras, kills +4. Multi-select {Bandit, Bandit Chief}: seleção mostrada, alvo inicial Bandit Chief (boss), mata o Chief em <0,5 s, cai para Bandit enquanto o Chief respawna, volta ao Chief quando ele nasce (log: Chief alvo em 0,3 s → Bandit → Chief em 17,7 s com kills +1 → +2 no Chefão). Dropdown de arma exibe "Void Hunter" após o load.

## Ajustes 20 (2026-12-20): um único "Auto Attack (M1)", botão Discord do menu lateral funcionando, aba Config com as opções completas da Library
- **Um único checkbox de M1**: removido o `ui.autoAttack` duplicado da groupbox "Weapons & Skills" (fica só o `ui.m1Toggle` do "Auto Farm"); `setAutoM1(v, from)` agora espelha apenas `ui.m1Toggle` e o `Configure{autoM1=}` continua ligando/desligando o mesmo estado.
- **Botão Discord (rodapé do menu lateral)**: não fazia nada porque o `DiscordButton` da Library só abre `N.DiscordTab` (ou copia `W.DiscordInvite`) — e o script não chamava `Window:AddDiscordTab`. Adicionado `Window:AddDiscordTab{ Title="Frutuoso", Invite="discord.gg/frutuoso", Website="github.com/NickolasFrutuoso/FrutuosoHUB", Description="..." }` (igual ao Example); a aba Discord fica oculta na barra de abas e o botão do menu lateral a abre (Copy invite / Website). Verificado: `firesignal(DiscordButton.MouseButton1Click)` → textos `discord.gg/frutuoso`, `Copy invite`, `Website` visíveis.
- **Aba Config completa** (antes só tinha Menu: Toggle UI, Always on top, Unload): portado o conteúdo da aba Settings do `Example.lua` — groupbox **Interface** (label Size/Pos + RefreshSizeLabel no loop de 0,5 s, Copy size & position, Toggle Button, Toggle Button Mode, Display Island, UIScale 50-150% com `Library._PointersDown`/`_PendingUIScale`, Adaptive Size, Weather, Weather Mode, Background Dim, Dim Amount), groupbox **Theming** (ColorPickers Accent/Backgrounds/Main Backgrounds/Outline/Text Color sincronizados com `Options[SchemeKey]`), `ThemeManager` (SetFolder "FrutuosoHUB", `ApplyToTab` → "Themes": Theme list, Load/Delete theme, Theme JSON, Import/Export) e `SaveManager` (IgnoreThemeSettings, SetIgnoreIndexes{"MenuKeybind"}, SetFolder "FrutuosoHUB/<PlaceId>", `BuildConfigSection` → "Configuration": Create/Load/Overwrite/Delete config, Set/Reset autoload = auto save/load, Config JSON, Import/Export). Inicialização: `Library:SetIslandEnabled(true)` (padrão dos toggles batendo com o estado real).
- Verificado ao vivo: 1x "Auto Attack (M1)" na aba Farm; toggles Display Island/Adaptive Size/Toggle Button refletem `Library.IslandEnabled/AdaptiveSize` ao clicar (true→false→true); checkbox claro = ON (0.91,0.91,0.925) vs escuro = OFF; Config mostra Interface/Theming/Themes/Configuration com todos os botões/dropdowns e sem corte/sobreposição de layout.
- Observação: a aba Config do jogo usa os mesmos ids de opção do Example (`UIScale`, `AdaptiveSize`, `DisplayIsland`, `ToggleButton`, `WeatherSelect`, `BackgroundDim`, `DimAmount`, `ToggleButtonMode`, `MenuKeybind`), sem colidir com os ids do farm/bounties/progress/relics/teleport/player.

## Ajustes 21 (2026-12-20): Auto Bounties respeita a seleção do farm e desliga de verdade
- Bugs: (1) o `bountyTick` aceitava a oferta de maior gold (Titan, 4300) e chamava `selectTarget(mob)` mesmo com o jogador farmando Bandit -> trocava o alvo sozinho; (2) ao desmarcar "Auto Bounties" o `bountyTick` parava, mas o farm continuava rodando no mob que o bounty tinha selecionado (e a seleção do usuário já tinha sido sobrescrita).
- Correções:
  - `setBountyAuto(v)` (declarado antes da UI; toggle e `Configure{bountyAuto}` passam por ele, `S.bounty.silent` evita dupla chamada no `SetValue`): ao desligar, se `S.bounty.autoSet` (bounties escolheram o alvo), restaura a seleção anterior (`prevSel/prevTarget/prevRunning`), limpa alvo/hop/badTargets, para o farm se ele não estava rodando antes, atualiza as linhas e o Status. Ao desligar também limpa `activeKey`.
  - `bountyTick`: com seleção manual do usuário (`hasSelection()` e `not autoSet`), **nunca** troca o alvo — só aceita ofertas de mobs selecionados, e só mantém o farm rodando se o mob do bounty ativo estiver entre os selecionados (senão ignora e deixa o bounty ativo expirar). Sem seleção manual, considera ofertas de qualquer mob e, quando há bounty ativo, assume o farm (`autoSet = true`, snapshot `prevSel/prevTarget/prevRunning`) seguindo o mob do bounty.
  - `toggleTarget` / `Configure{targets}` / `Select{targets}`: clique/definição manual zera `S.bounty.autoSet` (o usuário reassume a seleção).
  - `Accept` agora lê a resposta: se vier mensagem (ex.: "TooFar"/"Stand next to the board...") guarda em `S.bounty.lastMsg` e espaça para 8 s; `Status` expõe `bountyAutoSet` e `bountyLastMsg`.
- Medido ao vivo: `{targets={'Bandit'}, bountyAuto=true}` 12–22 s → alvos vistos só `Bandit`, seleção `[Bandit]`, 11–28 abates, bounty ativo (Titan) intacto e ignorado; desligar → seleção continua `[Bandit]`, farm segue. Sem seleção + `bountyAuto=true` → `autoSet=true`, `sel=[Titan]`, farm em Titan; desligar → `sel=[]`, `run=false`, `status=Idle`. (Cliques manuais do usuário no cliente durante os testes apareceram como flips do toggle no trace — não era o script.)

## Ajustes 22 (2026-12-20): Bounties "to farm", Traits (altar + item equipado + custo real), Races multi-alvo, NPC via portal, Player separado
- **Bounties**: dropdown `BountyFiltro` ("Bounties to ignore") → `BountyFarm` **"Bounties to farm"**: marcado = farmar (default = todos os 8). `bountyAllowed(key)` agora exige o key/mob marcado; ofertas escolhem o **maior gold entre os permitidos** (e, com seleção manual de farm, só entre os mobs selecionados). Bounty ativo que não está na lista é **abandonado** (`BountyRequest "Abandon"`, com `skipKey/skipUntil` de 10 s) para liberar ofertas. `Configure{bountyFarm={...}}` para testes. Medido: ativo Titan + lista sem Titan → "abandoned excluded bounty", servidor ficou `Active=none` e o farm não pegou Titan.
- **Traits**: o arg do Reroll é o **nome do item** (`Equipped[slot]`), não o número do slot — o script mandava `1` e levava `NotEligible`; agora `InvokeServer("Reroll", itemName, keepIds)` devolve `(true, {Rolled=..., Kept=...})` ou `(false, "NoCrystals|NoGold|TooFar|Busy|...")`. `keepIds` = traits marcados em "Stop when rolled (keep)"; com a lista vazia manda **todos os 30 ids** (senão o servidor descarta todo roll); o dropdown começa vazio (`SetValue({})`), antes vinha "Keen Edge" pré-marcado. Custo real: **1 Trait Crystal + GoldCost (2500)** — antes era "crystal OU gold" e o script rolava sem cristal. Proximidade: `TraitRequest "Reroll"` exige ficar ao lado do **Trait Altar** (Red Valley, 940,12,-893; `TooFar` longe): `traitTick` viaja via `RequestTeleport("Red Valley")` se o altar não estiver carregado e usa `simpleTeleport` a 5 studs do altar antes de rolar; o botão "Reroll once now (goes to the Trait Altar)" faz o mesmo. Dropdown "Weapon (trait slot)" (1/2/3) → **"Equipped weapon / power / fruit"** com os nomes de `td.Equipped` (Void Hunter, Ruination, Titan Fruit…), atualizado em `refreshInfo` quando `Equipped` muda. Labels: `Trait (<item>): <trait> · <msg>`.
  Medido ao vivo: perto do altar com 2 cristais e 929.835 gold → `Reroll` ok, `{Rolled="SwiftStep", Kept=true}`, Crystals 2→1, Gold −2500, trait aplicado; auto com 1 cristal → rolou (SagesInsight, Gold 927.335→924.835) e parou em "no Trait Crystal" (crystals 0); longe (0,60,0) com auto ligado → teleportou para Red Valley (937,11,-889) em <0,6 s e parou em "no Trait Crystal".
- **Races**: dropdown `RaceTarget` vira multi "Target races (stops when one is reached)"; `S.race.targets` (dict) + `S.race.list` (18 raças de RequestRacesInfo); `raceTick` só continua enquanto a raça atual não está em `targets` → para com `reached: <raça>`; "Change directly" usa o primeiro alvo selecionado; `Configure{raceTarget|raceTargets}`. Medido: targets {Human, Vampire} com raça atual Vampire → 1 tick e `Status: reached: Vampire`; dropdown mostra "Human, Vampire".
- **Teleport → NPC**: `Go to NPC` agora resolve o NPC fora da ilha: `islandOfNpc` (procura um modelo com o nome dentro de `Workspace.Environment.<Ilha>`; fallback `Trait Altar/Blacksmith→Red Valley`, `Void Dealer/Void Artisan→Neon Oasis`), `fire(Remotes.RequestTeleport, portalName)` e espera até 12 s o `BasePart` carregar, então `simpleTeleport` a 5 studs; ilha desconhecida → tenta cada portal (`portalList`) por 2,5 s. Status: "traveling to <ilha> (portal) for <npc>" / "went to <npc> (<ilha>)". Medido: em Red Valley → "GoNpc Void Dealer" → status "went to Void Dealer (Neon Oasis)", root foi de (937,11,-889) para (1643,24,2282). Ação headless `GoNpc "<nome>"`.
- **Player**: `Weapon`, `Fruit` e `Power` agora em linhas separadas (`ui.pWeaponLabel/pFruitLabel/pPowerLabel`), no lugar de uma linha só.
- `Status` expõe também `traitTarget`, `raceTargets`, `raceTarget`, `raceList`.

## Ajustes 23 (2026-12-20): removida a groupbox "Status" da aba Farm
- A aba Farm ficou só com Auto Farm, Weapons & Skills, Mobs (multi-select) e Bosses (multi-select); a groupbox "Status" (Status/Target/Kills/Gold) foi removida a pedido (o controle headless `Status` e a aba Player continuam com os dados). `ui.statusLabel/targetLabel/killLabel/goldLabel` deixaram de existir; `updateLabels()` já checa `if ui.x then` e virou no-op para esses labels. Verificado: reload sem erro, 0 headers "Status" na aba Farm.

## Ajustes 24 (2026-12-20): nova aba Fishing — Auto Fish (insta E na Fish Pond) + Auto Sell no Fisherman
- **Pesca no jogo**: `Workspace.Environment["Floating Village"]["Fish Pond"]` tem um `ProximityPrompt` com `ActionText = "Fish"` (HoldDuration 2.5, range 45) em cima do "hangar" de madeira; o jogador fica em pé nas tábuas (~`245, 20.3, 1648.4`, posição do usuário usada como referência `FISH_SPOT`). "Insta E" = `fireproximityprompt(prompt)` em loop (a cada 0,12 s): sem o hold de 2,5 s rende ~3 peixes/s (91 disparos → 40 peixes em 14 s; tipos: Bird Fish, Mediocre Mackerel, Carpe Diem, Alien Fish).
- **Venda**: `Remotes.Merchant.SellAllFish:FireServer()` (RemoteEvent) vende todos os peixes quando o jogador está ao lado do `Interactables.Merchants.Fisherman` (parte em ~`311,21,1728`, mesma ilha); testado: 59 peixes → 0, +5.388 gold. Longe não vende.
- **Script** (`games/blade_odyssey.lua`): aba nova **Fishing** (ícone `fish`) com groupbox "Auto Fish": toggle `FishAuto` "Auto Fish (instant E at the Fish Pond, Floating Village)" (ao ligar pausa o Auto Farm, porque a pesca teleporta o personagem), toggle `FishAutoSell` "Auto sell all fish at the Fisherman" (default true), slider `FishSellAt` "Sell when bag reaches" (10–200, default 100), labels "Fish in bag: N / limit · sold: N" e "Status: …", botão "Sell all fish now (goes to the Fisherman)".
- `fishTick()` no loop principal (a cada 0,12 s): sem prompt (ilha não carregada) → `RequestTeleport "Floating Village"` (a cada 6 s); fora do `FISH_SPOT` → `simpleTeleport` para as tábuas; senão dispara o prompt (insta E). Contagem de peixes = soma dos itens do Inventory com nome de peixe (contém "fish" menos "Fish Bones", mackerel, carpe, tuna, salmon, trout, cod, bass, eel, shark, squid, octopus, crab, herring, anchovy, pike). Quando `bag >= limit` e `fishSell` → fase `sell`: teleporta para o lado do Fisherman, chama `SellAllFish` a cada 0,6 s; termina quando `bag == 0` ou quando o total para de cair por 1,6 s (peixe atrasado que entrou depois da venda conta como "N left", cooldown de 5 s antes de vender de novo); soma em `sold`, fase `idle` → próximo tick volta ao `FISH_SPOT` e continua pescando.
- **Medido ao vivo** (limite 25): 0,4 s bag subindo (13→28), 5,3 s bag 31 → teleportou para (315,25,1732) ao lado do Fisherman, 6,1 s bag 1, 8,1 s `idle` "sold, 1 left" `sold=30`, 8,9 s de volta em (245,20,1648) pescando de novo (bag 3→33 em 6 s). `Status` expõe `fishAuto, fishSell, fishLimit, fishBag, fishSold, fishPhase, fishMessage, fishFired`; `Configure{fishAuto=, fishSell=, fishLimit=}`.

## Ajustes 25 (2026-12-20): textos curtos (só o necessário) + Stock das Relics em uma linha por relíquia
- Labels de toggles/botões/dropdowns encurtados: "Auto Fish (instant E at the Fish Pond, Floating Village)" → **Auto Fish**; "Auto sell all fish at the Fisherman" → **Auto Sell Fish**; "Sell when bag reaches" → **Sell At**; "Sell all fish now (goes to the Fisherman)" → **Sell Now**; "Auto Bounties (accept, farm and claim)" → **Auto Bounties**; "Auto claim (Golden / Battle Pass)" → **Auto Claim**; "Refresh offers"/"Refresh weapons & skills"/"Refresh stock" → **Refresh**; "Travel to target island" → **Auto Travel**; "Weapon (equip on select)" → **Weapon**; "Equipped weapon / power / fruit" → **Item**; "Stop when rolled (keep)" → **Keep Traits**; "Auto reroll (1 Trait Crystal + 2500 gold, at the Trait Altar)" → **Auto Reroll**; "Reroll once now (goes to the Trait Altar)" → **Reroll Once**; "Target races (stops when one is reached)" → **Target Races**; "Auto roll until a target race (1 Essence of Rebirth)" → **Auto Roll**; "Change directly to target race (game price)" → **Change Race**; "Auto buy relics (go to dealer, Buy offers)" → **Auto Buy Relics**; "Open ready relics" → **Open Relics**; "Teleport to island" → **Teleport**; "NPC / station" → **NPC**.
- Relics → Void Dealer: `ui.relicStockLabel` vira só o cabeçalho "Stock:" e `ui.relicStockLines` (5 labels, `AddLabel("")` + `SetVisible(false)` quando sobra) recebe uma relíquia por linha (`Item (N Traces) [bought]`); `refreshInfo` preenche as linhas visíveis e esconde as vazias. Medido: Stock: / Ash Relic I (8 Traces) / Murk Relic I (8 Traces) / Gloom Relic I (8 Traces) / Rift Relic I (20 Traces) / Abyss Relic I (20 Traces), sem truncar nem sobrepor (screenshot conferido).

## Ajustes 26 (2026-12-20): tudo que demonstra valores/lista em linhas separadas (como o Stock das Relics)
- Bounties: `Active:` + `Progress:` em linhas próprias; `Offers:` com **uma oferta por linha** (`ui.bountyOfferLines`, 5 labels, oculta as vazias; formato `Key — Gold`); `Completed:` e `New offer in: Ns` separados.
- Quests: `Daily quests:` / `Weekly quests:` / `Claimed:` / `Battle Pass:` em linhas separadas.
- Traits: `Crystals:` / `Gold:` / `Pity:` em linhas separadas; `Trait (item): X` e `Status: msg` separados (`ui.traitMsgLabel`).
- Races: `Race:` / `Essences:` separados. Relics: `Traces:` / `Rotation:` separados (+ Stock já linha por relíquia).
- Fishing: `Fish in bag: N / limit` e `Sold: N` separados. Player: `Gold:` e `Gold/h:` separados (Weapon/Fruit/Power já estavam).
- Weapons & Skills: `Weapon: X`, `Skills: N` e a mensagem ("refreshed"/"equipping...") em `ui.weaponMsgLabel` que só aparece quando há texto.
- Verificado ao vivo: Offers → `Redmane — 6.0K` / `FallenAngel — 3.6K` / `IceKnight — 2.8K` em linhas distintas; todas as labels novas presentes no `gethui().FrutuosoHUB`; compile/reload ok.

## Arquivos
- `Loader.lua` (novo), `keys.json` (novo), `README.md` (seção nova).
- Cópia local no workspace do Real: `FrutuosoHUB/Loader.lua`.
