-- [[ Frutuoso HUB - Throw An Egg Into Space ]]
-- Official Throw An Egg Into Space script (place 128516664027669) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm (toss / lift / collect) - Pets (hatch / equip / free egg) - Rewards - Player - Config
-- Headless control: ScreenGui FrutuosoTossState > BindableFunction FrutuosoTossControl
--   Status - Configure - Start - Stop - Fire - Unload

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local P = Players.LocalPlayer

local PLACE_ID = 128516664027669
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/throw_an_egg.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoTossState")
        if state then
            local c = state:FindFirstChild("FrutuosoTossControl")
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
-- Library/UIKit vem primeiro do worker /dl (KV + cache de borda) e cai para
-- o GitHub raw / copia local se o worker falhar (evita depender so do GitHub).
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

--// ===================== UI KIT (UIKit.luau) =====================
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
    autoToss = true,
    autoLift = false,
    autoCollect = true,
    autoTwoX = true,
    autoHatch = true,
    autoEquipBest = false,
    autoFreeEgg = false,
    autoRebirth = false,
    autoSell = true,
    autoPlot = true,
    autoLiftUpgrade = true,
    autoTrail = false,
    autoDaily = false,
    autoQuest = true,
    autoAdvent = true,
    autoIndex = false,
    autoVip = false,
    antiAfk = true,
    tossDelay = 0.7,
    tossPhase = "idle",
    message = "",
    mode = "idle",
    clicks = 0,
    boosts = 0,
    soldPets = 0,
    upgrades = 0,
    lastBubble = nil,
    lastSell = 0,
    lastUpgrade = 0,
    lastTrail = 0,
    lastAdvent = 0,
    lastQuest = 0,
    lastUpgradeFire = 0,
    lastTrailFire = 0,
    lastAdventFire = 0,
    lastQuestFire = 0,
    lastSellFire = 0,
    lastBubbleAt = 0,
    tosses0 = 0,
    hatched0 = 0,
    lastTossAt = 0,
    lastClick = 0,
    nextTossAt = 0,
    lastCurlClick = 0,
    lastCollect = 0,
    lastHatch = 0,
    lastEquip = 0,
    lastEquipPets = -1,
    lastFreeEgg = 0,
    lastRebirth = 0,
    lastDaily = 0,
    lastIndex = 0,
    lastVip = 0,
    lastAfk = 0,
    codeText = "",
    prefsFile = "FrutuosoToss/prefs.json",
    M = { State = nil, Toss = nil, Config = nil },
    twist = nil,
}

local PREF_KEYS = { "autoToss", "autoLift", "autoCollect", "autoTwoX", "autoHatch", "autoEquipBest", "autoFreeEgg", "autoRebirth", "autoSell", "autoPlot", "autoLiftUpgrade", "autoTrail", "autoDaily", "autoQuest", "autoAdvent", "autoIndex", "autoVip", "antiAfk", "tossDelay" }

local RX = {}
local ui = {}

--// ===================== PREFS =====================
RX.savePrefs = function()
    if type(writefile) ~= "function" then return end
    local data = {}
    for _, k in ipairs(PREF_KEYS) do data[k] = S[k] end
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
        if type(data[k]) == type(S[k]) then S[k] = data[k] end
    end
end

--// ===================== HELPERS =====================
RX.notify = function(text)
    S.message = tostring(text)
end

RX.act = function(...)
    local rem = RS:FindFirstChild("Remotes")
    local act = rem and rem:FindFirstChild("Act")
    if not act then return false end
    local args = { ... }
    local ok = pcall(function() act:FireServer(table.unpack(args)) end)
    return ok
end

-- Tecla E (virtual-key 0x45 = 69) e aceita pelo meter do jogo e pelo curl.
-- keyclick/keypress do Real recebem NUMERO (vk), nao EnumItem.
RX.tap = function()
    if type(keyclick) == "function" then
        pcall(function() keyclick(69) end)
    elseif type(keypress) == "function" then
        pcall(function()
            keypress(69)
            if type(keyrelease) == "function" then keyrelease(69) end
        end)
    else
        pcall(function() mouse1click() end)
    end
end

RX.mod = function()
    if S.M.State and S.M.Toss then return S.M end
    local ok, tc = pcall(function() return P.PlayerScripts:FindFirstChild("TossClient") end)
    if not ok or not tc then return S.M end
    if not S.M.State then
        local okS, st = pcall(require, tc:FindFirstChild("State"))
        if okS then S.M.State = st end
    end
    if not S.M.Toss then
        local okT, ts = pcall(require, tc:FindFirstChild("Toss"))
        if okT then S.M.Toss = ts end
    end
    if not S.M.Config then
        local okC, cf = pcall(require, RS:FindFirstChild("Shared"):FindFirstChild("Config"))
        if okC then S.M.Config = cf end
    end
    if not S.M.SellPlan then
        local okP, sp = pcall(require, RS.Shared:FindFirstChild("SellPlan"))
        if okP then S.M.SellPlan = sp end
    end
    if not S.M.Trails then
        local okTr, tr = pcall(require, RS.Shared:FindFirstChild("Trails"))
        if okTr then S.M.Trails = tr end
    end
    if not S.M.Quests then
        local okQ, qs = pcall(require, RS.Shared:FindFirstChild("Quests"))
        if okQ then S.M.Quests = qs end
    end
    return S.M
end

RX.data = function()
    local M = RX.mod()
    return M.State and M.State.data or nil
end

RX.plot = function()
    local plots = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Plots")
    if not plots then return nil end
    local idx = P:GetAttribute("Plot") or (RX.data() and RX.data().Plot) or 1
    return plots:FindFirstChild("Plot" .. tostring(idx))
end

RX.root = function()
    local ch = P.Character
    return ch and ch:FindFirstChild("HumanoidRootPart") or nil
end

RX.tp = function(pos)
    local root = RX.root()
    if root and pos then
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
            root.CFrame = CFrame.new(pos)
        end)
        return true
    end
    return false
end

RX.countPets = function()
    local d = RX.data()
    if not d then return 0 end
    local n = 0
    for _, c in pairs(d.Kinds or {}) do n = n + (tonumber(c) or 0) end
    return n
end

