--[[
    Frutuoso HUB — Example script (Alexandria-parity demo)
    =====================================================================
    Reproduces the reference pages: Home, Automation, Quests, Shop,
    Teleport, Settings, Discord.
    Load from GitHub after uploading:
        local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/<user>/FrutuosoHUB/main/Library.lua"))()
]]
local LIB_URL = "https://raw.githubusercontent.com/YOUR_USER/FrutuosoHUB/main/Library.lua"

local Library
do
    -- Unload any previous Frutuoso HUB instance before loading a new one
    local PrevGetter = rawget(getgenv(), "FrutuosoGetLibrary")
    if type(PrevGetter) == "function" then
        local Prev = PrevGetter()
        if type(Prev) == "table" and type(Prev.Unload) == "function" then
            pcall(function()
                Prev:Unload()
            end)
        end
    end
    local ok, source = pcall(function()
        return game:HttpGet(LIB_URL)
    end)
    if ok and typeof(source) == "string" and #source > 1000 and not source:find("^404") then
        local chunk, err = loadstring(source, "=FrutuosoHUB")
        if chunk then
            local okRun, result = pcall(chunk)
            if okRun then
                Library = result
            else
                warn("[Frutuoso HUB] load runtime error: " .. tostring(result))
            end
        else
            warn("[Frutuoso HUB] compile error: " .. tostring(err))
        end
    end
    if not Library and typeof(readfile) == "function" then
        local localSource = readfile("FrutuosoHUB/Library.lua")
        Library = loadstring(localSource, "=FrutuosoHUB")()
    end
    assert(Library, "[Frutuoso HUB] could not load the library")
end

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local Window = Library:CreateWindow({
    -- Marca "Frutuoso": wordmark enviado ao Roblox (asset 98507253428744, 1023x341).
    -- Sem asset, use Logo = "frutuoso" para o monograma desenhado.
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "Blade Odyssey",
    Size = UDim2.fromOffset(940, 560),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})

Window:SetVersion("Build: 0.1")

--// ============================ HOME ============================
Window:AddHomeTab({
    Username = LocalPlayer.DisplayName,
    GameName = "Blade Odyssey",
    Creator = "TaleSun Studios",
    Links = {
        { Title = "Community", Url = "discord.gg/synapsex", Icon = "message-circle" },
        { Title = "Website", Url = "getalexandria.xyz", Icon = "globe" },
    },
})

--// ========================= AUTOMATION =========================
local Automation = Window:AddTab("Automation", "swords")

local MobsBox = Automation:AddLeftGroupbox("Auto Farm Mobs", "crosshair")
MobsBox:AddToggle("AutoFarmMobs", { Text = "Auto Farm Mobs", Default = false })
MobsBox:AddDropdown("MobTarget", { Text = "Mobs", Values = { "---" }, Default = 1, Searchable = true })
MobsBox:AddButton({ Text = "Refresh Mobs", Func = function() end })
MobsBox:AddDropdown("MobPosition", {
    Text = "Position",
    Values = { "Behind", "Front", "Above", "Below", "Orbit" },
    Default = 1,
})
MobsBox:AddSlider("MobDistance", { Text = "Distance", Default = 5, Min = 0, Max = 50, Rounding = 0 })
MobsBox:AddSlider("MobHeight", { Text = "Height", Default = 0, Min = -50, Max = 50, Rounding = 0 })

local BossesBox = Automation:AddLeftGroupbox("Auto Farm Bosses", "crown")
BossesBox:AddToggle("AutoFarmBosses", { Text = "Auto Farm Bosses", Default = false })
BossesBox:AddDropdown("BossTarget", { Text = "Bosses", Values = { "---" }, Default = 1, Searchable = true })
BossesBox:AddButton({ Text = "Refresh Bosses", Func = function() end })

