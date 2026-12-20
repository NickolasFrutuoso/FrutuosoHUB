--[[
    Frutuoso HUB — UIKit Demo (v1.1)
    Janela com 10 abas para exercitar todos os componentes do UIKit:
      Display  — ProgressCard, Tiles, Rows (texto / Pity com chips / Pity com 6 chips / Badge), Footer, ValueList, ButtonRow
      Lists    — ValueList com [bought], Chips, Badges, Footer
      Stress   — ValueList com 40 itens, Chips com 30 itens, Tiles de 8 itens em 2, 3 e 4 colunas
      Long text— textos de 60+ caracteres em todos os componentes (devem truncar)
      Empty    — nil / "" / 0 / listas vazias (devem mostrar "—" e manter a altura)
      Mixed    — Traits, Bounties, Void Dealer e Races com controles nativos entre os componentes
      Inputs   — Toggle, Dropdown, Slider, KeyPicker nativos
      Audit    — UIKit.Audit / kit:Audit() (0 problemas = verde)
      Readme   — notas
      Very long tab name for truncation check — overflow/rolagem da barra lateral
    Valores da aba Display mudam a cada 1 s (getgenv().FrutuosoUIKitDemo expõe tudo para testes).
]]

local LIB_URL = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua"
local UIKIT_URL = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/UIKit.luau"

local function compile(src, chunkName)
    if type(src) ~= "string" or src == "" then
        return nil
    end
    local chunk, err = loadstring(src, chunkName)
    if not chunk then
        return nil, err
    end
    return chunk
end

local function fetch(url, name, chunkName)
    local ok, body = pcall(function()
        return game:HttpGet(url .. "?t=" .. os.time())
    end)
    if ok then
        local chunk = compile(body, chunkName)
        if chunk then
            return chunk
        end
    end
    local okLocal, localBody = pcall(function()
        return readfile("FrutuosoHUB/" .. name)
    end)
    if okLocal then
        local chunk, err = compile(localBody, chunkName)
        if chunk then
            return chunk
        end
        error("FrutuosoUIKit: " .. tostring(err))
    end
    error("FrutuosoUIKit: não foi possível carregar " .. name)
end

local Library = getgenv and getgenv().FrutuosoGetLibrary and getgenv().FrutuosoGetLibrary()
if not Library then
    Library = fetch(LIB_URL, "Library.lua", "=FrutuosoHUB")()
end

local UIKit = fetch(UIKIT_URL, "UIKit.luau", "=FrutuosoUIKit")()
assert(type(UIKit) == "table" and type(UIKit.new) == "function", "FrutuosoUIKit: módulo inválido")

local UI = UIKit.new(Library)
local Fmt = UI.Fmt

Library:SetAdaptiveSize(true)

local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "UIKit Demo",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("UIKit " .. tostring(UIKit.Version))

local D = {
    UI = UI,
    UIKit = UIKit,
    Library = Library,
    Window = Window,
    windowFrame = Window.MainFrame,
    tabs = {},
    c = {},
    stop = false,
}
getgenv().FrutuosoUIKitDemo = D
getgenv().FrutuosoUIKitDemoStop = function()
    D.stop = true
end

local LONG = "Very long label name that keeps going beyond sixty characters for truncation"
local LONG2 = "Another extremely long value that should be cut with an ellipsis at the end"

--// ===================== ABAS =====================
local tabSpecs = {
    { key = "display", name = "Display", icon = "layout-dashboard" },
    { key = "lists", name = "Lists", icon = "list" },
    { key = "stress", name = "Stress", icon = "gauge" },
    { key = "long", name = "Long text", icon = "type" },
    { key = "empty", name = "Empty", icon = "circle-slash" },
    { key = "mixed", name = "Mixed", icon = "columns-2" },
    { key = "inputs", name = "Inputs", icon = "sliders-horizontal" },
    { key = "audit", name = "Audit", icon = "shield-check" },
    { key = "notes", name = "Readme", icon = "book-open" },
    { key = "overflow", name = "Very long tab name for truncation check", icon = "file-text" },
}
local T = D.tabs
for _, spec in ipairs(tabSpecs) do
    T[spec.key] = Window:AddTab(spec.name, spec.icon)
end

function D.selectTab(key)
    local tab = T[key]
    if tab and tab.Button then
        if firesignal then
            pcall(firesignal, tab.Button.MouseButton1Click)
        else
            pcall(function()
                tab.Button.MouseButton1Click:Fire()
            end)
        end
    end
