-- [[ Frutuoso HUB - Prison Prestige ]]
-- Official [PETS] Prison Prestige script (PlaceId 118498056395882) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library + UIKit.
-- Tabs: Farm - Upgrades - Rewards - Teleport - Config
-- Headless control: ScreenGui FrutuosoPrisonPrestigeState > BindableFunction FrutuosoPrisonPrestigeControl
--   Status - Configure - Pause - Unload
-- Game notes: docs/jogos/prison_prestige/analise.md (+ testes.md)

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local HttpService = game:GetService("HttpService")
local P = Players.LocalPlayer

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local okState, state = pcall(function() return box and box:FindFirstChild("FrutuosoPrisonPrestigeState") end)
        if okState and state then
            local c = state:FindFirstChild("FrutuosoPrisonPrestigeControl")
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
    for _, url in ipairs(urls) do
        local sep = url:find("?", 1, true) and "&" or "?"
        for attempt = 1, 2 do
            local okGet, fetched = pcall(function() return game:HttpGet(url .. sep .. "t=" .. os.time()) end)
            if okGet and type(fetched) == "string" and #fetched >= minBytes and not fetched:find("^404") then
                return fetched
            end
            lastErr = url .. " (" .. tostring(okGet and type(fetched) == "string" and #fetched or 0) .. " bytes)"
            if attempt < 2 then task.wait(0.4) end
        end
    end
    return nil, lastErr
end

local Library, UI
do
    local src, err = fetchRemoteSource({
        WORKER_BASE .. "/dl/Library.lua",
        "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua",
    }, 700000)
    assert(src, "[Frutuoso HUB] failed to load the Library: " .. tostring(err))
    local fn, cerr = loadstring(src, "=FrutuosoHUB")
    assert(fn, "Failed to compile Frutuoso HUB: " .. tostring(cerr))
    Library = fn()
    assert(Library and Library.CreateWindow, "Frutuoso HUB did not load")
    local ksrc, kerr = fetchRemoteSource({
        WORKER_BASE .. "/dl/games/ui_kit.lua",
        "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/UIKit.luau",
    }, 60000)
    assert(ksrc, "FrutuosoUIKit: " .. tostring(kerr))
    local kfn, kcerr = loadstring(ksrc, "=FrutuosoUIKit")
    assert(kfn, "FrutuosoUIKit: " .. tostring(kcerr))
    UI = kfn().new(Library)
end

--// ===================== GAME =====================
local G = {}
G.PP = RS:WaitForChild("PPPrison")
G.Action = G.PP:WaitForChild("Action")          -- SellAll, Rankup, PickUpgrade, MineUpgrade, MineHome...
G.Pets = G.PP:WaitForChild("PetsRemote")         -- Open / Buy / Wear
G.MC = RS:WaitForChild("MC")
G.McRemotes = G.MC:WaitForChild("Remotes")
G.Mine = G.McRemotes:WaitForChild("Action")       -- "mine", block
G.Select = G.McRemotes:WaitForChild("SelectSlot") -- hotbar slot
G.Move = G.McRemotes:WaitForChild("MoveItem")     -- from, to, count, seq
G.Kits = G.McRemotes:WaitForChild("Kits")         -- InvokeServer("list") / ("claim", name)
G.Build = G.PP:WaitForChild("Build")              -- "Use" chest (opens from any distance), "Move","c",i,true, "Close"
G.Enchanting = G.McRemotes:WaitForChild("Enchanting") -- "anvil" (list) / "repair", "<index>:mat" | "<index>:<slot>"
G.ShopData = require(G.PP:WaitForChild("ShopData"))
G.ItemConfig = require(G.MC:WaitForChild("ItemConfig"))
G.ClientState = require(G.MC:WaitForChild("ClientState"))
G.Prestige = require(G.PP:WaitForChild("Prestige"))
G.MineOptions = require(G.PP:WaitForChild("MineOptions"))
do
    local ok, mod = pcall(require, G.PP:WaitForChild("MineMixes"))
    G.MineMixes = ok and mod or nil
end
G.PickPerks = require(G.PP:WaitForChild("PickPerks"))
G.PetList = require(G.PP:WaitForChild("PetList"))
G.Rewards = require(G.PP:WaitForChild("Rewards"))
G.MerchantRemote = G.PP:WaitForChild("MerchantRemote")
G.BMRemote = G.PP:WaitForChild("BlackMarketRemote", 10)
do
    local ok, mod = pcall(require, G.PP:WaitForChild("Merchant"))
    G.MerchantData = ok and mod or nil
    local okB, bmod = pcall(require, G.PP:WaitForChild("BlackMarket", 10))
    G.BlackMarketData = okB and bmod or nil
end

--// ===================== STATE =====================
local S = {
    alive = true,
    -- mining
    autoMine = false,
    blocksPerSec = 10,        -- the server counts at most ~10 blocks/s (extra shots are dropped)
    reach = 14,               -- studs (REACH_MINE = 15.3)
    followBlocks = true,      -- hop to the next blocks when none are in reach
    mineWhere = "My Mine",    -- "My Mine" (SellAll) or "PvP Mine" (sell signs)
    fleeHp = 50,              -- PvP mine: % health that sends you to spawn
    -- mobs
    autoKill = false,
    onlyMine = true,          -- only mobs from your own spawners
    autoSword = true,         -- hold a sword; claim the free PvP kit when none is left
    autoDrops = false,        -- sell mob drops at the shop
    autoKits = false,         -- Money kit (daily) when ready
    autoRepair = true,        -- anvil repair below 50% (Diamond, or a second sword from the PvP kit)
    autoCollect = true,       -- walk over your mob drops (the server picks them up by proximity)
    quiet = true,             -- hide the chat lines / banners the automation causes (sales, claims, ranks)
    autoChests = false,       -- empty the hopper-fed chests of your farm and sell the drops
    chestEvery = 20,          -- floor: never collect more often than this
    chestTarget = 1500,       -- synergy: collect once about this many items have piled up in the chests
    chestMax = 90,            -- ceiling: never wait longer than this between collections
    -- selling / ranks
    autoSell = false,
    sellAt = 30,              -- ore slots (of 36)
    autoRank = false,
    keepCoins = 0,
    autoPrestige = false,
    -- upgrades
    autoPick = true,
    pickOrder = { "Speed", "Fortune", "TokenDetector", "Perks" },
    autoMineUp = false,
    abOffByScript = false,     -- the spawner cycle turned the abilities off and must turn them back on
    autoSpawnerBuy = true,
    spawnerPack = 64,          -- how many Bedrock Golem spawners per cycle (1..64)
     -- 64 Bedrock Golem spawners at a time, paid from the bank, levelled to 6 and merged
    autoKeys = true,           -- opens Christmas/Ancient/Mythical keys once there are keyMin of a kind (your auto-delete filter applies)
    keyMin = 50,
    autoMinions = true,        -- "Max All Minions": buys every minion upgrade the pocket money pays for (never the bank)
    autoBlackMarket = true,    -- buys every Black Market item in stock (Enchanted Golden Apple etc.) each rotation
    autoMerchant = true,       -- buys every Traveling Merchant boost while he is at spawn (up to LIMIT each)
    autoMaster = true,         -- at Prestige 100 + rank Z: Master Prestige (with Auto Prestige on)
    useBank = true,            -- prestige: coins above its price go to /bank first (deposit only, never withdraws)
    autoPickPrestige = true,   -- pickaxe "Prestige All" whenever the pickaxe level allows it
    autoMineLetter = true,     -- always select the best unlocked Mine Letter (highest rank/prestige)
    -- rewards
    autoClaim = false,
    autoPets = false,
    keepTokens = 0,
    autoWear = false,
    wearBy = "Money",
    antiAfk = true,
    -- runtime
    kills = 0, dropsSold = 0, signSells = 0, kitClaims = 0, flees = 0,
    chestBusy = false, chestHome = false, chestStarted = 0, nextChests = 0, chestRuns = 0, chestStacks = 0, chestCoins = 0, chestItems = 0,
    chestRate = 0, chestLastDone = 0, chestWatch = false, chestAbort = false, chestBlocked = false,
    useSellWand = false, wandSales = 0, wandChestPos = {}, wandRestocks = 0,
    floorHop = true, floorHopAt = 0, floorSpots = {}, floorHops = 0,
    worldMode = "Off", worldBusy = false, buySel = {}, dLeaveWave = 0, dLeaveHp = 50, dPillar = true, dPillarInside = true,
    -- "Pillars (rotate)" moves between the pillars; "Saved spot" parks at one spot (offset from the dungeon's pivot).
    -- Default spot: inside the base of a pillar where no mob reached Nickolas (measured Dec 31, wave 14, full hp)
    dSpotMode = "Pillars (rotate)", dSaved = { 86.35, -44.07, 13.55 }, reaperDiff = 1, bossArc = 0.12,
    buy_essence = false, buy_void = false, buy_souls = false, buy_dungeon = false,
    autoAdmin = false, adminOn = false, adminNext = 0, adminSpawnAt = 0, adminScanAt = 0, adminMined = 0,
    repairs = 0, nextRepair = 0, killPos = false, collecting = false, nextCollect = 0, collected = 0, mobHit = setmetatable({}, { __mode = "k" }),
    nextKill = 0, nextDrops = 0, nextKit = 0, nextSword = 0, nextSign = 0, fleeUntil = 0,
    mined = 0, sold = 0, ranks = 0, pickBuys = 0, mineBuys = 0, pets = 0, resets = 0,
    startCoins = 0, startBlocks = 0, startAt = os.clock(),
    nextMine = 0, nextSell = 0, nextRank = 0, nextPick = 0, nextMineUp = 0, nextClaim = 0, nextPet = 0, nextMineInfo = 0, nextMineSelect = 0, nextAutoLetter = 0,
    nextMerchant = 0, merchantBuys = 0, merchantActive = false, merchantEnds = 0, merchantVisit = 0, merchantPending = nil, merchantBlock = {}, merchantBoughtAt = nil,
    lastShot = setmetatable({}, { __mode = "k" }), mineInfo = {}, mineInfoAt = 0, blkLast = -1, blkLastAt = 0, blkRate = 0,
    visitHost = nil, visitSelling = false, visitSellAt = 0, visitSellTries = 0, visitTries = 0, visitUnavail = {},
    publicMines = {}, publicMineMap = {}, publicMineChoice = nil, nextPublicRefresh = 0,
    nextPrestige = 0, nextHop = 0, nextSlot = 0, nextWear = 0,
    pickBlock = {}, mineBlock = {},
    status = "idle", last = "",
}
local PREF_KEYS = { "autoMine", "blocksPerSec", "reach", "followBlocks", "autoSell", "sellAt",
    "autoRank", "keepCoins", "autoPrestige", "autoPick", "pickOrder", "autoMineUp", "autoClaim", "autoPets",
    "keepTokens", "autoWear", "wearBy", "antiAfk", "mineWhere", "fleeHp", "autoKill", "onlyMine", "autoSword",
    "autoDrops", "autoKits", "autoRepair", "autoCollect", "autoChests", "chestEvery", "chestTarget", "chestMax", "quiet", "autoMerchant", "autoMinions", "autoBlackMarket", "autoKeys", "keyMin", "autoSpawnerBuy", "spawnerPack", "abOffByScript", "autoMineLetter", "autoPickPrestige", "autoMaster", "useBank", "useSellWand", "wandChestPos", "autoAdmin", "floorHop",
    "worldMode", "buySel", "dLeaveWave", "dLeaveHp", "dPillar", "dPillarInside", "dSpotMode", "dSaved", "buy_essence", "buy_void", "buy_souls", "buy_dungeon", "reaperDiff", "bossArc" }
-- one settings file per Roblox account: two accounts on the same PC used to share (and overwrite) one file
local PREF_FILE = "FrutuosoPrisonPrestige/prefs_v1_" .. tostring(P.UserId) .. ".json"

local RX = {}
local ui = {}

--// ===================== HELPERS =====================
function RX.fmt(n)
    n = tonumber(n) or 0
    local a = math.abs(n)
    for _, u in ipairs({ { 1e15, "Q" }, { 1e12, "T" }, { 1e9, "B" }, { 1e6, "M" }, { 1e3, "K" } }) do
        if a >= u[1] then return string.format("%.2f%s", n / u[1], u[2]) end
    end
    return tostring(math.floor(n))
end

function RX.parseAmount(v)
    local s = tostring(v or ""):gsub("[%s,]", ""):upper()
    local num, suf = s:match("^([%d%.]+)([KMBTQ]?)$")
    num = tonumber(num)
    if not num then return nil end
    return math.floor(num * (({ K = 1e3, M = 1e6, B = 1e9, T = 1e12, Q = 1e15 })[suf] or 1))
end

function RX.attr(name, default)
    local v = tonumber(P:GetAttribute(name))
    if v == nil then return default end
    return v
end

function RX.stat(name)
    local ls = P:FindFirstChild("leaderstats")
    local v = ls and ls:FindFirstChild(name)
    return v and tonumber(v.Value) or 0
end

function RX.say(msg)
    S.last = tostring(msg)
end

function RX.tryBox(name, fn)
    -- Blindagem do menu: cada caixa e montada dentro de pcall; uma caixa que falha (ex.: um
    -- AddDropdown que exige capability) nao derruba o resto do menu nem as outras abas.
    local ok, err = pcall(fn)
    if not ok then
        S.boxErr = tostring(name) .. ": " .. tostring(err)
        pcall(RX.say, "menu box failed (" .. tostring(name) .. "): " .. tostring(err))
    end
    return ok
end

function RX.root()
    local char = P.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChildOfClass("Humanoid")
    if not root or not hum or hum.Health <= 0 then return nil end
    return root
end

-- the mine scans (nearest/next block, grid, floor hop) ran folder:GetChildren() 3-4 times per 0.1 s tick;
-- one shared list per folder, refreshed every 0.2 s
function RX.blockList(folder)
    local c = RX._blk
    local now = os.clock()
    if c and c.folder == folder and now - c.at < 0.2 then return c.list end
    local list = folder:GetChildren()
    RX._blk = { folder = folder, at = now, list = list }
    return list
end

function RX.blocksFolder()
    local map = workspace:FindFirstChild("PrisonPrestigeMap")
    local mine = map and map:FindFirstChild("Mine")
    return mine and mine:FindFirstChild("Blocks")
end

-- measured: the server counts every shot down to ~0.095 s between blocks (~10/s); faster shots are dropped
function RX.gap()
    return math.max(0.095, 1 / math.max(1, S.blocksPerSec))
end

-- the server only counts "mine" with a pickaxe in hand (attribute Held)
function RX.ensurePick()
    if tostring(P:GetAttribute("Held") or ""):find("pickaxe") then return true end
    if os.clock() < S.nextSlot then return false end
    S.nextSlot = os.clock() + 0.5
    local slots = G.ClientState.slots or {}
    for i = 1, (G.ItemConfig.HOTBAR or 9) do
        local s = slots[i]
        if s and type(s.id) == "string" and s.id:find("pickaxe") then
            pcall(function() G.Select:FireServer(i) end)
            return false
        end
    end
    S.status = "no pickaxe in the hotbar"
    return false
end

function RX.oreSlots()
    local slots = G.ClientState.slots or {}
    local n = 0
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = slots[i]
        local id = s and type(s.id) == "string" and s.id or ""
        if (tonumber(s and s.count) or 0) > 0 and (id:sub(1, 5) == "loot:" or id:sub(1, 6) == "block:") then
            n = n + 1
        end
    end
    return n
end

--// ===================== MINE HELPERS =====================
function RX.mineLetterName(index)
    local n = tonumber(index) or 1
    -- Nomes calculados aqui (A..Z, P1..Pn), sem G.MineMixes.letter: chamar funcao de modulo do jogo
    -- a partir do nosso thread derruba a identidade dele em executor de identidade baixa (Delta) e
    -- o proximo Instance.Parent falha com "lacking capability Plugin" (menu pela metade).
    if n >= 101 then return "P" .. tostring(n - 100) end
    if n >= 1 and n <= 26 then return string.char(64 + n) end
    return tostring(n)
end

function RX.mineReach()
    -- Local: alcance das minas P = atributo Prestige (0..100), sem G.Prestige.mineReach(P)
    local reach = math.floor(tonumber(P:GetAttribute("Prestige")) or 0)
    if reach < 0 then reach = 0 end
    if reach > 100 then reach = 100 end
    return reach
end

function RX.mineLetterOptions()
    local out = {}
    local count = math.clamp(tonumber(G.MineMixes and G.MineMixes.COUNT) or 26, 1, 26)
    local rank = math.clamp(math.floor(tonumber(P:GetAttribute("RankIndex")) or 1), 1, count)
    -- o que o clampTo do jogo liberava: A..letra do RankIndex e P1..P{reach} (tudo local)
    for i = 1, rank do out[#out + 1] = RX.mineLetterName(i) end
    for i = 1, RX.mineReach() do out[#out + 1] = RX.mineLetterName(100 + i) end
    return out
end

function RX.mineLetterIndex(name)
    name = tostring(name or "")
    local count = tonumber(G.MineMixes and G.MineMixes.COUNT) or 26
    for i = 1, math.clamp(count, 1, 26) do
        if RX.mineLetterName(i) == name then return i end
    end
    for i = 1, RX.mineReach() do
        if RX.mineLetterName(100 + i) == name then return 100 + i end
    end
    return nil
end

function RX.setMineInfo(data)
    if type(data) ~= "table" then return end
    S.mineInfo = data
    S.mineInfoAt = os.clock()
end

function RX.mineResetLeft()
    local mi = S.mineInfo or {}
    local n = tonumber(mi.nextIn)
    if not n or n < 0 then return -1 end
    local elapsed = math.max(0, os.clock() - (S.mineInfoAt or os.clock()))
    return math.max(0, n - elapsed)
end

function RX.mineWaitLeft()
    local mi = S.mineInfo or {}
    local n = tonumber(mi.waitLeft)
    if not n or n < 0 then return 0 end
    local elapsed = math.max(0, os.clock() - (S.mineInfoAt or os.clock()))
    return math.max(0, n - elapsed)
end

function RX.bestMineLetterIndex()
    local count = math.clamp(tonumber(G.MineMixes and G.MineMixes.COUNT) or 26, 1, 26)
    local rank = math.clamp(math.floor(tonumber(P:GetAttribute("RankIndex")) or 1), 1, count)
    local reach = RX.mineReach()
    -- rank unlocks A..Z (index = RankIndex); Prestige unlocks P1..P{n} (sem clampTo do jogo)
    return (reach > 0) and (100 + reach) or rank
end

function RX.bestMineLetterName()
    return RX.mineLetterName(RX.bestMineLetterIndex())
end

function RX.selectMineIndex(target, name)
    target = tonumber(target)
    if not target then RX.say("unknown mine " .. tostring(name)); return end
    name = name or RX.mineLetterName(target)
    local cur = tonumber(P:GetAttribute("MineLetter")) or 1
    if target == cur then return end
    local now = os.clock()
    if now < (S.nextMineSelect or 0) then
        RX.say("mine change already requested"); return
    end
    local waitLeft = RX.mineWaitLeft()
    if waitLeft > 1 then
        RX.say(string.format("mine change on cooldown (%ds)", math.ceil(waitLeft)))
        return
    end
    S.nextMineSelect = now + 61
    S.status = "selecting mine " .. tostring(name)
    pcall(function() G.Action:FireServer("MineSelect", target) end)
    RX.say("mine -> " .. tostring(name))
    task.delay(1.5, function() S.nextMineInfo = 0 end)
end

function RX.selectMineLetter(name)
    local target = RX.mineLetterIndex(name)
    if not target then RX.say("unknown mine " .. tostring(name)); return end
    RX.selectMineIndex(target, name)
end

function RX.refreshMineLetterUI()
    if not (ui and ui.mineLetter) then return end
    local values = RX.mineLetterOptions()
    local key = table.concat(values, ",")
    if S.mineLetterOptionsKey == key then return end
    S.mineLetterOptionsKey = key
    pcall(function() ui.mineLetter:SetValues(values) end)
    local current = RX.mineLetterName(P:GetAttribute("MineLetter") or 1)
    if table.find(values, current) then
        pcall(function() ui.mineLetter:SetValue(current) end)
    end
end

function RX.autoMineLetterTick()
    if (S.adminOn or S.worldBusy) then return end
    RX.refreshMineLetterUI()
    if not S.autoMineLetter then return end
    local now = os.clock()
    if now < (S.nextAutoLetter or 0) then return end
    S.nextAutoLetter = now + 1.5
    local target = RX.bestMineLetterIndex()
    local cur = tonumber(P:GetAttribute("MineLetter")) or 1
    if target == cur then return end
    if now < (S.nextMineSelect or 0) then return end
    if RX.mineWaitLeft() > 1 then return end
    RX.selectMineIndex(target, RX.mineLetterName(target))
end

--// ===================== PUBLIC MINES =====================
function RX.publicMines()
    local out = {}
    for _, pl in ipairs(game.Players:GetPlayers()) do
        if pl ~= P and pl:GetAttribute("MineOpen") == true then
            local rankIdx = tonumber(pl:GetAttribute("RankIndex")) or 0
            local rank = tostring(pl:GetAttribute("Rank") or "?")
            local letter = RX.mineLetterName(pl:GetAttribute("MineLetter") or 1)
            out[#out + 1] = {
                name = pl.Name,
                display = tostring(pl.DisplayName or pl.Name),
                rank = rank,
                rankIndex = rankIdx,
                letter = letter,
                letterIndex = tonumber(pl:GetAttribute("MineLetter")) or 0,
                guests = pl:GetAttribute("MineGuestsMine") == true,
            }
        end
    end
    table.sort(out, function(a, b)
        if a.rankIndex ~= b.rankIndex then return a.rankIndex > b.rankIndex end
        if a.rank ~= b.rank then return a.rank > b.rank end
        if a.letterIndex ~= b.letterIndex then return a.letterIndex > b.letterIndex end
        return a.name:lower() < b.name:lower()
    end)
    return out
end

function RX.publicMineLabel(m)
    return string.format("%s  ·  %s  ·  Mine %s%s", m.rank, m.name, m.letter, m.guests and "" or "  ·  view only")
end

function RX.refreshPublicMines()
    local list = RX.publicMines()
    S.publicMines = list
    local labels, map = {}, {}
    for _, m in ipairs(list) do
        local label = RX.publicMineLabel(m)
        labels[#labels + 1] = label
        map[label] = m
    end
    S.publicMineMap = map
    if #labels == 0 then labels = { "no public mines" } end
    if S.publicMineChoice and not map[S.publicMineChoice] then S.publicMineChoice = nil end
    if ui and ui.publicMines then
        pcall(function() ui.publicMines:SetValues(labels) end)
        local keep = S.publicMineChoice
        if not keep and #list > 0 then
            keep = RX.publicMineLabel(list[1])
            S.publicMineChoice = keep
        end
        pcall(function() ui.publicMines:SetValue(keep) end)
    end
    return list
end

function RX.visitPublicMine(label)
    label = label or S.publicMineChoice
    local m = S.publicMineMap and S.publicMineMap[label]
    if not m then RX.say("select a public mine"); return end
    local pl = game.Players:FindFirstChild(m.name)
    if not pl then RX.say("public mine offline"); RX.refreshPublicMines(); return end
    pcall(function() G.Action:FireServer("MineVisit", m.name) end)
    if m.guests then
        S.mineWhere = "Visitor Mine"
        S.visitHost = m.name
        S.visitTries = 0
        S.visitSelling = false
        S.visitSellAt = 0
        if ui and ui.mineWhere then pcall(function() ui.mineWhere:SetValue("Visitor Mine") end) end
        RX.savePrefs()
    end
    S.status = "visiting " .. m.name .. "'s mine"
    RX.say("visiting " .. m.name .. (m.guests and " (10% tax)" or " (view only)"))
end

function RX.publicTick()
    if (S.adminOn or S.worldBusy) then return end
    local now = os.clock()
    if now < (S.nextPublicRefresh or 0) then return end
    S.nextPublicRefresh = now + 10
    RX.refreshPublicMines()
end

--// ===================== MINING =====================
function RX.nearestBlock(pos, maxDist)
    local folder = RX.blocksFolder()
    if not folder then return nil, math.huge, 0 end
    local best, bestD, count = nil, math.huge, 0
    for _, b in ipairs(RX.blockList(folder)) do
        if b:IsA("BasePart") then
            count = count + 1
            local d = (b.Position - pos).Magnitude
            if d < bestD and d <= maxDist then best, bestD = b, d end
        end
    end
    return best, bestD, count
end

-- the nearest block NOT shot in the last ~0.3 s; with Wide/Deep one shot breaks several, so re-hitting
-- a block that is already gone server-side just wastes shots (measured: 25 shots -> 34 blocks)
function RX.nextMineBlock(pos, maxDist)
    local folder = RX.blocksFolder()
    if not folder then return nil, math.huge, 0 end
    local now = os.clock()
    local best, bestD, count, fallback, fallbackD = nil, math.huge, 0, nil, math.huge
    for _, b in ipairs(RX.blockList(folder)) do
        if b:IsA("BasePart") then
            count = count + 1
            local d = (b.Position - pos).Magnitude
            if d <= maxDist then
                if d < fallbackD then fallback, fallbackD = b, d end
                if now >= (S.lastShot[b] or 0) and d < bestD then best, bestD = b, d end
            end
        end
    end
    if best then return best, bestD, count end
    return fallback, fallbackD, count   -- all nearby were just shot; keep the nearest rather than stall
end

function RX.hopToBlocks(root)
    if os.clock() < S.nextHop then return end
    S.nextHop = os.clock() + 0.6
    local target = RX.nearestBlock(root.Position, math.huge)
    if not target then return end
    -- stand on top of the closest block; short hops keep it close to normal movement
    local goal = target.Position + Vector3.new(0, target.Size.Y / 2 + 3, 0)
    local delta = goal - root.Position
    if delta.Magnitude > 12 then goal = root.Position + delta.Unit * 12 end
    root.CFrame = CFrame.new(goal)
    root.AssemblyLinearVelocity = Vector3.zero
end

-- the MineId of the mine the player is standing in (from the nearest block), or nil
function RX.currentMineId(root)
    local b = RX.nearestBlock(root.Position, math.huge)
    return b and b:GetAttribute("MineId") or nil
end

-- one unit of mining wherever the player is standing (own, PvP or a visited mine)
-- own mine geometry from any block's Grid attribute (x, layer, z; layer 1 = top) and MineInfo depth/size
RX.CELL = 3.4
function RX.ownMineGrid()
    local own = "plot_" .. tostring(P.UserId)
    local folder = RX.blocksFolder()
    if not folder then return nil end
    for _, b in ipairs(RX.blockList(folder)) do
        if b:IsA("BasePart") and b:GetAttribute("MineId") == own then
            local gx, gy, gz = tostring(b:GetAttribute("Grid") or ""):match("^(%d+),(%d+),(%d+)$")
            if gx then
                local info = S.mineInfo or {}
                local depth, size = tonumber(info.depth) or 15, tonumber(info.size) or 64
                local c = RX.CELL
                local x0 = b.Position.X - (tonumber(gx) - 1) * c
                local z0 = b.Position.Z - (tonumber(gz) - 1) * c
                local bottomY = b.Position.Y - (depth - tonumber(gy)) * c
                return { own = own, x0 = x0, z0 = z0, size = size, depth = depth, bottomY = bottomY, topY = bottomY + (depth - 1) * c }
            end
        end
    end
end

-- the same geometry for any mine whose blocks carry Grid (Void, Essence, a visited plot): the depth and size are
-- the deepest layer / widest column ever seen there (kept per mine, the bottom layers may already be gone)
function RX.mineGridFor(id)
    if not id then return nil end
    if id == "plot_" .. tostring(P.UserId) then return RX.ownMineGrid() end
    local folder = RX.blocksFolder()
    if not folder then return nil end
    S.gridSeen = S.gridSeen or {}
    local seen = S.gridSeen[id] or { depth = 0, size = 0 }
    S.gridSeen[id] = seen
    local ref, rgx, rgy, rgz
    for _, b in ipairs(RX.blockList(folder)) do
        if b:IsA("BasePart") and b:GetAttribute("MineId") == id then
            local gx, gy, gz = tostring(b:GetAttribute("Grid") or ""):match("^(%d+),(%d+),(%d+)$")
            gx, gy, gz = tonumber(gx), tonumber(gy), tonumber(gz)
            if gx then
                if gy > seen.depth then seen.depth = gy end
                if gx > seen.size then seen.size = gx end
                if gz > seen.size then seen.size = gz end
                ref, rgx, rgy, rgz = b, gx, gy, gz
            end
        end
    end
    if not ref or seen.depth < 2 or seen.size < 6 then return nil end
    local c = RX.CELL
    local topY = ref.Position.Y + (rgy - 1) * c
    local bottomY = topY - (seen.depth - 1) * c
    return { own = id, x0 = ref.Position.X - (rgx - 1) * c, z0 = ref.Position.Z - (rgz - 1) * c,
        size = seen.size, depth = seen.depth, bottomY = bottomY, topY = topY }
end

-- standing on the mine floor (below the bottom ore layer's centre, inside the mine's footprint)
function RX.atMineFloor(root, g)
    local p = root.Position
    local c = RX.CELL
    if p.X < g.x0 - c or p.X > g.x0 + g.size * c or p.Z < g.z0 - c or p.Z > g.z0 + g.size * c then return false end
    return p.Y < g.bottomY + c * 0.9
end

-- hop to an untouched spot on the top layer, far from the spots already used
function RX.floorHop(root, g)
    local folder = RX.blocksFolder()
    if not folder then return false end
    local minGap = g.size * RX.CELL / 3
    local cands = {}
    for _, b in ipairs(RX.blockList(folder)) do
        if b:IsA("BasePart") and b:GetAttribute("MineId") == g.own then
            local gx, gy, gz = tostring(b:GetAttribute("Grid") or ""):match("^(%d+),(%d+),(%d+)$")
            gx, gy, gz = tonumber(gx), tonumber(gy), tonumber(gz)
            if gy == 1 and gx and gx > 2 and gz > 2 and gx < g.size - 1 and gz < g.size - 1 then
                local far = (Vector3.new(b.Position.X, 0, b.Position.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude >= minGap
                for _, sp in ipairs(S.floorSpots) do
                    if (Vector3.new(b.Position.X, 0, b.Position.Z) - sp).Magnitude < minGap * 0.6 then far = false; break end
                end
                if far then cands[#cands + 1] = b end
            end
        end
    end
    if #cands == 0 then
        if #S.floorSpots > 0 then table.clear(S.floorSpots); return RX.floorHop(root, g) end
        return false
    end
    local b = cands[math.random(1, #cands)]
    table.insert(S.floorSpots, Vector3.new(root.Position.X, 0, root.Position.Z))
    table.insert(S.floorSpots, Vector3.new(b.Position.X, 0, b.Position.Z))
    while #S.floorSpots > 8 do table.remove(S.floorSpots, 1) end
    RX.tp(b.Position + Vector3.new(0, b.Size.Y / 2 + 3, 0))
    S.floorHops = S.floorHops + 1
    return true
end

function RX.mineHere(root, now)
    if S.floorHop and now >= S.floorHopAt and now >= (S.floorCheckAt or 0) then
        S.floorCheckAt = now + 0.8   -- the checks scan every block: not on every 0.1 s mining tick
        -- your own mine, the Void/Essence mines and a visited plot: on the floor, jump to a fresh spot on top
        local id = RX.currentMineId(root)
        local own = "plot_" .. tostring(P.UserId)
        local okMine = id and (id == own or id == "void" or id == "essence"
            or (S.mineWhere == "Visitor Mine" and tostring(id):find("^plot_")))
        local g = okMine and RX.mineGridFor(id) or nil
        if g and RX.atMineFloor(root, g) then
            S.floorHopAt = now + 2
            if RX.floorHop(root, g) then
                S.status = "hit the mine floor - new spot"
                S.nextMine = now + 0.4
                return
            end
        end
    end
    if not RX.ensurePick() then
        if S.status ~= "no pickaxe in the hotbar" then S.status = "equipping pickaxe" end
        return
    end
    local eye = root.Position + Vector3.new(0, 1.5, 0)
    local block, dist, count = RX.nextMineBlock(eye, S.reach)
    if not block then
        if count == 0 then
            S.status = "mine refilling"
        elseif S.followBlocks then
            S.status = "moving to blocks"
            RX.hopToBlocks(root)
        else
            S.status = "no blocks in reach"
        end
        return
    end
    if pcall(function() G.Mine:FireServer("mine", block) end) then
        S.mined = S.mined + 1
        S.lastShot[block] = os.clock() + 0.3
        S.status = string.format("mining  ·  %.1f studs", dist)
    end
end

-- ===== VISITOR MINE: mine inside another player's open-to-guests mine (a game feature; the owner gets a
-- 10% tax, and only mines with MineOpen and MineGuestsMine are used). Sell only works in your own mine,
-- so when the bag fills it goes home, sells, and visits again. =====
function RX.hostValid(name, now)
    local pl = game.Players:FindFirstChild(name)
    if not pl then return false end
    if now < (S.visitUnavail[name] or 0) then return false end
    return pl:GetAttribute("MineOpen") == true and pl:GetAttribute("MineGuestsMine") == true
end

function RX.pickHost(now)
    -- publicMines() is already sorted by RankIndex, Rank and MineLetter, highest first
    for _, m in ipairs(RX.publicMines()) do
        if m.guests and RX.hostValid(m.name, now) then return m.name end
    end
end

function RX.visitStep(root, now)
    local ownId = "plot_" .. tostring(P.UserId)
    local bag = RX.oreSlots()
    -- bag full and auto sell off: do not keep shooting a full inventory
    if not S.visitSelling and bag >= S.sellAt and not S.autoSell then
        S.status = "bag full - enable Auto Sell"
        return
    end
    -- selling phase: bag full -> SellAll where standing (own plot or visitor plot); only go home if not in a mine
    if S.visitSelling or (bag >= S.sellAt and S.autoSell) then
        S.visitSelling = true
        local cur = RX.currentMineId(root)
        if cur and cur:find("^plot_") then
            if S.visitSellAt == 0 then
                pcall(function() G.Action:FireServer("SellAll") end)
                S.sold = S.sold + 1
                S.visitSellAt = now
                S.visitSellTries = 0
                S.status = "selling the haul"
                S.nextMine = now + 1.0
                return
            end
            -- the server answers SellAll asynchronously: only clear the state once the bag really dropped
            if bag < 2 or bag < S.sellAt then
                S.visitSelling = false
                S.visitSellAt = 0
                S.visitSellTries = 0
                S.nextMine = now + 0.5
                return
            end
            if now - S.visitSellAt >= 3.0 then
                if S.visitSellTries < 3 then
                    S.visitSellTries = S.visitSellTries + 1
                    S.visitSellAt = now
                    pcall(function() G.Action:FireServer("SellAll") end)
                    S.sold = S.sold + 1
                    S.status = "still selling the haul"
                else
                    S.status = "sell did not finish - retrying"
                end
            end
            S.nextMine = now + 1.0
            return
        else
            S.visitSellAt = 0
            S.visitSellTries = 0
            pcall(function() G.Action:FireServer("MineHome") end)
            S.status = "returning home to sell"
            S.nextMine = now + 2.5
            return
        end
    end
    -- choose / keep the best host (highest RankIndex, Rank and MineLetter first)
    local bestHost = RX.pickHost(now)
    if not S.visitHost or not RX.hostValid(S.visitHost, now) then
        S.visitHost = bestHost
        S.visitTries = 0
    elseif bestHost and bestHost ~= S.visitHost then
        S.visitHost = bestHost
        S.visitTries = 0
    end
    if not S.visitHost then
        S.status = "no open mines - mining your own"
        if RX.currentMineId(root) ~= ownId then
            pcall(function() G.Action:FireServer("MineHome") end); S.nextMine = now + 2; return
        end
        RX.mineHere(root, now)
        return
    end
    local pl = game.Players:FindFirstChild(S.visitHost)
    local want = pl and ("plot_" .. tostring(pl.UserId))
    if RX.currentMineId(root) ~= want then
        -- not in the host's mine yet: visit; if it keeps failing, drop the host for a while
        S.visitTries = (S.visitTries or 0) + 1
        if S.visitTries > 3 then
            S.visitUnavail[S.visitHost] = now + 60
            S.visitHost = nil
            return
        end
        pcall(function() G.Action:FireServer("MineVisit", S.visitHost) end)
        S.status = "visiting " .. S.visitHost .. "'s mine (10% tax)"
        S.nextMine = now + 2
        return
    end
    S.visitTries = 0
    RX.mineHere(root, now)
end

-- safety net: mining with Auto Sell off and the bag full mines nothing (no warning). After 20 s full, sell
-- once in your own mine (SellAll only works there) and say so
function RX.fullBagTick()
    if not S.autoMine or S.autoSell or S.adminOn or S.worldBusy or S.chestBusy then S.fullSince = nil; return end
    if RX.freeSlots() > 0 then S.fullSince = nil; return end
    local now = os.clock()
    S.fullSince = S.fullSince or now
    if now - S.fullSince < 20 or now < (S.fullSellAt or 0) then return end
    S.fullSellAt = now + 30
    local r = RX.root()
    if r and RX.currentMineId(r) == "plot_" .. tostring(P.UserId) then
        pcall(function() G.Action:FireServer("SellAll") end)
        pcall(RX.sellDrops, "bag full")
        RX.say("bag was full with Auto Sell off - sold once (turn Auto Sell on)")
    else
        RX.say("bag is full and Auto Sell is off - mining stopped")
    end
end

function RX.mineTick()
    if not S.autoMine or (S.adminOn or S.worldBusy) then return end
    if S.adminWaiting then return end   -- no PvP/MineHome teleports while you walk to the Admin portal
    if os.clock() < (S.signBusyUntil or 0) then return end   -- selling at the PvP signs right now
    local now = os.clock()
    if now < S.nextMine then return end
    S.nextMine = now + RX.gap()
    local root = RX.root()
    if not root then S.status = "waiting for character"; return end
    if RX.pvpGuard(root) then return end
    if S.collecting or S.chestHome or S.chestBusy then return end
    if S.autoKill and RX.mobTarget(root) then return end
    if S.mineWhere == "Visitor Mine" then
        RX.visitStep(root, now)
        return
    end
    if S.mineWhere == "PvP Mine" and not RX.atPvpMine(root) then
        S.status = "going to the PvP mine"
        RX.tp(RX.PVP_MINE)
        S.nextMine = now + 0.5
        return
    end
    if S.mineWhere ~= "PvP Mine" and RX.atPvpMine(root) then
        S.status = "going to my mine"
        pcall(function() G.Action:FireServer("MineHome") end)
        S.nextMine = now + 3
        return
    end
    if S.mineWhere == "My Mine" then
        local ownId = "plot_" .. tostring(P.UserId)
        local cur = RX.currentMineId(root)
        if cur and cur ~= ownId then
            S.status = "going to my mine"
            pcall(function() G.Action:FireServer("MineHome") end)
            S.nextMine = now + 3
            return
        end
    end
    RX.mineHere(root, now)
end

-- MineInfo (the server's truth about the mine): total/remaining, auto-refill, reset cooldown, open-to-guests
function RX.mineInfoTick()
    local now = os.clock()
    if now < S.nextMineInfo then return end
    S.nextMineInfo = now + 15
    -- only ask when the quiet proxy can swallow the reply; otherwise the game pops its Mine Info window
    if not RX.quietProxy then return end
    S.mineInfoAskedUntil = now + 3
    pcall(function() G.Action:FireServer("MineInfo") end)
end

--// ===================== SELL / RANK / PRESTIGE =====================
function RX.sellNow(why)
    pcall(function() G.Action:FireServer("SellAll") end)
    S.sold = S.sold + 1
    RX.say("sold" .. (why and (" (" .. why .. ")") or ""))
end

function RX.sellTick()
    if not S.autoSell or (S.adminOn or S.worldBusy) then return end
    -- a chest round sells the ore itself and walks between chests: a sale teleport here would pull it away
    if S.chestBusy or S.collecting or S.spawnerBusy or S.adminWaiting then return end
    local now = os.clock()
    if now < S.nextSell then return end
    local used = RX.oreSlots()
    if used < S.sellAt then return end
    S.nextSell = now + 1.5
    if S.mineWhere == "PvP Mine" then
        RX.signSell(used .. " slots")
        return
    end
    -- with Auto Mine in Visitor Mine, visitStep handles the selling.
    -- With Auto Mine off (or My Mine), Auto Sell still sells where the player stands:
    -- SellAll works in your own plot and in another player's plot (owner gets 10% tax).
    if S.mineWhere == "Visitor Mine" and S.autoMine then return end
    local root = RX.root()
    local cur = root and RX.currentMineId(root) or nil
    if cur and cur:find("^plot_") then
        RX.sellNow(used .. " slots")
        return
    end
    local ownId = "plot_" .. tostring(P.UserId)
    local _, dist = RX.nearestBlock(root and root.Position or Vector3.zero, 40)
    if not root or cur == "wild" or (not cur and dist > 40) then
        pcall(function() G.Action:FireServer("MineHome") end)
        RX.say("going to the mine to sell")
        S.nextSell = now + 3
        return
    end
    RX.sellNow(used .. " slots")
end

-- /bank (Action "Bank", "deposit"|"withdraw", amount): money in it survives a prestige. Measured:
-- plain digit strings work and the Bank attribute updates within ~1 s
function RX.bankMove(kind, amount)
    amount = math.floor(tonumber(amount) or 0)
    if amount < 1 then return false end
    local b0 = RX.attr("Bank", 0)
    pcall(function() G.Action:FireServer("Bank", kind, string.format("%.0f", amount)) end)
    local t = os.clock()
    repeat task.wait(0.1) until RX.attr("Bank", 0) ~= b0 or os.clock() - t > 3
    local moved = RX.attr("Bank", 0) ~= b0
    if moved then
        S.bankMoves = (S.bankMoves or 0) + 1
        RX.say(string.format("bank %s %s", kind, RX.fmt(amount)))
    end
    return moved
end

function RX.rankTick()
    if not S.autoRank then return end
    local now = os.clock()
    if now < S.nextRank then return end
    local cost = RX.attr("RankCost", 0)
    if cost <= 0 or RX.attr("RankIndex", 1) >= 26 then return end
    if RX.stat("Coins") < cost + S.keepCoins then return end
    S.nextRank = now + 0.8
    -- "max" = /rankup max: every rank the coins pay for, in one go and with no window
    pcall(function() G.Action:FireServer("Rankup", "max") end)
    S.ranks = S.ranks + 1
    RX.say("rank up -> " .. tostring(P:GetAttribute("NextRank") or "?"))
end

function RX.prestigeInfo()
    local p = RX.attr("Prestige", 0)
    local okN, need = pcall(G.Prestige.needFor, P, p + 1)
    local okP, price = pcall(G.Prestige.priceOf, P, p + 1)
    local okM, mined = pcall(G.Prestige.mined, P)
    return okN and tonumber(need) or nil, okP and tonumber(price) or nil, okM and tonumber(mined) or nil
end

function RX.prestigeTick()
    if not S.autoPrestige then return end
    -- never in the middle of a spawner cycle (it holds bank money), a fight, the Admin event or a chest round
    if S.spawnerBusy or S.worldBusy or S.adminOn or S.chestBusy or S.bossFinish then return end
    local now = os.clock()
    if now < S.nextPrestige or RX.attr("RankIndex", 1) < 26 then return end
    S.nextPrestige = now + 5
    -- Prestige 100 is the top of normal prestige: from there it is Master Prestige ("mastergo", rank Z),
    -- which sends you back to Prestige 0 / $0 for a permanent sell bonus, a new mine and spawners
    local maxP = tonumber(G.Prestige and G.Prestige.MAX) or 100
    if RX.attr("Prestige", 0) >= maxP then
        if S.autoMaster then RX.masterPrestige() end
        return
    end
    local need, price, mined = RX.prestigeInfo()
    if not (need and price and mined and mined >= need) then return end
    if RX.stat("Coins") < price then return end
    -- a prestige wipes the coins: everything above the price goes to the bank first (only deposits)
    if S.useBank then
        local spare = RX.stat("Coins") - math.ceil(price) - 1000
        if spare >= 1e6 then RX.bankMove("deposit", spare) end
        if RX.stat("Coins") < price then return end
    end
    local p0 = RX.attr("Prestige", 0)
    pcall(function() G.Action:FireServer("Perk", "prestigego", "") end)
    RX.say("prestige " .. (p0 + 1))
    RX.shutPrisonMenu(6)
end

-- Master Prestige (measured from PPPrison.MasterMenu): needs Prestige 100 + rank Z, no price; resets
-- carried money, prestige and rank (bank, spawners, tokens, items stay). Coins go to the bank first
function RX.masterPrestige()
    if S.spawnerBusy or S.worldBusy or S.adminOn or S.chestBusy or S.bossFinish then return end
    local Pr = G.Prestige
    local okM, master = pcall(Pr.master, P)
    local okX, maxM = pcall(Pr.masterMax, P)
    master, maxM = okM and tonumber(master) or 0, okX and tonumber(maxM) or 100
    if master >= maxM then return end                      -- Master 100: next step is Ascension
    local okO, wait = pcall(Pr.opensIn)
    if okO and (tonumber(wait) or 0) > 0 then return end   -- master prestige not open yet
    if S.useBank then
        local spare = RX.stat("Coins") - 1000
        if spare >= 1e6 then RX.bankMove("deposit", spare) end
    end
    pcall(function() G.Action:FireServer("Perk", "mastergo", "") end)
    RX.say("master prestige " .. (master + 1))
    RX.shutPrisonMenu(6)
end

-- the game pops its Prestige menu (PPPrisonMenu chest) open by itself when you reach rank Z and after
-- a prestige (measured); closeScreen does not touch it, ClientState.closePrisonMenu does.
-- Keeps it shut for `secs` seconds
function RX.shutPrisonMenu(secs)
    S.menuShutUntil = math.max(S.menuShutUntil or 0, os.clock() + (secs or 6))
    if S.menuShutting then return end
    S.menuShutting = true
    task.spawn(function()
        while os.clock() < S.menuShutUntil and S.alive do
            pcall(function()
                local CS = G.ClientState
                if CS and type(CS.prisonMenuOpen) == "function" and CS.prisonMenuOpen() then CS.closePrisonMenu() end
            end)
            task.wait(0.1)
        end
        S.menuShutting = false
    end)
end


--// ===================== PVP MINE =====================
-- the wilderness mine has no SellAll: each ore is sold by clicking its sign (ClickDetector, 16 studs)
RX.PVP_MINE = Vector3.new(0, 27.5, -240)
RX.PVP_SIGNS = Vector3.new(0, 27.53, -288.5)

function RX.tp(pos)
    local root = RX.root()
    if not root then return end
    root.CFrame = CFrame.new(pos)
    root.AssemblyLinearVelocity = Vector3.zero
end

function RX.atPvpMine(root)
    local b, d = RX.nearestBlock(root.Position, 60)
    return b ~= nil and b:GetAttribute("MineId") == "wild" and d <= 60
end

function RX.signBoards()
    local map = workspace:FindFirstChild("PrisonPrestigeMap")
    local gp = map and map:FindFirstChild("Gameplay")
    local signs = gp and gp:FindFirstChild("SellSigns")
    local list = {}
    if signs then
        for _, m in ipairs(signs:GetChildren()) do
            local b = m:FindFirstChild("Board")
            local cd = b and b:FindFirstChildOfClass("ClickDetector")
            if cd then list[#list + 1] = { board = b, cd = cd } end
        end
    end
    return list
end

-- walks along the sign row and clicks every board from 5 studs, then goes back to mining
function RX.signSell(why)
    if os.clock() < S.nextSign or typeof(fireclickdetector) ~= "function" then return end
    S.nextSign = os.clock() + 4
    S.signBusyUntil = os.clock() + 15   -- the sign run teleports for a few seconds: other routines wait
    task.spawn(function()
        local root = RX.root()
        if not root then S.signBusyUntil = 0; return end
        local back = root.Position
        local boards = RX.signBoards()
        if #boards == 0 then RX.tp(RX.PVP_SIGNS); task.wait(0.6); boards = RX.signBoards() end
        for _, s in ipairs(boards) do
            local p = s.board.Position
            RX.tp(Vector3.new(p.X, 27.53, p.Z + 5))
            task.wait(0.2)
            pcall(fireclickdetector, s.cd)
            task.wait(0.15)
        end
        S.signSells = S.signSells + 1
        S.sold = S.sold + 1
        RX.say("sold at the PvP signs" .. (why and (" (" .. why .. ")") or ""))
        if S.autoMine and S.mineWhere == "PvP Mine" then RX.tp(back) end
        S.signBusyUntil = 0
    end)
end

-- low health in the wilderness: go to spawn and wait 20 s before going back
function RX.pvpGuard(root)
    if os.clock() < S.fleeUntil then S.status = "healing at spawn"; return true end
    if S.mineWhere ~= "PvP Mine" then return false end
    local hum = root.Parent and root.Parent:FindFirstChildOfClass("Humanoid")
    if hum and hum.MaxHealth > 0 and hum.Health / hum.MaxHealth * 100 < S.fleeHp then
        pcall(function() G.Action:FireServer("Spawn") end)
        S.fleeUntil = os.clock() + 20
        S.flees = S.flees + 1
        RX.say("low health: went to spawn")
        return true
    end
    return false
end

--// ===================== MOBS =====================
RX.ATTACK_REACH = 8 -- entityReach is 3 blocks (10.2 studs)
-- measured: every swing costs 1 durability even inside the mob's hurt time; one hit per mob every 0.5 s
-- kills just as fast with a quarter of the wear
RX.HIT_GAP = 0.5

function RX.mySpawners()
    local map = workspace:FindFirstChild("PrisonPrestigeMap")
    local f = map and map:FindFirstChild("Spawners")
    local list = {}
    if f then
        for _, s in ipairs(f:GetChildren()) do
            if s:IsA("BasePart") and tonumber(s:GetAttribute("Owner")) == P.UserId then list[#list + 1] = s end
        end
    end
    return list
end

function RX.validMobs()
    local folder = workspace:FindFirstChild("PPMobs")
    local out = {}
    if not folder then return out end
    local spawners = S.onlyMine and RX.mySpawners() or nil
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:GetAttribute("PPMob") and (tonumber(m:GetAttribute("Health")) or 1) > 0 then
            local ok = true
            if spawners then
                ok = false
                local p = m:GetPivot().Position
                for _, s in ipairs(spawners) do
                    if (s.Position - p).Magnitude < 60 then ok = true; break end
                end
            end
            if ok then out[#out + 1] = m end
        end
    end
    return out
end

-- where to stand: on top of the spawner cage the mob belongs to (mobs stay round it), else on top of the mob
function RX.killSpot(mob)
    local p = mob:GetPivot().Position
    local best, bd = nil, math.huge
    for _, s in ipairs(RX.mySpawners()) do
        local d = (s.Position - p).Magnitude
        if d < bd then best, bd = s, d end
    end
    if best then
        local top = best.Position + Vector3.new(0, best.Size.Y / 2 + 3, 0)
        if (top - p).Magnitude <= RX.ATTACK_REACH - 1 then return top end
    end
    return p + Vector3.new(0, (tonumber(mob:GetAttribute("Height")) or 3) + 2, 0)
end

-- an invisible local floor under the kill spot: mobs are not solid and the character would fall
function RX.standOn(pos)
    if not RX.floor or not RX.floor.Parent then
        RX.floor = Instance.new("Part")
        RX.floor.Name = "FrutuosoFloor"
        RX.floor.Anchored = true
        RX.floor.CanCollide = true
        RX.floor.Transparency = 1
        RX.floor.Size = Vector3.new(6, 1, 6)
        -- invisible to mouse/raycasts: left where it was, it used to swallow every click on the
        -- chests/blocks next to it (no right click, no mining)
        RX.floor.CanQuery = false
        RX.floor.CanTouch = false
        RX.floor.Parent = workspace
    end
    RX.floor.CFrame = CFrame.new(pos - Vector3.new(0, 3.5, 0))
end

function RX.mobTarget(root)
    local best, bd = nil, math.huge
    for _, m in ipairs(RX.validMobs()) do
        local d = (m:GetPivot().Position - root.Position).Magnitude
        if d < bd then best, bd = m, d end
    end
    return best, bd
end

function RX.findItem(pattern)
    local slots = G.ClientState.slots or {}
    local hot, any
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = slots[i]
        if type(s) == "table" and type(s.id) == "string" and s.id:find(pattern) then
            if i <= (G.ItemConfig.HOTBAR or 9) then hot = hot or i else any = any or i end
        end
    end
    return hot, any
end

-- the sword with the most enchantment levels (Looting...), hotbar first
function RX.bestSword()
    local slots = G.ClientState.slots or {}
    local best, bestScore, bestHot = nil, -1, false
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = slots[i]
        if type(s) == "table" and type(s.id) == "string" and s.id:find("sword") then
            local score = 0
            if type(s.e) == "table" then for _, lv in pairs(s.e) do score = score + (tonumber(lv) or 0) end end
            if score > bestScore then best, bestScore = i, score end
        end
    end
    if not best then return nil, nil end
    if best <= (G.ItemConfig.HOTBAR or 9) then return best, nil end
    return nil, best
end

-- holds a sword; one outside the hotbar is moved to slot 9; with none left the free PvP kit gives one
function RX.ensureSword()
    if not S.autoSword then return true end
    local held = tostring(P:GetAttribute("Held") or "")
    local hot0, any0 = RX.bestSword()
    local cur = G.ClientState.slots and G.ClientState.selected and G.ClientState.slots[G.ClientState.selected]
    if held:find("sword") and (not hot0 or G.ClientState.selected == hot0) and not any0 then return true end
    if held:find("sword") and type(cur) == "table" and type(cur.e) == "table" and not any0 then return true end
    if os.clock() < S.nextSword then return false end
    S.nextSword = os.clock() + 0.6
    local hot, any = RX.bestSword()
    if hot then
        pcall(function() G.Select:FireServer(hot) end)
    elseif any then
        G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
        pcall(function() G.Move:FireServer(any, G.ItemConfig.HOTBAR or 9, nil, G.ClientState.moveSeq) end)
    else
        S.nextSword = os.clock() + 15
        task.spawn(RX.claimKit, "PvP")
    end
    return false
end

-- anvil repair (measured): the anvil only lists worn armor and the item in hand, so the sword must be held.
-- Diamond first ("<index>:mat", 3 Diamonds = full); a Diamond block becomes 9 in the 2x2 craft grid
-- (MoveItem to slot 41, take with (1, -3), give the rest back with (1, -4)); then a spare sword; then the PvP kit
function RX.craftOne(id)
    local hot, any = RX.findItem("^" .. (id:gsub("%p", "%%%0")) .. "$")
    local slot = hot or any
    if not slot then return false end
    local function seq() G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1; return G.ClientState.moveSeq end
    pcall(function() G.Move:FireServer(slot, G.ItemConfig.CRAFT_FIRST or 41, 1, seq()) end)
    task.wait(0.5)
    pcall(function() G.Move:FireServer(1, -3, nil, seq()) end)
    task.wait(0.5)
    pcall(function() G.Move:FireServer(1, -4, nil, seq()) end)
    return true
end

function RX.repairTick()
    if (S.adminOn or S.worldBusy) then return end
    if S.chestBusy or S.collecting or S.spawnerBusy then return end   -- the repair moves items in the bag
    if not S.autoRepair or not S.autoKill then return end
    local now = os.clock()
    if now < S.nextRepair then return end
    if not tostring(P:GetAttribute("Held") or ""):find("sword") then return end
    S.nextRepair = now + 20
    task.spawn(function()
        local ok, info = pcall(function() return G.Enchanting:InvokeServer("anvil") end)
        if not ok or type(info) ~= "table" then return end
        for _, r in ipairs(info.repair or {}) do
            local id = type(r.item) == "table" and tostring(r.item.id) or ""
            if id:find("sword") and (tonumber(r.left) or 0) < (tonumber(r.max) or 1) * 0.5 then
                local hot, any = RX.findItem("^block:Diamond$")
                if (tonumber(r.units) or 0) <= 0 and (hot or any) then
                    RX.craftOne("block:Diamond")
                    local ok2, info2 = pcall(function() return G.Enchanting:InvokeServer("anvil") end)
                    if ok2 and type(info2) == "table" then
                        for _, r2 in ipairs(info2.repair or {}) do
                            if r2.index == r.index then r = r2 end
                        end
                    end
                end
                local arg
                if (tonumber(r.units) or 0) > 0 then
                    arg = r.index .. ":mat"
                elseif type(r.copies) == "table" and r.copies[1] then
                    arg = r.index .. ":" .. tostring(r.copies[1].slot)
                end
                if arg then
                    local okR, done = pcall(function() return G.Enchanting:InvokeServer("repair", arg) end)
                    if okR and done then S.repairs = S.repairs + 1; RX.say("sword repaired") end
                else
                    RX.claimKit("PvP")
                end
                return
            end
        end
    end)
end

function RX.claimKit(name)
    local ok, r = pcall(function() return G.Kits:InvokeServer("claim", name) end)
    if ok and type(r) == "table" and r.ok then
        S.kitClaims = S.kitClaims + 1
        RX.say(name .. " kit claimed")
        return true
    end
    return false
end

-- drops lie where the mob died and are picked up only when you stand on them
function RX.myDrops()
    local f = workspace:FindFirstChild("PPDrops")
    local out = {}
    if f then
        for _, d in ipairs(f:GetChildren()) do
            if d:IsA("BasePart") and tonumber(d:GetAttribute("Owner")) == P.UserId then out[#out + 1] = d end
        end
    end
    return out
end

function RX.collectTick()
    if (S.adminOn or S.worldBusy) then return end
    if S.adminWaiting then return end
    if not S.autoCollect or not S.autoKill or S.collecting or S.chestHome or S.chestBusy then return end
    local now = os.clock()
    if now < S.nextCollect then return end
    S.nextCollect = now + 2
    local root = RX.root()
    if not root then return end
    local drops = {}
    for _, d in ipairs(RX.myDrops()) do
        if (d.Position - root.Position).Magnitude > 3 and (d.Position - root.Position).Magnitude < 120 then drops[#drops + 1] = d end
    end
    if #drops == 0 then return end
    S.collecting = true
    task.spawn(function()
        local back = S.killPos or root.Position
        pcall(function()
            for _, d in ipairs(drops) do
                if d.Parent then
                    RX.tp(d.Position + Vector3.new(0, 2.5, 0))
                    task.wait(0.25)
                    if not d.Parent then S.collected = S.collected + 1 end
                end
            end
            RX.tp(back)
        end)
        S.collecting = false
    end)
end

function RX.killTick()
    if (S.adminOn or S.worldBusy) then return end
    if S.adminWaiting then return end   -- you are walking to the Admin portal: no pinning, no teleports
    if not S.autoKill or S.collecting or S.chestHome or S.chestBusy then return end
    local now = os.clock()
    if now < S.nextKill then return end
    S.nextKill = now + 0.12
    local root = RX.root()
    if not root then return end
    local target, dist = RX.mobTarget(root)
    if not target then
        if S.status:find("^killing") then S.status = "no mobs" end
        return
    end
    RX.ensureSword()
    if dist > RX.ATTACK_REACH then
        S.killPos = RX.killSpot(target)
        RX.standOn(S.killPos)
        RX.tp(S.killPos)
        return
    end
    -- pinned to the kill spot: mobs are not solid, so without this the character falls through them
    if S.killPos and (root.Position - S.killPos).Magnitude > 1.5 then root.CFrame = CFrame.new(S.killPos) end
    root.AssemblyLinearVelocity = Vector3.zero
    -- every mob in reach gets a hit: hurt time is per mob, so several stacks die in parallel
    local hits = 0
    for _, m in ipairs(RX.validMobs()) do
        if (m:GetPivot().Position - root.Position).Magnitude <= RX.ATTACK_REACH and now >= (S.mobHit[m] or 0) then
            S.mobHit[m] = now + RX.HIT_GAP
            local before = tonumber(m:GetAttribute("Stack")) or 0
            pcall(function() G.Mine:FireServer("attack", m) end)
            hits = hits + 1
            task.delay(0.6, function()
                local after = tonumber(m:GetAttribute("Stack")) or 0
                if m.Parent and after < before then S.kills = S.kills + (before - after) end
            end)
        end
    end
    S.status = string.format("killing  ·  %d in reach", hits)
end

-- mob drops sell at the shop from anywhere ("ShopSell", category, page, item)
function RX.dropIndex()
    if RX._drops then return RX._drops end
    local idx = {}
    for ci, cat in ipairs(G.ShopData.categories or {}) do
        if cat.name == "Mob Drops" then
            for pi, page in ipairs(cat.pages or {}) do
                for key, it in pairs(page.items or {}) do
                    if type(it) == "table" and tonumber(it.sell) and it.name ~= "Arrow" then
                        idx[it.name] = { ci, pi, key, tonumber(it.sell) }
                    end
                end
            end
        end
    end
    RX._drops = idx
    return idx
end

function RX.dropsInBag()
    local idx, found = RX.dropIndex(), {}
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = (G.ClientState.slots or {})[i]
        local id = type(s) == "table" and type(s.id) == "string" and s.id or ""
        local name = id:match("^loot:(.+)$") or id:match("^block:(.+)$")
        if name and idx[name] and (tonumber(s.count) or 0) > 0 then
            found[name] = (found[name] or 0) + s.count
        end
    end
    return found
end

function RX.sellDrops(why)
    local idx, n = RX.dropIndex(), 0
    for name, count in pairs(RX.dropsInBag()) do
        local k = idx[name]
        pcall(function() G.Action:FireServer("ShopSell", k[1], k[2], k[3]) end)
        n = n + count
    end
    if n > 0 then
        S.dropsSold = S.dropsSold + n
        RX.say("sold " .. n .. " mob drops" .. (why and (" (" .. why .. ")") or ""))
    end
end

function RX.dropsTick()
    if not S.autoDrops then return end
    local now = os.clock()
    if now < S.nextDrops then return end
    S.nextDrops = now + 5
    RX.sellDrops()
end

function RX.kitTick()
    if not S.autoKits then return end
    local now = os.clock()
    if now < S.nextKit then return end
    S.nextKit = now + 60
    task.spawn(function()
        local ok, list = pcall(function() return G.Kits:InvokeServer("list") end)
        if not ok or type(list) ~= "table" then return end
        for _, k in ipairs(list) do
            if k.name == "Money" and (tonumber(k.wait) or 1) <= 0 then RX.claimKit("Money") end
        end
    end)
end

--// ===================== QUIET MODE =====================
-- the server talks back on PPPrison.Action ("Message", text, color / "KitResult", kind, ok, text). The game's own
-- listeners are paused and a single proxy forwards every event to them, except the spam our automation causes
RX.QUIET = { "^Shop >", "You sold", "to sell", "already got", "already claimed", "Come back", "You received",
    "ranked up", "You won", "free spin", "upgraded", "located a Prison Token", "not enough", "can't afford",
    "Rank Up", "rankup", "Daily", "Playtime", "^Sell Wand", "holds %d+ items", "Type /rankupall",
    "All the way to rank", "You will have %$" }

function RX.isSpam(kind, a, b, c)
    if kind ~= "Message" and kind ~= "KitResult" then return false end
    local text = tostring(kind == "KitResult" and c or a or "")
    for _, pat in ipairs(RX.QUIET) do
        if text:find(pat) then return true end
    end
    return false
end

function RX.quietOn()
    if RX.quietProxy or typeof(getconnections) ~= "function" then return end
    local fns = {}
    for _, c in ipairs(getconnections(G.Action.OnClientEvent)) do
        if c.Function and c.Disable and c.Enabled ~= false and pcall(function() c:Disable() end) then
            fns[#fns + 1] = { conn = c, fn = c.Function }
        end
    end
    RX.quietFns = fns
    RX.quietProxy = G.Action.OnClientEvent:Connect(function(...)
        local kind, data = ...
        if kind == "MineInfo" and os.clock() < (S.mineInfoAskedUntil or 0) then
            if type(data) == "table" then RX.setMineInfo(data) end
            S.mineInfoAskedUntil = 0
            return
        end
        if S.quiet and RX.isSpam(...) then S.hidden = (S.hidden or 0) + 1; return end
        for _, f in ipairs(fns) do task.spawn(f.fn, ...) end
    end)
end

function RX.quietOff()
    if RX.quietProxy then pcall(function() RX.quietProxy:Disconnect() end) end
    RX.quietProxy = nil
    for _, f in ipairs(RX.quietFns or {}) do pcall(function() f.conn:Enable() end) end
    RX.quietFns = nil
end

--// ===================== HOPPER FARM CHESTS =====================
-- measured: Build("Use", chest, pos) opens your own chest from any distance and the server answers
-- Build "Open"/"Slots" (title, items); Build("Move","c",i,true) shift-moves slot i to the inventory; Build("Close")
function RX.farmChests()
    local placed = workspace:FindFirstChild("PPPlaced")
    local chests, hoppers = {}, {}
    if not placed then return chests end
    for _, x in ipairs(placed:GetChildren()) do
        if x:IsA("BasePart") and tonumber(x:GetAttribute("Owner")) == P.UserId then
            local item = x:GetAttribute("Item")
            if item == "chest" then chests[#chests + 1] = x elseif item == "hopper" then hoppers[#hoppers + 1] = x end
        end
    end
    local function hopperAt(c, dy)
        for _, h in ipairs(hoppers) do
            local d = h.Position - c.Position
            if math.abs(d.Y - dy) < 1.8 and Vector3.new(d.X, 0, d.Z).Magnitude < 4.6 then return true end
        end
        return false
    end
    -- every chest fed by a hopper above it (measured: drops pile up on the bottom AND the top floor);
    -- chests with no hopper over them (storage) are never touched
    local out = {}
    for _, c in ipairs(chests) do
        if hopperAt(c, 3.4) then out[#out + 1] = c end
    end
    table.sort(out, function(a, b) return a.Position.Y < b.Position.Y end)
    return out
end

-- your own chests with no hopper over them (storage); the one that last had sell wands comes first
function RX.wandChests()
    local placed = workspace:FindFirstChild("PPPlaced")
    if not placed then return {} end
    local farm = {}
    for _, c in ipairs(RX.farmChests()) do farm[c] = true end
    local out = {}
    for _, x in ipairs(placed:GetChildren()) do
        if x:IsA("BasePart") and tonumber(x:GetAttribute("Owner")) == P.UserId and x:GetAttribute("Item") == "chest" and not farm[x] then
            out[#out + 1] = x
        end
    end
    local wp = S.wandChestPos
    local ref = type(wp) == "table" and tonumber(wp[1]) and Vector3.new(wp[1], wp[2], wp[3]) or nil
    if ref then
        table.sort(out, function(a, b) return (a.Position - ref).Magnitude < (b.Position - ref).Magnitude end)
    end
    return out
end

function RX.freeSlots()
    local n = 0
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        if type((G.ClientState.slots or {})[i]) ~= "table" then n = n + 1 end
    end
    return n
end

-- ore/blocks the mining gathered (excludes mob drops, which RX.sellDrops handles)
function RX.oreInBag()
    local idx = RX.dropIndex()
    local stacks, items = 0, 0
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = (G.ClientState.slots or {})[i]
        local id = type(s) == "table" and type(s.id) == "string" and s.id or ""
        local name = id:match("^loot:(.+)$") or id:match("^block:(.+)$")
        if name and (tonumber(s.count) or 0) > 0 and not idx[name] then
            stacks = stacks + 1
            items = items + (tonumber(s.count) or 0)
        end
    end
    return stacks, items
end

-- first occupied slot that is not ore and not a mob drop (tools, armor, etc.)
function RX.firstNonSellable()
    local count, first = 0, nil
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = (G.ClientState.slots or {})[i]
        if type(s) == "table" and type(s.id) == "string" and (tonumber(s.count) or 0) > 0 then
            local id = s.id
            if not id:find("^loot:") and not id:find("^block:") then
                count = count + 1
                first = first or id
            end
        end
    end
    return count, first
end

-- turns the game's own chest listener back on (also on unload), so clicking a chest still opens it
function RX.unmuteHud()
    if typeof(getconnections) ~= "function" then return end
    for _, c in ipairs(getconnections(G.Build.OnClientEvent)) do
        local ok, src = pcall(debug.info, c.Function, "s")
        if ok and tostring(src):find("PPPrisonHUD") and c.Enabled == false then pcall(function() c:Enable() end) end
    end
end

-- Sell Wand (item id "sell_wand", WAND_USES uses): held + right click on a chest (Build "Use") sells every
-- ore and mob drop in it. Measured: the sale lands ~0.05 s after the click, chests in a row work every
-- ~0.4 s; the server ignores a click fired before it sees you next to the chest (~0.35 s after a hop)
function RX.wandInfo()
    local hot, any = RX.findItem("^sell_wand$")
    local slot = hot or any
    if not slot then return nil end
    local it = (G.ClientState.slots or {})[slot]
    local left = (tonumber(G.ItemConfig.WAND_USES) or 2500) - (tonumber(type(it) == "table" and it.d) or 0)
    return slot, hot ~= nil, left
end

function RX.emptyChests(why)
    if S.chestBusy then return end
    S.chestBusy = true
    S.chestStarted = os.clock()
    S.chestAbort = false
    -- whatever happens in the cleanup, the lock is released (the watchdog in chestTick only aborts, it does not free)
    local runId = (S.chestRunId or 0) + 1
    S.chestRunId = runId
    task.delay(240, function()
        if S.chestBusy and S.chestRunId == runId then S.chestAbort = true; S.chestBusy = false; S.chestHome = false; S.chestWatch = false end
    end)
    S.chestBlocked = false
    task.spawn(function()
        local muted, conn = {}, nil
        local items = 0
        local blockedMsg = nil
        -- the inventory screen opens together with a chest; keep it shut so nothing flashes on your screen
        S.chestWatch = true
        task.spawn(function()
            while S.chestWatch do
                if S.quiet and G.ClientState and G.ClientState.uiOpen then
                    pcall(function() G.ClientState.closeScreen() end)
                end
                task.wait()
            end
        end)
        local ok, err = xpcall(function()
        -- silent: the game's HUD opens the chest window on every "Open"; its listener is paused during the run
        if typeof(getconnections) == "function" then
            for _, c in ipairs(getconnections(G.Build.OnClientEvent)) do
                local ok, src = pcall(debug.info, c.Function, "s")
                if ok and tostring(src):find("PPPrisonHUD") and c.Disable then
                    if pcall(function() c:Disable() end) then muted[#muted + 1] = c end
                end
            end
        end
        local idx, cur = RX.dropIndex(), nil
        conn = G.Build.OnClientEvent:Connect(function(kind, _, list)
            if (kind == "Open" or kind == "Slots") and type(list) == "table" then cur = list end
        end)
        local c0, moved, list = RX.stat("Coins"), 0, RX.farmChests()
        -- the server only opens a chest within ~10 studs, so the run stands next to each chest in turn
        -- and returns to where mining was when it is done
        local root = RX.root()
        if root then S.chestHome = root.CFrame end
        local function aborted()
            return (not S.alive) or S.chestAbort
        end
        local function goTo(chest)
            local spot = chest.Position + Vector3.new(0, 2, 3)
            RX.standOn(spot); RX.tp(spot)
        end
        local function waitFor(cond, timeout)
            local t = os.clock()
            repeat
                if cond() then return true end
                if aborted() then return cond() end
                task.wait(0.08)
            until os.clock() - t > timeout
            return cond()
        end
        local ownId = "plot_" .. tostring(P.UserId)
        local function inOwnMine()
            local r = RX.root()
            return r ~= nil and RX.currentMineId(r) == ownId
        end
        -- SellAll only works in your own mine (My Mine, PvP Mine and Visitor Mine all sell here)
        local function goOwnMine()
            if inOwnMine() then return true end
            local t0 = os.clock()
            while os.clock() - t0 < 10 and not aborted() do
                pcall(function() G.Action:FireServer("MineHome") end)
                if waitFor(inOwnMine, 2.5) then return true end
            end
            return inOwnMine()
        end
        local function sellOreAndWait()
            local t0 = os.clock()
            while os.clock() - t0 < 15 and not aborted() do
                if RX.oreInBag() == 0 then return true end
                S.chestStage = "selling ore"
                pcall(function() G.Action:FireServer("SellAll") end)
                local t = os.clock()
                repeat
                    task.wait(0.1)
                until RX.oreInBag() == 0 or os.clock() - t > 1.5 or aborted()
            end
            return RX.oreInBag() == 0
        end
        local function sellDropsAndWait(timeout)
            timeout = timeout or 12
            local t0 = os.clock()
            while next(RX.dropsInBag()) ~= nil and os.clock() - t0 < timeout and not aborted() do
                S.chestStage = "selling drops"
                RX.sellDrops("chests")
                local t = os.clock()
                repeat
                    task.wait(0.12)
                until next(RX.dropsInBag()) == nil or os.clock() - t > 2 or aborted()
            end
            return next(RX.dropsInBag()) == nil
        end
        local function reportBlocked(where)
            local n, first = RX.firstNonSellable()
            local msg = "chests: inventory full of non-sellable items"
            if first then
                msg = msg .. " (" .. first .. (n > 1 and (" +" .. tostring(n - 1) .. " more") or "") .. ")"
            end
            if where then msg = msg .. " at " .. tostring(where) end
            S.chestBlocked = true
            blockedMsg = msg
            RX.say(msg)
        end
        local function openChest(chest)
            S.chestStage = "opening"
            for _ = 1, 3 do
                cur = nil
                pcall(function() G.Build:FireServer("Use", chest, chest.Position) end)
                local t = os.clock()
                repeat task.wait(0.05) until cur or os.clock() - t > 1 or aborted()
                if cur then return cur end
                if aborted() then break end
                task.wait(0.12)
            end
            return nil
        end
        local function dropsInChest(items0)
            local out = {}
            for i = 1, 54 do
                local it = items0[i]
                local id = type(it) == "table" and tostring(it.id) or ""
                local name = id:match("^loot:(.+)$") or id:match("^block:(.+)$")
                if name and idx[name] then out[#out + 1] = { slot = i, item = it } end
            end
            return out
        end
        -- Sell Wand path: one right click per chest sells the whole chest; the inventory never fills,
        -- so no ore sale first and no item moving. Falls back to the normal method without a wand.
        -- no wand left in the inventory: sell the mined ore (room in the bag), then take one from the storage
        -- chests (own chests with no hopper over them; the last one that had wands is tried first)
        local function getWand()
            if RX.wandInfo() or aborted() then return RX.wandInfo() ~= nil end
            S.chestStage = "getting a sell wand"
            if RX.freeSlots() <= 0 or RX.oreInBag() > 0 then
                if goOwnMine() then sellOreAndWait(); sellDropsAndWait() end
            end
            if RX.freeSlots() > 0 then
                for _, chest in ipairs(RX.wandChests()) do
                    if aborted() or RX.wandInfo() then break end
                    goTo(chest)
                    task.wait(0.35)
                    local items0 = openChest(chest)
                    if items0 then
                        local slot
                        for i = 1, 54 do
                            local it = items0[i]
                            if type(it) == "table" and tostring(it.id) == "sell_wand" then slot = i; break end
                        end
                        if slot then
                            local free
                            for i = 1, (G.ItemConfig.SLOTS or 36) do
                                if type((G.ClientState.slots or {})[i]) ~= "table" then free = i; break end
                            end
                            if free then
                                G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
                                local batch = { { "c", slot, "i", free, tonumber(items0[slot].count) or 1, "sell_wand" } }
                                pcall(function() G.Build:FireServer("MoveTo", batch, G.ClientState.moveSeq) end)
                                waitFor(function() return RX.wandInfo() ~= nil end, 2)
                            end
                            S.wandChestPos = { chest.Position.X, chest.Position.Y, chest.Position.Z }
                            RX.savePrefs()
                        end
                        pcall(function() G.Build:FireServer("Close") end)
                    end
                end
            end
            if RX.wandInfo() then
                S.wandRestocks = (S.wandRestocks or 0) + 1
                RX.say("took a sell wand from the storage chest")
                return true
            end
            RX.say("no sell wand in the storage chests")
            return false
        end
        -- wand into the hotbar and in hand; false when there is none (or it is worn out)
        local function equipWand()
            local wslot, inHot, left = RX.wandInfo()
            if wslot and left > 0 and not inHot then
                G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
                pcall(function() G.Move:FireServer(wslot, G.ItemConfig.HOTBAR or 9, nil, G.ClientState.moveSeq) end)
                task.wait(0.5)
                wslot, inHot, left = RX.wandInfo()
            end
            if not (wslot and inHot and left > 0) then return false end
            if P:GetAttribute("Held") ~= "sell_wand" then
                pcall(function() G.Select:FireServer(wslot) end)
                waitFor(function() return P:GetAttribute("Held") == "sell_wand" end, 2)
            end
            return true
        end
        if S.useSellWand then getWand() end
        if S.useSellWand then
            if equipWand() then
                local reply
                local wc = G.Action.OnClientEvent:Connect(function(kind, text)
                    if kind == "Message" then
                        local t = tostring(text)
                        if t:find("^Sell Wand >") or t:find("holds %d+ items") then reply = t end
                    end
                end)
                local sales, wandLost = 0, false
                for _, chest in ipairs(list) do
                    if aborted() then break end
                    if not RX.wandInfo() or P:GetAttribute("Held") ~= "sell_wand" then
                        if not (getWand() and equipWand()) then wandLost = true; break end
                    end
                    goTo(chest)
                    task.wait(0.35)
                    for _ = 1, 2 do
                        reply = nil
                        S.chestStage = "wand selling"
                        pcall(function() G.Build:FireServer("Use", chest, chest.Position) end)
                        waitFor(function() return reply ~= nil end, 0.8)
                        if reply then break end
                    end
                    local n = reply and tonumber(reply:match("Sold (%d+) items"))
                    if n then items = items + n; sales = sales + 1 end
                end
                pcall(function() wc:Disconnect() end)
                S.wandSales = (S.wandSales or 0) + sales
                S.chestItems = (S.chestItems or 0) + items
                S.chestRuns = S.chestRuns + 1
                S.chestCoins = S.chestCoins + math.max(0, RX.stat("Coins") - c0)
                RX.say(string.format("sell wand: %d items from %d of %d chests", items, sales, #list))
                if not wandLost or aborted() then return end
                -- the wand ran out mid-run and the storage is empty: the normal method finishes the rest
                -- (chests already sold are empty and are skipped quickly)
                RX.say("sell wand ran out - finishing with the normal method")
                S.chestRuns = S.chestRuns - 1
                c0 = RX.stat("Coins")
            else
                local ws, hot, left = RX.wandInfo()
                RX.say(string.format("no sell wand available - using the normal method (slot=%s hotbar=%s uses=%s held=%s)",
                    tostring(ws), tostring(hot), tostring(left), tostring(P:GetAttribute("Held"))))
            end
        end
        -- B: sell the ore the mining gathered BEFORE touching any chest; this works in all three modes
        if goOwnMine() then
            local oreOk = sellOreAndWait()
            sellDropsAndWait()
            if not oreOk and not aborted() then
                RX.say("chests: ore sale did not finish")
            end
        else
            RX.say("chests: could not reach own mine to sell ore")
        end
        if aborted() then return end
        -- D: no free slot after selling everything -> report the non-sellable item and stop the round
        if RX.freeSlots() <= 0 then
            reportBlocked("before the chests")
            return
        end
        -- C: one chest at a time; never skip a chest just because the bag was full
        for _, chest in ipairs(list) do
            if aborted() or not S.alive then break end
            if blockedMsg then break end
            goTo(chest)
            task.wait(0.12)
            local rounds = 0
            while rounds < 25 do
                if aborted() or not S.alive then break end
                rounds = rounds + 1
                local items0 = openChest(chest)
                if not items0 then break end
                local drops = dropsInChest(items0)
                if #drops == 0 then
                    pcall(function() G.Build:FireServer("Close") end)
                    break
                end
                local free = {}
                for i = 1, (G.ItemConfig.SLOTS or 36) do
                    if type((G.ClientState.slots or {})[i]) ~= "table" then free[#free + 1] = i end
                end
                local batch, left = {}, 0
                for _, d in ipairs(drops) do
                    if #free > 0 then
                        local it = d.item
                        batch[#batch + 1] = { "c", d.slot, "i", table.remove(free, 1), it.count, it.id }
                        items = items + (tonumber(it.count) or 0)
                    else
                        left = left + 1
                    end
                end
                if #batch == 0 then
                    pcall(function() G.Build:FireServer("Close") end)
                    -- no room: sell the drops already in the bag, then reopen the same chest
                    sellDropsAndWait()
                    if RX.freeSlots() <= 0 then
                        reportBlocked("a chest")
                        break
                    end
                else
                    local before = RX.freeSlots()
                    G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
                    S.chestStage = "moving"
                    pcall(function() G.Build:FireServer("MoveTo", batch, G.ClientState.moveSeq) end)
                    moved = moved + #batch
                    local t = os.clock()
                    repeat task.wait(0.08) until RX.freeSlots() < before or os.clock() - t > 1.5 or aborted()
                    pcall(function() G.Build:FireServer("Close") end)
                    -- sell what entered and wait until the inventory really empties
                    sellDropsAndWait()
                    if aborted() then break end
                    -- the loop reopens THE SAME chest until there is no drop left in it
                end
            end
            pcall(function() G.Build:FireServer("Close") end)
            if blockedMsg then break end
        end
        if not blockedMsg then
            sellDropsAndWait()
            task.wait(0.3)
        end
        S.chestItems = (S.chestItems or 0) + items
        S.chestRuns = S.chestRuns + 1
        S.chestStacks = S.chestStacks + moved
        S.chestCoins = S.chestCoins + math.max(0, RX.stat("Coins") - c0)
        if blockedMsg then
            RX.say(blockedMsg)
        else
            RX.say(string.format("chests: %d items (%d stacks) from %d chests%s", items, moved, #list, why and (" (" .. why .. ")") or ""))
        end
        end, debug.traceback)
        -- always: close, stop listening, give the game its chest window back, go back, free the lock
        -- (a run released by the 240 s timer must not touch the state of a newer run)
        if S.chestRunId ~= runId then
            if conn then pcall(function() conn:Disconnect() end) end
            for _, c in ipairs(muted) do pcall(function() c:Enable() end) end
            return
        end
        pcall(function() G.Build:FireServer("Close") end)
        if S.chestHome then
            local home = S.chestHome
            S.chestHome = false
            pcall(function()
                local r = RX.root()
                if r then r.CFrame = home; r.AssemblyLinearVelocity = Vector3.zero end
            end)
        end
        if conn then pcall(function() conn:Disconnect() end) end
        for _, c in ipairs(muted) do pcall(function() c:Enable() end) end
        pcall(RX.unmuteHud)
        S.chestWatch = false
        pcall(function() if RX.floor then RX.floor.CFrame = CFrame.new(0, -5000, 0) end end)
        pcall(function() if G.ClientState then G.ClientState.closeScreen() end end)
        -- synergy timing: from how fast the chests filled, wait until ~chestTarget items pile up again
        local window = os.clock() - (S.chestLastDone > 0 and S.chestLastDone or (os.clock() - S.chestEvery))
        S.chestRate = (window > 1) and (items / window) or 0
        local wait = (S.chestRate > 0) and (S.chestTarget / S.chestRate) or S.chestMax
        -- Min Wait can be set above chestMax (slider to 120, max 90): clamp would throw and keep chestBusy forever
        pcall(function()
            local lo = math.min(S.chestEvery, S.chestMax)
            S.nextChests = os.clock() + math.clamp(wait, lo, math.max(lo, S.chestMax))
        end)
        S.chestLastDone = os.clock()
        if not ok then S.chestErr = tostring(err); pcall(RX.say, "chests: error, see Status") end
        S.chestBusy = false
    end)
end

--// ===================== ADMIN ABUSE EVENT (Admin Mine) =====================
-- PPPrison attrs AbuseAt / AbuseEnds (server time); workspace.PrisonPrestigeMap.AdminMine (attr Centre);
-- a portal at spawn sends you in (server fade + teleport). Played like a player: the game's own /spawn,
-- walking with the Humanoid (MoveTo) and mining at a normal pace. No script teleports here.
RX.SPAWN_REF = Vector3.new(0, 27.5, 60)
RX.ADMIN_GAP = 0.25 -- seconds between hits (normal player pace)

function RX.adminActive()
    local PPm, now = G.PP, workspace:GetServerTimeNow()
    -- only while an Admin Mine is actually open (each one lasts ~8 min inside the 2 h Admin Abuse)
    local info = PPm:GetAttribute("AdminMine")
    if type(info) ~= "string" or #info <= 2 then return false end
    local ends = tonumber(info:match('"ends":(%d+)'))
    return ends == nil or now < ends
end

function RX.adminCentre()
    local m = workspace:FindFirstChild("PrisonPrestigeMap")
    local am = m and m:FindFirstChild("AdminMine")
    return am and am:GetAttribute("Centre"), am
end

-- same box the game uses to decide you are inside the Admin Mine
function RX.insideAdmin(pos)
    local c = RX.adminCentre()
    if not c then return false end
    local v = pos - c
    return math.abs(v.X) < 115.6 and v.Z > -122.4 and v.Z < 156.4 and v.Y > -68 and v.Y < 149.6
end

-- a part near spawn whose name (or its parents') says portal / admin / abuse
function RX.findAdminPortal()
    local now = os.clock()
    if RX.adminPortal and RX.adminPortal.Parent and now < S.adminScanAt then return RX.adminPortal end
    S.adminScanAt = now + 3
    local best, bd = nil, math.huge
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and (d.Position - RX.SPAWN_REF).Magnitude < 450 then
            local tag = (d.Name .. " " .. (d.Parent and d.Parent.Name or "") .. " " .. (d.Parent and d.Parent.Parent and d.Parent.Parent.Name or "")):lower()
            if (tag:find("portal") and (tag:find("admin") or tag:find("abuse") or tag:find("event")))
                or tag:find("adminportal") or tag:find("abuseportal") or d:GetAttribute("AdminPortal") then
                local dist = (d.Position - RX.SPAWN_REF).Magnitude
                if dist < bd then best, bd = d, dist end
            end
        end
    end
    RX.adminPortal = best
    return best
end

-- nearest mineable block inside the Admin Mine
function RX.adminBlock(pos)
    local best, bd = nil, math.huge
    local function scan(folder)
        if not folder then return end
        for _, b in ipairs(folder:GetDescendants()) do
            if b:IsA("BasePart") and b:GetAttribute("BlockType") and RX.insideAdmin(b.Position) then
                local d = (b.Position - pos).Magnitude
                if d < bd and os.clock() >= (S.lastShot[b] or 0) then best, bd = b, d end
            end
        end
    end
    scan(RX.blocksFolder())
    if not best then local _, am = RX.adminCentre(); scan(am) end
    return best, bd
end

function RX.adminTick()
    local active = S.autoAdmin and RX.adminActive()
    if not active then
        if S.adminOn then S.adminOn = false; RX.say("admin event over - back to normal") end
        S.adminSpawnAt = 0
        S.adminWaiting = false
        return
    end
    local root = RX.root()
    local hum = root and root.Parent:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return end
    if not RX.insideAdmin(root.Position) then
        -- no teleports: the player walks in through the golden portal. The rest of the farm keeps running until the
        -- player is really inside (it used to pause everything while waiting)
        if S.adminOn then S.adminOn = false end
        S.adminWaiting = true
        S.status = "admin event: walk into the golden portal at spawn"
        if S.adminSpawnAt == 0 then S.adminSpawnAt = 1; RX.say("Admin Mine open - walk into the golden portal at spawn and it mines for you") end
        return
    end
    S.adminWaiting = false
    if S.adminSpawnAt ~= 2 then S.adminSpawnAt = 2; RX.say("inside the Admin Mine - mining at a normal pace") end
    S.adminOn = true
    local now = os.clock()
    if now < S.adminNext then return end
    S.adminNext = now + RX.ADMIN_GAP
    -- inside the Admin Mine: walk to the nearest block, mine it at a normal pace
    if not RX.ensurePick() then S.status = "admin event: equipping pickaxe"; return end
    local block, dist = RX.adminBlock(root.Position + Vector3.new(0, 1.5, 0))
    if not block then S.status = "admin event: no blocks yet"; return end
    -- the game uses its own movement (Humanoid walking does not move you), so mine what the pickaxe reaches
    if dist > (S.reach or 14) then
        S.status = string.format("admin event: walk closer to the blocks (%.0f studs)", dist)
        return
    end
    if pcall(function() G.Mine:FireServer("mine", block) end) then
        S.lastShot[block] = os.clock() + 0.3
        S.adminMined = S.adminMined + 1
        S.status = string.format("admin event: mining (%d hits)", S.adminMined)
    end
end

function RX.chestTick()
    -- watchdog first: a full run (ore sale + 18 chests) can be slow; abort instead of letting it hang forever
    if S.chestBusy and os.clock() - (S.chestStarted or 0) > 180 and not S.chestAbort then
        S.chestAbort = true
        pcall(RX.unmuteHud)
        S.chestErr = "watchdog: run took over 180 s"
    end
    if (S.adminOn or S.worldBusy) then return end
    if S.adminWaiting then return end   -- a chest round would teleport you home while you walk to the Admin portal
    if not S.autoChests or S.chestBusy then return end
    local now = os.clock()
    if now < S.nextChests or now < (S.signBusyUntil or 0) then return end
    RX.emptyChests()
end

--// ===================== UPGRADES =====================
-- upgrades are free: the only gate is the Pickaxe Level (measured), so they are bought as soon as unlocked
RX.PICK_MAIN = {
    Speed = { attr = "PickSpeed", max = 50, need = function(nextLv) return nextLv end },
    Fortune = { attr = "PickFortune", max = 50, need = function(nextLv) return nextLv end },
    TokenDetector = { attr = "PickTokenDetector", max = 10, need = function(nextLv) return 20 + (nextLv - 1) * 5 end },
}

-- tries one purchase and checks the attribute moved; a key that did not move waits 20 s (no tokens/coins)
function RX.tryBuy(remoteKey, key, attr, block, counter)
    local before = RX.attr(attr, 0)
    pcall(function() G.Action:FireServer(remoteKey, key) end)
    task.delay(0.8, function()
        if RX.attr(attr, 0) > before then
            S[counter] = S[counter] + 1
            RX.say(key .. " -> " .. RX.attr(attr, 0))
        else
            block[key] = os.clock() + 20
        end
    end)
end

function RX.pickCandidates()
    local list = {}
    -- base stats are always included; no PickOrder selection is needed anymore
    for _, group in ipairs({ "Speed", "Fortune", "TokenDetector" }) do
        if RX.PICK_MAIN[group] then
            local d = RX.PICK_MAIN[group]
            list[#list + 1] = { key = group, attr = d.attr, max = d.max, need = d.need }
        end
    end
    local seen, perks = {}, {}
    local function addPerk(key, v)
        if type(v) == "table" and not v.robux and v.attr and not seen[key] then
            seen[key] = true
            perks[#perks + 1] = {
                key = key, attr = v.attr, max = v.max or 10,
                unlock = v.unlock or 1, need = v.need, prestige = v.prestige,
            }
        end
    end
    -- ORDER + LIST: new abilities added by the game are picked up automatically
    for _, key in ipairs(G.PickPerks.ORDER or {}) do addPerk(key, (G.PickPerks.LIST or {})[key]) end
    for key, v in pairs(G.PickPerks.LIST or {}) do addPerk(key, v) end
    table.sort(perks, function(a, b)
        if (a.unlock or 1) ~= (b.unlock or 1) then return (a.unlock or 1) < (b.unlock or 1) end
        return tostring(a.key) < tostring(b.key)
    end)
    for _, p in ipairs(perks) do list[#list + 1] = p end
    return list
end

function RX.pickTick()
    if not S.autoPick then return end
    local now = os.clock()
    if now < S.nextPick then return end
    S.nextPick = now + 1
    local lvl, pres = RX.attr("PickLevel", 1), RX.attr("PickPrestige", 0)
    for _, c in ipairs(RX.pickCandidates()) do
        local cur = RX.attr(c.attr, 0)
        local need
        if type(c.need) == "function" then
            local ok, n = pcall(c.need, cur + 1)
            if ok then need = tonumber(n) end
        end
        need = need or c.unlock or (cur + 1)
        if cur < c.max and lvl >= need and pres >= (c.prestige or 0)
            and now >= (S.pickBlock[c.key] or 0) then
            RX.tryBuy("PickUpgrade", c.key, c.attr, S.pickBlock, "pickBuys")
            return
        end
    end
end

-- pickaxe prestige (right click on the pickaxe): "PickPrestige" = one, "PickPrestige","all" = every prestige
-- the pickaxe level allows at once; level and upgrades stay (PickPerks.prestigeNeed(n) = level for prestige n)
function RX.pickPrestigeTick()
    if not S.autoPickPrestige then return end
    local now = os.clock()
    if now < (S.nextPickPres or 0) then return end
    S.nextPickPres = now + 4
    if not RX._pickPerks then
        local ok, m = pcall(require, game:GetService("ReplicatedStorage").PPPrison.PickPerks)
        if not ok or type(m) ~= "table" then return end
        RX._pickPerks = m
    end
    local PK = RX._pickPerks
    local lvl, pres = RX.attr("PickLevel", 1), RX.attr("PickPrestige", 0)
    local max = tonumber(PK.PRESTIGE_MAX) or 0
    local function need(n)
        local ok, v = pcall(PK.prestigeNeed, n)
        return ok and tonumber(v) or math.huge
    end
    if pres >= max or need(pres + 1) > lvl then return end
    local all = pres + 2 <= max and need(pres + 2) <= lvl
    pcall(function()
        if all then G.Action:FireServer("PickPrestige", "all") else G.Action:FireServer("PickPrestige") end
    end)
    task.delay(1.5, function()
        local after = RX.attr("PickPrestige", 0)
        if after > pres then
            S.pickPrestiges = (S.pickPrestiges or 0) + (after - pres)
            RX.say(string.format("pickaxe prestige %d -> %d", pres, after))
        end
    end)
end

function RX.mineUpTick()
    if not S.autoMineUp then return end
    local now = os.clock()
    if now < S.nextMineUp then return end
    S.nextMineUp = now + 1
    local coins, lvl = RX.stat("Coins"), RX.attr("PickLevel", 1)
    -- the 5 free upgrades use "MineUpgrade"; Wide/Deep (which cost coins) use "MineSize" (measured)
    for _, key in ipairs({ "Blocks", "Tokens", "PickExp", "Cooldown", "Reset", "Wide", "Deep" }) do
        local isSize = (G.MineOptions.SIZES or {})[key] ~= nil
        local def = (G.MineOptions.UPGRADES or {})[key] or (G.MineOptions.SIZES or {})[key]
        if type(def) == "table" and def.attr then
            local level = RX.attr(def.attr, 0)
            local price = type(def.cost) == "table" and tonumber(def.cost[level + 1]) or nil
            local okNeed, need = pcall(G.MineOptions.need, key, level + 1)
            if level < (def.max or 0) and (not okNeed or lvl >= (tonumber(need) or 0))
                and (not price or coins >= price + S.keepCoins)
                and now >= (S.mineBlock[key] or 0) then
                RX.tryBuy(isSize and "MineSize" or "MineUpgrade", key, def.attr, S.mineBlock, "mineBuys")
                return
            end
        end
    end
end

--// ===================== TRAVELING MERCHANT =====================
-- Merchant schedule/price/limits live in PPPrison.Merchant; buying a boost applies it
-- immediately (the item has an "attr" such as MineSpeedLeft, there is no item to use later).
function RX.merchantView(nowSrv)
    local data = G.MerchantData
    if not data then return nil end
    local t = nowSrv or workspace:GetServerTimeNow()
    local ok, c, s, e = pcall(data.visit, t)
    if not ok then return nil end
    local ends = tonumber(G.PP:GetAttribute("MerchantEnds")) or 0
    local visit = tonumber(G.PP:GetAttribute("MerchantVisit")) or c
    local windowActive = (c ~= nil and s ~= nil and e ~= nil and t >= s and t < e)
    local active = ends > t or windowActive
    local endAt = 0
    if ends > t then endAt = ends elseif windowActive then endAt = e end
    return { active = active, visit = visit, ends = endAt, start = s, finish = e, count = c }
end

function RX.merchantCounts(visit)
    local data = G.MerchantData
    if not data or not data.bought then return {} end
    local ok, got = pcall(data.bought, P, visit)
    if ok and type(got) == "table" then return got end
    return {}
end

function RX.merchantSummary()
    if not S.autoMerchant then return "off" end
    if not G.MerchantData then return "—" end
    local t = workspace:GetServerTimeNow()
    local v = RX.merchantView(t)
    if not v then return "—" end
    if v.active then
        local counts = RX.merchantCounts(v.visit)
        local limit = math.max(1, tonumber(G.MerchantData.LIMIT) or 3)
        local total, maxN = 0, 0
        for _, item in ipairs(G.MerchantData.LIST or {}) do
            maxN = maxN + limit
            total = total + math.min(limit, tonumber(counts[item.key]) or 0)
        end
        local left = math.max(0, v.ends - t)
        local suffix = ""
        if total < maxN then
            local coins, tokens = RX.stat("Coins"), RX.attr("Tokens", 0)
            local keepC, keepT = math.max(0, tonumber(S.keepCoins) or 0), math.max(0, tonumber(S.keepTokens) or 0)
            local canBuy = false
            for _, item in ipairs(G.MerchantData.LIST or {}) do
                if (tonumber(counts[item.key]) or 0) < limit then
                    local okPrice, price = pcall(G.MerchantData.price, P, item)
                    price = okPrice and tonumber(price) or 0
                    if coins >= price + keepC and tokens >= (tonumber(item.tokens) or 0) + keepT then
                        canBuy = true
                        break
                    end
                end
            end
            if not canBuy then suffix = "  ·  waiting coins/tokens" end
        end
        return string.format("at spawn %dm%02ds  ·  bought %d/%d", left // 60, left % 60, total, maxN) .. suffix
    end
    local wait = v.start and math.max(0, v.start - t) or nil
    if wait then return string.format("away  ·  next in %dh%02dm", wait // 3600, (wait % 3600) // 60) end
    return "away"
end

function RX.merchantTick()
    if not S.autoMerchant or not G.MerchantData then return end
    local now = os.clock()
    if now < S.nextMerchant then return end
    S.nextMerchant = now + 0.4
    local t = workspace:GetServerTimeNow()
    local v = RX.merchantView(t)
    if not v then return end
    S.merchantActive = v.active
    S.merchantEnds = v.ends
    if v.visit ~= S.merchantVisit then
        S.merchantVisit = v.visit
        S.merchantPending = nil
        S.merchantBlock = {}
    end
    if not v.active then return end
    local counts = RX.merchantCounts(v.visit)
    if S.merchantPending then
        local p = S.merchantPending
        if now < p.at then return end
        local after = tonumber(counts[p.key]) or 0
        local ev = S.merchantBoughtAt
        local eventOk = ev and ev.key == p.key and ev.at >= p.sentAt
        if after > p.before or eventOk then
            if after <= p.before then after = p.before + 1 end
            S.merchantBuys = S.merchantBuys + 1
            S.last = string.format("merchant: %s bought (%d/%d)", p.name, after, p.limit)
        else
            S.merchantBlock[p.key] = os.clock() + 4
            S.last = "merchant: buy failed " .. p.key
        end
        S.merchantBoughtAt = nil
        S.merchantPending = nil
        counts = RX.merchantCounts(v.visit)
        counts[p.key] = math.max(tonumber(counts[p.key]) or 0, after)
    end
    local coins, tokens = RX.stat("Coins"), RX.attr("Tokens", 0)
    local keepC = math.max(0, tonumber(S.keepCoins) or 0)
    local keepT = math.max(0, tonumber(S.keepTokens) or 0)
    local limit = math.max(1, tonumber(G.MerchantData.LIMIT) or 3)
    local best, bestGot
    for _, item in ipairs(G.MerchantData.LIST or {}) do
        local got = tonumber(counts[item.key]) or 0
        if got < limit and now >= (S.merchantBlock[item.key] or 0) then
            local okPrice, price = pcall(G.MerchantData.price, P, item)
            price = okPrice and tonumber(price) or 0
            local tok = tonumber(item.tokens) or 0
            if coins >= price + keepC and tokens >= tok + keepT then
                if not bestGot or got < bestGot then best, bestGot = item, got end
            end
        end
    end
    if not best then return end
    S.merchantPending = { key = best.key, name = best.name, before = bestGot, limit = limit, sentAt = now, at = now + 0.9 }
    pcall(function() G.MerchantRemote:FireServer("Buy", best.key) end)
    S.nextMerchant = now + 0.55
end

-- Black Market (NPC at spawn, works from anywhere): BlackMarketRemote "Info" -> ("Info", {stock, bought,
-- endsAt}), "Buy", key -> ("Bought", key). Stock rotates every 6 h (4 items + the tag); limit per item
-- per rotation is in PPPrison.BlackMarket.byKey (measured: bought from the mine, base price)
-- Minions (Dec 31 update, "Max All Minions"): MinionRemote "upall", 1 asks the price, the server answers
-- ("upall", id, {count, left, cost, owned, full}) and "upallyes", id buys every upgrade the pocket money pays for,
-- cheapest first. Minions unlock with blocks mined (100k for the first), so with none the server stays silent
function RX.minionHook()
    if RX.minionConn then return end
    local R = G.PP:FindFirstChild("MinionRemote")
    if not R then return end
    RX.minionConn = R.OnClientEvent:Connect(function(kind, id, info)
        if kind ~= "upall" or not S.minionAsked or os.clock() - S.minionAsked > 6 then return end
        S.minionAsked = nil
        S.minionSeen = true   -- the account has minions: keep asking even if Blocks ever reads below 100k
        -- the game draws its "Max all minions?" chest menu for this answer: shut it right after
        task.delay(0.1, function() pcall(function() G.ClientState.closePrisonMenu() end); pcall(function() G.ClientState.closeScreen() end) end)
        if not S.autoMinions or S.spawnerBusy or type(info) ~= "table" then return end
        local n, cost = tonumber(info.count) or 0, tonumber(info.cost) or 0
        local keep = math.max(0, tonumber(S.keepCoins) or 0)
        if n <= 0 or cost > RX.stat("Coins") - keep then return end
        pcall(function() R:FireServer("upallyes", id) end)
        S.minionUps = (S.minionUps or 0) + n
        RX.say(string.format("minions: %d upgrade(s) bought ($%s)", n, RX.fmt(cost)))
        task.delay(0.6, function() pcall(function() G.ClientState.closePrisonMenu() end); pcall(function() G.ClientState.closeScreen() end) end)
    end)
end

function RX.minionTick()
    if not S.autoMinions or S.spawnerBusy then return end
    local now = os.clock()
    if now < (S.nextMinion or 0) then return end
    S.nextMinion = now + 60
    if RX.stat("Blocks") < 100000 and not S.minionSeen then return end   -- not even the first minion yet
    RX.minionHook()
    local R = G.PP:FindFirstChild("MinionRemote")
    if not R then return end
    S.minionAsked = now
    pcall(function() R:FireServer("upall", 1) end)
end

function RX.blackMarketTick()
    if not S.autoBlackMarket or not G.BMRemote then return end
    if not S.bmConn then
        S.bm = S.bm or {}
        S.bmConn = G.BMRemote.OnClientEvent:Connect(function(kind, data)
            if kind == "Info" and type(data) == "table" then
                S.bm.stock = data.stock or {}
                S.bm.bought = data.bought or {}
                S.bm.ends = tonumber(data.endsAt) or 0
                S.bm.infoAt = os.clock()
            elseif kind == "Bought" then
                local k = tostring(data)
                S.bm.bought = S.bm.bought or {}
                S.bm.bought[k] = (tonumber(S.bm.bought[k]) or 0) + 1
                if S.bm.pending == k then S.bm.pending = nil end
                S.bmBuys = (S.bmBuys or 0) + 1
                RX.say("black market: bought " .. k)
            end
        end)
    end
    local now = os.clock()
    local bm = S.bm
    -- refresh the stock every 2 min and right after a rotation ends
    local rotated = (bm.ends or 0) > 0 and workspace:GetServerTimeNow() > bm.ends + 2
    if (not bm.infoAt or now - bm.infoAt > 120 or rotated) and now >= (bm.askAt or 0) then
        bm.askAt = now + 5
        pcall(function() G.BMRemote:FireServer("Info") end)
        return
    end
    if not bm.stock or now < (bm.nextBuy or 0) then return end
    if bm.pending and now - (bm.pendingAt or 0) > 2.5 then
        bm.block = bm.block or {}
        bm.block[bm.pending] = now + 120   -- no "Bought": not enough money or capped (apples: max 4 kept)
        bm.pending = nil
    end
    if bm.pending then return end
    local byKey = (G.BlackMarketData or {}).byKey or {}
    for _, key in ipairs(bm.stock) do
        local def = byKey[key]
        local limit = tonumber(def and def.limit) or 1
        if (tonumber((bm.bought or {})[key]) or 0) < limit and now >= ((bm.block or {})[key] or 0) then
            bm.pending, bm.pendingAt, bm.nextBuy = key, now, now + 0.7
            pcall(function() G.BMRemote:FireServer("Buy", key) end)
            return
        end
    end
end

-- Treasure keys (dropped while mining): Action "TreasureOpen", <name>, n (max 100 per call) opens them
-- from anywhere (measured); the game's own auto-delete filter (CrateSkip, set in the key menu) is applied
-- by the server, so nothing here touches it. The results window (Prestige menu chest) is closed after.
-- Christmas keys can give "Server 2x Tokens (15 minutes)"
RX.KEY_KINDS = { "Christmas", "Mythical", "Ancient" }
function RX.keysTick()
    if not S.autoKeys then return end
    local now = os.clock()
    if now < (S.nextKeys or 0) then return end
    S.nextKeys = now + 1.6
    -- rewards that pass the auto-delete filter (pouches, wands, books) need bag space
    if RX.freeSlots() < 4 then S.keyStatus = "keys: waiting for 4 free slots"; return end
    local minKeys = math.max(1, math.floor(tonumber(S.keyMin) or 50))
    for _, kind in ipairs(RX.KEY_KINDS) do
        local have = RX.attr(kind .. "Keys", 0)
        -- start at keyMin, then keep going until that kind is empty
        if have >= minKeys or (S.keyOpening == kind and have > 0) then
            S.keyOpening = kind
            local n = math.min(100, have)
            pcall(function() G.Action:FireServer("TreasureOpen", kind, n) end)
            S.keysOpened = (S.keysOpened or 0) + n
            RX.say(string.format("opened %d %s keys (%d left)", n, kind, have - n))
            RX.shutPrisonMenu(3)
            return
        end
    end
    S.keyOpening = nil
end

-- Spawner cycle (all measured on the live game): ShopBuy 9/3/<key>, n<=64 -> "spawner_<mob>" (level 1);
-- Action "PlaceSpawner", {pos, normal, target, shift} places it (shift = the whole held stack);
-- BlackMarketRemote "Upgrade", block, "money" raises the whole block one level (price x Stack);
-- Action "MineSpawner", block, shift with the pickaxe in hand (~4 hits) gives "spawner_<mob>_l6";
-- placing that next to your level 6 block merges it. Money comes from the bank only.
RX.SPAWNER = { mob = "bedrockgolem", shopName = "Bedrock Golem Spawner", pack = 64 }
function RX.spawnerShop()
    if RX._spShop then return RX._spShop end
    for ci, cat in ipairs(G.ShopData.categories or {}) do
        for pi, pg in ipairs(cat.pages or {}) do
            for key, it in pairs(pg.items or {}) do
                if type(it) == "table" and it.name == RX.SPAWNER.shopName then
                    RX._spShop = { ci = ci, pi = pi, key = key, buy = tonumber(it.buy) or 0, tokens = tonumber(it.tokens) or 0, prestige = tonumber(it.prestige) or 0 }
                    return RX._spShop
                end
            end
        end
    end
end

function RX.spawnerBig()
    local folder = workspace:FindFirstChild("PrisonPrestigeMap") and workspace.PrisonPrestigeMap:FindFirstChild("Spawners")
    local best
    for _, x in ipairs(folder and folder:GetChildren() or {}) do
        if x:IsA("BasePart") and tonumber(x:GetAttribute("Owner")) == P.UserId and x:GetAttribute("Mob") == RX.SPAWNER.mob
            and (tonumber(x:GetAttribute("Level")) or 1) >= 6 then
            if not best or (tonumber(x:GetAttribute("Stack")) or 1) > (tonumber(best:GetAttribute("Stack")) or 1) then best = x end
        end
    end
    return best
end

function RX.spawnerCost(n)
    local shop = RX.spawnerShop()
    if not shop then return nil end
    local up = RX.spawnerUpCost(1, n)
    if not up then return nil end
    return shop.buy * n + up, shop.tokens * n
end

-- money to take a block of n spawners from level `from` to 6; nil if the game's price table fails (never guess 0)
function RX.spawnerUpCost(from, n)
    local up = 0
    for lv = from, 5 do
        local ok, c = pcall(G.BlackMarketData.upgradeCost, lv, n)
        if not ok or not tonumber(c) then return nil end
        up = up + tonumber(c)
    end
    return up
end

function RX.bagSlot(id)
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = (G.ClientState.slots or {})[i]
        if type(s) == "table" and s.id == id then return i, tonumber(s.count) or 1 end
    end
end

function RX.holdSlotOf(match)
    local slot
    for i = 1, (G.ItemConfig.SLOTS or 36) do
        local s = (G.ClientState.slots or {})[i]
        if type(s) == "table" and tostring(s.id):find(match) then slot = i; break end
    end
    if not slot then return false end
    if slot > (G.ItemConfig.HOTBAR or 9) then
        G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
        pcall(function() G.Move:FireServer(slot, 3, nil, G.ClientState.moveSeq) end)
        task.wait(0.6)
        slot = nil
        for i = 1, (G.ItemConfig.HOTBAR or 9) do
            local s = (G.ClientState.slots or {})[i]
            if type(s) == "table" and tostring(s.id):find(match) then slot = i; break end
        end
        if not slot then return false end
    end
    pcall(function() G.Select:FireServer(slot) end)
    local t = os.clock()
    repeat task.wait(0.1) until tostring(P:GetAttribute("Held") or ""):find(match) or os.clock() - t > 2
    return tostring(P:GetAttribute("Held") or ""):find(match) ~= nil
end

-- the game's "All Abilities" switch (MC.Remotes.Setting "AbilitiesOff" toggles the player attribute AbilitiesOff).
-- Turned back on only when this script turned it off (also after a crash/reload: S.abOffByScript is saved)
function RX.abilitiesRestore()
    if not S.abOffByScript then return end
    if P:GetAttribute("AbilitiesOff") == true then
        pcall(function() game:GetService("ReplicatedStorage").MC.Remotes.Setting:FireServer("AbilitiesOff") end)
        local t = os.clock()
        repeat task.wait(0.2) until P:GetAttribute("AbilitiesOff") ~= true or os.clock() - t > 4
    end
    if P:GetAttribute("AbilitiesOff") ~= true then
        S.abOffByScript = false
        RX.savePrefs()
    end
end

-- a block of ours below level 6 (a cycle stopped after placing): finished first, before buying more
function RX.spawnerOrphan(big)
    local folder = big and big.Parent
    for _, x in ipairs(folder and folder:GetChildren() or {}) do
        -- below level 6, or a second level 6 block (a cycle stopped after the upgrade): both are merged into the big one
        if x ~= big and x:IsA("BasePart") and tonumber(x:GetAttribute("Owner")) == P.UserId
            and x:GetAttribute("Mob") == RX.SPAWNER.mob then
            return x
        end
    end
end

function RX.spawnerFreeSide(big)
    for _, d in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
        local cell = big.Position + d * big.Size.X
        local busy = false
        for _, q in ipairs(workspace:GetPartBoundsInBox(CFrame.new(cell), big.Size * 0.8)) do
            -- only real blocks count: mobs, labels and effects floating there do not
            if q.Anchored and q.CanCollide and q ~= RX.floor and not q:IsDescendantOf(P.Character)
                and (q:GetAttribute("PPPlaced") or q:GetAttribute("Mob") or q.Parent == big.Parent or q:GetAttribute("PPFloor")) then
                busy = true; break
            end
        end
        if not busy then return d end
    end
end

-- runs from the main loop, between two ticks: no other routine is half-way through a teleport or a payment
function RX.spawnerTick()
    -- a cycle cut short (crash, rejoin, reload) left the abilities off: turn them back on
    if S.abOffByScript and not S.spawnerBusy then pcall(RX.abilitiesRestore) end
    if not S.autoSpawnerBuy or S.spawnerBusy or S.chestBusy or S.adminOn or S.worldBusy then return end
    if S.adminWaiting or S.bossFinish or S.collecting or S.chestHome or os.clock() < (S.signBusyUntil or 0) then return end
    local now = os.clock()
    if now < (S.nextSpawnerCheck or 0) then return end
    S.nextSpawnerCheck = now + 15
    local shop, big = RX.spawnerShop(), RX.spawnerBig()
    if not shop or not big or not G.BlackMarketData then return end
    local orphan = RX.spawnerOrphan(big)
    if orphan then
        local on = tonumber(orphan:GetAttribute("Stack")) or 1
        local up = RX.spawnerUpCost(tonumber(orphan:GetAttribute("Level")) or 1, on)
        if not up or RX.attr("Bank", 0) + RX.stat("Coins") < up * 1.02 then return end
        RX.spawnerCycle(on, up, orphan)
        return
    end
    -- level 6 spawners left in the bag by a cycle stopped before the merge: just merge them
    if RX.bagSlot("spawner_" .. RX.SPAWNER.mob .. "_l6") then
        RX.spawnerCycle(0, 0, "bag")
        return
    end
    local okR, reach = pcall(G.Prestige.reach, P)
    if (okR and tonumber(reach) or RX.attr("Prestige", 0)) < shop.prestige then return end
    local n = math.clamp(math.floor(tonumber(S.spawnerPack) or RX.SPAWNER.pack), 1, 64)
    local cost, toks = RX.spawnerCost(n)
    if not cost or RX.attr("Tokens", 0) < toks or RX.attr("Bank", 0) < cost * 1.02 then return end
    RX.spawnerCycle(n, cost)
end

function RX.spawnerCycle(n, cost, orphan)
    if S.spawnerBusy then return end
    S.spawnerBusy = true
    -- safety net: the cycle's own waits add up to ~5 min; nothing may keep the main loop paused longer than 8
    local cycId = (S.spawnerRunId or 0) + 1
    S.spawnerRunId = cycId
    task.delay(480, function() if S.spawnerBusy and S.spawnerRunId == cycId then S.spawnerBusy = false end end)
    task.spawn(function()
        local root = RX.root()
        local home = root and root.CFrame
        local pocket = RX.stat("Coins")
        local stage = "start"
        local ok, err = pcall(function()
            local shop, big = RX.spawnerShop(), RX.spawnerBig()
            assert(shop and big, "no shop item or no level 6 block")
            local mob, st0 = RX.SPAWNER.mob, tonumber(big:GetAttribute("Stack")) or 1
            task.wait(0.5)   -- let any tick in progress finish
            -- a full inventory makes the shop refuse the purchase without a word (measured)
            -- measured on the main account: the pickaxe abilities set each other off (the blocks one breaks can fire
            -- the next), so the bag keeps filling even with mining paused. Turn every ability off for the cycle (the
            -- game's own "All Abilities" switch), let the running ones end, then sell and wait for room
            if P:GetAttribute("AbilitiesOff") ~= true then
                pcall(function() game:GetService("ReplicatedStorage").MC.Remotes.Setting:FireServer("AbilitiesOff") end)
                local t = os.clock()
                repeat task.wait(0.2) until P:GetAttribute("AbilitiesOff") == true or os.clock() - t > 4
                if P:GetAttribute("AbilitiesOff") == true then
                    S.abOffByScript = true
                    RX.savePrefs()
                end
                task.wait(3)   -- abilities already running finish breaking their blocks
            end
            for _ = 1, 8 do
                if RX.freeSlots() >= 3 then break end
                pcall(function() G.Action:FireServer("SellAll") end)
                pcall(RX.sellDrops, "spawner cycle")
                local t = os.clock()
                repeat task.wait(0.2) until RX.freeSlots() >= 3 or os.clock() - t > 2
            end
            assert(RX.freeSlots() >= 2, "inventory full (sell failed - are you in your own mine?)")
            local _, already = RX.bagSlot("spawner_" .. mob)
            already = already or 0
            -- the cycle's money comes out of the bank (+2% margin); whatever is not spent goes back at the end
            stage = "bank"
            local need = math.ceil(cost * 1.02)
            if need > 0 then assert(RX.bankMove("withdraw", need), "bank withdraw failed") end
            local newB, side
            if orphan == "bag" then
                RX.say("spawners: merging level 6 spawners left in the bag")
            elseif orphan then
                newB = orphan
                RX.say(string.format("spawners: finishing a level %s block of %s left by an earlier cycle",
                    tostring(orphan:GetAttribute("Level")), tostring(orphan:GetAttribute("Stack"))))
            else
                stage = "buy"
                local tok0 = RX.attr("Tokens", 0)
                task.wait(0.4)
                -- spawners left in the bag by an interrupted cycle are used first: only the missing ones are bought
                local missing = n - already
                for _ = 1, (missing > 0) and 3 or 0 do
                    pcall(function() G.Action:FireServer("ShopBuy", shop.ci, shop.pi, shop.key, missing) end)
                    local t = os.clock()
                    repeat task.wait(0.1) until RX.attr("Tokens", 0) < tok0 or os.clock() - t > 4
                    if RX.attr("Tokens", 0) < tok0 then break end
                end
                local _, got = RX.bagSlot("spawner_" .. mob)
                assert(got and got > 0, "purchase failed")
                -- more in the bag than paid for (left from an earlier cycle): the upgrade of the extra ones too
                if got > n then
                    local cAll, cN = RX.spawnerUpCost(1, got), RX.spawnerUpCost(1, n)
                    assert(cAll and cN, "upgrade price table failed")
                    if cAll > cN then assert(RX.bankMove("withdraw", math.ceil((cAll - cN) * 1.02)), "bank withdraw failed") end
                end
                n = got
            end
            -- stand on the big block (placing/mining reach) and pick a free side
            local top = big.Position + Vector3.new(0, big.Size.Y / 2 + 3.5, 0)
            RX.standOn(top); RX.tp(top)
            task.wait(0.4)
            side = RX.spawnerFreeSide(big)
            assert(side, "no free side next to the block")
            if not orphan then
            stage = "place"
            local mine0 = function(x)
                return x:IsA("BasePart") and tonumber(x:GetAttribute("Owner")) == P.UserId and x:GetAttribute("Mob") == mob
            end
            assert(RX.holdSlotOf("^spawner_" .. mob .. "$"), "could not hold the spawners")
            local folder = big.Parent
            local before = {}
            for _, x in ipairs(folder:GetChildren()) do before[x] = true end
            for _ = 1, 80 do
                if not RX.bagSlot("spawner_" .. mob) then break end
                if not newB then
                    pcall(function() G.Action:FireServer("PlaceSpawner", { big.Position + side * (big.Size.X / 2), side, big, true }) end)
                else
                    pcall(function() G.Action:FireServer("PlaceSpawner", { newB.Position + side * (newB.Size.X / 2), side, newB, true }) end)
                end
                task.wait(0.35)
                if not newB then
                    for _, x in ipairs(folder:GetChildren()) do if not before[x] and mine0(x) then newB = x end end
                end
                if not RX.holdSlotOf("^spawner_" .. mob .. "$") then break end
            end
            -- Owner/Mob may replicate a moment after the part: look again before giving up
            for _ = 1, 10 do
                if newB then break end
                task.wait(0.3)
                for _, x in ipairs(folder:GetChildren()) do if not before[x] and mine0(x) then newB = x end end
            end
            assert(newB, "place failed")
            assert(not RX.bagSlot("spawner_" .. mob), "not every spawner was placed")
            end
            if newB then
            -- level the new block to 6
            stage = "upgrade"
            for _ = 1, 12 do
                local lv = tonumber(newB:GetAttribute("Level")) or 1
                if lv >= 6 then break end
                pcall(function() G.BMRemote:FireServer("Upgrade", newB, "money") end)
                local t = os.clock()
                repeat task.wait(0.1) until (tonumber(newB:GetAttribute("Level")) or 1) ~= lv or os.clock() - t > 4
                task.wait(0.3)
            end
            assert((tonumber(newB:GetAttribute("Level")) or 1) >= 6, "upgrade did not reach level 6")
            -- pick it up (pickaxe in hand, shift = the whole block) and drop it next to the big one
            stage = "pickup"
            RX.standOn(top); RX.tp(top)   -- back on top of the big block (reach), whatever moved the body
            assert(RX.holdSlotOf("pickaxe"), "no pickaxe")
            -- measured: without shift (false) ~5 hits take the WHOLE block; with shift it is one spawner per ~5 hits
            local tPick = os.clock()
            while newB.Parent and os.clock() - tPick < n * 3 + 20 do
                if not tostring(P:GetAttribute("Held") or ""):find("pickaxe") then RX.holdSlotOf("pickaxe") end
                pcall(function() G.Action:FireServer("MineSpawner", newB, false) end)
                task.wait(0.3)
            end
            assert(not newB.Parent, "could not pick the block up")
            task.wait(0.5)
            end
            stage = "merge"
            RX.standOn(top); RX.tp(top)
            local l6 = "spawner_" .. mob .. "_l6"
            for _ = 1, 80 do
                if not RX.bagSlot(l6) then break end
                if not RX.holdSlotOf("^" .. l6 .. "$") then break end
                pcall(function() G.Action:FireServer("PlaceSpawner", { big.Position + side * (big.Size.X / 2), side, big, true }) end)
                task.wait(0.35)
            end
            assert(not RX.bagSlot(l6), "merge incomplete")
            if not orphan then S.spawnerBuys = (S.spawnerBuys or 0) + n end
            RX.say(string.format("spawners: %s %s, block %d -> %d", orphan == "bag" and "merged the bag" or (orphan and "finished a left-over block")
                or ("+" .. n), mob, st0, tonumber(big:GetAttribute("Stack")) or 0))
        end)
        if not ok then
            S.nextSpawnerCheck = os.clock() + 600
            pcall(RX.say, "spawner cycle stopped at " .. stage .. ": " .. tostring(err))
        end
        -- money that was not used goes back to the bank; the pocket stays as it was
        pcall(function()
            local spare = RX.stat("Coins") - pocket
            if spare >= 1000 then RX.bankMove("deposit", spare) end
        end)
        -- abilities back on (only if this script turned them off)
        pcall(RX.abilitiesRestore)
        pcall(function() RX.holdSlotOf("pickaxe") end)
        if home then pcall(function() local r = RX.root(); if r then r.CFrame = home; r.AssemblyLinearVelocity = Vector3.zero end end) end
        pcall(function() G.ClientState.closePrisonMenu() end)
        pcall(function() if RX.floor then RX.floor.CFrame = CFrame.new(0, -5000, 0) end end)
        S.spawnerBusy = false
    end)
end

--// ===================== REWARDS / PETS =====================
-- each reward only when it is ready (attributes), so the game never answers "already claimed"
function RX.claimAll()
    local now, n = workspace:GetServerTimeNow(), 0
    if now >= RX.attr("DailyAt", 0) + (tonumber(G.Rewards.DAILY_WAIT) or 72000) then
        pcall(function() G.Action:FireServer("DailyClaim") end); n = n + 1
    end
    local claimed, played = RX.attr("PlayClaimed", 0), RX.attr("PlaySec", 0)
    for j, tier in ipairs(G.Rewards.PLAYTIME or {}) do
        local bit = 2 ^ (j - 1)
        if (claimed // bit) % 2 == 0 and played >= (tonumber(tier.sec) or math.huge) then
            pcall(function() G.Action:FireServer("TimeClaim", j) end); n = n + 1
        end
    end
    if RX.attr("WheelSpins", 0) > 0 or RX.attr("WheelFreeAt", math.huge) <= now then
        pcall(function() G.Action:FireServer("WheelSpin") end); n = n + 1
    end
    -- once per session: outside the group / without the friend these never succeed
    if P:GetAttribute("GroupKeyAt") == nil and not S.groupTried then S.groupTried = true; pcall(function() G.Action:FireServer("GroupJoined") end) end
    if P:GetAttribute("FriendReward") ~= true and not S.friendTried then S.friendTried = true; pcall(function() G.Action:FireServer("FriendClaim") end) end
    if n > 0 then RX.say("rewards claimed (" .. n .. ")") end
end

function RX.claimTick()
    if not S.autoClaim then return end
    local now = os.clock()
    if now < S.nextClaim then return end
    S.nextClaim = now + 30
    RX.claimAll()
end

function RX.petTick()
    if not S.autoPets then return end
    local now = os.clock()
    if now < S.nextPet then return end
    local price = tonumber(G.PetList.PRICE) or 2500
    if RX.attr("Tokens", 0) < price + S.keepTokens then return end
    S.nextPet = now + 4
    pcall(function() G.Pets:FireServer("Open", 1) end)
    S.pets = S.pets + 1
    RX.say("pet egg opened")
end

function RX.ownedPets()
    local ok, list = pcall(function() return HttpService:JSONDecode(P:GetAttribute("PetsOwned") or "[]") end)
    return ok and type(list) == "table" and list or {}
end

function RX.wearTick()
    if not S.autoWear then return end
    local now = os.clock()
    if now < S.nextWear then return end
    S.nextWear = now + 8
    local field = ({ Money = "money", XP = "xp", Speed = "off" })[S.wearBy] or "money"
    local best, bestV = nil, -1
    for _, key in ipairs(RX.ownedPets()) do
        local def = G.PetList.byKey and G.PetList.byKey[key]
        local v = def and tonumber(def[field]) or 0
        if v > bestV then best, bestV = key, v end
    end
    if best and P:GetAttribute("PetOn") ~= best then
        pcall(function() G.Pets:FireServer("Wear", best) end)
        RX.say("wearing " .. tostring(best))
    end
end

--// ===================== PREFS =====================
function RX.savePrefs()
    if typeof(writefile) ~= "function" then return end
    local data = {}
    for _, k in ipairs(PREF_KEYS) do data[k] = S[k] end
    pcall(function()
        if typeof(makefolder) == "function" and not isfolder("FrutuosoPrisonPrestige") then makefolder("FrutuosoPrisonPrestige") end
        writefile(PREF_FILE, HttpService:JSONEncode(data))
    end)
end

function RX.loadPrefs()
    if typeof(readfile) ~= "function" or typeof(isfile) ~= "function" then return end
    local ok, data = pcall(function()
        -- first run with per-account files: start from the old shared file
        local file = isfile(PREF_FILE) and PREF_FILE or "FrutuosoPrisonPrestige/prefs_v1.json"
        if not isfile(file) then return nil end
        return HttpService:JSONDecode(readfile(file))
    end)
    if not ok or type(data) ~= "table" then return end
    for _, k in ipairs(PREF_KEYS) do
        if data[k] ~= nil and type(data[k]) == type(S[k]) then S[k] = data[k] end
    end
end
RX.loadPrefs()
-- a saved world that is gone from the game (Hollow Miner, Dec 31) falls back to Off
if S.worldMode == "Hollow Miner" then S.worldMode = "Off" end

S.startCoins, S.startBlocks = RX.stat("Coins"), RX.stat("Blocks")

--// ===================== WORLDS: Essence Mine, Void Mine, Dungeons, shops =====================
-- Shops buy from any distance (the server answers "Buy" from anywhere; measured from the private mine).
-- Each shop module exposes level(p,item) / price(p,item) / owned(p,item) / left(p,key,serverTime).
RX.B = 3.4
RX.ROOT_UP = 3.53 -- HumanoidRootPart height above the block the player stands on
RX.WORLD_MODES = { "Off", "Essence Mine", "Void Mine", "Dungeon", "Void Dragon", "Reaper King" }
RX.SHOPS = {
    { key = "essence", name = "Essence Shop", mod = "EssenceShop", remote = "Essence", cur = "EssenceNow", unit = "Essence" },
    { key = "void", name = "Void Shop", mod = "VoidShop", remote = "VoidMine", cur = "VoidNow", unit = "Shards" },
    { key = "souls", name = "Souls Shop", mod = "SoulShop", remote = "Souls", cur = "ReaperSouls", unit = "Souls" },
}
RX.BUY_DEFAULT = {
    essence = { finder = true, mythical = true, ancient = true },
    void = { finder = true, mythical = true, ancient = true, rift = true },
    souls = { mythical = true },
    dungeon = { up_damage = true, up_health = true, up_defense = true, up_credits = true, tokens = true, ancient = true },
}

function RX.shopMod(sh)
    if sh.M == nil then
        local ok, m = pcall(function() return require(G.PP:WaitForChild(sh.mod, 5)) end)
        sh.M = ok and type(m) == "table" and m or false
    end
    return sh.M or nil
end

function RX.dungeonMod()
    if RX._dshop == nil then
        local ok, m = pcall(function() return require(G.PP:WaitForChild("DungeonShop", 5)) end)
        RX._dshop = ok and type(m) == "table" and m or false
    end
    return RX._dshop or nil
end

-- every buyable item of a shop as { key, name, kind } (kind: level / hourly / once / repeat)
function RX.shopItems(shKey)
    if shKey == "dungeon" then
        local D = RX.dungeonMod()
        local out = {}
        if not D then return out end
        -- SUPPLIES (apples, TNT, totems) are left out: nothing in the script uses them in a run
        for _, sec in ipairs({ "UPGRADES", "REWARDS", "WEAPONS", "ARMOR" }) do
            for _, it in ipairs(D[sec] or {}) do
                out[#out + 1] = { key = it.key, name = it.name, item = it, sec = sec }
            end
        end
        return out
    end
    for _, sh in ipairs(RX.SHOPS) do
        if sh.key == shKey then
            local M, out = RX.shopMod(sh), {}
            if not M then return out end
            for _, it in ipairs(M.SHOP or {}) do out[#out + 1] = { key = it.key, name = it.name, item = it } end
            return out
        end
    end
    return {}
end

function RX.buySelected(shKey)
    S.buySel = type(S.buySel) == "table" and S.buySel or {}
    if type(S.buySel[shKey]) ~= "table" then
        local copy = {}
        for k, v in pairs(RX.BUY_DEFAULT[shKey] or {}) do copy[k] = v end
        S.buySel[shKey] = copy
    end
    return S.buySel[shKey]
end

-- can this shop item be bought right now? returns ok, price, why
function RX.canBuy(sh, M, it, money, now)
    if M.owned and select(2, pcall(M.owned, P, it)) == true then return false, 0, "owned" end
    local okP, price = pcall(M.price, P, it)
    price = okP and tonumber(price) or tonumber(it.price) or math.huge
    if it.hourly then
        local okL, left = pcall(M.left, P, it.key, now)
        if okL and tonumber(left) and tonumber(left) <= 0 then return false, price, "hour limit" end
    end
    if M.gate and it.gate then
        local okG, open = pcall(M.gate, P, it)
        if okG and open == false then return false, price, "locked" end
    end
    if money < price then return false, price, "need " .. RX.fmt(price - money) end
    return true, price
end

function RX.autoBuyTick()
    local now = os.clock()
    if now < (S.nextWorldBuy or 0) then return end
    S.nextWorldBuy = now + 2.5
    local st = workspace:GetServerTimeNow()
    for _, sh in ipairs(RX.SHOPS) do
        if S["buy_" .. sh.key] then
            local M = RX.shopMod(sh)
            local remote = M and G.PP:FindFirstChild(sh.remote)
            if remote then
                local money = tonumber(P:GetAttribute(sh.cur)) or 0
                local sel = RX.buySelected(sh.key)
                for _, it in ipairs(M.SHOP or {}) do
                    if sel[it.key] then
                        local ok, price = RX.canBuy(sh, M, it, money, st)
                        if ok then
                            pcall(function() remote:FireServer("Buy", it.key) end)
                            S.worldBuys = (S.worldBuys or 0) + 1
                            RX.say(sh.name .. ": bought " .. tostring(it.name))
                            return -- one purchase per pass: the balance attribute updates before the next
                        end
                    end
                end
            end
        end
    end
    if S.buy_dungeon then RX.dungeonBuy() end
end

-- Dungeon Shop: upgrades (levels), daily rewards, weapons/armor (once) and supplies
function RX.dungeonShopState()
    local D = G.PP:FindFirstChild("Dungeon")
    if D and os.clock() >= (S.dShopAsk or 0) then
        S.dShopAsk = os.clock() + 20
        pcall(function() D:FireServer("Shop") end)
    end
    return S.dShop
end

function RX.dungeonLevel(st, key)
    if type(st) ~= "table" then return 0 end
    local ups = st.ups
    if type(ups) == "table" then
        if tonumber(ups[key]) then return tonumber(ups[key]) end
        local n = 0
        for _, v in pairs(ups) do if v == key then n = n + 1 end end
        return n
    end
    return 0
end

function RX.dungeonBuy()
    local DS, R = RX.dungeonMod(), G.PP:FindFirstChild("Dungeon")
    local st = RX.dungeonShopState()
    if not DS or not R or type(st) ~= "table" then return end
    local credits = tonumber(P:GetAttribute("DungeonCredits")) or tonumber(st.credits) or 0
    local sel = RX.buySelected("dungeon")
    local function has(list, key)
        if type(list) ~= "table" then return false end
        for k, v in pairs(list) do if v == key or k == key then return true end end
        return false
    end
    for _, it in ipairs(RX.shopItems("dungeon")) do
        if sel[it.key] then
            local price, can = tonumber(it.item.price), true
            if it.sec == "UPGRADES" then
                local lv = RX.dungeonLevel(st, it.key)
                if lv >= (tonumber(it.item.max) or 0) then can = false end
                local okC, c = pcall(DS.upgradeCost, it.item, lv)
                price = okC and tonumber(c) or price
            elseif it.sec == "REWARDS" and it.item.daily then
                local used = 0
                if type(st.daily) == "table" then used = tonumber(st.daily[it.key]) or (has(st.daily, it.key) and 1 or 0) end
                if used >= it.item.daily then can = false end
            elseif it.sec == "WEAPONS" or it.sec == "ARMOR" then
                if has(st.gear, it.key) then can = false end
            elseif it.sec == "REWARDS" and it.item.slot and has(st.gear, it.key) then
                can = false
            end
            if can and price and credits >= price then
                pcall(function() R:FireServer("ShopBuy", it.key) end)
                S.worldBuys = (S.worldBuys or 0) + 1
                S.dShopAsk = 0
                RX.say("Dungeon Shop: bought " .. tostring(it.name))
                return
            end
        end
    end
    -- wear the best weapon/armor owned (gearUse holds what is worn)
    for _, sec in ipairs({ "WEAPONS", "ARMOR" }) do
        local best
        for _, it in ipairs(DS[sec] or {}) do if has(st.gear, it.key) then best = it.key end end
        if best and not has(st.gearUse, best) and os.clock() >= (S.dGearAt or 0) then
            S.dGearAt = os.clock() + 10
            pcall(function() R:FireServer("GearUse", best) end)
            S.dShopAsk = 0
        end
    end
end

-- progression text for the Worlds status box
function RX.shopProgress(sh)
    local M = RX.shopMod(sh)
    if not M then return "—" end
    local money = tonumber(P:GetAttribute(sh.cur)) or 0
    local st = workspace:GetServerTimeNow()
    local parts = { RX.fmt(money) .. " " .. sh.unit }
    local owned = 0
    local total = 0
    for _, it in ipairs(M.SHOP or {}) do
        if it.prices then
            local okL, lv = pcall(M.level, P, it)
            parts[#parts + 1] = string.format("%s %d/%d", (tostring(it.name):gsub(" Finder", "")), okL and lv or 0, #it.prices)
        elseif it.hourly then
            local okL, left = pcall(M.left, P, it.key, st)
            parts[#parts + 1] = string.format("%s %s/%s left", (tostring(it.name):gsub(" Key", "")), tostring(okL and left or "?"),
                tostring((M.HOUR_LIMIT or {})[it.key] or "?"))
        elseif it.cos or it.tag then
            total = total + 1
            if select(2, pcall(M.owned, P, it)) == true then owned = owned + 1 end
        end
    end
    if total > 0 then parts[#parts + 1] = string.format("cosmetics %d/%d", owned, total) end
    return table.concat(parts, "  ·  ")
end

function RX.dungeonProgress()
    local st = S.dShop
    local credits = tonumber(P:GetAttribute("DungeonCredits")) or 0
    local parts = { RX.fmt(credits) .. " credits" }
    local DS = RX.dungeonMod()
    if DS and type(st) == "table" then
        local lv, mx = 0, 0
        for _, u in ipairs(DS.UPGRADES or {}) do
            lv = lv + RX.dungeonLevel(st, u.key)
            mx = mx + (tonumber(u.max) or 0)
        end
        parts[#parts + 1] = string.format("upgrades %d/%d", lv, mx)
        local w, a = 0, 0
        for k, v in pairs(type(st.gear) == "table" and st.gear or {}) do
            local key = type(v) == "string" and v or (type(k) == "string" and k or "")
            if key:find("^dw_") then w = w + 1 elseif key ~= "" then a = a + 1 end
        end
        parts[#parts + 1] = string.format("weapons %d/%d  ·  armor %d/%d", w, #(DS.WEAPONS or {}), a, #(DS.ARMOR or {}))
    end
    local prof = S.dProfile
    if type(prof) == "table" then
        parts[#parts + 1] = string.format("best wave %s  ·  runs %s", tostring(prof.best or 0), tostring(prof.runs or 0))
    end
    return table.concat(parts, "  ·  ")
end

-- ===== mines (Essence / Void) =====
RX.MINE_WORLDS = {
    ["Essence Mine"] = { mod = "EssenceShop", open = "EssenceOpen", cur = "EssenceNow" },
    ["Void Mine"] = { mod = "VoidShop", open = "VoidOpen", cur = "VoidNow" },
}

function RX.worldMineInfo(mode)
    local w = RX.MINE_WORLDS[mode]
    if not w then return nil end
    if w.M == nil then
        local ok, m = pcall(function() return require(G.PP:WaitForChild(w.mod, 5)) end)
        w.M = ok and type(m) == "table" and m or false
    end
    return w, w.M or nil
end

function RX.insideWorld(M, pos)
    local c = M and M.CENTRE
    if not c or not pos then return false end
    local d = pos - c
    local B = M.BLOCK or RX.B
    return math.abs(d.X) < 60 * B and math.abs(d.Z) < 60 * B and d.Y > -40 * B and d.Y < 60 * B
end

function RX.portalPos(M)
    local p = M and M.PORTAL
    if typeof(p) == "Vector3" then return p, Vector3.new(10.2, 20.4, 2.2) end
    if type(p) == "table" and typeof(p.pos) == "Vector3" then return p.pos, p.size or Vector3.new(10.2, 20.4, 2.2) end
    return nil
end

function RX.mineWorldStep(mode, root, now)
    -- pulled into a Reaper fight (the boss portal): fight it out instead of teleporting away to blocks
    for _, f in ipairs(workspace:GetChildren()) do
        if f.Name:find("^PPReaperArena") then
            local fl = f:FindFirstChild("Floor")
            if fl and fl:IsA("BasePart") and (fl.Position - root.Position).Magnitude < 120 then
                S.bossFinish = "Reaper King"
                RX.bossHook("Reaper King")
                return
            end
        end
    end
    local w, M = RX.worldMineInfo(mode)
    if not M then S.status = mode .. ": data not found"; return end
    if G.PP:GetAttribute(w.open) ~= true then
        S.status = mode .. ": closed right now"
        if RX.insideWorld(M, root.Position) == false then return end
    end
    if not RX.insideWorld(M, root.Position) then
        if now < (S.worldEnterAt or 0) then return end
        S.worldEnterAt = now + 4
        local pos, size = RX.portalPos(M)
        if not pos then S.status = mode .. ": portal not found"; return end
        local feet = pos.Y - size.Y / 2 + RX.ROOT_UP + 0.3
        local thinX = size.X < size.Z
        local front = thinX and Vector3.new(pos.X - 4, feet, pos.Z) or Vector3.new(pos.X, feet, pos.Z + 4)
        RX.tp(front)
        task.delay(0.25, function() RX.tp(Vector3.new(pos.X, feet, pos.Z)) end)
        S.status = mode .. ": walking into the portal"
        return
    end
    -- inside: the normal mining loop works on these blocks (same folder, MineId essence/void)
    RX.mineHere(root, now)
    S.status = mode .. ": " .. S.status
end

-- ===== dungeon =====
-- a safe place to stand next to a mob: real ground under the feet (raycast), never over the void
function RX.groundAt(pos, below)
    if not RX.rayParams then
        RX.rayParams = RaycastParams.new()
        RX.rayParams.FilterType = Enum.RaycastFilterType.Exclude
        RX.rayParams.IgnoreWater = true
    end
    local skip = { workspace:FindFirstChild("PPMobs"), RX.floor }
    for _, pl in ipairs(Players:GetPlayers()) do if pl.Character then skip[#skip + 1] = pl.Character end end
    local list = {}
    for _, v in ipairs(skip) do if v then list[#list + 1] = v end end
    RX.rayParams.FilterDescendantsInstances = list
    local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -(below or 14), 0), RX.rayParams)
    if hit and hit.Normal.Y > 0.6 and hit.Instance.CanCollide then return hit.Position end
    return nil
end

function RX.safeSpotNear(target, from, radii)
    local dirs = {}
    local flat = Vector3.new(from.X - target.X, 0, from.Z - target.Z)
    if flat.Magnitude > 0.5 then dirs[1] = flat.Unit end
    for i = 0, 7 do
        local a = i * math.pi / 4
        dirs[#dirs + 1] = Vector3.new(math.cos(a), 0, math.sin(a))
    end
    for _, d in ipairs(dirs) do
        for _, r in ipairs(radii or { 3.5, 2, 5 }) do
            local p = target + d * r
            local g = RX.groundAt(p, 12)
            if g and math.abs(g.Y - (target.Y - 2.5)) < 7 then
                return Vector3.new(p.X, g.Y + RX.ROOT_UP, p.Z)
            end
        end
    end
    local g = RX.groundAt(target, 12)
    if g then return Vector3.new(target.X, g.Y + RX.ROOT_UP, target.Z) end
    return nil
end

function RX.dungeonMobs()
    local out, id = {}, type(S.dRun) == "table" and S.dRun.id or nil
    local folder = workspace:FindFirstChild("PPMobs")
    if not folder or not id then return out end
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:GetAttribute("Dungeon") == id and (tonumber(m:GetAttribute("Health")) or 1) > 0 then
            out[#out + 1] = m
        end
    end
    return out
end

function RX.dungeonHook()
    if RX.dConn then return end
    local R = G.PP:FindFirstChild("Dungeon")
    if not R then return end
    RX.dConn = R.OnClientEvent:Connect(function(kind, data)
        if kind == "Run" then
            S.dRun = type(data) == "table" and data or nil
            S.dRunAt = os.clock()
        elseif kind == "Profile" and type(data) == "table" then
            S.dProfile = data
        elseif kind == "Shop" and type(data) == "table" then
            S.dShop = data
        elseif kind == "Title" and tostring(data):find("Dungeon Over") then
            S.dOverAt = os.clock()
            S.dRuns = (S.dRuns or 0) + 1
        end
    end)
end

-- noclip while parked inside a pillar: the game's own movement would push the body out of the blocks,
-- so the position is set again every physics step and the character's parts do not collide
-- (the old per-frame noclip pin was removed: "inside the pillar" just drops the body to the floor inside the
-- column, which is what keeps the mobs off; kept as a no-op so the old calls stay valid)
function RX.noclipPin(on)
    if RX.pinConn then pcall(function() RX.pinConn:Disconnect() end); RX.pinConn = nil end
end

function RX.dungeonHold(root)
    if S.dPinPillar and S.dPillarInside then return end -- inside a pillar the body rests on its own
    -- pinned to the last safe spot: the custom movement drops the player into the arena void otherwise
    if S.dPin then
        if (root.Position - S.dPin).Magnitude > 1.2 then root.CFrame = CFrame.new(S.dPin) end
        root.AssemblyLinearVelocity = Vector3.zero
    end
end

-- ranged attacks: arrows/projectiles heading at the player get a side step onto safe ground
RX.D_RANGE = 9.5   -- hit range (server entity reach is 3 blocks = 10.2 studs)
RX.D_KEEP = 6.5    -- closer than this a mob can hit back: step away
RX.D_STAND = 8.5   -- where to stand from the mob
function RX.dodgeCheck(root, now)
    S.projLast = S.projLast or {}
    local seen = {}
    local danger
    for _, fname in ipairs({ "PPArrows", "PPBlastFX" }) do
        local f = workspace:FindFirstChild(fname)
        if f then
            for _, part in ipairs(f:GetDescendants()) do
                if part:IsA("BasePart") then
                    seen[part] = true
                    local p = part.Position
                    local last = S.projLast[part]
                    S.projLast[part] = { p, now }
                    if last and now > last[2] then
                        local v = (p - last[1]) / (now - last[2])
                        local sp = v.Magnitude
                        if sp > 12 and (p - root.Position).Magnitude < 40 then
                            local rel = root.Position - p
                            local t = rel:Dot(v) / (sp * sp)
                            if t > 0 and t < 1.2 and (rel - v * t).Magnitude < 4 then danger = v; break end
                        end
                    end
                end
            end
        end
        if danger then break end
    end
    for part in pairs(S.projLast) do if not seen[part] then S.projLast[part] = nil end end
    if not danger or now < (S.dodgeAt or 0) then return false end
    local side = danger:Cross(Vector3.new(0, 1, 0))
    if side.Magnitude < 0.1 then side = Vector3.new(1, 0, 0) end
    side = side.Unit
    for _, dir in ipairs({ side, -side }) do
        for _, dist in ipairs({ 5, 7, 3.5 }) do
            local p = root.Position + dir * dist
            local g = RX.groundAt(p, 12)
            if g and math.abs(g.Y + RX.ROOT_UP - root.Position.Y) < 6 then
                S.dPin = Vector3.new(p.X, g.Y + RX.ROOT_UP, p.Z)
                RX.tp(S.dPin)
                S.dodgeAt = now + 0.35
                S.dodges = (S.dodges or 0) + 1
                return true
            end
        end
    end
    return false
end

-- Pillar spots: the raised step round each pillar (brick + glass column) is out of reach for the mobs - they
-- cannot climb it - while we still hit them from there (shown by Nickolas in a live run).
function RX.dungeonPillarSpots()
    local folder = workspace:FindFirstChild("PPDungeons")
    local dun = folder and folder:FindFirstChildWhichIsA("Model")
    if not dun then
        for _, c in ipairs(folder and folder:GetChildren() or {}) do if c:FindFirstChild("Blocks") then dun = c; break end end
    end
    if not dun or not dun:FindFirstChild("Blocks") then return nil end
    if RX._pillarFor == dun and RX._pillars then
        return S.dPillarInside and RX._pillarCores and #RX._pillarCores > 0 and RX._pillarCores or RX._pillars
    end
    local B = RX.B
    -- arena floor: the block height with the most blocks
    local count, floorY, best = {}, nil, 0
    for _, b in ipairs(dun.Blocks:GetChildren()) do
        if b:IsA("BasePart") then
            local y = math.floor(b.Position.Y + 0.5)
            count[y] = (count[y] or 0) + 1
            if count[y] > best then best, floorY = count[y], b.Position.Y + b.Size.Y / 2 end
        end
    end
    if not floorY then return nil end
    -- columns above the floor
    local cols = {}
    for _, f in ipairs({ dun.Blocks, dun:FindFirstChild("Detail") }) do
        for _, b in ipairs(f and f:GetChildren() or {}) do
            if b:IsA("BasePart") and b.Position.Y > floorY and b.Position.Y < floorY + 20 then
                local k = math.floor(b.Position.X / B + 0.5) .. "," .. math.floor(b.Position.Z / B + 0.5)
                local c = cols[k]
                if not c then c = { n = 0, names = {}, x = b.Position.X, z = b.Position.Z }; cols[k] = c end
                c.n = c.n + 1
                c.names[b.Name] = true
            end
        end
    end
    local seen, centres = {}, {}
    for k, c in pairs(cols) do
        if c.n >= 3 and not seen[k] then
            local q, list = { k }, {}
            seen[k] = true
            while #q > 0 do
                local cur = table.remove(q)
                list[#list + 1] = cur
                local gx, gz = cur:match("(-?%d+),(-?%d+)")
                gx, gz = tonumber(gx), tonumber(gz)
                for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }) do
                    local nk = (gx + d[1]) .. "," .. (gz + d[2])
                    if cols[nk] and cols[nk].n >= 3 and not seen[nk] then seen[nk] = true; q[#q + 1] = nk end
                end
            end
            if #list <= 5 then
                local sx, sz, brick, glass = 0, 0, false, false
                for _, kk in ipairs(list) do
                    sx, sz = sx + cols[kk].x, sz + cols[kk].z
                    if cols[kk].names.burgundy_brick then brick = true end
                    if cols[kk].names.glass or cols[kk].names.dg_glass_black then glass = true end
                end
                if brick and glass then centres[#centres + 1] = Vector3.new(sx / #list, floorY, sz / #list) end
            end
        end
    end
    local spots, cores = {}, {}
    for _, c in ipairs(centres) do
        local stepY
        for i = 0, 7 do
            local dir = Vector3.new(math.cos(i * math.pi / 4), 0, math.sin(i * math.pi / 4))
            for _, r in ipairs({ 2.7, 3.4, 4.2, 5.1, 6 }) do
                local p = c + dir * r
                local g = RX.groundAt(Vector3.new(p.X, floorY + 10, p.Z), 14)
                if g and g.Y >= floorY + 2.2 and g.Y <= floorY + 4.6 then
                    local head = workspace:Raycast(g + Vector3.new(0, 0.3, 0), Vector3.new(0, 5, 0), RX.rayParams)
                    if not head then
                        spots[#spots + 1] = Vector3.new(p.X, g.Y + RX.ROOT_UP, p.Z)
                        stepY = stepY or g.Y
                        break
                    end
                end
            end
        end
        -- inside the pillar itself (noclip): the mobs cannot path into the column, the hit reaches through it
        if stepY then cores[#cores + 1] = Vector3.new(c.X, stepY + RX.ROOT_UP, c.Z) end
    end
    RX._pillarFor, RX._pillars, RX._pillarCores = dun, spots, cores
    S.dPillarCount = #cores
    return S.dPillarInside and #cores > 0 and cores or spots
end

-- the dungeon model whose pivot the saved spot is measured from
function RX.dungeonModel()
    local folder = workspace:FindFirstChild("PPDungeons")
    for _, c in ipairs(folder and folder:GetChildren() or {}) do
        if c:IsA("Model") and c:FindFirstChild("Blocks") then return c end
    end
end

function RX.dungeonSavedSpot()
    local dun, o = RX.dungeonModel(), S.dSaved
    if not dun or type(o) ~= "table" or not tonumber(o[1]) then return nil end
    return dun:GetPivot().Position + Vector3.new(tonumber(o[1]), tonumber(o[2]), tonumber(o[3]))
end

function RX.dungeonSaveHere()
    local dun, root = RX.dungeonModel(), RX.root()
    if not dun or not root then RX.say("dungeon: go inside the dungeon first"); return end
    local r = root.Position - dun:GetPivot().Position
    S.dSaved = { math.floor(r.X * 100 + 0.5) / 100, math.floor(r.Y * 100 + 0.5) / 100, math.floor(r.Z * 100 + 0.5) / 100 }
    S.dSpotMode = "Saved spot"
    pcall(function() ui.dSpotMode:SetValue("Saved spot") end)
    RX.savePrefs()
    RX.say(string.format("dungeon: spot saved (%.1f, %.1f, %.1f from the dungeon centre)", r.X, r.Y, r.Z))
end

function RX.dungeonStep(root, now)
    RX.dungeonHook()
    local R = G.PP:FindFirstChild("Dungeon")
    if not R then S.status = "dungeon: remote not found"; return end
    local run = S.dRun
    -- re-attach to a run that is already going (script reloaded mid-run: no "Run" event arrives until a kill)
    if not run then
        local folder = workspace:FindFirstChild("PPMobs")
        for _, m in ipairs(folder and folder:GetChildren() or {}) do
            local id = m:IsA("Model") and m:GetAttribute("Dungeon")
            if type(id) == "string" and id ~= "PPEndFight" and (m:GetPivot().Position - root.Position).Magnitude < 400 then
                S.dRun = { id = id, phase = "running", wave = 0, mobs = 0, souls = 0 }
                run = S.dRun
                break
            end
        end
    end
    local phase = type(run) == "table" and run.phase or nil
    local livePhase = phase == "lobby" or phase == "countdown" or phase == "running"
    if not phase or not livePhase or (S.dOverAt and now - S.dOverAt < 6 and phase ~= "lobby" and phase ~= "countdown") then
        S.dPin = nil
        if now < (S.dNextCreate or 0) then S.status = "dungeon: waiting for the next run"; return end
        S.dNextCreate = now + 8
        -- parties are made from the prison, not from inside the Essence/Void mines
        for _, wm in ipairs({ "Essence Mine", "Void Mine" }) do
            local _, M = RX.worldMineInfo(wm)
            if M and RX.insideWorld(M, root.Position) then
                pcall(function() G.Action:FireServer("Spawn") end)
                S.dNextCreate = now + 3
                S.status = "dungeon: leaving the " .. wm
                return
            end
        end
        -- a run that ended on a terminal phase may leave the body in the arena: Spawn first, Create on the next pass
        if run then
            S.dRun = nil
            pcall(function() G.Action:FireServer("Spawn") end)
            S.dNextCreate = now + 3
            S.status = "dungeon: run over - back to spawn"
            return
        end
        S.dRun = nil
        -- one request at a time: a second FireServer in the same frame is dropped by the server
        pcall(function() R:FireServer("Create", "starter") end)
        task.delay(3, function() if not S.dRun then pcall(function() R:FireServer("Profile") end) end end)
        S.status = "dungeon: creating a solo run"
        return
    end
    if phase ~= "running" then S.dPin = nil; S.dPinPillar = false; RX.noclipPin(false) end
    if phase == "lobby" then
        if now >= (S.dNextStart or 0) then
            S.dNextStart = now + 4
            pcall(function() R:FireServer("Start") end)
        end
        S.status = "dungeon: starting"
        return
    end
    if phase == "countdown" then S.status = "dungeon: countdown"; return end
    -- running
    local hum = root.Parent:FindFirstChildOfClass("Humanoid")
    local hpPct = hum and hum.MaxHealth > 0 and hum.Health / hum.MaxHealth * 100 or 100
    local wave = tonumber(run.wave) or 0
    if (S.dLeaveWave > 0 and wave >= S.dLeaveWave) or (S.dLeaveHp > 0 and hpPct <= S.dLeaveHp) then
        -- measured: after Leave the server keeps phase "running" (wave 0, no mobs) and the body stays in the arena;
        -- Spawn takes it out. Then the run is over for the script and a new one is created later
        pcall(function() R:FireServer("Leave") end)
        task.delay(0.3, function() pcall(function() G.Action:FireServer("Spawn") end) end)
        RX.say(string.format("dungeon: left at wave %d (%.0f%% hp)", wave, hpPct))
        S.dRun = nil; S.dPin = nil; S.dPinPillar = false
        S.dOverAt = now; S.dNextCreate = now + 10
        S.status = "dungeon: left"
        return
    end
    -- weapon in hand
    if now >= (S.dSelAt or 0) then
        local held = tostring(P:GetAttribute("Held") or "")
        if not held:find("sword") and not held:find("^dw_") and not held:find("axe") and not held:find("dagger") then
            S.dSelAt = now + 1
            local slots = G.ClientState.slots or {}
            for i = 1, (G.ItemConfig.HOTBAR or 9) do
                local s = slots[i]
                local id = type(s) == "table" and tostring(s.id) or ""
                if id:find("sword") or id:find("^dw_") or id:find("blade") or id:find("dagger") then
                    pcall(function() G.Select:FireServer(i) end)
                    S.dWeaponOk = true; S.dWeaponMoves = 0
                    break
                end
                if i == (G.ItemConfig.HOTBAR or 9) then S.dWeaponOk = false end
            end
            -- weapon only in the bag: bring it to the hotbar (next pass selects it)
            if S.dWeaponOk == false and (S.dWeaponMoves or 0) < 3 then
                S.dWeaponMoves = (S.dWeaponMoves or 0) + 1
                for i = (G.ItemConfig.HOTBAR or 9) + 1, (G.ItemConfig.SLOTS or 36) do
                    local s = slots[i]
                    local id = type(s) == "table" and tostring(s.id) or ""
                    if id:find("sword") or id:find("^dw_") or id:find("blade") or id:find("dagger") then
                        G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
                        pcall(function() G.Move:FireServer(i, 2, nil, G.ClientState.moveSeq) end)
                        break
                    end
                end
            end
        end
    end
    -- saved spot: stand there the whole run and hit whatever comes in reach
    if S.dSpotMode == "Saved spot" then
        local spot = RX.dungeonSavedSpot()
        if spot then
            if (root.Position - spot).Magnitude > 3 and now >= (S.dMoveAt or 0) then
                S.dMoveAt = now + 1
                RX.tp(spot)
            end
            S.dPin, S.dPinPillar = nil, false
            local n = 0
            for _, m in ipairs(RX.dungeonMobs()) do
                n = n + 1
                if (m:GetPivot().Position - root.Position).Magnitude <= RX.D_RANGE + 0.3 and now >= (S.mobHit[m] or 0) then
                    S.mobHit[m] = now + 0.5
                    pcall(function() G.Mine:FireServer("attack", m) end)
                end
            end
            S.status = string.format("dungeon: saved spot  ·  wave %d  ·  %d mobs  ·  %.0f%% hp", wave, n, hpPct)
            return
        end
    end
    local best, bd = nil, math.huge
    for _, m in ipairs(RX.dungeonMobs()) do
        local d = (m:GetPivot().Position - root.Position).Magnitude
        if d < bd then best, bd = m, d end
    end
    if not best then
        RX.dungeonHold(root)
        S.status = string.format("dungeon: wave %d cleared  ·  %d souls", wave, tonumber(run.souls) or 0)
        return
    end
    -- a mob no pillar can reach (stuck far from every pillar): go after it in the open for a while
    local outOfPillarReach = false
    if S.dPillar then
        local spots0 = RX.dungeonPillarSpots()
        if spots0 and #spots0 > 0 then
            -- only when EVERY mob left is out of reach of every pillar, for 10 s
            local anyReachable = false
            for _, m in ipairs(RX.dungeonMobs()) do
                local mp = m:GetPivot().Position
                for _, sp in ipairs(spots0) do
                    if (Vector3.new(sp.X - mp.X, 0, sp.Z - mp.Z)).Magnitude <= RX.D_RANGE + 1 then anyReachable = true; break end
                end
                if anyReachable then break end
            end
            if anyReachable then S.dPillarOkAt = now end
            if not anyReachable and now - (S.dPillarOkAt or now) > 10 then outOfPillarReach = true end
        end
    end
    if S.dPillar and not outOfPillarReach then
        local spots = RX.dungeonPillarSpots()
        if spots and #spots > 0 then
            local inReach = bd <= RX.D_RANGE
            if inReach then S.dReachAt = now end
            local onSpot = S.dPin and S.dPinPillar
            if not onSpot or (not inReach and now - (S.dReachAt or 0) > 1.5 and now >= (S.dMoveAt or 0)) then
                -- the pillar step closest to the nearest mob
                local mp, bestSpot, bestD = best:GetPivot().Position, nil, math.huge
                for _, sp in ipairs(spots) do
                    local d = (Vector3.new(sp.X - mp.X, 0, sp.Z - mp.Z)).Magnitude
                    if d < bestD then bestSpot, bestD = sp, d end
                end
                if bestSpot and (not S.dPin or (bestSpot - S.dPin).Magnitude > 1) then
                    S.dPin, S.dPinPillar = bestSpot, true
                    -- one teleport into the pillar, then let go: the body drops onto the floor inside the block and
                    -- stays there (pinning every frame made it bounce)
                    S.dMoveAt = now + 1.2
                    S.dReachAt = now
                    RX.tp(bestSpot)
                end
            end
            if not S.dPillarInside then RX.dungeonHold(root) end
            for _, m in ipairs(RX.dungeonMobs()) do
                if (m:GetPivot().Position - root.Position).Magnitude <= RX.D_RANGE + 0.3 and now >= (S.mobHit[m] or 0) then
                    S.mobHit[m] = now + 0.5
                    pcall(function() G.Mine:FireServer("attack", m) end)
                end
            end
            S.status = string.format("dungeon: pillar  ·  wave %d  ·  %d mobs  ·  %.0f%% hp  ·  nearest %.1f", wave,
                tonumber(run.mobs) or 0, hpPct, bd)
            return
        end
    end
    S.dPinPillar = false
    RX.noclipPin(false)
    if RX.dodgeCheck(root, now) then S.status = "dungeon: dodged a shot"; return end
    -- keep the distance: close enough to hit (<= 9.5 studs), far enough that melee mobs cannot hit back
    if (bd > RX.D_RANGE or bd < RX.D_KEEP) and now >= (S.dMoveAt or 0) then
        S.dMoveAt = now + 0.3
        local spot = RX.safeSpotNear(best:GetPivot().Position, root.Position, { RX.D_STAND, 7.5, 9.2, 6.8 })
        if spot then
            S.dPin = spot
            RX.tp(spot)
        elseif bd > RX.D_RANGE then
            S.status = "dungeon: mob over the void - waiting"
            return
        end
    end
    RX.dungeonHold(root)
    for _, m in ipairs(RX.dungeonMobs()) do
        if (m:GetPivot().Position - root.Position).Magnitude <= RX.D_RANGE + 0.3 and now >= (S.mobHit[m] or 0) then
            S.mobHit[m] = now + 0.5
            pcall(function() G.Mine:FireServer("attack", m) end)
        end
    end
    S.status = string.format("dungeon: wave %d  ·  %d mobs  ·  %.0f%% hp  ·  %.1f studs", wave, tonumber(run.mobs) or 0, hpPct, bd)
end

-- ===== bosses: Void Dragon, Reaper King (the Hollow Miner left the game on Dec 31) =====
-- The bosses are drawn on the client; the server sends their state and every attack as events (offsets from the arena
-- centre C). Damage is by bow: Combat "draw" true, ~1 s charge, then Combat "shoot", direction (the same calls the
-- game's own client makes). The engine mirrors the events, keeps the player out of every marked area, stands in the
-- light when time stops, fights the Reaper's turn duel and shoots only in the windows where the boss can be hurt.
RX.BOSSES = {
    ["Void Dragon"] = { remote = "BossFight", mod = "EndFight", solo = { "Solo" } },
    ["Reaper King"] = { remote = "ReaperBoss", mod = "ReaperKing", solo = { "Solo", 1 }, gate = "ReaperKingOpen" },
}
RX.HAZARD_EVENTS = { Line = true, Mark = true, Slam = true, Arc = true, Spin = true, Blink = true, Wave = true, Cage = true,
    Furrow = true, Shot = true, Crash = true, Breath = true, Cloud = true, Orb = true, Pick = true, Step = true }
RX.WINDOW_ACTS = { down = true, tired = true, stun = true, stuck = true }

function RX.bossInfo(name)
    local b = RX.BOSSES[name]
    if not b then return nil end
    if b.M == nil then
        local ok, m = pcall(function() return require(G.PP:WaitForChild(b.mod, 5)) end)
        b.M = ok and type(m) == "table" and m or false
    end
    return b
end

function RX.bossVec(C, v)
    if typeof(v) ~= "Vector3" then return nil end
    if C and v.Magnitude < 400 then return C + v end
    return v
end

function RX.bossHook(name)
    local b = RX.bossInfo(name)
    if not b then return end
    if RX.bConn and RX.bConnName == name and S.bs then return end
    if RX.bConn then pcall(function() RX.bConn:Disconnect() end) end
    local R = G.PP:FindFirstChild(b.remote)
    if not R then return end
    RX.bConnName = name
    S.bs = { hazards = {} }
    RX.bConn = R.OnClientEvent:Connect(function(kind, ...)
        local bs = S.bs
        local a = { ... }
        local now = os.clock()
        if kind ~= "Run" then bs.liveAt = now end
        if kind == "Run" then
            local st = a[1]
            bs.run = type(st) == "table" and st or nil
            if bs.run and typeof(bs.run.C) == "Vector3" then bs.C = bs.run.C end
            if bs.run and bs.run.st then bs.st = bs.run.st end
            if not bs.run then bs.window, bs.safe, bs.battle = nil, nil, nil end
            local state = bs.run and (bs.run.state or bs.run.phase)
            if state == "won" then S.bossWins = (S.bossWins or 0) + 1 end
            -- measured on the Reaper: "won" is followed by Run nil in the same instant and, unless Leave goes out right
            -- then, the server chains straight into another round ("Again"). Leave from the listener itself
            if state == "won" or state == "lost" or state == "over" or state == "failed" then
                pcall(function() R:FireServer("Leave") end)
                S.bossEnterAt = now + 12   -- the next entry waits its 12 s from here
            end
        elseif kind == "Dragon" then
            bs.st = a[1]
            if typeof(a[2]) == "Vector3" then bs.C = a[2] end
        elseif kind == "State" then
            bs.st = a[1]
        elseif kind == "Act" or kind == "DAct" then
            local act, secs = tostring(a[1]), tonumber(a[3]) or 1
            bs.act = act
            if RX.WINDOW_ACTS[act] then bs.window = now + secs end
            if act == "spin" or act == "slash" or act == "sweep" or act == "chop" or act == "charge" or act == "stomp" or act == "slam" then
                bs.kingZone = { r = (act == "spin" or act == "stomp") and 23 or 15, till = now + secs + 0.5 }
            elseif act == "dash" then
                local du = bs.duel
                if type(du) == "table" and typeof(du.p0) == "Vector3" and typeof(du.p1) == "Vector3" then
                    table.insert(bs.hazards, { kind = "dash", a = du.p0, b = du.p1, r = 9, till = now + secs + 0.5 })
                end
            end
        elseif kind == "Hurt" then
            -- live boss hp (the Run table is only resent on phase changes)
            if bs.run and tonumber(a[1]) then bs.run.hp = math.floor(tonumber(a[1])); bs.run.maxHp = tonumber(a[2]) or bs.run.maxHp end
        elseif kind == "Ghost" then
            -- Reaper ghosts (key, model, offset): they home in and bite; an arrow kills them
            bs.ghosts = bs.ghosts or {}
            bs.ghosts[a[1]] = { m = a[2], at = typeof(a[3]) == "Vector3" and a[3] or nil, born = now }
        elseif kind == "GhostGone" then
            if bs.ghosts then bs.ghosts[a[1]] = nil end
            if a[3] == "kill" then S.bossGhostKills = (S.bossGhostKills or 0) + 1 end
        elseif kind == "Ouch" then
            S.bossOuch = (S.bossOuch or 0) + 1
            bs.lastOuch = { at = now, act = bs.act }
        elseif kind == "Duel" then
            bs.duel = a[1]
        elseif kind == "DuelOff" then
            bs.duel = nil
        elseif kind == "Freeze" then
            local off, r, dur = a[3], tonumber(a[4]) or 8, tonumber(a[2]) or 4
            if typeof(off) == "Vector3" then bs.safe = { off = off, r = r, till = now + dur + 0.5 } end
        elseif kind == "Unfreeze" or kind == "Drop" then
            if kind == "Unfreeze" then bs.safe = nil end
        elseif kind == "Under" then
            -- THE UNDERWORLD: the player drops to C + UNDER and must get back on top of their own body by the altar
            bs.under = a[1] == true
            bs.hazards = {}
            bs.safe = nil
            S.dPin = nil
        elseif kind == "Soul" then
            bs.soulAt = now
        elseif kind == "Scythe" then
            if typeof(a[1]) == "Vector3" then bs.take = a[1] end
        elseif kind == "Battle" then
            -- ("Turn", {who, me, k, kmax, lives, till, charge, n}) - or positional in older builds
            local t = type(a[2]) == "table" and a[2] or nil
            if t then
                bs.battle = { who = t.who, me = tonumber(t.me), charge = t.charge, at = now, turn = a[1] }
            else
                bs.battle = { who = a[1], me = tonumber(a[4]), charge = a[8], at = now }
            end
        elseif kind == "CrystalBoom" then
            bs.crystalsDown = bs.crystalsDown or {}
            bs.crystalsDown[tonumber(a[1]) or -1] = true
        elseif kind == "Spin" and typeof(a[1]) == "Vector3" and typeof(a[2]) == "Vector3" then
            local t0, d = tonumber(a[3]) or workspace:GetServerTimeNow(), tonumber(a[4]) or 1
            local left = t0 + 2 * d - workspace:GetServerTimeNow()
            table.insert(bs.hazards, { kind = "Spin", a = a[1], b = a[2], r = 13, till = now + math.max(0.5, left) + 0.4 })
        elseif RX.HAZARD_EVENTS[kind] then
            local vecs, nums = {}, {}
            for _, v in ipairs(a) do
                if typeof(v) == "Vector3" then vecs[#vecs + 1] = v elseif type(v) == "number" then nums[#nums + 1] = v end
            end
            if #vecs >= 1 then
                -- measured on the Reaper: Line(a, b, width, duration) - same order as Spin; the old guess took the
                -- width as the duration (5.1 s instead of 0.94 s). Positional first, guess only as a fallback
                local dur, width = 2, 6
                local nv = #vecs
                local w0, d0 = tonumber(a[nv + 1]), tonumber(a[nv + 2])
                if #a == nv + 2 and w0 and d0 and w0 >= 1 and w0 <= 40 and d0 > 0 and d0 < 15 then
                    width, dur = w0, d0
                else
                    for _, n in ipairs(nums) do if n > 0.05 and n < 10 then dur = n end end
                    for _, n in ipairs(nums) do if n >= 2 and n <= 30 then width = n; break end end
                end
                local hz = { kind = kind, a = vecs[1], b = vecs[2], r = width, till = now + dur + 0.6 }
                -- the Reaper's dash runs a little past the marked line's end: stretch it by 30% (measured hits at the tip)
                if kind == "Line" and hz.b then hz.b = hz.a + (hz.b - hz.a) * 1.3; hz.r = hz.r + 1 end
                -- the Reaper's flame marks keep burning after the warning
                if kind == "Mark" and table.find(a, "flame") then hz.till = now + dur + 3 end
                if kind == "Arc" and vecs[2] and vecs[2].Magnitude <= 1.5 then
                    -- slash (p, facing, radius, secs): measured hits came from the sides of the swing too, so the
                    -- whole circle round p is kept clear, not only the strip along the facing
                    hz.b = nil
                    hz.r = width + 1
                end
                table.insert(bs.hazards, hz)
            end
        end
    end)
end

-- where the boss stands now (Reaper duel), or nil
function RX.bossKingPos(bs)
    local du, C = bs.duel, bs.C
    if not C or type(du) ~= "table" or typeof(du.p0) ~= "Vector3" then return nil end
    local p1 = typeof(du.p1) == "Vector3" and du.p1 or du.p0
    local st = workspace:GetServerTimeNow()
    local alpha = (tonumber(du.d) or 0) > 0 and math.clamp((st - (tonumber(du.t0) or st)) / du.d, 0, 1) or 1
    return C + du.p0:Lerp(p1, alpha)
end

-- live Reaper ghosts: { pos, vel } of each one still flying
function RX.bossGhosts(bs)
    local out = {}
    for key, g in pairs(bs.ghosts or {}) do
        local m = g.m
        local body = typeof(m) == "Instance" and m.Parent and (m:IsA("BasePart") and m or m:FindFirstChild("Body", true))
        if body and body:IsA("BasePart") then
            out[#out + 1] = { pos = body.Position, vel = body.AssemblyLinearVelocity, key = key }
        elseif os.clock() - (g.born or 0) > 30 then
            bs.ghosts[key] = nil
        end
    end
    return out
end

-- how close a point is to the active danger (0 = safe)
function RX.bossDanger(bs, p)
    local C, now, worst = bs.C, os.clock(), 0
    -- ghosts bite on contact: stay 14 studs off each one
    for _, g in ipairs(RX.bossGhosts(bs)) do
        local d = (Vector3.new(p.X - g.pos.X, 0, p.Z - g.pos.Z)).Magnitude
        if d < 14 then worst = math.max(worst, 14 - d) end
    end
    -- never stand next to the boss: 12 studs always, more while he swings/spins
    local king = RX.bossKingPos(bs)
    if king then
        local keep = 12
        if bs.kingZone and now < bs.kingZone.till then keep = bs.kingZone.r end
        local d = (Vector3.new(p.X - king.X, 0, p.Z - king.Z)).Magnitude
        if d < keep + 3 then worst = math.max(worst, keep + 3 - d) end
    end
    for i = #bs.hazards, 1, -1 do
        local hz = bs.hazards[i]
        if now > hz.till then
            table.remove(bs.hazards, i)
        else
            local A = RX.bossVec(C, hz.a)
            local d
            if hz.b then
                local B = RX.bossVec(C, hz.b)
                local ab = Vector3.new(B.X - A.X, 0, B.Z - A.Z)
                local ap = Vector3.new(p.X - A.X, 0, p.Z - A.Z)
                local t = ab.Magnitude > 0 and math.clamp(ap:Dot(ab) / ab:Dot(ab), 0, 1) or 0
                d = (ap - ab * t).Magnitude
            else
                d = (Vector3.new(p.X - A.X, 0, p.Z - A.Z)).Magnitude
            end
            local margin = hz.r + 3
            if d < margin then worst = math.max(worst, margin - d) end
        end
    end
    return worst
end

function RX.bossGroundY(bs, p)
    local g = RX.groundAt(Vector3.new(p.X, (bs.C and bs.C.Y or p.Y) + 6, p.Z), 20)
    return g and g.Y or (bs.C and bs.C.Y) or nil
end

-- best place to stand: the light when time stops, otherwise out of every marked area, inside the arena
function RX.bossMove(name, bs, root, now)
    if now < (bs.moveAt or 0) then return end
    local C = bs.C
    if bs.safe and now < bs.safe.till and C then
        local goal = RX.bossVec(C, bs.safe.off)
        local gy = RX.bossGroundY(bs, goal)
        if gy and (Vector3.new(root.Position.X - goal.X, 0, root.Position.Z - goal.Z)).Magnitude > bs.safe.r * 0.5 then
            S.dPin = Vector3.new(goal.X, gy + RX.ROOT_UP, goal.Z)
            RX.tp(S.dPin)
            bs.moveAt = now + 0.3
        end
        return
    end
    if bs.take and C and tostring(bs.run and bs.run.goal or ""):find("SCYTHE") then
        local goal = RX.bossVec(C, bs.take)
        local gy = RX.bossGroundY(bs, goal)
        if gy then S.dPin = Vector3.new(goal.X, gy + RX.ROOT_UP, goal.Z); RX.tp(S.dPin); bs.moveAt = now + 0.5 end
        return
    end
    if RX.bossDanger(bs, root.Position) <= 0 then return end
    local best, bestScore
    local arena = C and (name == "Void Dragon" and 48 * RX.B or 20 * RX.B) or 40 -- Reaper seen 62 studs from C
    for ring = 1, 4 do
        for i = 0, 11 do
            local ang = i * math.pi / 6 + ring * 0.3
            local p = root.Position + Vector3.new(math.cos(ang), 0, math.sin(ang)) * (ring * 6)
            local okArena = not C or (Vector3.new(p.X - C.X, 0, p.Z - C.Z)).Magnitude < arena
            if okArena then
                local score = RX.bossDanger(bs, p) * 10 + ring
                if not bestScore or score < bestScore then
                    local gy = RX.bossGroundY(bs, p)
                    if gy then best, bestScore = Vector3.new(p.X, gy + RX.ROOT_UP, p.Z), score end
                end
            end
        end
    end
    if best then
        S.dPin = best
        RX.tp(best)
        bs.moveAt = now + 0.25
        S.bossDodges = (S.bossDodges or 0) + 1
    end
end

-- where to shoot right now (nil = do not shoot)
function RX.bossTarget(name, bs, now)
    local C, M = bs.C, RX.bossInfo(name).M
    if not C then return nil end
    local st = workspace:GetServerTimeNow()
    if name == "Void Dragon" then
        local run = bs.run or {}
        if (tonumber(run.crystals) or 0) > 0 and M and M.crystalAt then
            for i = 1, 10 do
                if not (bs.crystalsDown and bs.crystalsDown[i]) then
                    local ok, off = pcall(M.crystalAt, i)
                    if ok and typeof(off) == "Vector3" then return C + off + Vector3.new(0, 1.9 * RX.B, 0) end
                end
            end
        end
        if bs.st and M and M.pose then
            local ok, pose = pcall(M.pose, bs.st, st)
            local pos = ok and (typeof(pose) == "CFrame" and pose.Position or (typeof(pose) == "Vector3" and pose)) or nil
            if pos then return C + pos end
        end
        return nil
    end
    if name == "Reaper King" then
        -- a ghost closing in is shot first, whatever the boss is doing
        local root = RX.root()
        local bestG, bd = nil, 50
        for _, g in ipairs(RX.bossGhosts(bs)) do
            local d = root and (g.pos - root.Position).Magnitude or 999
            if d < bd then bestG, bd = g, d end
        end
        if bestG then return bestG.pos + bestG.vel * math.min(0.6, bd / 90) end
    end
    if not bs.window or now > bs.window then return nil end
    if name == "Reaper King" then
        local du = bs.duel
        if type(du) == "table" and typeof(du.p0) == "Vector3" then
            local p1 = typeof(du.p1) == "Vector3" and du.p1 or du.p0
            local alpha = (tonumber(du.d) or 0) > 0 and math.clamp((st - (tonumber(du.t0) or st)) / du.d, 0, 1) or 1
            return C + du.p0:Lerp(p1, alpha) + Vector3.new(0, 3.5 * 5.2, 0)
        end
        if bs.st and typeof(bs.st.p0) == "Vector3" then return C + bs.st.p0 + Vector3.new(0, 12, 0) end
        return nil
    end
    return nil
end

function RX.bossShoot(bs, target, root, now)
    local combat = G.McRemotes:FindFirstChild("Combat")
    if not combat then return end
    local held = tostring(P:GetAttribute("Held") or "")
    if not held:find("bow") then
        if now >= (bs.selAt or 0) then
            bs.selAt = now + 0.8
            local hot, any = RX.findItem("bow")
            if not hot and any and (bs.bowMoves or 0) < 3 then
                -- bow outside the hotbar: bring it to the last hotbar slot first (3 tries at most)
                bs.bowMoves = (bs.bowMoves or 0) + 1
                G.ClientState.moveSeq = (G.ClientState.moveSeq or 0) + 1
                pcall(function() G.Move:FireServer(any, G.ItemConfig.HOTBAR or 9, nil, G.ClientState.moveSeq) end)
                bs.selAt = now + 0.6
            elseif hot then
                pcall(function() G.Select:FireServer(hot) end)
            end
            bs.noBow = not hot and not any
        end
        return
    end
    bs.noBow = false
    if not bs.drawAt then
        bs.drawAt = now
        pcall(function() combat:FireServer("draw", true) end)
        return
    end
    if now - bs.drawAt < 1.05 then return end
    local eye = root.Position + Vector3.new(0, 1.6, 0)
    local to = target - eye
    local flat = Vector3.new(to.X, 0, to.Z).Magnitude
    local dir = (to + Vector3.new(0, flat * (S.bossArc or 0.12), 0)).Unit -- arrows drop: aim a little high
    pcall(function() combat:FireServer("shoot", dir) end)
    bs.drawAt = nil
    S.bossShots = (S.bossShots or 0) + 1
end

function RX.bossStep(name, root, now)
    -- pulled into a Reaper fight while another boss is picked: finish that fight first
    if name ~= "Reaper King" and not S.bossFinish then
        for _, f in ipairs(workspace:GetChildren()) do
            if f.Name:find("^PPReaperArena") then
                local fl = f:FindFirstChild("Floor")
                if fl and fl:IsA("BasePart") and (fl.Position - root.Position).Magnitude < 120 then
                    S.bossFinish = "Reaper King"
                    RX.bossHook("Reaper King")
                    return
                end
            end
        end
    end
    local b = RX.bossInfo(name)
    if not b or not b.M then S.status = name .. ": data not found"; return end
    RX.bossHook(name)
    local bs = S.bs or { hazards = {} }
    local R = G.PP:FindFirstChild(b.remote)
    -- a fight that went silent (no event for 25 s: kicked, arena gone, no closing Run) is over for the script
    if bs.run and bs.liveAt and now - bs.liveAt > 25 then bs.run = nil; bs.hazards = {}; bs.liveAt = nil end
    local state = bs.run and (bs.run.state or bs.run.phase)
    -- end of the fight: a terminal state (only "won" was handled before) or endsAt passing. Unknown state names of the
    -- Dragon are not treated as the end, only the clearly terminal ones
    local ENDS = { won = true, lost = true, over = true, ended = true, done = true, dead = true, fail = true, failed = true,
        timeout = true, victory = true, defeat = true, finished = true }
    local live = not ENDS[tostring(state)]
    local endsAt = bs.run and tonumber(bs.run.endsAt)
    if bs.run and (not live or (endsAt and workspace:GetServerTimeNow() > endsAt + 5)) then
        if not bs.endedAt then
            bs.endedAt = now
            RX.say(string.format("%s: fight over (%s)", name, tostring(state)))
            pcall(function() R:FireServer("Leave") end)
            task.delay(0.3, function() pcall(function() G.Action:FireServer("Spawn") end) end)
        end
        if now - bs.endedAt > 3 then
            bs.run = nil; bs.endedAt = nil; bs.hazards = {}
            S.bossEnterAt = now + 12   -- the next entry waits its own 12 s from here
        end
        S.status = name .. ": fight over"
        return
    end
    if bs.run then bs.endedAt = nil end
    -- fight events coming in but no Run table (script loaded mid-fight: the Run is only resent on phase changes):
    -- rebuild it - the Reaper arena centre is the middle of its floor
    if not bs.run and name == "Reaper King" and bs.liveAt and now - bs.liveAt < 3 then
        local arena
        for _, f in ipairs(workspace:GetChildren()) do
            if f.Name:find("^PPReaperArena") then arena = f; break end
        end
        local mnx, mxx, mnz, mxz, top = math.huge, -math.huge, math.huge, -math.huge, -math.huge
        for _, f in ipairs(arena and arena:GetChildren() or {}) do
            if f.Name == "Floor" and f:IsA("BasePart") then
                mnx = math.min(mnx, f.Position.X - f.Size.X / 2); mxx = math.max(mxx, f.Position.X + f.Size.X / 2)
                mnz = math.min(mnz, f.Position.Z - f.Size.Z / 2); mxz = math.max(mxz, f.Position.Z + f.Size.Z / 2)
                top = math.max(top, f.Position.Y + f.Size.Y / 2)
            end
        end
        if top > -math.huge then
            bs.C = bs.C or Vector3.new((mnx + mxx) / 2, top, (mnz + mxz) / 2)
            bs.run = { state = "fight", rebuilt = true }
            state = "fight"
            RX.say(name .. ": fight already in progress - picked it up")
        end
    end
    if not bs.run then
        S.dPin = nil
        if S.bossFinish == name then
            S.bossFinish = nil
            S.bossEnterAt = math.max(S.bossEnterAt or 0, now + 12)
            S.status = name .. ": fight finished"
            return
        end
        if b.gate and G.PP:GetAttribute(b.gate) ~= true then S.status = name .. ": closed right now"; return end
        if name == "Void Dragon" then
            -- measured: while the Reaper King event is on, BossFight "Solo" starts the Reaper instead of the dragon
            if G.PP:GetAttribute("ReaperKingOpen") == true then
                S.status = name .. ": the boss portal runs the Reaper King event right now - waiting for it to close"
                return
            end
            local left = math.floor((tonumber(P:GetAttribute("EndFightAt")) or 0) + 1800 - workspace:GetServerTimeNow())
            if left > 0 then S.status = string.format("%s: cooldown %d:%02d", name, left // 60, left % 60); return end
        end
        if now < (S.bossEnterAt or 0) then S.status = name .. ": waiting"; return end
        S.bossEnterAt = now + 12
        local args = table.clone(b.solo)
        if name == "Reaper King" then args[2] = math.clamp(S.reaperDiff or 1, 1, 3) end
        pcall(function() R:FireServer(table.unpack(args)) end)
        S.status = name .. ": starting a solo fight"
        return
    end
    if state == "countdown" or state == "lobby" then S.status = name .. ": countdown"; return end
    -- Reaper turn duel
    local bt = bs.battle
    if bt and (bt.who == P or bt.who == P.Name) and (bt.turn == nil or bt.turn == "Turn") and now - bt.at < 14 and now >= (bs.moveSent or 0) then
        bs.moveSent = now + 2
        local pick = "execute"
        if bt.charge then pick = "guard" elseif (bt.me or 100) < 45 then pick = "drain" end
        pcall(function() R:FireServer("Move", pick) end)
        bs.battle = nil
    end
    if bs.under and bs.C and name == "Reaper King" then
        local M = b.M
        local under = typeof(M.UNDER) == "Vector3" and M.UNDER or Vector3.new(0, -330, 0)
        local altar = typeof(M.ALTAR) == "Vector3" and M.ALTAR or Vector3.new(0, 0, 73)
        local body = bs.C + under + altar * RX.B + Vector3.new(0, 1.6 + RX.ROOT_UP, 5)
        if (root.Position - body).Magnitude > 2 and now >= (bs.moveAt or 0) then
            S.dPin = body
            RX.tp(body)
            bs.moveAt = now + 0.5
        end
        root.AssemblyLinearVelocity = Vector3.zero
        S.status = name .. ": underworld - standing on the body"
        return
    end
    RX.bossMove(name, bs, root, now)
    if S.dPin and (root.Position - S.dPin).Magnitude > 1.5 and now >= (bs.moveAt or 0) - 0.2 then
        root.CFrame = CFrame.new(S.dPin)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    local target = RX.bossTarget(name, bs, now)
    if target then RX.bossShoot(bs, target, root, now) end
    local r = bs.run or {}
    local hpTxt = tonumber(r.hp) and tonumber(r.maxHp) and string.format("  ·  boss %d/%d", r.hp, r.maxHp) or ""
    local livesTxt = tonumber(r.lives) and ("  ·  lives " .. r.lives) or ""
    S.status = string.format("%s: %s%s%s%s  ·  %d shots  ·  %d dodges  ·  %d hits taken", name, tostring(state),
        bs.noBow and " · NO BOW in the bag" or (target and " · shooting" or ""), hpTxt, livesTxt, S.bossShots or 0, S.bossDodges or 0,
        S.bossOuch or 0)
end

function RX.worldTick()
    local mode = S.worldMode or "Off"
    local now = os.clock()
    if now >= (S.worldLabelAt or 0) then
        S.worldLabelAt = now + 1
        pcall(RX.refreshWorldLabels)
    end
    pcall(RX.autoBuyTick)
    -- a boss fight that cannot be left (Leave/Spawn are ignored mid-fight and every death respawns in the arena):
    -- finish it first, then the chosen mode takes over
    if S.bossFinish then
        local root0 = RX.root()
        local fresh = S.bs and S.bs.liveAt and now - S.bs.liveAt < 20
        local live0 = S.bs and ((S.bs.run and fresh) or (S.bs.liveAt and now - S.bs.liveAt < 3))
        if not RX.BOSSES[S.bossFinish] or not live0 then
            S.bossFinish = nil
        elseif root0 then
            S.worldBusy = true
            if now >= (S.nextWorld or 0) then
                S.nextWorld = now + 0.1
                RX.bossStep(S.bossFinish, root0, now)
                S.status = "finishing the " .. S.bossFinish .. " fight first - " .. tostring(S.status)
            end
            return
        end
    end
    if mode == "Off" then
        if S.worldBusy then
            S.worldBusy = false
            S.dPin = nil
        end
        return
    end
    -- a chest round still walking between chests: the world starts when it is done (two routines would teleport)
    if not S.worldBusy and (S.chestBusy or S.chestHome or S.spawnerBusy or S.adminWaiting or os.clock() < (S.signBusyUntil or 0)) then
        S.status = mode .. (S.adminWaiting and ": paused - walk into the Admin portal first" or ": waiting for the chest round / spawner cycle to finish")
        return
    end
    S.worldBusy = true
    local root = RX.root()
    if not root then S.status = mode .. ": waiting for character"; return end
    -- fall guard for every world: back to the last safe spot when dropping far below it
    if S.dPin and root.Position.Y < S.dPin.Y - 8 then root.CFrame = CFrame.new(S.dPin); root.AssemblyLinearVelocity = Vector3.zero end
    if RX.BOSSES[mode] then
        if now < (S.nextWorld or 0) then return end
        S.nextWorld = now + 0.1
        RX.bossStep(mode, root, now)
        return
    end
    if mode == "Dungeon" then
        if now < (S.nextWorld or 0) then RX.dungeonHold(root); return end
        S.nextWorld = now + 0.1
        RX.dungeonStep(root, now)
        return
    end
    if now < (S.nextWorld or 0) then return end
    S.nextWorld = now + RX.gap()
    RX.mineWorldStep(mode, root, now)
end

function RX.setWorldMode(mode)
    local old = S.worldMode
    S.worldMode = mode
    S.dPin = nil
    if old ~= mode then
        local R = G.PP:FindFirstChild("Dungeon")
        if old == "Dungeon" and R then pcall(function() R:FireServer("Leave") end) end
        local ob = RX.BOSSES[old]
        local orr = ob and G.PP:FindFirstChild(ob.remote)
        local st0 = ob and S.bs and S.bs.run and tostring(S.bs.run.state or S.bs.run.phase) or nil
        if st0 == "fight" or st0 == "running" or st0 == "battle" then
            -- mid-fight: leaving does not work, so the fight is finished first (see worldTick)
            S.bossFinish = old
            RX.say(old .. ": fight in progress - finishing it before switching to " .. tostring(mode))
            RX.savePrefs()
            return
        end
        if orr then pcall(function() orr:FireServer("Leave") end) end
        RX.noclipPin(false)
        -- measured: Leave does not take you out of a boss arena mid-fight; Spawn does, right away
        if ob or old == "Dungeon" then
            -- keep S.bs itself (the boss listener writes into it): only clear the run state
            local arenaC = S.bs and S.bs.C
            if S.bs then S.bs.run = nil; S.bs.endedAt = nil; S.bs.hazards = {}; S.bs.under = nil; S.bs.battle = nil end
            S.dRun = nil
            task.delay(0.3, function() pcall(function() G.Action:FireServer("Spawn") end) end)
            -- measured: a fight still in its intro ignored that Spawn and the player stayed in the arena (and died
            -- there): check again and repeat Leave + Spawn while still near the arena (3 tries)
            if arenaC and orr then
                task.spawn(function()
                    for _ = 1, 3 do
                        task.wait(2.5)
                        if S.worldMode ~= mode or S.bossFinish or (S.bs and S.bs.run) then return end
                        local root = RX.root()
                        if not root or (root.Position - arenaC).Magnitude > 250 then return end
                        pcall(function() orr:FireServer("Leave") end)
                        task.wait(0.8)
                        pcall(function() G.Action:FireServer("Spawn") end)
                    end
                end)
            end
        end
        if mode == "Off" then
            S.worldBusy = false
            if not (ob or old == "Dungeon") then pcall(function() G.Action:FireServer("Spawn") end) end
        end
    end
    RX.savePrefs()
end

-- one menu tab per world: what it farms, which shop it buys from, and the icon
RX.WORLD_TABS = {
    { mode = "Essence Mine", icon = "gem", shop = "essence", open = "EssenceOpen",
        about = "Walks into the Essence portal at spawn and mines the nether quartz. Essence buys keys, boosts and spawners." },
    { mode = "Void Mine", icon = "orbit", shop = "void", open = "VoidOpen",
        about = "Same as the Essence Mine for Void Shards. Only runs while the server has the Void Mine open." },
    { mode = "Dungeon", icon = "swords", shop = "dungeon",
        about = "Solo runs: fights from safe ground at range, side-steps shots, leaves at the wave/health you pick and repeats." },
    { mode = "Void Dragon", icon = "flame", shop = nil,
        about = "Solo End Fight: shoots the healing crystals, then the dragon. 30 min cooldown between fights." },
    { mode = "Reaper King", icon = "skull", shop = "souls", open = "ReaperKingOpen",
        about = "Solo fight: keeps away from him and his spinning scythe, stands in the light, goes back to your body, shoots in the hit windows and plays the turn duel." },
}

function RX.worldStatusText(tab)
    local parts = {}
    if tab.open then parts[#parts + 1] = G.PP:GetAttribute(tab.open) == true and "open" or "closed right now" end
    if tab.mode == "Void Dragon" then
        local left = (tonumber(P:GetAttribute("EndFightAt")) or 0) + 1800 - os.time()
        parts[#parts + 1] = left > 0 and string.format("cooldown %d:%02d", left // 60, left % 60) or "ready"
        parts[#parts + 1] = string.format("wins %s", tostring(P:GetAttribute("EndFightWins") or 0))
    elseif tab.mode == "Reaper King" then
        parts[#parts + 1] = string.format("wins %s", tostring(P:GetAttribute("ReaperWins") or 0))
    end
    if S.worldMode == tab.mode then parts[#parts + 1] = S.status end
    return table.concat(parts, "  ·  ")
end

function RX.refreshWorldLabels()
    if not ui.worldTabs then return end
    for _, tab in ipairs(RX.WORLD_TABS) do
        local rows = ui.worldTabs[tab.mode]
        if rows then
            if rows.status then pcall(function() rows.status:SetValue(RX.worldStatusText(tab)) end) end
            if rows.shop and tab.shop then
                local text
                if tab.shop == "dungeon" then
                    if S.buy_dungeon or S.worldMode == "Dungeon" then RX.dungeonShopState() end
                    text = RX.dungeonProgress()
                else
                    for _, sh in ipairs(RX.SHOPS) do if sh.key == tab.shop then text = RX.shopProgress(sh) end end
                end
                pcall(function() rows.shop:SetValue(text or "—") end)
            end
            if rows.buys then pcall(function() rows.buys:SetValue(tostring(S.worldBuys or 0) .. " this session") end) end
        end
    end
end

--// ===================== WINDOW =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "PRISON PRESTIGE",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.5.0")
pcall(function() Library:SetToggleButtonVisible(true) end) -- the F circle that reopens the minimized window
Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Prison Prestige",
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

local function toggle(box, idx, text, key, tip, onChange)
    return box:AddToggle(idx, {
        Text = text,
        Tooltip = tip,
        Default = S[key],
        Callback = function(v)
            S[key] = v == true
            if onChange then onChange(S[key]) end
            RX.savePrefs()
        end,
    })
end

local function amountInput(box, idx, text, key, placeholder)
    local input
    input = box:AddInput(idx, {
        Text = text,
        Default = RX.fmt(S[key]),
        Placeholder = placeholder,
        Finished = true,
        ClearTextOnFocus = false,
        Callback = function(v)
            local n = RX.parseAmount(v)
            if n then S[key] = math.max(0, n); RX.savePrefs() end
            local t = RX.fmt(S[key])
            if tostring(v) ~= t then pcall(function() input:SetValue(t) end) end
        end,
    })
    return input
end

--// Farm
RX.tabFarm = Window:AddTab("Farm", "pickaxe")
RX.tryBox("Mining", function()
    RX.boxMine = UI:ControlBox(RX.tabFarm, "Left", "Mining", "pickaxe")
    ui.autoMine = toggle(RX.boxMine, "AutoMine", "Auto Mine", "autoMine", "Mines the closest block with the pickaxe in hand.")
    RX.boxMine:AddSlider("BlocksPerSec", {
        Text = "Shots / Second",
        Default = math.min(S.blocksPerSec, 10), Min = 2, Max = 10, Rounding = 0,
        Tooltip = "The server counts up to ~10 shots/s; with Wide/Deep one shot breaks several blocks.",
        Callback = function(v) S.blocksPerSec = v; RX.savePrefs() end,
    })
    ui.follow = toggle(RX.boxMine, "FollowBlocks", "Move To Blocks", "followBlocks", "Hops to the next blocks when none are in reach.")
    ui.floorHop = toggle(RX.boxMine, "FloorHop", "New Spot On Mine Floor", "floorHop", "When it digs down to the mine floor, it jumps to a different random spot on top and keeps digging.")
    ui.autoAdmin = toggle(RX.boxMine, "AutoAdmin", "Auto Admin Event", "autoAdmin",
        "During Admin Abuse: walks to the portal at spawn and mines in the Admin Mine at a normal pace (no teleports). Pauses the other automations meanwhile.")
    ui.mineWhere = RX.boxMine:AddDropdown("MineWhere", {
        Text = "Mine",
        Values = { "My Mine", "PvP Mine", "Visitor Mine" },
        Default = S.mineWhere,
        Tooltip = "PvP Mine pays more but is dangerous. Visitor Mine mines in other players' open mines (richer ores; owner gets a 10% tax).",
        Callback = function(v)
            local new = tostring(v)
            if new ~= S.mineWhere then
                S.mineWhere = new
                if new ~= "Visitor Mine" then
                    S.visitSelling = false; S.visitSellAt = 0; S.visitSellTries = 0
                    S.visitHost = nil; S.visitTries = 0
                end
                RX.savePrefs()
            end
        end,
    })
    ui.mineLetter = RX.boxMine:AddDropdown("MineLetter", {
        Text = "Mine Letter",
        Values = RX.mineLetterOptions(),
        Default = RX.mineLetterName(P:GetAttribute("MineLetter") or 1),
        Tooltip = "Changes your mine (MineSelect). Server cooldown: 60 s.",
        Callback = function(v) RX.selectMineLetter(tostring(v)) end,
    })
    ui.autoMineLetter = toggle(RX.boxMine, "AutoMineLetter", "Auto Best Mine", "autoMineLetter",
        "Always picks the best unlocked Mine Letter: A..Z by rank and P1+ by Prestige/Master/Ascension. Respects the 60 s MineSelect cooldown.")
    RX.boxMine:AddSlider("FleeHp", {
        Text = "PvP: Escape At", Suffix = "% hp",
        Default = S.fleeHp, Min = 0, Max = 90, Rounding = 0,
        Tooltip = "In the PvP mine, goes to spawn below this health and waits 20 s.",
        Callback = function(v) S.fleeHp = v; RX.savePrefs() end,
    })
end)

RX.tryBox("Sell & Rank", function()
    RX.boxSell = UI:ControlBox(RX.tabFarm, "Left", "Sell & Rank", "coins")
    ui.autoSell = toggle(RX.boxSell, "AutoSell", "Auto Sell", "autoSell", "My Mine: sells inside your mine. PvP Mine: clicks every sell sign.")
    RX.boxSell:AddSlider("SellAt", {
        Text = "Sell At", Suffix = " slots",
        Default = S.sellAt, Min = 1, Max = 36, Rounding = 0,
        Callback = function(v) S.sellAt = v; RX.savePrefs() end,
    })
    ui.autoRank = toggle(RX.boxSell, "AutoRank", "Auto Rank Up", "autoRank")
    ui.autoPrestige = toggle(RX.boxSell, "AutoPrestige", "Auto Prestige", "autoPrestige",
        "At Rank Z with the blocks and coins needed. Resets your rank and coins.")
    ui.autoMaster = toggle(RX.boxSell, "AutoMaster", "Auto Master Prestige", "autoMaster",
        "With Auto Prestige on: at Prestige 100 and rank Z does the Master Prestige (back to Prestige 0 and $0; bank, spawners and tokens stay; permanent sell bonus, new mine, Master spawners). Coins go to the bank first.")
    ui.useBank = toggle(RX.boxSell, "UseBank", "Use Bank", "useBank",
        "Before a prestige the coins above its price go to /bank (bank money survives a prestige). Only deposits: it never takes money out of the bank.")
    ui.keepCoins = amountInput(RX.boxSell, "KeepCoins", "Keep Coins", "keepCoins", "ex: 1M")
    UI.ButtonRow(RX.boxSell, {
        { Text = "Sell Now", Func = function() RX.sellNow("manual") end },
        { Text = "Rank Up Max", Func = function() pcall(function() G.Action:FireServer("Rankup", "max") end) end },
    })
    RX.boxSell:AddButton({ Text = "Sell At PvP Signs", Func = function() S.nextSign = 0; RX.signSell("manual") end })
end)

RX.tryBox("Traveling Merchant", function()
    RX.boxMerchant = UI:ControlBox(RX.tabFarm, "Left", "Traveling Merchant", "shopping-cart")
    ui.autoMerchant = toggle(RX.boxMerchant, "AutoMerchant", "Auto Buy Merchant", "autoMerchant",
        "When the Traveling Merchant is at spawn, buys every boost (up to 3 of each, above Keep Coins/Keep Tokens). Boosts activate on purchase.")
    ui.autoSpawnerBuy = toggle(RX.boxMerchant, "AutoSpawnerBuy", "Auto Buy Bedrock Spawners", "autoSpawnerBuy",
        "When you have tokens for 64 Bedrock Golem spawners and the bank covers buying + levelling them: pauses everything, takes the exact money from the bank, buys 64, places them (shift), levels the block to 6, picks it up and merges it into your level 6 Bedrock block, then puts the change back in the bank and resumes.")
    RX.boxMerchant:AddSlider("SpawnerPack", {
        Text = "Spawners Per Cycle", Default = S.spawnerPack, Min = 1, Max = 64, Rounding = 0,
        Tooltip = "How many Bedrock Golem spawners each cycle buys. It starts only when you have the tokens for this many and the bank covers buying + levelling them.",
        Callback = function(v) S.spawnerPack = v; S.nextSpawnerCheck = 0; RX.savePrefs() end,
    })
    ui.autoKeys = toggle(RX.boxMerchant, "AutoKeys", "Auto Open Keys", "autoKeys",
        "Christmas, Mythical and Ancient keys: once you have Min Keys of a kind, opens them all from anywhere (100 per click). Your auto-delete filter in the key menu still applies. Christmas keys can give Server 2x Tokens.")
    RX.boxMerchant:AddSlider("KeyMin", {
        Text = "Min Keys", Default = S.keyMin, Min = 1, Max = 500, Rounding = 0,
        Callback = function(v) S.keyMin = v; RX.savePrefs() end,
    })
    ui.autoMinions = toggle(RX.boxMerchant, "AutoMinions", "Auto Max Minions", "autoMinions",
        "Every minute: buys every minion upgrade your pocket money pays for (cheapest first), like the game's Max All Minions button. Never takes money from the bank.")
    ui.autoBlackMarket = toggle(RX.boxMerchant, "AutoBlackMarket", "Auto Buy Black Market", "autoBlackMarket",
        "Buys every item in the Black Market stock (Enchanted Golden Apple, crystals, keys, spawners, tags...) each 6 h rotation, from anywhere. Runs before everything else.")
    RX.boxMerchant:AddButton({ Text = "Buy Merchant Now", Func = function()
        local v = RX.merchantView()
        if not v or not v.active then RX.say("traveling merchant is not here"); return end
        if not S.autoMerchant then RX.say("enable Auto Buy Merchant first"); return end
        S.merchantBlock = {}; S.nextMerchant = 0
    end })
end)

RX.tryBox("Session", function()
    RX.boxFarmStatus = UI:StatusBox(RX.tabFarm, "Right", "Session", "activity")
    ui.tiles = UI.Tiles(RX.boxFarmStatus, { Columns = 3, Items = {
        { Key = "coins", Label = "Coins", Value = "0" },
        { Key = "blocks", Label = "Blocks", Value = "0" },
        { Key = "rate", Label = "Coins / min", Value = "0" },
    } })
    ui.rank = UI.ProgressCard(RX.boxFarmStatus, { Title = "Rank", Right = "—", Progress = 0 })
    ui.state = UI.Row(RX.boxFarmStatus, { Label = "Status", Value = "idle" })
    ui.bag = UI.Row(RX.boxFarmStatus, { Label = "Bag", Value = "—" })
    ui.mineRow = UI.Row(RX.boxFarmStatus, { Label = "Mine", Value = "—" })
    ui.merchantRow = UI.Row(RX.boxFarmStatus, { Label = "Merchant", Value = "—" })
    ui.prestige = UI.Row(RX.boxFarmStatus, { Label = "Prestige", Value = "—" })
    ui.last = UI.Row(RX.boxFarmStatus, { Label = "Last", Value = "—", Last = true })
end)

--// Mobs
RX.tabMobs = Window:AddTab("Mobs", "swords")
RX.tryBox("Spawners", function()
    RX.boxMobs = UI:ControlBox(RX.tabMobs, "Left", "Spawners", "swords")
    ui.autoKill = toggle(RX.boxMobs, "AutoKill", "Auto Kill Mobs", "autoKill", "Hits every mob in reach. Mining pauses while there are mobs.")
    ui.onlyMine = toggle(RX.boxMobs, "OnlyMine", "Only My Spawners", "onlyMine")
    ui.autoSword = toggle(RX.boxMobs, "AutoSword", "Auto Sword", "autoSword", "Holds a sword; claims the free PvP kit when none is left.")
    ui.autoCollect = toggle(RX.boxMobs, "AutoCollect", "Auto Collect Drops", "autoCollect", "Walks over your drops on the ground, then goes back.")
    ui.autoRepair = toggle(RX.boxMobs, "AutoRepair", "Auto Repair Sword", "autoRepair", "Anvil repair below 50%: Diamond (crafts Diamond blocks), else a spare sword from the PvP kit.")
end)
RX.tryBox("Drops & Kits", function()
    RX.boxDrops = UI:ControlBox(RX.tabMobs, "Left", "Drops & Kits", "coins")
    ui.autoDrops = toggle(RX.boxDrops, "AutoDrops", "Auto Sell Drops", "autoDrops", "Sells mob drops (wool, rabbit foot, leather...) at the shop.")
    ui.autoKits = toggle(RX.boxDrops, "AutoKits", "Auto Money Kit", "autoKits", "Claims the daily Money kit.")
    UI.ButtonRow(RX.boxDrops, {
        { Text = "Sell Drops", Func = function() RX.sellDrops("manual") end },
        { Text = "PvP Kit", Func = function() task.spawn(RX.claimKit, "PvP") end },
    })
end)
RX.tryBox("Hopper Farm", function()
    RX.boxChests = UI:ControlBox(RX.tabMobs, "Left", "Hopper Farm", "package")
    ui.autoChests = toggle(RX.boxChests, "AutoChests", "Auto Collect Chests", "autoChests",
        "Empties every hopper-fed chest of your farm and sells the mob drops. From far away it hops to the chests and back.")
    ui.useSellWand = toggle(RX.boxChests, "UseSellWand", "Use Sell Wand", "useSellWand",
        "If you have a Sell Wand: one right click per chest sells it all (moved to the last hotbar slot if needed). Without one, the normal method is used.")
    RX.boxChests:AddSlider("ChestTarget", {
        Text = "Collect At", Suffix = " items",
        Default = S.chestTarget, Min = 500, Max = 20000, Rounding = 0,
        Tooltip = "Collects once about this many drops have piled up, timed from the measured fill rate.",
        Callback = function(v) S.chestTarget = v; RX.savePrefs() end,
    })
    RX.boxChests:AddSlider("ChestEvery", {
        Text = "Min Wait", Suffix = " s",
        Default = S.chestEvery, Min = 10, Max = 120, Rounding = 0,
        Tooltip = "Never teleports to the chests more often than this.",
        Callback = function(v) S.chestEvery = v; RX.savePrefs() end,
    })
    RX.boxChests:AddButton({ Text = "Collect Chests Now", Func = function()
        if S.spawnerBusy or S.worldBusy or S.adminOn or S.adminWaiting or S.collecting or os.clock() < (S.signBusyUntil or 0) then
            RX.say("chests: busy (spawner cycle / world / admin / collecting / selling) - try again later"); return
        end
        RX.emptyChests("manual")
    end })
end)
RX.tryBox("Mobs status", function()
    RX.boxMobStatus = UI:StatusBox(RX.tabMobs, "Right", "Mobs", "activity")
    ui.mobTiles = UI.Tiles(RX.boxMobStatus, { Columns = 3, Items = {
        { Key = "kills", Label = "Kills", Value = "0" },
        { Key = "drops", Label = "Drops Sold", Value = "0" },
        { Key = "bag", Label = "Drops Value", Value = "0" },
    } })
    ui.mobList = UI.ValueList(RX.boxMobStatus, { Empty = "no mobs nearby" })
    ui.sword = UI.Row(RX.boxMobStatus, { Label = "Sword", Value = "—" })
    ui.chests = UI.Row(RX.boxMobStatus, { Label = "Farm Chests", Value = "—" })
    ui.xp = UI.Row(RX.boxMobStatus, { Label = "XP Level", Value = "—", Last = true })
end)

--// Upgrades
RX.tabUp = Window:AddTab("Upgrades", "arrow-up-circle")
RX.tryBox("Pickaxe", function()
    RX.boxPick = UI:ControlBox(RX.tabUp, "Left", "Pickaxe", "pickaxe")
    ui.autoPick = toggle(RX.boxPick, "AutoPick", "Auto Upgrade Pickaxe", "autoPick", "Buys every pickaxe stat and ability as soon as its level/prestige requirement is met; new abilities are detected automatically.")
    ui.autoPickPrestige = toggle(RX.boxPick, "AutoPickPrestige", "Auto Pickaxe Prestige All", "autoPickPrestige", "Uses the pickaxe's Prestige All (right click on the pickaxe) as soon as your pickaxe level allows it; level and upgrades stay.")
    RX.boxPick:AddButton({ Text = "Upgrade All Now", Func = function() pcall(function() G.Action:FireServer("PickUpgradeAll") end) end })
end)

RX.tryBox("Private Mine", function()
    RX.boxMineUp = UI:ControlBox(RX.tabUp, "Left", "Private Mine", "layers")
    ui.autoMineUp = toggle(RX.boxMineUp, "AutoMineUp", "Auto Upgrade Mine", "autoMineUp", "Free upgrades unlock every 5 Pickaxe Levels; Wide and Deep cost coins above Keep Coins.")
end)

RX.tryBox("Upgrades status", function()
    RX.boxUpStatus = UI:StatusBox(RX.tabUp, "Right", "Upgrades", "activity")
    ui.pickRow = UI.Row(RX.boxUpStatus, { Label = "Pickaxe", Value = "—" })
    ui.pickTokens = UI.Row(RX.boxUpStatus, { Label = "Pick Tokens", Value = "—" })
    ui.mineUp = UI.ValueList(RX.boxUpStatus, { Empty = "—" })
    ui.upLast = UI.Row(RX.boxUpStatus, { Label = "Bought", Value = "—", Last = true })
end)

--// Rewards
RX.tabRew = Window:AddTab("Rewards", "gift")
RX.tryBox("Rewards", function()
    RX.boxRew = UI:ControlBox(RX.tabRew, "Left", "Rewards", "gift")
    ui.autoClaim = toggle(RX.boxRew, "AutoClaim", "Auto Claim", "autoClaim", "Daily, playtime, wheel, group and friend rewards.")
    RX.boxRew:AddButton({ Text = "Claim Now", Func = function() task.spawn(RX.claimAll) end })
end)
RX.tryBox("Pets", function()
    RX.boxPets = UI:ControlBox(RX.tabRew, "Left", "Pets", "paw-print")
    ui.autoPets = toggle(RX.boxPets, "AutoPets", "Auto Open Eggs", "autoPets")
    ui.keepTokens = amountInput(RX.boxPets, "KeepTokens", "Keep Tokens", "keepTokens", "ex: 5K")
    ui.autoWear = toggle(RX.boxPets, "AutoWear", "Wear Best Pet", "autoWear")
    RX.boxPets:AddDropdown("WearBy", {
        Text = "Best By",
        Values = { "Money", "XP", "Speed" },
        Default = S.wearBy,
        Callback = function(v) S.wearBy = tostring(v); S.nextWear = 0; RX.savePrefs() end,
    })
end)
RX.tryBox("Rewards status", function()
    RX.boxRewStatus = UI:StatusBox(RX.tabRew, "Right", "Rewards", "activity")
    ui.tokens = UI.Row(RX.boxRewStatus, { Label = "Tokens", Value = "—" })
    ui.eggs = UI.Row(RX.boxRewStatus, { Label = "Pets", Value = "0" })
    ui.wheel = UI.Row(RX.boxRewStatus, { Label = "Wheel", Value = "—", Last = true })
end)

--// Teleport
RX.tabTp = Window:AddTab("Teleport", "map-pin")
RX.tryBox("Teleport", function()
    RX.boxTp = UI:ControlBox(RX.tabTp, "Left", "Teleport", "map-pin")
    UI.ButtonRow(RX.boxTp, {
        { Text = "My Mine", Func = function() pcall(function() G.Action:FireServer("MineHome") end) end },
        { Text = "Spawn", Func = function() pcall(function() G.Action:FireServer("Spawn") end) end },
    })
    UI.ButtonRow(RX.boxTp, {
        { Text = "PvP Mine", Func = function() RX.tp(RX.PVP_MINE) end },
        { Text = "PvP Signs", Func = function() RX.tp(RX.PVP_SIGNS) end },
    })
    UI.ButtonRow(RX.boxTp, {
        { Text = "Reset Mine", Func = function()
            local cd = RX.mineResetLeft()
            if cd and cd > 0 then RX.say(string.format("reset on cooldown (%dm%02ds)", cd // 60, cd % 60)); return end
            pcall(function() G.Action:FireServer("MineReset") end)
            S.nextMineInfo = 0
        end },
    })
end)

-- Public mines: open mines from other players, highest Rank first; pick and press Visit.
RX.tryBox("Public Mines", function()
    RX.boxPub = UI:ControlBox(RX.tabTp, "Left", "Public Mines", "map-pin")
    ui.publicMines = RX.boxPub:AddDropdown("PublicMines", {
        Text = "Public Mine",
        Values = { "no public mines" },
        Default = "no public mines",
        Tooltip = "Open mines sorted by Rank (highest first). Select one and press Visit.",
        Callback = function(v) S.publicMineChoice = tostring(v) end,
    })
    UI.ButtonRow(RX.boxPub, {
        { Text = "Refresh", Func = function()
            local list = RX.refreshPublicMines()
            RX.say("public mines: " .. tostring(#list) .. " open")
        end },
        { Text = "Visit", Func = function() RX.visitPublicMine() end },
    })
end)
RX.tryBox("Public Mines status", function()
    RX.boxPubStatus = UI:StatusBox(RX.tabTp, "Right", "Public Mines", "activity")
    ui.pubCount = UI.Row(RX.boxPubStatus, { Label = "Open", Value = "—" })
    ui.pubSelected = UI.Row(RX.boxPubStatus, { Label = "Selected", Value = "—" })
    ui.pubList = UI.ValueList(RX.boxPubStatus, { Empty = "no public mines" })
end)
RX.tryBox("Public mines refresh", RX.refreshPublicMines)

--// Config
--// Worlds: one tab each
ui.worldTabs, ui.worldToggles = {}, {}
RX.SHOP_TITLES = { essence = "Essence Shop", void = "Void Shop", souls = "Souls Shop", dungeon = "Dungeon Shop" }
function RX.addShopBuy(box, key)
    local title = RX.SHOP_TITLES[key]
    ui["buy_" .. key] = toggle(box, "Buy_" .. key, "Auto Buy (from anywhere)", "buy_" .. key,
        "Buys the items picked below whenever you can afford them. Hourly/daily limits are respected.")
    local names, byName, current = {}, {}, {}
    for _, it in ipairs(RX.shopItems(key)) do
        local label = tostring(it.name)
        if byName[label] then label = label .. " (" .. it.key .. ")" end
        names[#names + 1] = label
        byName[label] = it.key
    end
    local sel = RX.buySelected(key)
    for label, k in pairs(byName) do if sel[k] then current[label] = true end end
    if #names == 0 then return end
    local okD, drop = pcall(function()
        return box:AddDropdown("BuyItems_" .. key, {
            Text = title .. " items",
            Values = names,
            Multi = true,
            Searchable = true,
            Callback = function(v)
                local new = {}
                if type(v) == "table" then
                    for label, on in pairs(v) do if on and byName[label] then new[byName[label]] = true end end
                end
                S.buySel = type(S.buySel) == "table" and S.buySel or {}
                S.buySel[key] = new
                RX.savePrefs()
            end,
        })
    end)
    if okD and drop then pcall(function() drop:SetValue(current) end) end
end

for _, wt in ipairs(RX.WORLD_TABS) do
    local mode = wt.mode
    RX.tryBox("World " .. mode, function()
        local tab = Window:AddTab(mode, wt.icon)
        local box = UI:ControlBox(tab, "Left", mode, wt.icon)
        box:AddLabel(wt.about, true)
        ui.worldToggles[mode] = box:AddToggle("World_" .. mode:gsub(" ", ""), {
            Text = "Farm " .. mode,
            Default = S.worldMode == mode,
            Tooltip = "Only one world runs at a time; the normal mine/mob farms pause while it runs.",
            Callback = function(v)
                if v then
                    RX.setWorldMode(mode)
                    for other, tg in pairs(ui.worldToggles) do
                        if other ~= mode then pcall(function() tg:SetValue(false) end) end
                    end
                elseif S.worldMode == mode then
                    RX.setWorldMode("Off")
                end
            end,
        })
        if mode == "Dungeon" then
            ui.dPillar = toggle(box, "DPillar", "Fight from the pillars", "dPillar",
                "Parks at the pillars: mobs cannot reach you there, you still hit them. Moves to the pillar nearest the mobs.")
            ui.dPillarInside = toggle(box, "DPillarInside", "Inside the pillar (drop to the floor)", "dPillarInside",
                "Stands inside the pillar column itself instead of on its step.", function() RX._pillars = nil end)
            ui.dSpotMode = box:AddDropdown("DSpotMode", {
                Text = "Where to fight",
                Values = { "Pillars (rotate)", "Saved spot" },
                Default = S.dSpotMode,
                Callback = function(v) S.dSpotMode = tostring(v); RX.savePrefs() end,
            })
            pcall(function()
                box:AddButton({ Text = "Save My Position Here", Tooltip = "Stand where the mobs cannot hurt you, press it, and the dungeon farm parks there every run.",
                    Func = function() RX.dungeonSaveHere() end })
            end)
            box:AddSlider("DLeaveWave", {
                Text = "Leave at wave (0 = never)",
                Default = S.dLeaveWave, Min = 0, Max = 100, Rounding = 0,
                Callback = function(v) S.dLeaveWave = math.floor(tonumber(v) or 0); RX.savePrefs() end,
            })
            box:AddSlider("DLeaveHp", {
                Text = "Leave below % health (0 = never)",
                Default = S.dLeaveHp, Min = 0, Max = 90, Rounding = 0,
                Callback = function(v) S.dLeaveHp = math.floor(tonumber(v) or 0); RX.savePrefs() end,
            })
        elseif mode == "Void Mine" then
            -- preset: farm the Void Mine and spend the shards on every Void Shop item (limits respected)
            pcall(function()
                box:AddButton({
                    Text = "Farm Void preset",
                    Tooltip = "Turns on Farm Void Mine and Auto Buy with every Void Shop item picked.",
                    Func = function()
                        local all = {}
                        for _, it in ipairs(RX.shopItems("void")) do all[it.key] = true end
                        S.buySel = type(S.buySel) == "table" and S.buySel or {}
                        S.buySel.void = all
                        S.buy_void = true
                        pcall(function() ui.buy_void:SetValue(true) end)
                        pcall(function() ui.worldToggles["Void Mine"]:SetValue(true) end)
                        RX.setWorldMode("Void Mine")
                        RX.savePrefs()
                        RX.say("Farm Void preset on (re-open the menu to see the items picked)")
                    end,
                })
            end)
        elseif mode == "Reaper King" then
            box:AddDropdown("ReaperDiff", {
                Text = "Difficulty",
                Values = { "Normal", "Nightmare", "Death" },
                Default = ({ "Normal", "Nightmare", "Death" })[math.clamp(S.reaperDiff, 1, 3)],
                Callback = function(v) S.reaperDiff = table.find({ "Normal", "Nightmare", "Death" }, tostring(v)) or 1; RX.savePrefs() end,
            })
        end
        if mode == "Void Dragon" or mode == "Reaper King" then
            box:AddSlider("BossArc_" .. mode:gsub(" ", ""), {
                Text = "Bow aim lift",
                Default = math.floor(S.bossArc * 100), Min = 0, Max = 40, Rounding = 0,
                Callback = function(v) S.bossArc = (tonumber(v) or 12) / 100; RX.savePrefs() end,
            })
        end
        local rows = {}
        if wt.shop then
            local shopBox = UI:ControlBox(tab, "Left", RX.SHOP_TITLES[wt.shop], "shopping-cart")
            RX.addShopBuy(shopBox, wt.shop)
        end
        local st = UI:StatusBox(tab, "Right", mode, "activity")
        rows.status = UI.Row(st, { Label = "Status", Value = "—", Last = not wt.shop })
        if wt.shop then
            rows.shop = UI.Row(st, { Label = RX.SHOP_TITLES[wt.shop], Value = "—" })
            rows.buys = UI.Row(st, { Label = "Purchases", Value = "0", Last = true })
        end
        ui.worldTabs[mode] = rows
    end)
end

RX.tabCfg = Window:AddTab("Config", "settings")
RX.tryBox("Menu", function()
    RX.boxMenu = UI:ControlBox(RX.tabCfg, "Left", "Menu", "monitor")
    RX.boxMenu:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", { Default = "RightControl", NoUI = true, Text = "Toggle UI", Mode = "Toggle" })
    ui.antiAfk = toggle(RX.boxMenu, "AntiAfk", "Anti AFK", "antiAfk")
    ui.quiet = toggle(RX.boxMenu, "Quiet", "Quiet Mode", "quiet", "Hides the chat lines and banners the automation causes (sales, claims, ranks).",
        function(v) if v then pcall(RX.quietOn) end end)
    RX.boxMenu:AddButton({ Text = "Unload", Risky = true, Func = function() RX.unload() end })
end)
RX.tryBox("Config managers", function()
    local ThemeManager, SaveManager = Library.ThemeManager, Library.SaveManager
    ThemeManager:SetLibrary(Library)
    SaveManager:SetLibrary(Library)
    SaveManager:IgnoreThemeSettings()
    SaveManager:SetIgnoreIndexes({ "MenuKeybind", "PickOrder", "MineWhere", "MineLetter" })
    ThemeManager:SetFolder("FrutuosoHUB")
    SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
    SaveManager:BuildConfigSection(RX.tabCfg)
    ThemeManager:ApplyToTab(RX.tabCfg)
end)

--// ===================== LABELS =====================
function RX.refreshLabels()
    local coins, blocks = RX.stat("Coins"), RX.stat("Blocks")
    local mins = math.max(1 / 60, (os.clock() - S.startAt) / 60)
    pcall(function()
        ui.tiles:Set("coins", RX.fmt(coins))
        ui.tiles:Set("blocks", RX.fmt(blocks))
        ui.tiles:Set("rate", RX.fmt(math.max(0, coins - S.startCoins) / mins))
    end)
    local idx, cost = RX.attr("RankIndex", 1), RX.attr("RankCost", 0)
    pcall(function()
        ui.rank:Set(string.format("Rank %s -> %s", tostring(P:GetAttribute("Rank") or "?"), tostring(P:GetAttribute("NextRank") or "Z")),
            math.min(coins, cost), math.max(cost, 1), idx >= 26 and "max" or (RX.fmt(coins) .. " / " .. RX.fmt(cost)))
    end)
    ui.state:SetValue(S.status)
    ui.bag:SetValue(RX.oreSlots() .. " / " .. tostring(G.ItemConfig.SLOTS or 36) .. " ore slots  ·  sold " .. S.sold .. "x")
    -- real blocks/s from the leaderstat delta (with Wide/Deep each shot breaks several blocks)
    local blk, tnow = RX.stat("Blocks"), os.clock()
    if S.blkLast >= 0 and tnow > S.blkLastAt then
        local inst = (blk - S.blkLast) / (tnow - S.blkLastAt)
        S.blkRate = S.blkRate * 0.6 + inst * 0.4
    end
    S.blkLast, S.blkLastAt = blk, tnow
    local folder = RX.blocksFolder()
    local visible = folder and #folder:GetChildren() or 0
    local mi = S.mineInfo or {}
    local body
    if mi.total then
        local letter = RX.mineLetterName(mi.letter or RX.attr("MineLetter", 1))
        body = string.format("Mine %s  ·  %s visible  ·  %s / %s left  ·  %.1f blk/s",
            letter, RX.fmt(visible), RX.fmt(mi.remaining or 0), RX.fmt(mi.total), S.blkRate)
        if mi.open ~= nil then body = body .. (mi.open and "  ·  open" or "  ·  closed") end
        if mi.guestsMine == true then body = body .. "  ·  guests mine" end
        local cd = RX.mineResetLeft()
        if cd and cd > 0 then body = body .. string.format("  ·  reset in %dm%02ds", cd // 60, cd % 60) end
    else
        body = string.format("%s visible  ·  %.1f blk/s", RX.fmt(visible), S.blkRate)
    end
    ui.mineRow:SetValue(body)
    ui.merchantRow:SetValue(RX.merchantSummary())
    local need, price, mined = RX.prestigeInfo()
    ui.prestige:SetValue(tostring(RX.attr("Prestige", 0)) .. (need and ("  ·  blocks " .. RX.fmt(mined) .. " / " .. RX.fmt(need)) or "")
        .. (price and ("  ·  " .. RX.fmt(price) .. " coins") or ""))
    ui.last:SetValue(S.last ~= "" and S.last or "—")
    ui.pickRow:SetValue(string.format("Lv %d  ·  Speed %d  ·  Fortune %d  ·  Token %d  ·  Prestige %d",
        RX.attr("PickLevel", 1), RX.attr("PickSpeed", 1), RX.attr("PickFortune", 0),
        RX.attr("PickTokenDetector", 0), RX.attr("PickPrestige", 0)))
    ui.pickTokens:SetValue(RX.fmt(RX.attr("PickTokens", 0)) .. "  ·  bought " .. S.pickBuys)
    local rows = {}
    for _, key in ipairs({ "Blocks", "Tokens", "PickExp", "Cooldown", "Reset", "Wide", "Deep" }) do
        local def = (G.MineOptions.UPGRADES or {})[key] or (G.MineOptions.SIZES or {})[key]
        if type(def) == "table" and def.attr then
            rows[#rows + 1] = { Name = key, Value = RX.attr(def.attr, 0) .. " / " .. tostring(def.max or "?") }
        end
    end
    pcall(function() ui.mineUp:SetItems(rows) end)
    ui.upLast:SetValue("pickaxe " .. S.pickBuys .. "  ·  mine " .. S.mineBuys)
    ui.tokens:SetValue(RX.fmt(RX.attr("Tokens", 0)) .. "  ·  egg " .. RX.fmt(tonumber(G.PetList.PRICE) or 2500))
    ui.eggs:SetValue(#RX.ownedPets() .. " owned  ·  wearing " .. tostring(P:GetAttribute("PetOn") or "none") .. "  ·  opened " .. S.pets)
    local bagValue, rows2 = 0, {}
    for name, count in pairs(RX.dropsInBag()) do bagValue = bagValue + count * RX.dropIndex()[name][4] end
    pcall(function()
        ui.mobTiles:Set("kills", RX.fmt(S.kills))
        ui.mobTiles:Set("drops", RX.fmt(S.dropsSold) .. "  (" .. S.collected .. " picked)")
        ui.mobTiles:Set("bag", RX.fmt(bagValue))
    end)
    for _, m in ipairs(RX.validMobs()) do
        rows2[#rows2 + 1] = { Name = tostring(m:GetAttribute("PPMob")), Value = "stack " .. tostring(m:GetAttribute("Stack") or 1) }
    end
    pcall(function() ui.mobList:SetItems(rows2) end)
    local hot, any = RX.findItem("sword")
    local sw = (G.ClientState.slots or {})[hot or any or 0]
    local maxD = sw and tonumber((G.ItemConfig.DURABILITY or {})[sw.id]) or nil
    ui.sword:SetValue(sw and (tostring(sw.id):gsub("_", " ") .. "  ·  used " .. tostring(sw.d or 0) .. (maxD and (" / " .. maxD) or "")
        .. "  ·  repaired " .. S.repairs .. "x") or "none")
    local nextIn = math.max(0, S.nextChests - os.clock())
    local wandTxt = ""
    if S.useSellWand then
        -- the item carries no wear field client-side, so show sales instead of a fake "uses left"
        local wslot = RX.wandInfo()
        wandTxt = wslot and ("  ·  wand ready, " .. RX.fmt(S.wandSales or 0) .. " sales") or "  ·  no wand"
    end
    ui.chests:SetValue(string.format("%d chests  ·  %s/s  ·  next %s  ·  %s items  ·  %s%s",
        #RX.farmChests(), RX.fmt(S.chestRate), (S.autoChests and S.chestRate > 0) and (string.format("%dm%02ds", nextIn // 60, nextIn % 60)) or "—",
        RX.fmt(S.chestItems), RX.fmt(S.chestCoins), wandTxt))
    ui.xp:SetValue(string.format("%d  ·  %d%%", RX.attr("Level", 0), math.floor(RX.attr("XPProgress", 0) * 100)))
    local wheel = RX.attr("WheelFreeAt", 0) - workspace:GetServerTimeNow()
    ui.wheel:SetValue(wheel > 0 and string.format("%dm %02ds", wheel // 60, wheel % 60) or "ready")
    ui.pubCount:SetValue(tostring(#(S.publicMines or {})) .. " open")
    ui.pubSelected:SetValue(tostring(S.publicMineChoice or "—"))
    local pubRows = {}
    for _, m in ipairs(S.publicMines or {}) do
        pubRows[#pubRows + 1] = {
            Name = m.rank .. "  ·  " .. m.name,
            Value = "Mine " .. m.letter .. (m.guests and "" or " (view)"),
        }
    end
    pcall(function() ui.pubList:SetItems(pubRows) end)
end

RX.actConn = G.Action.OnClientEvent:Connect(function(kind, data)
    if kind == "MineInfo" and type(data) == "table" then RX.setMineInfo(data) end
end)
if G.MerchantRemote then
    G.MerchantRemote.OnClientEvent:Connect(function(kind, key)
        if kind == "Bought" then
            S.merchantBoughtAt = { key = tostring(key), at = os.clock() }
            S.last = "merchant: " .. tostring(key) .. " bought"
        elseif kind == "Say" then
            S.last = "merchant: " .. tostring(key)
        end
    end)
end

-- the proxy is always installed: it hides the automated spam only when Quiet is on,
-- and always swallows the MineInfo replies our poll asks for so the game window does not pop
pcall(RX.quietOn)

--// ===================== LOOPS =====================
-- older copies of this script (re-executions) stop their loops through the owner check below, but their event
-- connections stayed alive (measured: 10 copies, 9 live connections closing the inventory etc). Stop them all and
-- cut every connection whose handler still points at an old copy's state table
pcall(function()
    if typeof(filtergc) ~= "function" or typeof(getconnections) ~= "function" then return end
    local old = filtergc("table", { Keys = { "useSellWand", "chestBusy", "autoMerchant" } }) or {}
    local dead = {}
    for _, t in ipairs(old) do
        if t ~= S then
            dead[t] = true
            t.alive = false; t.chestAbort = true; t.chestWatch = false; t.spawnerBusy = false; t.menuShutUntil = 0
        end
    end
    if next(dead) == nil or typeof(debug.getupvalues) ~= "function" then return end
    local RS = game:GetService("RunService")
    local sigs = { P.Idled, P.CharacterAdded, RS.Heartbeat, RS.Stepped, RS.RenderStepped, P.AttributeChanged }
    for _, a in ipairs({ "RankIndex", "PickLevel", "PickPrestige", "Prestige", "Held", "MineLetter", "CrateSkip" }) do
        sigs[#sigs + 1] = P:GetAttributeChangedSignal(a)
    end
    for _, root in ipairs({ G.PP, G.McRemotes }) do
        for _, r in ipairs(root:GetDescendants()) do
            if r:IsA("RemoteEvent") then sigs[#sigs + 1] = r.OnClientEvent end
        end
    end
    local function refsDead(f, depth)
        if type(f) ~= "function" or depth > 2 then return false end
        local ok, ups = pcall(debug.getupvalues, f)
        if not ok or type(ups) ~= "table" then return false end
        for _, u in pairs(ups) do
            if type(u) == "table" and dead[u] then return true end
            if type(u) == "function" and refsDead(u, depth + 1) then return true end
        end
        return false
    end
    for _, sig in ipairs(sigs) do
        local ok, cs = pcall(getconnections, sig)
        if ok then
            for _, c in ipairs(cs) do
                if c.Function and refsDead(c.Function, 0) then pcall(function() c:Disconnect() end) end
            end
        end
    end
    for _, x in ipairs(workspace:GetChildren()) do
        if x.Name == "FrutuosoFloor" then x:Destroy() end
    end
end)
-- the Dungeon remote listener (shop state, profile, runs) is needed by the Dungeon Shop auto buy even when the
-- Dungeon tab was never switched on (it used to be hooked only inside dungeonStep)
pcall(RX.dungeonHook)
-- only one instance may run: a newer execution takes ownership and any older loop shuts itself down
getgenv().__frutuosoPPOwner = S
function RX.isOwner()
    if rawget(getgenv(), "__frutuosoPPOwner") == S then return true end
    pcall(RX.unload)
    return false
end
task.spawn(function()
    while S.alive and RX.isOwner() do
        for _, f in ipairs(S.spawnerBusy and {} or { RX.adminTick, RX.worldTick, RX.publicTick, RX.mineInfoTick, RX.autoMineLetterTick, RX.chestTick, RX.collectTick, RX.killTick, RX.repairTick, RX.mineTick, RX.sellTick, RX.dropsTick, RX.fullBagTick, RX.kitTick, RX.rankTick, RX.prestigeTick, RX.pickTick, RX.pickPrestigeTick, RX.mineUpTick, RX.claimTick, RX.petTick, RX.wearTick, RX.spawnerTick }) do
            local ok, err = pcall(f)
            if not ok then S.lastErr = tostring(err) end
        end
        task.wait(0.03)
    end
end)
task.spawn(function()
    while S.alive and RX.isOwner() do
        local ok, err = pcall(RX.refreshLabels)
        if not ok then S.labelErr = tostring(err) end
        task.wait(1)
    end
end)
RX.idleFn = function()
    if not S.antiAfk then return end
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
    pcall(function()
        local vu = game:GetService("VirtualUser")
        local cam = workspace.CurrentCamera
        vu:Button2Down(Vector2.new(0, 0), cam and cam.CFrame or CFrame.new())
        task.wait(0.2)
        vu:Button2Up(Vector2.new(0, 0), cam and cam.CFrame or CFrame.new())
    end)
end
RX.idleConn = P.Idled:Connect(RX.idleFn)
-- Roblox's 20-minute idle kick listens on Player.Idled: switch its listener off (executors with
-- getconnections; VirtualUser alone does not register as input on some mobile executors). Re-checked
-- every minute in case the listener is reconnected after a respawn
task.spawn(function()
    while S.alive and RX.isOwner() do
        if S.antiAfk and typeof(getconnections) == "function" then
            pcall(function()
                for _, c in ipairs(getconnections(P.Idled)) do
                    local mine = false
                    pcall(function() mine = c.Function == RX.idleFn end)
                    if not mine and c.Enabled ~= false and c.Disable then pcall(function() c:Disable() end) end
                end
            end)
        end
        task.wait(60)
    end
end)
-- reaching rank Z makes the game open the Prestige menu: shut it while Auto Prestige runs
RX.rankZConn = P:GetAttributeChangedSignal("RankIndex"):Connect(function()
    if S.autoPrestige and (tonumber(P:GetAttribute("RankIndex")) or 0) >= 26 then RX.shutPrisonMenu(6) end
end)
-- merchants first: own loop, never paused by worlds/admin/chest runs (remote buys, no walking)
task.spawn(function()
    while S.alive and RX.isOwner() do
        if not S.spawnerBusy then
            pcall(RX.merchantTick)
            pcall(RX.blackMarketTick)
            pcall(RX.keysTick)
            pcall(RX.minionTick)
        end
        task.wait(0.3)
    end
end)
RX.pickConn = P:GetAttributeChangedSignal("PickLevel"):Connect(function()
    S.nextPick = 0
end)
RX.pickPrestigeConn = P:GetAttributeChangedSignal("PickPrestige"):Connect(function()
    S.nextPick = 0
end)

--// ===================== HEADLESS CONTROL =====================
RX.stateGui = Instance.new("ScreenGui")
RX.stateGui.Name = "FrutuosoPrisonPrestigeState"
RX.stateGui.ResetOnSpawn = false
RX.stateGui.Parent = (gethui and gethui()) or P:WaitForChild("PlayerGui")
RX.control = Instance.new("BindableFunction")
RX.control.Name = "FrutuosoPrisonPrestigeControl"
RX.control.Parent = RX.stateGui

function RX.unload()
    if not S.alive then return end
    S.alive = false
    pcall(RX.savePrefs)
    pcall(function() RX.idleConn:Disconnect() end)
    pcall(function() RX.pickConn:Disconnect() end)
    pcall(function() RX.rankZConn:Disconnect() end)
    pcall(function() RX.actConn:Disconnect() end)
    pcall(function() RX.minionConn:Disconnect() end)
    pcall(function() S.bmConn:Disconnect() end)
    pcall(function() RX.pickPrestigeConn:Disconnect() end)
    pcall(function() RX.floor:Destroy() end)
    pcall(function() RX.dConn:Disconnect() end)
    pcall(function() RX.bConn:Disconnect() end)
    pcall(function() RX.noclipPin(false) end)
    pcall(RX.unmuteHud)
    pcall(RX.quietOff)
    pcall(function() RX.stateGui:Destroy() end)
    pcall(function() Library:Unload() end)
end

RX.control.OnInvoke = function(cmd, arg)
    if cmd == "Status" then
        return {
            placeId = game.PlaceId, status = S.status, last = S.last, lastErr = S.lastErr, labelErr = S.labelErr, boxErr = S.boxErr,
            coins = RX.stat("Coins"), blocks = RX.stat("Blocks"), rankIndex = RX.attr("RankIndex", 1),
            mined = S.mined, sold = S.sold, ranks = S.ranks, pickBuys = S.pickBuys, mineBuys = S.mineBuys,
            pets = S.pets, gap = RX.gap(), kills = S.kills, dropsSold = S.dropsSold, signSells = S.signSells,
            mineWhere = S.mineWhere, chestErr = S.chestErr, chestBusy = S.chestBusy, chestStage = S.chestStage,
            autoMerchant = S.autoMerchant, merchantActive = S.merchantActive, merchantBuys = S.merchantBuys,
            merchantVisit = S.merchantVisit, merchantText = RX.merchantSummary(),
            autoMineLetter = S.autoMineLetter, bestMine = RX.bestMineLetterName(), mineLetter = RX.mineLetterName(P:GetAttribute("MineLetter") or 1),
        }
    elseif cmd == "Configure" and type(arg) == "table" then
        for k, v in pairs(arg) do
            if S[k] ~= nil and type(S[k]) == type(v) then S[k] = v end
        end
        return true
    elseif cmd == "Pause" then
        for _, k in ipairs({ "autoMine", "autoMineLetter", "autoSell", "autoRank", "autoPrestige", "autoPick", "autoPickPrestige", "autoMineUp", "autoMerchant", "autoClaim", "autoPets", "autoWear",
            "autoKill", "autoDrops", "autoKits", "autoRepair", "autoChests", "autoMinions", "autoBlackMarket", "autoKeys", "autoSpawnerBuy" }) do
            S[k] = false
        end
        return true
    elseif cmd == "Unload" then
        RX.unload()
        return true
    end
    return false
end
Library:OnUnload(function() S.alive = false end)

getgenv().__frutuosoPrisonPrestigeDebug = { RX = RX, S = S, ui = ui, G = G }
print("[Frutuoso HUB] Prison Prestige v0.5.0 loaded")