local CombatBox = Automation:AddRightGroupbox("Combat", "swords")
CombatBox:AddToggle("AutoM1", { Text = "Auto M1", Default = true })
CombatBox:AddSlider("M1Delay", { Text = "M1 Delay", Default = 0, Min = 0, Max = 5, Rounding = 1, Suffix = "s" })
CombatBox:AddToggle("AutoEquipWeapon", { Text = "Auto Equip Weapon", Default = false })
CombatBox:AddDropdown("WeaponSelect", { Text = "Weapon", Values = { "---" }, Default = 1, Searchable = true })
CombatBox:AddButton({ Text = "Refresh Weapons", Func = function() end })
CombatBox:AddToggle("OnlyM1Fighting", { Text = "Only M1 When Fighting", Default = true })
CombatBox:AddToggle("AutoSkills", { Text = "Auto Skills", Default = false })
CombatBox:AddDropdown("SkillsSelect", { Text = "Skills", Values = { "---" }, Default = 1, Multi = true, Searchable = true })
CombatBox:AddButton({ Text = "Refresh Skills", Func = function() end })

local StatsBox = Automation:AddRightGroupbox("Auto Stats", "bar-chart-3")
StatsBox:AddToggle("AutoStats", { Text = "Auto Stats", Default = false })
StatsBox:AddDropdown("StatsSelect", { Text = "Stats", Values = { "---" }, Default = 1 })

local RushBox = Automation:AddRightGroupbox("Auto Boss Rush", "skull")
RushBox:AddToggle("AutoBossRush", { Text = "Auto Boss Rush", Default = false })
RushBox:AddDropdown("BossRushDifficulty", {
    Text = "Difficulty",
    Values = { "Easy", "Medium", "Hard", "Extreme" },
    Default = 1,
})

--// =========================== QUESTS ============================
local Quests = Window:AddTab("Quests", "scroll")
local QuestsBox = Quests:AddLeftGroupbox("Quests", "scroll")
QuestsBox:AddToggle("AutoQuests", { Text = "Auto Do Quests", Default = false })
QuestsBox:AddDropdown("QuestSelect", { Text = "Quests", Values = { "---" }, Default = 1 })
QuestsBox:AddToggle("AutoBattlePass", { Text = "Auto Farm Battle Pass Quests", Default = false })
QuestsBox:AddToggle("TakeQuests", { Text = "Take & Complete Quests", Default = true })
QuestsBox:AddDropdown("BountySelect", {
    Text = "Bounties",
    Values = { "Bandit", "Caveman", "Desert Statue", "Fallen Angel", "Ice Knight", "Pirate", "Redmane", "Titan" },
    Default = 1,
    Multi = true,
    Searchable = true,
})
QuestsBox:AddToggle("AutoCollect", { Text = "Auto Collect", Default = false })
QuestsBox:AddDropdown("ItemSelect", { Text = "Items", Values = { "---" }, Default = 1, Multi = true, Searchable = true })
QuestsBox:AddToggle("AutoFish", { Text = "Auto Fish", Default = false })
QuestsBox:AddSlider("CastEvery", { Text = "Cast Every (seconds)", Default = 20, Min = 1, Max = 60, Rounding = 0 })

local QuestsRight = Quests:AddRightGroupbox("Status", "activity")
QuestsRight:AddToggle("AutoRollRace", { Text = "Auto Roll Race", Default = false })
QuestsRight:AddDropdown("RaceStopOn", { Text = "Stop On", Values = { "---" }, Default = 1, Multi = true })
QuestsRight:AddLabel("Idle")

--// ============================ SHOP =============================
local Shop = Window:AddTab("Shop", "shopping-cart")
local ShopBox = Shop:AddLeftGroupbox("Merchant", "shopping-cart")
ShopBox:AddToggle("AutoBuy", { Text = "Auto Buy", Default = false })
ShopBox:AddDropdown("MerchantSelect", {
    Text = "Merchant",
    Values = { "---", "Alchemist", "Abyss Merchant", "Dungeon Merchant", "Fruit Merchant" },
    Default = 1,
})
ShopBox:AddToggle("SkipOwned", { Text = "Skip Items I Own", Default = true })

--// =========================== CRAFTING ===========================
local Crafting = Window:AddCraftingPage({
    Name = "Crafting",
    Icon = "hammer",
    Items = {
        {
            Name = "Lâmina Sombria",
            Needed = 1,
            Materials = {
                { Name = "Lingote de ferro", Have = 8, Need = 10 },
                { Name = "Cristal sombrio", Have = 2, Need = 4 },
                { Name = "Couro reforçado", Have = 2, Need = 2 },
            },
        },
        {
            Name = "Armadura de Ferro",
            Needed = 1,
            Materials = {
                { Name = "Lingote de ferro", Have = 2, Need = 6 },
                { Name = "Couro reforçado", Have = 2, Need = 2 },
            },
        },
        {
            Name = "Anel do Vazio",
            Needed = 1,
            Materials = {
                { Name = "Cristal sombrio", Have = 4, Need = 4 },
                { Name = "Pó estelar", Have = 2, Need = 2 },
            },
        },
        {
            Name = "Poção de Vigor",
            Needed = 1,
            Materials = {
                { Name = "Erva lunar", Have = 0, Need = 5 },
                { Name = "Frasco vazio", Have = 0, Need = 2 },
            },
        },
    },
})

