-- [[ Frutuoso HUB - Minefinity ]]
-- Official Minefinity script (PlaceId 120657257260499) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm - Teleport - Status - Config
-- Headless control: ScreenGui FrutuosoMinefinityState > BindableFunction FrutuosoMinefinityControl
--   Status - Configure - Start - Stop - Fire - Unload
-- Validated live (see docs/minefinity-notes.md): teleports, camera + VirtualInputManager mining,
-- Sell menu flow (F prompt -> MoveAll -> Sell), BuyLevels (1 level per call, Economy.levelCost),
-- RedeemCode (Minefinity / MerryMinemas / XMAS). Debug events and forged Dig packets are blocked.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local VirtualInputManager = game:GetService("VirtualInputManager")
local P = Players.LocalPlayer

local PLACE_ID = 120657257260499
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/minefinity.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoMinefinityState")
        if state then
            local c = state:FindFirstChild("FrutuosoMinefinityControl")
            if c then pcall(function() c:Invoke("Unload") end) end
            if state.Parent then pcall(function() state:Destroy() end) end
        end
    end
    local getter = rawget(getgenv(), "FrutuosoGetLibrary")
    if type(getter) == "function" then
        pcall(function()
            local lib = getter()
            if lib and lib.Unload then lib:Unload() end
        end)
    end
end
unloadPrevious()
task.wait(0.5)

--// ===================== LOADS THE FRUTUOSO HUB =====================
local WORKER_BASE = "https://frutuoso-keys.frutuosohub.workers.dev"
local function fetchRemoteSource(urls, minBytes)
    local lastErr = "no source tried"
    for _, url in ipairs(urls or {}) do
        local sep = url:find("?", 1, true) and "&" or "?"
        for attempt = 1, 2 do
            local okGet, fetched = pcall(function() return game:HttpGet(url .. sep .. "t=" .. os.time()) end)
            if okGet and type(fetched) == "string" and #fetched >= minBytes and not fetched:find("^404") then
                return fetched
            end
            local gotBytes = (okGet and type(fetched) == "string") and #fetched or 0
            local why = okGet and (type(fetched) == "string" and "rejected" or "not a string") or "error"
            lastErr = url .. " (" .. tostring(gotBytes) .. " bytes, " .. why .. ")"
            if attempt < 2 then task.wait(0.4 * attempt) end
        end
    end
    return nil, lastErr
end

