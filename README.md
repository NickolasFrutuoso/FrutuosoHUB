# Frutuoso HUB — UI Library

Biblioteca de interface em arquivo único (base para todos os nossos scripts), com visual e API no estilo Alexandria/Ouroboros (base Obsidian).

- **Base:** [Obsidian UI Library](https://github.com/deividcomsono/Obsidian) (MIT, © 2025 deividcomsono)
- **Modificações/extras:** © 2026 Frutuoso — tema escuro padrão, fontes GothamSSm, Home tab, Crafting, Discord, dropdowns com Select All/Deselect (multi), sliders com glow no preenchimento, glow 4 camadas nos checkboxes marcados e nas barras de progresso, botão de minimizar, círculo flutuante arrastável com logo, contorno de janela arredondado, sidebar/rodapé estilo Alexandria, e os extras de Window/Tab.
- **Addons inclusos no mesmo arquivo:** `Library.ThemeManager` e `Library.SaveManager` (temas e configs).
- **Objeto global:** `getgenv().FrutuosoGetLibrary` (função que retorna a Library). Nunca use `getgenv().Library` — esse nome pertence ao hub Obsidian/Alexandria e é zerado no Unload dele.

## Arquivos

| Arquivo | O que é |
|---|---|
| `Library.lua` | A biblioteca completa (arquivo único, ~772 KB, 23 mil linhas) |
| `Example.lua` | Script de exemplo (Home, Automation, Quests, Shop, Teleport, Crafting, Settings, Discord) |
| `Loader.lua` | Loader + sistema de keys (tela "Frutuoso | Loader") |
| `Dispatcher.lua` | Intermediário: lê o PlaceId e executa o script do jogo certo (ou mostra o aviso de jogo não suportado) |
| `keys.json` | Lista remota de keys válidas lida pelo Loader |
| `LICENSE` | MIT (Obsidian + Frutuoso) |

## Documentação

| Guia | Conteúdo |
|---|---|
| [`docs/LIBRARY_GUIDE.md`](docs/LIBRARY_GUIDE.md) | Guia completo da Library: carregar, `CreateWindow`, Window/Tab/Groupbox, todos os elementos (Toggle, Dropdown, Slider, Button, Label, Input, KeyPicker, ColorPicker, Viewport…), métodos, `Notify`, temas (`ThemeManager`), configs (`SaveManager`), `AddHomeTab`, `AddDiscordTab`, armadilhas |
| [`docs/SCRIPT_DEV_GUIDE.md`](docs/SCRIPT_DEV_GUIDE.md) | Tudo que aprendemos criando scripts de jogo: arquitetura do `games/blade_odyssey.lua`, estado `S`, controle headless, regras do projeto, conhecimento do jogo (farm, armas/skills, bounties, traits, races, relics, fishing, teleporte, NPCs), armadilhas e checklist de teste |
| [`docs/WORKFLOW.md`](docs/WORKFLOW.md) | Ciclo editar → sync → compile → reload → testar → commit |
| [`UIKit.md`](UIKit.md) | UIKit — kit de componentes de exibição (`Row`, `Tiles`, `ProgressCard`, `ValueList`, `Chips`, `Badge`, `Caption`, `Footer`, `ButtonRow`), tons, formatação, quando usar cada um, composição de painel e como adicionar componente (demo em `examples/UIKit_Demo.luau`) |

## Como carregar

Depois de subir no GitHub, use a URL raw:

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua"))()
```

Para testar local no Real (sem GitHub), com `Library.lua` salvo em `workspace/FrutuosoHUB/Library.lua`:

```lua
local Library = loadstring(readfile("FrutuosoHUB/Library.lua"), "=FrutuosoHUB")()
loadstring(readfile("FrutuosoHUB/Example.lua"), "=FrutuosoExample")()
```

## Uso básico

```lua
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744", -- wordmark Frutuoso (opcional; sem isso usa monograma "F")
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "Nome do Jogo",
    Size = UDim2.fromOffset(940, 560),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})

Window:SetVersion("Build: 0.1")
Window:SetFooterLeft("discord.gg/...")

-- Aba Home (perfil + status ao vivo + links)
Window:AddHomeTab({
    Username = game:GetService("Players").LocalPlayer.DisplayName,
    GameName = "Nome do Jogo",
    Creator = "Estúdio",
    Links = {
        { Title = "Community", Url = "discord.gg/...", Icon = "message-circle" },
    },
})