RX.countEggs = function()
    local d = RX.data()
    if not d then return 0 end
    local n = 0
    for _, c in pairs(d.Eggs or {}) do n = n + (tonumber(c) or 0) end
    return n
end

--// ===================== TOSS AUTOMATION =====================
-- Flow verified live: Act("bench", false) when sitting on the curl bench,
-- Toss.begin() starts the game's own meter, the Marker travels up the TossMeter
-- bar and a click inside the PerfectBand gives PERFECT (t ~ 1.0858 s at 60 fps).
RX.tossStep = function()
    if not S.autoToss then return end
    local M = RX.mod()
    local State, Toss = M.State, M.Toss
    if not State or not Toss then S.tossPhase = "loading"; return end

    if State.menuOpen or State.bagOpen or State.hatching or State.buying or State.trading or State.prompting then
        S.tossPhase = "busy"
        return
    end

    if State.run then
        if not S.meterSince then S.meterSince = os.clock() end
        local tm = P.PlayerGui:FindFirstChild("TossMeter")
        local meter = tm and tm:FindFirstChild("Meter", true)
        local marker = meter and meter:FindFirstChild("Marker", true)
        local band = meter and meter:FindFirstChild("PerfectBand", true)
        if marker and band then
            if os.clock() - S.meterSince > 6 then
                -- sem input (janela sem foco) ou travou: cancela o run para nao ficar preso
                RX.act("cancel")
                S.meterSince = nil
                S.tossPhase = "cancelled"
                S.nextTossAt = os.clock() + 0.8
                return
            end
            local my = marker.AbsolutePosition.Y
            local bandY = band.AbsolutePosition.Y
            local bandH = math.max(band.AbsoluteSize.Y, 6)
            local targetY = bandY + bandH * 0.55
            if my <= targetY then
                if os.clock() - S.lastClick > 0.12 then
                    S.lastClick = os.clock()
                    RX.tap()
                    S.clicks = S.clicks + 1
                    S.tossPhase = "tap"
                end
            else
                S.tossPhase = "meter"
            end
        else
            S.tossPhase = "throwing"
        end
        return
    end
    S.meterSince = nil

    if os.clock() < S.nextTossAt then return end

    if not Toss.canStart() then
        if P:GetAttribute("Benching") then
            RX.act("bench", false)
            S.tossPhase = "step off"
            S.nextTossAt = os.clock() + 0.25
        else
            S.tossPhase = "blocked"
            S.nextTossAt = os.clock() + 0.4
        end
        return
    end

    local ok, res = pcall(Toss.begin)
    if ok and res then
        S.tossPhase = "meter"
        S.lastTossAt = os.clock()
        S.nextTossAt = os.clock() + math.clamp(tonumber(S.tossDelay) or 0.7, 0.2, 5)
    else
        S.tossPhase = "cooldown"
        S.nextTossAt = os.clock() + 0.4
    end
end

--// ===================== LIFT / CURL AUTOMATION =====================
RX.liftStep = function()
    if not S.autoLift or S.autoToss then return end
    local M = RX.mod()
    local State = M.State
    if not State then return end
    if State.run or State.menuOpen or State.bagOpen or State.hatching then return end
    if not P:GetAttribute("Benching") then
        local plot = RX.plot()
        local curl = plot and plot:FindFirstChild("Curl")
        local base = curl and (curl:FindFirstChild("Base") or curl:FindFirstChildWhichIsA("BasePart"))
        local root = RX.root()
        if base and root and (base.Position - root.Position).Magnitude > 14 then
            RX.tp(base.Position + Vector3.new(0, 3, 0))
            task.wait(0.25)
        end
        RX.act("bench", true)
        S.nextTossAt = os.clock() + 0.35
        return
    end
    if os.clock() - S.lastCurlClick > 0.09 then
        S.lastCurlClick = os.clock()
        RX.tap()
        S.clicks = S.clicks + 1
    end
end

--// ===================== SLOW AUTOMATIONS =====================
RX.collectTick = function()
    if not S.autoCollect then return end
    if os.clock() - S.lastCollect < 1.15 then return end
    S.lastCollect = os.clock()
    RX.act("collectAll")
end

RX.hatchTick = function()
    if not S.autoHatch then return end
    if os.clock() - S.lastHatch < 0.2 then return end
    S.lastHatch = os.clock()
    local plot = RX.plot()
    if not plot then return end
    local slots = plot:FindFirstChild("Slots")
    if not slots then return end
    local now = workspace:GetServerTimeNow()
    for _, slot in ipairs(slots:GetChildren()) do
        local readyAt = slot:GetAttribute("ReadyAt")
        local idx = slot:GetAttribute("Index")
        if readyAt == nil then
            for _, d in ipairs(slot:GetDescendants()) do
                local r = d:GetAttribute("ReadyAt")
                if r ~= nil then readyAt = r break end
            end
        end
        if readyAt ~= nil and tonumber(readyAt) and tonumber(readyAt) <= now then
            local n = tonumber(idx) or tonumber(tostring(slot.Name):match("%d+"))
            if n then
                RX.act("hatch", n)
                RX.notify("hatch slot " .. tostring(n))
            end
        end
    end
end

RX.equipTick = function()
    if not S.autoEquipBest then return end
    local pets = RX.countPets()
    if pets <= 0 then return end
    local due = os.clock() - S.lastEquip > 12 or pets ~= S.lastEquipPets
    if not due then return end
    S.lastEquip = os.clock()
    S.lastEquipPets = pets
    RX.act("equipBest")
end

RX.freeEggTick = function()
    if not S.autoFreeEgg then return end
    if os.clock() - S.lastFreeEgg < 4 then return end
    S.lastFreeEgg = os.clock()
    local fes = workspace:FindFirstChild("FreeEggs")
    local stand = fes and fes:FindFirstChild("FreeEggStand")
    local center = stand and stand:FindFirstChild("FreeEggCenter")
    local prompt = center and center:FindFirstChild("OpenFreeEgg")
    if prompt and prompt:IsA("ProximityPrompt") and prompt.Enabled then
        if center:IsA("BasePart") then
            local root = RX.root()
            if root and (center.Position - root.Position).Magnitude > 10 then
                RX.tp(center.Position + Vector3.new(0, 3, 2))
                task.wait(0.25)
            end
        end
        pcall(function() fireproximityprompt(prompt) end)
        RX.notify("free egg")
    end