local LIB_URLS = {
    WORKER_BASE .. "/dl/Library.lua",
    "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua",
}
local librarySource, libFetchErr = fetchRemoteSource(LIB_URLS, 700000)
if not librarySource and typeof(readfile) == "function" then
    local okRead, localSource = pcall(function() return readfile("FrutuosoHUB/Library.lua") end)
    if okRead and type(localSource) == "string" and #localSource >= 700000 then
        librarySource = localSource
    else
        libFetchErr = tostring(libFetchErr) .. "; readfile FrutuosoHUB/Library.lua: " .. tostring((okRead and type(localSource) == "string") and (#localSource .. " bytes") or "failed")
    end
end
assert(librarySource, "[Frutuoso HUB] failed to load the Library (last source: " .. tostring(libFetchErr) .. ")")
local libFn, libErr = loadstring(librarySource, "=FrutuosoHUB")
assert(libFn, "Failed to compile Frutuoso HUB: " .. tostring(libErr))
local Library = libFn()
assert(Library and Library.CreateWindow, "Frutuoso HUB did not load")

local UIKIT_URLS = {
    WORKER_BASE .. "/dl/games/ui_kit.lua",
    "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/UIKit.luau",
}
local function loadUIKit()
    local source, fetchErr = fetchRemoteSource(UIKIT_URLS, 60000)
    if not source and typeof(readfile) == "function" then
        local okRead, localSource = pcall(function() return readfile("FrutuosoHUB/UIKit.luau") end)
        if okRead and type(localSource) == "string" and #localSource >= 60000 then
            source = localSource
        else
            fetchErr = tostring(fetchErr) .. "; readfile FrutuosoHUB/UIKit.luau: " .. tostring((okRead and type(localSource) == "string") and (#localSource .. " bytes") or "failed")
        end
    end
    assert(source, "FrutuosoUIKit: could not load UIKit.luau (last source: " .. tostring(fetchErr) .. ")")
    local fn, err = loadstring(source, "=FrutuosoUIKit")
    assert(fn, "FrutuosoUIKit: " .. tostring(err))
    local UIKit = fn()
    assert(type(UIKit) == "table" and type(UIKit.new) == "function", "FrutuosoUIKit: invalid module")
    return UIKit
end
local UIKit = loadUIKit()
local UI = UIKit.new(Library)

--// ===================== STATE =====================
local S = {
    alive = true,
    placeId = game.PlaceId,
    autoMine = false,
    autoSell = false,
    autoLevels = false,
    sellInterval = 45,
    keepCash = 0,
    mining = false,
    holding = false,
    sellInProgress = false,
    warping = false,
    redeeming = false,
    camSaved = false,
    camOldType = nil,
    uiHiddenByUs = false,
    uiUserOpened = false,
    hideAt = 0,
    clickX = 0,
    clickY = 0,
    phase = "idle",
    message = "",
    targets = 0,
    sales = 0,
    cashGain = 0,
    levelsBought = 0,
    lastSell = 0,
    lastCodes = 0,
    lastLevelBuy = 0,
    prefsFile = "FrutuosoMinefinity/prefs.json",
    connections = {},
}

local PREF_KEYS = { "autoMine", "autoSell", "autoLevels", "sellInterval", "keepCash" }
local CODES = { "Minefinity", "MerryMinemas", "XMAS" }
local RX = {}
local ui = {}
local Window -- assigned after CreateWindow
local Economy, Net

do
    local shared = RS:FindFirstChild("Shared")
    if shared then
        local ok, mod = pcall(require, shared:FindFirstChild("Network") and shared.Network:FindFirstChild("Client") or nil)
        if ok and type(mod) == "table" then Net = mod end
        local ok2, mod2 = pcall(require, shared:FindFirstChild("Economy") or nil)
        if ok2 and type(mod2) == "table" then Economy = mod2 end
    end
end

--// ===================== PREFS =====================
RX.savePrefs = function()
    if type(writefile) ~= "function" then return end
    local data = {}
    for _, k in ipairs(PREF_KEYS) do
        data[k] = S[k]
    end
    local ok, encoded = pcall(function() return game:GetService("HttpService"):JSONEncode(data) end)
    if ok and type(encoded) == "string" then pcall(function() writefile(S.prefsFile, encoded) end) end
end

RX.loadPrefs = function()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local okf, exists = pcall(function() return isfile(S.prefsFile) end)
    if not okf or not exists then return end
    local okr, raw = pcall(function() return readfile(S.prefsFile) end)
    if not okr or type(raw) ~= "string" or #raw < 2 then return end
    local okd, data = pcall(function() return game:GetService("HttpService"):JSONDecode(raw) end)
    if not okd or type(data) ~= "table" then return end
    for _, k in ipairs(PREF_KEYS) do
        if type(data[k]) == type(S[k]) then
            S[k] = data[k]
        end
    end
    S.sellInterval = math.clamp(tonumber(S.sellInterval) or 45, 15, 240)
    S.keepCash = math.max(tonumber(S.keepCash) or 0, 0)
end

--// ===================== HELPERS =====================
RX.char = function()
    local ch = P.Character
    if not ch then return nil end
    return ch, ch:FindFirstChild("HumanoidRootPart"), ch:FindFirstChildOfClass("Humanoid")
end

RX.pos = function()
    local _, root = RX.char()
    return root and root.Position or nil
end

RX.fireNet = function(name, ...)
    if not Net or not Net[name] then return false end
    local ev = Net[name]
    if type(ev) ~= "table" or type(ev.fire) ~= "function" then return false end
    local args = { ... }
    local ok = pcall(function() ev.fire(table.unpack(args)) end)
    return ok
end

RX.money = function(v)
    if type(v) == "number" then return v end
    local s = tostring(v or ""):gsub("[^%d%.%-]", "")
    return tonumber(s) or 0
end

RX.stats = function()
    local ls = P:FindFirstChild("leaderstats")
    local out = { cash = 0, cashText = "$0.00", gems = 0, level = 1, prestige = 0 }
    if not ls then return out end
    local c = ls:FindFirstChild("Cash")
    if c then out.cashText = tostring(c.Value); out.cash = RX.money(c.Value) end
    local g = ls:FindFirstChild("Gems")
    if g then out.gems = tonumber(g.Value) or 0 end
    local l = ls:FindFirstChild("Level")
    if l then out.level = tonumber(l.Value) or 1 end
    local p = ls:FindFirstChild("Prestige")
    if p then out.prestige = tonumber(p.Value) or 0 end
    return out
end

RX.resetText = function()
    local pg = P:FindFirstChild("PlayerGui")
    if not pg then return "—" end
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("TextLabel") then
            local ok, t = pcall(function() return d.Text end)
            if ok and type(t) == "string" and t:find("^Reset%s+") then
                return (t:gsub("^Reset%s+", ""))
            end
        end
    end
    return "—"
end

RX.minePart = function()
    local mine = workspace:FindFirstChild("Mine")
    return mine and mine:FindFirstChild("Mine") or nil
end

RX.inMineArea = function()
    local part = RX.minePart()
    local pos = RX.pos()
    if not part or not pos then return false end
    local o = part.Position - part.Size / 2
    return pos.X >= o.X and pos.X <= o.X + part.Size.X
        and pos.Z >= o.Z and pos.Z <= o.Z + part.Size.Z
        and pos.Y >= o.Y - 8 and pos.Y <= o.Y + part.Size.Y + 50
end

RX.areaName = function()
    local pos = RX.pos()
    if not pos then return "—" end
    if RX.inMineArea() then return "Mine" end
    local spots = { Sell = Vector3.new(-72, 3, -46), Enchant = Vector3.new(-72, 3, -90), Spawn = Vector3.new(-136, 3, -52) }
    for name, p in pairs(spots) do
        if (pos - p).Magnitude < 12 then return name end
    end
    return "Hub"
end

RX.sellPrompt = function()
    local hub = workspace:FindFirstChild("Hub")
    local spot = hub and hub:FindFirstChild("SellSpot")
    return spot and spot:FindFirstChildWhichIsA("ProximityPrompt") or nil
end

RX.findSellButtons = function()
    local pg = P:FindFirstChild("PlayerGui")
    if not pg then return nil end
    local moveBtn, sellBtn, closeBtn
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("GuiObject") and d.Visible then
            if d:IsA("TextButton") and d.Text == "Sell" then
                sellBtn = d
            elseif d:IsA("ImageButton") and d.Name == "MoveAll" then
                moveBtn = d
            elseif d:IsA("ImageButton") and d.Name == "Close" and d:FindFirstAncestorOfClass("ScreenGui") == pg.Game then
                closeBtn = d
            end
        end
    end
    return moveBtn, sellBtn, closeBtn
end

RX.fireButton = function(btn)
    if not btn then return false end
    if type(firesignal) == "function" then
        local ok = pcall(function() firesignal(btn.Activated) end)
        if ok then return true end
    end
    local cam = workspace.CurrentCamera
    if not cam then return false end
    local ap, sz = btn.AbsolutePosition, btn.AbsoluteSize
    local x, y = math.floor(ap.X + sz.X * 0.5), math.floor(ap.Y + sz.Y * 0.5)
    local ok = pcall(function() VirtualInputManager:SendMouseButtonEvent(x, y, 0, true, P.PlayerGui, 1) end)
    task.wait(0.08)
    pcall(function() VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, P.PlayerGui, 1) end)
    return ok
end

RX.closeGameMenus = function()
    local pg = P:FindFirstChild("PlayerGui")
    if not pg then return end
    for _, d in ipairs(pg:GetDescendants()) do
        if d:IsA("ImageButton") and d.Name == "Close" and d.Visible and d:FindFirstAncestorOfClass("ScreenGui") == pg.Game then
            pcall(function() firesignal(d.Activated) end)
        end
    end
    RX.fireNet("CloseSellBox")
end

--// ===================== CAMERA / CLICK =====================
RX.centerCovered = function()
    local cam = workspace.CurrentCamera
    if not cam then return false end
    if Library and Library.Toggled == false then return false end
    local vp = cam.ViewportSize
    local cx, cy = vp.X * 0.5, vp.Y * 0.5
    local frame = Window and Window.MainFrame
    if frame then
        local ok, ap, sz = pcall(function() return frame.AbsolutePosition, frame.AbsoluteSize end)
        if ok and ap and sz then
            if cx >= ap.X and cx <= ap.X + sz.X and cy >= ap.Y and cy <= ap.Y + sz.Y then
                return true
            end
        end
    end
    return false
end

RX.hideUIForClick = function()
    if Library and type(Library.Toggle) == "function" then
        if Library.Toggled ~= false then pcall(function() Library:Toggle(false) end) end
        if Library.Toggled == false then
            S.uiHiddenByUs = true
            S.hideAt = os.clock()
        end
        return
    end
    S.uiHiddenByUs = true
    S.hideAt = os.clock()
end

RX.restoreUI = function()
    if S.uiHiddenByUs then
        S.uiHiddenByUs = false
        if Library and type(Library.Toggle) == "function" then
            pcall(function() Library:Toggle(true) end)
        end
    end
end

RX.releaseClick = function()
    if S.holding then
        S.holding = false
        local x, y = S.clickX, S.clickY
        local pg = P:FindFirstChild("PlayerGui")
        pcall(function() VirtualInputManager:SendMouseButtonEvent(x, y, 0, false, pg, 1) end)
    end
end

RX.restoreCamera = function()
    if S.camSaved then
        local cam = workspace.CurrentCamera
        if cam and S.camOldType then pcall(function() cam.CameraType = S.camOldType end) end
        S.camSaved = false
    end
end

RX.stopMining = function()
    RX.releaseClick()
    RX.restoreCamera()
    RX.restoreUI()
    S.uiUserOpened = false
    if S.mining then S.mining = false end
end

--// ===================== MINE =====================
RX.findMineTarget = function()
    local pos = RX.pos()
    if not pos then return nil end
    local head = pos + Vector3.new(0, 4.5, 0)
    local folder = workspace:FindFirstChild("MineCollision")
    if not folder then return nil end
    local fallback, best, bestScore
    for _, c in ipairs(folder:GetChildren()) do
        local p = c.Position
        if p.Y > -9000 then
            local delta = p - pos
            local dxz = math.sqrt(delta.X * delta.X + delta.Z * delta.Z)
            local dist = (p - head).Magnitude
            if dist >= 3 and dist <= 16.5 then
                if dxz >= 3.5 then
                    if not best or dist < bestScore then
                        best = p
                        bestScore = dist
                    end
                elseif not fallback or dist < fallback.d then
                    fallback = { p = p, d = dist }
                end
            end
        end
    end
    if best then return best end
    return fallback and fallback.p or nil
end

RX.goMine = function()
    if S.warping or not S.alive then return false end
    S.warping = true
    S.phase = "travel"
    S.message = "Going to Mine"
    RX.stopMining()
    RX.fireNet("Teleport", "Mine")
    for _ = 1, 45 do
        task.wait(0.1)
        local pos = RX.pos()
        if pos and (pos - Vector3.new(-136, 3, 3)).Magnitude < 14 then break end
    end
    task.wait(0.25)
    local _, _, hum = RX.char()
    if hum then hum:MoveTo(Vector3.new(-136, 2, 34)) end
    for _ = 1, 60 do
        task.wait(0.1)
        local pos = RX.pos()
        if pos and RX.inMineArea() and pos.Z >= 25 then break end
    end
    S.warping = false
    S.phase = "idle"
    return true
end

RX.mineTick = function()
    if not S.autoMine or S.sellInProgress or S.warping or not S.alive then return end
    if not RX.inMineArea() then
        RX.stopMining()
        task.spawn(function() pcall(RX.goMine) end)
        return
    end
    local _, root = RX.char()
    if not root then RX.stopMining(); return end
    local target = RX.findMineTarget()
    if not target then
        RX.releaseClick()
        S.targets = 0
        S.phase = "wait"
        S.message = "No blocks in reach"
        return
    end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local uiOpenNow = Library and Library.Toggled ~= false
    if S.uiHiddenByUs and uiOpenNow then
        S.uiUserOpened = true
        RX.releaseClick()
        S.phase = "ui"
        S.message = "Close UI to resume"
        return
    end
    if S.uiUserOpened then
        if uiOpenNow then
            RX.releaseClick()
            S.phase = "ui"
            S.message = "Close UI to resume"
            return
        end
        S.uiUserOpened = false
        S.hideAt = os.clock()
    end
    if RX.centerCovered() then
        if not S.uiHiddenByUs then
            RX.hideUIForClick()
            RX.releaseClick()
            S.phase = "ui"
            S.message = "Hiding UI"
            return
        end
    end
    if S.uiHiddenByUs and os.clock() - (S.hideAt or 0) < 0.6 then
        RX.releaseClick()
        S.phase = "ui"
        S.message = "Hiding UI"
        return
    end
    if not S.camSaved then
        S.camOldType = cam.CameraType
        S.camSaved = true
    end
    local head = root.Position + Vector3.new(0, 4.5, 0)
    cam.CameraType = Enum.CameraType.Scriptable
    cam.CFrame = CFrame.lookAt(head, target)
    local vp = cam.ViewportSize
    S.clickX = math.floor(vp.X * 0.5)
    S.clickY = math.floor(vp.Y * 0.5)
    if not S.holding then
        local pg = P:FindFirstChild("PlayerGui")
        local ok = pcall(function()
            VirtualInputManager:SendMouseButtonEvent(S.clickX, S.clickY, 0, true, pg, 1)
        end)
        if ok then S.holding = true end
    end
    S.mining = true
    S.targets = 1
    S.phase = "mining"
    S.message = "Mining"
end

--// ===================== SELL =====================
RX.openSellMenu = function()
    local prompt = RX.sellPrompt()
    if not prompt or not prompt.Enabled then return false, "no prompt" end
    for attempt = 1, 3 do
        local ok = pcall(function()
            VirtualInputManager:SendKeyEvent(true, Enum.KeyCode.F, false, P.PlayerGui)
        end)
        if ok then
            task.wait(0.16)
            pcall(function()
                VirtualInputManager:SendKeyEvent(false, Enum.KeyCode.F, false, P.PlayerGui)
            end)
        end
        for _ = 1, 12 do
            task.wait(0.1)
            local moveBtn, sellBtn = RX.findSellButtons()
            if moveBtn and sellBtn then return true, moveBtn, sellBtn end
        end
        task.wait(0.15)
    end
    return false, "menu did not open"
end

RX.sellNow = function()
    if S.sellInProgress or S.warping or not S.alive then return false end
    S.sellInProgress = true
    local wasMining = S.autoMine
    RX.stopMining()
    local before = RX.stats()
    S.phase = "selling"
    S.message = "Going to Sell"
    RX.fireNet("Teleport", "Sell")
    for _ = 1, 45 do
        task.wait(0.1)
        local pos = RX.pos()
        if pos and (pos - Vector3.new(-72, 3, -46)).Magnitude < 10 then break end
    end
    task.wait(0.3)
    local prompt = RX.sellPrompt()
    if not prompt or not prompt.Enabled then
        S.message = "Nothing to sell"
        S.lastSell = os.clock()
        if wasMining then pcall(RX.goMine) end
        S.phase = "idle"
        S.sellInProgress = false
        return false
    end
    local okOpen = RX.openSellMenu()
    if not okOpen then
        S.message = "Sell menu did not open"
        S.lastSell = os.clock()
        if wasMining then pcall(RX.goMine) end
        S.phase = "idle"
        S.sellInProgress = false
        return false
    end
    local moveBtn, sellBtn, closeBtn = RX.findSellButtons()
    task.wait(0.15)
    moveBtn, sellBtn, closeBtn = RX.findSellButtons()
    if moveBtn then RX.fireButton(moveBtn) end
    task.wait(0.45)
    sellBtn = select(2, RX.findSellButtons())
    if sellBtn then RX.fireButton(sellBtn) end
    task.wait(0.95)
    local after = RX.stats()
    local gained = math.max(0, (after.cash or 0) - (before.cash or 0))
    if gained > 0 then
        S.sales = S.sales + 1
        S.cashGain = S.cashGain + gained
        S.message = string.format("Sold for $%.2f", gained)
    else
        S.message = "Sell sent"
    end
    closeBtn = select(3, RX.findSellButtons())
    if closeBtn then RX.fireButton(closeBtn) else RX.fireNet("CloseSellBox") end
    task.wait(0.25)
    if closeBtn then
        local still = select(2, RX.findSellButtons())
        if still then RX.fireNet("CloseSellBox") end
    end
    S.lastSell = os.clock()
    S.phase = "idle"
    S.sellInProgress = false
    if wasMining then
        task.spawn(function() pcall(RX.goMine) end)
    end
    return true
end

--// ===================== LEVELS / CODES =====================
RX.buyOneLevel = function()
    local st = RX.stats()
    if not Economy then return false, "no economy" end
    local ok, cost = pcall(function() return Economy.levelCost(st.level, st.prestige) end)
    if not ok or type(cost) ~= "number" then return false, "level max" end
    if st.cash < cost then return false, "not enough cash" end
    local fired = RX.fireNet("BuyLevels", "One")
    if fired then
        S.levelsBought = S.levelsBought + 1
        S.lastLevelBuy = os.clock()
        S.message = string.format("Bought level %d ($%d)", st.level + 1, cost)
    end
    return fired, cost
end

RX.buyLevelsTick = function()
    if not S.autoLevels or S.sellInProgress or not S.alive then return end
    if os.clock() - S.lastLevelBuy < 0.9 then return end
    if not Economy then return end
    local st = RX.stats()
    local ok, cost = pcall(function() return Economy.levelCost(st.level, st.prestige) end)
    if not ok or type(cost) ~= "number" then return end
    if st.cash >= cost + (tonumber(S.keepCash) or 0) then
        RX.buyOneLevel()
    end
end

RX.redeemCodes = function()
    if S.redeeming or not S.alive then return false end
    if os.clock() - S.lastCodes < 5 then return false end
    S.redeeming = true
    S.lastCodes = os.clock()
    S.message = "Redeeming codes"
    for _, code in ipairs(CODES) do
        RX.fireNet("RedeemCode", code)
        task.wait(0.65)
    end
    S.redeeming = false
    S.message = "Codes sent"
    return true
end

--// ===================== TELEPORT =====================
RX.teleport = function(key)
    if not S.alive then return false end
    if key ~= "Mine" then RX.stopMining() else RX.stopMining() end
    local ok = RX.fireNet("Teleport", key)
    if ok then
        S.phase = "travel"
        S.message = "Teleport: " .. tostring(key)
    end
    return ok
end

--// ===================== WINDOW + HOME + DISCORD =====================
Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "MINEFINITY",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.1")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Minefinity",
    Links = {
        { Title = "Community", Url = "discord.gg/GdpHRnqG8p", Icon = "message-circle" },
        { Title = "Website", Url = "https://frutuoso-hub.pages.dev/", Icon = "globe" },
    },
})

Window:AddDiscordTab({
    Title = "Frutuoso",
    Invite = "discord.gg/GdpHRnqG8p",
    Website = "https://frutuoso-hub.pages.dev/",
    Description = "Updates, support and new releases all land in the server first.",
})

--// ===================== FARM TAB =====================
local FarmTab = Window:AddTab("Farm", "hammer")
local MiningBox = UI:ControlBox(FarmTab, "Left", "Mining", "pickaxe")
ui.autoMineToggle = MiningBox:AddToggle("AutoMine", {
    Text = "Auto Mine",
    Default = S.autoMine,
    Callback = function(v)
        S.autoMine = v == true
        if not S.autoMine then RX.stopMining(); S.phase = "idle"; S.message = "Stopped" end
        RX.savePrefs()
    end,
})
ui.autoSellToggle = MiningBox:AddToggle("AutoSell", {
    Text = "Auto Sell",
    Default = S.autoSell,
    Callback = function(v)
        S.autoSell = v == true
        S.lastSell = os.clock()
        RX.savePrefs()
    end,
})
ui.sellIntervalSlider = MiningBox:AddSlider("SellInterval", {
    Text = "Sell Every",
    Default = S.sellInterval,
    Min = 15,
    Max = 240,
    Rounding = 0,
    Suffix = "s",
    Callback = function(v) S.sellInterval = math.clamp(tonumber(v) or 45, 15, 240); RX.savePrefs() end,
})
ui.sellNowButton = MiningBox:AddButton({
    Text = "Sell Now",
    Func = function()
        if S.sellInProgress then return end
        task.spawn(function() pcall(RX.sellNow) end)
    end,
})
ui.codesButton = MiningBox:AddButton({
    Text = "Redeem Codes",
    Func = function()
        task.spawn(function() pcall(RX.redeemCodes) end)
    end,
})

local LevelsBox = UI:ControlBox(FarmTab, "Left", "Levels", "arrow-up-circle")
ui.autoLevelsToggle = LevelsBox:AddToggle("AutoLevels", {
    Text = "Auto Buy Levels",
    Default = S.autoLevels,
    Callback = function(v) S.autoLevels = v == true; RX.savePrefs() end,
})
ui.keepCashSlider = LevelsBox:AddSlider("KeepCash", {
    Text = "Keep Cash",
    Default = S.keepCash,
    Min = 0,
    Max = 5000,
    Rounding = 0,
    Prefix = "$",
    Callback = function(v) S.keepCash = math.max(tonumber(v) or 0, 0); RX.savePrefs() end,
})
ui.buyLevelButton = LevelsBox:AddButton({
    Text = "Buy 1 Level",
    Func = function()
        local ok, why = RX.buyOneLevel()
        if not ok and type(why) == "string" then S.message = why end
    end,
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Farm", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 2,
    Items = {
        { Key = "cash", Label = "Cash", Value = "$0.00" },
        { Key = "gems", Label = "Gems", Value = "0" },
        { Key = "level", Label = "Level", Value = "1" },
        { Key = "prestige", Label = "Prestige", Value = "0" },
    },
})
ui.fPhase = UI:Row(FarmStatus, { Label = "Phase", Value = "idle" })
ui.fMessage = UI:Row(FarmStatus, { Label = "Message", Value = "—" })
ui.fTargets = UI:Row(FarmStatus, { Label = "Target", Value = "0" })
ui.fSold = UI:Row(FarmStatus, { Label = "Sales", Value = "0" })
ui.fGain = UI:Row(FarmStatus, { Label = "Cash gain", Value = "$0.00" })
ui.fLevels = UI:Row(FarmStatus, { Label = "Levels bought", Value = "0" })
ui.fReset = UI:Row(FarmStatus, { Label = "Mine reset", Value = "—", Last = true })

--// ===================== TELEPORT TAB =====================
local TeleportTab = Window:AddTab("Teleport", "map-pin")
local TpBox = UI:ControlBox(TeleportTab, "Left", "Teleport", "map-pin")
local TpButtons = {
    { Text = "Mine", Key = "Mine" },
    { Text = "Sell", Key = "Sell" },
    { Text = "Enchant", Key = "Enchant" },
    { Text = "Plot", Key = "Plot" },
    { Text = "Spawn", Key = "Spawn" },
}
for _, item in ipairs(TpButtons) do
    TpBox:AddButton({
        Text = item.Text,
        Func = function() RX.teleport(item.Key) end,
    })
end
local TpStatus = UI:StatusBox(TeleportTab, "Right", "Position", "compass")
ui.tpPos = UI:Row(TpStatus, { Label = "Position", Value = "—" })
ui.tpArea = UI:Row(TpStatus, { Label = "Area", Value = "—" })
ui.tpReset = UI:Row(TpStatus, { Label = "Mine reset", Value = "—", Last = true })

--// ===================== STATUS TAB =====================
local StatusTab = Window:AddTab("Status", "activity")
local PlayerStatus = UI:StatusBox(StatusTab, "Left", "Player", "user")
ui.sCash = UI:Row(PlayerStatus, { Label = "Cash", Value = "$0.00" })
ui.sGems = UI:Row(PlayerStatus, { Label = "Gems", Value = "0" })
ui.sLevel = UI:Row(PlayerStatus, { Label = "Level", Value = "1" })
ui.sPrestige = UI:Row(PlayerStatus, { Label = "Prestige", Value = "0" })
ui.sReset = UI:Row(PlayerStatus, { Label = "Mine reset", Value = "—" })
ui.sPos = UI:Row(PlayerStatus, { Label = "Position", Value = "—" })
ui.sArea = UI:Row(PlayerStatus, { Label = "Area", Value = "—", Last = true })

local SessionStatus = UI:StatusBox(StatusTab, "Right", "Session", "bar-chart-3")
ui.ssPhase = UI:Row(SessionStatus, { Label = "Phase", Value = "idle" })
ui.ssMessage = UI:Row(SessionStatus, { Label = "Message", Value = "—" })
ui.ssSales = UI:Row(SessionStatus, { Label = "Sales", Value = "0" })
ui.ssGain = UI:Row(SessionStatus, { Label = "Cash gain", Value = "$0.00" })
ui.ssLevels = UI:Row(SessionStatus, { Label = "Levels bought", Value = "0" })
ui.ssSell = UI:Row(SessionStatus, { Label = "Auto Sell", Value = "off" })
ui.ssCodes = UI:Row(SessionStatus, { Label = "Codes", Value = "—", Last = true })

--// ===================== CONFIG TAB =====================
local ConfigTab = Window:AddTab("Config", "settings")
local MenuBox = UI:ControlBox(ConfigTab, "Left", "Menu", "monitor")
MenuBox:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", {
    Default = "RightControl",
    NoUI = true,
    Text = "Toggle UI",
    Mode = "Toggle",
})
MenuBox:AddToggle("AlwaysOnTop", {
    Text = "Always on top",
    Default = false,
    Callback = function(v) Window:SetAlwaysOnTop(v == true) end,
})
MenuBox:AddButton({
    Text = "Unload",
    Risky = true,
    Func = function()
        local c = rawget(getgenv(), "__FrutuosoMinefinityControl")
        if c then pcall(function() c:Invoke("Unload") end) else pcall(function() Library:Unload() end) end
    end,
})

