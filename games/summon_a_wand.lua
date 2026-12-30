-- [[ Frutuoso HUB - Summon A Wand ]]
-- Official Summon A Wand script (PlaceId 126264033512546) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm - Summon - Machines - Fish & Dig - Potions - Enchant - Rewards - Teleport - Config
-- Headless control: ScreenGui FrutuosoSummonAWandState > BindableFunction FrutuosoSummonAWandControl
--   Status - Configure - Fire - Unload

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local P = Players.LocalPlayer

local PLACE_ID = 126264033512546
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/summon_a_wand.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local okState, state = pcall(function() return box and box:FindFirstChild("FrutuosoSummonAWandState") end)
        if okState and state then
            local c = state:FindFirstChild("FrutuosoSummonAWandControl")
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
    keepAutoAttack = true,
    autoFarm = false,
    farmArea = 0,
    farmTarget = nil,
    farmTargetName = "",
    farmSkip = {},
    farmBest = 0,
    farmBestAt = 0,
    farmPath = nil,
    farmPathAt = 0,
    farmBroken = 0,
    farmLooping = false,
    farmMutations = true,
    variantMap = {},
    variantRef = nil,
    variantHooked = false,
    farmMutBroken = 0,
    farmTargetMut = false,
    farmRecheckAt = 0,
    autoSummon = false,
    summonArea = 6,
    sellWandKeys = {},
    autoSellWands = false,
    sellWandVariants = false,
    sellWandSold = 0,
    sellWandEssence = 0,
    lastSellWands = "",
    nextSellWands = 0,
    summonCount = "3",
    summonReserve = 0,
    lastSummonAt = 0,
    fuseWhenFull = true,
    summonFull = false,
    calmSummon = true,
    cinematicHooked = false,
    potionRestockAt = 0,
    rolls = 0,
    lastSummon = "",
    autoMachine = false,
    machineVariant = "Gold",
    machineKey = "",
    machineCount = 6,
    machineStation = "",
    machineTries = 0,
    machineAll = false,
    machineKeep = 0,
    machineSet = { "Gold" },
    machineCursor = 0,
    machineHintAt = 0,
    crafts = 0,
    craftFails = 0,
    lastCraft = "",
    autoFish = false,
    fishReturnZone = 0,
    fishBusy = false,
    fishCasts = 0,
    fishAuras = 0,
    lastFish = "",
    pauseFishUntil = 0,
    stationUntil = 0,
    stationOwner = "",
    farmHomeZone = 0,
    machineBusy = false,
    potionBusy = false,
    potionVisitCycle = 0,
    potionVisitAt = 0,
    autoDig = false,
    antiAfk = true,
    antiAfkCount = 0,
    fishPotBusy = false,
    fishPotCycle = 0,
    fishPotNext = 0,
    fishPotBought = 0,
    fishPotUsed = 0,
    lastFishPot = "",
    digBusy = false,
    digNextAt = 0,
    digs = 0,
    lastDig = "",
    autoBuyPotions = false,
    potionType = "essence",
    potionBuyTypes = {},
    potionBuyRarities = { "Epic", "Legendary", "Mythic", "Prismatic" },
    potionUseTypes = {},
    potionDealSkip = {},
    potionCycle = 0,
    potionsUsed = 0,
    potionReserve = 0,
    autoUsePotions = false,
    potionsBought = 0,
    lastPotion = "",
    autoEnchant = false,
    enchantWand = "slot:1",
    enchantAllowTeam = false,
    enchantPlan = "Slot 1",
    enchantUnlock = false,
    enchantTargets1 = {},
    enchantTargets2 = {},
    enchantProtect = { "Secret" },
    enchantReserve = 0,
    enchantMaxCost = 0,
    enchantMaxRolls = 0,
    enchants = 0,
    enchantSession = 0,
    enchantGoalRolls = 0,
    enchantSpent = 0,
    enchantHits = 0,
    enchantHistory = {},
    enchantView = nil,
    enchantPhase = "",
    enchantBusy = false,
    enchantListAt = 0,
    enchantUiAt = 0,
    lastEnchant = "",
    autoHunt = false,
    huntBase = "SoulOfCreation",
    huntGoal = "Full Team (12)",
    huntMaxCost = 20e6,
    huntLowGems = 5e9,
    huntResumeGems = 40e9,
    huntTeamPreset = "Preset 4",
    autoIndex = false,
    indexBudget = 20000,
    indexSell = true,
    indexChances = {},
    indexHistory = {},
    indexPhase = "",
    indexLast = "",
    indexPulls = 0,
    indexCrafts = 0,
    indexSold = 0,
    indexBusy = false,
    indexCraftAt = 0,
    nextIndex = 0,
    huntKeep = {},
    presets = {},
    presetSel = "Preset 1",
    presetSavedAt = {},
    presetPaintAt = 0,
    farmPreset = "None",
    huntSkip = {},
    huntLockTry = {},
    huntHistory = {},
    huntPhase = "",
    huntLast = "",
    huntRolls = 0,
    huntSession = 0,
    huntSpent = 0,
    huntLocks = 0,
    huntBusy = false,
    huntFarming = false,
    huntFarmOwned = false,
    huntFocus = "",
    nextHunt = 0,
    nextHuntPotion = 0,
    autoClaims = false,
    autoSellDupes = false,
    drOwned = false,
    lastClaims = 0,
    lastClaimsAt = 0,
    lastClaimsMsg = "",
    lastSell = 0,
    lastSellAt = 0,
    lastSellMsg = "",
    lastRedeem = 0,
    redeemedSession = false,
    questClaims = 0,
    autoBubbles = false,
    autoUpgrades = false,
    upgradeReserve = 0,
    upgradesBought = 0,
    lastUpgrade = "",
    nextUpgrade = 0,
    autoAuras = false,
    nextAuras = 0,
    auraEquips = 0,
    lastAura = "",
    bubbleHooked = false,
    bubbles = 0,
    lastBubble = "",
    message = "idle",
    nextSummon = 0,
    nextMachine = 0,
    nextPotion = 0,
    nextUsePotion = 0,
    nextEnchant = 0,
    nextTeleport = 0,
    prefsFile = "FrutuosoSummonAWand/prefs.json",
    connections = {},
}
local PREF_KEYS = { "keepAutoAttack", "calmSummon", "fuseWhenFull", "autoFarm", "farmArea", "farmMutations", "autoSummon", "summonArea", "sellWandKeys", "autoSellWands", "sellWandVariants", "drOwned", "summonCount", "summonReserve", "autoBubbles", "autoAuras", "autoUpgrades", "upgradeReserve", "autoMachine", "machineVariant", "machineKey", "machineCount", "machineSet", "machineKeep", "autoFish", "autoDig", "antiAfk", "autoBuyPotions", "potionBuyTypes", "potionBuyRarities", "potionUseTypes", "potionReserve", "autoUsePotions", "autoEnchant", "enchantWand", "enchantAllowTeam", "enchantPlan", "enchantUnlock", "enchantTargets1", "enchantTargets2", "enchantProtect", "enchantReserve", "enchantMaxCost", "enchantMaxRolls", "autoClaims", "autoSellDupes", "autoHunt", "huntBase", "huntGoal", "huntMaxCost", "huntLowGems", "huntResumeGems", "huntTeamPreset", "autoIndex", "indexBudget", "indexSell", "indexChances", "huntKeep", "presets", "farmPreset", "huntFocus", "presetSel", "presetSavedAt" }
local RX = {}
local ui = {}
local Window
local Rem = {}
local MOD = {}
local CODES = { "RELEASE" }

-- UI thread (Delta, see RX.wrapUiComponent): spawned HERE, before the script runs any game
-- ModuleScript code, because a task.spawn thread inherits the capabilities of its parent.
-- It only applies queued UIKit setter calls and never runs game code itself.
RX.uiQueue = {}
task.spawn(function()
    while S.alive do
        local q = RX.uiQueue
        if #q > 0 then
            RX.uiQueue = {}
            for _, op in ipairs(q) do pcall(op.f, table.unpack(op.args, 1, op.args.n)) end
        end
        task.wait()
    end
end)

local function safeWait(parent, name)
    local ok, obj = pcall(function() return parent:WaitForChild(name, 5) end)
    if ok and obj then return obj end
    return nil
end

do
    local wands = safeWait(RS, "Wands")
    local summon = safeWait(RS, "Summon")
    local potions = safeWait(RS, "Potions")
    local progression = safeWait(RS, "Progression")
    local uiFolder = safeWait(RS, "UI")
    local quests = safeWait(RS, "Quests")
    local spin = safeWait(RS, "SpinWheel")
    local enchant = wands and safeWait(wands, "Enchant")
    if enchant then Rem.Enchant = enchant end
    if wands then
        for _, n in ipairs({ "SetAutoAttack", "GoldenCraft", "SellDuplicates", "SellBatch", "FuseAll", "FuseWands", "SetLocked", "SetEquipped", "SetAutoBest" }) do
            local obj = safeWait(wands, n)
            if obj then Rem[n] = obj end
        end
        local ok, mod = pcall(require, safeWait(wands, "Inventory"))
        if ok and type(mod) == "table" then MOD.Inventory = mod end
        local ok2, mod2 = pcall(require, safeWait(wands, "WandLevels"))
        if ok2 and type(mod2) == "table" then MOD.WandLevels = mod2 end
        for _, n in ipairs({ "Tiers", "WandDefs", "Enchants" }) do
            local okM, m = pcall(require, safeWait(wands, n))
            if okM and type(m) == "table" then MOD[n] = m end
        end
    end
    if summon then
        for _, n in ipairs({ "IndexCollections", "SummonConfig" }) do
            local okM, m = pcall(require, safeWait(summon, n))
            if okM and type(m) == "table" then MOD[n] = m end
        end
    end
    if summon then
        local remotes = safeWait(summon, "Remotes")
        if remotes then
            Rem.Summon = safeWait(remotes, "Summon")
            Rem.XmasSummon = safeWait(remotes, "XmasSummon")
            Rem.Done = safeWait(remotes, "Done")
        end
    end
    if potions then
        Rem.Potions = safeWait(potions, "Request")
        Rem.BubbleBoost = safeWait(potions, "BubbleBoostRemote")
        local ok, mod = pcall(require, safeWait(potions, "PotionConfig"))
        if ok and type(mod) == "table" then MOD.PotionConfig = mod end
    end
    if progression then
        local ok, mod = pcall(require, safeWait(progression, "Economy"))
        if ok and type(mod) == "table" then MOD.Economy = mod end
    end
    if uiFolder then
        local okPC, pc = pcall(function() return require(uiFolder:WaitForChild("PlaytimeRewardConfig", 5)) end)
        if okPC and type(pc) == "table" then MOD.PlaytimeConfig = pc end
        for _, n in ipairs({ "TeleportToArea", "TeleportToSpot", "TeleportToMerchant", "TeleportToWheel", "TeleportToEgg", "TeleportToChest", "ReturnToSpawn", "DailyRewardClaim", "PlaytimeRewardClaim" }) do
            local obj = safeWait(uiFolder, n)
            if obj then Rem[n] = obj end
        end
    end
    if quests and safeWait(quests, "Remotes") then
        Rem.Claim = safeWait(quests.Remotes, "Claim")
        local okQ, qc = pcall(require, safeWait(quests, "QuestConfig"))
        if okQ and type(qc) == "table" then MOD.QuestConfig = qc end
    end
    if progression then Rem.OfflineRunesOpen = safeWait(progression, "OfflineRunesOpen") end
    if spin then Rem.SpinRequest = safeWait(spin, "Request") end
    local fishing = safeWait(RS, "AuraFishing")
    if fishing then
        Rem.Fish = safeWait(fishing, "Fish")
        Rem.AuraRequest = safeWait(fishing, "Request")
        Rem.FishShop = safeWait(fishing, "Shop")
        local okFS, fs = pcall(require, safeWait(fishing, "FishShop"))
        if okFS and type(fs) == "table" then MOD.FishShop = fs end
    end
    local dig = safeWait(RS, "DigSite")
    if dig then Rem.Dig = safeWait(dig, "Dig") end
    for _, n in ipairs({ "GroupDailySpin", "VIPDaily", "RedeemCode" }) do
        local obj = safeWait(RS, n)
        if obj then Rem[n] = obj end
    end
end

--// ===================== PREFS =====================
RX.savePrefs = function()
    if type(writefile) ~= "function" then return end
    local data = {}
    for _, k in ipairs(PREF_KEYS) do data[k] = S[k] end
    local ok, encoded = pcall(function() return game:GetService("HttpService"):JSONEncode(data) end)
    if ok and type(encoded) == "string" then
        pcall(function()
            if type(getgenv().isfolder) == "function" and type(getgenv().makefolder) == "function" and not getgenv().isfolder("FrutuosoSummonAWand") then getgenv().makefolder("FrutuosoSummonAWand") end
            writefile(S.prefsFile, encoded)
        end)
    end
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
    S.summonArea = math.clamp(tonumber(S.summonArea) or 6, 1, 10)
    if type(S.sellWandKeys) ~= "table" then S.sellWandKeys = {} end
    S.machineCount = math.clamp(tonumber(S.machineCount) or 6, 1, 6)
    S.machineKeep = math.clamp(tonumber(S.machineKeep) or 0, 0, 50)
    S.enchantWand = type(S.enchantWand) == "string" and S.enchantWand or "slot:1"
    if not table.find({ "Slot 1", "Slot 2", "Slot 1 then 2" }, S.enchantPlan) then S.enchantPlan = "Slot 1" end
    if type(S.huntKeep) ~= "table" then S.huntKeep = {} end
    if type(S.presets) ~= "table" then S.presets = {} end
    if type(S.presetSavedAt) ~= "table" then S.presetSavedAt = {} end
    if type(S.indexChances) ~= "table" then S.indexChances = {} end
    do  -- JSON keys come back as strings
        local fixed = {}
        for k, v in pairs(S.indexChances) do if tonumber(k) then fixed[tonumber(k)] = v end end
        S.indexChances = fixed
    end
    S.indexBudget = math.max(1, tonumber(S.indexBudget) or 20000)
    if not table.find(RX.PRESET_NAMES or { "Preset 1", "Preset 2", "Preset 3", "Preset 4", "Preset 5" }, S.presetSel) then S.presetSel = "Preset 1" end
    if type(S.huntBase) ~= "string" or S.huntBase == "" then S.huntBase = "SoulOfCreation" end
    if type(S.farmPreset) ~= "string" then S.farmPreset = "None" end
    S.huntMaxCost = math.max(0, tonumber(S.huntMaxCost) or 20e6)
    S.huntLowGems = math.max(0, tonumber(S.huntLowGems) or 5e9)
    S.huntResumeGems = math.max(0, tonumber(S.huntResumeGems) or 40e9)
    if type(S.huntTeamPreset) ~= "string" then S.huntTeamPreset = "Preset 4" end
    if not table.find(RX.HUNT_GOALS, S.huntGoal) then S.huntGoal = RX.HUNT_GOALS[1] end
    for _, k in ipairs({ "enchantTargets1", "enchantTargets2", "enchantProtect" }) do
        if type(S[k]) ~= "table" then S[k] = {} end
    end
end

--// ===================== HELPERS =====================
RX.fmt = function(n)
    n = tonumber(n) or 0
    if n >= 1e12 then return string.format("%.2fT", n / 1e12) end
    if n >= 1e9 then return string.format("%.2fB", n / 1e9) end
    if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
    return tostring(math.floor(n + 0.5))
end
-- "200M" / "1.5B" / "1,5b" / "750k" / "2T" / "1.000.000" -> number (nil if it can't be read)
RX.parseAmount = function(text)
    local t = tostring(text or ""):lower():gsub("%s", ""):gsub("gems?", "")
    if t == "" then return nil end
    local num, suf = t:match("^([%d%.,]+)(%a*)$")
    if not num then return nil end
    local mult = ({ [""] = 1, k = 1e3, m = 1e6, mi = 1e6, b = 1e9, bi = 1e9, t = 1e12, tri = 1e12, qa = 1e15 })[suf]
    if not mult then return nil end
    if suf == "" and (num:match("^%d+[%.,]%d%d%d[%.,]?") and not num:match("[%.,]%d?%d?$")) then
        num = num:gsub("[%.,]", "")  -- 1.000.000 / 1,000,000
    else
        local lastSep = num:match(".*()[%.,]")
        if lastSep then num = num:sub(1, lastSep - 1):gsub("[%.,]", "") .. "." .. num:sub(lastSep + 1) end
    end
    local n = tonumber(num)
    return n and n * mult or nil
end

RX.ledger = function(name)
    local ls = P:FindFirstChild("leaderstats")
    local v = ls and ls:FindFirstChild(name)
    return v and tonumber(v.Value) or 0
end
RX.areaUnlocked = function()
    return math.clamp(tonumber(P:GetAttribute("AreaUnlocked")) or 1, 1, 10)
end
RX.say = function(msg)
    S.message = tostring(msg)
end
RX.desc = function(v)
    if type(v) ~= "table" then return tostring(v) end
    local t = {}
    for k, x in pairs(v) do
        if type(x) ~= "table" then table.insert(t, tostring(k) .. "=" .. tostring(x):sub(1, 60)) end
    end
    return "{" .. table.concat(t, ",") .. "}"
end
RX.spot = function(name)
    if os.clock() < S.nextTeleport then return false, { ok = false, reason = "wait" } end
    if name == "Merchant" and Rem.TeleportToMerchant then
        local ok, res = pcall(function() return Rem.TeleportToMerchant:InvokeServer() end)
        S.nextTeleport = os.clock() + 1.0
        return ok, res
    end
    if not Rem.TeleportToSpot then return false, { ok = false, reason = "no spot remote" } end
    local ok, res = pcall(function() return Rem.TeleportToSpot:InvokeServer(name) end)
    S.nextTeleport = os.clock() + 1.0
    return ok, res
end
RX.area = function(n)
    if os.clock() < S.nextTeleport then return false, { ok = false, reason = "wait" } end
    if not Rem.TeleportToArea then return false, { ok = false, reason = "no area remote" } end
    local ok, res = pcall(function() return Rem.TeleportToArea:InvokeServer(tonumber(n) or 1) end)
    S.nextTeleport = os.clock() + 1.0
    return ok, res
end

-- One owner for the character's position: a station job (potion shop, cauldron, dig site,
-- enchanting) books it for a while; the walking farm and fishing wait until it is released,
-- then the farm walks/teleports back to its home area.
RX.holdStation = function(owner, seconds)
    S.stationOwner = tostring(owner)
    S.stationUntil = math.max(S.stationUntil, os.clock() + (tonumber(seconds) or 5))
    S.pauseFishUntil = math.max(S.pauseFishUntil, S.stationUntil)
end
RX.releaseStation = function(owner)
    if S.stationOwner == owner and os.clock() < S.stationUntil then
        S.stationUntil = os.clock() + 0.3
        S.pauseFishUntil = S.stationUntil
    end
end
RX.stationBusy = function(except)
    return os.clock() < S.stationUntil and S.stationOwner ~= except
end

