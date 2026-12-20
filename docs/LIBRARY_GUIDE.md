# Frutuoso HUB — Guia completo da Library

Referência de uso da `Library.lua` (arquivo único, ~772 KB) que é a base visual de
todos os scripts do Frutuoso HUB (Loader, Dispatcher, `games/*.lua` e `Example.lua`).

> Arquivo irmão: [`SCRIPT_DEV_GUIDE.md`](SCRIPT_DEV_GUIDE.md) — o que aprendemos
> criando scripts de jogo (padrões, armadilhas, APIs do Blade Odyssey).

---

## 1. Como carregar

Dentro do jogo (via Dispatcher / Loader), a Library já está carregada. Nos scripts de
jogo **nunca** recarregue a Library: pegue a instância global:

```lua
local Library = getgenv().FrutuosoGetLibrary()
```

> Nunca use `getgenv().Library` — esse nome pertence ao hub Obsidian/Alexandria e é
> zerado no Unload dele.

Direto (teste ou script standalone):

```lua
local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua"))()
-- ou local, no workspace do Real:
local Library = loadstring(readfile("FrutuosoHUB/Library.lua"), "=FrutuosoHUB")()
```

## 2. Esqueleto mínimo de um script

```lua
local Library = getgenv().FrutuosoGetLibrary()

local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",     -- wordmark Frutuoso (sem isso usa o monograma "F")
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "Blade Odyssey",                  -- texto do rodapé (esquerda: logo; direita: versão)
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl, -- tecla que abre/fecha a janela
})
Window:SetVersion("Blade Odyssey 1.0")

Window:AddHomeTab({
    Username = game.Players.LocalPlayer.DisplayName,
    GameName = "Blade Odyssey",
    Creator = "TaleSun Studios",
    Links = {
        { Title = "Community", Url = "discord.gg/ePd7VcXYX", Icon = "message-circle" },
    },
})

-- Aba oculta (aberta pelo botão Discord da sidebar/rodapé)
Window:AddDiscordTab({
    Title = "Frutuoso",
    Invite = "discord.gg/ePd7VcXYX",
    Website = "github.com/NickolasFrutuoso/FrutuosoHUB",
    Description = "Updates, support and new releases all land in the server first.",
})

local Tab = Window:AddTab("Main", "crosshair")
local Left = Tab:AddLeftGroupbox("Options", "settings")
local Right = Tab:AddRightGroupbox("Status", "activity")

Left:AddToggle("MyToggle", {
    Text = "Enable something",
    Default = false,
    Callback = function(value) print("toggle", value) end,
})

-- estado inicial da Library
if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind   -- se existir um KeyPicker "MenuKeybind"
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)
```

## 3. `Library:CreateWindow(Info)`

Campos aceitos (template `Templates.Window` — todos opcionais, valores padrão entre parênteses):

| Campo | Descrição |
|---|---|
| `Logo`, `LogoSize` | Wordmark no topo da sidebar (asset id ou URL) e tamanho |
| `Title` (`"No Title"`), `Footer` (`"No Footer"`) | Textos do cabeçalho / rodapé |
| `Position`, `Size` (940×560), `Center` (true), `Resizable` (true) | Geometria |
| `AutoShow` (true), `AlwaysOnTop` (false), `ToggleKeybind` (RightControl) | Janela |
| `CornerRadius` (6), `BackgroundImage` (`""`) | Visual |
| `NotifySide` (`"Right"`) | Lado das notificações |
| `Animations` (tabela de bools: ToggleWindow, TabSwitch, Groupbox, Dropdown, KeyPicker, ColorPicker), `TabTransitionTime`, `TabSwipeOffset`, `TabSwipeFrom` | Animações |
| `Snapping`, `SnapDistance`, `SnapMargin`, `SnapAvoidCoreGui` | Ímã de encaixe nas bordas |
| `SearchbarSize`, `GlobalSearch`, `ShowMobileButtons`, `MobileButtonsSide` | Busca e mobile |
| `EnableCompacting`, `SidebarCompacted`/`Compact`, `MinSidebarWidth`/`SidebarMinWidth`, `SidebarCompactWidth`, `EnableSidebarResize` | Sidebar compacta/redimensionável |
| `TabButtonsStyle` | `{ Gap, Padding, CornerRadius, Indicator, IndicatorWidth, IndicatorHeight }` |
| `Font` (GothamSSm SemiBold), `ShowCustomCursor` (false), `UnlockMouseWhileOpen` (true) | Tipografia/cursor |