-- Aba normal
local Main = Window:AddTab("Main", "house")
local Left = Main:AddLeftGroupbox("Controles", "sliders-horizontal")
local Right = Main:AddRightGroupbox("Extras", "sparkles")

Left:AddToggle("MeuToggle", { Text = "Ligar algo", Default = false, Callback = function(v) end })
Left:AddSlider("MeuSlider", { Text = "Valor", Default = 50, Min = 0, Max = 100, Rounding = 0, Suffix = "%", Callback = function(v) end })
Left:AddDropdown("MeuDropdown", { Text = "Escolha", Values = { "A", "B", "C" }, Default = 1, Callback = function(v) end })
Left:AddInput("MeuInput", { Text = "Nome", Default = "", Placeholder = "Digite...", Finished = true })
Left:AddButton({ Text = "Executar", Func = function() end })
Left:AddDivider()
Left:AddLabel("Texto"):AddKeyPicker("MinhaKey", { Default = "E", Mode = "Toggle", Text = "Minha key" })
Left:AddLabel("Cor"):AddColorPicker("MinhaCor", { Default = Color3.fromRGB(125, 85, 255), Title = "Cor" })
```

Elementos disponíveis: `AddToggle`, `AddCheckbox`, `AddSlider`, `AddDropdown`, `AddInput`, `AddButton`, `AddLabel`, `AddDivider`, `AddColorPicker`, `AddKeyPicker`, `AddDependencyBox`, `AddDependencyGroupbox`, `AddViewport`, `AddImage`, `AddVideo`, `AddSettings`.

## Extras

```lua
-- Clima e escala
Library:SetWeather("Snow")          -- None / Snow / Sakura / Rain
Library:SetWeatherMode("Screen")    -- Screen | Window
Library:SetUserScale(100)           -- 50..200 (%)
Library:SetAdaptiveSize(true)
Library:GetAdaptiveScale()

-- Fundo, minimizar e aviso rápido
Library:SetBackgroundDim(true, 0.5)
Library:Minimize()
Library:Restore()
Library:AddHint("Feito!", 3)

-- Botão flutuante (círculo com a logo do Discord) e "ilha"
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)      -- mantido por compatibilidade (sem pílula)

-- Páginas extras
Window:AddHomeTab({ ... })
local Crafting = Window:AddCraftingPage({ Items = { ... } })
Window:AddDiscordTab({ Title = "Frutuoso", Invite = "discord.gg/...", Website = "..." })

-- Window/Tab extras
Window:SetFooterLeft("...") / SetFooterRight("...") / SetVersion("...") / SetBadge("...")
Window:SetUsername("...") / SetProfile({ ... })
Window:SetSidebarVisible(true) / SetTabLayout("Sidebar"|"Compact")
Main:SetSelected(true) / SetText("...") / SetCounts(3) / Refresh() / RefreshLive()
```

## Temas e configs (addons inclusos)

```lua
local UISettings = Window:AddTab("Settings", "settings")
local ThemeManager = Library.ThemeManager
local SaveManager = Library.SaveManager

ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("FrutuosoHUB")
SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
SaveManager:BuildConfigSection(UISettings)
ThemeManager:ApplyToTab(UISettings)
```

## Loader / sistema de keys (`Loader.lua` + `Dispatcher.lua`)

Fluxo completo: o player executa o Loader → cola a key → `Load script` (ou ENTER) → o Loader valida a key no worker do site (`CONFIG.KeyApiUrl`, se preenchido) e no `keys.json` (fallback/premium), baixa e executa o **`Dispatcher.lua`** (intermediário) e fecha.

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Loader.lua"))()
-- local: loadstring(readfile("FrutuosoHUB/Loader.lua"), "=FrutuosoLoader")()
```