end

--// ===================== DISPLAY =====================
local Display = T.display:AddLeftGroupbox("Display Kit", "layout-dashboard")
local Lists = T.display:AddRightGroupbox("Lists & Actions", "list")

local C = D.c
C.card = UI.ProgressCard(Display, { Title = "Active", Right = "—", Progress = 0 })
C.tiles = UI.Tiles(Display, {
    Columns = 3,
    Items = {
        { Key = "daily", Label = "Daily", Value = "0" },
        { Key = "weekly", Label = "Weekly", Value = "0" },
        { Key = "claimed", Label = "Claimed", Value = "0" },
    },
})
C.rowCrystals = UI.Row(Display, { Label = "Crystals", Value = "0" })
C.rowGold = UI.Row(Display, { Label = "Gold", Value = "0", Tone = "Gold" })
C.pity = UI.Row(Display, {
    Label = "Pity",
    Right = "Chips",
    Chips = {
        { Text = "L", Value = "61", Tone = "Warning" },
        { Text = "M", Value = "39", Tone = "Danger" },
        { Text = "Pity", Value = "90%" },
    },
})
C.pityWrap = UI.Row(Display, {
    Label = "Pity x6",
    Right = "Chips",
    Chips = {
        { Text = "L", Value = "61", Tone = "Warning" },
        { Text = "M", Value = "39", Tone = "Danger" },
        { Text = "Pity", Value = "90%" },
        { Text = "L2", Value = "62", Tone = "Warning" },
        { Text = "M2", Value = "40", Tone = "Danger" },
        { Text = "P", Value = "91%" },
    },
})
C.rowStatus = UI.Row(Display, { Label = "Auto claim", Right = "Badge", Value = "manual", Tone = "Neutral", Last = true })
C.footer = UI.Footer(Display, {
    Items = {
        { Icon = "check", Text = "Completed: 0" },
        { Icon = "clock", Text = "New offer in: 0s" },
    },
})
Display:AddToggle("DemoToggle", {
    Text = "Native Toggle",
    Default = false,
    Callback = function(value)
        C.toggleOn = value
    end,
})

UI.Caption(Lists, "Offers")
C.offers = UI.ValueList(Lists, { Empty = "No offers" })
C.buttons = UI.ButtonRow(Lists, {
    { Text = "Refresh", Func = function() end },
    { Text = "Open Relics", Func = function() end },
})
Lists:AddSlider("DemoSlider", {
    Text = "Native Slider",
    Default = 50,
    Min = 0,
    Max = 100,
    Rounding = 0,
})

--// ===================== LISTS =====================
local ListsL = T.lists:AddLeftGroupbox("Value Lists", "list")
C.dimList = UI.ValueList(ListsL, { Empty = "Nothing here" })
C.dimList:SetItems({
    { Name = "Ash Relic I", Value = "8 Traces" },
    { Name = "Murk Relic I", Value = "8 Traces", Dim = true, Tag = "[bought]", Tone = "Muted" },
    { Name = "Gloom Relic I", Value = "8 Traces" },
})
UI.Caption(ListsL, "Chips")
C.chips3 = UI.Chips(ListsL, { Empty = "no chips" })
C.chips3:SetItems({
    { Text = "L", Value = "61", Tone = "Warning" },
    { Text = "M", Value = "39", Tone = "Danger" },
    { Text = "Pity", Value = "90%" },
})

local ListsR = T.lists:AddRightGroupbox("Badges & Footers", "shield")
C.badge = UI.Badge(ListsR, { Text = "stopped", Tone = "Neutral" })
C.badge2 = UI.Badge(ListsR, { Text = "running", Tone = "Success" })
C.badge3 = UI.Badge(ListsR, { Text = "Rotation 3745416", Tone = "Warning" })
C.footer2 = UI.Footer(ListsR, {
    Items = {
        { Icon = "check", Text = "Completed: 12" },
        { Icon = "clock", Text = "New offer in: 4m 52s" },
        { Icon = "zap", Text = "0.5 s tick" },
    },
})
C.rowTester = UI.Row(ListsR, { Label = "Status", Right = "Badge", Value = "manual", Tone = "Neutral", Last = true })

--// ===================== STRESS =====================
local Stress = T.stress:AddLeftGroupbox("Lists (40 / 30)", "gauge")
C.stressList = UI.ValueList(Stress, { Empty = "empty" })
local sItems = {}
for i = 1, 40 do
    local done = i % 11 == 0
    sItems[i] = {
        Name = "Offer #" .. i .. " face " .. ((i % 4) + 1),
        Value = Fmt.Num(i * 1370) .. " g",
        Tone = done and "Muted" or ((i % 7 == 0) and "Success" or "Gold"),
        Dim = done,
        Tag = done and "[done]" or nil,
    }