### Métodos do Window

```lua
Window:SetVersion("1.0")         Window:SetBadge("NEW")        Window:SetFooter("Game")
Window:SetFooterLeft("texto")    Window:SetFooterRight("texto")
Window:ChangeTitle("Novo título")
Window:SetAlwaysOnTop(true)      Window:SetCornerRadius(8)     Window:SetSnapping(true)
Window:SetAnimations({ TabSwitch = false }, 0.19)
Window:SetCompact(true)          Window:IsSidebarCompacted()   Window:SetSidebarWidth(170)
Window:SetSidebarVisible(false)  Window:IsSidebarVisible()     Window:SetTabLayout("Vertical")
Window:SetBackgroundImage(url)   Window:SetUsername("Nome")    Window:SetProfile({ ... })
Window:Minimize()                Window:Restore()              Window:Toggle()
Window:SetToggleButtonVisible(true)  Window:SetIslandEnabled(true)   -- botão flutuante / ilha
Window:SetQuickConfig(true)      Window:AddCategory("Nome")    Window:ShowTabInfo(Nome, Desc)
Window.MainFrame                  -- Frame principal (AbsolutePosition/AbsoluteSize p/ debug)
```

## 4. Tabs, groupboxes e tabboxes

```lua
local Tab = Window:AddTab("Farm", "crosshair")       -- (nome, ícone lucide)
local Box = Tab:AddLeftGroupbox("Mobs", "swords")    -- lado esquerdo
local Box2 = Tab:AddRightGroupbox("Bosses", "crown") -- lado direito
-- Assinatura completa: (Name, IconName, Visible, Collapsed, DisableCollapsing)

local TB = Tab:AddLeftTabbox("Sub-abas")             -- também AddRightTabbox
local Sub = TB:AddTab("Geral", "list")
local SubBox = Sub:AddLeftGroupbox("Opções", "settings")

Tab:SetVisible(false)  Tab:Show()  Tab:Hide()  Tab:SetOrder(2)  Tab:SetTooltip("...")
local Sub2 = Tab:AddSubTab("Sub", "icon", 1)         -- sub-aba na mesma coluna
```

Os ícones são nomes do **lucide** (ex.: `crosshair`, `swords`, `crown`, `scroll`,
`bar-chart-3`, `skull`, `fish`, `map-pin`, `activity`, `monitor`, `settings`, `house`,
`paintbrush`, `message-circle`).

### Home tab — `Window:AddHomeTab(Options)`

Campos: `Name` ("Home"), `Icon` ("house"), `Username`, `Masked` (true mascara o nome),
`GameName`, `Creator` (nome ou `{ Name = ... }`), `Links = { { Title, Url, Icon }, ... }`.
A Home mostra o cartão de boas-vindas (avatar/nome/jogo) e o cartão LINKS com botão de
copiar link; `GameName`, ícone do jogo e Place ID vêm de `GetProductInfo`/`game.PlaceId`.

### Discord tab — `Window:AddDiscordTab(Info)`

`Info = { Invite, Website, Title, Icon, Description }` (também aceita string = Invite).
Cria uma aba "Discord" **oculta** na barra (`Tab.Button.Visible = false`) e faz o botão
**Discord** do rodapé da sidebar abrir essa aba. Sem `AddDiscordTab`, o botão Discord
só copia `W.DiscordInvite` (ou não faz nada) — foi exatamente o bug corrigido no
`games/blade_odyssey.lua`.

## 5. Elementos de UI

