# Frutuoso HUB — UIKit

Kit de componentes de **exibição** (somente leitura) para as groupboxes da Library.
Não reimplementa controles nativos (Toggle, Dropdown, Slider, Button, KeyPicker) — esses continuam vindo da Library.

- Arquivo: `UIKit.luau` (versão `UIKit.Version = "1.1"`)
- Cores: tudo vem de `Library.Scheme` via `Library.Registry`; as únicas cores fixas são os tons semânticos em `kit.Colors`
- Fontes: mesma família da Library (GothamSSm), pesos Medium/Bold
- Responsivo: largura sempre relativa (`UDim2.new(1, ...)`), textos com `TextTruncate = AtEnd`, chips medidos por `Library:GetTextBounds` e limitados à largura disponível (quebram linha, nunca vazam)
- Setters idempotentes: guardam o último valor e não tocam na Instance quando nada mudou (pode chamar 2x por segundo sem custo)
- Auditor embutido: `UIKit.Audit(root)` e `kit:Audit()` — ver seção própria

---

## Como carregar e criar o kit

```lua
local src = game:HttpGet("https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/UIKit.luau")
local UIKit = loadstring(src, "=FrutuosoUIKit")()
local UI = UIKit.new(Library)   -- Library = a instância do Frutuoso HUB
```

Versão com fallback local (padrão usado pelos scripts de jogo):

```lua
local function loadUIKit()
    local source
    local okGet, fetched = pcall(function() return game:HttpGet(UIKIT_URL) end)
    if okGet and type(fetched) == "string" and #fetched > 1000 and not fetched:find("^404") then
        source = fetched
    elseif typeof(readfile) == "function" then
        local okRead, localSource = pcall(function() return readfile("FrutuosoHUB/UIKit.luau") end)
        if okRead and type(localSource) == "string" and #localSource > 1000 then source = localSource end
    end
    assert(source, "FrutuosoUIKit: could not load UIKit.luau")
    local fn, err = loadstring(source, "=FrutuosoUIKit")
    assert(fn, "FrutuosoUIKit: " .. tostring(err))
    local UIKit = fn()
    assert(type(UIKit) == "table" and type(UIKit.new) == "function", "FrutuosoUIKit: invalid module")
    return UIKit
end

local UI = loadUIKit().new(Library)
local Fmt = UI.Fmt
```

O `kit` (retorno de `UIKit.new(Library)`) registra todos os componentes criados.
`UI:Destroy()` destrói tudo e desconecta conexões; o kit também se registra em `Library:OnUnload`, então `Library:Unload()` limpa os componentes automaticamente. Se o seu script tiver um unload próprio, chame `UI:Destroy()` nele.

### Tons aceitos

`"Neutral"` (= `FontColor`) · `"Muted"` (= `MutedColor`) · `"Gold"` · `"Success"` · `"Warning"` · `"Danger"` · ou um `Color3` direto.

`kit.Colors`: `Gold`, `Success`, `Warning`, `Danger`, `Neutral`, `Muted`.

### Formatação (`UI.Fmt` / `UIKit.Fmt`)

| Função | Exemplo | Resultado |
|---|---|---|
| `Fmt.Num(n)` | `Fmt.Num(1234)` / `Fmt.Num(11600000)` | `"1.2K"` / `"11.60M"` |
| `Fmt.Time(segundos)` | `Fmt.Time(292)` | `"4m 52s"` |
| `Fmt.Pair(cur, max)` | `Fmt.Pair(36, 40)` | `"36/40"` |
| `Fmt.Percent(fracao)` | `Fmt.Percent(0.36)` | `"36%"` |

---

## Regra de ouro: Controles x Status

Cada aba tem **duas colunas**: controles à esquerda, status à direita.

- **Groupbox de CONTROLES** -> `UI:ControlBox(tab, side, title, icon)`: só componentes nativos da Library (`AddToggle`, `AddDropdown`, `AddSlider`, `AddButton`, `AddKeyPicker`) e `ButtonRow`. Nenhum `Row`, `Tiles`, `ProgressCard`, `ValueList`, `Chips`, `Badge`, `Caption` ou `Footer`.
- **Groupbox de STATUS** -> `UI:StatusBox(tab, side, title, icon)`: só componentes do kit (somente leitura). Nenhum `Toggle`, `Dropdown`, `Slider` ou botão.
  - Exceção pedida pelo layout: `Status Void` (aba Relics) leva um `ButtonRow` com **Refresh** como último elemento, abaixo do stock.