end
C.stressList:SetItems(sItems)
UI.Caption(Stress, "Chips (30)")
C.stressChips = UI.Chips(Stress, { Empty = "empty" })
local cItems = {}
for i = 1, 30 do
    local tone = "Gold"
    if i % 3 == 0 then
        tone = "Warning"
    elseif i % 3 == 1 then
        tone = "Danger"
    end
    cItems[i] = { Text = "Buff " .. i, Value = tostring(i * 3), Tone = tone }
end
C.stressChips:SetItems(cItems)

local TilesBox = T.stress:AddRightGroupbox("Tiles (8 items)", "grid")
local function tiles8(cols)
    local items = {}
    for i = 1, 8 do
        items[i] = { Key = "k" .. i, Label = "Metric " .. i, Value = Fmt.Num(i * 123456) }
    end
    return UI.Tiles(TilesBox, { Columns = cols, Items = items })
end
UI.Caption(TilesBox, "Columns = 2")
C.tiles2 = tiles8(2)
UI.Caption(TilesBox, "Columns = 3")
C.tiles3 = tiles8(3)
UI.Caption(TilesBox, "Columns = 4")
C.tiles4 = tiles8(4)

--// ===================== LONG TEXT =====================
local LongL = T.long:AddLeftGroupbox("Long text", "type")
C.longCard = UI.ProgressCard(LongL, { Title = LONG, Right = "1234/9999 (long right)", Progress = 0.42 })
C.longTiles = UI.Tiles(LongL, {
    Columns = 2,
    Items = {
        { Key = "a", Label = LONG, Value = LONG2 },
        { Key = "b", Label = "Short", Value = "Value " .. LONG2 },
    },
})
C.longRow = UI.Row(LongL, { Label = LONG, Value = LONG2 })
C.longPity = UI.Row(LongL, {
    Label = LONG,
    Right = "Chips",
    Chips = {
        { Text = LONG, Value = "61", Tone = "Warning" },
        { Text = "M", Value = "39", Tone = "Danger" },
    },
    Last = true,
})

local LongR = T.long:AddRightGroupbox("Long lists", "list")
C.longList = UI.ValueList(LongR, { Empty = "empty" })
C.longList:SetItems({
    { Name = LONG, Value = "1.2K g" },
    { Name = "Short name", Value = LONG2, Tone = "Danger" },
    { Name = LONG .. " II", Value = LONG2, Dim = true, Tag = "[bought]", Tone = "Muted" },
})
UI.Caption(LongR, LONG)
C.longChips = UI.Chips(LongR, { Empty = "empty" })
C.longChips:SetItems({
    { Text = LONG, Value = "61", Tone = "Warning" },
    { Text = LONG2 },
    { Text = "Medium size chip label here", Value = "1.2K", Tone = "Gold" },
})
C.longBadge = UI.Badge(LongR, { Text = "Badge " .. LONG, Tone = "Warning" })
C.longFooter = UI.Footer(LongR, {
    Items = {
        { Icon = "check", Text = "Completed " .. LONG },
        { Icon = "clock", Text = "New offer in " .. LONG2 },
    },
})
C.longRowBadge = UI.Row(LongR, { Label = LONG, Right = "Badge", Value = LONG2, Tone = "Danger", Last = true })

--// ===================== EMPTY / NIL =====================
local EmptyL = T.empty:AddLeftGroupbox("Nil / empty", "circle-slash")
C.eCard = UI.ProgressCard(EmptyL, { Title = nil, Right = nil, Progress = nil })
C.eTiles = UI.Tiles(EmptyL, {
    Columns = 2,
    Items = {
        { Key = "n", Label = nil, Value = nil },
        { Key = "e", Label = "", Value = "" },
        { Key = "z", Label = "Zero", Value = 0 },
        { Key = "m", Label = "Missing", Value = "—" },
    },
})
C.eRow = UI.Row(EmptyL, { Label = nil, Value = nil })
C.eRowChips = UI.Row(EmptyL, { Label = "Pity", Right = "Chips", Chips = {} })
C.eRowBadge = UI.Row(EmptyL, { Label = "Status", Right = "Badge", Value = nil })
C.eChips = UI.Chips(EmptyL, { Empty = "—" })
C.eList = UI.ValueList(EmptyL, { Empty = "—" })