**Intermediário (`Dispatcher.lua`):** lê `game.PlaceId` do jogo atual e decide:
- jogo na tabela `GAMES` → baixa e executa o `ScriptUrl` daquele jogo (ex.: `games/blade_odyssey.lua`);
- jogo fora da tabela → mostra a tela **"Unsupported game"** no tema Frutuoso (layout da referência): header com selo `Connected` (ponto verde) + X, card esquerdo com ícone/nome do jogo, pills `Unsupported game` (ponto/texto no tom de alerta) e `Roblox`, caixa de aviso, linha `Place ID` com botão `Copy`, linha `Script status: Unavailable` e botões `Request this game` (copia o convite do Discord) e `Close`; card direito `Frutuoso Community` com convite, texto, 3 passos numerados e botão `Join the Discord`; rodapé com "Supported games load automatically". Os cards são empilhados com `UIListLayout` vertical + `AutomaticSize.Y` (o card esquerdo encolhe até o conteúdo, 20 px de folga depois dos botões) e a janela adapta a altura ao conteúdo (880×~508), com o card direito igualado ao esquerdo e o botão do Discord alinhado à base;
- jogo suportado mas script fora do ar (404) → a mesma tela na variação **"Script unavailable" / "Script temporarily unavailable"**.

Para adicionar um jogo: suba o script em `games/<jogo>.lua` no repo e acrescente em `GAMES` no topo do `Dispatcher.lua`:
```lua
[136167497667219] = { Name = "Blade Odyssey", ScriptUrl = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/games/blade_odyssey.lua" },
```
O BLADE ODYSSEY já está mapeado para `games/blade_odyssey.lua` (basta subir o script nesse caminho — a ligação já funciona).

- Tudo lido do cliente/jogo na hora: nome do jogo (`MarketplaceService:GetProductInfo(PlaceId).Name`, fallbacks `games.roblox.com` → `game.Name`), ícone do `universeId` (API de universos → `rbxthumb://type=GameIcon`), Place ID, usuário/avatar, executor + versão (`identifyexecutor()` → `getexecutorversion()`/`getexecutorname()`). `BRAND.GameTitle`/`BRAND.GameIcon` são só fallback.
- Marca Frutuoso: logo no cabeçalho (`rbxassetid://98507253428744`, fallback em texto), logo quadrada do Discord igual à da Library (`rbxassetid://72895946939278`), textos `Frutuoso HUB` / `© 2026 Frutuoso`, copyright e `discord.gg/frutuoso` (placeholder — trocar no `BRAND.DiscordInvite` pelo convite real). Nenhum link do GitHub aparece na interface (rodapé, pills ou `Get a key`).
- A linha `online / members` do card do Discord vem ao vivo da API pública de convites do Discord (`discord.com/api/v10/invites/<código>?with_counts=true`); fica oculta se o convite não existir. O mesmo vale para `Window:AddDiscordTab` da Library quando `Online`/`Members` não são passados (pills só aparecem se a API responder).
- **Sem barra de abas** (Home/Settings removidas; a Home é a única tela e sobe para logo abaixo do header). A página de pagamento (**Purchase**) segue apenas no código, invisível, para reativar depois.
- Layout compacto: a Home é empilhada com `UIListLayout` + `AutomaticSize.Y`; a janela adapta a altura ao conteúdo (`60 + Home`, ~880×490) e termina logo abaixo dos cards com 16 px (igual às laterais). O card Access key tem as linhas `Key status` (`Not checked` cinza → `Valid` verde `COL.Success` / `Invalid` vermelho `COL.Error`, conforme a validação real) e `Script version` (`BRAND.Version`), no estilo das linhas do card Session (28 px de altura contra 30 px do Session para as duas colunas fecharem exatamente na mesma altura sem espaçadores). O card do Discord tem entre o cabeçalho e o botão o texto `Get updates, report bugs and request new games.` (13 px, `COL.Muted`, `TextWrapped`, 1 linha).
- Sem rodapé: a janela termina 16 px abaixo dos cards (mesmo padding das laterais); `BRAND.Version` aparece só na linha `Script version` do card Access key. O hint `ENTER Load script` saiu do card (o atalho continua: ENTER no campo da key e ENTER global chamam `startLoad`).
- **Intro de abertura** (ao executar o loader, antes de qualquer tela): card escuro central (320×184) com anel girando (`UIStroke` 2px + `UIGradient` com transparência nas pontas; `Rotation` em tween linear em loop), logo `F` (`BRAND.DiscordLogo`), barra 200×6 (`COL.Input` + `COL.Light`, tween Sine) e status em `COL.Muted`, mais um X que fecha tudo. Etapas: `Initializing...` (0–20%) → `Detecting executor...` (20–40%, roda `detectExecutor`) → `Identifying game...` (40–65%, roda `detectGame`: GetProductInfo + universeId) → `Loading session...` (65–85%, `loadSession`) → `Building interface...` (85–100%, `buildHome()` monta a Home invisível). Cada etapa roda em `pcall` (se falhar, avisa e segue); ~0,4 s mínimos por etapa e mínimo de 2 s no total. `runIntro(onFinished)` faz fade out, cancela os tweens e destrói a intro, e chama `revealHome()` (Home `Visible = true` + fade in 0,30 s). `cleanup()` cancela a intro (`introCancelled`) e destrói tudo — o X funciona também durante a intro. `Load script`/ENTER **não** mostram mais intro: só validam a key e carregam o script, com o próprio botão mostrando `Checking...`/`Loading...` e `Active = false` até terminar (volta a `Load script` se a key for inválida ou der erro).
- Cabeçalho com a logo do Frutuoso e botão **X** que abre um popup de confirmação (`Close loader?` / Cancel / Close) antes de fechar.
- Console: tecla **F2** (log da checagem de key e erros).
- `Get a key` copia `BRAND.KeyLink` (hoje `https://discord.gg/frutuoso` — TODO: link próprio de como conseguir a key); `Hide` mascara o campo; `Delete` limpa a key salva (`FrutuosoLoader/key.txt`).
- Validação da key (`CONFIG.KeyApiUrl` em `Loader.lua`):
  - se preenchido (`https://<worker>/api/key/validate`), o Loader chama
    `GET <KeyApiUrl>?key=FRUTU-...` e aceita quando `{ "valid": true }`
    (é o worker de keys em `FrutuosoSite/worker/`, que emite keys de 24 h);
  - se o worker não existir/estiver vazio, disser `valid: false` ou estiver fora do ar,
    o Loader cai no fallback `keys.json` (lista estática, ex.: `FRUTU-TEST-0001`,
    keys premium);
  - só mostra "Could not reach the key server" quando worker e `keys.json` falham
    por rede/servidor; key rejeitada pelos dois mostra "Invalid key".
