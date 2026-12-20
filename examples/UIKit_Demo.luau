--[[
    Frutuoso HUB — UIKit Demo
    Abre uma janela de teste com UMA aba mostrando todos os componentes do UIKit,
    com valores mudando a cada 1 s (para ver atualização, pool e tamanho do groupbox).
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
    -- tenta o GitHub raw; se falhar (ou vier 404/cache quebrado), cai para o arquivo local
    local ok, body = pcall(function()
        return game:HttpGet(url)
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
    local libChunk = fetch(LIB_URL, "Library.lua", "=FrutuosoHUB")
    Library = libChunk()
end

local function loadUIKit()
    local src = fetch(UIKIT_URL, "UIKit.luau", "=FrutuosoUIKit")
    local UIKit = src()
    assert(type(UIKit) == "table" and type(UIKit.new) == "function", "FrutuosoUIKit: módulo inválido")
    return UIKit
end

local UIKit = loadUIKit()
local UI = UIKit.new(Library)
local Fmt = UI.Fmt

--// ===================== JANELA =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "UIKit Demo",
    Size = UDim2.fromOffset(680, 600),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("UIKit " .. tostring(UIKit.Version))

local Tab = Window:AddTab("UIKit", "layout-dashboard")
local Display = Tab:AddLeftGroupbox("Display Kit", "layout-dashboard")
local Lists = Tab:AddRightGroupbox("Lists & Actions", "list")

--// ===================== COLUNA ESQUERDA =====================
local card = UI.ProgressCard(Display, { Title = "Active", Right = "—", Progress = 0 })
local tiles = UI.Tiles(Display, {
    Columns = 3,
    Items = {
        { Key = "daily", Label = "Daily", Value = "0" },
        { Key = "weekly", Label = "Weekly", Value = "0" },
        { Key = "claimed", Label = "Claimed", Value = "0" },
    },
})
local rowCrystals = UI.Row(Display, { Label = "Crystals", Value = "0" })
local rowGold = UI.Row(Display, { Label = "Gold", Value = "0", Tone = "Gold" })
local rowPity = UI.Row(Display, { Label = "Pity", Value = "" })
local chips = UI.Chips(Display, { Empty = "no chips" })
local badge = UI.Badge(Display, { Text = "stopped", Tone = "Neutral" })
local footer = UI.Footer(Display, {
    Items = {
        { Icon = "check", Text = "Completed: 0" },
        { Icon = "clock", Text = "New offer in: 0s" },
    },
})
Display:AddToggle("DemoToggle", {
    Text = "Native Toggle",
    Default = false,
    Callback = function(value)
        badge:Set(value and "running" or "stopped", value and "Success" or "Neutral")
    end,
})

--// ===================== COLUNA DIREITA =====================
UI.Caption(Lists, "Offers")
local list = UI.ValueList(Lists, { Empty = "No offers" })
local buttons = UI.ButtonRow(Lists, {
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

--// ===================== TICKER (1 s) =====================
local stop = false
getgenv().FrutuosoUIKitDemoStop = function()
    stop = true
end

task.spawn(function()
    local tick = 0
    while not stop and not Library.Unloaded and Display and not Display.Destroyed do
        tick += 1
        local bags = { "Ash Relic I", "Murk Relic I", "Gloom Relic I", "Rift Relic I", "Abyss Relic I" }
        local offers = {}
        local offerCount = (tick % 4) + 1 -- 1..4 itens (testa o pool)
        for i = 1, offerCount do
            offers[i] = {
                Name = bags[((tick + i) % #bags) + 1],
                Value = Fmt.Num((tick * 137 + i * 250) % 8000 + 80) .. " g",
                Dim = i == offerCount and (tick % 3 == 0),
                Tag = i == offerCount and (tick % 3 == 0) and "[bought]" or nil,
            }
        end
        list:SetItems(offers)

        local progress = (tick * 3) % 41
        card:Set((tick % 2 == 0) and "Active · Bandit" or "Active · Redmane", progress, 40)

        tiles:Set("daily", tostring(tick % 5))
        tiles:Set("weekly", tostring(tick % 3), tick % 3 == 0 and "Warning" or "Neutral")
        tiles:Set("claimed", Fmt.Num(tick * 12))

        rowCrystals:SetValue(tostring(tick % 7))
        rowGold:SetValue(Fmt.Num(tick * 1234567))
        chips:SetItems({
            { Text = "L", Value = tostring(80 - (tick % 20)), Tone = "Warning" },
            { Text = "M", Value = tostring(tick % 500), Tone = "Danger" },
            { Text = "Pity", Value = Fmt.Percent((tick % 10) / 10) },
        })
        badge:Set((tick % 2 == 0) and "manual" or "auto claiming", (tick % 2 == 0) and "Neutral" or "Success")
        footer:Set(1, "Completed: " .. tostring(tick % 900))
        footer:Set(2, "New offer in: " .. Fmt.Time(600 - tick))

        task.wait(1)
    end
    pcall(function()
        UI:Destroy()
    end)
end)

print("[Frutuoso UIKit] demo loaded")