local InterfaceBox = UI:ControlBox(ConfigTab, "Left", "Interface", "monitor")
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
    Callback = function(Value) Library:SetToggleButtonVisible(Value == true) end,
})
InterfaceBox:AddToggle("DisplayIsland", {
    Text = "Display Island",
    Default = true,
    Callback = function(Value) Library:SetIslandEnabled(Value == true) end,
})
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
    Callback = function(Value)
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
    Callback = function(Value) Library:SetAdaptiveSize(Value == true) end,
})
InterfaceBox:AddToggle("BackgroundDim", {
    Text = "Background Dim",
    Default = false,
    Callback = function(Value) Library:SetBackgroundDim(Value == true, Library.BackgroundDimAmount) end,
})
InterfaceBox:AddSlider("DimAmount", {
    Text = "Dim Amount",
    Default = 50,
    Min = 0,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
    Callback = function(Value) Library:SetBackgroundDim(Library.BackgroundDim, Value / 100) end,
})

local ThemeManager = Library.ThemeManager
local SaveManager = Library.SaveManager
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
SaveManager:SetIgnoreIndexes({ "MenuKeybind" })
ThemeManager:SetFolder("FrutuosoHUB")
SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
SaveManager:BuildConfigSection(ConfigTab)
ThemeManager:ApplyToTab(ConfigTab)