- Keys válidas ficam em `keys.json` (fallback/lista estática):

```json
{ "keys": ["FRUTU-TEST-0001", { "key": "FRUTU-YYYY-YYYY", "expires": 1790000000 }] }
```

## Observações

- `Library:Unload()` destrói tudo (janela, clima, dim, botão flutuante) e limpa `getgenv().FrutuosoGetLibrary`.
- Tecla padrão para abrir/fechar: `RightControl` (configurável em `ToggleKeybind`).
- Glow: checkboxes marcados, preenchimento de sliders (>0) e barras de progresso (Crafting, carregamento, notificação). Botões não têm glow.
- Círculo flutuante: arraste com mouse/toque (limite de 6px entre clique e arraste) mantém o círculo dentro da tela e salva a posição em `Library.ToggleButtonPosition`.
- O arquivo é um só: biblioteca + extras + ThemeManager + SaveManager.

## BLADE ODYSSEY (`games/blade_odyssey.lua`)

Script do Frutuoso HUB para o BLADE ODYSSEY (PlaceId 136167497667219): abas Home, Farm,
Bounties, Progress (Traits/Races/Quests), Relics, Rush, Dungeon, Fishing, Teleport, Player e
Config. Controle headless: `ScreenGui FrutuosoBladeState > BindableFunction FrutuosoBladeControl`
(`Status · Catalog · Select · Start · Pause · Configure · Refresh · GoNpc · Unload`).

**Aba Relics — Auto Relic Farm**:

- `Relics` (multi): todas as 13 relíquias do `VoidRelicConfig` (Abyss, Ash, Dusk, Eclipse,
  Entropy, Gloom, Murk, Nihil, Oblivion, Rift, Shade, Singularity, Wraith).
- `Upgrade` (dropdown): `I`, `II` ou `III` — até qual tier melhorar antes de equipar (`I` = não
  melhora).
- `Bounties` (checkbox, padrão ligado): na espera da loja farma Bounties; desligado, fica
  farmando o `Farm Target` (ou só espera, se o alvo for `Bounties`).
- `Farm Target`: um mob/boss do catálogo com o nível ao lado (`Redmane · Lv. 2000`) — o
  dropdown não lista "Bounties". `Bounties` e `Farm Target` são excludentes: marcar `Bounties`
  limpa o `Farm Target`; escolher um `Farm Target` desmarca `Bounties`.