- Textos soltos de estado ("Status: ...") vão para o Status como `Row` ou `Badge`; dados do jogo (níveis de upgrade, estoque do merchant, pity) são chips/valores de Status; a seleção do jogador fica no dropdown (Controle).
- Ordem dentro do Status: (1) números-chave em `Tiles`, (2) `ProgressCard`, (3) `Row`s, (4) `ValueList` ou `Chips`, (5) `Footer`. Sem repetir o mesmo dado em dois componentes.
- Aba com várias funções independentes: um `Status` com seções separadas por `Caption`; se passar de ~10 elementos, divida em dois groupboxes de Status com título próprio (ex.: `"Status · Boss Rush"`, `"Status · Loja"`).
- Aba sem informação: **não crie Status vazio**.
- `UI:StatusBox(tab, side, title, icon)` e `UI:ControlBox(tab, side, title, icon)`:
  - `tab` = Tab devolvida por `Window:AddTab`;
  - `side` = `"Left"` (controles) ou `"Right"` (status); padrão: ControlBox = Left, StatusBox = Right;
  - `title` padrão: `"Controls"` / `"Status"`; `icon` padrão: `"sliders-horizontal"` / `"activity"` (use ícone da aba quando fizer sentido);
  - o `Container` recebe o atributo `_uiRole = "Controls" | "Status"` (usado por scripts de varredura/teste).

### Exemplo de aba (Bounties)

```lua
local BountyTab = Window:AddTab("Bounties", "scroll")

-- CONTROLES (esquerda): só nativos + ButtonRow
local BountyBox = UI:ControlBox(BountyTab, "Left", "Bounties", "scroll")
ui.bountyToggle = BountyBox:AddToggle("AutoBounty", { Text = "Auto Bounties", Default = false, Callback = ... })
ui.bountyDropdown = BountyBox:AddDropdown("BountyFarm", { Text = "Bounties to farm", Values = keys, Multi = true, Searchable = true, Callback = ... })
BountyBox:AddButton({ Text = "Refresh", Func = ... })

local QuestsBox = UI:ControlBox(BountyTab, "Left", "Golden Quests", "scroll")
ui.questsToggle = QuestsBox:AddToggle("AutoQuests", { Text = "Auto Claim", Default = false, Callback = ... })
QuestsBox:AddButton({ Text = "Claim now", Func = ... })

-- STATUS (direita): só componentes do kit
local BountyStatus = UI:StatusBox(BountyTab, "Right", "Status", "activity")
ui.bountyCard = UI.ProgressCard(BountyStatus, { Title = "Active", Right = "—", Progress = 0 })
ui.bountyOffersCaption = UI.Caption(BountyStatus, "Offers")
ui.bountyOffers = UI.ValueList(BountyStatus, { Empty = "No offers" })
ui.bountyFooter = UI.Footer(BountyStatus, { Items = {
    { Icon = "check", Text = "Completed: —" },
    { Icon = "clock", Text = "New offer in: —" },
} })
ui.questsCaption = UI.Caption(BountyStatus, "Golden Quests")
ui.questsTiles = UI.Tiles(BountyStatus, { Columns = 3, Items = {
    { Key = "daily", Label = "Daily", Value = "0" },
    { Key = "weekly", Label = "Weekly", Value = "0" },
    { Key = "claimed", Label = "Claimed", Value = "0" },
} })
ui.passRow = UI.Row(BountyStatus, { Label = "Battle Pass", Right = "Badge", Value = "manual", Tone = "Neutral", Last = true })
```

## Componentes

Todos os construtores recebem `(groupbox, ...)` e são adicionados ao fim do `groupbox.Container`.
Todos aceitam valores `nil` **e `""`** (viram `"—"`), `0` vira `"0"`, e tudo passa por `tostring`.
Todos têm `Destroy()`; setters em componente destruído/parent nil retornam sem erro.