local EmptyR = T.empty:AddRightGroupbox("Badge / Caption / Footer", "shield")
C.eBadge = UI.Badge(EmptyR, { Text = nil })
C.eBadge2 = UI.Badge(EmptyR, { Text = "", Tone = "Muted" })
C.eCaption = UI.Caption(EmptyR, "")
C.eFooter = UI.Footer(EmptyR, {
    Items = {
        { Icon = nil, Text = nil },
        { Icon = "check", Text = "" },
    },
})

--// ===================== MIXED =====================
local TraitsBox = T.mixed:AddLeftGroupbox("Traits", "sparkles")
C.mixCrystals = UI.Row(TraitsBox, { Label = "Crystals", Value = "3" })
C.mixGold = UI.Row(TraitsBox, { Label = "Gold", Value = "802.5K", Tone = "Gold" })
C.mixPity = UI.Row(TraitsBox, {
    Label = "Pity",
    Right = "Chips",
    Chips = {
        { Text = "L", Value = "13", Tone = "Warning" },
        { Text = "M", Value = "13", Tone = "Danger" },
    },
})
TraitsBox:AddDropdown("MixItem", {
    Text = "Item",
    Values = { "Void Hunter", "Titan Fruit", "Ruination", "Shadow Monarch" },
    Default = 1,
    Multi = false,
    Callback = function() end,
})
TraitsBox:AddToggle("MixAuto", { Text = "Auto Reroll", Default = false, Callback = function() end })
C.mixTrait = UI.Tiles(TraitsBox, {
    Columns = 1,
    Items = { { Key = "trait", Label = "Trait (Void Hunter)", Value = "SagesInsight" } },
})
C.mixStatus = UI.Row(TraitsBox, { Label = "Status", Right = "Badge", Value = "idle", Tone = "Neutral", Last = true })
TraitsBox:AddButton({ Text = "Reroll Once", Func = function() end })

local DealerBox = T.mixed:AddRightGroupbox("Void Dealer", "store")
C.mixTraces = UI.Row(DealerBox, { Label = "Traces", Value = "4.3K", Tone = "Gold" })
C.mixRotation = UI.Row(DealerBox, { Label = "Rotation", Right = "Badge", Value = "3745416", Tone = "Neutral" })
UI.Caption(DealerBox, "Stock")
C.mixStock = UI.ValueList(DealerBox, { Empty = "No stock" })
C.mixStock:SetItems({
    { Name = "Dusk Relic I", Value = "8 Traces" },
    { Name = "Ash Relic I", Value = "8 Traces" },
    { Name = "Gloom Relic I", Value = "8 Traces" },
    { Name = "Shade Relic I", Value = "8 Traces", Dim = true, Tag = "[bought]", Tone = "Muted" },
    { Name = "Rift Relic I", Value = "20 Traces" },
})
C.mixButtons = UI.ButtonRow(DealerBox, {
    { Text = "Refresh", Func = function() end },
    { Text = "Open Relics", Func = function() end },
})
DealerBox:AddSlider("MixSlider", {
    Text = "Sell At",
    Default = 100,
    Min = 10,
    Max = 200,
    Rounding = 0,
})

local BountyBox = T.mixed:AddLeftGroupbox("Bounties", "scroll")
C.mixCard = UI.ProgressCard(BountyBox, { Title = "Active", Right = "—", Progress = 0 })
C.mixCard:Set("Active Bandit", 36, 40)
UI.Caption(BountyBox, "Offers")
C.mixOffers = UI.ValueList(BountyBox, { Empty = "No offers" })
C.mixOffers:SetItems({
    { Name = "Redmane", Value = "6.0K" },
    { Name = "FallenAngel", Value = "3.6K" },
    { Name = "IceKnight", Value = "2.8K" },
})
C.mixFooter = UI.Footer(BountyBox, {
    Items = {
        { Icon = "check", Text = "Completed: 12" },
        { Icon = "clock", Text = "New offer in: 4m 52s" },
    },
})
BountyBox:AddToggle("MixBounty", { Text = "Auto Bounties", Default = false, Callback = function() end })