- Ciclo por relíquia selecionada (em rodízio, em loop): se já tem no inventário usa/equipa;
  senão compra no Void Dealer (slot da rotação atual, 8 min) → melhora até o tier escolhido →
  equipa (tira outra relíquia equipada; se não houver, desequipa o último acessório e guarda
  para devolver ao desligar) → farma o alvo escolhido até `VoidRelicProgress` completar
  (`VoidRelicReady`) → abre (`VoidDealerRequest "Open"`, registra os drops) → próxima relíquia
  selecionada. Sem cópia e sem oferta na loja (ou sem Traces): avisa no `Status`
  (`Waiting for <Relic> in shop` / `Not enough traces for <Relic>`) e farma Bounties até a
  rotação trazer a relíquia de novo; aí compra e o loop continua.
- Ao ligar, guarda o estado do farm (seleção/alvo/Auto Bounties) e o restaura ao desligar;
  ao desligar também devolve o acessório deslocado (espera o slot liberar antes de reequipar).
  Auto Fish / Boss Rush / Dungeon desligam o Relic Farm (e vice-versa).
- `Configure` aceita `{ relicFarm = { relics = {"Ash","Murk"}, target = "Redmane" | "Bounties",
  upgradeTier = 1|2|3 | "I"|"II"|"III", useBounties = true, enabled = true } }`;
  `Status.relicFarm` devolve fase, item ativo, progresso, mensagem, `opened`, `bought`,
  `selected`, `displaced`, `upgradeTier`, `useBounties` etc.
- Comandos da loja (Void Dealer): comprar/melhorar exigem estar a ~9 studs do NPC (o script
  pausa o farm e viaja até Neon Oasis); `Open` funciona de qualquer lugar. Equipar/desequipar
  usa `Remotes.Accessories.RequestEquipAccessory/RequestUnequipAccessory`.

**Aba Rush — Boss Rush** (ilha `Rush Altar`, `BossRushRequest`):

- `Auto Boss Rush` (toggle): viaja para a ilha do Rush Altar (portal `Rush Altar`), fica perto
  do Boss Rush Keeper, fabrica a `Rush Key` (`CraftKey`, 25.000 Gold + 4 Rush Shard) se o
  `Craft Key` estiver ligado, inicia a run (`Start`, dificuldade do dropdown
  `Easy/Medium/Hard/Extreme`) e luta as 15 waves; ao terminar, o loop recomeça. As waves são
  detectadas pelos mobs com atributo `BossRush` no `workspace.Mobs` (`BossRushWave`, `OwnerId`),
  e o farm normal (M1/Hold/skills) é reaproveitado com o alvo trocado dinamicamente. Durante a
  run o script não viaja nem faz hop e mantém o personagem dentro da arena (clamp no heartbeat)
  para não tomar a penalidade de "fora da arena".
- `Craft Key` (checkbox), `Difficulty` (dropdown), tiles `Wave/Keys/Coins/Clears` e linhas
  `Best`, `Status`, `Last` (resultado da última run vindo do evento `Ended` do remote
  `BossRush`: `cleared 15/15`, `died 9/15`, `left 4/15`...).
- `Rush Upgrades`: `Upgrades` (multi: Damage, Health, Gold Gain, XP Gain) + checkbox
  `Auto Upgrade` — ligado, compra o selecionado de menor nível sempre que há Rush Coins
  (a cada ~0,35 s), sem precisar da run ativa; níveis nos chips e mensagem em `Status`.
- `Rush Merchant`: `Auto Buy` + `Items` (multi: Experience Candy 8, Essence of Rebirth 25,
  Divine Beauty 900, Stellar Grace 1000 — tudo em Rush Coin) compra quando dá; chips com o que
  está selecionado e `Status` (ex.: `waiting: Essence of Rebirth needs Rush Coin 10/25`).
- Área: o script só fica dentro da ilha do Rush Altar (`RX.islandGuard`, clamp no heartbeat) e,
  durante a run, preso à arena (`RX.arenaCenter("rush")`, raio 60 studs) — bosses como o
  Colossal Titan arremessam o player para longe e sair da arena encerra a run (perde-se a run).
  Ao ligar, o farm/Bounties do usuário é suspenso (`RX.farmSuspend`) e restaurado ao desligar
  (`RX.farmRestore`).