### 1. `UI.Row(groupbox, { Label, Value, Tone, Last, Right, Chips })`

Linha "Rótulo ........ Valor": rótulo cinza à esquerda, valor em destaque à direita, **altura 28**, divisor fino embaixo (a 1 px da base; `Last = true` omite o divisor na última linha).

`Right` escolhe o que fica à direita:

| `Right` | À direita | Método para atualizar |
|---|---|---|
| `"Text"` (padrão) | texto do `Value` (44% da largura, `FontColor`/`Tone`) | `SetValue(texto, tone?)` |
| `"Chips"` | chips alinhados à direita (`Right`), na MESMA linha do rótulo; se não couberem, quebram linha DENTRO da área direita (60% da largura) e a Row cresce em altura com o rótulo alinhado ao topo | `SetChips({{Text, Value?, Tone?}, ...})` ou `Chips = {...}` |
| `"Badge"` | badge (pílula) à direita, centralizado na vertical | `SetValue(texto, tone?)` ou `SetBadge(texto, tone?)` (ou `Value`/`Tone` no construtor) |

```lua
local rowCrystals = UI.Row(Box, { Label = "Crystals", Value = "0" })
local rowGold = UI.Row(Box, { Label = "Gold", Value = "0", Tone = "Gold" })
local rowPity = UI.Row(Box, {
    Label = "Pity",
    Right = "Chips",
    Chips = {
        { Text = "L", Value = "61", Tone = "Warning" },
        { Text = "M", Value = "39", Tone = "Danger" },
        { Text = "Pity", Value = "90%" },
    },
})
local rowStatus = UI.Row(Box, { Label = "Auto claim", Right = "Badge", Value = "manual", Tone = "Neutral", Last = true })

rowCrystals:SetValue(tostring(3))
rowGold:SetValue(Fmt.Num(18543210), "Gold")
rowPity:SetChips({                -- pode trocar a quantidade: 0, 2, 6...
    { Text = "L", Value = "12", Tone = "Warning" },
    { Text = "M", Value = "34", Tone = "Danger" },
})
rowStatus:SetValue("auto claiming", "Success")
rowStatus:SetLabel("Auto claim")

-- também é possível criar vazia e preencher depois
local rowPity2 = UI.Row(Box, { Label = "Pity", Right = "Chips" })
rowPity2:SetChips({})
```

Regra de altura: com texto/badge a Row tem sempre 28 px. Com `Right = "Chips"` ela tem 28 px enquanto os chips cabem em 1 linha; quebrando em N linhas a altura vira `6 + N*22 + (N-1)*4` e o rótulo fica no topo, alinhado à primeira linha de chips. Não use um `Badge`/`Chips` solto embaixo da Row para "status": use `Right = "Badge"` (ou `"Chips"`) na própria Row.

Métodos: `SetValue(texto, tone?)`, `SetLabel(texto)`, `SetChips(itens)`, `SetBadge(texto, tone?)`, `SetVisible(bool)`, `Destroy()`.

### 2. `UI.Tiles(groupbox, { Columns = 2|3|4, Items = { { Key, Label, Value, Tone? } } })`

Grade de mini-cards (altura 50): legenda 11 cinza em cima, valor 18 bold embaixo, fundo um degrau acima do groupbox, borda de 1 px, raio 8.
`Columns = 1` serve para um único destaque.

```lua
local tiles = UI.Tiles(Box, {
    Columns = 3,
    Items = {
        { Key = "daily", Label = "Daily", Value = "0" },
        { Key = "weekly", Label = "Weekly", Value = "0" },
        { Key = "claimed", Label = "Claimed", Value = "0" },
    },
})

tiles:Set("daily", tostring(3))
tiles:Set("weekly", "1", "Warning")
tiles:SetLabel("claimed", "Já resgatado")
```

Métodos: `Set(key, valor, tone?)`, `SetLabel(key, texto)`, `Destroy()`.

### 3. `UI.ProgressCard(groupbox, { Title, Right, Progress })`

Card com título 15 à esquerda, texto à direita ("36/40") e barra de 6 px (trilho escuro, preenchimento `AccentColor`, cantos arredondados, tween curto de 0,18 s).
`Progress` inicial é uma fração 0–1 (ou 0–100, se > 1).