Todos os elementos aceitam `(Idx, Info)` (a chave `Idx` é opcional e registra o objeto
em `Library.Options[Idx]` quando o tipo suporta). Callbacks são embrulhados em
`Library:SafeCallback` (erro dentro do callback não derruba a UI).

### Toggle (switch/checkbox)

```lua
local t = Box:AddToggle("AutoM1", {
    Text = "Auto Attack (M1)",
    Default = true,
    Risky = false, Disabled = false, Visible = true,
    Callback = function(value) S.autoM1 = value == true end,
    Changed = function(value) end,        -- sem o filtro de "mesmo valor"
})
t:SetValue(false)   -- DISPARA o Callback (cuidado com loop em espelhos de estado)
t:SetText("...")    t:SetVisible(false)   t:SetDisabled(true)
```
Aparência: quadrado claro = ligado, escuro = desligado (com glow ao marcar).
**Não** fica em `Library.Options` neste build (guardar a referência do retorno).

### Dropdown

```lua
local dd = Box:AddDropdown("BountyFarm", {
    Text = "Bounties to farm",
    Values = { "Bandit", "Pirate", "Titan" },
    Default = 1,               -- índice ou valor; com Multi=true seleciona SÓ esse item
    Multi = true,              -- Value vira dict { [valor] = true }
    Searchable = true,         -- campo de busca na lista
    DragSelect = false,        -- arrastar para marcar vários (multi)
    MaxVisibleDropdownItems = 8,
    DisabledValues = { },      -- itens fixos desabilitados
    ValueImages = { },         -- ícones por valor
    Callback = function(value)
        -- Multi: value = { ["Bandit"] = true, ... }; simples: string
    end,
})
dd:SetValues({ "A", "B", "C" })     -- troca a lista (remove seleção inválida e chama Changed se mudar)
dd:AddValues({ "D" })               dd:SetValue("B")        -- DISPARA Callback
dd:SetValue({ ["A"] = true, ["C"] = true })                   -- multi
dd:GetActiveValues(count)           dd:SetText("...")  dd:SetVisible(false)
```
Cuidados reais:
- `:SetValue()` e `:SetValues()` chamam o `Callback` quando o valor muda. Para espelhar
  estado do script na UI sem re-disparar efeito, use uma flag `silent` guardada no seu
  estado (`if S.x.silent then return end`) antes de chamar `SetValue`.
- `Default = 1` com `Multi = true` marca **apenas** o primeiro valor; para "todos
  marcados" chame `SetValue` com um dict completo logo após criar.
- O texto do valor selecionado é truncado (~25 chars) no botão; listas longas aparecem
  como "A, B, C...".

### Slider

```lua
local sl = Box:AddSlider("Distance", {
    Text = "Distance", Default = 6, Min = 2, Max = 30, Rounding = 0,
    Prefix = "", Suffix = "", AllowRightClickInput = true,
    FormatDisplayValue = function(slider, value) return value .. " studs" end,
    Callback = function(value) S.distance = value end,
})
sl:SetValue(8)  sl:SetMin(0)  sl:SetMax(50)  sl:SetPrefix("")  sl:SetSuffix("%")  sl:SetText("...")
```

### Button

```lua
Box:AddButton({
    Text = "Refresh", Icon = "refresh-cw",
    Func = function() ... end,
    DoubleClick = false,        -- true = confirma com duplo clique
    Risky = true,               -- botão vermelho (ações destrutivas)
    Tooltip = "...", DisabledTooltip = "...", Disabled = false, Visible = true,
})
-- também na forma antiga: Box:AddButton("Texto", function() end)
local b = Box:AddButton("...")
b:SetText("...")  b:SetIcon("...")  b:SetDisabled(true)  b:SetVisible(false)
```

### Label

```lua
local lbl = Box:AddLabel("Status: —")             -- ou AddLabel({ Text=, DoesWrap=true, Size=14 })
lbl:SetText("Status: fishing")
lbl:SetVisible(false)                              -- esconde e re-ajusta a altura da groupbox
-- Addons:
Box:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", { ... })
Box:AddLabel("Accent"):AddColorPicker("AccentPicker", { ... })
```
`DoesWrap = true` quebra o texto em várias linhas e cresce a altura da groupbox.