end

RX.claimTick = function()
    local M = RX.mod()
    local State = M.State
    if not State then return end
    local now = os.clock()
    if S.autoDaily and State.dailyReady and now - S.lastDaily > 5 then
        S.lastDaily = now
        RX.act("daily")
        RX.notify("daily claim")
    end
    if S.autoVip and now - S.lastVip > 20 then
        S.lastVip = now
        RX.act("vipClaim")
    end
    if S.autoIndex and now - S.lastIndex > 10 then
        S.lastIndex = now
        RX.act("indexClaim", "all")
    end
    if S.autoRebirth and now - S.lastRebirth > 8 then
        S.lastRebirth = now
        RX.act("rebirth")
    end
    if S.antiAfk and now - S.lastAfk > 15 then
        S.lastAfk = now
        RX.act("afk", false)
    end
end

--// ===================== 2X BUBBLE / AUTO SELL / AUTO UPGRADE / TRAIL / ADVENT / QUESTS =====================
-- Botao 2x da Curl: o servidor marca o id em Player.CurlBubble e o cliente
-- responde Act("curlBoost", id) quando o jogador clica no balao.
RX.boostTick = function()
    if not P:GetAttribute("Benching") then
        S.lastBubble = nil
        return
    end
    if not S.autoTwoX then return end
    local id = P:GetAttribute("CurlBubble")
    if id and id ~= 0 and id ~= S.lastBubble then
        S.lastBubble = id
        RX.act("curlBoost", id)
        S.boosts = S.boosts + 1
        RX.notify("2x boost")
    end
end

-- Auto Sell: usa o proprio SellPlan do jogo (protege os melhores da pen,
-- vende os extras/duplicados) e dispara Act("sellMany", {ids, lines}).
RX.sellTick = function()
    if not S.autoSell then return end
    local M = RX.mod()
    local State, SP = M.State, M.SellPlan
    if not State or not SP or not State.data then return end
    if os.clock() - S.lastSell < 3 then return end
    S.lastSell = os.clock()
    local ok, plan = pcall(SP.make, State.data, State.bagVeil, {}, nil)
    if not ok or type(plan) ~= "table" then return end
    local count = tonumber(plan.count) or 0
    if count > 0 then
        RX.act("sellMany", { ids = plan.ids, lines = plan.lines })
        S.soldPets = S.soldPets + count
        RX.notify("sold " .. tostring(count) .. " +$" .. tostring(math.floor(tonumber(plan.total) or 0)))
    end
end

-- Auto Upgrade: dois toggles independentes.
--  * Auto Upgrade Lift  = sobe o banco da Curl (Act("upgrade","Bench"))
--  * Auto Upgrade Plot  = desbloqueia o proximo slot da pen (Act("unlock"))
-- As melhorias do menu (Size/Grip/Boost/Lamp/Luck/Power) sao validadas pelo
-- painel do jogo e ignoradas fora dele (testado), entao nao entram aqui.
RX.upgradeTick = function()
    if not S.autoPlot and not S.autoLiftUpgrade then return end
    if os.clock() - S.lastUpgrade < 0.65 then return end
    local M = RX.mod()
    local C, State = M.Config, M.State
    if not C or not State or not State.data then return end
    local d = State.data
    local cash = tonumber(d.Cash) or 0
    if S.autoLiftUpgrade then
        local u = C.Upgrades and C.Upgrades["Bench"]
        if u and u.cost then
            local lvl = tonumber(d.Bench) or 0
            local ok, cost = pcall(u.cost, lvl)
            if ok and type(cost) == "number" and cost > 0 and cash >= cost then
                S.lastUpgrade = os.clock()
                RX.act("upgrade", "Bench")
                S.upgrades = S.upgrades + 1
                RX.notify("upgrade lift")
                return
            end
        end
    end
    if S.autoPlot then
        local slots = tonumber(d.Slots) or 0
        if C.CASH_SLOTS and slots < C.CASH_SLOTS and C.slotCost then
            local okc, cost = pcall(C.slotCost, slots + 1)
            if okc and type(cost) == "number" and cash >= cost then
                S.lastUpgrade = os.clock()
                RX.act("unlock")
                S.upgrades = S.upgrades + 1
                RX.notify("upgrade plot " .. tostring(slots + 1))
            end
        end
    end
end

-- Auto Trail: compra a proxima trail de cash (Trails.nextToBuy) e equipa a melhor.
RX.trailTick = function()
    if not S.autoTrail then return end
    if os.clock() - S.lastTrail < 1.2 then return end
    local M = RX.mod()
    local Trails, State = M.Trails, M.State
    if not Trails or not State or not State.data then return end
    local d = State.data
    local cash = tonumber(d.Cash) or 0
    S.lastTrail = os.clock()
    local okn, nextTrail = pcall(Trails.nextToBuy, d)
    if okn and type(nextTrail) == "table" and nextTrail.id and tonumber(nextTrail.cost) and cash >= tonumber(nextTrail.cost) then
        RX.act("trail", { id = nextTrail.id })
        RX.notify("trail " .. tostring(nextTrail.name or nextTrail.id))
        return
    end
    local okb, bestTrail = pcall(Trails.best, d)
    local okw, worn = pcall(Trails.worn, d)
    if okb and type(bestTrail) == "table" and bestTrail.id and (not okw or worn ~= bestTrail.id) then
        local owns = false
        if Trails.owns then local oko, o = pcall(Trails.owns, d, bestTrail.id) owns = oko and o == true end
        if owns then RX.act("trail", { id = bestTrail.id }) end
    end
end

RX.equipBestTrail = function()
    local M = RX.mod()
    local Trails, State = M.Trails, M.State
    if not Trails or not State or not State.data then RX.notify("no trail"); return end
    local okb, bestTrail = pcall(Trails.best, State.data)
    if okb and type(bestTrail) == "table" and bestTrail.id then
        RX.act("trail", { id = bestTrail.id })
        RX.notify("equip trail " .. tostring(bestTrail.name or bestTrail.id))
    else
        RX.notify("no trail")
    end
end