```lua
local card = UI.ProgressCard(Box, { Title = "Active", Right = "—", Progress = 0 })

card:Set("Bandit", 12, 40)              -- barra + "12/40"
card:Set("No active bounty", nil, nil)  -- mostra "—" e esvazia a barra
card:Set("Pity", 1, 100, "1/100 (L)")   -- texto à direita customizado
```

O texto da direita tem 84 px fixos, alinhado à direita e com `TextTruncate = AtEnd` (cabe `"36/40"`, `"1234/9999"`; textos maiores ganham `…` e nunca invadem o título, que tem 8 px de folga).

Métodos: `Set(title, current, max, rightText?)` — `max` nil ou 0 mostra `"—"` e barra vazia; `SetVisible(bool)`; `Destroy()`.

### 4. `UI.ValueList(groupbox, { Empty = "—" })`

Lista de tamanho variável "Nome ..... Valor", com divisor fino entre itens e pool de linhas.
`Dim = true` esmaece a linha (ex.: já comprado) e `Tag` adiciona um sufixo ao nome (ex.: `"[bought]"`).

```lua
local offers = UI.ValueList(Box, { Empty = "No offers" })

offers:SetItems({
    { Name = "Bandit", Value = "1.2K", Tone = "Gold" },
    { Name = "Redmane", Value = "3.4K" },
    { Name = "Ash Relic I", Value = "2.4K", Dim = true, Tag = "[bought]", Tone = "Muted" },
})
offers:SetItems({})   -- esvazia e mostra o Empty
```

Métodos: `SetItems(items)` — itens `{ Name, Value, Tone?, Dim?, Tag? }`; `Destroy()`.

### 5. `UI.Chips(groupbox, { Empty = "—" })`

Pílulas com quebra de linha automática (`UIListLayout` horizontal com `Wraps`), altura 22, raio total, borda fina. Texto + valor opcional colorido. Pool igual ao ValueList.
A largura de cada pílula é **medida** (`Library:GetTextBounds` + padding 8/8 + gap 5 entre texto e valor) e limitada à largura do groupbox: texto de 60+ caracteres trunca com `…` em vez de vazar; ao redimensionar a janela as pílulas são remedidas e a quebra de linha se ajusta.

```lua
local chips = UI.Chips(Box, { Empty = "—" })
chips:SetItems({
    { Text = "L", Value = "82", Tone = "Warning" },
    { Text = "M", Value = "14", Tone = "Danger" },
    { Text = "Pity", Value = "50%" },
})
chips:SetItems({})
```

Métodos: `SetItems(items)` — itens `{ Text, Value?, Tone? }`; `Destroy()`.

### 6. `UI.Badge(groupbox, { Text, Tone })`

Pílula única de estado ("stopped", "manual", "Rotation 3745416"). Largura medida e limitada à largura do groupbox (texto longo trunca). Para estado ao lado de um rótulo use `Row` com `Right = "Badge"`.

```lua
local badge = UI.Badge(Box, { Text = "stopped", Tone = "Neutral" })
badge:Set("running", "Success")
badge:Set("manual", "Warning")
```

Métodos: `Set(texto, tone?)`, `SetVisible(bool)`, `Destroy()`.

### 7. `UI.Caption(groupbox, texto)`

Legenda 11 px cinza com divisor fino acima, para separar seções dentro do mesmo groupbox (ex.: "Offers").

```lua
local cap = UI.Caption(Box, "Offers")
cap:Set("Stock")
```

Métodos: `Set(texto)`, `Destroy()`.

### 8. `UI.Footer(groupbox, { Items = { { Icon, Text } } })`

Linha com divisor acima, itens de 12 px cinza com ícone de 14 px (ícones lucide da Library via `Library.GetCustomIcon`; se o nome não existir, fica só o texto). Itens quebram linha se faltar espaço; a largura de cada item é medida e limitada à largura do groupbox (texto longo trunca em vez de vazar).

```lua
local footer = UI.Footer(Box, {
    Items = {
        { Icon = "check", Text = "Completed: 0" },
        { Icon = "clock", Text = "New offer in: 0s" },
    },
})
footer:Set(1, "Completed: 12")
footer:Set(2, "New offer in: " .. Fmt.Time(292))
```