> **Regra do projeto:** uma informação por linha (listas → uma label por item; ver
> `ui.relicStockLines`/`ui.bountyOfferLines`), textos curtos (só o necessário) e tudo
> em inglês.

### Input (caixa de texto)

```lua
Box:AddInput("WebhookUrl", {
    Text = "URL", Default = "", Placeholder = "https://...", Numeric = false,
    Finished = false, ClearTextOnFocus = true, ClearTextOnBlur = false,
    AllowEmpty = true, EmptyReset = "---", VerifyValue = function(v) return true end,
    Callback = function(text) ... end,
})
```
Métodos: `SetValue`, `SetText`, `SetDisabled`, `SetVisible`.

### KeyPicker (addon de Label/Button/Toggle)

```lua
Box:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", {
    Default = "RightControl",
    NoUI = true,                    -- não mostra o widget separado (só registra a tecla)
    Text = "Toggle UI",
    Mode = "Toggle",                -- "Always" | "Toggle" | "Hold"
    SyncToggleState = false,
    Callback = function(state) end,
})
-- Library.Options.MenuKeybind.Value -> Enum.KeyCode; Library.ToggleKeybind = Library.Options.MenuKeybind
```

### ColorPicker (addon) e cores do tema

```lua
Box:AddLabel("Accent"):AddColorPicker("AccentPicker", {
    Default = Library.Scheme.AccentColor,
    Title = "Accent",
    Callback = function(color)
        Library.Scheme.AccentColor = color
        Library:UpdateColorsUsingRegistry()
    end,
})
```
Chaves de `Library.Scheme`: `AccentColor`, `BackgroundColor`, `MainColor`,
`OutlineColor`, `FontColor`, `RedColor/WhiteColor/DarkColor` (aliases), `Font`,
`TabActiveColor`, `ControlColor`, `MutedColor`, `TooltipColor`, etc.
`Library:GetSchemeColor("AccentColor")` devolve a cor atual;
`Library:UpdateColorsUsingRegistry()` reaplica as cores em toda a UI.

### Outros elementos disponíveis

- `Box:AddDivider({ Text = "Título" })` / `AddDivider("Título")` — separador com título.
- `Box:AddDependencyBox()` + `:SetupDependencies({ { Toggle, true }, { Dropdown, "x" } })`
  — bloco que só aparece quando as dependências batem.
- `Box:AddViewport(...)` — viewport 3D (WorldModel/clone de modelo).
- `Box:AddImage(...)`, `Box:AddVideo(...)`, `Box:AddUIPassthrough(...)` — mídia/overlay.
- `Window:AddDialog(idx, { Title, Description, FooterButtons = { ... } })` — diálogo modal.
- `Window:AddCraftingPage(Options)` — página de crafting (extra Frutuoso; ver `Example.lua`).
- `Window:AddKeyTab(...)`, `Window:AddCustomTab(...)` — abas especiais.

## 6. API da Library (funções globais)

```lua
Library:Notify({ Title = "Feito", Description = "Venda concluída", Time = 4 })
Library:Notify("Texto simples", 5)                         -- forma curta
Library:AddHint("Texto no topo")                           -- aviso rápido
Library:Unload()                                           -- fecha tudo, limpa UI, roda OnUnload
Library:OnUnload(function() ... end)                       -- registra limpeza extra
```

Interface / escala:

```lua
Library:SetAdaptiveSize(true)      Library:SetUserScale(110)      Library:GetAdaptiveScale()
Library:RefreshScale()             Library.DPIScale
Library:SetToggleButtonVisible(true)  Library:SetIslandEnabled(true)
Library:SetWeather("None")         Library:GetWeatherTypes()      Library:SetWeatherMode("Screen")
Library:SetBackgroundDim(true, 0.5)  Library.BackgroundDim, Library.BackgroundDimAmount
Library:Minimize()                 Library:Restore()              Library:Toggle()
Library:SetFont(...)               Library:SetBackgroundImage(url)Library:SetNotifySide("Right")
Library:SetDPIScale(1)             Library.ToggleKeybind = key
```