--// ===================== LABEL REFRESH =====================
RX.refreshLabels = function()
    local st = RX.stats()
    local reset = RX.resetText()
    local pos = RX.pos()
    local posText = pos and string.format("%d,%d,%d", math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z)) or "—"
    local area = RX.areaName()
    if ui.farmTiles then
        pcall(function() ui.farmTiles:Set("cash", st.cashText) end)
        pcall(function() ui.farmTiles:Set("gems", tostring(st.gems)) end)
        pcall(function() ui.farmTiles:Set("level", tostring(st.level)) end)
        pcall(function() ui.farmTiles:Set("prestige", tostring(st.prestige)) end)
    end
    if ui.fPhase then ui.fPhase:SetValue(S.phase) end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end
    if ui.fTargets then ui.fTargets:SetValue(tostring(S.targets)) end
    if ui.fSold then ui.fSold:SetValue(tostring(S.sales)) end
    if ui.fGain then ui.fGain:SetValue(string.format("$%.2f", S.cashGain)) end
    if ui.fLevels then ui.fLevels:SetValue(tostring(S.levelsBought)) end
    if ui.fReset then ui.fReset:SetValue(reset) end
    if ui.tpPos then ui.tpPos:SetValue(posText) end
    if ui.tpArea then ui.tpArea:SetValue(area) end
    if ui.tpReset then ui.tpReset:SetValue(reset) end
    if ui.sCash then ui.sCash:SetValue(st.cashText) end
    if ui.sGems then ui.sGems:SetValue(tostring(st.gems)) end
    if ui.sLevel then ui.sLevel:SetValue(tostring(st.level)) end
    if ui.sPrestige then ui.sPrestige:SetValue(tostring(st.prestige)) end
    if ui.sReset then ui.sReset:SetValue(reset) end
    if ui.sPos then ui.sPos:SetValue(posText) end
    if ui.sArea then ui.sArea:SetValue(area) end
    if ui.ssPhase then ui.ssPhase:SetValue(S.phase) end
    if ui.ssMessage then ui.ssMessage:SetValue(S.message ~= "" and S.message or "—") end
    if ui.ssSales then ui.ssSales:SetValue(tostring(S.sales)) end
    if ui.ssGain then ui.ssGain:SetValue(string.format("$%.2f", S.cashGain)) end
    if ui.ssLevels then ui.ssLevels:SetValue(tostring(S.levelsBought)) end
    if ui.ssSell then ui.ssSell:SetValue(S.autoSell and (tostring(S.sellInterval) .. "s") or "off") end
    if ui.ssCodes then ui.ssCodes:SetValue(S.lastCodes > 0 and "sent" or "—") end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoMinefinityState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoMinefinityControl"