--// ========================== TELEPORT ===========================
local Teleport = Window:AddTab("Teleport", "map-pin")
local TeleportBox = Teleport:AddLeftGroupbox("Teleport", "map-pin")
TeleportBox:AddDropdown("IslandSelect", {
    Text = "Island",
    Values = {
        "Ancient Tree",
        "Bounty Board",
        "Floating Village",
        "Mushroom Village",
        "Neon Oasis",
        "Red Valley",
        "Rush Altar",
        "Shadow Realm",
        "Shiganshina District",
        "Skull Island",
    },
    Default = 1,
    Searchable = true,
})
TeleportBox:AddButton({ Text = "Teleport", Func = function() end })

--// ========================== SETTINGS ===========================
local Settings = Window:AddTab("Settings", "settings")

local MenuBox = Settings:AddLeftGroupbox("Menu", "monitor")
MenuBox:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", {
    Default = "RightControl",
    NoUI = true,
    Text = "Toggle UI",
    Mode = "Hold",
})
MenuBox:AddToggle("AlwaysOnTop", {
    Text = "Always On Top",
    Default = false,
    Callback = function(Value)
        Window:SetAlwaysOnTop(Value == true)
    end,
})
MenuBox:AddButton({
    Text = "Unload",
    Risky = true,
    Func = function()
        Library:Unload()
    end,
})

local InterfaceBox = Settings:AddLeftGroupbox("Interface", "monitor")
local SizeLabel = InterfaceBox:AddLabel("Size: — | Pos: —")
local function RefreshSizeLabel()
    local Frame = Window.MainFrame
    if not Frame then
        return
    end
    local Abs, Size = Frame.AbsolutePosition, Frame.AbsoluteSize
    pcall(function()
        SizeLabel:SetText(
            string.format(
                "Size: %d, %d | Pos: %d, %d",
                math.floor(Size.X / Library.DPIScale + 0.5),
                math.floor(Size.Y / Library.DPIScale + 0.5),
                math.floor(Abs.X + 0.5),
                math.floor(Abs.Y + 0.5)
            )
        )
    end)
end
InterfaceBox:AddButton({
    Text = "Copy size & position",
    Func = function()
        local Frame = Window.MainFrame
        if Frame and setclipboard then
            setclipboard(string.format("%d, %d", math.floor(Frame.AbsoluteSize.X), math.floor(Frame.AbsoluteSize.Y)))
        end
    end,
})
InterfaceBox:AddToggle("ToggleButton", {
    Text = "Toggle Button",
    Default = true,
    Callback = function(Value)
        Library:SetToggleButtonVisible(Value == true)
    end,
})
InterfaceBox:AddDropdown("ToggleButtonMode", {
    Text = "Toggle Button Mode",
    Values = { "For Mobile & Mac Only", "Both Mobile & PC" },
    Default = 1,
})
InterfaceBox:AddToggle("DisplayIsland", {
    Text = "Display Island",
    Default = true,
    Callback = function(Value)
        Library:SetIslandEnabled(Value == true)
    end,
})
--// Conta ponteiros pressionados (mouse/toque) para o UI Scale só aplicar ao soltar
local UserInputService = game:GetService("UserInputService")
Library._PointersDown = 0
if not Library._PointerTrackerConn then
    Library._PointerTrackerConn = UserInputService.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Library._PointersDown = (Library._PointersDown or 0) + 1
        end
    end)
    UserInputService.InputEnded:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Library._PointersDown = math.max(0, (Library._PointersDown or 1) - 1)
            --// soltou o botão: aplica o tamanho pendente do UI Scale
            if Library._PendingUIScale ~= nil then
                local Pending = Library._PendingUIScale
                Library._PendingUIScale = nil
                Library:SetUserScale(Pending)
            end
        end
    end)
end