-- The game's timers (boost expiry, restocks, dig recharge) are server epoch seconds. The PC clock
-- can drift (one player's was 31 s ahead), so compare them with the server clock, not RX.serverNow().
-- Mobile executors (Delta) can leave a thread without the Plugin capability after it ran
-- game ModuleScript code (Inventory / Tiers / SummonConfig ...); a Library constructor or
-- setter in that thread then fails with "cannot access 'Instance' (lacking capability Plugin)".
-- Data from game modules that feeds the UI is gathered here, in a throwaway thread, so the
-- thread that builds / updates the UI never runs game code itself.
RX.offThread = function(fn, ...)
    local args = table.pack(...)
    local res
    task.spawn(function()
        res = table.pack(pcall(fn, table.unpack(args, 1, args.n)))
    end)
    local t0 = os.clock()
    while res == nil and os.clock() - t0 < 5 do task.wait() end
    if res and res[1] then return table.unpack(res, 2, res.n) end
    return nil
end

RX.serverNow = function()
    local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
    return math.floor(ok and t or os.time())
end

--// ===================== FARM / AUTO ATTACK =====================
RX.autoAttackTick = function()
    if not S.keepAutoAttack or not S.alive then return end
    if P:GetAttribute("AutoAttack") ~= true then
        pcall(function() if Rem.SetAutoAttack then Rem.SetAutoAttack:FireServer(true) end end)
        pcall(function() P:SetAttribute("AutoAttack", true) end)
    end
end

-- Auto Farm: walk the chosen area from breakable to breakable (workspace.AreaNNBreakables,
-- Health attribute) and let the game's Auto Shoot break them. The breakables ring the area's
-- central circle, so standing next to one always keeps the hero outside the circle. Paths go
-- through PathfindingService (railings/walls); a target that cannot be reached is skipped.
RX.farmZone = function()
    -- Auto Hunt farming Gems: always the best unlocked area (where the potions pay off most)
    if S.autoHunt and S.huntFarming then return RX.areaUnlocked() end
    local zone = tonumber(S.farmArea) or 0
    if zone < 1 then
        -- "Current" = the area the farm was started in (not wherever a station job left us)
        if (tonumber(S.farmHomeZone) or 0) < 1 then S.farmHomeZone = tonumber(P:GetAttribute("_Zone")) or 1 end
        zone = S.farmHomeZone
    end
    return math.clamp(zone, 1, 10)
end

RX.breakableFolder = function(zone)
    return workspace:FindFirstChild(string.format("Area%02dBreakables", zone))
end

RX.breakablePos = function(m)
    local cf = m:GetAttribute("OriginalCFrame")
    if typeof(cf) == "CFrame" then return cf.Position end
    local ok, pv = pcall(function() return m:GetPivot().Position end)
    return ok and pv or nil
end

RX.breakableAlive = function(m)
    return m and m.Parent ~= nil and (tonumber(m:GetAttribute("Health")) or 0) > 0
end

-- Mutated breakables (Destructibles.VariantPile "set"/"clear": Gold x2, Diamond x3, Rainbow x5).
-- The game keeps them in VariantPileClient's registry (key = the model, .v = variant); it is read
-- through the event's connection, with our own listener as a fallback for new ones.
RX.VARIANT_MULT = { Gold = 2, Diamond = 3, Rainbow = 5 }
RX.hookVariants = function()
    if S.variantHooked then return end
    local ev = RS:FindFirstChild("Destructibles") and RS.Destructibles:FindFirstChild("VariantPile")
    if not ev then return end
    S.variantHooked = true
    table.insert(S.connections, ev.OnClientEvent:Connect(function(op, model, variant)
        if typeof(model) ~= "Instance" then return end
        if op == "set" and RX.VARIANT_MULT[variant] then S.variantMap[model] = variant
        elseif op == "clear" then S.variantMap[model] = nil end
    end))
    if type(getconnections) == "function" then
        pcall(function()
            for _, c in ipairs(getconnections(ev.OnClientEvent)) do
                local f = c.Function
                if type(f) == "function" and not S.variantRef then
                    for i = 1, debug.getinfo(f, "u").nups do
                        local add = debug.getupvalue(f, i)
                        if type(add) == "function" then
                            for j = 1, debug.getinfo(add, "u").nups do
                                local t = debug.getupvalue(add, j)
                                if type(t) == "table" then
                                    local k, v = next(t)
                                    if k == nil or (typeof(k) == "Instance" and type(v) == "table" and v.v ~= nil) then
                                        -- an empty table could be anything: only keep it if add() writes .v there
                                        if k ~= nil then S.variantRef = t end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end)
    end
end

RX.variantOf = function(m)
    local reg = S.variantRef
    local e = type(reg) == "table" and reg[m]
    local v = type(e) == "table" and e.v or S.variantMap[m]
    return v, RX.VARIANT_MULT[v] or 1
end

RX.pickBreakable = function(root, zone)
    local folder = RX.breakableFolder(zone)
    if not folder then return nil end
    local now = os.clock()
    local best, bd, bm
    for _, m in ipairs(folder:GetChildren()) do
        if RX.breakableAlive(m) and not (S.farmSkip[m] and now < S.farmSkip[m]) then
            local p = RX.breakablePos(m)
            if p then
                local d = (Vector3.new(p.X, 0, p.Z) - Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude
                local _, mult = RX.variantOf(m)
                if not S.farmMutations then mult = 1 end
                -- highest multiplier first, nearest inside the same multiplier
                if not best or mult > bm or (mult == bm and d < bd) then best, bd, bm = m, d, mult end
            end
        end
    end
    return best, bd
end

RX.farmStep = function()
    local ch = P.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (root and hum) or hum.Health <= 0 then return 0.5 end
    if S.autoFish or S.fishBusy or S.digBusy or RX.stationBusy() then
        S.farmTargetName = RX.stationBusy() and ("paused: " .. S.stationOwner) or "paused"
        S.farmPath = nil
        return 0.5
    end
    local zone = RX.farmZone()
    if (tonumber(P:GetAttribute("_Zone")) or 0) ~= zone then
        S.farmTarget = nil
        S.farmTargetName = "going to area " .. zone
        if zone <= RX.areaUnlocked() then pcall(RX.area, zone) end
        return 2
    end
    local now = os.clock()
    local t = S.farmTarget
    if not RX.breakableAlive(t) then
        if t then
            S.farmBroken = S.farmBroken + 1
            if S.farmTargetMut then S.farmMutBroken = S.farmMutBroken + 1 end
        end
        t = RX.pickBreakable(root, zone)
        S.farmTarget = t
        S.farmPath = nil
        S.farmBest, S.farmBestAt = math.huge, now
        if not t then
            S.farmTargetName = "waiting for respawns"
            return 1
        end
    end
    local tp = RX.breakablePos(t)
    if not tp then S.farmTarget = nil; return 0.2 end
    local variant = RX.variantOf(t)
    S.farmTargetMut = variant ~= nil
    local flat = Vector3.new(tp.X - root.Position.X, 0, tp.Z - root.Position.Z)
    local d = flat.Magnitude
    S.farmTargetName = (variant and (variant .. " x" .. RX.VARIANT_MULT[variant] .. " ") or "") .. tostring(t:GetAttribute("DisplayName") or t.Name) .. string.format(" (%.0f)", d)
    -- a mutation that showed up while walking to a plain object takes over
    if S.farmMutations and not variant and now - (S.farmRecheckAt or 0) > 1.5 then
        S.farmRecheckAt = now
        local better = RX.pickBreakable(root, zone)
        if better and better ~= t and RX.variantOf(better) then
            S.farmTarget = better
            S.farmPath = nil
            S.farmBest, S.farmBestAt = math.huge, now
            return 0.05
        end
    end
    if d <= 14 then
        -- in range: stand still, Auto Shoot does the rest
        hum:Move(Vector3.zero)
        S.farmBest, S.farmBestAt = d, now
        return 0.3
    end
    if d < S.farmBest - 2 then S.farmBest, S.farmBestAt = d, now end
    if now - S.farmBestAt > 4 then
        S.farmSkip[t] = now + 25
        S.farmTarget = nil
        return 0.1
    end
    local goal = tp - flat.Unit * 10
    goal = Vector3.new(goal.X, root.Position.Y, goal.Z)
    if not S.farmPath or now - S.farmPathAt > 2.5 then
        S.farmPathAt = now
        local path = game:GetService("PathfindingService"):CreatePath({ AgentRadius = 2, AgentHeight = 5, AgentCanJump = true })
        local okC = pcall(function() path:ComputeAsync(root.Position, goal) end)
        if okC and path.Status == Enum.PathStatus.Success then
            S.farmPath = { wps = path:GetWaypoints(), i = 2 }
        else
            S.farmPath = nil
            if d > 40 then
                S.farmSkip[t] = now + 30
                S.farmTarget = nil
                return 0.1
            end
            hum:MoveTo(goal)
            return 0.3
        end
    end
    local fp = S.farmPath
    local wp = fp and fp.wps[fp.i]
    while wp and (Vector3.new(wp.Position.X - root.Position.X, 0, wp.Position.Z - root.Position.Z)).Magnitude < 4 do
        fp.i = fp.i + 1
        wp = fp.wps[fp.i]
    end
    if wp then
        if wp.Action == Enum.PathWaypointAction.Jump then hum.Jump = true end
        hum:MoveTo(wp.Position)
    else
        S.farmPath = nil
        hum:MoveTo(goal)
    end
    return 0.12
end

RX.startFarmLoop = function()
    if S.farmLooping then return end
    S.farmLooping = true
    task.spawn(function()
        while S.alive do
            local wait = 0.5
            if S.autoFarm then
                local ok, w = pcall(RX.farmStep)
                wait = ok and tonumber(w) or 1
            end
            task.wait(wait)
        end
        S.farmLooping = false
    end)
end

RX.setAutoFarm = function(v)
    S.autoFarm = v == true
    if S.autoFarm and not RX.stationBusy() then S.farmHomeZone = tonumber(P:GetAttribute("_Zone")) or 1 end
    S.farmTarget = nil
    S.farmPath = nil
    S.farmSkip = {}
    if S.autoFarm then
        if not S.keepAutoAttack then
            S.keepAutoAttack = true
            if ui.autoAttackToggle then pcall(function() ui.autoAttackToggle:SetValue(true) end) end
        end
    else
        local hum = P.Character and P.Character:FindFirstChildOfClass("Humanoid")
        if hum then pcall(function() hum:Move(Vector3.zero) end) end
    end
end

--// ===================== SUMMON =====================
RX.summonCost = function(area)
    if MOD.Economy and type(MOD.Economy.summonPrice) == "function" then
        local ok, v = pcall(MOD.Economy.summonPrice, area)
        if ok then return tonumber(v) or math.huge end
    end
    return ({ [1] = 90, [2] = 600, [3] = 3930, [4] = 29340, [5] = 219090, [6] = 1127100, [7] = 7438860, [8] = 49096440, [9] = 324036540, [10] = 2138641200 })[area] or math.huge
end

RX.doSummon = function(count, area, silent)
    if not Rem.Summon then return false, "no Summon remote" end
    count = tonumber(count) or 1
    area = math.clamp(tonumber(area) or 1, 1, 10)
    S.lastSummonAt = os.clock()
    local ok, res = pcall(function() return Rem.Summon:InvokeServer("HUD", count, area, false) end)
    if ok and type(res) == "table" and res.ok then
        if Rem.Done then pcall(function() Rem.Done:FireServer() end) end
        S.rolls = S.rolls + (tonumber(res.rolls) or count)
        S.lastSummon = "area " .. area .. " x" .. count .. " | rolls " .. tostring(res.rolls or 1) .. " | ids " .. (type(res.ids) == "table" and tostring(#res.ids) or "?")
        if not silent then RX.say(S.lastSummon) end
        return true, res
    end
    local reason = ok and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
    S.lastSummon = reason
    if not silent then RX.say(reason) end
    return false, reason
end

-- The server flags the player "Cinematic" on every summon and the game's HUD hides on that
-- flag, so Auto Summon made the HUD blink every ~2.8 s. Right after one of our summons the flag
-- is cleared locally (only then: area-unlock cutscenes and the like are left alone).
RX.hookCinematic = function()
    if S.cinematicHooked then return end
    S.cinematicHooked = true
    table.insert(S.connections, P:GetAttributeChangedSignal("Cinematic"):Connect(function()
        if not (S.alive and S.calmSummon and S.autoSummon) then return end
        if P:GetAttribute("Cinematic") ~= nil and os.clock() - S.lastSummonAt < 4 then
            pcall(function() P:SetAttribute("Cinematic", nil) end)
        end
    end))
end

-- free inventory slots (Wands.Inventory.capacity - total)
RX.inventoryFree = function()
    local Inv = MOD.Inventory
    if not (Inv and type(Inv.capacity) == "function" and type(Inv.total) == "function") then return math.huge end
    local okC, cap = pcall(Inv.capacity, P)
    local okT, tot = pcall(Inv.total, P)
    if not (okC and okT and tonumber(cap) and tonumber(tot)) then return math.huge end
    return tonumber(cap) - tonumber(tot)
end

RX.summonTick = function()
    if not S.autoSummon or not S.alive then return end
    local now = os.clock()
    if now < S.nextSummon then return end
    -- inventory full: fuse everything possible first (machines take the station in turn with the
    -- other jobs), summon again once there is room
    local need = math.clamp(tonumber(S.summonCount) or 1, 1, 8)
    -- while the machines run, summoning waits: otherwise new copies keep the fusing going forever
    if S.machineBusy and S.summonFull then
        S.lastSummon = "fusing first, summon resumes after"
        S.nextSummon = now + 1
        return
    end
    if RX.inventoryFree() < need then
        S.summonFull = true
        if S.fuseWhenFull and RX.runMachineBatch(true) then
            S.lastSummon = "inventory full: going to the machines"
            S.nextSummon = now + 2
            return
        end
        S.lastSummon = RX.stationBusy("machine") and ("inventory full: waiting for " .. S.stationOwner)
            or "inventory full: nothing left to fuse"
        S.nextSummon = now + 5
        return
    end
    S.summonFull = false
    local area = math.clamp(tonumber(S.summonArea) or 1, 1, RX.areaUnlocked())
    local count = math.clamp(tonumber(S.summonCount) or 1, 1, 8)
    local cost = RX.summonCost(area)
    local ess = RX.ledger("Essence")
    if ess < cost * count + (tonumber(S.summonReserve) or 0) then
        S.autoSummon = false
        RX.say("Reserve reached")
        pcall(function() local t = (ui :: any).autoSummonToggle; if t then t:SetValue(false) end end)
        return
    end
    local fired, res = RX.doSummon(count, area, true)
    if fired then
        -- measured: waiting 2.25 s after the reply gives ~2.4 s per summon with no refusals
        -- (was a fixed 2.7 s from the request + up to 0.35 s of loop delay)
        S.nextSummon = os.clock() + 2.25
    else
        local low = tostring(res):lower()
        S.nextSummon = os.clock() + ((low:find("settl") or low:find("finish")) and 0.1 or 1.5)
    end
end

--// ===================== POTIONS =====================
RX.potionSnapshot = function()
    if not Rem.Potions then return nil end
    local ok, res = pcall(function() return Rem.Potions:InvokeServer("snapshot") end)
    if ok and type(res) == "table" and res.ok then return res end
    return nil
end

-- Potion shop (Potions.Request): "snapshot" -> {stock, owned, boosts, deals, cycle}; shop buys
-- are "buy"(id, cycle) and discounted deals "buyDeal"(index, cycle), both paid in Gems and only
-- next to the Potion Shop ("Visit the Potion Shop to buy" -> TeleportToMerchant). Stock restocks
-- every 5 min. Use is "use"(id); a boost of the same kind is only renewed once it ran out.
RX.potionTier = function(id)
    local def = MOD.PotionConfig and MOD.PotionConfig.ById and MOD.PotionConfig.ById[id]
    return def and tonumber(def.tier) or 0, def
end

RX.setOf = function(list)
    local set = {}
    for _, v in ipairs(type(list) == "table" and list or {}) do set[tostring(v)] = true end
    return set
end

RX.potionCandidates = function(snap)
    local types, rars = RX.setOf(S.potionBuyTypes), RX.setOf(S.potionBuyRarities)
    local list = {}
    if next(types) == nil or next(rars) == nil then return list end
    local dealOf = {}
    for i, dl in ipairs(type(snap.deals) == "table" and snap.deals or {}) do
        if type(dl) == "table" and dl.left and dl.kind == "potion" and dl.ref and not S.potionDealSkip[i] then
            local p = tonumber(dl.price) or math.huge
            if not dealOf[dl.ref] or p < dealOf[dl.ref].price then dealOf[dl.ref] = { index = i, price = p } end
        end
    end
    for id, count in pairs(type(snap.stock) == "table" and snap.stock or {}) do
        local tier, def = RX.potionTier(id)
        if def and types[tostring(def.kind)] and rars[tostring(def.rarity)] then
            local shop = math.huge
            if (tonumber(count) or 0) > 0 then
                shop = tonumber(def.price) or math.huge
                if type(MOD.PotionConfig.shopPrice) == "function" then
                    local okP, p = pcall(MOD.PotionConfig.shopPrice, P, def)
                    if okP and type(p) == "number" then shop = p end
                end
            end
            local deal = dealOf[id]
            if deal and deal.price <= shop then
                list[#list + 1] = { id = id, tier = tier, price = deal.price, deal = deal.index, name = def.name }
            elseif shop < math.huge then
                list[#list + 1] = { id = id, tier = tier, price = shop, name = def.name }
            end
        end
    end
    -- a deal that was not in the shop stock (stock 0) still counts
    for id, deal in pairs(dealOf) do
        local seen = false
        for _, c in ipairs(list) do if c.id == id then seen = true end end
        local tier, def = RX.potionTier(id)
        if not seen and def and types[tostring(def.kind)] and rars[tostring(def.rarity)] then
            list[#list + 1] = { id = id, tier = tier, price = deal.price, deal = deal.index, name = def.name }
        end
    end
    table.sort(list, function(a, b)
        if a.tier ~= b.tier then return a.tier > b.tier end
        return a.price < b.price
    end)
    return list
end

RX.buyPotion = function(silent)
    local snap = RX.potionSnapshot()
    if not snap then S.lastPotion = "snapshot failed"; return false end
    if snap.cycle ~= S.potionCycle then
        S.potionCycle = snap.cycle
        S.potionDealSkip = {}
    end
    local list = RX.potionCandidates(snap)
    if #list == 0 then
        S.lastPotion = (next(RX.setOf(S.potionBuyTypes)) == nil and "Pick potion types") or "Nothing selected in stock"
        if not silent then RX.say(S.lastPotion) end
        return false
    end
    local gems = RX.ledger("Gems")
    local reserve = tonumber(S.potionReserve) or 0
    local pick
    for _, c in ipairs(list) do
        if gems >= c.price + reserve then pick = c; break end
    end
    if not pick then
        S.lastPotion = "Not enough Gems (next " .. tostring(list[1].name) .. " " .. RX.fmt(list[1].price) .. ")"
        if not silent then RX.say(S.lastPotion) end
        return false
    end
    local function call()
        return pcall(function()
            if pick.deal then return Rem.Potions:InvokeServer("buyDeal", pick.deal, snap.cycle) end
            return Rem.Potions:InvokeServer("buy", pick.id, snap.cycle)
        end)
    end
    local ok, res = call()
    if ok and type(res) == "table" and not res.ok and tostring(res.reason or ""):lower():find("visit") then
        if Rem.TeleportToMerchant and os.clock() >= (tonumber(S.nextTeleport) or 0) then
            RX.holdStation("potions", 10)
            pcall(function() Rem.TeleportToMerchant:InvokeServer() end)
            S.nextTeleport = os.clock() + 1.5
            task.wait(1.3)
            ok, res = call()
        end
    end
    if ok and type(res) == "table" and res.ok then
        S.potionsBought = S.potionsBought + 1
        S.lastPotion = "bought " .. tostring(pick.name) .. " (" .. RX.fmt(pick.price) .. " gems" .. (pick.deal and ", deal" or "") .. ")"
        if not silent then RX.say(S.lastPotion) end
        return true
    end
    local reason = ok and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
    if pick.deal and reason:lower():find("sold") then S.potionDealSkip[pick.deal] = true end
    S.lastPotion = reason
    if not silent then RX.say(S.lastPotion) end
    return false
end

-- Only one boost per kind can run (the shop: "one of each type at a time"), so each chosen kind
-- is renewed the moment its timer ends, with the best potion owned at that moment (highest
-- tier first, then the next one down). Auto Buy keeps the stock topped up, so a better potion
-- bought meanwhile is the one used next. Returns the seconds until the next boost ends.
RX.usePotions = function(override)
    local types = type(override) == "table" and override or RX.setOf(S.potionUseTypes)
    if next(types) == nil then return 6 end
    local snap = RX.potionSnapshot()
    if not snap then return 4 end
    local now = RX.serverNow()
    local soonest = math.huge
    for kind in pairs(types) do
        local boost = type(snap.boosts) == "table" and snap.boosts[kind]
        local left = boost and (tonumber(boost.expires) or 0) - now or 0
        if left <= 0 then
            local best, bestTier
            for id, n in pairs(type(snap.owned) == "table" and snap.owned or {}) do
                local tier, def = RX.potionTier(id)
                if def and def.kind == kind and (tonumber(n) or 0) > 0 and (not bestTier or tier > bestTier) then
                    best, bestTier = id, tier
                end
            end
            if best then
                local ok, res = pcall(function() return Rem.Potions:InvokeServer("use", best) end)
                if ok and type(res) == "table" and res.ok then
                    S.potionsUsed = S.potionsUsed + 1
                    S.lastPotion = "used " .. tostring((MOD.PotionConfig.ById[best] or {}).name or best)
                    local def = MOD.PotionConfig.ById[best]
                    soonest = math.min(soonest, tonumber(def and def.duration) or 60)
                else
                    S.lastPotion = "use " .. best .. ": " .. (ok and type(res) == "table" and tostring(res.reason or "refused") or tostring(res))
                    soonest = math.min(soonest, 5)
                end
                task.wait(0.3)
            else
                S.lastPotion = "no " .. kind .. " potion to use"
                soonest = math.min(soonest, 15)
            end
        else
            soonest = math.min(soonest, left)
        end
    end
    return soonest
end

RX.potionTick = function()
    if not S.alive then return end
    local now = os.clock()
    if S.autoBuyPotions and now >= S.nextPotion and not S.potionBusy and not RX.stationBusy("potions") then
        S.nextPotion = now + 8
        local snap = RX.potionSnapshot()
        -- the shop restocks every 5 min (snapshot.nextRestock, RX.serverNow()): check again right after it
        if snap and tonumber(snap.nextRestock) then
            S.potionRestockAt = tonumber(snap.nextRestock)
            local left = S.potionRestockAt - RX.serverNow()
            if left >= 0 and left < 8 then S.nextPotion = now + left + 0.6 end
        end
        -- at most one shop visit per restock (every 5 min): buys everything affordable at once
        if snap and snap.cycle ~= S.potionVisitCycle then
            local gems, reserve = RX.ledger("Gems"), tonumber(S.potionReserve) or 0
            local any = false
            for _, c in ipairs(RX.potionCandidates(snap)) do
                if gems >= c.price + reserve then any = true; break end
            end
            if any then
                S.potionBusy = true
                task.spawn(function()
                    local bought = 0
                    for _ = 1, 30 do
                        if not (S.alive and S.autoBuyPotions) then break end
                        RX.holdStation("potions", 6)
                        if not RX.buyPotion(true) then
                            local low = tostring(S.lastPotion):lower()
                            -- a sold-out deal is skipped for this restock: try the next one
                            if not low:find("sold") then break end
                        else
                            bought = bought + 1
                        end
                        task.wait(0.35)
                    end
                    S.potionVisitCycle = snap.cycle
                    S.potionVisitAt = RX.serverNow()
                    if bought == 0 and not tostring(S.lastPotion):find("Not enough") then
                        S.lastPotion = "shop visited: " .. tostring(S.lastPotion)
                    end
                    -- same restock for both shops: the fishing shop goes next, before returning
                    if RX.fishBuyOn() then
                        RX.holdStation("fishshop", 10)
                        S.fishPotNext = 0
                    else
                        RX.releaseStation("potions")
                    end
                    S.potionBusy = false
                end)
            else
                S.potionVisitCycle = snap.cycle
                S.potionVisitAt = RX.serverNow()
            end
        end
    end
    if S.autoUsePotions and now >= S.nextUsePotion and Rem.Potions then
        S.nextUsePotion = now + 6
        local okU, left = pcall(RX.usePotions)
        -- wake up right when the next boost runs out (re-checked at least every 20 s)
        if okU and tonumber(left) then S.nextUsePotion = now + math.clamp(left + 0.4, 0.4, 20) end
    end
    -- Auto Hunt farming Gems: keep the best Essence / Gem / Damage potions running until the
    -- Resume At goal is reached (huntStopFarm), then stop renewing them
    if S.autoHunt and S.huntFarming and now >= (S.nextHuntPotion or 0) and Rem.Potions then
        S.nextHuntPotion = now + 6
        local okU, left = pcall(RX.usePotions, { essence = true, gem = true, damage = true })
        if okU and tonumber(left) then S.nextHuntPotion = now + math.clamp(left + 0.4, 0.4, 20) end
    end
end

--// ===================== MACHINES =====================
-- Gold / Diamond / Rainbow machines: a wand goes in when its tier is the machine's entry tier
-- (normal -> Gold, Gold -> Diamond, Diamond -> Rainbow) and the next tier exists. The game's
-- chance is min(1, copies / 6 * (1 + tinker)); only free copies (Inventory.sellable: not
-- equipped/locked) are used, exactly like the machine UI does when no worn copy is picked.
RX.machineFrom = function(variant)
    local list = MOD.Tiers and MOD.Tiers.LIST
    if type(list) == "table" then
        for i, t in ipairs(list) do
            if t.name == variant then return i - 1 end
        end
    end
    return ({ Gold = 0, Diamond = 1, Rainbow = 2 })[variant] or 0
end

RX.tinker = function()
    if not (MOD.Enchants and type(MOD.Enchants.totals) == "function") then return 0 end
    local ok, t = pcall(MOD.Enchants.totals, P)
    return ok and type(t) == "table" and tonumber(t.tinker) or 0
end

RX.craftChance = function(count)
    return math.min(1, (tonumber(count) or 0) / 6 * (1 + RX.tinker()))
end

-- eligible wands for a machine: { {id, n} } with n = free copies, most copies first
-- keys skipped for the rest of the current machine visit (filled by RX.runMachineBatch)
RX.batchSkip = {}

-- Keys with a padlocked copy never go into a machine: GoldenCraft(key, count, variant, nil, {})
-- lets the server pick which copies are used, and it took padlocked (and enchanted) copies too
-- (the Auto Hunt pairs vanished while Soul of Creation was fused). WandStacks lists every bag
-- copy as "key|lv|xp|n|uid"; Inventory.locked holds locked uids (and whole keys). Cached 2 s.
RX.lockedKeysCache = { at = 0, set = {} }
RX.lockedKeys = function()
    local c = RX.lockedKeysCache
    if os.clock() - c.at < 2 then return c.set end
    local set = {}
    local Inv = MOD.Inventory
    local okL, locked = false, nil
    if Inv and type(Inv.locked) == "function" then okL, locked = pcall(Inv.locked, P) end
    if okL and type(locked) == "table" and next(locked) ~= nil then
        for entry in string.gmatch(tostring(P:GetAttribute("WandStacks") or ""), "[^,]+") do
            local parts = string.split(entry, "|")
            local key, uid = parts[1], parts[5]
            if key and (locked[key] or (uid and uid ~= "" and locked[uid])) then set[key] = true end
        end
    end
    c.at, c.set = os.clock(), set
    return set
end

--// ===================== VAULT (wands that must never be used) =====================
-- RX.vaultUids(): every copy that nothing in this script may sell, fuse or roll by accident:
--   1) equipped wands  2) every copy saved in ANY team preset  3) the Auto Hunt pairs (huntKeep)
--   4) padlocked copies  5) any copy with slot 2 OPEN holding a secret enchant (slot 2 still
--   closed: not kept, its slot 1 keeps being rolled to open slot 2).
-- RX.vaultKeys(): wands (keys) that have a vault copy in the bag; such a key never goes into a
-- machine at all (the machine lets the server pick the copies). Cached 2 s; force = fresh read.
RX.vaultCache = { at = 0, uids = {}, keys = {}, why = {} }
RX.vaultRead = function(force)
    local c = RX.vaultCache
    if not force and os.clock() - c.at < 2 then return c end
    local uids, keys, why = {}, {}, {}
    local function add(uid, reason) if uid and uid ~= "" and not uids[uid] then uids[uid] = true; why[uid] = reason end end
    local WL, E, Inv = MOD.WandLevels, MOD.Enchants, MOD.Inventory
    if WL then
        local okE, eq = pcall(WL.equipped, P)
        if okE and type(eq) == "table" then for _, v in pairs(eq) do if type(v) == "table" then add(v.uid, "equipped") end end end
    end
    for name, list in pairs(type(S.presets) == "table" and S.presets or {}) do
        if type(list) == "table" then for _, t in ipairs(list) do if type(t) == "table" then add(t.uid, "preset " .. tostring(name)) end end end
    end
    for _, u in ipairs(type(S.huntKeep) == "table" and S.huntKeep or {}) do add(u, "Auto Hunt pair") end
    local locked = {}
    if Inv and type(Inv.locked) == "function" then
        local okL, l = pcall(Inv.locked, P)
        if okL and type(l) == "table" then locked = l end
    end
    local rec = E and type(E.read) == "function" and select(2, pcall(E.read, P)) or {}
    if type(rec) ~= "table" then rec = {} end
    for entry in string.gmatch(tostring(P:GetAttribute("WandStacks") or ""), "[^,]+") do
        local parts = string.split(entry, "|")
        local key, uid = parts[1], parts[5]
        if key and key ~= "" then
            if locked[key] then keys[key] = true end
            if uid and uid ~= "" then
                if locked[uid] then add(uid, "padlocked") end
                local r = rec[uid]
                if type(r) == "table" and (tonumber(r[3]) or 1) >= 2 then
                    for i = 1, 2 do
                        local def = RX.enchantDef(r[i])
                        if def and def.kind == "secret" then add(uid, "has " .. tostring(def.name)) end
                    end
                end
                if uids[uid] then keys[key] = true end
            end
        end
    end
    c.at, c.uids, c.keys, c.why = os.clock(), uids, keys, why
    return c
end
RX.vaultUids = function(force) return RX.vaultRead(force).uids end
RX.vaultKeys = function(force) return RX.vaultRead(force).keys end
-- the copies the Auto Hunt must never roll: equipped, any preset, finished hunt pairs
RX.teamUids = function()
    local set = {}
    for u, reason in pairs(RX.vaultRead().why) do
        if reason == "equipped" or reason == "Auto Hunt pair" or tostring(reason):find("^preset ") then set[u] = true end
    end
    return set
end

-- padlock every vault copy still in the bag, so the game's own sell / Sell Duplicates rules
-- protect it too (one try per copy every 30 s). Hunt "secret hold" copies are left alone when
-- the server refuses rolls on padlocked wands (RX.holdNoLock).
RX.vaultLockTry = {}
RX.vaultLockTick = function()
    if not (Rem.SetLocked and MOD.Inventory) then return end
    local v = RX.vaultRead()
    for entry in string.gmatch(tostring(P:GetAttribute("WandStacks") or ""), "[^,]+") do
        local parts = string.split(entry, "|")
        local key, uid = parts[1], parts[5]
        if uid and v.uids[uid] and not (RX.holdNoLock and tostring(v.why[uid]):find("^has ")) and os.clock() > (RX.vaultLockTry[uid] or 0) then
            local okL, isL = pcall(MOD.Inventory.isLocked, P, key, uid)
            if not (okL and isL == true) then
                RX.vaultLockTry[uid] = os.clock() + 30
                pcall(function() Rem.SetLocked:InvokeServer(key, true, uid) end)
                RX.vaultCache.at = 0
            end
        end
    end
end

RX.eligibleWands = function(variant)
    local out = {}
    local Inv, T, D = MOD.Inventory, MOD.Tiers, MOD.WandDefs
    if not (Inv and T and D and type(Inv.owned) == "function" and type(T.parse) == "function") then return out end
    local from = RX.machineFrom(variant)
    local okO, owned = pcall(Inv.owned, P)
    if not okO or type(owned) ~= "table" then return out end
    for k, n in pairs(owned) do
        if (tonumber(n) or 0) > 0 and D.ById and D.ById[k] then
            local okP, base, tier = pcall(T.parse, k)
            if okP and tier == from and not (S.autoHunt and tostring(base) == S.huntBase) then
                local okK, nextKey = pcall(T.key, base, from + 1)
                if okK and D.ById[nextKey] then
                    -- Inventory.sellable = owned - equipped - locked (the game's own count); only
                    -- equipped and padlocked copies stay out of the machines
                    local okS, free = pcall(Inv.sellable, P, k)
                    free = okS and tonumber(free) or 0
                    if RX.batchSkip[k] or RX.lockedKeys()[k] or RX.vaultKeys()[k] then free = 0 end
                    if free > 0 then out[#out + 1] = { id = k, n = free } end
                end
            end
        end
    end
    table.sort(out, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return a.id < b.id
    end)
    return out
end

RX.machineKeys = function()
    local list = {}
    for _, w in ipairs(RX.eligibleWands(tostring(S.machineVariant or "Gold"))) do list[#list + 1] = w.id end
    table.sort(list)
    if #list == 0 then list[1] = "(none for this machine)" end
    return list
end

RX.refreshMachineKeys = function() end

-- always in tier order: every Gold first, then Diamond (the new Golds included), then Rainbow
RX.machineList = function()
    local chosen = RX.setOf(S.machineSet)
    if next(chosen) == nil and S.summonFull then chosen = { Gold = true, Diamond = true, Rainbow = true } end
    local list = {}
    for _, v in ipairs({ "Gold", "Diamond", "Rainbow" }) do
        if chosen[v] then list[#list + 1] = v end
    end
    return list
end

-- next craft: the first chosen machine (tier order) that still has a wand with `count` free
-- copies (plus Keep Free Copies). A machine is emptied before moving to the next one, so the
-- character only changes cauldron once per machine.
RX.craftPick = function()
    local count = math.clamp(tonumber(S.machineCount) or 1, 1, 6)
    local keep = math.max(0, tonumber(S.machineKeep) or 0)
    local machines = RX.machineList()
    if #machines == 0 then return nil, nil, count, "Pick a machine" end
    for _, variant in ipairs(machines) do
        for _, w in ipairs(RX.eligibleWands(variant)) do
            if w.n - keep >= count then return variant, w.id, count end
        end
    end
    return nil, nil, count, "No wand with " .. count .. " free copies"
end

RX.craft = function(silent)
    if not Rem.GoldenCraft then return false, "no GoldenCraft" end
    local variant, key, count, why = RX.craftPick()
    if not key then
        S.lastCraft = why
        if not silent then RX.say(why) end
        return false, why
    end
    -- last guard right before the server call: fresh vault read
    if RX.vaultKeys(true)[key] then
        S.lastCraft = key .. ": protected wand (vault), skipped"
        return false, S.lastCraft, key
    end
    local function call()
        local ok, res = pcall(function() return Rem.GoldenCraft:InvokeServer(key, count, variant, nil, {}) end)
        return ok, res
    end
    local ok, res = call()
    if ok and type(res) == "table" and not res.ok and tostring(res.reason or ""):lower():find("stand at") then
        -- the server wants the character at that machine: use the game's own teleport
        RX.holdStation("machine", 8)
        local tOk, tRes = RX.spot(variant .. "Fuse")
        if tOk and type(tRes) == "table" and tRes.ok then
            task.wait(1.2)
            ok, res = call()
        end
    end
    if ok and type(res) == "table" and res.ok then
        S.crafts = S.crafts + 1
        if res.success == false then S.craftFails = S.craftFails + 1 end
        S.lastCraft = variant .. " " .. key .. " x" .. count .. " (" .. math.floor((tonumber(res.chance) or RX.craftChance(count)) * 100 + 0.5) .. "%) -> "
            .. (res.success == false and "failed" or tostring(res.made or "ok"))
        if not silent then RX.say(S.lastCraft) end
        return true, res
    end
    local reason = ok and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
    S.lastCraft = key .. ": " .. reason
    if not silent then RX.say(S.lastCraft) end
    return false, reason, key
end

-- one visit: craft everything that is ready (Gold -> Diamond -> Rainbow), then hand the character
-- back to the farm. Returns false when there is nothing to fuse or the station is taken.
RX.runMachineBatch = function(allowWhenOff)
    if S.machineBusy or not S.alive then return false end
    if RX.stationBusy("machine") then return false end
    local _, key = RX.craftPick()
    if not key then return false end
    S.machineBusy = true
    task.spawn(function()
        -- a visit only ends when no wand has enough free copies left: a wand that fails twice
        -- is skipped for the rest of this visit instead of ending the whole visit
        local n, fails, waits, keyFails = 0, 0, 0, {}
        table.clear(RX.batchSkip)
        RX.vaultRead(true)
        while S.alive and (S.autoMachine or allowWhenOff) and n < 2000 do
            local _, k = RX.craftPick()
            if not k then break end
            RX.holdStation("machine", 6)
            local fired, reason, failedKey = RX.craft(true)
            if fired then
                n = n + 1
                fails, waits = 0, 0
            else
                local low = tostring(reason):lower()
                if low:find("slow") or low:find("wait") or low:find("busy") then
                    -- the server asked to wait: not a failure of the wand, retry after a pause
                    -- (at most 30 waits in a row so a stuck server cannot hold the visit forever)
                    waits = waits + 1
                    if waits >= 30 then break end
                else
                    fails = fails + 1
                    if failedKey then
                        keyFails[failedKey] = (keyFails[failedKey] or 0) + 1
                        if keyFails[failedKey] >= 2 then RX.batchSkip[failedKey] = true end
                    end
                    if fails >= 12 then break end
                end
                task.wait(1)
            end
            task.wait(0.45)
        end
        table.clear(RX.batchSkip)
        if n > 0 then S.lastCraft = S.lastCraft .. " | " .. n .. " this visit" end
        RX.releaseStation("machine")
        S.nextMachine = os.clock() + 5
        S.machineBusy = false
    end)
    return true
end

RX.machineTick = function()
    if not S.autoMachine or not S.alive or S.machineBusy then return end
    local now = os.clock()
    if now < S.nextMachine then return end
    if not RX.runMachineBatch(false) then S.nextMachine = now + 6 end
end

--// ===================== FISHING =====================
-- AuraFishing.Fish: "cast" (only within NEAR of the pond centre) returns {wait, speed, glow};
-- after `wait` seconds "land"(score) with score = ROUNDS (every sphere hit) lands the catch.
-- The pond cannot be fished from afar, so the loop uses the game's own "Fishing" teleport.
RX.fishInfo = nil
RX.pondDist = function()
    local info = RX.fishInfo
    local root = P.Character and P.Character:FindFirstChild("HumanoidRootPart")
    if not (info and typeof(info.CENTRE) == "Vector3" and root) then return math.huge end
    local d = root.Position - info.CENTRE
    return Vector3.new(d.X, 0, d.Z).Magnitude
end

RX.fishOnce = function()
    if not Rem.Fish then return false, "no Fish remote" end
    if not RX.fishInfo then
        local ok, info = pcall(function() return Rem.Fish:InvokeServer("info") end)
        if ok and type(info) == "table" then RX.fishInfo = info end
    end
    local near = (RX.fishInfo and tonumber(RX.fishInfo.NEAR) or 62) - 4
    if RX.pondDist() > near then
        local ok, res = RX.spot("Fishing")
        if not (ok and type(res) == "table" and res.ok) then return false, "going to the pond" end
        task.wait(1.2)
        if RX.pondDist() > near then return false, "not at the pond yet" end
    end
    local okC, cast = pcall(function() return Rem.Fish:InvokeServer("cast", false) end)
    if not okC or type(cast) ~= "table" then return false, "cast refused" end
    task.wait(math.max(0.1, (tonumber(cast.wait) or 1) + 0.12))
    local rounds = RX.fishInfo and tonumber(RX.fishInfo.ROUNDS) or 3
    local okL, land = pcall(function() return Rem.Fish:InvokeServer("land", rounds) end)
    if not okL or type(land) ~= "table" then return false, "land refused" end
    S.fishCasts = S.fishCasts + 1
    local got = {}
    for _, c in ipairs(type(land.catches) == "table" and land.catches or {}) do
        if c.aura then
            S.fishAuras = S.fishAuras + 1
            if c.new or (tonumber(c.aura) or 0) >= 3 then S.nextAuras = math.min(S.nextAuras, os.clock() + 2) end
            got[#got + 1] = "aura " .. tostring(c.aura) .. (c.new and " NEW" or "")
        else
            got[#got + 1] = "fish"
        end
    end
    S.lastFish = (#got > 0 and table.concat(got, ", ") or "nothing") .. (cast.glow and " (glow)" or "")
    return true
end

RX.fishTick = function()
    if not S.autoFish or not S.alive or S.fishBusy or S.digBusy or S.fishPotBusy then return end
    if os.clock() < S.pauseFishUntil or RX.stationBusy() then return end
    S.fishBusy = true
    task.spawn(function()
        local ok, done, why = pcall(RX.fishOnce)
        if not ok then S.lastFish = tostring(done)
        elseif not done then S.lastFish = tostring(why) end
        if not ok or not done then task.wait(1.5) end
        S.fishBusy = false
    end)
end

RX.setAutoFish = function(v)
    v = v == true
    if v == S.autoFish then return end
    S.autoFish = v
    if v then
        S.fishReturnZone = tonumber(P:GetAttribute("_Zone")) or 0
    else
        -- back to where the farm was before the pond
        local zone = tonumber(S.fishReturnZone) or 0
        if zone >= 1 then
            task.delay(1.5, function() pcall(RX.area, zone) end)
        end
    end
end

--// ===================== UPGRADES =====================
-- The Upgrades panel (UpgradeToastClient): 9 training tracks bought with
-- UI.PurchaseTrackUpgrade(key, currentLevel, 1), Wand Slots (PurchaseWandSlotUpgrade(level, 1))
-- and Inventory (PurchaseInventoryUpgrade(level, 1), gated by area). A nil cost = maxed/locked.
RX.upgradeDefs = function()
    if RX._upgrades then return RX._upgrades end
    local list = {}
    local okT, TT = pcall(function() return require(RS.Progression.TrainingTrackConfig) end)
    local okB, BC = pcall(function() return require(RS.Progression.BountyConfig) end)
    local okW, WS = pcall(function() return require(RS.Progression.WandSlotConfig) end)
    local UIf = RS:FindFirstChild("UI")
    local function track(name, def)
        if not (okT and def and UIf and UIf:FindFirstChild("PurchaseTrackUpgrade")) then return end
        list[#list + 1] = {
            name = name,
            level = function() return TT.level(P, def) end,
            cost = function() return (TT.bulk(P, def, 1)) end,
            buy = function(from) return UIf.PurchaseTrackUpgrade:InvokeServer(def.key, from, 1) end,
        }
    end
    if okT then
        track("Luck", TT.LuckUp)
        track("Loot", okB and BC.Bounty or nil)
        track("Offline Summons", TT.OfflineRunes)
        track("Lucky Break", TT.LuckyBreak)
        track("Chain Spark", TT.ChainSpark)
        track("Overcharge", TT.Overcharge)
        track("Swift Feet", TT.SwiftFeet)
        track("Respawn", TT.Respawn)
        track("Offline Gain", TT.OfflineGain)
    end
    if okW and UIf and UIf:FindFirstChild("PurchaseWandSlotUpgrade") then
        list[#list + 1] = {
            name = "Wand Slots",
            level = function() return WS.level(P) end,
            cost = function() return (WS.bulk(P, 1)) end,
            buy = function(from) return UIf.PurchaseWandSlotUpgrade:InvokeServer(from, 1) end,
        }
    end
    local Inv = MOD.Inventory
    if Inv and UIf and UIf:FindFirstChild("PurchaseInventoryUpgrade") then
        list[#list + 1] = {
            name = "Inventory",
            level = function() return Inv.upgradeLevel(P) end,
            cost = function()
                local lv = Inv.upgradeLevel(P)
                local c, area = Inv.upgradeCost(lv), Inv.upgradeArea(lv)
                if c and (tonumber(area) or 1) <= RX.areaUnlocked() then return c end
                return nil
            end,
            buy = function(from) return UIf.PurchaseInventoryUpgrade:InvokeServer(from, 1) end,
        }
    end
    RX._upgrades = list
    return list
end

-- cheapest affordable upgrade first; nil when nothing can be bought
RX.nextUpgrade = function()
    local best, bc
    for _, u in ipairs(RX.upgradeDefs()) do
        local ok, c = pcall(u.cost)
        c = ok and tonumber(c) or nil
        if c and (not bc or c < bc) then best, bc = u, c end
    end
    return best, bc
end

RX.upgradeTick = function()
    if not S.autoUpgrades or not S.alive then return end
    local now = os.clock()
    if now < S.nextUpgrade then return end
    S.nextUpgrade = now + 2.5
    local u, cost = RX.nextUpgrade()
    if not u then S.lastUpgrade = "everything maxed or locked"; return end
    if RX.ledger("Gems") < cost + (tonumber(S.upgradeReserve) or 0) then
        S.lastUpgrade = "next: " .. u.name .. " " .. RX.fmt(cost) .. " gems"
        return
    end
    local okL, from = pcall(u.level)
    local ok, res = pcall(u.buy, okL and from or 0)
    if ok and type(res) == "table" and res.ok then
        S.upgradesBought = S.upgradesBought + 1
        S.lastUpgrade = "bought " .. u.name .. " (" .. RX.fmt(cost) .. ")"
        S.nextUpgrade = now + 0.8
    else
        S.lastUpgrade = u.name .. ": " .. (ok and type(res) == "table" and tostring(res.reason or "refused") or tostring(res))
        S.nextUpgrade = now + 6
    end
end

--// ===================== AURAS =====================
-- the game's "Equip Best Auras" button: AuraFishing.Request("best"); it answers
-- "already on" when nothing better is in the bag, so calling it on a timer is harmless
RX.aurasTick = function()
    if not S.autoAuras or not S.alive or not Rem.AuraRequest then return end
    local now = os.clock()
    if now < S.nextAuras then return end
    S.nextAuras = now + 20
    task.spawn(function()
        local ok, res = pcall(function() return Rem.AuraRequest:InvokeServer("best") end)
        if ok and type(res) == "table" then
            if res.ok then
                S.auraEquips = S.auraEquips + 1
                S.lastAura = "equipped the best auras"
            else
                S.lastAura = tostring(res.reason or "no change")
            end
        end
    end)
end

--// ===================== ANTI AFK =====================
-- Roblox kicks after 20 min idle, and the game's own AFKClient sends the player to its AFK place
-- after 17 min (Players.LocalPlayer.Idled time >= 1020 -> AFKTransfer "go"). Idled first fires
-- after ~2 min without input: a VirtualUser click there resets the idle timer, so neither happens.
RX.hookAntiAfk = function()
    local okVU, VU = pcall(function() return game:GetService("VirtualUser") end)
    table.insert(S.connections, P.Idled:Connect(function()
        if not S.antiAfk or not S.alive then return end
        if okVU and VU then
            pcall(function()
                VU:CaptureController()
                VU:ClickButton2(Vector2.new())
            end)
        end
        S.antiAfkCount = S.antiAfkCount + 1
    end))
end

--// ===================== FISHING POTIONS =====================
-- AuraFishing.FishShop: POTIONS[1..7] (Common..Prismatic, "best auras" luck for fishing).
-- Buy = Shop("buy", index, FishShop.cycle(RX.serverNow())) within FishShop.RANGE (48) of the shop
-- stand next to the pond; drink = Shop("drink", index), one active at a time (FishShop.active).
-- Casting must be stopped for both, so fishing pauses between casts and resumes afterwards.
RX.FISH_SHOP_SPOT = Vector3.new(-38, 0, -2240)
-- Fishing potions share the Potions box: "fishing" in Buy Types / Keep Active, same rarities,
-- reserve and Auto Buy / Auto Use toggles as the Potion Shop.
RX.fishBuyOn = function() return S.autoBuyPotions and RX.setOf(S.potionBuyTypes).fishing == true end
RX.fishUseOn = function() return S.autoUsePotions and RX.setOf(S.potionUseTypes).fishing == true end
RX.fishPotIdle = function()
    S.fishPotBusy = true
    local t0 = os.clock()
    while S.fishBusy and os.clock() - t0 < 8 do task.wait(0.1) end
end

RX.walkToFishShop = function()
    local ch = P.Character
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    if not (root and hum) then return false end
    local function dist()
        return (Vector3.new(root.Position.X, 0, root.Position.Z) - Vector3.new(RX.FISH_SHOP_SPOT.X, 0, RX.FISH_SHOP_SPOT.Z)).Magnitude
    end
    if dist() > 150 then
        local ok, res = RX.spot("Fishing")
        if not (ok and type(res) == "table" and res.ok) then return false end
        task.wait(1.2)
    end
    -- short hop from the pond to the shop stand (same ground height; walking could get stuck)
    if dist() > 6 then
        pcall(function()
            root.AssemblyLinearVelocity = Vector3.zero
            root.CFrame = CFrame.new(RX.FISH_SHOP_SPOT.X, root.Position.Y + 0.5, RX.FISH_SHOP_SPOT.Z)
        end)
        task.wait(0.4)
    end
    return dist() <= 20
end

RX.fishPotionTick = function()
    local FS = MOD.FishShop
    if not (S.alive and FS and Rem.FishShop) or S.fishPotBusy then return end
    local buyOn, useOn = RX.fishBuyOn(), RX.fishUseOn()
    if not (buyOn or useOn) then return end
    local now = os.clock()
    if now < S.fishPotNext then return end
    S.fishPotNext = now + 5
    -- 1) keep one fishing potion running: the best owned when the current one ends
    if useOn then
        local okA, act, left = pcall(FS.active, P)
        left = okA and tonumber(left) or 0
        local exp = tonumber(tostring(P:GetAttribute("FishBoost") or ""):match(":(%d+)"))
        if exp then left = exp - RX.serverNow() end
        if not (okA and act) or left <= 0 then
            local okP, owned = pcall(FS.potions, P)
            local best
            for i = #FS.POTIONS, 1, -1 do
                if okP and type(owned) == "table" and (tonumber(owned[i]) or 0) > 0 then best = i; break end
            end
            if best then
                S.fishPotBusy = true
                task.spawn(function()
                    RX.fishPotIdle()
                    local ok, res = pcall(function() return Rem.FishShop:InvokeServer("drink", best) end)
                    if ok and type(res) == "table" and res.ok then
                        S.fishPotUsed = S.fishPotUsed + 1
                        S.lastFishPot = "using " .. tostring(FS.POTIONS[best].name)
                    else
                        local reason = ok and type(res) == "table" and tostring(res.reason or "refused") or tostring(res)
                        S.lastFishPot = "drink: " .. reason
                        local m, sec = reason:match("(%d+):(%d+) left")
                        if m then S.fishPotNext = os.clock() + tonumber(m) * 60 + tonumber(sec) + 0.5 end
                    end
                    S.fishPotBusy = false
                end)
                return
            end
        else
            S.fishPotNext = now + math.clamp(left + 0.4, 0.4, 20)
        end
    end
    -- 2) one shop visit per restock (FishShop.RESTOCK s): every selected rarity in stock that fits
    if buyOn then
        local restock = tonumber(FS.RESTOCK) or 300
        local cycle = FS.cycle(RX.serverNow())
        local untilNext = (cycle + 1) * restock - RX.serverNow()
        if cycle == S.fishPotCycle then
            -- handed over by the Potion Shop but nothing left to do here: let the farm go on
            RX.releaseStation("fishshop")
            S.fishPotNext = math.min(S.fishPotNext, now + math.clamp(untilNext + 1, 1, 20))
            return
        end
        -- queue: both shops restock together; the normal Potion Shop is visited first
        -- (up to 60 s after the restock, so a failed snapshot never blocks the fishing shop)
        local sinceRestock = RX.serverNow() - cycle * restock
        if S.autoBuyPotions and (S.potionBusy or (S.potionVisitAt < cycle * restock and sinceRestock < 60)) then
            S.fishPotNext = now + 1
            return
        end
        if RX.stationBusy("fishshop") then return end
        local rars = RX.setOf(S.potionBuyRarities)
        local reserve = tonumber(S.potionReserve) or 0
        local list = {}
        for i = #FS.POTIONS, 1, -1 do
            local def = FS.POTIONS[i]
            if rars[tostring(def.rarity)] then
                local okS, stock = pcall(FS.stock, P, def)
                local okP, price = pcall(FS.price, P, def)
                if okS and okP and (tonumber(stock) or 0) > 0 and tonumber(price) then
                    list[#list + 1] = { i = i, price = tonumber(price), stock = tonumber(stock), name = def.name }
                end
            end
        end
        local affordable = false
        for _, c in ipairs(list) do if RX.ledger("Gems") >= c.price + reserve then affordable = true end end
        if not affordable then
            RX.releaseStation("fishshop")
            S.fishPotCycle = cycle
            S.lastFishPot = #list == 0 and "nothing selected in stock" or "not enough gems"
            return
        end
        S.fishPotBusy = true
        task.spawn(function()
            RX.holdStation("fishshop", 15)
            RX.fishPotIdle()
            local bought = 0
            if RX.walkToFishShop() then
                for _, c in ipairs(list) do
                    for _ = 1, c.stock do
                        if not S.alive or RX.ledger("Gems") < c.price + reserve then break end
                        RX.holdStation("fishshop", 6)
                        local ok, res = pcall(function() return Rem.FishShop:InvokeServer("buy", c.i, FS.cycle(RX.serverNow())) end)
                        if ok and type(res) == "table" and res.ok then
                            bought = bought + 1
                            S.fishPotBought = S.fishPotBought + 1
                            S.lastFishPot = "bought " .. tostring(c.name)
                        else
                            S.lastFishPot = tostring(c.name) .. ": " .. (ok and type(res) == "table" and tostring(res.reason or "refused") or tostring(res))
                            break
                        end
                        task.wait(0.3)
                    end
                end
            else
                S.lastFishPot = "could not reach the fishing shop"
            end
            S.fishPotCycle = cycle
            RX.releaseStation("fishshop")
            S.fishPotBusy = false
            S.fishPotNext = 0
        end)
    end
end

--// ===================== DIG SITE =====================
-- DigSite.Dig: "start" (at the dig spot, uses a charge) -> token; "finish"(token, {perfects,
-- misses}) gives the item; charges recharge (finish returns nextAt, an RX.serverNow()).
RX.digTick = function()
    if not S.autoDig or not S.alive or S.digBusy or not Rem.Dig then return end
    if RX.serverNow() < (tonumber(S.digNextAt) or 0) then return end
    S.digBusy = true
    task.spawn(function()
        local ok, err = pcall(function()
            while S.fishBusy do task.wait(0.1) end
            if RX.stationBusy("dig") then S.digNextAt = RX.serverNow() + 5; return end
            RX.holdStation("dig", 9)
            local okS, st = pcall(function() return Rem.Dig:InvokeServer("start") end)
            if not (okS and type(st) == "table" and st.ok) then
                local reason = okS and type(st) == "table" and tostring(st.reason or st.message or "") or ""
                if reason:lower():find("dig") or reason:lower():find("stand") or reason:lower():find("site") or reason == "" then
                    local tOk, tRes = RX.spot("Dig")
                    if tOk and type(tRes) == "table" and tRes.ok then
                        task.wait(1.2)
                        okS, st = pcall(function() return Rem.Dig:InvokeServer("start") end)
                    end
                end
            end
            if not (okS and type(st) == "table" and st.ok) then
                S.lastDig = okS and type(st) == "table" and tostring(st.reason or st.message or "no charge") or "start failed"
                S.digNextAt = RX.serverNow() + 30
                return
            end
            task.wait(3.2)
            local okF, fin = pcall(function() return Rem.Dig:InvokeServer("finish", st.token, { perfects = 3, misses = 0 }) end)
            if okF and type(fin) == "table" and fin.ok then
                S.digs = S.digs + 1
                local it = type(fin.item) == "table" and fin.item or {}
                S.lastDig = tostring(it.name or it.id or "item") .. " (" .. tostring(it.stars or "?") .. "*)"
                local charges = tonumber(fin.charges) or 0
                S.digNextAt = charges > 0 and 0 or (tonumber(fin.nextAt) or (RX.serverNow() + 60))
            else
                S.lastDig = okF and type(fin) == "table" and tostring(fin.reason or "finish refused") or "finish failed"
                S.digNextAt = RX.serverNow() + 20
            end
        end)
        if not ok then S.lastDig = tostring(err) end
        RX.releaseStation("dig")
        S.digBusy = false
    end)
end

--// ===================== ENCHANT =====================
-- Enchanting Station (Wands.Enchant): "state"(target) -> {rec = {slot1, slot2, openSlots, rolls},
-- cost, spins, uid, key} and "roll"(target, slot) -> {result, rec, cost, spins, uid, unlocked}.
-- target = {slot = n} for an equipped wand or {key, spec = "lv:xp~uid"} for an inventory copy.
-- Enchants.LIST: commons come in levels I/II/III (60/30/10%), rares/secrets have no level.
-- Slot 2 starts locked and opens with SLOT2 (2%) chance on any roll; cost grows STEP (5%) per
-- roll on that wand. Paid with free spins first, then Gems; only next to the station.
RX.ENCH_ICONS = {
    Lucky = "rbxassetid://113631597866800", Shiny = "rbxassetid://102086476942876",
    Tinker = "rbxassetid://71119583549006", GemFinder = "rbxassetid://127846119525614",
    Scavenger = "rbxassetid://127370177965863", EssenceFlow = "rbxassetid://105197237817122",
    Bargain = "rbxassetid://78820094862071", Jackpot = "rbxassetid://129573369591690",
    FourLeaf = "rbxassetid://138505500049305", Midas = "rbxassetid://73720257559846",
    Alchemy = "rbxassetid://75406257729070", SecretHunter = "rbxassetid://120616874398351",
    CelestialBond = "rbxassetid://92850324222653", TwinStar = "rbxassetid://109454579830110",
    PrismaticSurge = "rbxassetid://71816466785352",
}
RX.ENCH_PLANS = { "Slot 1", "Slot 2", "Slot 1 then 2" }
RX.enchWandMap = {}
RX.enchTargetMap = {}

-- "Lucky II+" = Lucky at level II or III; "Jackpot (rare)" = Jackpot
RX.enchantTargetOptions = function()
    local E = MOD.Enchants
    local vals, images = {}, {}
    table.clear(RX.enchTargetMap)
    if not (E and type(E.LIST) == "table") then return vals, images end
    local roman = E.ROMAN or { "I", "II", "III" }
    for _, d in ipairs(E.LIST) do
        if d.kind == "common" then
            for l = 1, 3 do
                local label = d.name .. " " .. roman[l] .. (l < 3 and "+" or "")
                vals[#vals + 1] = label
                images[label] = RX.ENCH_ICONS[d.id]
                RX.enchTargetMap[label] = { id = d.id, min = l }
            end
        else
            local label = d.name .. " (" .. tostring(d.kind) .. ")"
            vals[#vals + 1] = label
            images[label] = RX.ENCH_ICONS[d.id]
            RX.enchTargetMap[label] = { id = d.id, min = 1 }
        end
    end
    return vals, images
end

RX.enchantDef = function(text)
    local E = MOD.Enchants
    if not E then return nil end
    local id, lvl = E.parse(text)
    return id and E.BY_ID[id], lvl
end

RX.enchantTitle = function(text)
    local E = MOD.Enchants
    if not E or not text or text == "" then return "empty" end
    local ok, t = pcall(E.title, text)
    return ok and t or tostring(text)
end

RX.enchantTone = function(text)
    local def = RX.enchantDef(text)
    if not def then return "Muted" end
    if def.kind == "secret" then return "Gold" end
    if def.kind == "rare" then return "Warning" end
    return "Neutral"
end

RX.enchantMatches = function(text, labels)
    local def, lvl = RX.enchantDef(text)
    if not def or type(labels) ~= "table" then return false end
    for _, label in ipairs(labels) do
        local t = RX.enchTargetMap[label]
        if t and t.id == def.id and (lvl or 1) >= t.min then return true end
    end
    return false
end

-- chance that one roll lands on any selected target (Enchants.chance per id / level)
RX.enchantChance = function(labels)
    local E = MOD.Enchants
    if not E or type(labels) ~= "table" then return 0 end
    local minOf = {}
    for _, label in ipairs(labels) do
        local t = RX.enchTargetMap[label]
        if t and (not minOf[t.id] or t.min < minOf[t.id]) then minOf[t.id] = t.min end
    end
    local p = 0
    for id, min in pairs(minOf) do
        local def = E.BY_ID[id]
        if def and def.kind == "common" then
            for l = min, 3 do p = p + (tonumber(E.chance(id, l)) or 0) end
        elseif def then
            p = p + (tonumber(E.chance(id)) or 0)
        end
    end
    return math.clamp(p, 0, 1)
end

-- Gems for the next n rolls on a wand whose next roll costs `cost` after `rolls` rolls
RX.enchantEstimate = function(cost, rolls, n)
    local E = MOD.Enchants
    local step = E and tonumber(E.STEP) or 0.05
    cost, rolls, n = tonumber(cost) or 0, tonumber(rolls) or 0, math.max(0, math.floor(tonumber(n) or 0))
    local base = cost / (1 + step * rolls)
    return base * n * (1 + step * (rolls + (n - 1) / 2))
end

RX.wandName = function(key)
    local def = MOD.WandDefs and MOD.WandDefs.ById and MOD.WandDefs.ById[key]
    return def and def.name or tostring(key)
end

RX.enchantRec = function(uid)
    if not (uid and MOD.Enchants) then return nil end
    local ok, rec = pcall(MOD.Enchants.of, P, uid)
    return ok and type(rec) == "table" and rec or nil
end

-- Equipped wands first, then every enchanted inventory copy, then the best plain copies
-- (one per wand, top 25 by WandDefs order). Labels are unique: "S1" / "#uid" suffixes.
RX.enchantWandList = function()
    local list = {}
    local WL = MOD.WandLevels
    if not WL then return list end
    local okE, eq = pcall(WL.equipped, P)
    eq = okE and type(eq) == "table" and eq or {}
    local slot = 0
    for _, key in ipairs(string.split(tostring(P:GetAttribute("WandDrones") or ""), ",")) do
        if key ~= "" then
            slot = slot + 1
            local v = eq[slot] or {}
            list[#list + 1] = { id = "slot:" .. slot, slot = slot, key = key, lv = v.lv or 1, xp = v.xp or 0, uid = v.uid }
        end
    end
    local okI, inv = pcall(WL.inventoryCopies, P)
    local plain, seen = {}, {}
    if okI and type(inv) == "table" then
        for _, c in pairs(inv) do
            local rec = c.uid and RX.enchantRec(c.uid)
            local enchanted = rec and ((rec[1] or "") ~= "" or (rec[2] or "") ~= "" or (tonumber(rec[3]) or 1) > 1)
            local e = { id = c.uid and ("uid:" .. c.uid) or ("key:" .. tostring(c.key)), key = c.key, lv = c.lv or 1, xp = c.xp or 0, uid = c.uid }
            if enchanted then
                list[#list + 1] = e
            elseif not seen[c.key] then
                seen[c.key] = true
                plain[#plain + 1] = e
            end
        end
    end
    local function order(k)
        local def = MOD.WandDefs and MOD.WandDefs.ById and MOD.WandDefs.ById[k]
        return def and tonumber(def.order) or 0
    end
    table.sort(plain, function(a, b) return order(a.key) > order(b.key) end)
    for i = 1, math.min(25, #plain) do list[#list + 1] = plain[i] end
    for _, e in ipairs(list) do
        local rec = RX.enchantRec(e.uid) or {}
        local ench = RX.enchantTitle(rec[1])
        if (tonumber(rec[3]) or 1) >= 2 then ench = ench .. " / " .. RX.enchantTitle(rec[2]) end
        local tag = e.slot and ("S" .. e.slot) or ("#" .. tostring(e.uid or e.key):sub(1, 4))
        e.label = string.format("%s  %s  Lv%s  [%s]", tag, RX.wandName(e.key), tostring(e.lv), ench)
    end
    return list
end

RX.refreshEnchantWands = function()
    local list = RX.offThread(RX.enchantWandList) or {}
    local vals = {}
    table.clear(RX.enchWandMap)
    local current
    for _, e in ipairs(list) do
        vals[#vals + 1] = e.label
        RX.enchWandMap[e.label] = e.id
        if e.id == S.enchantWand then current = e.label end
    end
    local dd = ui.enchantWandDropdown
    if dd then
        pcall(function() dd:SetValues(vals) end)
        if current then pcall(function() dd:SetValue(current) end) end
    end
    S.enchantListAt = os.clock()
    return list
end

-- the selected wand right now (equipped slot or inventory copy by uid) and its station target
RX.enchantResolve = function()
    local id = tostring(S.enchantWand or "")
    local WL = MOD.WandLevels
    if id == "" or not WL then return nil end
    local slotNo = tonumber(id:match("^slot:(%d+)$"))
    if slotNo then
        local keys = string.split(tostring(P:GetAttribute("WandDrones") or ""), ",")
        local okE, eq = pcall(WL.equipped, P)
        local v = okE and type(eq) == "table" and eq[slotNo] or {}
        if not keys[slotNo] or keys[slotNo] == "" then return nil end
        return { key = keys[slotNo], lv = v.lv or 1, uid = v.uid, slot = slotNo, target = { slot = slotNo } }
    end
    local okI, inv = pcall(WL.inventoryCopies, P)
    if not (okI and type(inv) == "table") then return nil end
    local uid, key = id:match("^uid:(.+)$"), id:match("^key:(.+)$")
    for _, c in pairs(inv) do
        if (uid and c.uid == uid) or (key and not uid and c.key == key) then
            local spec = tostring(c.lv or 1) .. ":" .. math.floor(tonumber(c.xp) or 0) .. (c.uid and ("~" .. c.uid) or "")
            return { key = c.key, lv = c.lv or 1, uid = c.uid, target = { key = c.key, spec = spec } }
        end
    end
    return nil
end

-- which slot to roll next, or nil + the reason the plan is idle
RX.enchantDecide = function(rec)
    local slots = tonumber(rec[3]) or 1
    local plan = S.enchantPlan
    local hit1 = RX.enchantMatches(rec[1], S.enchantTargets1)
    local hit2 = slots >= 2 and RX.enchantMatches(rec[2], S.enchantTargets2)
    local slot, phase
    if S.enchantUnlock and slots < 2 then
        slot, phase = 1, "unlocking slot 2 (2%/roll)"
    elseif plan == "Slot 2" then
        if slots < 2 then return nil, "slot 2 locked: turn on Unlock Slot 2"
        elseif hit2 then return nil, "done: slot 2 hit" end
        slot = 2
    elseif plan == "Slot 1 then 2" then
        if not hit1 then slot = 1
        elseif slots < 2 then return nil, "slot 1 done; slot 2 locked"
        elseif not hit2 then slot = 2
        else return nil, "done: both slots hit" end
    else
        if hit1 then return nil, "done: slot 1 hit" end
        slot = 1
    end
    local labels = slot == 1 and S.enchantTargets1 or S.enchantTargets2
    if not phase then
        if type(labels) ~= "table" or #labels == 0 then return nil, "pick Slot " .. slot .. " targets" end
        phase = "rolling slot " .. slot
    end
    -- never throw away a protected enchant that is not one of the targets
    local def = RX.enchantDef(rec[slot])
    if def and RX.setOf(S.enchantProtect)[def.kind == "secret" and "Secret" or def.kind == "rare" and "Rare" or ""]
        and not RX.enchantMatches(rec[slot], labels) then
        return nil, "slot " .. slot .. " protected (" .. tostring(def.name) .. ")"
    end
    return slot, phase
end

RX.enchantRollOnce = function(w, slot, view)
    local okR, res = pcall(function() return Rem.Enchant:InvokeServer("roll", w.target, slot) end)
    if not (okR and type(res) == "table" and res.ok) then
        S.lastEnchant = okR and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
        return false
    end
    local paid = (tonumber(view.spins) or 0) <= 0 and (tonumber(view.cost) or 0) or 0
    S.enchants = S.enchants + 1
    S.enchantSession = S.enchantSession + 1
    S.enchantGoalRolls = S.enchantGoalRolls + 1
    S.enchantSpent = S.enchantSpent + paid
    if res.uid and not w.slot then S.enchantWand = "uid:" .. tostring(res.uid) end
    local labels = slot == 1 and S.enchantTargets1 or S.enchantTargets2
    local hit = RX.enchantMatches(res.result, labels)
    local def, lvl = RX.enchantDef(res.result)
    local title = RX.enchantTitle(res.result)
    S.lastEnchant = "slot " .. slot .. ": " .. title .. (res.unlocked and "  +SLOT 2 UNLOCKED" or "")
    if hit then S.enchantHits = S.enchantHits + 1 end
    if hit or res.unlocked or (def and def.kind ~= "common") or lvl == 3 then
        table.insert(S.enchantHistory, 1, {
            Name = (res.unlocked and "Slot 2 unlocked" or title),
            Value = (hit and "target  " or "") .. "#" .. S.enchants,
            Tone = res.unlocked and "Success" or hit and "Success" or RX.enchantTone(res.result),
        })
        while #S.enchantHistory > 8 do table.remove(S.enchantHistory) end
    end
    if hit or res.unlocked then S.enchantGoalRolls = 0 end
    view.rec, view.cost, view.spins = res.rec or view.rec, res.cost or view.cost, res.spins or view.spins
    return true
end

RX.enchantPaint = function()
    local E = MOD.Enchants
    local w = RX.enchantResolve()
    local view = S.enchantView
    local rec = (w and RX.enchantRec(w.uid)) or (view and view.rec) or {}
    local slots = tonumber(rec[3]) or 1
    ui.eTiles:Set("rolls", tostring(S.enchants))
    ui.eTiles:Set("spent", RX.fmt(S.enchantSpent))
    ui.eTiles:Set("hits", tostring(S.enchantHits), S.enchantHits > 0 and "Success" or nil)
    ui.eTarget:SetValue(w and (RX.wandName(w.key) .. "  Lv" .. tostring(w.lv)) or "none selected")
    ui.eSlot1:SetValue(RX.enchantTitle(rec[1]), RX.enchantTone(rec[1]))
    if slots >= 2 then ui.eSlot2:SetValue(RX.enchantTitle(rec[2]), RX.enchantTone(rec[2])) else ui.eSlot2:SetValue("locked", "Muted") end
    if view and w and view.key == w.key then
        local spins = tonumber(view.spins) or 0
        ui.eCost:SetValue(spins > 0 and ("free (" .. spins .. " spins)") or (RX.fmt(view.cost) .. " Gems  ·  roll #" .. tostring((tonumber(rec[4]) or 0) + 1)))
    else
        ui.eCost:SetValue("shown at the station  ·  " .. tostring(tonumber(rec[4]) or 0) .. " rolls")
    end
    local slot, phase = RX.enchantDecide(rec)
    local p, title = 0, "Goal"
    if slot and S.enchantUnlock and slots < 2 then
        p, title = tonumber(E and E.SLOT2) or 0.02, "Unlock slot 2"
    elseif slot then
        p, title = RX.enchantChance(slot == 1 and S.enchantTargets1 or S.enchantTargets2), "Slot " .. slot .. " target"
    end
    local expected = p > 0 and math.ceil(1 / p) or 0
    if p > 0 then
        ui.eChance:SetValue(string.format("%.2f%%  ·  ~%d rolls", p * 100, expected))
        ui.eEstimate:SetValue(view and view.key == (w and w.key) and (RX.fmt(RX.enchantEstimate(view.cost, rec[4], expected)) .. " Gems") or "—")
        ui.eGoal:Set(title, math.min(S.enchantGoalRolls, expected), expected, S.enchantGoalRolls .. "/" .. expected)
    else
        ui.eChance:SetValue("—")
        ui.eEstimate:SetValue("—")
        ui.eGoal:Set(phase and phase:sub(1, 1):upper() .. phase:sub(2) or "Goal", nil, nil)
    end
    ui.ePhase:SetValue(S.autoEnchant and (S.enchantPhase ~= "" and S.enchantPhase or "starting") or ("off  ·  " .. tostring(phase)))
    ui.eLast:SetValue(S.lastEnchant ~= "" and S.lastEnchant or "—")
    ui.eHistory:SetItems(S.enchantHistory)
    if os.clock() - (S.enchantListAt or 0) > 60 then task.spawn(RX.refreshEnchantWands) end
end

RX.enchantTick = function()
    if not S.autoEnchant or not S.alive or not Rem.Enchant then return end
    local now = os.clock()
    if now < S.nextEnchant or S.enchantBusy then return end
    if RX.stationBusy("enchant") then return end
    local w = RX.enchantResolve()
    if not w then S.enchantPhase = "select a wand"; S.nextEnchant = now + 3; return end
    if w.uid and RX.teamUids()[w.uid] and not S.enchantAllowTeam then
        S.enchantPhase = "protected: this wand is in a preset / equipped (turn on Allow Preset Wands)"
        S.nextEnchant = now + 5
        return
    end
    local okS, st = pcall(function() return Rem.Enchant:InvokeServer("state", w.target) end)
    if not okS or type(st) ~= "table" or not st.ok then
        local reason = okS and type(st) == "table" and tostring(st.reason or "") or tostring(st)
        if reason:lower():find("station") or reason:lower():find("stand") then
            RX.holdStation("enchant", 6)
            S.enchantPhase = "going to the station"
            local tOk, tRes = RX.spot("Enchanting")
            S.nextEnchant = now + ((tOk and type(tRes) == "table" and tRes.ok) and 1.2 or 3)
        else
            S.enchantPhase = reason ~= "" and reason or "state failed"
            S.nextEnchant = now + 3
        end
        return
    end
    local view = { rec = st.rec or {}, cost = st.cost, spins = st.spins, key = st.key }
    S.enchantView = view
    local slot, phase = RX.enchantDecide(view.rec)
    S.enchantPhase = phase
    if not slot then
        RX.releaseStation("enchant")
        S.nextEnchant = now + 5
        return
    end
    local maxRolls = tonumber(S.enchantMaxRolls) or 0
    if maxRolls > 0 and S.enchantSession >= maxRolls then
        S.enchantPhase = "roll limit reached (" .. maxRolls .. ")"
        RX.releaseStation("enchant")
        S.nextEnchant = now + 5
        return
    end
    local cost = tonumber(view.cost) or 0
    if (tonumber(view.spins) or 0) <= 0 then
        local maxCost = tonumber(S.enchantMaxCost) or 0
        if maxCost > 0 and cost > maxCost then
            S.enchantPhase = "next roll " .. RX.fmt(cost) .. " > max cost"
            RX.releaseStation("enchant")
            S.nextEnchant = now + 10
            return
        end
        if RX.ledger("Gems") < cost + (tonumber(S.enchantReserve) or 0) then
            S.enchantPhase = "need " .. RX.fmt(cost) .. " Gems (+ reserve)"
            RX.releaseStation("enchant")
            S.nextEnchant = now + 15
            return
        end
    end
    S.enchantBusy = true
    RX.holdStation("enchant", 4)
    local ok = RX.enchantRollOnce(w, slot, view)
    S.enchantBusy = false
    S.nextEnchant = os.clock() + (ok and 0.4 or 3)
end

--// ===================== ENCHANT HUNT =====================
-- Auto Hunt rolls cheap copies of one base wand (every tier) for a fixed plan of enchants.
-- A roll costs BASE_COST * wandMult * (1 + STEP * rolls) and the roll count belongs to the copy,
-- so a copy is left once its next roll reaches Next Copy At and the cheapest other copy is used.
-- A copy keeps a plan enchant once it is counted; it is locked (SetLocked by uid) when it is
-- finished. Enchanted copies are already out of sell/fuse (Enchants.protectedCount); on top of
-- that, while the hunt is on the base wand never goes into a machine and Sell Duplicates is held,
-- so the plain copies of the roll pool are not fused or sold either.
-- Low on Gems: the Farm preset is worn and the farm runs in the last area until Resume At.
RX.HUNT_PLAN = {
    { id = "CelestialBond", n = 1 },
    { id = "SecretHunter", n = 3 },
    { id = "TwinStar", n = 3 },
    { id = "Lucky", lvl = 3, n = 3 },
    { id = "FourLeaf", n = 1 },
    { id = "PrismaticSurge", n = 1 },
}
-- "Bond Wand" goal: just ONE copy of the base wand with Secret Hunter + Lucky III in the bag,
-- to replace an off-base wand in the team (Celestial Bond counts only same-base wands). Equipped
-- copies and other wands are not counted for it, and the team preset is left alone.
RX.HUNT_GOALS = { "Full Team (12)", "Bond Wand: Secret Hunter + Lucky III" }
RX.HUNT_PLAN_BOND = {
    { id = "SecretHunter", n = 1 },
    { id = "Lucky", lvl = 3, n = 1 },
}
RX.huntBondGoal = function() return S.huntGoal == RX.HUNT_GOALS[2] end
RX.huntPlan = function() return RX.huntBondGoal() and RX.HUNT_PLAN_BOND or RX.HUNT_PLAN end
RX.PRESET_NAMES = { "Preset 1", "Preset 2", "Preset 3", "Preset 4", "Preset 5" }

RX.huntPlanKey = function(text)
    local def, lvl = RX.enchantDef(text)
    if not def then return nil end
    for _, p in ipairs(RX.huntPlan()) do
        if p.id == def.id and (lvl or 1) >= (p.lvl or 1) then return p.id end
    end
    return nil
end

RX.huntPlanName = function(p)
    local def = MOD.Enchants and MOD.Enchants.BY_ID and MOD.Enchants.BY_ID[p.id]
    return (def and def.name or p.id) .. (p.lvl == 3 and " III" or "")
end

RX.huntBaseOf = function(key)
    local T = MOD.Tiers
    if T and type(T.parse) == "function" then
        local ok, base = pcall(T.parse, key)
        if ok and base then return tostring(base) end
    end
    return (tostring(key):gsub("_%a+$", ""))
end

-- a rare/secret enchant that is not something the plan still needs (Never Replace applies)
RX.huntProtected = function(text, need)
    local def = RX.enchantDef(text)
    if not def or def.kind == "common" then return false end
    local id = RX.huntPlanKey(text)
    if id and (need[id] or 0) > 0 then return false end
    local set = RX.setOf(S.enchantProtect)
    return (def.kind == "secret" and set.Secret == true) or (def.kind == "rare" and set.Rare == true)
end

-- every copy of the hunt base: {key, uid, lv, xp, rec, slots, rolls, cost, equipped}
RX.huntCopies = function()
    local out, seen = {}, {}
    local WL, E, D = MOD.WandLevels, MOD.Enchants, MOD.WandDefs
    if not (WL and E and D and D.ById) then return out end
    local base = tostring(S.huntBase or "")
    local function add(c, equipped)
        if not (c and c.uid and c.key) or seen[c.uid] or RX.huntBaseOf(c.key) ~= base then return end
        seen[c.uid] = true
        local rec = RX.enchantRec(c.uid) or {}
        local rolls = tonumber(rec[4]) or 0
        local okC, cost = pcall(E.cost, rolls, D.ById[c.key])
        out[#out + 1] = {
            key = c.key, uid = c.uid, lv = c.lv or 1, xp = c.xp or 0, rec = rec,
            slots = tonumber(rec[3]) or 1, rolls = rolls, cost = okC and tonumber(cost) or math.huge, equipped = equipped,
        }
    end
    local okE, eq = pcall(WL.equipped, P)
    local keys = string.split(tostring(P:GetAttribute("WandDrones") or ""), ",")
    if okE and type(eq) == "table" then
        for i, v in ipairs(eq) do
            if type(v) == "table" then add({ key = keys[i], uid = v.uid, lv = v.lv, xp = v.xp }, true) end
        end
    end
    local okI, inv = pcall(WL.inventoryCopies, P)
    if okI and type(inv) == "table" then
        for _, c in pairs(inv) do add(c, false) end
    end
    return out
end

RX.huntNeedLeft = function(need)
    local t = 0
    for _, v in pairs(need) do t = t + math.max(0, v) end
    return t
end

RX.huntCap = function()
    return math.max(0, tonumber(S.huntMaxCost) or 0)
end

-- Finished wands only count as a pair: both slots open, two different plan enchants. The plan
-- fills 6 wands x 2 slots, so a pair is only taken if what is left can still be split into
-- pairs of different enchants (sum = 2 x wands left, no enchant needed more than wands left).
RX.huntFeasible = function(need, wandsLeft)
    local sum, max = 0, 0
    for _, v in pairs(need) do
        if v < 0 then return false end
        sum = sum + v
        if v > max then max = v end
    end
    return sum == 2 * wandsLeft and max <= wandsLeft
end

RX.huntWandsLeft = function(need)
    return math.floor(RX.huntNeedLeft(need) / 2)
end

-- can `a` go in one slot of a new wand (some different b must still fit the other slot)?
RX.huntFirstOk = function(need, a)
    if not a or (need[a] or 0) <= 0 then return false end
    local w = RX.huntWandsLeft(need)
    for b, v in pairs(need) do
        if b ~= a and v > 0 then
            local t = table.clone(need)
            t[a], t[b] = t[a] - 1, t[b] - 1
            if RX.huntFeasible(t, w - 1) then return true end
        end
    end
    return false
end

-- can `b` complete a wand that already holds `a` (not yet taken from need)?
RX.huntPairOk = function(need, a, b)
    if not (a and b) or a == b or (need[a] or 0) <= 0 or (need[b] or 0) <= 0 then return false end
    local t = table.clone(need)
    t[a], t[b] = t[a] - 1, t[b] - 1
    return RX.huntFeasible(t, RX.huntWandsLeft(need) - 1)
end

-- Finished pairs on OTHER wands also count (never rolled): the equipped wands and the ones
-- saved in the Hunt Team preset, e.g. a Diamond Infinite Ascension with Secret Hunter + Lucky III.
-- A preset entry only counts while that copy still exists (its uid is in WandStacks).
RX.huntExtras = function()
    local out, seen = {}, {}
    local base = tostring(S.huntBase or "")
    local function add(key, uid, equipped)
        if not (key and uid) or seen[uid] or RX.huntBaseOf(key) == base then return end
        seen[uid] = true
        local rec = RX.enchantRec(uid) or {}
        out[#out + 1] = { key = key, uid = uid, rec = rec, slots = tonumber(rec[3]) or 1, rolls = tonumber(rec[4]) or 0,
            cost = math.huge, equipped = equipped, extra = true }
    end
    local WL = MOD.WandLevels
    if WL then
        local okE, eq = pcall(WL.equipped, P)
        local keys = string.split(tostring(P:GetAttribute("WandDrones") or ""), ",")
        if okE and type(eq) == "table" then
            for i, v in ipairs(eq) do if type(v) == "table" then add(keys[i], v.uid, true) end end
        end
    end
    local team = S.presets and S.presets[S.huntTeamPreset]
    local stacks = tostring(P:GetAttribute("WandStacks") or "")
    if type(team) == "table" then
        for _, t in ipairs(team) do
            if t.uid and stacks:find(tostring(t.uid), 1, true) then add(t.key, t.uid, false) end
        end
    end
    return out
end

-- finished pairs (c.counted = {id = slot}) and what the plan still needs
RX.huntTally = function(copies)
    local need = {}
    for _, p in ipairs(RX.huntPlan()) do need[p.id] = p.n end
    local kept = RX.setOf(S.huntKeep)
    local cands = {}
    local all = {}
    local bond = RX.huntBondGoal()
    for _, c in ipairs(copies) do
        if not (bond and c.equipped) then all[#all + 1] = c end
    end
    if not bond then
        for _, x in ipairs(RX.huntExtras()) do all[#all + 1] = x end
    end
    for _, c in ipairs(all) do
        c.counted, c.nCounted = nil, 0
        if c.slots >= 2 then
            local a, b = RX.huntPlanKey(c.rec[1]), RX.huntPlanKey(c.rec[2])
            if a and b and a ~= b then
                c.pair = { a, b }
                cands[#cands + 1] = c
            end
        end
    end
    table.sort(cands, function(x, y)
        local kx = (x.extra and 2) or (kept[x.uid] and 1) or 0
        local ky = (y.extra and 2) or (kept[y.uid] and 1) or 0
        if kx ~= ky then return kx > ky end
        return tostring(x.uid) < tostring(y.uid)
    end)
    local keepers = {}
    for _, c in ipairs(cands) do
        if RX.huntPairOk(need, c.pair[1], c.pair[2]) then
            need[c.pair[1]] = need[c.pair[1]] - 1
            need[c.pair[2]] = need[c.pair[2]] - 1
            c.counted, c.nCounted = { [c.pair[1]] = 1, [c.pair[2]] = 2 }, 2
            keepers[#keepers + 1] = c
        end
    end
    return keepers, need
end

-- A copy with slot 2 OPEN holding a SECRET the plan still needs is never dropped: no Next Copy
-- At limit for it (Gems are spent until its pair is found) and it is padlocked so nothing can
-- sell or fuse it. With slot 2 still closed a secret in slot 1 is worthless: slot 1 keeps being
-- rolled until slot 2 opens (2% per roll), like any other copy.
RX.holdNoLock = false
RX.huntSecretHold = function(c, need)
    if c.extra or c.equipped or c.slots < 2 then return false end
    for i = 1, 2 do
        local d = RX.enchantDef(c.rec[i])
        local id = RX.huntPlanKey(c.rec[i])
        if d and d.kind == "secret" and id and (need[id] or 0) > 0 then return true, i end
    end
    return false
end

-- what to roll on copy c: slot, why  (nil = c cannot be used)
-- Hard rule on top of the plan logic: once slot 2 is open, a slot holding a secret is never rolled.
RX.huntPlanFor = function(c, need)
    local slot, why = RX.huntPlanForRaw(c, need)
    if slot and c.slots >= 2 then
        local d = RX.enchantDef(c.rec[slot])
        if d and d.kind == "secret" then return nil end
    end
    return slot, why
end
RX.huntPlanForRaw = function(c, need)
    if c.equipped then return nil end
    if RX.teamUids()[c.uid] then return nil end
    if c.slots < 2 then
        local d1 = RX.enchantDef(c.rec[1])
        local id1 = RX.huntPlanKey(c.rec[1])
        -- a needed secret in slot 1 does not stop the slot 2 opening
        if not (d1 and d1.kind == "secret" and id1 and (need[id1] or 0) > 0) and RX.huntProtected(c.rec[1], need) then return nil end
        return 1, "opening slot 2 (2%/roll)"
    end
    local hold, hs = RX.huntSecretHold(c, need)
    if hold then
        -- only the other slot is ever rolled: the needed secret stays
        local other = hs == 1 and 2 or 1
        if RX.huntProtected(c.rec[other], need) then return nil end
        return other, "slot " .. other .. " (keeping " .. RX.enchantTitle(c.rec[hs]) .. ")"
    end
    local a, b = RX.huntPlanKey(c.rec[1]), RX.huntPlanKey(c.rec[2])
    local okA, okB = RX.huntFirstOk(need, a), RX.huntFirstOk(need, b)
    if okA and not RX.huntProtected(c.rec[2], need) then return 2, "slot 2 (slot 1: " .. RX.enchantTitle(c.rec[1]) .. ")" end
    if okB and not RX.huntProtected(c.rec[1], need) then return 1, "slot 1 (slot 2: " .. RX.enchantTitle(c.rec[2]) .. ")" end
    if not RX.huntProtected(c.rec[1], need) then return 1, "slot 1" end
    if not RX.huntProtected(c.rec[2], need) then return 2, "slot 2" end
    return nil
end

-- one copy at a time: the focus copy is rolled until it is a finished pair (or reaches the
-- cost limit); only then the next one is picked: half-done copies first, then copies with
-- slot 2 already open, then the cheapest fresh copy.
RX.huntPick = function(copies, keepers, need)
    local cap = RX.huntCap()
    local function cheap(c)
        if RX.huntSecretHold(c, need) then return true end
        return (cap <= 0 or c.cost < cap) and not S.huntSkip[c.uid]
    end
    local isKeeper = {}
    for _, k in ipairs(keepers) do isKeeper[k.uid] = true end
    if S.huntFocus and S.huntFocus ~= "" then
        for _, c in ipairs(copies) do
            if c.uid == S.huntFocus then
                if not isKeeper[c.uid] and cheap(c) then
                    local slot, why = RX.huntPlanFor(c, need)
                    if slot then return c, slot, why end
                end
                break
            end
        end
        S.huntFocus = ""
    end
    local best, bestRank
    for _, c in ipairs(copies) do
        if not isKeeper[c.uid] and cheap(c) then
            local slot, why = RX.huntPlanFor(c, need)
            if slot then
                local half = c.slots >= 2 and (RX.huntFirstOk(need, RX.huntPlanKey(c.rec[1])) or RX.huntFirstOk(need, RX.huntPlanKey(c.rec[2])))
                local rank = half and 0 or (c.slots >= 2 and 1 or 2)
                if RX.huntSecretHold(c, need) then rank = -1 end
                if not best or rank < bestRank or (rank == bestRank and c.cost < best.c.cost) then
                    best, bestRank = { c = c, slot = slot, why = why }, rank
                end
            end
        end
    end
    if best then
        S.huntFocus = best.c.uid
        RX.savePrefs()
        RX.huntLog("New copy", RX.wandName(best.c.key) .. " #" .. tostring(best.c.uid):sub(1, 4), "Muted")
        return best.c, best.slot, best.why
    end
    return nil, nil, "no copy under Next Copy At"
end

-- lock every finished pair
RX.huntLockFinished = function(keepers, need)
    if not Rem.SetLocked then return end
    local Inv = MOD.Inventory
    for _, k in ipairs(keepers) do
        local okL, isL = pcall(function() return Inv.isLocked(P, k.key, k.uid) end)
        if okL and isL == true then
            if not table.find(S.huntKeep, k.uid) then table.insert(S.huntKeep, k.uid); RX.savePrefs() end
        elseif os.clock() > (S.huntLockTry[k.uid] or 0) then
            S.huntLockTry[k.uid] = os.clock() + 15
            local ok, res = pcall(function() return Rem.SetLocked:InvokeServer(k.key, true, k.uid) end)
            if ok and type(res) == "table" and res.locked ~= false and res.ok ~= false then
                if not table.find(S.huntKeep, k.uid) then table.insert(S.huntKeep, k.uid) end
                S.huntLocks = S.huntLocks + 1
                RX.huntLog("Locked " .. RX.wandName(k.key), RX.enchantTitle(k.rec[1]) .. " + " .. RX.enchantTitle(k.rec[2]), "Success")
                if S.huntFocus == k.uid then S.huntFocus = "" end
                RX.savePrefs()
            end
        end
    end
end

-- padlock the copies that hold a needed secret (RX.huntSecretHold) as soon as they appear
RX.huntLockHolds = function(copies, need)
    if not Rem.SetLocked then return end
    local Inv = MOD.Inventory
    local kept = RX.setOf(S.huntKeep)
    for _, c in ipairs(copies) do
        local d1 = RX.enchantDef(c.rec[1])
        if c.slots < 2 and not c.equipped and not kept[c.uid] and d1 and d1.kind == "secret" and RX.huntPlanKey(c.rec[1])
            and os.clock() > (S.huntLockTry[c.uid] or 0) then
            local okL, isL = pcall(function() return Inv.isLocked(P, c.key, c.uid) end)
            if okL and isL == true then
                S.huntLockTry[c.uid] = os.clock() + 15
                pcall(function() Rem.SetLocked:InvokeServer(c.key, false, c.uid) end)
            end
        end
    end
    for _, c in ipairs(copies) do
        if RX.huntSecretHold(c, need) and not RX.holdNoLock then
            S.huntSkip[c.uid] = nil
            local okL, isL = pcall(function() return Inv.isLocked(P, c.key, c.uid) end)
            if not (okL and isL == true) and os.clock() > (S.huntLockTry[c.uid] or 0) then
                S.huntLockTry[c.uid] = os.clock() + 15
                local ok, res = pcall(function() return Rem.SetLocked:InvokeServer(c.key, true, c.uid) end)
                if ok and type(res) == "table" and res.locked ~= false and res.ok ~= false then
                    local _, slot = RX.huntSecretHold(c, need)
                    RX.huntLog("Locked (secret kept)", RX.wandName(c.key) .. ": " .. RX.enchantTitle(c.rec[slot or 1]), "Gold")
                end
            end
        end
    end
end

-- the finished pairs, as they come, are kept in the Hunt Team preset (Preset 4 by default)
RX.huntSaveTeam = function(keepers)
    if RX.huntBondGoal() then return end
    local name = S.huntTeamPreset
    if not name or name == "None" or not table.find(RX.PRESET_NAMES, name) then return end
    local list = {}
    for _, k in ipairs(keepers) do list[#list + 1] = k end
    table.sort(list, function(a, b) return tostring(a.uid) < tostring(b.uid) end)
    local team, sig = {}, {}
    for i = 1, math.min(6, #list) do
        team[#team + 1] = { key = list[i].key, uid = list[i].uid }
        sig[#sig + 1] = list[i].uid
    end
    if #team == 0 then return end
    local key = table.concat(sig, ",")
    local cur = S.presets[name]
    local curSig = {}
    if type(cur) == "table" then for _, t in ipairs(cur) do curSig[#curSig + 1] = tostring(t.uid) end end
    table.sort(curSig)
    if table.concat(curSig, ",") == key then return end
    S.presets[name] = team
    S.presetSavedAt[name] = os.time()
    S.presetPaintAt = 0
    RX.savePrefs()
    RX.saveUiConfig()
    RX.huntLog(name .. " updated", #team .. " / 6 wands", "Success")
end

RX.huntLog = function(name, value, tone)
    table.insert(S.huntHistory, 1, { Name = tostring(name), Value = tostring(value or ""), Tone = tone })
    while #S.huntHistory > 10 do table.remove(S.huntHistory) end
end

--// presets: the worn team saved as {key, uid}; equipping rebuilds "key|lv:xp~uid" from the live copy
RX.currentTeam = function()
    local WL = MOD.WandLevels
    local team = {}
    if not WL then return team end
    local keys = string.split(tostring(P:GetAttribute("WandDrones") or ""), ",")
    local okE, eq = pcall(WL.equipped, P)
    for i, key in ipairs(keys) do
        local v = okE and type(eq) == "table" and eq[i]
        if key ~= "" and type(v) == "table" and v.uid then team[#team + 1] = { key = key, uid = v.uid } end
    end
    return team
end

-- the Library's own config file (the one Autoload reads) is written too, so the UI and the presets
-- are saved together
RX.saveUiConfig = function()
    local SM
    pcall(function() SM = Library.SaveManager end)
    if type(SM) ~= "table" or type(SM.Save) ~= "function" then return false end
    local name
    pcall(function() if type(SM.GetAutoloadConfig) == "function" then name = SM:GetAutoloadConfig() end end)
    if not name or name == "" or name == "none" then
        pcall(function()
            local path = tostring(SM.Folder) .. "/settings/autoload.txt"
            if type(isfile) == "function" and isfile(path) then name = readfile(path) end
        end)
    end
    if not name or name == "" or name == "none" then
        pcall(function() local opt = Library.Options.SaveManager_ConfigList; name = opt and opt.Value end)
    end
    local fresh = false
    if not name or name == "" or name == "none" then name, fresh = "Frutuoso", true end
    local ok = pcall(function() SM:Save(name) end)
    if ok and fresh then pcall(function() SM:SaveAutoloadConfig(name) end) end
    return ok
end

-- {Name, Value, Tone} rows: saved presets, then the wands of the selected one with their enchants
RX.presetRows = function()
    local saved = {}
    for _, n in ipairs(RX.PRESET_NAMES) do
        local team = S.presets[n]
        local filled = type(team) == "table" and #team > 0
        local tag = ""
        if n == S.farmPreset then tag = "  · farm" end
        if n == S.huntTeamPreset then tag = tag .. "  · hunt team" end
        if n == S.presetSel then tag = tag .. "  · selected" end
        saved[#saved + 1] = {
            Name = n .. tag,
            Value = filled and (#team .. " wands" .. (S.presetSavedAt[n] and ("  ·  " .. os.date("%d/%m %H:%M", S.presetSavedAt[n])) or "")) or "empty",
            Tone = filled and (n == S.presetSel and "Success" or "Neutral") or "Muted",
        }
    end
    local detail = {}
    local team = S.presets[S.presetSel]
    if type(team) == "table" then
        local WL = MOD.WandLevels
        local byUid = {}
        if WL then
            local okE, eq = pcall(WL.equipped, P)
            if okE and type(eq) == "table" then for _, v in ipairs(eq) do if type(v) == "table" and v.uid then byUid[v.uid] = v end end end
            local okI, inv = pcall(WL.inventoryCopies, P)
            if okI and type(inv) == "table" then for _, c in pairs(inv) do if c.uid then byUid[c.uid] = c end end end
        end
        local worn = {}
        for _, t in ipairs(RX.currentTeam()) do worn[t.uid] = true end
        for i, t in ipairs(team) do
            local c = byUid[t.uid]
            local rec = RX.enchantRec(t.uid) or {}
            local e1, e2 = rec[1] or "", rec[2] or ""
            local ench = e1 ~= "" and RX.enchantTitle(e1) or "no enchant"
            if (tonumber(rec[3]) or 1) >= 2 then ench = ench .. " + " .. (e2 ~= "" and RX.enchantTitle(e2) or "empty") end
            local tone = "Neutral"
            for _, e in ipairs({ e1, e2 }) do
                local d = RX.enchantDef(e)
                if d and d.kind == "secret" then tone = "Gold" elseif d and d.kind == "rare" and tone ~= "Gold" then tone = "Warning" end
            end
            if not c then ench, tone = "copy not found", "Danger" end
            detail[#detail + 1] = {
                Name = i .. ". " .. RX.wandName(t.key) .. (c and ("  Lv" .. tostring(c.lv or 1)) or "") .. (worn[t.uid] and "  ✓" or ""),
                Value = ench,
                Tone = tone,
            }
        end
    end
    return saved, detail
end

RX.presetPaint = function()
    if not ui.prSaved then return end
    if os.clock() - (S.presetPaintAt or 0) < 2 then return end
    S.presetPaintAt = os.clock()
    local saved, detail = RX.presetRows()
    ui.prSaved:SetItems(saved)
    ui.prDetail:SetItems(detail)
    local team = S.presets[S.presetSel]
    ui.prTitle:SetValue(S.presetSel .. ((type(team) == "table" and #team > 0) and ("  ·  " .. RX.presetText(S.presetSel)) or "  ·  empty"))
end

RX.savePreset = function(name)
    local team = RX.currentTeam()
    if #team == 0 then RX.say("No wands equipped"); return end
    S.presets[name] = team
    S.presetSavedAt[name] = os.time()
    RX.savePrefs()
    RX.saveUiConfig()
    S.presetPaintAt = 0
    RX.say(name .. " saved (" .. #team .. " wands)")
end

RX.presetText = function(name)
    local team = S.presets[name]
    if type(team) ~= "table" or #team == 0 then return "empty" end
    local counts, order = {}, {}
    for _, t in ipairs(team) do
        local n = RX.wandName(t.key)
        if not counts[n] then counts[n] = 0; order[#order + 1] = n end
        counts[n] = counts[n] + 1
    end
    local parts = {}
    for _, n in ipairs(order) do parts[#parts + 1] = (counts[n] > 1 and (counts[n] .. "x ") or "") .. n end
    return table.concat(parts, ", ")
end

RX.applyPreset = function(name)
    local team = S.presets[name]
    if type(team) ~= "table" or #team == 0 then return false, name .. " is empty" end
    local cur, same = RX.currentTeam(), true
    if #cur ~= #team then same = false else
        local set = {}
        for _, t in ipairs(cur) do set[t.uid] = true end
        for _, t in ipairs(team) do if not set[t.uid] then same = false end end
    end
    if same then return true, "already wearing " .. name end
    local WL = MOD.WandLevels
    if not (WL and Rem.SetEquipped) then return false, "no SetEquipped" end
    local byUid = {}
    local okE, eq = pcall(WL.equipped, P)
    if okE and type(eq) == "table" then for _, v in ipairs(eq) do if type(v) == "table" and v.uid then byUid[v.uid] = v end end end
    local okI, inv = pcall(WL.inventoryCopies, P)
    if okI and type(inv) == "table" then for _, c in pairs(inv) do if c.uid then byUid[c.uid] = c end end end
    local items, missing = {}, 0
    for _, t in ipairs(team) do
        local c = byUid[t.uid]
        if c then
            local okS, spec = pcall(WL.spec, c)
            spec = okS and type(spec) == "string" and spec or (tostring(c.lv or 1) .. ":" .. math.floor(tonumber(c.xp) or 0) .. "~" .. t.uid)
            items[#items + 1] = t.key .. "|" .. spec
        else
            missing = missing + 1
        end
    end
    if #items == 0 then return false, "no copy of " .. name .. " is left" end
    if P:GetAttribute("AutoBest") ~= false and Rem.SetAutoBest then
        pcall(function() Rem.SetAutoBest:InvokeServer(false) end)
    end
    local ok, res = pcall(function() return Rem.SetEquipped:InvokeServer(items) end)
    if ok and res ~= false and not (type(res) == "table" and res.ok == false) then
        return true, "equipped " .. name .. (missing > 0 and (" (" .. missing .. " missing)") or "")
    end
    return false, ok and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
end

RX.huntStartFarm = function()
    S.huntFarming = true
    S.nextHuntPotion = 0
    RX.releaseStation("enchant")
    local msg = ""
    if S.farmPreset ~= "None" and S.presets[S.farmPreset] then
        local _, m = RX.applyPreset(S.farmPreset)
        msg = "  ·  " .. tostring(m)
    end
    if not S.autoFarm then
        S.huntFarmOwned = true
        RX.setAutoFarm(true)
        if ui.autoFarmToggle then pcall(function() ui.autoFarmToggle:SetValue(true) end) end
    else
        S.huntFarmOwned = false
    end
    if (tonumber(S.farmArea) or 0) == 0 then S.farmHomeZone = RX.areaUnlocked() end
    RX.huntLog("Low Gems: farming", RX.fmt(RX.ledger("Gems")) .. msg, "Warning")
end

RX.huntStopFarm = function()
    S.huntFarming = false
    if S.huntFarmOwned and S.autoFarm then
        RX.setAutoFarm(false)
        if ui.autoFarmToggle then pcall(function() ui.autoFarmToggle:SetValue(false) end) end
    end
    S.huntFarmOwned = false
    RX.huntLog("Back to hunting", RX.fmt(RX.ledger("Gems")), "Success")
end

RX.setAutoHunt = function(v)
    S.autoHunt = v == true
    S.nextHunt = 0
    S.huntSkip = {}
    if S.autoHunt then
        if S.autoEnchant then
            S.autoEnchant = false
            if ui.autoEnchantToggle then pcall(function() ui.autoEnchantToggle:SetValue(false) end) end
        end
        S.huntSession = 0
    else
        RX.releaseStation("enchant")
        if S.huntFarming then RX.huntStopFarm() end
    end
    RX.savePrefs()
end

RX.huntState = { uid = nil, cost = 0, spins = 0, at = 0 }
RX.huntTick = function()
    if not S.autoHunt or not S.alive or not Rem.Enchant then return end
    local now = os.clock()
    if now < S.nextHunt or S.huntBusy then return end
    if S.indexBusy or now - (S.indexCraftAt or 0) < 2.5 then
        S.huntPhase = "paused: Auto Index is using the machines"
        S.nextHunt = now + 1
        return
    end
    local copies = RX.huntCopies()
    local keepers, need = RX.huntTally(copies)
    S.huntKeepers, S.huntNeedNow, S.huntCopyCount = keepers, need, #copies
    RX.huntLockFinished(keepers, need)
    RX.huntLockHolds(copies, need)
    RX.huntSaveTeam(keepers)
    if RX.huntNeedLeft(need) == 0 then
        S.huntPhase = "done: every plan enchant found"
        RX.huntLog("Plan complete", #keepers .. " wands", "Success")
        RX.say("Auto Hunt: plan complete")
        if ui.autoHuntToggle then pcall(function() ui.autoHuntToggle:SetValue(false) end) end
        RX.setAutoHunt(false)
        return
    end
    local gems = RX.ledger("Gems")
    local low, resume = math.max(0, tonumber(S.huntLowGems) or 0), math.max(0, tonumber(S.huntResumeGems) or 0)
    if S.huntFarming then
        if gems >= math.max(low, resume) then
            RX.huntStopFarm()
        else
            S.huntPhase = "farming Gems  " .. RX.fmt(gems) .. " / " .. RX.fmt(math.max(low, resume))
            S.nextHunt = now + 5
            return
        end
    end
    local c, slot, why = RX.huntPick(copies, keepers, need)
    if not c then
        S.huntPhase = why
        S.huntWork = nil
        RX.releaseStation("enchant")
        S.nextHunt = now + 10
        return
    end
    S.huntWork = { c = c, slot = slot, why = why }
    if gems < c.cost + low then
        RX.huntStartFarm()
        S.huntPhase = "low Gems: farming"
        S.nextHunt = now + 2
        return
    end
    if RX.stationBusy("enchant") then return end
    local target = { key = c.key, spec = tostring(c.lv or 1) .. ":" .. math.floor(tonumber(c.xp) or 0) .. "~" .. c.uid }
    -- "state" (one server round trip, ~370 ms) only when the copy changes: every "roll" reply
    -- already carries the next cost and the free spins for that copy
    local okS, st
    local hs = RX.huntState
    if hs.uid == c.uid and os.clock() - hs.at < 30 then
        okS, st = true, { ok = true, cost = hs.cost, spins = hs.spins }
    else
        okS, st = pcall(function() return Rem.Enchant:InvokeServer("state", target) end)
    end
    if not okS or type(st) ~= "table" or not st.ok then
        local reason = okS and type(st) == "table" and tostring(st.reason or "") or tostring(st)
        if reason:lower():find("station") or reason:lower():find("stand") then
            RX.holdStation("enchant", 6)
            S.huntPhase = "going to the station"
            local tOk, tRes = RX.spot("Enchanting")
            S.nextHunt = now + ((tOk and type(tRes) == "table" and tRes.ok) and 1.2 or 3)
        else
            S.huntPhase = reason ~= "" and reason or "state failed"
            S.huntFails = (S.huntFails or 0) + 1
            if S.huntFails >= 3 then S.huntSkip[c.uid] = true; S.huntFails = 0 end
            S.nextHunt = now + 3
        end
        return
    end
    local cost, spins = tonumber(st.cost) or c.cost, tonumber(st.spins) or 0
    local cap = RX.huntCap()
    if spins <= 0 and cap > 0 and cost >= cap and not RX.huntSecretHold(c, need) then
        S.huntSkip[c.uid] = true
        S.nextHunt = now + 0.2
        return
    end
    if spins <= 0 and gems < cost + low then
        RX.huntStartFarm()
        S.nextHunt = now + 2
        return
    end
    S.huntBusy = true
    RX.holdStation("enchant", 4)
    local okR, res = pcall(function() return Rem.Enchant:InvokeServer("roll", target, slot) end)
    S.huntBusy = false
    if not (okR and type(res) == "table" and res.ok) then
        RX.huntState.uid = nil
        S.huntPhase = okR and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
        if S.huntPhase:lower():find("lock") and Rem.SetLocked then
            -- the server will not enchant a padlocked wand: unlock it and stop padlocking holds
            RX.holdNoLock = true
            pcall(function() Rem.SetLocked:InvokeServer(c.key, false, c.uid) end)
            S.nextHunt = os.clock() + 1
            return
        end
        if S.huntPhase:lower():find("slow") then
            -- the server takes one roll at a time: just retry a moment later
            S.nextHunt = os.clock() + 0.3
            return
        end
        S.huntFails = (S.huntFails or 0) + 1
        if S.huntFails >= 3 then S.huntSkip[c.uid] = true; S.huntFails = 0 end
        S.nextHunt = now + 3
        return
    end
    S.huntFails = 0
    if tonumber(res.cost) then
        RX.huntState = { uid = c.uid, cost = tonumber(res.cost), spins = tonumber(res.spins) or 0, at = os.clock() }
    else
        RX.huntState.uid = nil
    end
    S.huntRolls = S.huntRolls + 1
    S.huntSession = S.huntSession + 1
    if spins <= 0 then S.huntSpent = S.huntSpent + cost end
    local title = RX.enchantTitle(res.result)
    S.huntLast = RX.wandName(c.key) .. "  slot " .. slot .. ": " .. title .. (res.unlocked and "  +SLOT 2" or "")
    S.huntPhase = "rolling " .. RX.wandName(c.key) .. " · " .. why
    local id = RX.huntPlanKey(res.result)
    if id and (need[id] or 0) > 0 then
        RX.huntLog("Found " .. title, RX.wandName(c.key) .. " #" .. S.huntRolls, "Gold")
    elseif res.unlocked then
        RX.huntLog("Slot 2 opened", RX.wandName(c.key) .. " #" .. S.huntRolls, "Success")
    end
    S.nextHunt = os.clock()
end

RX.huntPaint = function()
    if not ui.hPhase then return end
    local need = S.autoHunt and S.huntNeedNow or S.huntNeedIdle
    if not need or (not S.autoHunt and os.clock() - (S.huntIdleAt or 0) > 6) then
        local copies = RX.huntCopies()
        local keepers
        keepers, need = RX.huntTally(copies)
        S.huntKeepers, S.huntCopyCount, S.huntNeedIdle, S.huntIdleAt = keepers, #copies, need, os.clock()
    end
    local items, have, total = {}, 0, 0
    for _, p in ipairs(RX.huntPlan()) do
        local got = p.n - math.max(0, need[p.id] or p.n)
        have, total = have + got, total + p.n
        items[#items + 1] = { Name = RX.huntPlanName(p), Value = got .. " / " .. p.n, Tone = got >= p.n and "Success" or (got > 0 and "Warning" or "Muted") }
    end
    ui.hPlan:SetItems(items)
    ui.hGoal:Set("Plan", have, total, have .. "/" .. total)
    ui.hTiles:Set("rolls", tostring(S.huntRolls))
    ui.hTiles:Set("spent", RX.fmt(S.huntSpent))
    ui.hTiles:Set("locked", tostring(#(S.huntKeep or {})))
    local w = S.huntWork
    ui.hCopy:SetValue(w and (RX.wandName(w.c.key) .. "  #" .. tostring(w.c.uid):sub(1, 4) .. "  ·  roll " .. (w.c.rolls + 1)) or "—")
    ui.hCost:SetValue(w and (RX.fmt(w.c.cost) .. " / " .. RX.fmt(RX.huntCap())) or "—")
    ui.hPool:SetValue(tostring(S.huntCopyCount or 0) .. " copies of " .. RX.wandName(S.huntBase))
    ui.hPhase:SetValue(S.autoHunt and (S.huntPhase ~= "" and S.huntPhase or "starting") or "off")
    ui.hLast:SetValue(S.huntLast ~= "" and S.huntLast or "—")
    ui.hPreset:SetValue(S.farmPreset ~= "None" and (S.farmPreset .. ": " .. RX.presetText(S.farmPreset)) or "none (farm keeps the worn team)")
    ui.hHistory:SetItems(S.huntHistory)
end

-- bases the player owns, for the Base Wand dropdown (most copies first)
RX.huntBases = function()
    local counts = {}
    local Inv = MOD.Inventory
    local okO, owned = pcall(Inv.owned, P)
    if okO and type(owned) == "table" then
        for k, n in pairs(owned) do
            local b = RX.huntBaseOf(k)
            counts[b] = (counts[b] or 0) + (tonumber(n) or 0)
        end
    end
    counts[S.huntBase] = counts[S.huntBase] or 0
    local list = {}
    for b in pairs(counts) do list[#list + 1] = b end
    table.sort(list, function(a, b)
        if counts[a] ~= counts[b] then return counts[a] > counts[b] end
        return a < b
    end)
    return list
end

--// ===================== AUTO INDEX =====================
-- The index (Summon.IndexCollections) is 10 area pools x 4 tiers (normal, Gold, Diamond,
-- Rainbow). A collection is complete when every wand of rank >= 0.5 in the pool was owned in
-- that tier (secrets, rank 0, are only a bonus). Auto Index works area by area, lowest first:
--   * it summons in the area (Essence) until every normal of the pool is in;
--   * missing variants are crafted with the fuse machines, one step at a time
--     (normal -> Gold -> Diamond -> Rainbow); copies of a lower tier are crafted again when a
--     higher tier still needs them, and summons go on while copies are short;
--   * an entry whose expected summons exceed Max Pulls per Entry is skipped (a Rainbow of a
--     1-in-1600 wand needs ~36 copies of it);
--   * when the bag is nearly full, spare Lv1 copies of the area being indexed are sold (never
--     equipped, locked or enchanted copies, never the Auto Hunt wand, and 1 copy is kept).
-- The summon odds come from the server's own answer (res.chances) the first time it summons there.
RX.VARIANT_NAMES = { [1] = "Gold", [2] = "Diamond", [3] = "Rainbow" }

RX.indexCraftCount = function()
    local t = 1 + RX.tinker()
    return math.clamp(math.ceil(6 / t - 1e-9), 1, 6)
end

-- normal copies a copy of `tier` costs through the machines
RX.indexPerCopy = function(tier)
    local count = RX.indexCraftCount()
    local k = count / math.max(0.05, RX.craftChance(count))
    return k ^ tier
end

RX.indexFree = function(key)
    local Inv = MOD.Inventory
    if RX.lockedKeys()[key] or RX.vaultKeys()[key] then return 0 end
    local ok, n = pcall(Inv.sellable, P, key)
    return ok and tonumber(n) or 0
end

-- {area, wand, tier, key, rank, pulls (expected summoned wands, nil = odds unknown)}
RX.indexMissing = function()
    local IC, SC, T = MOD.IndexCollections, MOD.SummonConfig, MOD.Tiers
    local out = {}
    if not (IC and SC and SC.POOLS and T) then return out end
    local unlocked = RX.areaUnlocked()
    local haveT = {}
    for t = 0, 3 do
        local ok, h = pcall(IC.have, P, t)
        haveT[t] = ok and h or {}
    end
    for area = 1, unlocked do
        local pool = SC.POOLS[area] or {}
        local odds = S.indexChances[area] or S.indexChances[tostring(area)]
        for _, j in ipairs(pool) do
            if (tonumber(j.rank) or 1) >= 0.5 then
                for t = 0, 3 do
                    local okK, key = pcall(T.key, j.id, t)
                    if okK and key and not haveT[t][key] then
                        local pulls
                        local p = odds and tonumber(odds[j.id])
                        if p and p > 0 then
                            -- what the copies already owned are worth in normals
                            local owned = 0
                            for s = 0, t - 1 do
                                local okS, ks = pcall(T.key, j.id, s)
                                if okS then owned = owned + RX.indexFree(ks) * RX.indexPerCopy(s) end
                            end
                            pulls = math.max(0, RX.indexPerCopy(t) - owned) / (p / 100)
                        end
                        out[#out + 1] = { area = area, wand = j.id, tier = t, key = key, rank = j.rank, pulls = pulls }
                    end
                end
            end
        end
    end
    return out
end

RX.indexReachable = function(m)
    if not m.pulls then return true end
    return m.pulls <= math.max(1, tonumber(S.indexBudget) or 20000)
end

-- the lowest area that still has something reachable; returns area, its reachable entries
RX.indexTarget = function(missing)
    local byArea = {}
    for _, m in ipairs(missing) do
        if RX.indexReachable(m) then
            byArea[m.area] = byArea[m.area] or {}
            table.insert(byArea[m.area], m)
        end
    end
    for area = 1, 10 do
        if byArea[area] then return area, byArea[area] end
    end
    return nil, {}
end

-- next machine step for the area: key to fuse, its target variant, count
RX.indexCraftStep = function(entries)
    local T = MOD.Tiers
    local count = RX.indexCraftCount()
    table.sort(entries, function(a, b)
        if a.tier ~= b.tier then return a.tier < b.tier end
        return a.wand < b.wand
    end)
    for _, m in ipairs(entries) do
        if m.tier > 0 then
            for s = m.tier - 1, 0, -1 do
                local okS, ks = pcall(T.key, m.wand, s)
                if okS and ks and RX.indexFree(ks) >= count then
                    return ks, RX.VARIANT_NAMES[s + 1], count, m
                end
            end
        end
    end
    return nil
end

-- a stack of the indexed area that nothing still needs: Lv1, free, not the hunt wand
RX.indexSpare = function(area, missing)
    local SC, T, WL = MOD.SummonConfig, MOD.Tiers, MOD.WandLevels
    if not (SC and T and WL) then return nil end
    local inPool = {}
    for _, j in ipairs(SC.POOLS[area] or {}) do inPool[j.id] = true end
    local needUpTo = {}  -- wand -> highest tier still wanted (reachable)
    for _, m in ipairs(missing) do
        if m.area == area and RX.indexReachable(m) then
            needUpTo[m.wand] = math.max(needUpTo[m.wand] or -1, m.tier)
        end
    end
    local okI, inv = pcall(WL.inventoryCopies, P)
    if not okI or type(inv) ~= "table" then return nil end
    local best
    for _, c in pairs(inv) do
        local okP, base, tier = pcall(T.parse, c.key)
        if okP and inPool[base] and tostring(base) ~= S.huntBase and (tonumber(c.lv) or 1) <= 1 and (tonumber(c.xp) or 0) == 0 then
            -- copies of a tier below a still-wanted tier are crafting material
            local wanted = needUpTo[base]
            if not (wanted and tier < wanted) and not (wanted and tier == wanted) then
                local free = RX.indexFree(c.key) - 1
                local n = math.min(tonumber(c.n) or 1, free)
                if n > 0 and (not best or n > best.n) then
                    best = { key = c.key, n = n, spec = tostring(c.lv or 1) .. ":0~" .. tostring(c.uid) }
                end
            end
        end
    end
    return best
end

RX.indexSell = function(area, missing)
    if not (S.indexSell and Rem.SellBatch) then return false end
    local spare = RX.indexSpare(area, missing)
    if not spare then return false end
    local spareUid = tostring(spare.spec or ""):match("~(.+)$")
    if (spareUid and RX.vaultUids(true)[spareUid]) or RX.vaultKeys(true)[spare.key] then
        S.indexLast = RX.wandName(spare.key) .. ": protected wand (vault), not sold"
        return false
    end
    local ok, res = pcall(function() return Rem.SellBatch:InvokeServer({ { n = spare.n, id = spare.key, spec = spare.spec } }, false) end)
    local sold = ok and type(res) == "table" and tonumber(res.sold) or 0
    if sold > 0 then
        S.indexSold = S.indexSold + sold
        S.indexLast = "sold " .. sold .. "x " .. RX.wandName(spare.key)
        return true
    end
    S.indexLast = "sell refused: " .. (ok and type(res) == "table" and tostring(res.reason or res.message or "0 sold") or tostring(res))
    S.indexSellBlockedAt = os.clock()
    return false
end

RX.indexCraft = function(key, variant, count, m)
    if RX.vaultKeys(true)[key] then
        S.indexLast = RX.wandName(key) .. ": protected wand (vault), not fused"
        return false
    end
    S.indexBusy = true
    S.indexCraftAt = os.clock()
    task.spawn(function()
        local function call()
            return pcall(function() return Rem.GoldenCraft:InvokeServer(key, count, variant, nil, {}) end)
        end
        RX.releaseStation("enchant")
        RX.holdStation("index", 8)
        local ok, res = call()
        if ok and type(res) == "table" and not res.ok and tostring(res.reason or ""):lower():find("stand at") then
            local tOk, tRes = RX.spot(variant .. "Fuse")
            if tOk and type(tRes) == "table" and tRes.ok then
                task.wait(1.2)
                ok, res = call()
            end
        end
        if ok and type(res) == "table" and res.ok then
            S.indexCrafts = S.indexCrafts + 1
            S.indexLast = variant .. " " .. RX.wandName(key) .. " x" .. count .. " -> " .. (res.success == false and "failed" or tostring(res.made or "ok"))
        else
            S.indexLast = "craft: " .. (ok and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res))
            S.indexCraftFail = (S.indexCraftFail or 0) + 1
        end
        S.indexCraftAt = os.clock()
        task.wait(0.4)
        RX.releaseStation("index")
        S.indexBusy = false
    end)
end

RX.setAutoIndex = function(v)
    S.autoIndex = v == true
    S.nextIndex = 0
    if S.autoIndex and S.autoSummon then
        S.autoSummon = false
        if ui.autoSummonToggle then pcall(function() ui.autoSummonToggle:SetValue(false) end) end
    end
    if not S.autoIndex then RX.releaseStation("index") end
    RX.savePrefs()
end

RX.indexTick = function()
    if not S.autoIndex or not S.alive or S.indexBusy then return end
    local now = os.clock()
    if now < S.nextIndex then return end
    local missing = RX.indexMissing()
    local area, entries = RX.indexTarget(missing)
    S.indexMissingNow, S.indexAreaNow = missing, area
    if not area then
        S.indexPhase = "done: nothing reachable left (raise Max Pulls for the rest)"
        RX.say("Auto Index: done")
        if ui.autoIndexToggle then pcall(function() ui.autoIndexToggle:SetValue(false) end) end
        RX.setAutoIndex(false)
        return
    end
    -- 1) a machine step when copies allow it (takes the station from the hunt for a moment)
    if Rem.GoldenCraft and (S.indexCraftFail or 0) < 4 then
        local key, variant, count, m = RX.indexCraftStep(entries)
        if key then
            if RX.stationBusy("index") and S.stationOwner ~= "enchant" then
                S.indexPhase = "waiting for " .. tostring(S.stationOwner)
                S.nextIndex = now + 1
                return
            end
            S.indexPhase = "crafting " .. variant .. " " .. RX.wandName(key) .. " (for " .. RX.wandName(m.key) .. ")"
            RX.indexCraft(key, variant, count, m)
            S.nextIndex = now + 0.6
            return
        end
    elseif (S.indexCraftFail or 0) >= 4 and now - (S.indexCraftAt or 0) > 60 then
        S.indexCraftFail = 0
    end
    -- 2) room in the bag
    local count = math.clamp(tonumber(S.summonCount) or 1, 1, 8)
    if RX.inventoryFree() < count + 5 then
        if now - (S.indexSellBlockedAt or -1e9) > 30 and RX.indexSell(area, missing) then
            S.nextIndex = now + 1
            return
        end
        S.indexPhase = "bag full: free some space (nothing spare in area " .. area .. ")"
        S.nextIndex = now + 5
        return
    end
    -- 3) summon in the area
    local cost = RX.summonCost(area)
    if RX.ledger("Essence") < cost * count + (tonumber(S.summonReserve) or 0) then
        S.indexPhase = "not enough Essence for area " .. area
        S.nextIndex = now + 10
        return
    end
    local wanted = {}
    for _, m in ipairs(entries) do
        if #wanted < 4 then wanted[#wanted + 1] = RX.wandName(m.key) end
    end
    S.indexPhase = "summoning area " .. area .. " for " .. table.concat(wanted, ", ") .. (#entries > 4 and (" +" .. (#entries - 4)) or "")
    local fired, res = RX.doSummon(count, area, true)
    if fired and type(res) == "table" then
        if type(res.chances) == "table" then
            S.indexChances[area] = res.chances
        end
        local n = type(res.ids) == "table" and #res.ids or count
        S.indexPulls = S.indexPulls + n
        if type(res.ids) == "table" then
            local IC, T = MOD.IndexCollections, MOD.Tiers
            for _, id in ipairs(res.ids) do
                for _, m in ipairs(entries) do
                    if m.key == id then
                        table.insert(S.indexHistory, 1, { Name = "New: " .. RX.wandName(id), Value = "area " .. area .. " · pull " .. S.indexPulls, Tone = "Gold" })
                        while #S.indexHistory > 10 do table.remove(S.indexHistory) end
                    end
                end
            end
        end
        S.nextIndex = now + 2.7
    else
        local low = tostring(res):lower()
        S.indexLast = tostring(res)
        S.nextIndex = now + ((low:find("settl") or low:find("finish")) and 0.7 or 1.5)
    end
end

RX.indexPaint = function()
    if not ui.iPhase then return end
    local IC, SC = MOD.IndexCollections, MOD.SummonConfig
    if not (IC and SC) then return end
    if os.clock() - (S.indexPaintAt or 0) < 2 then return end
    S.indexPaintAt = os.clock()
    local missing = S.autoIndex and S.indexMissingNow or RX.indexMissing()
    local skipped, unknown = 0, 0
    for _, m in ipairs(missing) do
        if not RX.indexReachable(m) then skipped = skipped + 1 elseif not m.pulls then unknown = unknown + 1 end
    end
    local rows, done, total = {}, 0, 0
    for area = 1, RX.areaUnlocked() do
        local parts, areaDone = {}, true
        for t = 0, 3 do
            local ok, st = pcall(IC.status, P, area, t)
            if ok and type(st) == "table" then
                total = total + 1
                if st.complete then done = done + 1 else areaDone = false end
                parts[#parts + 1] = ({ "N", "G", "D", "R" })[t + 1] .. " " .. st.found .. "/" .. st.total
            end
        end
        rows[#rows + 1] = { Name = area .. ". " .. tostring(IC.Names and IC.Names[area] or ("Area " .. area)), Value = table.concat(parts, "  "),
            Tone = areaDone and "Success" or (area == S.indexAreaNow and "Warning" or "Neutral") }
    end
    ui.iAreas:SetItems(rows)
    ui.iGoal:Set("Collections", done, total, done .. "/" .. total)
    ui.iTiles:Set("pulls", tostring(S.indexPulls))
    ui.iTiles:Set("crafts", tostring(S.indexCrafts))
    ui.iTiles:Set("sold", tostring(S.indexSold))
    ui.iMissing:SetValue(#missing .. " entries  ·  " .. skipped .. " over Max Pulls" .. (unknown > 0 and ("  ·  " .. unknown .. " odds unknown") or ""))
    ui.iPhase:SetValue(S.autoIndex and (S.indexPhase ~= "" and S.indexPhase or "starting") or "off")
    ui.iLast:SetValue(S.indexLast ~= "" and S.indexLast or "—")
    ui.iHistory:SetItems(S.indexHistory)
end

--// ===================== BOOST BUBBLES =====================
-- Every ~60 s the server sends BubbleBoostRemote(id, kind) and the HUD floats a bubble; the
-- click answers FireServer(id) for a 30 s x2 boost (essence / gems / damage / fire speed).
RX.hookBubbles = function()
    if not Rem.BubbleBoost or S.bubbleHooked then return end
    S.bubbleHooked = true
    local okK, BB = pcall(function() return require(RS.Potions.BubbleBoost) end)
    local conn = Rem.BubbleBoost.OnClientEvent:Connect(function(id, kind)
        if not S.alive or not S.autoBubbles or type(id) ~= "number" then return end
        task.delay(0.8 + math.random() * 0.6, function()
            if not S.alive or not S.autoBubbles then return end
            -- the HUD bubble listens to MouseButton1Down: pressing it runs the game's own pop
            -- (remote + effects + removes the bubble); a plain FireServer left it floating
            local pressed = false
            local gui = P:FindFirstChild("PlayerGui") and P.PlayerGui:FindFirstChild("BoostBubbleGui")
            if gui and type(firesignal) == "function" then
                for _, b in ipairs(gui:GetDescendants()) do
                    if b:IsA("GuiButton") and b.Visible then
                        pcall(function() firesignal(b.MouseButton1Down) end)
                        pressed = true
                    end
                end
            end
            task.wait(0.4)
            local still = false
            if gui then
                for _, b in ipairs(gui:GetDescendants()) do
                    if b:IsA("GuiButton") then still = true end
                end
            end
            if not pressed or still then
                pcall(function() Rem.BubbleBoost:FireServer(id) end)
                if gui then
                    for _, c in ipairs(gui:GetChildren()) do
                        if c:IsA("GuiObject") then pcall(function() c:Destroy() end) end
                    end
                end
            end
            S.bubbles = S.bubbles + 1
            local name = okK and type(BB) == "table" and BB.Kinds and BB.Kinds[kind] and BB.Kinds[kind].name
            S.lastBubble = tostring(name or kind or "?") .. " x2"
        end)
    end)
    table.insert(S.connections, conn)
end

--// ===================== CLAIMS / SELL =====================
-- daily quests: DailyQuests attribute (QuestConfig.decode) -> s[i] = {p, g, c}; done ones are
-- claimed with Claim("claim", i)
RX.claimQuests = function()
    if not (Rem.Claim and MOD.QuestConfig and type(MOD.QuestConfig.decode) == "function") then return 0 end
    local ok, d = pcall(MOD.QuestConfig.decode, P:GetAttribute("DailyQuests"))
    if not ok or type(d) ~= "table" or type(d.s) ~= "table" then return 0 end
    local n = 0
    for i, q in ipairs(d.s) do
        if type(q) == "table" and not q.c and (tonumber(q.p) or 0) >= (tonumber(q.g) or math.huge) then
            local okC, res = pcall(function() return Rem.Claim:InvokeServer("claim", i) end)
            if okC and type(res) == "table" and res.ok then n = n + 1 end
            task.wait(0.3)
        end
    end
    S.questClaims = S.questClaims + n
    return n
end
RX.claimAll = function(silent)
    local msgs = {}
    if Rem.DailyRewardClaim then
        local ok, res = pcall(function() return Rem.DailyRewardClaim:InvokeServer() end)
        table.insert(msgs, "daily: " .. (ok and type(res) == "table" and tostring(res.message or res.reason or res.ok) or tostring(res)))
    end
    if Rem.PlaytimeRewardClaim then
        -- a round has 12 timed rewards (UI.PlaytimeRewardConfig.Rewards, up to 75 min), not 6:
        -- claim every slot whose time has passed and that is not claimed yet
        local cycle = P:GetAttribute("PlaytimeRewardCycle")
        local rewards = MOD.PlaytimeConfig and type(MOD.PlaytimeConfig.Rewards) == "table" and MOD.PlaytimeConfig.Rewards or nil
        local slots = rewards and #rewards or 12
        local claimed = {}
        pcall(function()
            local t = game:GetService("HttpService"):JSONDecode(P:GetAttribute("PlaytimeRewardsClaimed") or "[]")
            if type(t) == "table" then claimed = t end
        end)
        local start = tonumber(P:GetAttribute("PlaytimeRewardCycleStart"))
        local elapsed = start and (workspace:GetServerTimeNow() - start) or math.huge
        for slot = 1, slots do
            local need = rewards and rewards[slot] and tonumber(rewards[slot].seconds) or 0
            if claimed[slot] ~= true and elapsed >= need then
                local ok, res = pcall(function() return Rem.PlaytimeRewardClaim:InvokeServer(slot, cycle) end)
                if ok and type(res) == "table" and res.ok then
                    table.insert(msgs, "playtime " .. slot .. ": " .. tostring(res.message or "claimed"))
                end
                task.wait(0.2)
            end
        end
    end
    if Rem.SpinRequest then
        local ok, res = pcall(function() return Rem.SpinRequest:InvokeServer("Spin") end)
        table.insert(msgs, "spin: " .. (ok and type(res) == "table" and tostring(res.msg or res.reason or res.ok) or tostring(res)))
        if ok and type(res) == "table" and res.ok then
            task.wait(0.6)
            pcall(function() Rem.SpinRequest:InvokeServer("Skip") end)
        end
    end
    if Rem.GroupDailySpin then pcall(function() Rem.GroupDailySpin:FireServer() end) end
    if Rem.VIPDaily then pcall(function() Rem.VIPDaily:FireServer() end) end
    local q = RX.claimQuests()
    if q > 0 then table.insert(msgs, "quests: " .. q .. " claimed") end
    if Rem.OfflineRunesOpen and (tonumber(P:GetAttribute("OfflineRunesReady")) or 0) > 0 then
        local okR, resR = pcall(function() return Rem.OfflineRunesOpen:InvokeServer() end)
        table.insert(msgs, "offline runes: " .. (okR and "opened" or tostring(resR)))
    end
    if not S.redeemedSession and Rem.RedeemCode then
        S.redeemedSession = true
        task.spawn(function() pcall(RX.redeemCodes) end)
    end
    S.lastClaimsMsg = table.concat(msgs, " | ")
    if not silent and #msgs > 0 then RX.say(S.lastClaimsMsg) end
end

RX.redeemCodes = function()
    if not Rem.RedeemCode then return end
    local msgs = {}
    for _, code in ipairs(CODES) do
        local ok, res = pcall(function() return Rem.RedeemCode:InvokeServer(code) end)
        table.insert(msgs, code .. ": " .. (ok and type(res) == "table" and tostring(res.message or res.ok) or tostring(res)))
        task.wait(1.2)
    end
    S.message = table.concat(msgs, " | ")
end

RX.sellDupes = function()
    if not Rem.SellDuplicates then return false, "no SellDuplicates" end
    if S.autoHunt then
        S.lastSellMsg = "held: Auto Hunt is on (it would sell the plain " .. RX.wandName(S.huntBase) .. " copies)"
        return false, S.lastSellMsg
    end
    -- Sell Duplicates only keeps locked / equipped / levelled wands: refuse while a vault copy
    -- in the bag is still without padlock (RX.vaultLockTick padlocks them)
    do
        local v = RX.vaultRead(true)
        for entry in string.gmatch(tostring(P:GetAttribute("WandStacks") or ""), "[^,]+") do
            local parts = string.split(entry, "|")
            local uid = parts[5]
            if uid and v.uids[uid] then
                local okL, isL = pcall(MOD.Inventory.isLocked, P, parts[1], uid)
                if not (okL and isL == true) then
                    pcall(RX.vaultLockTick)
                    S.lastSellMsg = "held: protected " .. RX.wandName(parts[1]) .. " is not padlocked yet"
                    return false, S.lastSellMsg
                end
            end
        end
    end
    local ok, res = pcall(function() return Rem.SellDuplicates:InvokeServer() end)
    if ok and type(res) == "table" and res.ok then
        S.lastSellMsg = "sold " .. tostring(res.sold or res.count or "?")
        RX.say(S.lastSellMsg)
        return true, res
    end
    S.lastSellMsg = ok and type(res) == "table" and tostring(res.reason or res.message or "rejected") or tostring(res)
    RX.say(S.lastSellMsg)
    return false, S.lastSellMsg
end

--// ===================== AUTO SELL WANDS =====================
-- Sell chosen wands of a summon area (Summon.SummonConfig.POOLS[area]) as they come in:
-- Wands.SellBatch({ {n, id, spec = WandLevels.spec(copy)} }, true) pays Essence like the bag's
-- sell mode. Only free copies are sold (Inventory.sellable: not locked / equipped / enchanted).
-- Gold / Diamond / Rainbow versions ("Id_Gold") stay unless "Also Sell Gold/Diamond/Rainbow".
RX.summonPool = function(area)
    local ok, SC = pcall(function() return require(game:GetService("ReplicatedStorage").Summon.SummonConfig) end)
    local pool = ok and type(SC) == "table" and type(SC.POOLS) == "table" and SC.POOLS[tonumber(area) or 0] or {}
    local list = {}
    for _, item in ipairs(pool) do
        if item.id then list[#list + 1] = { id = tostring(item.id), name = tostring(item.name or item.id), rarity = tostring(item.rarity or "?") } end
    end
    return list
end

RX.sellWandLabel = function(item) return item.name .. " (" .. item.rarity .. ")" end

RX.refreshSellWandList = function()
    local dd = ui.sellWandsDropdown
    if not dd then return end
    local vals, picked = {}, {}
    local chosen = RX.setOf(S.sellWandKeys)
    RX.sellWandMap = {}
    for _, item in ipairs(RX.offThread(RX.summonPool, S.summonArea) or {}) do
        local label = RX.sellWandLabel(item)
        vals[#vals + 1] = label
        RX.sellWandMap[label] = item.id
        if chosen[item.id] then picked[label] = true end
    end
    RX.sellWandSyncing = true
    pcall(function() dd:SetValues(vals) end)
    pcall(function() dd:SetValue(picked) end)
    RX.sellWandSyncing = false
end

-- The game's own Auto Delete (Summon UI): per area, the rarities listed are sold by the server
-- the moment they are summoned (Summon reply autoSold = Essence paid), so they never reach the
-- bag. Auto Sell Selected Wands drives it: a rarity whose wands of this area are ALL picked goes
-- to the rule (only with "Also Sell Gold/Diamond/Rainbow", since the rule is by rarity and would
-- take the variants too); a partly picked rarity stays with SellBatch.
-- wands to sell, minus the Auto Hunt base while Auto Hunt runs: the hunt needs fresh copies of it
-- (selling them, or the game's Auto Delete taking their rarity, starved the hunt)
RX.sellChosen = function()
    local chosen = RX.setOf(S.sellWandKeys)
    if S.autoHunt and S.huntBase and S.huntBase ~= "" then chosen[tostring(S.huntBase)] = nil end
    return chosen
end

RX.drNext = 0
RX.syncDeleteRules = function()
    local now = os.clock()
    if now < (RX.drNext or 0) then return end
    RX.drNext = now + 5
    local RS = game:GetService("ReplicatedStorage")
    local remote = RS:FindFirstChild("Summon") and RS.Summon:FindFirstChild("Remotes")
        and RS.Summon.Remotes:FindFirstChild("SaveDeleteRules")
    local drModule = RS:FindFirstChild("Summon") and RS.Summon:FindFirstChild("DeleteRules")
    local okM, DR = pcall(function() return require(drModule) end)
    if not (remote and okM and type(DR) == "table") then return end
    local area = math.clamp(tonumber(S.summonArea) or 1, 1, 10)
    local want = {}
    if S.autoSellWands and S.sellWandVariants then
        local chosen, byRarity = RX.sellChosen(), {}
        for _, item in ipairs(RX.summonPool(area)) do
            local r = byRarity[item.rarity] or { all = true, any = false }
            if chosen[item.id] then r.any = true else r.all = false end
            byRarity[item.rarity] = r
        end
        for rarity, r in pairs(byRarity) do
            if r.all and r.any then want[rarity] = true end
        end
    end
    local on = next(want) ~= nil
    if not on and not S.drOwned then return end -- never touch a rule the player set by hand
    local cur = DR.read(P)
    local have = type(cur[tostring(area)]) == "table" and cur[tostring(area)] or {}
    local same = (cur.enabled == true) == on
    if same and on then
        for k in pairs(want) do if not have[k] then same = false end end
        for k in pairs(have) do if not want[k] then same = false end end
    end
    if same then
        if on and not S.drOwned then S.drOwned = true; RX.savePrefs() end
        return
    end
    local ok, res = pcall(function() return remote:InvokeServer(area, on, on and want or have) end)
    if ok and res then
        S.drOwned = on
        RX.savePrefs()
    end
end

RX.sellWandsTick = function()
    pcall(RX.syncDeleteRules)
    if not (S.autoSellWands and S.alive and Rem.SellBatch) then return end
    local now = os.clock()
    if now < S.nextSellWands or S.machineBusy then return end
    S.nextSellWands = now + 8
    local chosen = RX.sellChosen()
    if next(chosen) == nil or not (MOD.WandLevels and MOD.Inventory) then return end
    local okI, inv = pcall(MOD.WandLevels.inventoryCopies, P)
    if not (okI and type(inv) == "table") then return end
    local items, left = {}, {}
    for _, c in pairs(inv) do
        local key = tostring(c.key)
        local base = key:match("^(.-)_Gold$") or key:match("^(.-)_Diamond$") or key:match("^(.-)_Rainbow$")
        if chosen[key] or (base and S.sellWandVariants and chosen[base]) then
            if left[key] == nil then
                local okS, n = pcall(MOD.Inventory.sellable, P, key)
                left[key] = okS and tonumber(n) or 0
            end
            local rec = c.uid and RX.enchantRec(c.uid)
            local enchanted = rec and ((rec[1] or "") ~= "" or (rec[2] or "") ~= "")
            local n = math.min(tonumber(c.n) or 1, left[key])
            if c.uid and RX.vaultUids()[c.uid] then n = 0 end
            if n > 0 and not enchanted then
                left[key] = left[key] - n
                items[#items + 1] = { n = n, id = key, spec = MOD.WandLevels.spec(c) }
                if #items >= 150 then break end
            end
        end
    end
    if #items == 0 then return end
    local vu = RX.vaultUids(true)
    for i = #items, 1, -1 do
        local u = tostring(items[i].spec or ""):match("~(.+)$")
        if u and vu[u] then table.remove(items, i) end
    end
    if #items == 0 then return end
    -- same call as the bag's own Sell button (second arg false): sells from anywhere and pays
    -- the same Essence; true is the Sell stand mode and is refused away from the stand
    local ok, res = pcall(function() return Rem.SellBatch:InvokeServer(items, false) end)
    if ok and type(res) == "table" and (tonumber(res.sold) or 0) > 0 then
        S.sellWandSold = S.sellWandSold + res.sold
        S.sellWandEssence = S.sellWandEssence + (tonumber(res.essence) or 0)
        S.lastSellWands = "sold " .. res.sold .. " for " .. RX.fmt(res.essence) .. " Essence"
        S.nextSellWands = now + 2
    else
        S.lastSellWands = ok and type(res) == "table" and tostring(res.reason or res.message or "nothing sold") or tostring(res)
    end
end

RX.claimTick = function()
    if not S.alive then return end
    local now = os.clock()
    if S.autoClaims and now - (tonumber(S.lastClaimsAt) or 0) > 30 then
        S.lastClaimsAt = now
        pcall(RX.claimAll, true)
    end
    if S.autoSellDupes and now - (tonumber(S.lastSellAt) or 0) > 45 then
        S.lastSellAt = now
        pcall(RX.sellDupes)
    end
end

--// ===================== WINDOW + TABS =====================
Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "SUMMON A WAND",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.10.19")
Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Summon A Wand",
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
local FarmBox = UI:ControlBox(FarmTab, "Left", "Farm", "hammer")
local FARM_AREAS = { "Current" }
for i = 1, 10 do FARM_AREAS[#FARM_AREAS + 1] = tostring(i) end
ui.farmAreaDropdown = FarmBox:AddDropdown("FarmArea", {
    Text = "Farm Area",
    Values = FARM_AREAS,
    Default = "Current",
    Callback = function(v)
        S.farmArea = tonumber(v) or 0
        if S.farmArea == 0 and not RX.stationBusy() then S.farmHomeZone = tonumber(P:GetAttribute("_Zone")) or 1 end
        S.farmTarget = nil
        RX.savePrefs()
    end,
})
ui.farmMutToggle = FarmBox:AddToggle("FarmMutations", {
    Text = "Prioritize Mutations (Gold/Diamond/Rainbow)",
    Default = S.farmMutations,
    Callback = function(v) S.farmMutations = v == true; S.farmTarget = nil; RX.savePrefs() end,
})
ui.autoFarmToggle = FarmBox:AddToggle("AutoFarm", {
    Text = "Auto Farm (walk the area)",
    Default = S.autoFarm,
    Callback = function(v) RX.setAutoFarm(v == true); RX.savePrefs() end,
})
ui.autoAttackToggle = FarmBox:AddToggle("AutoAttack", {
    Text = "Auto Attack",
    Default = S.keepAutoAttack,
    Callback = function(v) S.keepAutoAttack = v == true; RX.savePrefs() end,
})
ui.autoSellDupesToggle = FarmBox:AddToggle("AutoSellDupes", {
    Text = "Auto Sell Dupes",
    Default = S.autoSellDupes,
    Callback = function(v) S.autoSellDupes = v == true; RX.savePrefs() end,
})
ui.autoBubblesToggle = FarmBox:AddToggle("AutoBubbles", {
    Text = "Auto Pop Boost Bubbles",
    Default = S.autoBubbles,
    Callback = function(v) S.autoBubbles = v == true; RX.savePrefs() end,
})
ui.sellDupesButton = FarmBox:AddButton({
    Text = "Sell Dupes Now",
    Risky = true,
    Func = function() task.spawn(function() pcall(RX.sellDupes) end) end,
})
local UpBox = UI:ControlBox(FarmTab, "Left", "Upgrades", "arrow-up-circle")
ui.autoUpgradesToggle = UpBox:AddToggle("AutoUpgrades", {
    Text = "Auto Buy Upgrades",
    Default = S.autoUpgrades,
    Callback = function(v) S.autoUpgrades = v == true; S.nextUpgrade = 0; RX.savePrefs() end,
})
ui.upgradeReserveSlider = UpBox:AddSlider("UpgradeReserve", {
    Text = "Gems Reserve",
    Default = S.upgradeReserve,
    Min = 0,
    Max = 100000000,
    Rounding = 0,
    Callback = function(v) S.upgradeReserve = math.max(tonumber(v) or 0, 0); RX.savePrefs() end,
})
local FarmStatus = UI:StatusBox(FarmTab, "Right", "Farm", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 2,
    Items = {
        { Key = "essence", Label = "Essence", Value = "0" },
        { Key = "gems", Label = "Gems", Value = "0" },
        { Key = "rolls", Label = "Rolls", Value = "0" },
        { Key = "crafts", Label = "Crafts", Value = "0" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "State", Value = "idle" })
ui.fTarget = UI.Row(FarmStatus, { Label = "Farm target", Value = "—" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—" })
ui.fAuto = UI.Row(FarmStatus, { Label = "Auto Attack", Value = "on" })
ui.fSummon = UI.Row(FarmStatus, { Label = "Last Summon", Value = "—" })
ui.fCraft = UI.Row(FarmStatus, { Label = "Last Craft", Value = "—" })
ui.fPotion = UI.Row(FarmStatus, { Label = "Last Potion", Value = "—" })
ui.fBubble = UI.Row(FarmStatus, { Label = "Bubbles", Value = "0" })
ui.fUpgrade = UI.Row(FarmStatus, { Label = "Upgrades", Value = "—", Last = true })

--// ===================== SUMMON TAB =====================
local SummonTab = Window:AddTab("Summon", "gift")
local SummonBox = UI:ControlBox(SummonTab, "Left", "Summon", "gift")
local AREA_VALUES, COUNT_VALUES = {}, { "1", "3", "8" }
for i = 1, 10 do table.insert(AREA_VALUES, tostring(i)) end
ui.summonAreaDropdown = SummonBox:AddDropdown("SummonArea", {
    Text = "Area",
    Values = AREA_VALUES,
    Default = tostring(S.summonArea),
    Callback = function(v) S.summonArea = math.clamp(tonumber(v) or 1, 1, 10); RX.savePrefs(); task.defer(RX.refreshSellWandList) end,
})
ui.summonCountDropdown = SummonBox:AddDropdown("SummonCount", {
    Text = "Count",
    Values = COUNT_VALUES,
    Default = tostring(S.summonCount),
    Callback = function(v) S.summonCount = tostring(tonumber(v) or 1); RX.savePrefs() end,
})
ui.summonReserveSlider = SummonBox:AddSlider("SummonReserve", {
    Text = "Essence Reserve",
    Default = S.summonReserve,
    Min = 0,
    Max = 2000000000,
    Rounding = 0,
    Callback = function(v) S.summonReserve = math.max(tonumber(v) or 0, 0); RX.savePrefs() end,
})
ui.autoSummonToggle = SummonBox:AddToggle("AutoSummon", {
    Text = "Auto Summon",
    Default = S.autoSummon,
    Callback = function(v)
        S.autoSummon = v == true; S.nextSummon = 0
        if S.autoSummon and S.autoIndex then
            RX.setAutoIndex(false)
            if ui.autoIndexToggle then pcall(function() ui.autoIndexToggle:SetValue(false) end) end
        end
        RX.savePrefs()
    end,
})
ui.fuseWhenFullToggle = SummonBox:AddToggle("FuseWhenFull", {
    Text = "Inventory Full: Fuse Then Continue",
    Default = S.fuseWhenFull,
    Callback = function(v) S.fuseWhenFull = v == true; RX.savePrefs() end,
})
ui.calmSummonToggle = SummonBox:AddToggle("CalmSummon", {
    Text = "No HUD Blink On Summon",
    Default = S.calmSummon,
    Callback = function(v) S.calmSummon = v == true; RX.savePrefs() end,
})
ui.sellWandsDropdown = SummonBox:AddDropdown("SellWands", {
    Text = "Sell From This Area",
    Values = {},
    Multi = true,
    Searchable = true,
    Default = {},
    Callback = function(v)
        if RX.sellWandSyncing or type(RX.sellWandMap) ~= "table" then return end
        -- keep the picks of other areas; replace only this area's wands
        local keep = {}
        local here = {}
        for _, id in pairs(RX.sellWandMap) do here[id] = true end
        for _, id in ipairs(S.sellWandKeys) do if not here[id] then keep[#keep + 1] = id end end
        for label, on in pairs(type(v) == "table" and v or {}) do
            if on and RX.sellWandMap[label] then keep[#keep + 1] = RX.sellWandMap[label] end
        end
        S.sellWandKeys = keep
        S.nextSellWands = 0
        RX.savePrefs()
    end,
})
ui.autoSellWandsToggle = SummonBox:AddToggle("AutoSellWands", {
    Text = "Auto Sell Selected Wands",
    Default = S.autoSellWands,
    Callback = function(v) S.autoSellWands = v == true; S.nextSellWands = 0; RX.savePrefs() end,
})
ui.sellWandVariantsToggle = SummonBox:AddToggle("SellWandVariants", {
    Text = "Also Sell Gold/Diamond/Rainbow",
    Default = S.sellWandVariants,
    Callback = function(v) S.sellWandVariants = v == true; RX.savePrefs() end,
})
ui.summonNowButton = SummonBox:AddButton({
    Text = "Summon Now",
    Func = function() task.spawn(function() RX.doSummon(S.summonCount, S.summonArea, false) end) end,
})
local SummonStatus = UI:StatusBox(SummonTab, "Right", "Summon", "gift")
ui.sArea = UI.Row(SummonStatus, { Label = "Area Unlocked", Value = "1" })
ui.sCost = UI.Row(SummonStatus, { Label = "Cost / pull", Value = "—" })
ui.sHave = UI.Row(SummonStatus, { Label = "Essence", Value = "0" })
ui.sRolls = UI.Row(SummonStatus, { Label = "Rolls", Value = "0" })
ui.sInv = UI.Row(SummonStatus, { Label = "Inventory", Value = "—" })
ui.sSold = UI.Row(SummonStatus, { Label = "Auto sold", Value = "—" })
ui.sLast = UI.Row(SummonStatus, { Label = "Last", Value = "—", Last = true })
do
local IndexBox = UI:ControlBox(SummonTab, "Left", "Auto Index", "book-open")
IndexBox:AddLabel("Completes the index area by area: summons until every normal is in, crafts the missing Gold/Diamond/Rainbow with the fuse machines, and skips entries that would take more than Max Pulls. Uses the Summon Count above. Normal Auto Summon is turned off while it runs.", true)
ui.indexBudgetInput = IndexBox:AddInput("IndexBudget", {
    Text = "Max Pulls per Entry",
    Default = RX.fmt(S.indexBudget),
    Placeholder = "ex: 20K",
    Tooltip = "Skip an index entry whose expected summoned wands exceed this (20K, 100K, 1M...).",
    Finished = true,
    ClearTextOnFocus = false,
    Callback = function(v)
        local n = RX.parseAmount(v)
        if n then S.indexBudget = math.max(1, n); RX.savePrefs(); S.indexPaintAt = 0 end
        local text = RX.fmt(S.indexBudget)
        if tostring(v) ~= text then pcall(function() ui.indexBudgetInput:SetValue(text) end) end
    end,
})
ui.indexSellToggle = IndexBox:AddToggle("IndexSell", {
    Text = "Sell Spare Copies when bag is full",
    Tooltip = "Only Lv1 copies of the area being indexed that no missing entry needs; 1 copy of each is kept. Never equipped, locked, enchanted or Auto Hunt copies.",
    Default = S.indexSell,
    Callback = function(v) S.indexSell = v == true; RX.savePrefs() end,
})
ui.autoIndexToggle = IndexBox:AddToggle("AutoIndex", {
    Text = "Auto Index",
    Default = S.autoIndex,
    Callback = function(v) RX.setAutoIndex(v == true) end,
})
local IndexStatus = UI:StatusBox(SummonTab, "Right", "Index", "book-open")
ui.iTiles = UI.Tiles(IndexStatus, { Columns = 3, Items = {
    { Key = "pulls", Label = "Pulls", Value = "0" },
    { Key = "crafts", Label = "Crafts", Value = "0" },
    { Key = "sold", Label = "Sold", Value = "0" },
} })
ui.iGoal = UI.ProgressCard(IndexStatus, { Title = "Collections", Right = "—", Progress = 0 })
ui.iAreas = UI.ValueList(IndexStatus, { Empty = "—" })
ui.iMissing = UI.Row(IndexStatus, { Label = "Missing", Value = "—" })
ui.iPhase = UI.Row(IndexStatus, { Label = "Status", Value = "—" })
ui.iLast = UI.Row(IndexStatus, { Label = "Last", Value = "—", Last = true })
ui.iHistory = UI.ValueList(IndexStatus, { Empty = "Nothing new yet" })
end

--// ===================== MACHINES TAB =====================
local MachineTab = Window:AddTab("Machines", "gem")
local MachineBox = UI:ControlBox(MachineTab, "Left", "Fuse Machine", "gem")
ui.machineSetDropdown = MachineBox:AddDropdown("MachineSet", {
    Text = "Machines",
    Values = { "Gold", "Diamond", "Rainbow" },
    Multi = true,
    Default = { "Gold" },
    Callback = function(v)
        local set = {}
        for _, name in ipairs({ "Gold", "Diamond", "Rainbow" }) do
            if type(v) == "table" and v[name] then set[#set + 1] = name end
        end
        S.machineSet = set
        S.machineCursor = 0
        RX.savePrefs()
    end,
})
ui.machineCountSlider = MachineBox:AddSlider("MachineCount", {
    Text = "Wands Per Craft (chance)",
    Default = S.machineCount,
    Min = 1,
    Max = 6,
    Rounding = 0,
    Callback = function(v) S.machineCount = math.clamp(tonumber(v) or 1, 1, 6); RX.savePrefs() end,
})
ui.machineKeepSlider = MachineBox:AddSlider("MachineKeep", {
    Text = "Keep Free Copies",
    Default = S.machineKeep,
    Min = 0,
    Max = 50,
    Rounding = 0,
    Callback = function(v) S.machineKeep = math.clamp(tonumber(v) or 0, 0, 50); RX.savePrefs() end,
})
ui.autoMachineToggle = MachineBox:AddToggle("AutoMachine", {
    Text = "Auto Machine",
    Default = S.autoMachine,
    Callback = function(v) S.autoMachine = v == true; S.nextMachine = 0; RX.savePrefs() end,
})
ui.craftNowButton = MachineBox:AddButton({
    Text = "Craft Once",
    Func = function() task.spawn(function() RX.craft(false) end) end,
})
local MachineStatus = UI:StatusBox(MachineTab, "Right", "Machine", "gem")
ui.machineInfo = UI.Row(MachineStatus, { Label = "Machines", Value = "Gold" })
ui.machineResult = UI.Row(MachineStatus, { Label = "Last", Value = "—" })
ui.machineCrafts = UI.Row(MachineStatus, { Label = "Crafts", Value = "0" })
ui.machineChance = UI.Row(MachineStatus, { Label = "Chance", Value = "—" })
ui.machineHint = UI.Row(MachineStatus, { Label = "Ready to fuse", Value = "—" })
ui.machineVault = UI.Row(MachineStatus, { Label = "Protected", Value = "—", Last = true })

--// ===================== FISH & DIG TAB =====================
local FishTab = Window:AddTab("Fish & Dig", "fish")
local FishBox = UI:ControlBox(FishTab, "Left", "Fishing", "fish")
ui.autoFishToggle = FishBox:AddToggle("AutoFish", {
    Text = "Auto Fish",
    Default = S.autoFish,
    Callback = function(v) RX.setAutoFish(v == true); RX.savePrefs() end,
})
FishBox:AddLabel("Teleports to the pond (the server only takes casts there) and lands every catch with a perfect score. Turning it off sends you back to the area you were farming.", true)
local DigBox = UI:ControlBox(FishTab, "Left", "Dig Site", "map-pin")
local AuraBox = UI:ControlBox(FishTab, "Left", "Auras", "star")
ui.autoAurasToggle = AuraBox:AddToggle("AutoAuras", {
    Text = "Auto Equip Best Auras",
    Default = S.autoAuras,
    Callback = function(v) S.autoAuras = v == true; S.nextAuras = 0; RX.savePrefs() end,
})
ui.autoDigToggle = DigBox:AddToggle("AutoDig", {
    Text = "Auto Dig",
    Default = S.autoDig,
    Callback = function(v) S.autoDig = v == true; S.digNextAt = 0; RX.savePrefs() end,
})
DigBox:AddLabel("Digs with 3 stars whenever a charge is ready; fishing pauses for it and resumes.", true)
local FishStatus = UI:StatusBox(FishTab, "Right", "Fish & Dig", "activity")
ui.fishCasts = UI.Row(FishStatus, { Label = "Casts", Value = "0" })
ui.fishAuras = UI.Row(FishStatus, { Label = "Auras", Value = "0" })
ui.fishLast = UI.Row(FishStatus, { Label = "Last catch", Value = "—" })
ui.digCount = UI.Row(FishStatus, { Label = "Digs", Value = "0" })
ui.digNext = UI.Row(FishStatus, { Label = "Next dig", Value = "—" })
ui.digLast = UI.Row(FishStatus, { Label = "Last dig", Value = "—" })
ui.auraLast = UI.Row(FishStatus, { Label = "Auras", Value = "—", Last = true })

--// ===================== POTIONS TAB =====================
local PotionTab = Window:AddTab("Potions", "list")
local PotionBox = UI:ControlBox(PotionTab, "Left", "Potions", "list")
local POTION_TYPES = { "luck", "essence", "gem", "damage", "fishing" }
local POTION_RARITIES = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic", "Prismatic" }
local function multiCallback(field, valid)
    return function(v)
        local set = {}
        for _, name in ipairs(valid) do
            if type(v) == "table" and v[name] then set[#set + 1] = name end
        end
        S[field] = set
        RX.savePrefs()
    end
end
ui.potionBuyTypesDropdown = PotionBox:AddDropdown("PotionBuyTypes", {
    Text = "Buy Types",
    Values = POTION_TYPES,
    Multi = true,
    Default = {},
    Callback = multiCallback("potionBuyTypes", POTION_TYPES),
})
ui.potionBuyRaritiesDropdown = PotionBox:AddDropdown("PotionBuyRarities", {
    Text = "Buy Rarities",
    Values = POTION_RARITIES,
    Multi = true,
    Default = { "Epic", "Legendary", "Mythic", "Prismatic" },
    Callback = multiCallback("potionBuyRarities", POTION_RARITIES),
})
ui.potionReserveSlider = PotionBox:AddSlider("PotionReserve", {
    Text = "Gems Reserve",
    Default = S.potionReserve,
    Min = 0,
    Max = 100000000,
    Rounding = 0,
    Callback = function(v) S.potionReserve = math.max(tonumber(v) or 0, 0); RX.savePrefs() end,
})
ui.autoBuyPotionsToggle = PotionBox:AddToggle("AutoBuyPotions", {
    Text = "Auto Buy Potions",
    Default = S.autoBuyPotions,
    Callback = function(v) S.autoBuyPotions = v == true; S.nextPotion = 0; RX.savePrefs() end,
})
ui.potionUseTypesDropdown = PotionBox:AddDropdown("PotionUseTypes", {
    Text = "Keep Active",
    Values = POTION_TYPES,
    Multi = true,
    Default = {},
    Callback = multiCallback("potionUseTypes", POTION_TYPES),
})
ui.autoUsePotionsToggle = PotionBox:AddToggle("AutoUsePotions", {
    Text = "Auto Use Potions",
    Default = S.autoUsePotions,
    Callback = function(v) S.autoUsePotions = v == true; S.nextUsePotion = 0; RX.savePrefs() end,
})
ui.buyPotionButton = PotionBox:AddButton({
    Text = "Buy One Now",
    Func = function() task.spawn(function() RX.buyPotion(false) end) end,
})
local PotionStatus = UI:StatusBox(PotionTab, "Right", "Potions", "list")
ui.pBoost = UI.Row(PotionStatus, { Label = "Active boosts", Value = "—" })
ui.pBought = UI.Row(PotionStatus, { Label = "Bought / used", Value = "0" })
ui.pRestock = UI.Row(PotionStatus, { Label = "Restock in", Value = "—" })
ui.pLast = UI.Row(PotionStatus, { Label = "Last", Value = "—" })
ui.fishPotActive = UI.Row(PotionStatus, { Label = "Fishing potion", Value = "—" })
ui.fishPotLast = UI.Row(PotionStatus, { Label = "Fishing shop", Value = "—", Last = true })

--// ===================== ENCHANT TAB =====================
local EnchantTab = Window:AddTab("Enchant", "settings")
local EnchantBox = UI:ControlBox(EnchantTab, "Left", "Enchant", "settings")
ui.enchantWandDropdown = EnchantBox:AddDropdown("EnchantWand", {
    Text = "Wand",
    Values = {},
    Searchable = true,
    AllowNull = true,
    Callback = function(v)
        local id = v and RX.enchWandMap[v]
        if id and id ~= S.enchantWand then
            S.enchantWand = id
            S.enchantGoalRolls = 0
            S.enchantView = nil
            S.nextEnchant = 0
            RX.savePrefs()
        end
    end,
})
UI.ButtonRow(EnchantBox, {
    { Text = "Refresh Wands", Func = function() task.spawn(RX.refreshEnchantWands) end },
    { Text = "Go Enchanting", Func = function() task.spawn(function() local ok, res = RX.spot("Enchanting"); if ok and type(res) == "table" and res.ok then RX.say("Teleported to Enchanting") else RX.say(ok and type(res) == "table" and tostring(res.reason or "failed") or tostring(res)) end end) end },
})
ui.enchantPlanDropdown = EnchantBox:AddDropdown("EnchantPlan", {
    Text = "Roll Plan",
    Values = RX.ENCH_PLANS,
    Default = S.enchantPlan,
    Callback = function(v) S.enchantPlan = table.find(RX.ENCH_PLANS, v) and v or "Slot 1"; S.enchantGoalRolls = 0; S.nextEnchant = 0; RX.savePrefs() end,
})
ui.enchantUnlockToggle = EnchantBox:AddToggle("EnchantUnlock", {
    Text = "Unlock Slot 2 First",
    Tooltip = "Rolls slot 1 until the 2% slot 2 unlock hits (slot 1 is replaced on each roll, protected enchants stop it)",
    Default = S.enchantUnlock,
    Callback = function(v) S.enchantUnlock = v == true; S.nextEnchant = 0; RX.savePrefs() end,
})
RX.enchValues, RX.enchImages = RX.enchantTargetOptions()
RX.enchantMulti = function(field)
    return function(v)
        local set = {}
        for _, name in ipairs(RX.enchValues) do if type(v) == "table" and v[name] then set[#set + 1] = name end end
        S[field] = set
        S.enchantGoalRolls = 0
        S.nextEnchant = 0
        RX.savePrefs()
    end
end
ui.enchantTargets1Dropdown = EnchantBox:AddDropdown("EnchantTargets1", {
    Text = "Slot 1 Targets",
    Values = RX.enchValues,
    ValueImages = RX.enchImages,
    Multi = true,
    Searchable = true,
    Default = {},
    Callback = RX.enchantMulti("enchantTargets1"),
})
ui.enchantTargets2Dropdown = EnchantBox:AddDropdown("EnchantTargets2", {
    Text = "Slot 2 Targets",
    Values = RX.enchValues,
    ValueImages = RX.enchImages,
    Multi = true,
    Searchable = true,
    Default = {},
    Callback = RX.enchantMulti("enchantTargets2"),
})
ui.enchantProtectDropdown = EnchantBox:AddDropdown("EnchantProtect", {
    Text = "Never Replace",
    Values = { "Rare", "Secret" },
    Multi = true,
    Default = { "Secret" },
    Callback = function(v)
        local set = {}
        for _, name in ipairs({ "Rare", "Secret" }) do if type(v) == "table" and v[name] then set[#set + 1] = name end end
        S.enchantProtect = set
        S.nextEnchant = 0
        RX.savePrefs()
    end,
})
ui.enchantReserveSlider = EnchantBox:AddSlider("EnchantReserve", {
    Text = "Gems Reserve",
    Default = S.enchantReserve,
    Min = 0,
    Max = 2000000000,
    Rounding = 0,
    Callback = function(v) S.enchantReserve = math.max(tonumber(v) or 0, 0); RX.savePrefs() end,
})
ui.enchantMaxCostSlider = EnchantBox:AddSlider("EnchantMaxCost", {
    Text = "Max Cost per Roll (0 = any)",
    Default = S.enchantMaxCost,
    Min = 0,
    Max = 100000000,
    Rounding = 0,
    Callback = function(v) S.enchantMaxCost = math.max(tonumber(v) or 0, 0); RX.savePrefs() end,
})
ui.enchantMaxRollsSlider = EnchantBox:AddSlider("EnchantMaxRolls", {
    Text = "Max Rolls this Session (0 = any)",
    Default = S.enchantMaxRolls,
    Min = 0,
    Max = 2000,
    Rounding = 0,
    Callback = function(v) S.enchantMaxRolls = math.max(math.floor(tonumber(v) or 0), 0); RX.savePrefs() end,
})
ui.enchantAllowTeamToggle = EnchantBox:AddToggle("EnchantAllowTeam", {
    Text = "Allow Preset Wands",
    Tooltip = "Off: Auto Enchant never rolls a wand that is equipped, saved in a preset or an Auto Hunt pair",
    Default = S.enchantAllowTeam,
    Callback = function(v) S.enchantAllowTeam = v == true; S.nextEnchant = 0; RX.savePrefs() end,
})
ui.autoEnchantToggle = EnchantBox:AddToggle("AutoEnchant", {
    Text = "Auto Enchant",
    Default = S.autoEnchant,
    Callback = function(v)
        S.autoEnchant = v == true
        S.nextEnchant = 0
        if v and S.autoHunt then
            RX.setAutoHunt(false)
            if ui.autoHuntToggle then pcall(function() ui.autoHuntToggle:SetValue(false) end) end
        end
        if v then S.enchantSession = 0 else RX.releaseStation("enchant") end
        RX.savePrefs()
    end,
})
local EnchantStatus = UI:StatusBox(EnchantTab, "Right", "Enchant", "settings")
ui.eTiles = UI.Tiles(EnchantStatus, { Columns = 3, Items = {
    { Key = "rolls", Label = "Rolls", Value = "0" },
    { Key = "spent", Label = "Gems spent", Value = "0" },
    { Key = "hits", Label = "Hits", Value = "0" },
} })
ui.eGoal = UI.ProgressCard(EnchantStatus, { Title = "Goal", Right = "—", Progress = 0 })
ui.eTarget = UI.Row(EnchantStatus, { Label = "Wand", Value = "—" })
ui.eSlot1 = UI.Row(EnchantStatus, { Label = "Slot 1", Right = "Badge", Value = "—", Tone = "Muted" })
ui.eSlot2 = UI.Row(EnchantStatus, { Label = "Slot 2", Right = "Badge", Value = "—", Tone = "Muted" })
ui.eCost = UI.Row(EnchantStatus, { Label = "Next roll", Value = "—" })
ui.eChance = UI.Row(EnchantStatus, { Label = "Chance / roll", Value = "—" })
ui.eEstimate = UI.Row(EnchantStatus, { Label = "Expected cost", Value = "—" })
ui.ePhase = UI.Row(EnchantStatus, { Label = "Status", Value = "—" })
ui.eLast = UI.Row(EnchantStatus, { Label = "Last roll", Value = "—", Last = true })
ui.eHistory = UI.ValueList(EnchantStatus, { Empty = "No rare rolls yet" })
do
local HuntBox = UI:ControlBox(EnchantTab, "Left", "Auto Hunt", "search")
HuntBox:AddLabel("Builds the 12-enchant plan (Celestial Bond, 3 Secret Hunter, 3 Twin Star, 3 Lucky III, Four-Leaf, Prismatic Surge) one copy at a time: opens slot 2, lands two different plan enchants, locks the copy, then moves on. A copy is dropped only if its next roll reaches Next Copy At. While on, this wand is kept out of machines and Sell Duplicates.", true)
RX.huntBaseMap = {}
RX.huntBaseValues = function()
    local vals, current = {}, nil
    table.clear(RX.huntBaseMap)
    for _, b in ipairs(RX.huntBases()) do
        local label = RX.wandName(b)
        if RX.huntBaseMap[label] then label = label .. " (" .. b .. ")" end
        RX.huntBaseMap[label] = b
        vals[#vals + 1] = label
        if b == S.huntBase then current = label end
    end
    return vals, current
end
ui.huntGoalDropdown = HuntBox:AddDropdown("HuntGoal", {
    Text = "Hunt Goal",
    Values = RX.HUNT_GOALS,
    Default = S.huntGoal,
    Callback = function(v)
        if table.find(RX.HUNT_GOALS, v) and v ~= S.huntGoal then
            S.huntGoal = v
            S.huntSkip, S.huntNeedNow, S.huntNeedIdle, S.huntWork, S.huntFocus = {}, nil, nil, nil, ""
            RX.savePrefs()
            task.defer(function() pcall(RX.saveUiConfig) end)
        end
    end,
})
do
    local vals, current = RX.offThread(RX.huntBaseValues)
    vals = vals or {}
    ui.huntBaseDropdown = HuntBox:AddDropdown("HuntBase", {
        Text = "Base Wand",
        Values = vals,
        Default = current,
        Searchable = true,
        Callback = function(v)
            local b = v and RX.huntBaseMap[v]
            if b and b ~= S.huntBase then
                S.huntBase = b
                S.huntSkip, S.huntNeedNow, S.huntNeedIdle, S.huntWork, S.huntFocus = {}, nil, nil, nil, ""
                RX.savePrefs()
            end
        end,
    })
end
RX.amountInput = function(idx, text, field, placeholder, tooltip, after)
    local busy = false
    local box
    box = HuntBox:AddInput(idx, {
        Text = text,
        Default = RX.fmt(S[field]),
        Placeholder = placeholder,
        Tooltip = tooltip,
        Finished = true,
        ClearTextOnFocus = false,
        Callback = function(v)
            if busy then return end
            local n = RX.parseAmount(v)
            busy = true
            if n then
                S[field] = math.max(0, n)
                if after then after() end
                RX.savePrefs()
                RX.say(text .. ": " .. RX.fmt(S[field]))
            else
                RX.say("Could not read \"" .. tostring(v) .. "\" (use 200M, 1.5B, 2T)")
            end
            pcall(function() box:SetValue(RX.fmt(S[field])) end)
            busy = false
        end,
    })
    return box
end
ui.huntMaxCostInput = RX.amountInput("HuntMaxCostInput", "Next Copy At (Gems per roll)", "huntMaxCost", "ex: 20M",
    "When the copy's next roll costs this much it is dropped and the next copy is used. Accepts 20M, 1B, 1.5B...",
    function() S.huntSkip = {} end)
ui.huntLowInput = RX.amountInput("HuntLowInput", "Farm when Gems below", "huntLowGems", "ex: 5B",
    "Below this the Farm preset is worn and the farm runs. Accepts 500M, 5B, 1.5T...")
ui.huntResumeInput = RX.amountInput("HuntResumeInput", "Resume Hunt at Gems", "huntResumeGems", "ex: 40B",
    "Farming stops and the hunt goes on once Gems reach this. Accepts 500M, 40B, 1T...")
RX.farmPresetValues = function()
    local vals = { "None" }
    for _, n in ipairs(RX.PRESET_NAMES) do vals[#vals + 1] = n end
    return vals
end
ui.farmPresetDropdown = HuntBox:AddDropdown("HuntFarmPreset", {
    Text = "Farm Preset (worn when Gems run low)",
    Values = RX.farmPresetValues(),
    Default = S.farmPreset,
    Callback = function(v) S.farmPreset = v and table.find(RX.farmPresetValues(), v) and v or "None"; S.presetPaintAt = 0; RX.savePrefs() end,
})
ui.huntTeamPresetDropdown = HuntBox:AddDropdown("HuntTeamPreset", {
    Text = "Save Hunt Team to",
    Values = RX.farmPresetValues(),
    Default = S.huntTeamPreset,
    Callback = function(v) S.huntTeamPreset = v and table.find(RX.farmPresetValues(), v) and v or "None"; S.huntTeamSig = nil; S.presetPaintAt = 0; RX.savePrefs() end,
})
ui.autoHuntToggle = HuntBox:AddToggle("AutoHunt", {
    Text = "Auto Hunt",
    Default = S.autoHunt,
    Callback = function(v) RX.setAutoHunt(v == true) end,
})

local PresetBox = UI:ControlBox(EnchantTab, "Left", "Team Presets", "users")
ui.presetDropdown = PresetBox:AddDropdown("PresetSlot", {
    Text = "Preset",
    Values = RX.PRESET_NAMES,
    Default = S.presetSel,
    Callback = function(v) S.presetSel = v and table.find(RX.PRESET_NAMES, v) and v or "Preset 1"; S.presetPaintAt = 0; RX.savePrefs() end,
})
UI.ButtonRow(PresetBox, {
    { Text = "Save Worn Team", Func = function() RX.savePreset(S.presetSel) end },
    { Text = "Equip Preset", Func = function() task.spawn(function() local _, m = RX.applyPreset(S.presetSel); RX.say(tostring(m)); task.wait(1); S.presetPaintAt = 0 end) end },
})
UI.ButtonRow(PresetBox, {
    { Text = "Clear Preset", Func = function() S.presets[S.presetSel] = nil; S.presetSavedAt[S.presetSel] = nil; RX.savePrefs(); RX.saveUiConfig(); S.presetPaintAt = 0; RX.say(S.presetSel .. " cleared") end },
})

local HuntStatus = UI:StatusBox(EnchantTab, "Right", "Auto Hunt", "search")
ui.hTiles = UI.Tiles(HuntStatus, { Columns = 3, Items = {
    { Key = "rolls", Label = "Rolls", Value = "0" },
    { Key = "spent", Label = "Gems spent", Value = "0" },
    { Key = "locked", Label = "Locked", Value = "0" },
} })
ui.hGoal = UI.ProgressCard(HuntStatus, { Title = "Plan", Right = "—", Progress = 0 })
ui.hPlan = UI.ValueList(HuntStatus, { Empty = "—" })
ui.hPool = UI.Row(HuntStatus, { Label = "Pool", Value = "—" })
ui.hCopy = UI.Row(HuntStatus, { Label = "Copy", Value = "—" })
ui.hCost = UI.Row(HuntStatus, { Label = "Next roll / limit", Value = "—" })
ui.hPreset = UI.Row(HuntStatus, { Label = "Farm preset", Value = "—" })
ui.hPhase = UI.Row(HuntStatus, { Label = "Status", Value = "—" })
ui.hLast = UI.Row(HuntStatus, { Label = "Last roll", Value = "—", Last = true })
ui.hHistory = UI.ValueList(HuntStatus, { Empty = "Nothing found yet" })
local PresetStatus = UI:StatusBox(EnchantTab, "Right", "Team Presets", "users")
ui.prSaved = UI.ValueList(PresetStatus, { Empty = "No presets" })
ui.prTitle = UI.Row(PresetStatus, { Label = "Showing", Value = "—" })
ui.prDetail = UI.ValueList(PresetStatus, { Empty = "This preset is empty: equip a team and press Save Worn Team" })
end

--// ===================== REWARDS TAB =====================
local RewardsTab = Window:AddTab("Rewards", "gift")
local RewardsBox = UI:ControlBox(RewardsTab, "Left", "Rewards", "gift")
ui.autoClaimsToggle = RewardsBox:AddToggle("AutoClaims", {
    Text = "Auto Claims",
    Default = S.autoClaims,
    Callback = function(v) S.autoClaims = v == true; S.lastClaims = 0; RX.savePrefs() end,
})
ui.claimNowButton = RewardsBox:AddButton({
    Text = "Claim Now",
    Func = function() task.spawn(function() pcall(RX.claimAll, false) end) end,
})
ui.redeemButton = RewardsBox:AddButton({
    Text = "Redeem RELEASE",
    Func = function() task.spawn(function() RX.redeemCodes() end) end,
})
local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Rewards", "gift")
ui.rLast = UI.Row(RewardsStatus, { Label = "Last", Value = "—" })
ui.rSell = UI.Row(RewardsStatus, { Label = "Sell Dupes", Value = "—", Last = true })

--// ===================== TELEPORT TAB =====================
local TeleportTab = Window:AddTab("Teleport", "map-pin")
local TpBox = UI:ControlBox(TeleportTab, "Left", "Teleport", "map-pin")
ui.tpAreaDropdown = TpBox:AddDropdown("TpArea", {
    Text = "Area",
    Values = AREA_VALUES,
    Default = tostring(S.summonArea),
    Callback = function(v) S.tpArea = math.clamp(tonumber(v) or 1, 1, 10) end,
})
TpBox:AddButton({
    Text = "Go Area",
    Func = function()
        local area = math.clamp(tonumber(S.tpArea) or 1, 1, 10)
        local ok, res = RX.area(area)
        RX.say(ok and type(res) == "table" and (res.ok and ("Area " .. area) or tostring(res.reason or "failed")) or tostring(res))
    end,
})
local TP_SPOTS = {
    { "Merchant", "Merchant" }, { "Enchanting", "Enchanting" },
    { "Gold Machine", "GoldFuse" }, { "Diamond Machine", "DiamondFuse" }, { "Rainbow Machine", "RainbowFuse" },
    { "Dig", "Dig" }, { "Fishing", "Fishing" },
}
for _, item in ipairs(TP_SPOTS) do
    TpBox:AddButton({
        Text = item[1],
        Func = function()
            local ok, res = RX.spot(item[2])
            RX.say(ok and type(res) == "table" and (res.ok and ("Teleport: " .. item[1]) or tostring(res.reason or "failed")) or tostring(res))
        end,
    })
end
local TpStatus = UI:StatusBox(TeleportTab, "Right", "Position", "compass")
ui.tpPos = UI.Row(TpStatus, { Label = "Position", Value = "—" })
ui.tpZone = UI.Row(TpStatus, { Label = "Zone", Value = "—", Last = true })

--// ===================== CONFIG TAB =====================
local ConfigTab = Window:AddTab("Config", "settings")
local MenuBox = UI:ControlBox(ConfigTab, "Left", "Menu", "monitor")
MenuBox:AddLabel("Toggle UI"):AddKeyPicker("MenuKeybind", {
    Default = "RightControl",
    NoUI = true,
    Text = "Toggle UI",
    Mode = "Toggle",
})
ui.antiAfkToggle = MenuBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v) S.antiAfk = v == true; RX.savePrefs() end,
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
        local c = rawget(getgenv(), "__FrutuosoSummonAWandControl")
        if c then pcall(function() c:Invoke("Unload") end) else pcall(function() Library:Unload() end) end
    end,
})
local ThemeManager = Library.ThemeManager
local SaveManager = Library.SaveManager
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
-- HuntGoal lives in the script prefs only: an old autoload config must not put it back to the
-- full-team plan a few seconds after every load
-- SellWands: picks live in prefs (sellWandKeys) and the list is rebuilt per area; a config saved
-- with an empty list wiped the picks on every load (Auto Sell then sold nothing)
SaveManager:SetIgnoreIndexes({ "MenuKeybind", "HuntGoal", "SellWands" })
ThemeManager:SetFolder("FrutuosoHUB")
SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
SaveManager:BuildConfigSection(ConfigTab)
ThemeManager:ApplyToTab(ConfigTab)

--// ===================== LABEL REFRESH =====================
RX.refreshLabels = function()
    local ok, err = pcall(function()
    local ess, gems = RX.ledger("Essence"), RX.ledger("Gems")
    local area = RX.areaUnlocked()
    local pos = P.Character and P.Character:FindFirstChild("HumanoidRootPart") and P.Character.HumanoidRootPart.Position
    if ui.farmTiles then
        pcall(function() ui.farmTiles:Set("essence", RX.fmt(ess)) end)
        pcall(function() ui.farmTiles:Set("gems", RX.fmt(gems)) end)
        pcall(function() ui.farmTiles:Set("rolls", tostring(S.rolls)) end)
        pcall(function() ui.farmTiles:Set("crafts", tostring(S.crafts)) end)
    end
    if ui.fPhase then ui.fPhase:SetValue(S.autoFarm and "farming" or S.autoSummon and "summoning" or S.autoMachine and "machine" or S.autoFish and "fishing" or S.autoDig and "digging" or S.autoEnchant and "enchant" or "idle") end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end
    if ui.fTarget then ui.fTarget:SetValue(S.autoFarm and ((S.farmTargetName ~= "" and S.farmTargetName or "searching") .. " | broken " .. S.farmBroken .. " (" .. S.farmMutBroken .. " mutated)") or "off") end
    if ui.fAuto then ui.fAuto:SetValue(P:GetAttribute("AutoAttack") == true and "on" or "off") end
    if ui.fSummon then ui.fSummon:SetValue(S.lastSummon ~= "" and S.lastSummon or "—") end
    if ui.fCraft then ui.fCraft:SetValue(S.lastCraft ~= "" and S.lastCraft or "—") end
    if ui.fPotion then ui.fPotion:SetValue(S.lastPotion ~= "" and S.lastPotion or "—") end
    if ui.sArea then ui.sArea:SetValue(tostring(area)) end
    if ui.sCost then ui.sCost:SetValue(RX.fmt(RX.summonCost(math.clamp(tonumber(S.summonArea) or 1, 1, area)))) end
    if ui.sHave then ui.sHave:SetValue(RX.fmt(ess)) end
    if ui.sRolls then ui.sRolls:SetValue(tostring(S.rolls)) end
    if ui.sInv and MOD.Inventory and type(MOD.Inventory.capacity) == "function" then
        local okC, cap = pcall(MOD.Inventory.capacity, P)
        local okT, tot = pcall(MOD.Inventory.total, P)
        if okC and okT then ui.sInv:SetValue(tostring(tot) .. " / " .. tostring(cap)) end
    end
    if ui.sLast then ui.sLast:SetValue(S.lastSummon ~= "" and S.lastSummon or "—") end
    if ui.fUpgrade then ui.fUpgrade:SetValue(not S.autoUpgrades and "off" or (tostring(S.upgradesBought) .. " | " .. (S.lastUpgrade ~= "" and S.lastUpgrade or "checking"))) end
    if ui.fBubble then ui.fBubble:SetValue(tostring(S.bubbles) .. (S.lastBubble ~= "" and (" | " .. S.lastBubble) or "")) end
    if ui.machineInfo then
        local m = RX.machineList()
        ui.machineInfo:SetValue((#m > 0 and table.concat(m, ", ") or "none") .. " | x" .. tostring(S.machineCount))
    end
    if ui.machineResult then ui.machineResult:SetValue(S.lastCraft ~= "" and S.lastCraft or "—") end
    if ui.machineCrafts then ui.machineCrafts:SetValue(tostring(S.crafts) .. (S.craftFails > 0 and (" (" .. S.craftFails .. " failed)") or "")) end
    if ui.machineChance then
        local c = math.clamp(tonumber(S.machineCount) or 1, 1, 6)
        local tk = RX.tinker()
        ui.machineChance:SetValue(math.floor(RX.craftChance(c) * 100 + 0.5) .. "% with " .. c .. " wands" .. (tk > 0 and (" (tinker +" .. math.floor(tk * 100 + 0.5) .. "%)") or ""))
    end
    if ui.machineHint and os.clock() - (S.machineHintAt or 0) > 2 then
        S.machineHintAt = os.clock()
        local count = math.clamp(tonumber(S.machineCount) or 1, 1, 6)
        local keep = math.max(0, tonumber(S.machineKeep) or 0)
        local parts = {}
        for _, v in ipairs(RX.machineList()) do
            local n = 0
            for _, w in ipairs(RX.eligibleWands(v)) do
                if w.n - keep >= count then n = n + math.floor((w.n - keep) / count) end
            end
            parts[#parts + 1] = v .. " " .. n
        end
        ui.machineHint:SetValue(#parts > 0 and table.concat(parts, " | ") or "—")
        if ui.machineVault then
            local v = RX.vaultRead()
            local nu, nk = 0, {}
            for _ in pairs(v.uids) do nu = nu + 1 end
            for k in pairs(v.keys) do nk[#nk + 1] = RX.wandName(k) end
            ui.machineVault:SetValue(nu .. " wands" .. (#nk > 0 and ("  ·  never fused: " .. table.concat(nk, ", ")) or ""))
        end
    end
    if ui.fishCasts then ui.fishCasts:SetValue(tostring(S.fishCasts)) end
    if ui.fishAuras then ui.fishAuras:SetValue(tostring(S.fishAuras)) end
    if ui.fishLast then ui.fishLast:SetValue(S.lastFish ~= "" and S.lastFish or "—") end
    if ui.fishPotActive and MOD.FishShop then
        local okA, act, left = pcall(MOD.FishShop.active, P)
        left = okA and tonumber(left) or 0
        local exp = tonumber(tostring(P:GetAttribute("FishBoost") or ""):match(":(%d+)"))
        if exp then left = exp - RX.serverNow() end
        ui.fishPotActive:SetValue(okA and act and left > 0 and (tostring(act.rarity) .. " x" .. tostring(act.mult) .. string.format("  %d:%02d", left // 60, left % 60)) or "none")
    end
    if ui.fishPotLast then ui.fishPotLast:SetValue((RX.fishBuyOn() or RX.fishUseOn()) and ((S.lastFishPot ~= "" and S.lastFishPot or "waiting") .. " | bought " .. S.fishPotBought .. " / used " .. S.fishPotUsed) or "off") end
    if ui.digCount then ui.digCount:SetValue(tostring(S.digs)) end
    if ui.digNext then
        local wait = (tonumber(S.digNextAt) or 0) - RX.serverNow()
        ui.digNext:SetValue(not S.autoDig and "off" or (wait > 0 and (math.floor(wait / 60) .. "m " .. (wait % 60) .. "s") or "now"))
    end
    if ui.digLast then ui.digLast:SetValue(S.lastDig ~= "" and S.lastDig or "—") end
    if ui.auraLast then ui.auraLast:SetValue(not S.autoAuras and "off" or (S.lastAura ~= "" and S.lastAura or "checking")) end
    if ui.pBought then ui.pBought:SetValue(tostring(S.potionsBought) .. " / " .. tostring(S.potionsUsed)) end
    if ui.pLast then ui.pLast:SetValue(S.lastPotion ~= "" and S.lastPotion or "—") end
    if ui.pRestock then
        local left = (tonumber(S.potionRestockAt) or 0) - RX.serverNow()
        ui.pRestock:SetValue(S.potionRestockAt > 0 and left >= 0 and string.format("%dm %02ds", left // 60, left % 60) or "—")
    end
    if ui.pBoost then
        local b = P:GetAttribute("PotionBoosts")
        local txt = "—"
        if type(b) == "string" and #b > 0 then
            local ok, t = pcall(function() return game:GetService("HttpService"):JSONDecode(b) end)
            if ok and type(t) == "table" then
                local ks = {}
                local now = RX.serverNow()
                for kind, v in pairs(t) do
                    local left = type(v) == "table" and (tonumber(v.expires) or 0) - now or 0
                    if left > 0 then
                        local def = MOD.PotionConfig and MOD.PotionConfig.ById and MOD.PotionConfig.ById[v.id]
                        table.insert(ks, tostring(kind) .. " " .. tostring(def and def.rarity or "?") .. " " .. string.format("%d:%02d", left // 60, left % 60))
                    end
                end
                table.sort(ks)
                txt = #ks > 0 and table.concat(ks, " | ") or "none"
            end
        end
        ui.pBoost:SetValue(txt)
    end
    if ui.sSold then ui.sSold:SetValue(S.autoSellWands and ((S.lastSellWands ~= "" and S.lastSellWands or "waiting") .. "  ·  total " .. S.sellWandSold) or "off") end
    if ui.eTarget and (os.clock() - (S.enchantUiAt or 0) > 0.9) then
        S.enchantUiAt = os.clock()
        pcall(RX.enchantPaint)
        pcall(RX.huntPaint)
        pcall(RX.indexPaint)
        pcall(RX.presetPaint)
    end
    if ui.rLast then ui.rLast:SetValue(S.lastClaimsMsg ~= "" and tostring(S.lastClaimsMsg):sub(1, 80) or "—") end
    if ui.rSell then ui.rSell:SetValue(S.lastSellMsg ~= "" and tostring(S.lastSellMsg):sub(1, 80) or "—") end
    if ui.tpPos then ui.tpPos:SetValue(pos and string.format("%d,%d,%d", math.floor(pos.X), math.floor(pos.Y), math.floor(pos.Z)) or "—") end
    if ui.tpZone then ui.tpZone:SetValue(tostring(P:GetAttribute("_Zone") or "—")) end
    end)
    if not ok then S.labelErr = tostring(err) end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoSummonAWandState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")
local control = Instance.new("BindableFunction")
control.Name = "FrutuosoSummonAWandControl"
control.Parent = stateGui
getgenv().__FrutuosoSummonAWandControl = control

local function unload()
    if not S.alive then return true end
    S.autoSummon, S.autoMachine, S.autoBuyPotions, S.autoUsePotions, S.autoEnchant, S.autoClaims, S.autoSellDupes, S.keepAutoAttack = false, false, false, false, false, false, false, false
    S.autoHunt = false
    S.autoIndex = false
    S.autoFish, S.autoDig, S.autoAuras, S.autoBubbles, S.autoFarm, S.autoUpgrades = false, false, false, false, false, false
    S.alive = false
    pcall(function() UI:Destroy() end)
    for _, conn in ipairs(S.connections) do pcall(function() conn:Disconnect() end) end
    table.clear(S.connections)
    if rawget(getgenv(), "__FrutuosoSummonAWandControl") == control then getgenv().__FrutuosoSummonAWandControl = nil end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    return {
        ok = true, alive = S.alive, placeId = S.placeId,
        autoFarm = S.autoFarm, farmArea = S.farmArea, farmTarget = S.farmTargetName, farmBroken = S.farmBroken,
        autoAttack = P:GetAttribute("AutoAttack") == true, keepAutoAttack = S.keepAutoAttack,
        autoSellWands = S.autoSellWands, sellWandKeys = S.sellWandKeys, sellWandSold = S.sellWandSold, lastSellWands = S.lastSellWands,
        autoSummon = S.autoSummon, summonArea = S.summonArea, summonCount = S.summonCount, summonReserve = S.summonReserve, rolls = S.rolls, lastSummon = S.lastSummon,
        autoMachine = S.autoMachine, machineVariant = S.machineVariant, machineKey = S.machineKey, machineCount = S.machineCount, crafts = S.crafts, lastCraft = S.lastCraft,
        autoBuyPotions = S.autoBuyPotions, potionBuyTypes = S.potionBuyTypes, potionBuyRarities = S.potionBuyRarities, potionUseTypes = S.potionUseTypes, potionsUsed = S.potionsUsed, potionsBought = S.potionsBought, lastPotion = S.lastPotion,
        autoEnchant = S.autoEnchant, enchantWand = S.enchantWand, enchantPlan = S.enchantPlan, enchantPhase = S.enchantPhase, enchants = S.enchants, enchantHits = S.enchantHits, enchantSpent = S.enchantSpent, lastEnchant = S.lastEnchant,
        autoClaims = S.autoClaims, autoSellDupes = S.autoSellDupes,
        autoHunt = S.autoHunt, huntBase = S.huntBase, huntPhase = S.huntPhase, huntRolls = S.huntRolls, huntSpent = S.huntSpent, huntKeep = S.huntKeep, huntFarming = S.huntFarming, huntLast = S.huntLast,
        machineSet = RX.machineList(), machineKeep = S.machineKeep, craftFails = S.craftFails, craftChance = RX.craftChance(S.machineCount),
        antiAfk = S.antiAfk, antiAfkCount = S.antiAfkCount,
        fishPotBought = S.fishPotBought, fishPotUsed = S.fishPotUsed, lastFishPot = S.lastFishPot,
        autoUpgrades = S.autoUpgrades, upgradesBought = S.upgradesBought, lastUpgrade = S.lastUpgrade,
        autoBubbles = S.autoBubbles, autoAuras = S.autoAuras, auraEquips = S.auraEquips, lastAura = S.lastAura, bubbles = S.bubbles, lastBubble = S.lastBubble, questClaims = S.questClaims,
        autoFish = S.autoFish, fishCasts = S.fishCasts, fishAuras = S.fishAuras, lastFish = S.lastFish,
        autoDig = S.autoDig, digs = S.digs, digNextAt = S.digNextAt, lastDig = S.lastDig,
        essence = RX.ledger("Essence"), gems = RX.ledger("Gems"), areaUnlocked = RX.areaUnlocked(),
        message = S.message,
    }
end

local TOGGLE_KEYS = {
    keepAutoAttack = "autoAttackToggle", farmMutations = "farmMutToggle", calmSummon = "calmSummonToggle", fuseWhenFull = "fuseWhenFullToggle", autoSummon = "autoSummonToggle", autoMachine = "autoMachineToggle",
    autoBuyPotions = "autoBuyPotionsToggle", autoUsePotions = "autoUsePotionsToggle", autoEnchant = "autoEnchantToggle", enchantAllowTeam = "enchantAllowTeamToggle", autoSellWands = "autoSellWandsToggle", sellWandVariants = "sellWandVariantsToggle", enchantUnlock = "enchantUnlockToggle",
    autoClaims = "autoClaimsToggle", autoSellDupes = "autoSellDupesToggle", autoHunt = "autoHuntToggle", autoIndex = "autoIndexToggle", indexSell = "indexSellToggle",
    autoDig = "autoDigToggle", autoBubbles = "autoBubblesToggle", autoAuras = "autoAurasToggle", autoUpgrades = "autoUpgradesToggle", antiAfk = "antiAfkToggle",
}
local SLIDER_KEYS = {
    summonReserve = { "summonReserveSlider", 0, 2e9 }, potionReserve = { "potionReserveSlider", 0, 1e8 }, machineCount = { "machineCountSlider", 1, 6 },
    machineKeep = { "machineKeepSlider", 0, 50 },
    upgradeReserve = { "upgradeReserveSlider", 0, 1e8 },
    enchantReserve = { "enchantReserveSlider", 0, 2e9 }, enchantMaxCost = { "enchantMaxCostSlider", 0, 1e8 }, enchantMaxRolls = { "enchantMaxRollsSlider", 0, 2000 },
}

control.OnInvoke = function(cmd, arg)
    local ok, res = pcall(function()
        if cmd == "Status" then
            return RX.statusTable()
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if TOGGLE_KEYS[k] then
                        S[k] = v == true
                        if ui[TOGGLE_KEYS[k]] then pcall(function() ui[TOGGLE_KEYS[k]]:SetValue(v == true) end) end
                    elseif SLIDER_KEYS[k] then
                        local spec = SLIDER_KEYS[k]
                        S[k] = math.clamp(tonumber(v) or 0, spec[2], spec[3])
                        if ui[spec[1]] then pcall(function() ui[spec[1]]:SetValue(S[k]) end) end
                    elseif k == "summonArea" then
                        S.summonArea = math.clamp(tonumber(v) or 1, 1, 10)
                        if ui.summonAreaDropdown then pcall(function() ui.summonAreaDropdown:SetValue(tostring(S.summonArea)) end) end
                    elseif k == "summonCount" then
                        S.summonCount = tostring(tonumber(v) or 1)
                        if ui.summonCountDropdown then pcall(function() ui.summonCountDropdown:SetValue(S.summonCount) end) end
                    elseif k == "potionBuyTypes" or k == "potionBuyRarities" or k == "potionUseTypes" then
                        local set = {}
                        for _, name in ipairs(type(v) == "table" and v or {}) do set[#set + 1] = tostring(name) end
                        S[k] = set
                        local dd = ({ potionBuyTypes = "potionBuyTypesDropdown", potionBuyRarities = "potionBuyRaritiesDropdown", potionUseTypes = "potionUseTypesDropdown" })[k]
                        if ui[dd] then
                            local m = {}
                            for _, name in ipairs(set) do m[name] = true end
                            pcall(function() ui[dd]:SetValue(m) end)
                        end
                    elseif k == "autoFarm" then
                        RX.setAutoFarm(v == true)
                        if ui.autoFarmToggle then pcall(function() ui.autoFarmToggle:SetValue(S.autoFarm) end) end
                    elseif k == "farmArea" then
                        S.farmArea = math.clamp(tonumber(v) or 0, 0, 10)
                        if S.farmArea == 0 then S.farmHomeZone = tonumber(P:GetAttribute("_Zone")) or 1 end
                        S.farmTarget = nil
                        if ui.farmAreaDropdown then pcall(function() ui.farmAreaDropdown:SetValue(S.farmArea > 0 and tostring(S.farmArea) or "Current") end) end
                    elseif k == "autoFish" then
                        RX.setAutoFish(v == true)
                        if ui.autoFishToggle then pcall(function() ui.autoFishToggle:SetValue(S.autoFish) end) end
                    elseif k == "machineSet" then
                        local set = {}
                        for _, name in ipairs(type(v) == "table" and v or {}) do
                            if name == "Gold" or name == "Diamond" or name == "Rainbow" then set[#set + 1] = name end
                        end
                        S.machineSet = set
                        S.machineCursor = 0
                        if ui.machineSetDropdown then
                            local m = {}
                            for _, name in ipairs(set) do m[name] = true end
                            pcall(function() ui.machineSetDropdown:SetValue(m) end)
                        end
                    elseif k == "machineKey" then
                        S.machineKey = tostring(v or "")
                    end
                end
                RX.savePrefs()
            end
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "summonNow" then return { ok = RX.doSummon(S.summonCount, S.summonArea, false) } end
            if action == "buyPotion" then return { ok = RX.buyPotion(false) } end
            if action == "claim" then RX.claimAll(false); return { ok = true } end
            if action == "redeem" then task.spawn(function() RX.redeemCodes() end); return { ok = true } end
            if action == "sellDupes" then return { ok = RX.sellDupes() } end
            if action == "tpMerchant" then return { ok = RX.spot("Merchant") } end
            if action == "tpEnchant" then return { ok = RX.spot("Enchanting") } end
            if action == "tpGold" then return { ok = RX.spot("GoldFuse") } end
            if action == "tpDiamond" then return { ok = RX.spot("DiamondFuse") } end
            if action == "tpRainbow" then return { ok = RX.spot("RainbowFuse") } end
            if action == "craft" then return { ok = RX.craft(false) } end
            if action == "fishOnce" then return { ok = RX.fishOnce() } end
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
for field, key in pairs(TOGGLE_KEYS) do
    if ui[key] then pcall(function() ui[key]:SetValue(S[field] == true) end) end
end
for field, spec in pairs(SLIDER_KEYS) do
    if ui[spec[1]] then pcall(function() ui[spec[1]]:SetValue(S[field]) end) end
end
for _, spec in ipairs({
    { "summonAreaDropdown", tostring(S.summonArea) }, { "summonCountDropdown", tostring(S.summonCount) },

    { "enchantPlanDropdown", S.enchantPlan },
}) do
    if spec[2] ~= nil and ui[spec[1]] then pcall(function() ui[spec[1]]:SetValue(spec[2]) end) end
end
for _, spec in ipairs({
    { "potionBuyTypesDropdown", S.potionBuyTypes }, { "potionBuyRaritiesDropdown", S.potionBuyRarities },
    { "potionUseTypesDropdown", S.potionUseTypes },
    { "enchantTargets1Dropdown", S.enchantTargets1 }, { "enchantTargets2Dropdown", S.enchantTargets2 }, { "enchantProtectDropdown", S.enchantProtect },
}) do
    local d = ui[spec[1]]
    if d and type(spec[2]) == "table" then
        local m = {}
        for _, name in ipairs(spec[2]) do m[tostring(name)] = true end
        pcall(function() d:SetValue(m) end)
    end
end
-- Auto Hunt / presets: the UI is built before the prefs are read, so show the saved values
do
    if ui.huntBaseDropdown then
        local vals, current = RX.offThread(RX.huntBaseValues)
        if vals then pcall(function() ui.huntBaseDropdown:SetValues(vals) end) end
        if current then pcall(function() ui.huntBaseDropdown:SetValue(current) end) end
    end
    for _, spec in ipairs({
        { "farmPresetDropdown", S.farmPreset }, { "huntTeamPresetDropdown", S.huntTeamPreset }, { "huntGoalDropdown", S.huntGoal }, { "presetDropdown", S.presetSel },
        { "huntMaxCostInput", RX.fmt(S.huntMaxCost) }, { "indexBudgetInput", RX.fmt(S.indexBudget) }, { "huntLowInput", RX.fmt(S.huntLowGems) }, { "huntResumeInput", RX.fmt(S.huntResumeGems) },
    }) do
        if ui[spec[1]] and spec[2] ~= nil then pcall(function() ui[spec[1]]:SetValue(spec[2]) end) end
    end
    S.presetPaintAt = 0
end
if ui.machineSetDropdown then
    local m = {}
    for _, name in ipairs(RX.machineList()) do m[name] = true end
    pcall(function() ui.machineSetDropdown:SetValue(m) end)
end
pcall(RX.hookBubbles)
if ui.farmAreaDropdown then pcall(function() ui.farmAreaDropdown:SetValue((tonumber(S.farmArea) or 0) > 0 and tostring(S.farmArea) or "Current") end) end
if S.autoFarm then RX.setAutoFarm(true) end
if ui.autoFarmToggle then pcall(function() ui.autoFarmToggle:SetValue(S.autoFarm) end) end
pcall(RX.hookVariants)
pcall(RX.hookCinematic)
pcall(RX.hookAntiAfk)
task.spawn(function() task.wait(1.5); pcall(RX.refreshEnchantWands); pcall(RX.refreshSellWandList) end)
RX.startFarmLoop()
if S.autoFish then
    S.autoFish = false
    RX.setAutoFish(true)
end
if ui.autoFishToggle then pcall(function() ui.autoFishToggle:SetValue(S.autoFish) end) end

-- Delta: the label / paint loops read game modules and then call the UIKit setters
-- in the same thread; on Delta that thread loses the Plugin capability after the first game
-- call and every setter fails silently (all status rows stay "-"). The display-only UIKit
-- components (Row, Tiles, ProgressCard, ValueList, Chips) are wrapped so their setters only
-- queue the call; the UI thread started at the top of the script (still clean, never running
-- game code) applies them. Library controls (Toggle/Dropdown/...) are not wrapped:
-- their SetValue fires callbacks that may run game code.
RX.UI_METHODS = { "SetValue", "Set", "SetItems", "SetChips", "SetBadge", "SetLabel", "SetVisible" }
RX.wrapUiComponent = function(obj)
    if type(obj) ~= "table" or obj.Type ~= nil or rawget(obj, "__queued") then return end
    rawset(obj, "__queued", true)
    for _, m in ipairs(RX.UI_METHODS) do
        local f = obj[m]
        if type(f) == "function" then
            obj[m] = function(...)
                local q = RX.uiQueue
                q[#q + 1] = { f = f, args = table.pack(...) }
                if #q > 4000 then table.remove(q, 1) end
            end
        end
    end
end
for _, obj in pairs(ui) do pcall(RX.wrapUiComponent, obj) end

getgenv().__frutuosoSummonAWandDebug = { RX = RX, S = S, ui = ui, Rem = Rem, MOD = MOD }
pcall(function() if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end end)
Library.ToggleKeybind = Library.Options.MenuKeybind
pcall(function() Library:SetAdaptiveSize(true) end)
pcall(function() Library:SetToggleButtonVisible(true) end)
pcall(function() Library:SetIslandEnabled(true) end)
pcall(RX.refreshLabels)

-- Auto Summon on its own short loop: the server takes a new summon ~2.27 s (SummonConfig.MIN_GAP)
-- after the last accepted one, the shared 0.35 s loop (and its slower jobs) added up to ~0.5 s
task.spawn(function()
    while S.alive do
        pcall(RX.summonTick)
        task.wait(0.05)
    end
end)
task.spawn(function()
    while S.alive do
        pcall(RX.autoAttackTick)
        pcall(RX.indexTick)
        pcall(RX.machineTick)
        pcall(RX.digTick)
        pcall(RX.aurasTick)
        pcall(RX.upgradeTick)
        pcall(RX.fishPotionTick)
        pcall(RX.fishTick)
        pcall(RX.potionTick)
        pcall(RX.enchantTick)
        pcall(RX.claimTick)
        pcall(RX.vaultLockTick)
        pcall(RX.sellWandsTick)
        task.wait(0.35)
    end
end)
-- Auto Hunt has its own loop: in the shared loop every roll waited for summon / machines /
-- index / fish / potions / claims / sell, which on phones (Delta) added tens of seconds.
-- huntTick paces itself with S.nextHunt and shares the station through RX.holdStation.
task.spawn(function()
    while S.alive do
        pcall(RX.huntTick)
        task.wait()
    end
end)
task.spawn(function()
    while S.alive do
        pcall(RX.refreshLabels)
        task.wait(0.4)
    end
end)

print("[Frutuoso HUB] Summon A Wand loaded (" .. tostring(game.PlaceId) .. ")")