control.Parent = stateGui
getgenv().__FrutuosoMinefinityControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    S.autoMine = false
    S.autoSell = false
    S.autoLevels = false
    RX.stopMining()
    pcall(function() UI:Destroy() end)
    for _, conn in ipairs(S.connections) do pcall(function() conn:Disconnect() end) end
    table.clear(S.connections)
    if rawget(getgenv(), "__FrutuosoMinefinityControl") == control then
        getgenv().__FrutuosoMinefinityControl = nil
    end
    if rawget(getgenv(), "__frutuosoMinefinityDebug") then
        getgenv().__frutuosoMinefinityDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local st = RX.stats()
    return {
        ok = true,
        alive = S.alive,
        placeId = S.placeId,
        autoMine = S.autoMine,
        autoSell = S.autoSell,
        autoLevels = S.autoLevels,
        sellInterval = S.sellInterval,
        keepCash = S.keepCash,
        phase = S.phase,
        message = S.message,
        targets = S.targets,
        sales = S.sales,
        cashGain = S.cashGain,
        levelsBought = S.levelsBought,
        mining = S.mining,
        holding = S.holding,
        sellInProgress = S.sellInProgress,
        warping = S.warping,
        cash = st.cash,
        gems = st.gems,
        level = st.level,
        prestige = st.prestige,
    }