InterfaceBox:AddSlider("UIScale", {
    Text = "UI Scale",
    Default = 100,
    Min = 50,
    Max = 150,
    Rounding = 0,
    Suffix = "%",
    FormatDisplayValue = function(slider, value)
        local ScreenPct = math.floor(Library:GetAdaptiveScale() * 100 + 0.5)
        return string.format("%d%% (screen: %d%%)", value, ScreenPct)
    end,
    Callback = function(Value)
        --// enquanto segura/arrasta só guarda o valor; aplica o tamanho quando soltar o botão
        if (Library._PointersDown or 0) > 0 then
            Library._PendingUIScale = Value
            return
        end
        Library._PendingUIScale = nil
        Library:SetUserScale(Value)
    end,
})
InterfaceBox:AddToggle("AdaptiveSize", {
    Text = "Adaptive Size",
    Default = true,
    Callback = function(Value)
        Library:SetAdaptiveSize(Value == true)
        pcall(function()
            Library.Options.UIScale:Display()
        end)
    end,
})
InterfaceBox:AddDropdown("WeatherSelect", {
    Text = "Weather",
    Values = Library:GetWeatherTypes(),
    Default = 2,
    Callback = function(Value)
        Library:SetWeather(Value)
    end,
})
InterfaceBox:AddDropdown("WeatherModeSelect", {
    Text = "Weather Mode",
    Values = Library:GetWeatherModes(),
    Default = 1,
    Callback = function(Value)
        Library:SetWeatherMode(Value)
    end,
})
InterfaceBox:AddToggle("BackgroundDim", {
    Text = "Background Dim",
    Default = false,
    Callback = function(Value)
        Library:SetBackgroundDim(Value == true, Library.BackgroundDimAmount)
    end,
})
InterfaceBox:AddSlider("DimAmount", {
    Text = "Dim Amount",
    Default = 50,
    Min = 0,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
    Callback = function(Value)
        Library:SetBackgroundDim(Library.BackgroundDim, Value / 100)
    end,
})

local ThemingBox = Settings:AddLeftGroupbox("Theming", "paintbrush")
local function BindThemeColor(LabelText, SchemeKey, PickerIdx)
    local Row = ThemingBox:AddLabel(LabelText)
    Row:AddColorPicker(PickerIdx, {
        Default = Library.Scheme[SchemeKey],
        Title = LabelText,
        Callback = function(Color)
            Library.Scheme[SchemeKey] = Color
            --// mantem o ColorPicker do ThemeManager (Options[SchemeKey]) em sincronia:
            --// e dele que o Exportar tema / Salvar tema leem as cores atuais
            local SchemeOption = Library.Options[SchemeKey]
            if SchemeOption and SchemeOption ~= Library.Options[PickerIdx] and SchemeOption.SetValueRGB then
                SchemeOption:SetValueRGB(Color)
            end
            Library:UpdateColorsUsingRegistry()
        end,
    })
end
BindThemeColor("Accent", "AccentColor", "AccentPicker")
BindThemeColor("Backgrounds", "BackgroundColor", "BackgroundPicker")
BindThemeColor("Main Backgrounds", "MainColor", "MainPicker")
BindThemeColor("Outline", "OutlineColor", "OutlinePicker")
BindThemeColor("Text Color", "FontColor", "FontPicker")

--// Themes + Configuration (bundled addons)
local ThemeManager = Library.ThemeManager
local SaveManager = Library.SaveManager
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("FrutuosoHUB")
SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
SaveManager:BuildConfigSection(Settings)
ThemeManager:ApplyToTab(Settings)

--// =========================== DISCORD ===========================
Window:AddDiscordTab({
    Title = "Ouroboros",
    Invite = "discord.gg/synapsex",
    Website = "getalexandria.xyz",
    Online = "7.3K online",
    Members = "46.6K members",
    Description = "Updates, support and new releases all land in the server first.",
})

--// Start state
if Library.Tabs.Home then
    Library.Tabs.Home:SetSelected(true)
end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetWeather("Snow")
Library:SetIslandEnabled(true)
Library:SetToggleButtonVisible(true)

task.spawn(function()
    while not Library.Unloaded do
        pcall(RefreshSizeLabel)
        task.wait(0.5)
    end
end)
RefreshSizeLabel()

print("[Frutuoso HUB] example loaded")