- Ao desligar o `Auto Boss Rush` com run ativa o script sai da run
  (`BossRush:FireServer("Quit")`).

**Aba Dungeon — Dungeon Tower** (mesma ilha do Rush Altar, `DungeonRequest`):

- `Auto Dungeon` (toggle): fica perto do `Dungeon Tower` (`Interactables.Dungeon Tower`;
  `Info.Nearby` é obrigatório para `Start`), fabrica a `Dungeon Key` (`CraftKey`, 30.000 Gold +
  3 Boss Essence) se o `Craft Key` estiver ligado, inicia (`Start`) e luta as waves infinitas
  (mobs com atributo `Dungeon` no `workspace.Mobs`, `DungeonWave`, `OwnerId`; usam o mesmo drive
  de arena do Boss Rush). Quando morre/termina → volta, refaz a key e recomeça (loop). A torre
  não tem upgrades (só o Boss Rush tem).
- Labels: tiles `Wave/Keys/Runs/Best` e linhas `Status`, `Last`.
- Mesma guarda de área do Boss Rush (ilha do Rush Altar + arena do Dungeon no heartbeat) e o
  mesmo suspender/restaurar do farm do usuário.
- `Dungeon Merchant`: `Auto Buy` + `Items` (multi: High IQ Glasses, Dwarf Helmet, Elvish Scarf,
  Elvish Plushie, Elvish Earrings, Elven Mage, Hero's Cape, Heroic Warrior — custam Gold +
  Dungeon Shard, Undead Dust, Grimoire Page, Mimic Fang, Demon Horn, Boss Essence); compra
  quando há todos os materiais e mostra o que falta no `Status`.
- `Configure` aceita `{ rush = { enabled, difficulty, craftKey, autoUpgrade = true,
  upgrades = {...}, merchantAuto, merchantItems = {...} }, dungeon = { enabled, craftKey,
  merchantAuto, merchantItems = {...} }, skillsAuto = true }` (o antigo `upMode` continua
  aceito: `"Off"` desliga o Auto Upgrade); `Status.rush` / `Status.dungeon` / `Status.arena`
  expõem o estado (fase, wave, active, keys, upgrades, mensagens etc.).
- `BossRush:FireServer("Quit")` / `Dungeon:FireServer("Quit")` saem da run (o `Leave` do
  `BossRushRequest` não encerra a run de Boss Rush); o remote `BossRush` envia
  `Started/Wave/WaveCleared/Break/Outside/Inside/Ended` (o `Ended` traz `Cleared`, `Reason`,
  `WavesCleared`, `Message`).

**Auto Skills (nativo do jogo)**: o toggle `Auto Skills` (aba Farm → Weapons & Skills) usa o
auto ataque de skills do próprio jogo — `PlayerGui.Main.Skills.Inner.Grid.<Skill>.AutoToggle`
(`firesignal(btn.Activated)`), ignorando o frame `AutoAttack` (o M1 é do `Auto Attack (M1)`).
Um watchdog (`RX.nativeSkillsTick`, a cada 0,4 s) religa todos os `AutoToggle` que o jogo
desligar — o jogo limpa o estado no `Humanoid.Died` e os frames só voltam após o respawn,
quando o watchdog os liga de novo. `Status.weaponCasts` = quantidade de skills ligadas.

**UI (UIKit)**: as abas usam os componentes de `UIKit.luau` — `UI.Row`, `UI.Tiles`,
`UI.Chips`, `UI.ProgressCard`, `UI.Badge`, `UI.CopyRow` (ex.: Relics com `UI.ProgressCard` do
progresso + linhas `Active/Opened/Status`; Rush/Dungeon com tiles + linhas; Fishing com card +
linhas; Weapon, Teleport e Config com linhas).

## Subir para o Git

```bash
git init
git add Library.lua Example.lua README.md LICENSE
git commit -m "Frutuoso HUB 1.0.0"
git branch -M main
git remote add origin https://github.com/NickolasFrutuoso/FrutuosoHUB.git
git push -u origin main
```

A URL de carregamento e o `Example.lua` já estão apontando para `NickolasFrutuoso/FrutuosoHUB`.