Métodos: `Set(index, texto)` (índice 1..N na ordem de `Items`), `Destroy()`.

### 9. `UI.ButtonRow(groupbox, { { Text, Func, Icon? }, ... })`

Botões irmãos de larguras iguais, no estilo dos botões da Library (usa os sub-botões nativos de `groupbox:AddButton`; se a Library não tiver, cria TextButtons próprios no mesmo estilo).

```lua
UI.ButtonRow(Box, {
    { Text = "Refresh", Func = function() refresh() end },
    { Text = "Open Relics", Func = function() openRelics() end },
})
```

Métodos: `Destroy()`.

---

## Auditor de layout (`UIKit.Audit` / `kit:Audit()`)

```lua
local issues = UI:Audit()            -- só o que o kit criou (componentes visíveis)
local all = UIKit.Audit(root)        -- qualquer Instance (ex.: Window.MainFrame, groupbox.Container)
for _, p in ipairs(issues) do
    print(p.path, p.reason)          -- { instance, path, name, class, reason }
end
print("problemas:", #issues)         -- 0 = ok
```

`UIKit.Audit(root)` percorre `root:GetDescendants()` e devolve uma lista de `{ instance, path, name, class, reason }` (não altera nada, não yields). Regras:

1. `Frame` visível com tamanho zero/negativo (ignora frames marcados como decorativos: divisores, trilho/preenchimento da barra).
2. `TextLabel` com `TextBounds` maior que o `AbsoluteSize` e **sem** `TextTruncate` (nem `TextWrapped`) — texto cortado/estourando.
3. Filho visível fora dos limites do pai (`ScrollingFrame` é pulado — rola de propósito).
4. Irmãos visíveis do mesmo pai com retângulos sobrepostos (> 2×2 px; divisores/fundos decorativos e coisas ≤ 2 px são ignorados).
5. Linhas da mesma lista (`_UIKit = "ListRow"`, usado pelo `ValueList`) com alturas diferentes — todas precisam ter 24 px.
6. `ScrollingFrame` de groupbox com conteúdo maior que a caixa sem `ScrollingEnabled` e sem `CanvasSize` correspondente (conteúdo além do groupbox sem ele ter crescido).

`kit:Audit()` audita cada componente visível criado pelo kit (prefixa `path` com o tipo: `Row :: Frame/Frame`), e também acusa componente mais largo que o `groupbox.Container`.

Notas:
- **Chame depois que o layout assentou** (ex.: `task.wait()` ou no callback de um botão). Logo no mesmo frame de um resize, `AbsolutePosition` de alguns filhos ainda é o antigo → falso positivo; no frame seguinte zera.
- Componentes dentro de aba escondida (ancestral com `Visible = false`) são ignorados pelo `kit:Audit()`; para auditar essa aba, selecione-a antes.
- Subárvores de botões nativos da Library (`_UIKitNative`) não são auditadas por dentro (o label interno do botão nativo pode ser maior que o botão em janelas muito estreitas — ver limitações no fim).

---

## Quando usar cada um

| Componente | Use para |
|---|---|
| **Row** | Pares rótulo/valor simples e numerosos (Crystals, Gold, Traces, Level, Kills). Com `Right = "Chips"` o par vira "Pity + chips L/M" na mesma linha; com `Right = "Badge"` o estado fica à direita ("Status + manual"). |
| **Tiles** | 2 a 4 números-chave para bater o olho (Daily, Weekly, Claimed; Active, Completed). |
| **ProgressCard** | Qualquer coisa com meta (bounty 36/40, quest, pity com máximo). |
| **ValueList** | Lista de tamanho variável com nome e valor (ofertas de bounty, estoque, inventário). |
| **Chips** | Tags compactas e horizontais (pity L/M, relíquias selecionadas, filtros, buffs). |
| **Badge** | Uma palavra de estado (stopped, manual, running, auto claiming). |
| **Caption** | Separar blocos dentro do mesmo groupbox ("Offers", "Stock"). |
| **Footer** | Totais e cooldowns secundários no fim do painel (Completed, New offer in). |
| **ButtonRow** | 2 ou 3 ações irmãs (Refresh \| Open Relics). |