local RacesBox = T.mixed:AddRightGroupbox("Races", "crown")
C.mixRace = UI.Row(RacesBox, { Label = "Race", Value = "Vampire" })
C.mixEssences = UI.Row(RacesBox, { Label = "Essences", Value = "0", Last = true })
RacesBox:AddDropdown("MixRaces", {
    Text = "Target Races",
    Values = { "Human", "Vampire", "Werewolf", "Cyborg" },
    Multi = true,
    Default = 1,
    Callback = function() end,
})
RacesBox:AddToggle("MixRoll", { Text = "Auto Roll", Default = false, Callback = function() end })
C.mixRaceBadge = UI.Badge(RacesBox, { Text = "idle", Tone = "Neutral" })
RacesBox:AddButton({ Text = "Change Race", Func = function() end })

--// ===================== INPUTS =====================
local InLeft = T.inputs:AddLeftGroupbox("Native inputs", "sliders-horizontal")
C.inToggle = InLeft:AddToggle("InToggle", { Text = "Toggle", Default = true, Callback = function() end })
C.inDropdown = InLeft:AddDropdown("InDropdown", {
    Text = "Dropdown",
    Values = { "Alpha", "Beta", "Gamma", "Delta", "Epsilon" },
    Multi = false,
    Default = 1,
    Callback = function() end,
})
C.inSlider = InLeft:AddSlider("InSlider", { Text = "Slider", Default = 40, Min = 0, Max = 100, Rounding = 0 })
local keyLabel = InLeft:AddLabel("Keybind")
if keyLabel and type(keyLabel.AddKeyPicker) == "function" then
    C.inKey = keyLabel:AddKeyPicker("InKey", { Default = "Q", Text = "Keybind", Mode = "Press", NoUI = false })
end

local InRight = T.inputs:AddRightGroupbox("Kit next to native", "columns-2")
C.inRow = UI.Row(InRight, { Label = "Kit Row", Value = "same padding", Last = true })
C.inBadge = UI.Badge(InRight, { Text = "kit badge", Tone = "Gold" })
InRight:AddToggle("InToggle2", { Text = "Toggle after kit", Default = false, Callback = function() end })

--// ===================== AUDIT =====================
local AuditBox = T.audit:AddLeftGroupbox("Layout audit", "shield-check")
C.auditBadge = UI.Badge(AuditBox, { Text = "not run", Tone = "Neutral" })
C.auditList = UI.ValueList(AuditBox, { Empty = "No problems" })