-- Auto Advent (calendario de aventura): Act("advent") quando adventReady.
RX.adventTick = function()
    if not S.autoAdvent then return end
    if os.clock() - S.lastAdvent < 2.5 then return end
    local M = RX.mod()
    local State = M.State
    if not State then return end
    S.lastAdvent = os.clock()
    if State.adventReady then
        RX.act("advent")
        RX.notify("advent")
    end
end

-- Auto Daily Quests: Act("dailyQuest", {cmd="claim", i, on, id}) para cada objetivo pronto.
RX.questTick = function()
    if not S.autoQuest then return end
    if os.clock() - S.lastQuest < 1.5 then return end
    local M = RX.mod()
    local State, Q = M.State, M.Quests
    if not State or not Q then return end
    local q = State.data and State.data.DailyQuest
    if type(q) ~= "table" or type(q.Ids) ~= "table" then return end
    S.lastQuest = os.clock()
    for i, id in pairs(q.Ids) do
        local claimed = q.Claimed and q.Claimed[i]
        if not claimed then
            local ready = false
            if Q.canClaim then
                local ok, can = pcall(Q.canClaim, q, i)
                ready = ok and can == true
            end
            if ready then
                RX.act("dailyQuest", { cmd = "claim", i = i, on = q.On, id = id })
                RX.notify("quest " .. tostring(id))
                return
            end
        end
    end
end

RX.redeemCode = function(code)
    code = tostring(code or ""):gsub("%s+", "")
    if code == "" then RX.notify("empty code"); return end
    RX.act("code", code)
    RX.notify("code sent: " .. code)
end

RX.goTo = function(which)
    if which == "plot" then
        local plot = RX.plot()
        local sp = plot and plot:FindFirstChild("Spawn")
        if sp then RX.tp(sp.Position + Vector3.new(0, 3, 0)); RX.notify("tp plot") end
    elseif which == "curl" then
        local plot = RX.plot()
        local curl = plot and plot:FindFirstChild("Curl")
        local base = curl and (curl:FindFirstChild("Base") or curl:FindFirstChildWhichIsA("BasePart"))
        if base then RX.tp(base.Position + Vector3.new(0, 3, 0)); RX.notify("tp curl") end
    elseif which == "freeegg" then
        local fes = workspace:FindFirstChild("FreeEggs")
        local stand = fes and fes:FindFirstChild("FreeEggStand")
        local center = stand and stand:FindFirstChild("FreeEggCenter")
        if center and center:IsA("BasePart") then RX.tp(center.Position + Vector3.new(0, 3, 2)); RX.notify("tp free egg") end
    end
end

--// ===================== WINDOW + HOME + DISCORD =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "THROW AN EGG",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.1")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Throw An Egg Into Space",
    Creator = "Port Studioz",
    Links = {
        { Title = "Community", Url = "discord.gg/SPzDNe39p8", Icon = "message-circle" },
        { Title = "Website", Url = "https://frutuoso-hub.pages.dev/", Icon = "globe" },
    },
})

Window:AddDiscordTab({
    Title = "Frutuoso",
    Invite = "discord.gg/SPzDNe39p8",
    Website = "https://frutuoso-hub.pages.dev/",
    Description = "Updates, support and new releases all land in the server first.",
})