Utilidades: `GetFPS()`, `GetPing()`, `GetSessionTime()`, `FormatSessionTime(sec)`,
`GetKeyString(keyCode)`, `GetTextBounds(...)`, `GetIcon(name)`, `GetCustomIcon(name)`,
`MakeDraggable(...)`, `MakeResizable(...)`, `AddTooltip(...)`, `Cursor:ChangeIcon(...)`,
spoil: `AddSpoilerLabel(text, parent)` / `SetSpoiler(label, hidden)`.

`Library.Tabs` (`Library.Tabs.Farm:SetSelected(true)`, `Library.Tabs.Home`),
`Library.Options`, `Library.Scheme`, `Library.Window`, `Library.Unloaded`.

## 7. Config completa da aba Settings/Config (copiar do `Example.lua`)

Para a aba Config do jogo ter tudo da Library (Interface, Theming, Temas, Configs/autoload),
copie o bloco da aba Settings do `Example.lua`:

```lua
local Settings = Window:AddTab("Config", "settings")
local MenuBox = Settings:AddLeftGroupbox("Menu", "monitor")
MenuBox:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", {
    Default = "RightControl", NoUI = true, Text = "Toggle UI", Mode = "Toggle",
})
MenuBox:AddToggle("AlwaysOnTop", { Text = "Always on top", Default = false,
    Callback = function(v) Window:SetAlwaysOnTop(v == true) end })
MenuBox:AddButton({ Text = "Unload", Risky = true, Func = function() Library:Unload() end })

local InterfaceBox = Settings:AddLeftGroupbox("Interface", "monitor")
InterfaceBox:AddSlider("UIScale", {
    Text = "UI Scale", Default = 100, Min = 50, Max = 150, Rounding = 0, Suffix = "%",
    FormatDisplayValue = function(_, value)
        return string.format("%d%% (screen: %d%%)", value, math.floor(Library:GetAdaptiveScale() * 100 + 0.5))
    end,
    Callback = function(value) Library:SetUserScale(value) end,
})
InterfaceBox:AddToggle("AdaptiveSize", { Text = "Adaptive Size", Default = true,
    Callback = function(v) Library:SetAdaptiveSize(v == true) end })
InterfaceBox:AddToggle("ToggleButton", { Text = "Toggle Button", Default = true,
    Callback = function(v) Library:SetToggleButtonVisible(v == true) end })
InterfaceBox:AddToggle("DisplayIsland", { Text = "Display Island", Default = true,
    Callback = function(v) Library:SetIslandEnabled(v == true) end })
InterfaceBox:AddDropdown("WeatherSelect", { Text = "Weather", Values = Library:GetWeatherTypes(),
    Default = 1, Callback = function(v) Library:SetWeather(v) end })
InterfaceBox:AddDropdown("WeatherModeSelect", { Text = "Weather Mode", Values = Library:GetWeatherModes(),
    Default = 1, Callback = function(v) Library:SetWeatherMode(v) end })
InterfaceBox:AddToggle("BackgroundDim", { Text = "Background Dim", Default = false,
    Callback = function(v) Library:SetBackgroundDim(v == true, Library.BackgroundDimAmount) end })
InterfaceBox:AddSlider("DimAmount", { Text = "Dim Amount", Default = 50, Min = 0, Max = 100,
    Suffix = "%", Callback = function(v) Library:SetBackgroundDim(Library.BackgroundDim, v / 100) end })

-- Theming: 5 ColorPickers ligados ao ThemeManager (Accent, Backgrounds, Main Backgrounds, Outline, Text Color)
-- (bloco BindThemeColor do Example.lua; sincroniza Library.Scheme[X] com Options[X]:SetValueRGB)

-- Temas + Configs (addons inclusos no mesmo arquivo)
local ThemeManager, SaveManager = Library.ThemeManager, Library.SaveManager
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("FrutuosoHUB")
SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
SaveManager:BuildConfigSection(Settings)   -- "Configuration": Create/Load/Overwrite/Delete, autoload, JSON
ThemeManager:ApplyToTab(Settings)         -- "Themes": Theme list, Load/Delete, Import/Export, JSON
```