function D.runAudit(root)
    local issues
    if root then
        issues = UIKit.Audit(root)
    else
        issues = UI:Audit()
    end
    local items = {}
    local shown = math.min(#issues, 12)
    for i = 1, shown do
        items[i] = { Name = tostring(issues[i].reason), Value = "!", Tone = "Danger" }
    end
    C.auditList:SetItems(items)
    if #issues == 0 then
        C.auditBadge:Set("0 problems", "Success")
    else
        C.auditBadge:Set(tostring(#issues) .. " problems", "Danger")
    end
    D.lastAudit = issues
    return issues
end

UI.ButtonRow(AuditBox, {
    { Text = "Run audit", Func = function() D.runAudit() end },
    { Text = "Full window", Func = function() D.runAudit(D.windowFrame) end },
})

--// ===================== README =====================
local Notes = T.notes:AddLeftGroupbox("UIKit Demo", "book-open")
UI.Caption(Notes, "Tabs")
C.noteList = UI.ValueList(Notes, { Empty = "—" })
C.noteList:SetItems({
    { Name = "Display", Value = "todos os componentes", Tone = "Neutral" },
    { Name = "Lists", Value = "listas, chips, badges", Tone = "Neutral" },
    { Name = "Stress", Value = "40 itens / 30 chips / tiles 2-3-4 colunas", Tone = "Neutral" },
    { Name = "Long text", Value = "textos de 60+ caracteres", Tone = "Neutral" },
    { Name = "Empty", Value = "nil / \"\" / 0 / listas vazias", Tone = "Neutral" },
    { Name = "Mixed", Value = "painéis reais + controles nativos", Tone = "Neutral" },
    { Name = "Audit", Value = "UIKit.Audit / kit:Audit()", Tone = "Neutral" },
})
C.noteFooter = UI.Footer(Notes, { Items = { { Icon = "info", Text = "getgenv().FrutuosoUIKitDemo expõe kit, componentes, abas e runAudit" } } })

local Overflow = T.overflow:AddLeftGroupbox("Very long tab name for truncation check", "file-text")
C.overflowRow = UI.Row(Overflow, { Label = "Esta aba tem nome longo", Value = "ok", Last = true })

--// ===================== TICKER (1 s) =====================
local offersPool = { "Ash Relic I", "Murk Relic I", "Gloom Relic I", "Rift Relic I", "Abyss Relic I" }

function D.applyValues(i)
    C.card:Set((i % 2 == 0) and "Active · Bandit" or "Active · Redmane", (i * 3) % 41, 40)
    C.tiles:Set("daily", tostring(i % 5))
    C.tiles:Set("weekly", tostring(i % 3), i % 3 == 0 and "Warning" or "Neutral")
    C.tiles:Set("claimed", Fmt.Num(i * 12))
    C.rowCrystals:SetValue(tostring(i % 7))
    C.rowGold:SetValue(Fmt.Num(i * 1234567))
    C.pity:SetChips({
        { Text = "L", Value = tostring(61 + (i % 9)), Tone = "Warning" },
        { Text = "M", Value = tostring(39 + (i % 5)), Tone = "Danger" },
        { Text = "Pity", Value = tostring(90 + (i % 9)) .. "%" },
    })
    C.pityWrap:SetChips({
        { Text = "L", Value = tostring(61 + (i % 9)), Tone = "Warning" },
        { Text = "M", Value = tostring(39 + (i % 5)), Tone = "Danger" },
        { Text = "Pity", Value = tostring(90 + (i % 9)) .. "%" },
        { Text = "L2", Value = tostring(62 + (i % 9)), Tone = "Warning" },
        { Text = "M2", Value = tostring(40 + (i % 5)), Tone = "Danger" },
        { Text = "P", Value = tostring(91 + (i % 8)) .. "%" },
    })
    C.rowStatus:SetValue((i % 2 == 0) and "manual" or "auto claiming", (i % 2 == 0) and "Neutral" or "Success")
    C.footer:Set(1, "Completed: " .. tostring(i % 900))
    C.footer:Set(2, "New offer in: " .. Fmt.Time(600 - (i % 600)))

    local offers, count = {}, (i % 4) + 1
    for k = 1, count do
        local bought = k == count and (i % 3 == 0)
        offers[k] = {
            Name = offersPool[((i + k) % #offersPool) + 1],
            Value = Fmt.Num((i * 137 + k * 250) % 8000 + 80) .. " g",
            Dim = bought,
            Tag = bought and "[bought]" or nil,
        }
    end
    C.offers:SetItems(offers)

    C.chips3:SetItems({
        { Text = "L", Value = tostring(80 - (i % 20)), Tone = "Warning" },
        { Text = "M", Value = tostring(i % 500), Tone = "Danger" },
        { Text = "Pity", Value = Fmt.Percent((i % 10) / 10) },
    })
    C.badge:Set((i % 2 == 0) and "manual" or "auto claiming", (i % 2 == 0) and "Neutral" or "Success")
    C.rowTester:SetValue((i % 2 == 0) and "manual" or "running", (i % 2 == 0) and "Neutral" or "Success")
    C.footer2:Set(3, Fmt.Time(i * 17))

    C.mixGold:SetValue(Fmt.Num(800000 + i * 1234))
    C.mixPity:SetChips({
        { Text = "L", Value = tostring(13 + (i % 4)), Tone = "Warning" },
        { Text = "M", Value = tostring(13 + (i % 3)), Tone = "Danger" },
    })
    C.mixStatus:SetValue((i % 2 == 0) and "idle" or "rolling", (i % 2 == 0) and "Neutral" or "Success")
    C.mixCard:Set("Active Bandit", (i * 3) % 41, 40)
    C.mixTraces:SetValue(Fmt.Num(4300 + i * 11))
    C.mixStock:SetItems({
        { Name = "Dusk Relic I", Value = "8 Traces" },
        { Name = "Ash Relic I", Value = "8 Traces" },
        { Name = "Gloom Relic I", Value = "8 Traces" },
        { Name = "Shade Relic I", Value = "8 Traces", Dim = true, Tag = "[bought]", Tone = "Muted" },
        { Name = "Rift Relic I", Value = "20 Traces" },
    })
end

task.spawn(function()
    local tick = 0
    local failures = 0
    while not D.stop and not Library.Unloaded do
        local frame = D.windowFrame
        if frame == nil or frame.Parent == nil then
            break
        end
        tick += 1
        local ok, err = pcall(D.applyValues, tick)
        if not ok then
            failures += 1
            D.lastError = tostring(err)
            if failures >= 5 then
                break
            end
        end
        task.wait(1)
    end
    pcall(function()
        UI:Destroy()
    end)
end)

print("[Frutuoso UIKit] demo loaded")
