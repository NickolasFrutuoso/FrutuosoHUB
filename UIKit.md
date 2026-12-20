# Frutuoso HUB — UIKit

Kit de componentes de **exibição** (somente leitura) para as groupboxes da Library.
Não reimplementa controles nativos (Toggle, Dropdown, Slider, Button, KeyPicker) — esses continuam vindo da Library.

- Arquivo: `UIKit.luau` (versão `UIKit.Version = "1.0"`)
- Cores: tudo vem de `Library.Scheme` via `Library.Registry`; as únicas cores fixas são os tons semânticos em `kit.Colors`
- Fontes: mesma família da Library (GothamSSm), pesos Medium/Bold
- Responsivo: largura sempre relativa (`UDim2.new(1, ...)`), textos com `TextTruncate = AtEnd`, chips com wrap
- Setters idempotentes: guardam o último valor e não tocam na Instance quando nada mudou (pode chamar 2x por segundo sem custo)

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

## Componentes

Todos os construtores recebem `(groupbox, ...)` e são adicionados ao fim do `groupbox.Container`.
Todos aceitam valores `nil` (viram `"—"`) e passam por `tostring`.
Todos têm `Destroy()`; setters em componente destruído/parent nil retornam sem erro.

### 1. `UI.Row(groupbox, { Label, Value, Tone, Last })`

Linha "Rótulo ........ Valor": rótulo cinza à esquerda, valor em destaque à direita, altura 28, divisor fino embaixo.
`Last = true` omite o divisor (use na última linha, quando emenda num controle nativo).

```lua
local rowCrystals = UI.Row(Box, { Label = "Crystals", Value = "0" })
local rowGold = UI.Row(Box, { Label = "Gold", Value = "0", Tone = "Gold", Last = true })

rowCrystals:SetValue(tostring(3))
rowGold:SetValue(Fmt.Num(18543210), "Gold")
rowGold:SetLabel("Gold (total)")
rowGold:SetVisible(false)
```

Métodos: `SetValue(texto, tone?)`, `SetLabel(texto)`, `SetVisible(bool)`, `Destroy()`.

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

Pílula única de estado ("stopped", "manual", "Rotation 3745416").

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

Linha com divisor acima, itens de 12 px cinza com ícone de 14 px (ícones lucide da Library via `Library.GetCustomIcon`; se o nome não existir, fica só o texto). Itens quebram linha se faltar espaço.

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

## Quando usar cada um

| Componente | Use para |
|---|---|
| **Row** | Pares rótulo/valor simples e numerosos (Crystals, Gold, Traces, Level, Kills). |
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
3. **Lista ou chips**: `Caption` + `ValueList` (tamanho variável) ou `Chips` (tags curtas).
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
   - `return registerComponent(comp)`;
   - se o número de filhos mudar, chame `boxResize(groupbox)` (usa `Groupbox:Resize` da Library).
2. Registre na documentação acima (API + "Quando usar").
3. Adicione um bloco no `examples/UIKit_Demo.luau` e confira: 200 updates sem crescer descendants, resize da janela e Unload sem sobras.

---

## Apêndice — o que a Library oferece de verdade (Passo 0)

- **Groupbox**: `groupbox.Container` é o `ScrollingFrame` de conteúdo, com `UIListLayout` vertical (Padding 7) + `UIPadding` (10 laterais / 8 topo) e ordem de inserção (os elementos nativos como `AddLabel`/`AddButton` também usam `LayoutOrder = 0`). O redimensionamento é duplo: a Library escuta `AbsoluteContentSize` do layout e agenda `QueueResize(Groupbox)` → `Groupbox:Resize(Instant)` (existe em `Library.lua`, ~linha 14713, com tween curto); além disso o kit chama `groupbox:Resize()` via `boxResize()` quando o número de itens de uma lista muda ou um componente é escondido/mostrado. Não existe gancho público de "filho mudou de tamanho" — por isso quem muda a altura avisa.
- **Scheme** (`Library.Scheme`): `MainColor`, `ControlColor`, `OutlineColor`, `AccentColor`, `FontColor`, `MutedColor`, `WhiteColor`, `TabActiveColor`, `Font`, `TweenInfo`, etc. O tema pode mudar em runtime: propriedades registradas em `Library:AddToRegistry(inst, { Prop = "ChaveDoScheme" })` são reaplicadas quando o Scheme muda; propriedades escritas direto (`direct()`) saem do Registry e não são sobrescritas.
- **Ícones**: `Library.GetCustomIcon(nome)` resolve ícones lucide (ex.: `"check"`, `"clock"`, `"layout-dashboard"`); `Library:CreateIcon(iconObj, { Size, ImageColor3, LayoutOrder, Parent })` devolve o GuiObject — usado no `Footer`. Se o nome não existir, o Footer fica só com o texto.
- **Unload**: `Library:OnUnload(callback)` registra callbacks executados no `Library:Unload()` (antes das abas serem destruídas). O `UIKit.new(Library)` registra `kit:Destroy()` ali; o script consumidor pode chamar `UI:Destroy()` no próprio unload (o blade faz).
- **AddButton**: `groupbox:AddButton({ Text, Func, Icon })` devolve um objeto com `:AddButton(...)` para sub-botões lado a lado (larguras iguais) — é o que o `ButtonRow` usa; há fallback próprio com TextButtons se a Library não tiver.