end

local function setToggle(field, key, value)
    S[field] = value == true
    if key and ui[key] then pcall(function() ui[key]:SetValue(value == true) end) end
    RX.savePrefs()
end

control.OnInvoke = function(cmd, arg)
    local ok, res = pcall(function()
        if cmd == "Status" then
            return RX.statusTable()
        elseif cmd == "Start" then
            setToggle("autoMine", "autoMineToggle", true)
            setToggle("autoSell", "autoSellToggle", true)
            S.lastSell = os.clock()
            S.phase = "started"
            return { ok = true }
        elseif cmd == "Stop" then
            setToggle("autoMine", "autoMineToggle", false)
            setToggle("autoSell", "autoSellToggle", false)
            RX.stopMining()
            S.phase = "idle"
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoMine" then setToggle("autoMine", "autoMineToggle", v)
                    elseif k == "autoSell" then setToggle("autoSell", "autoSellToggle", v)
                    elseif k == "autoLevels" then S.autoLevels = v == true; pcall(function() ui.autoLevelsToggle:SetValue(v == true) end); RX.savePrefs()
                    elseif k == "sellInterval" then
                        S.sellInterval = math.clamp(tonumber(v) or 45, 15, 240)
                        pcall(function() ui.sellIntervalSlider:SetValue(S.sellInterval) end)
                        RX.savePrefs()
                    elseif k == "keepCash" then
                        S.keepCash = math.max(tonumber(v) or 0, 0)
                        pcall(function() ui.keepCashSlider:SetValue(S.keepCash) end)
                        RX.savePrefs()
                    end
                end
            end
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "tpMine" then return { ok = RX.teleport("Mine") } end
            if action == "tpSell" then return { ok = RX.teleport("Sell") } end
            if action == "tpEnchant" then return { ok = RX.teleport("Enchant") } end
            if action == "tpPlot" then return { ok = RX.teleport("Plot") } end
            if action == "tpSpawn" then return { ok = RX.teleport("Spawn") } end
            if action == "sellNow" then
                task.spawn(function() pcall(RX.sellNow) end)
                return { ok = true }
            end
            if action == "buyLevel" then
                local fired, why = RX.buyOneLevel()
                return { ok = fired == true, error = type(why) == "string" and why or nil }
            end
            if action == "redeemCodes" then
                task.spawn(function() pcall(RX.redeemCodes) end)
                return { ok = true }
            end
            return { ok = false, error = "unknown action" }
        elseif cmd == "Unload" then
            return { ok = unload() }
        end
        return { ok = false, error = "unknown command" }
    end)
    if ok then return res end
    return { ok = false, error = tostring(res) }