### ThemeManager

- Pastas: `ThemeManager:SetFolder("FrutuosoHUB")` → temas em `FrutuosoHUB/themes/<nome>.json`.
- `ThemeManager:ApplyToTab(Tab)` monta a groupbox de temas (lista, load, delete,
  import/export JSON).
- Built-in: `"Default"` (+ variantes). `SaveTheme(name)`, `ApplyTheme(name)`,
  `SaveDefault(name)`, `GetDefaultTheme()`.
- Cada `ColorPicker` do tema é `Library.Options[SchemeKey]` (ex.: `Options.AccentColor`).

### SaveManager

- Pastas: `SaveManager:SetFolder("FrutuosoHUB/<PlaceId>")` (configs por jogo).
- `SaveManager:BuildConfigSection(Tab)` → groupbox "Configuration": Create config,
  Load/Overwrite/Delete, config list, **Set as autoload / Reset autoload** (carrega
  sozinho no próximo início), Config JSON + Import/Export.
- `IgnoreThemeSettings()`, `SetIgnoreIndexes({ "MenuKeybind" })` (não salva a tecla).
- Salva os valores dos elementos da Library (toggles, dropdowns, sliders, inputs,
  keypickers, colorpickers) por `Idx` — por isso dê `Idx` estável a tudo que deve
  persistir, e não reutilize o mesmo Idx em lugares diferentes.
- Cuidado: ao carregar um config, os `SetValue` disparam os `Callback`s dos elementos.

## 8. Padrões visuais do Frutuoso

- Tema padrão: fundo `#121214`-like escuro, accent claro `#e5e5e8`, fonte GothamSSm.
- Janela do Blade Odyssey: `960×570`, logo Frutuoso `rbxassetid://98507253428744`,
  Discord `rbxassetid://72895946939278`, botão flutuante/ilha ligados.
- Loader/Dispatcher: janela `880` de largura, altura automática, paleta própria
  (`#161616`, `#131313`, `#1B1B1B`, `#0F0F0F`, `#1C1C1C`, `#242424`, erro `#E06C6C`).
- Textos: **inglês**, curtos (só o necessário), uma informação por linha.
- Nada de links do GitHub na UI do Loader/Dispatcher.

## 9. Armadilhas conhecidas (resumo)

| Sintoma | Causa / solução |
|---|---|
| `SetValue` dispara efeito colateral em loop | Todo `SetValue`/`SetValues` chama o `Callback`; guarde com flag `silent` no seu estado antes de espelhar |
| Dropdown multi com `Default = 1` só marca 1 | chame `SetValue({ all = true })` depois de criar (o callback é chamado) |
| Botão Discord da sidebar não faz nada | falta `Window:AddDiscordTab{...}` |
| Aba Config só com "Menu" | falta o bloco Settings do `Example.lua` (Interface/Theming/ThemeManager/SaveManager) |
| Toggle aparece "desligado" em screenshot | o switch do Frutuoso é quadrado claro (ON) / escuro (OFF); confira `BackgroundColor3` ou o estado real, não só a imagem |
| Label longa cortada / lista toda numa linha | use várias labels (um item por linha) e `SetVisible(false)` nas vazias |
| `Library.Options.X` nil para toggle/button | só sliders, dropdowns, keypickers, colorpickers e inputs entram em `Options`; guarde o retorno de `AddToggle`/`AddButton` |
| Erro no meio de um `pcall` do jogo | copies `table.unpack` etc. — chame `:InvokeServer` dentro de `pcall` e trate retorno `false, "Codigo"` |