### Receita de composição de um painel

1. **Dados-chave** no topo: `Tiles` (2–4 números) ou `Row`s (pares simples) — nunca os dois para o mesmo conjunto.
2. **Progresso**: `ProgressCard` se houver meta.
3. **Lista ou chips**: `Caption` + `ValueList` (tamanho variável) ou `Chips` (tags curtas). Estado de uma linha só vai em `Row` com `Right = "Badge"` (ou no `Footer`), nunca misturado nos chips de outro dado.
4. **Controles nativos** da Library (Toggle, Dropdown, Slider, Button).
5. **Footer** com totais / cooldowns.

Máximo ~8 elementos por groupbox. Não repita o mesmo dado em dois componentes.

### Anti-padrões

- ❌ `groupbox:AddLabel("Chave: valor")` — use `Row` (ou `Tiles` para destaques).
- ❌ Atualizar mais de 2x por segundo (o tick ideal é 0,5 s ou mais lento).
- ❌ Criar componentes dentro de loops/tick — crie uma vez, guarde em `ui.x` e só chame setters.
- ❌ Misturar `Tiles` e `Row`s para o mesmo conjunto de dados.
- ❌ Reimplementar Toggle/Dropdown/Slider/Button/KeyPicker — use os nativos.
- ❌ `Color3` fixo fora de `kit.Colors`.
- ❌ Chips/badge de status soltos embaixo de uma Row quando cabe `Right = "Chips"` / `Right = "Badge"`.
- ❌ Confiar em `AbsolutePosition` no mesmo frame de um resize (chame `Audit` no frame seguinte).

---

## Como adicionar um componente novo

1. No `UIKit.luau`, dentro de `UIKit.new(Library)`, crie `function kit.Nome(groupbox, opts)` seguindo o padrão dos outros:
   - `local comp = { _nodes = {} }` + `makeBaseDestroy(comp)`;
   - `comp.Frame = track(comp, create("Frame", { ..., Parent = groupbox.Container }))` — largura sempre `UDim2.new(1, ...)`;
   - cores via `themed(inst, { ... = "ChaveDoScheme" })`; cores pontuais (tons) via `direct(inst, "TextColor3", cor)`;
   - textos com `str(...)` e `TextTruncate = AtEnd` (via helper `label`);
   - métodos com **sintaxe de dois-pontos** (`function comp:Set(...)`) e guardando o último valor antes de tocar na Instance;
   - `safe(comp)` no começo de cada setter;
   - `function comp:Destroy() comp:_baseDestroy() end`;
   - `return registerComponent(comp, "NomeDoComponente", groupbox)` — o tipo aparece no `kit:Audit()` e o `groupbox` permite avisar o resize e checar largura;
   - marque divisores/fundos decorativos com `inst:SetAttribute("_UIKitDecor", true)` e linhas de lista com `inst:SetAttribute("_UIKit", "ListRow")` (regras do auditor);
   - conexões que precisam morrer com o componente passam por `connect(comp, conn)`;
   - se o número de filhos mudar, chame `boxResize(groupbox)` (usa `Groupbox:Resize` da Library).
2. Registre na documentação acima (API + "Quando usar").
3. Adicione um bloco no `examples/UIKit_Demo.luau` e confira: 200 updates sem crescer descendants, resize da janela, `kit:Audit()` = 0 e Unload sem sobras.

---

## Apêndice — o que a Library oferece de verdade (Passo 0)