--// ===================== FARM TAB =====================
local FarmTab = Window:AddTab("Farm", "zap")
local TossBox = UI:ControlBox(FarmTab, "Left", "Toss", "zap")
ui.autoTossToggle = TossBox:AddToggle("AutoToss", {
    Text = "Auto Toss",
    Default = S.autoToss,
    Callback = function(v) S.autoToss = v == true; RX.savePrefs() end,
})
ui.autoLiftToggle = TossBox:AddToggle("AutoLift", {
    Text = "Auto Lift",
    Default = S.autoLift,
    Callback = function(v) S.autoLift = v == true; RX.savePrefs() end,
})
ui.autoCollectToggle = TossBox:AddToggle("AutoCollect", {
    Text = "Auto Collect",
    Default = S.autoCollect,
    Callback = function(v) S.autoCollect = v == true; RX.savePrefs() end,
})
ui.autoTwoXToggle = TossBox:AddToggle("AutoTwoX", {
    Text = "Auto 2X",
    Default = S.autoTwoX,
    Callback = function(v) S.autoTwoX = v == true; RX.savePrefs() end,
})
ui.tossDelaySlider = TossBox:AddSlider("TossDelay", {
    Text = "Delay",
    Default = 0.7,
    Min = 0.2,
    Max = 4,
    Rounding = 1,
    Suffix = "s",
    Callback = function(v) S.tossDelay = tonumber(v) or 0.7; RX.savePrefs() end,
})
UI.ButtonRow(TossBox, {
    { Text = "Toss Now", Func = function() S.autoToss = true; S.nextTossAt = 0 end },
    { Text = "Lift Now", Func = function()
        if not P:GetAttribute("Benching") then RX.act("bench", true) end
        RX.notify("bench on")
    end },
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "cash", Label = "Cash", Value = "0" },
        { Key = "strength", Label = "Strength", Value = "0" },
        { Key = "tosses", Label = "Tosses", Value = "0" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "Phase", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.fBest = UI.Row(FarmStatus, { Label = "Best", Value = "—" })
ui.fHatched = UI.Row(FarmStatus, { Label = "Hatched", Value = "0" })
ui.fIncome = UI.Row(FarmStatus, { Label = "Income", Value = "—" })
ui.fClicks = UI.Row(FarmStatus, { Label = "Clicks", Value = "0" })
ui.fBoosts = UI.Row(FarmStatus, { Label = "2X boosts", Value = "0" })
ui.fSold = UI.Row(FarmStatus, { Label = "Sold", Value = "0" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PETS TAB =====================
local PetsTab = Window:AddTab("Pets", "box")
local PetsBox = UI:ControlBox(PetsTab, "Left", "Pets", "box")
ui.autoHatchToggle = PetsBox:AddToggle("AutoHatch", {
    Text = "Auto Hatch",
    Default = S.autoHatch,
    Callback = function(v) S.autoHatch = v == true; RX.savePrefs() end,
})
ui.autoEquipToggle = PetsBox:AddToggle("AutoEquipBest", {
    Text = "Auto Equip Best",
    Default = S.autoEquipBest,
    Callback = function(v) S.autoEquipBest = v == true; RX.savePrefs() end,
})
ui.autoFreeEggToggle = PetsBox:AddToggle("AutoFreeEgg", {
    Text = "Auto Free Egg",
    Default = S.autoFreeEgg,
    Callback = function(v) S.autoFreeEgg = v == true; RX.savePrefs() end,
})
ui.autoRebirthToggle = PetsBox:AddToggle("AutoRebirth", {
    Text = "Auto Rebirth",
    Default = S.autoRebirth,
    Callback = function(v) S.autoRebirth = v == true; RX.savePrefs() end,
})
ui.autoSellToggle = PetsBox:AddToggle("AutoSell", {
    Text = "Auto Sell",
    Default = S.autoSell,
    Callback = function(v) S.autoSell = v == true; RX.savePrefs() end,
})
UI.ButtonRow(PetsBox, {
    { Text = "Equip Best", Func = function() RX.act("equipBest"); RX.notify("equip best") end },
    { Text = "Free Egg", Func = function() RX.goTo("freeegg"); task.wait(0.3); RX.act("freeEgg"); RX.notify("free egg") end },
})

local PetsStatus = UI:StatusBox(PetsTab, "Right", "Status", "activity")
ui.petTiles = UI.Tiles(PetsStatus, {
    Columns = 3,
    Items = {
        { Key = "pets", Label = "Pets", Value = "0" },
        { Key = "eggs", Label = "Eggs", Value = "0" },
        { Key = "slots", Label = "Pen", Value = "0" },
    },
})
ui.peDaily = UI.Row(PetsStatus, { Label = "Daily", Right = "Badge", Value = "—", Tone = "Neutral" })
ui.peFree = UI.Row(PetsStatus, { Label = "Free Egg", Right = "Badge", Value = "—", Tone = "Neutral" })
ui.peMessage = UI.Row(PetsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== SHOP TAB =====================
local ShopTab = Window:AddTab("Shop", "shopping-cart")
local ShopBox = UI:ControlBox(ShopTab, "Left", "Shop", "shopping-cart")
ui.autoPlotToggle = ShopBox:AddToggle("AutoPlot", {
    Text = "Auto Upgrade Plot",
    Default = S.autoPlot,
    Callback = function(v) S.autoPlot = v == true; RX.savePrefs() end,
})
ui.autoLiftUpgradeToggle = ShopBox:AddToggle("AutoLiftUpgrade", {
    Text = "Auto Upgrade Lift",
    Default = S.autoLiftUpgrade,
    Callback = function(v) S.autoLiftUpgrade = v == true; RX.savePrefs() end,
})
ui.autoTrailToggle = ShopBox:AddToggle("AutoTrail", {
    Text = "Auto Trail",
    Default = S.autoTrail,
    Callback = function(v) S.autoTrail = v == true; RX.savePrefs() end,
})
UI.ButtonRow(ShopBox, {
    { Text = "Upgrade Plot", Func = function() RX.act("unlock"); RX.notify("upgrade plot") end },
    { Text = "Upgrade Lift", Func = function() RX.act("upgrade", "Bench"); RX.notify("upgrade lift") end },
})
UI.ButtonRow(ShopBox, {
    { Text = "Buy Trail", Func = function() S.lastTrail = 0; RX.trailTick(); RX.notify("trail check") end },
    { Text = "Equip Trail", Func = function() RX.equipBestTrail() end },
})

local ShopStatus = UI:StatusBox(ShopTab, "Right", "Status", "activity")
ui.sTiles = UI.Tiles(ShopStatus, {
    Columns = 3,
    Items = {
        { Key = "cash", Label = "Cash", Value = "0" },
        { Key = "slots", Label = "Pen", Value = "0" },
        { Key = "upgrades", Label = "Bought", Value = "0" },
    },
})
ui.sPower = UI.Row(ShopStatus, { Label = "Power", Value = "—" })
ui.sBoost = UI.Row(ShopStatus, { Label = "Boost", Value = "—" })
ui.sBench = UI.Row(ShopStatus, { Label = "Bench", Value = "—" })
ui.sTrail = UI.Row(ShopStatus, { Label = "Trail", Value = "—" })
ui.sMessage = UI.Row(ShopStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== REWARDS TAB =====================
local RewardsTab = Window:AddTab("Rewards", "gift")
local ClaimBox = UI:ControlBox(RewardsTab, "Left", "Claims", "gift")
ui.autoDailyToggle = ClaimBox:AddToggle("AutoDaily", {
    Text = "Auto Daily",
    Default = S.autoDaily,
    Callback = function(v) S.autoDaily = v == true; RX.savePrefs() end,
})
ui.autoIndexToggle = ClaimBox:AddToggle("AutoIndex", {
    Text = "Auto Index Claim",
    Default = S.autoIndex,
    Callback = function(v) S.autoIndex = v == true; RX.savePrefs() end,
})
ui.autoVipToggle = ClaimBox:AddToggle("AutoVip", {
    Text = "Auto VIP Claim",
    Default = S.autoVip,
    Callback = function(v) S.autoVip = v == true; RX.savePrefs() end,
})
ui.autoAdventToggle = ClaimBox:AddToggle("AutoAdvent", {
    Text = "Auto Advent",
    Default = S.autoAdvent,
    Callback = function(v) S.autoAdvent = v == true; RX.savePrefs() end,
})
ui.autoQuestToggle = ClaimBox:AddToggle("AutoQuest", {
    Text = "Auto Daily Quests",
    Default = S.autoQuest,
    Callback = function(v) S.autoQuest = v == true; RX.savePrefs() end,
})
UI.ButtonRow(ClaimBox, {
    { Text = "Daily", Func = function() RX.act("daily"); RX.notify("daily") end },
    { Text = "Index All", Func = function() RX.act("indexClaim", "all"); RX.notify("index claim") end },
})
ui.codeInput = ClaimBox:AddInput("CodeInput", {
    Text = "Code",
    Default = "",
    Placeholder = "code",
    ClearTextOnFocus = false,
    AllowEmpty = true,
    Callback = function(text) S.codeText = tostring(text or "") end,
})
UI.ButtonRow(ClaimBox, {
    { Text = "Redeem", Func = function() RX.redeemCode(S.codeText) end },
    { Text = "VIP Claim", Func = function() RX.act("vipClaim"); RX.notify("vip claim") end },
})

local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rDaily = UI.Row(RewardsStatus, { Label = "Daily Ready", Right = "Badge", Value = "no", Tone = "Neutral" })
ui.rAdvent = UI.Row(RewardsStatus, { Label = "Advent", Right = "Badge", Value = "no", Tone = "Neutral" })
ui.rQuest = UI.Row(RewardsStatus, { Label = "Daily Quests", Value = "—" })
ui.rMessage = UI.Row(RewardsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PLAYER TAB =====================
local PlayerTab = Window:AddTab("Player", "user")
local UtilBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
ui.antiAfkToggle = UtilBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v) S.antiAfk = v == true; RX.savePrefs() end,
})
UI.ButtonRow(UtilBox, {
    { Text = "Go To Plot", Func = function() RX.goTo("plot") end },
    { Text = "Go To Curl", Func = function() RX.goTo("curl") end },
})
UI.ButtonRow(UtilBox, {
    { Text = "Go To Free Egg", Func = function() RX.goTo("freeegg") end },
    { Text = "Collect Now", Func = function() RX.act("collectAll"); RX.notify("collect") end },
})
local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Info", "activity")
ui.pHealth = UI.Row(PlayerStatus, { Label = "Health", Value = "100" })
ui.pPlot = UI.Row(PlayerStatus, { Label = "Plot", Value = "—" })
ui.pPos = UI.Row(PlayerStatus, { Label = "Position", Value = "—", Last = true })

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
        local c = rawget(getgenv(), "__FrutuosoTossControl")
        if c then pcall(function() c:Invoke("Unload") end) else pcall(function() Library:Unload() end) end
    end,
})

local InterfaceBox = UI:ControlBox(ConfigTab, "Left", "Interface", "monitor")
local ConfigStatus = UI:StatusBox(ConfigTab, "Right", "Status", "activity")
local SizeRow = UI.Row(ConfigStatus, { Label = "Window", Value = "—", Last = true })
local function RefreshSizeLabel()
    local Frame = Window.MainFrame
    if not Frame then return end
    local Abs, Size = Frame.AbsolutePosition, Frame.AbsoluteSize
    pcall(function()
        SizeRow:SetValue(string.format(
            "%d×%d @ %d,%d",
            math.floor(Size.X / Library.DPIScale + 0.5),
            math.floor(Size.Y / Library.DPIScale + 0.5),
            math.floor(Abs.X + 0.5),
            math.floor(Abs.Y + 0.5)
        ))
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
    Callback = function(Value) Library:SetToggleButtonVisible(Value == true) end,
})
InterfaceBox:AddToggle("DisplayIsland", {
    Text = "Display Island",
    Default = true,
    Callback = function(Value) Library:SetIslandEnabled(Value == true) end,
})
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

local ThemingBox = UI:ControlBox(ConfigTab, "Left", "Theming", "paintbrush")
local function BindThemeColor(LabelText, SchemeKey, PickerIdx)
    local Row = ThemingBox:AddLabel(LabelText)
    Row:AddColorPicker(PickerIdx, {
        Default = Library.Scheme[SchemeKey],
        Title = LabelText,
        Callback = function(Color)
            Library.Scheme[SchemeKey] = Color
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
    local d = RX.data()
    local ls = P:FindFirstChild("leaderstats")
    local moneyRate = "—"
    local strengthLS = nil
    if ls then
        local ms = ls:FindFirstChild("Money/s")
        local st = ls:FindFirstChild("Strength")
        if ms then moneyRate = "+$" .. tostring(ms.Value) .. "/s" end
        if st then strengthLS = st.Value end
    end
    local cash = d and d.Cash or 0
    local strength = d and d.Strength or strengthLS or 0
    local tosses = d and d.Tosses or 0
    local hatched = d and d.Hatched or 0
    local best = d and d.Best or 0
    if ui.farmTiles then
        pcall(function() ui.farmTiles:Set("cash", UI.Fmt.Num and UI.Fmt.Num(cash) or tostring(math.floor(cash))) end)
        pcall(function() ui.farmTiles:Set("strength", tostring(math.floor(tonumber(strength) or 0))) end)
        pcall(function() ui.farmTiles:Set("tosses", tostring(tosses)) end)
    end
    if ui.fPhase then ui.fPhase:SetValue(tostring(S.tossPhase), S.tossPhase == "tap" and "Success" or (S.tossPhase == "blocked" and "Warning" or "Neutral")) end
    if ui.fBest then ui.fBest:SetValue(string.format("%.1f", tonumber(best) or 0)) end
    if ui.fHatched then ui.fHatched:SetValue(tostring(hatched)) end
    if ui.fIncome then ui.fIncome:SetValue(moneyRate) end
    if ui.fClicks then ui.fClicks:SetValue(tostring(S.clicks)) end
    if ui.fBoosts then ui.fBoosts:SetValue(tostring(S.boosts)) end
    if ui.fSold then ui.fSold:SetValue(tostring(S.soldPets)) end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.sTiles and d then
        pcall(function() ui.sTiles:Set("cash", UI.Fmt.Num and UI.Fmt.Num(cash) or tostring(math.floor(cash))) end)
        pcall(function() ui.sTiles:Set("slots", tostring(d.Slots or 0)) end)
        pcall(function() ui.sTiles:Set("upgrades", tostring(S.upgrades)) end)
        local benchIdx = math.clamp((tonumber(d.Bench) or 0) + 1, 1, 100)
        local benchName = "—"
        local cfg = RX.mod().Config
        if cfg and cfg.Benches and cfg.Benches[benchIdx] then benchName = tostring(cfg.Benches[benchIdx].name) end
        ui.sPower:SetValue("Lv " .. tostring(d.Power or 0))
        ui.sBoost:SetValue("Lv " .. tostring(d.Boost or 0))
        ui.sBench:SetValue(benchName)
        local Trails = RX.mod().Trails
        local worn = nil
        if Trails and Trails.worn then local okw, w = pcall(Trails.worn, d) if okw then worn = w end end
        ui.sTrail:SetValue(tostring(worn or "—"))
        ui.sMessage:SetValue(S.message ~= "" and S.message or "—")
    end

    if ui.petTiles then
        pcall(function() ui.petTiles:Set("pets", tostring(RX.countPets())) end)
        pcall(function() ui.petTiles:Set("eggs", tostring(RX.countEggs())) end)
        pcall(function() ui.petTiles:Set("slots", tostring(d and d.Slots or 0)) end)
    end
    local M = RX.mod()
    if ui.peDaily then
        local ready = M.State and M.State.dailyReady
        ui.peDaily:SetValue(ready and "ready" or "no", ready and "Success" or "Neutral")
    end
    if ui.peFree then
        local fes = workspace:FindFirstChild("FreeEggs")
        local stand = fes and fes:FindFirstChild("FreeEggStand")
        local center = stand and stand:FindFirstChild("FreeEggCenter")
        local prompt = center and center:FindFirstChild("OpenFreeEgg")
        local open = prompt and prompt.Enabled
        ui.peFree:SetValue(open and "open" or "wait", open and "Success" or "Neutral")
    end
    if ui.peMessage then ui.peMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.rDaily then
        local ready = M.State and M.State.dailyReady
        ui.rDaily:SetValue(ready and "yes" or "no", ready and "Success" or "Neutral")
        local adv = M.State and M.State.adventReady
        ui.rAdvent:SetValue(adv and "yes" or "no", adv and "Warning" or "Neutral")
        if ui.rQuest then
            local q = M.State and M.State.data and M.State.data.DailyQuest
            local txt = "—"
            if type(q) == "table" and type(q.Ids) == "table" then
                local done, total = 0, 0
                for i, id in pairs(q.Ids) do
                    total = total + 1
                    if q.Claimed and q.Claimed[i] then done = done + 1 end
                end
                txt = tostring(done) .. "/" .. tostring(total)
            end
            ui.rQuest:SetValue(txt)
        end
        ui.rMessage:SetValue(S.message ~= "" and S.message or "—")
    end

    if ui.pHealth then
        local ch = P.Character
        local hum = ch and ch:FindFirstChildOfClass("Humanoid")
        ui.pHealth:SetValue(tostring(hum and math.floor(hum.Health) or 0))
        local root = RX.root()
        ui.pPlot:SetValue(tostring(P:GetAttribute("Plot") or (d and d.Plot) or "—"))
        ui.pPos:SetValue(root and string.format("%d,%d,%d", math.floor(root.Position.X), math.floor(root.Position.Y), math.floor(root.Position.Z)) or "—")
    end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoTossState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoTossControl"
control.Parent = stateGui
getgenv().__FrutuosoTossControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    pcall(function()
        if P:GetAttribute("Benching") then RX.act("bench", false) end
    end)
    S.autoToss = false
    S.autoLift = false
    S.autoCollect = false
    S.autoHatch = false
    S.autoEquipBest = false
    S.autoFreeEgg = false
    S.autoRebirth = false
    S.autoDaily = false
    S.autoIndex = false
    S.autoVip = false
    pcall(function() UI:Destroy() end)
    if rawget(getgenv(), "__FrutuosoTossControl") == control then
        getgenv().__FrutuosoTossControl = nil
    end
    if rawget(getgenv(), "__frutuosoTossDebug") then
        getgenv().__frutuosoTossDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local d = RX.data()
    local M = RX.mod()
    return {
        ok = true,
        alive = S.alive,
        autoToss = S.autoToss,
        autoLift = S.autoLift,
        autoCollect = S.autoCollect,
        autoTwoX = S.autoTwoX,
        autoHatch = S.autoHatch,
        autoEquipBest = S.autoEquipBest,
        autoFreeEgg = S.autoFreeEgg,
        autoRebirth = S.autoRebirth,
        autoSell = S.autoSell,
        autoPlot = S.autoPlot,
        autoLiftUpgrade = S.autoLiftUpgrade,
        autoTrail = S.autoTrail,
        autoDaily = S.autoDaily,
        autoQuest = S.autoQuest,
        autoAdvent = S.autoAdvent,
        autoIndex = S.autoIndex,
        autoVip = S.autoVip,
        antiAfk = S.antiAfk,
        tossPhase = S.tossPhase,
        message = S.message,
        clicks = S.clicks,
        boosts = S.boosts,
        soldPets = S.soldPets,
        upgrades = S.upgrades,
        tossDelay = S.tossDelay,
        hasState = M.State ~= nil,
        hasToss = M.Toss ~= nil,
        canStart = M.Toss and M.Toss.canStart and M.Toss.canStart() or false,
        benching = P:GetAttribute("Benching") == true,
        tossing = P:GetAttribute("Tossing") == true,
        running = M.State and M.State.run ~= nil or false,
        cash = d and d.Cash or 0,
        strength = d and d.Strength or 0,
        tosses = d and d.Tosses or 0,
        hatched = d and d.Hatched or 0,
        best = d and d.Best or 0,
        zoneBest = d and d.ZoneBest or 0,
        throwPower = d and d.ThrowPower or 0,
        pets = RX.countPets(),
        eggs = RX.countEggs(),
        plot = P:GetAttribute("Plot"),
    }
end

local function setToggle(field, key, value)
    S[field] = value == true
    if key and ui[key] then pcall(function() ui[key]:SetValue(value == true) end) end
    -- sair do banco da Curl quando o Auto Lift e desligado
    if field == "autoLift" and not S[field] then
        if P:GetAttribute("Benching") then RX.act("bench", false) end
        S.lastBubble = nil
    end
    RX.savePrefs()
end

control.OnInvoke = function(cmd, arg)
    local ok, res = pcall(function()
        if cmd == "Status" then
            return RX.statusTable()
        elseif cmd == "Start" then
            setToggle("autoToss", "autoTossToggle", true)
            setToggle("autoCollect", "autoCollectToggle", true)
            setToggle("autoHatch", "autoHatchToggle", true)
            S.nextTossAt = 0
            return { ok = true }
        elseif cmd == "Stop" then
            setToggle("autoToss", "autoTossToggle", false)
            setToggle("autoLift", "autoLiftToggle", false)
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoToss" then setToggle("autoToss", "autoTossToggle", v)
                    elseif k == "autoLift" then setToggle("autoLift", "autoLiftToggle", v)
                    elseif k == "autoCollect" then setToggle("autoCollect", "autoCollectToggle", v)
                    elseif k == "autoTwoX" then setToggle("autoTwoX", "autoTwoXToggle", v)
                    elseif k == "autoHatch" then setToggle("autoHatch", "autoHatchToggle", v)
                    elseif k == "autoEquipBest" then setToggle("autoEquipBest", "autoEquipToggle", v)
                    elseif k == "autoFreeEgg" then setToggle("autoFreeEgg", "autoFreeEggToggle", v)
                    elseif k == "autoRebirth" then setToggle("autoRebirth", "autoRebirthToggle", v)
                    elseif k == "autoSell" then setToggle("autoSell", "autoSellToggle", v)
                    elseif k == "autoPlot" then setToggle("autoPlot", "autoPlotToggle", v)
                    elseif k == "autoLiftUpgrade" then setToggle("autoLiftUpgrade", "autoLiftUpgradeToggle", v)
                    elseif k == "autoUpgrade" then
                        setToggle("autoPlot", "autoPlotToggle", v)
                        setToggle("autoLiftUpgrade", "autoLiftUpgradeToggle", v)
                    elseif k == "autoTrail" then setToggle("autoTrail", "autoTrailToggle", v)
                    elseif k == "autoDaily" then setToggle("autoDaily", "autoDailyToggle", v)
                    elseif k == "autoQuest" then setToggle("autoQuest", "autoQuestToggle", v)
                    elseif k == "autoAdvent" then setToggle("autoAdvent", "autoAdventToggle", v)
                    elseif k == "autoIndex" then setToggle("autoIndex", "autoIndexToggle", v)
                    elseif k == "autoVip" then setToggle("autoVip", "autoVipToggle", v)
                    elseif k == "antiAfk" then setToggle("antiAfk", "antiAfkToggle", v)
                    elseif k == "tossDelay" then S.tossDelay = tonumber(v) or 0.7
                    end
                end
            end
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "toss" then S.autoToss = true; S.nextTossAt = 0; return { ok = true } end
            if action == "lift" then RX.act("bench", true); return { ok = true } end
            if action == "unlift" then RX.act("bench", false); return { ok = true } end
            if action == "collect" then RX.act("collectAll"); return { ok = true } end
            if action == "equipBest" then RX.act("equipBest"); return { ok = true } end
            if action == "freeEgg" then RX.act("freeEgg"); return { ok = true } end
            if action == "rebirth" then RX.act("rebirth"); return { ok = true } end
            if action == "daily" then RX.act("daily"); return { ok = true } end
            if action == "indexAll" then RX.act("indexClaim", "all"); return { ok = true } end
            if action == "vip" then RX.act("vipClaim"); return { ok = true } end
            if action == "afk" then RX.act("afk", false); return { ok = true } end
            if action == "sell" then S.lastSell = 0; RX.sellTick(); return { ok = true } end
            if action == "upgrade" then S.lastUpgrade = 0; RX.upgradeTick(); return { ok = true } end
            if action == "upgradeplot" then RX.act("unlock"); return { ok = true } end
            if action == "upgradelift" then RX.act("upgrade", "Bench"); return { ok = true } end
            if action == "equiptrail" then RX.equipBestTrail(); return { ok = true } end
            if action == "unlock" then RX.act("unlock"); return { ok = true } end
            if action == "trail" then S.lastTrail = 0; RX.trailTick(); return { ok = true } end
            if action == "advent" then RX.act("advent"); return { ok = true } end
            if action == "quests" then S.lastQuest = 0; RX.questTick(); return { ok = true } end
            if action == "boost" then RX.boostTick(); return { ok = true } end
            if action:sub(1, 4) == "code" then RX.redeemCode(action:sub(5)); return { ok = true } end
            if action == "goplot" then RX.goTo("plot"); return { ok = true } end
            if action == "gocurl" then RX.goTo("curl"); return { ok = true } end
            if action == "gofreeegg" then RX.goTo("freeegg"); return { ok = true } end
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
setToggle("autoToss", "autoTossToggle", S.autoToss)
setToggle("autoLift", "autoLiftToggle", S.autoLift)
setToggle("autoCollect", "autoCollectToggle", S.autoCollect)
setToggle("autoTwoX", "autoTwoXToggle", S.autoTwoX)
setToggle("autoHatch", "autoHatchToggle", S.autoHatch)
setToggle("autoEquipBest", "autoEquipToggle", S.autoEquipBest)
setToggle("autoFreeEgg", "autoFreeEggToggle", S.autoFreeEgg)
setToggle("autoRebirth", "autoRebirthToggle", S.autoRebirth)
setToggle("autoSell", "autoSellToggle", S.autoSell)
setToggle("autoPlot", "autoPlotToggle", S.autoPlot)
setToggle("autoLiftUpgrade", "autoLiftUpgradeToggle", S.autoLiftUpgrade)
setToggle("autoTrail", "autoTrailToggle", S.autoTrail)
setToggle("autoDaily", "autoDailyToggle", S.autoDaily)
setToggle("autoQuest", "autoQuestToggle", S.autoQuest)
setToggle("autoAdvent", "autoAdventToggle", S.autoAdvent)
setToggle("autoIndex", "autoIndexToggle", S.autoIndex)
setToggle("autoVip", "autoVipToggle", S.autoVip)
setToggle("antiAfk", "antiAfkToggle", S.antiAfk)

getgenv().__frutuosoTossDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

RX.refreshLabels()
pcall(RefreshSizeLabel)

task.spawn(function()
    while S.alive do
        if S.autoToss or S.autoLift then
            pcall(RX.tossStep)
            pcall(RX.liftStep)
            task.wait(0.012)
        else
            task.wait(0.1)
        end
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.collectTick)
        pcall(RX.hatchTick)
        pcall(RX.equipTick)
        pcall(RX.freeEggTick)
        pcall(RX.claimTick)
        pcall(RX.boostTick)
        pcall(RX.sellTick)
        pcall(RX.upgradeTick)
        pcall(RX.trailTick)
        pcall(RX.adventTick)
        pcall(RX.questTick)
        task.wait(0.12)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.refreshLabels)
        pcall(RefreshSizeLabel)
        task.wait(0.28)
    end
end)

print("[Frutuoso HUB] Throw An Egg Into Space loaded (" .. tostring(game.PlaceId) .. ")")