end

--// ===================== BOOT =====================
RX.loadPrefs()
pcall(function() ui.autoMineToggle:SetValue(S.autoMine) end)
pcall(function() ui.autoSellToggle:SetValue(S.autoSell) end)
pcall(function() ui.autoLevelsToggle:SetValue(S.autoLevels) end)
pcall(function() ui.sellIntervalSlider:SetValue(S.sellInterval) end)
pcall(function() ui.keepCashSlider:SetValue(S.keepCash) end)
S.lastSell = os.clock()

getgenv().__frutuosoMinefinityDebug = { RX = RX, S = S, ui = ui, Net = Net, Economy = Economy }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

RX.refreshLabels()

task.spawn(function()
    while S.alive do
        if S.autoMine then pcall(RX.mineTick) end
        task.wait(0.12)
    end
end)

task.spawn(function()
    while S.alive do
        if S.autoSell and not S.sellInProgress and not S.warping and not S.redeeming then
            local ready = S.autoMine or RX.inMineArea()
            if ready and os.clock() - S.lastSell >= S.sellInterval then
                S.lastSell = os.clock()
                task.spawn(function() pcall(RX.sellNow) end)
            end
        end
        task.wait(0.25)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.buyLevelsTick)
        task.wait(0.5)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.refreshLabels)
        task.wait(0.25)
    end
end)

print("[Frutuoso HUB] Minefinity loaded (" .. tostring(game.PlaceId) .. ")")