- **Groupbox**: `groupbox.Container` é o `ScrollingFrame` de conteúdo, com `UIListLayout` vertical (Padding 7) + `UIPadding` (10 laterais / 8 topo) e ordem de inserção (os elementos nativos como `AddLabel`/`AddButton` também usam `LayoutOrder = 0`). O redimensionamento é duplo: a Library escuta `AbsoluteContentSize` do layout e agenda `QueueResize(Groupbox)` → `Groupbox:Resize(Instant)` (existe em `Library.lua`, ~linha 14713, com tween curto); além disso o kit chama `groupbox:Resize()` via `boxResize()` quando o número de itens de uma lista muda ou um componente é escondido/mostrado. Não existe gancho público de "filho mudou de tamanho" — por isso quem muda a altura avisa.
- **Scheme** (`Library.Scheme`): `MainColor`, `ControlColor`, `OutlineColor`, `AccentColor`, `FontColor`, `MutedColor`, `WhiteColor`, `TabActiveColor`, `Font`, `TweenInfo`, etc. O tema pode mudar em runtime: propriedades registradas em `Library:AddToRegistry(inst, { Prop = "ChaveDoScheme" })` são reaplicadas quando o Scheme muda; propriedades escritas direto (`direct()`) saem do Registry e não são sobrescritas.
- **Ícones**: `Library.GetCustomIcon(nome)` resolve ícones lucide (ex.: `"check"`, `"clock"`, `"layout-dashboard"`); `Library:CreateIcon(iconObj, { Size, ImageColor3, LayoutOrder, Parent })` devolve o GuiObject — usado no `Footer`. Se o nome não existir, o Footer fica só com o texto.
- **Unload**: `Library:OnUnload(callback)` registra callbacks executados no `Library:Unload()` (antes das abas serem destruídas). O `UIKit.new(Library)` registra `kit:Destroy()` ali; o script consumidor pode chamar `UI:Destroy()` no próprio unload (o blade faz).
- **AddButton**: `groupbox:AddButton({ Text, Func, Icon })` devolve um objeto com `:AddButton(...)` para sub-botões lado a lado (larguras iguais) — é o que o `ButtonRow` usa; há fallback próprio com TextButtons se a Library não tiver.
- **Limitações da Library encontradas nos testes de interface** (não dá para contornar pelo kit):
  - `MinSize` da janela = 480×360; não existe coluna única: `AddLeftGroupbox`/`AddRightGroupbox` ficam sempre lado a lado (a 560 px cada groupbox tem ~133 px de conteúdo; a 480 px, ~93 px — tudo trunca, mas não quebra);
  - o cabeçalho do groupbox pode quebrar em 2 linhas em janelas estreitas (ex.: 480 px);
  - cada coluna da aba rola em um `ScrollingFrame` próprio (a esquerda e a direita rolam independentes) e a barra de rolagem é invisível (`ScrollBarImageThickness = 0`);
  - no rodapé da sidebar o rótulo do jogo é montado como `"[⚔️] " .. upper(game name)` — o emoji ⚔️ é desenhado por cima do `[`/`]` (parece um "X" sobre o texto). É da Library (`Library.lua` linhas ~18834 e ~19906, origem em `scratch/obsidian/noliar_extras.lua`), não do kit/Demo;
  - o Search do topo só indexa elementos nativos da Library: componentes do kit não são filtrados (e o layout não desalinha);
  - botões nativos podem ter o label interno maior que o botão em larguras mínimas (o auditor pula a árvore interna deles por isso);
  - `AbsolutePosition` de filhos de abas escondidas/logo após resize fica desatualizado por 1 frame (o `Audit` ignora abas escondidas; chame-o no frame seguinte).

---

## Demo (`examples/UIKit_Demo.luau`)

Abre uma janela 960×570 com 10 abas: **Display** (todos os componentes: ProgressCard, Tiles, Rows texto/Pity com 3 chips/Pity x6 com 6 chips/Badge, Footer, ValueList, ButtonRow, Toggle), **Lists** (ValueList com `[bought]`, Chips, Badges, Footer), **Stress** (ValueList 40 itens, Chips 30 itens, Tiles de 8 itens em 2, 3 e 4 colunas), **Long text** (strings de 60+ caracteres em todos os componentes), **Empty** (`nil` / `""` / `0` / listas vazias), **Mixed** (Traits, Bounties, Void Dealer e Races com Toggle/Dropdown/Slider/Button nativos no meio), **Inputs** (Toggle, Dropdown, Slider, KeyPicker), **Audit** (botões "Run audit" e "Full window"), **Readme** e uma aba de nome longo (overflow/rolagem da sidebar).
`getgenv().FrutuosoUIKitDemo` expõe `UI`, `UIKit`, `Library`, `Window`, `windowFrame`, `tabs`, `c` (componentes), `selectTab`, `applyValues(i)`, `runAudit(root?)` e `stop`; `getgenv().FrutuosoUIKitDemoStop()` encerra o ticker de 1 s.
