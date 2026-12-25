-- [[ Frutuoso HUB - Loot Pixel Dungeons! ]]
-- Official Loot Pixel Dungeons! script (place 122896380254082, Tiny Tavern).
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm - Rewards - Gear - Player - Config
-- Headless control: ScreenGui FrutuosoLootPixelState > BindableFunction
--   FrutuosoLootPixelControl
--   Status - Configure - Start - Stop - Fire - Unload
--
-- Verified live (placeVersion 850): the whole game runs in the UI.
--   * workspace only has Terrain; LocalPlayer.Character is nil.
--   * State: LocalPlayer attrs (Level, XP, XPNext, Gold, HP, MaxHP, Class, Race,
--     Power, AttackType, AttackSpeedMult, PetAttackSpeedMult, Abilities, Slots,
--     CD_<ability>, Party, PartyId, PartyLeader, Zone, X, Z, FX, FZ, StatPoints,
--     Inventory, Gear) and PixelDungeon attrs (Dungeon, Difficulty, InLobby,
--     RoomId, RoomIndex, Wave, WaveCount, DoorOpen, HubActive, Leader).
--   * Runs: PixelDungeon.Runs.R#### (Leader, Dungeon, Difficulty, RoomId,
--     RoomIndex, RoomCount, Wave, WaveCount, DoorOpen, Cleared, Hardcore).
--   * Enemies: PixelDungeon.Entities folders with Kind, X, Z, HP, MaxHP, Run.
--   * Enter a run: Hub:InvokeServer("partyCreate", {minLevel, dungeon,
--     difficulty, public}) -> Hub:InvokeServer("partyStart") -> run lobby
--     (Zone="run", InLobby=true) -> Remotes.Run:FireServer("start", diff).
--     Run:FireServer("start") without being party leader answers the toast
--     "ONLY THE PARTY LEADER CAN CHOOSE".
--   * Move:FireServer(x, z, fx, fz, "walk", false, nil) (speed = Shared.PLAYER
--     .speed, collision via Shared.resolveMove(x, z, dx, dz)).
--   * Attack:FireServer(fx, fz, x, z) (ItemData.ATTACKS[AttackType]: range,
--     cooldown). Ability:FireServer(name, aimX, aimZ, x, z). Combat:
--     FireServer("finisher") when PartyMeter is full.
--   * Inventory:FireServer("equip", id, slot) with QoL.bestPlan(inv, level).

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local P = Players.LocalPlayer

local PLACE_ID = 122896380254082
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev"
    .. "/dl/games/loot_pixel_dungeons.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoLootPixelState")
        if state then
            local c = state:FindFirstChild("FrutuosoLootPixelControl")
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
task.wait(0.4)

--// ===================== LOADS THE FRUTUOSO HUB =====================
local WORKER_BASE = "https://frutuoso-keys.frutuosohub.workers.dev"
local function fetchRemoteSource(urls, minBytes)
    local lastErr = "no source tried"
    for _, url in ipairs(urls or {}) do
        local sep = url:find("?", 1, true) and "&" or "?"
        for attempt = 1, 2 do
            local okGet, fetched = pcall(function()
                return game:HttpGet(url .. sep .. "t=" .. os.time())
            end)
            if okGet and type(fetched) == "string" and #fetched >= minBytes
                and not fetched:find("^404") then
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
    "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB"
        .. "/main/Library.lua",
}
local librarySource, libFetchErr = fetchRemoteSource(LIB_URLS, 700000)
if not librarySource and typeof(readfile) == "function" then
    local okRead, localSource = pcall(function()
        return readfile("FrutuosoHUB/Library.lua")
    end)
    if okRead and type(localSource) == "string" and #localSource >= 700000 then
        librarySource = localSource
    else
        libFetchErr = tostring(libFetchErr) .. "; readfile FrutuosoHUB/Library.lua: "
            .. tostring((okRead and type(localSource) == "string") and (#localSource .. " bytes") or "failed")
    end
end
assert(librarySource, "[Frutuoso HUB] failed to load the Library (last source: "
    .. tostring(libFetchErr) .. ")")
local libFn, libErr = loadstring(librarySource, "=FrutuosoHUB")
assert(libFn, "Failed to compile Frutuoso HUB: " .. tostring(libErr))
local Library = libFn()
assert(Library and Library.CreateWindow, "Frutuoso HUB did not load")

local UIKIT_URLS = {
    WORKER_BASE .. "/dl/games/ui_kit.lua",
    "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB"
        .. "/main/UIKit.luau",
}
local function loadUIKit()
    local source, fetchErr = fetchRemoteSource(UIKIT_URLS, 60000)
    if not source and typeof(readfile) == "function" then
        local okRead, localSource = pcall(function()
            return readfile("FrutuosoHUB/UIKit.luau")
        end)
        if okRead and type(localSource) == "string" and #localSource >= 60000 then
            source = localSource
        else
            fetchErr = tostring(fetchErr) .. "; readfile FrutuosoHUB/UIKit.luau: "
                .. tostring((okRead and type(localSource) == "string") and (#localSource .. " bytes") or "failed")
        end
    end
    assert(source, "FrutuosoUIKit: could not load UIKit.luau (last source: "
        .. tostring(fetchErr) .. ")")
    local fn, err = loadstring(source, "=FrutuosoUIKit")
    assert(fn, "FrutuosoUIKit: " .. tostring(err))
    local UIKit = fn()
    assert(type(UIKit) == "table" and type(UIKit.new) == "function",
        "FrutuosoUIKit: invalid module")
    return UIKit
end
local UIKit = loadUIKit()
local UI = UIKit.new(Library)

--// ===================== STATE =====================
local S = {
    alive = true,
    booted = false,
    -- Farm
    autoRun = false,
    autoCombat = false,
    autoSkills = false,
    autoFinisher = false,
    autoAdvance = false,
    autoDodge = true,
    autoLoot = true,
    autoBoon = true,
    autoTraps = true,
    autoSell = false,
    sellRarities = { Common = true },
    sellWhenFull = false,
    hardcore = false,
    hcChoice = "Take Loot", -- Hardcore "take the loot or face the boss?" card
    hcAt = 0,
    hcNote = "—",
    kiteRange = 5,
    lowHpPct = 35,        -- below this HP % the character backs away from the pack
    arrows = {},          -- enemy projectiles in flight (Fx "arrow")
    lines = {},           -- line telegraphs (Fx "warnLine": Grave Warden beams...)
    runLog = {},          -- last run results (victory / cashout / death / abandon)
    tierBad = {},         -- "dungeon_diff" -> os.clock() until it is skipped by Auto Difficulty
    lastResult = nil, arrowDodges = 0, lowHpCount = 0, lineDodges = 0,
    cleanStreak = {},     -- "dungeon_diff" -> wins in a row without a low-HP moment
    runLowHp = false, diffWhy = "",
    dungeon = "desert",
    difficulty = "easy",
    -- Rewards
    autoDaily = true,
    autoVault = true,     -- free Vault opening in town (every few hours)
    autoCampfire = true,  -- collect the Campfire gold/XP bank
    autoStay = true,      -- claim the Stay Reward when it is ready
    autoBounty = true,    -- claim finished daily bounties, the hunt and the weekly spin
    bountyNote = "—", bountyAt = 0, bountyClaims = 0,
    vaultNote = "—", campNote = "—", stayNote = "—",
    vaultAt = 0, vaultCheckAt = 0, campAt = 0, stayAt = 0,
    hubGoal = nil, hubBlockUntil = 0, hubBlock = { campfire = 0, vault = 0, forge = 0, merchant = 0 },
    autoDiff = false,     -- pick the best dungeon/difficulty for the level and Power
    autoForge = false,    -- forge equipped gear with gold (only 100% chance steps)
    autoMerchant = false, -- buy merchant gear that beats the equipped piece
    keepGold = 10000,     -- gold reserve for forge/merchant/boosts/bag
    -- Shop / events
    autoBoost = false,    -- activate boosts from the bag (bought or event rewards)
    buyBoost = false,     -- also buy boosts with gold (daily limit, above Keep Gold)
    boostKeys = { gold = true, xp = true },
    autoBagRow = false,   -- buy bag rows with gold (above Keep Gold)
    autoMidwinter = true, -- open Midwinter calendar doors
    mwCatchup = true,     -- use catch-ups on missed doors
    mwPiece = "Auto",     -- calendar set piece choice
    mwGot = {},
    codesDone = {},
    boostNote = "—", bagNote = "—", mwNote = "—", codeNote = "—",
    shopAt = 0, mwAt = 0, boostCount = 0, bagRowsBought = 0, mwDoors = 0,
    diffNote = "—", forgeNote = "—", merchNote = "—",
    forgeCheckAt = 0, merchCheckAt = 0, forgeCount = 0, merchCount = 0,
    runsDone = 0, wasInRun = false, gold0 = nil, xpGain = 0, xpPrev = nil,
    -- Gear
    autoEquip = false,
    smartLoot = false,      -- equip anything with more Power, sell the rest (any rarity)
    autoTomes = false,      -- read new skill tomes, sell duplicates
    keepOtherTomes = false, -- keep tomes of other classes instead of selling them
    autoAbilities = false,  -- slot the known skills with the best farm score
    smartNote = "—", tomeNote = "—", abilNote = "—",
    smartAt = 0, smartBag = -1, smartCheck = 0, smartSold = 0, tomesRead = 0, tomesSold = 0, abilAt = 0,
    -- Player
    antiAfk = true,
    afkOrig = false, afkNote = "—", afkAt = 0, afkClickAt = 0,
    autoStats = false,
    statName = "SpellPower",
    -- status
    phase = "idle",
    message = "",
    zone = "—",
    room = "—",
    roomIndex = 0,
    roomCount = 0,
    wave = 0,
    waveCount = 0,
    enemies = 0,
    target = "—",
    hp = 0,
    maxHp = 0,
    gold = 0,
    level = 1,
    xp = 0,
    xpNext = 0,
    runNote = "off",
    dailyNote = "—",
    gearNote = "—",
    statNote = "—",
    skillName = "—",
    boonNote = "—",
    lootNote = "—",
    sellNote = "—",
    sellCount = 0,
    bagCount = 0,
    power = 0,
    -- jobs
    runAt = 0,
    nextAttack = 0,
    skillAt = 0,
    finAt = 0,
    dailyAt = 0,
    equipAt = 0,
    statAt = 0,
    advanceAt = 0,
    -- runtime (drops / warns / boon / dodge)
    drops = {},
    warns = {},
    boon = nil,
    dodgeUntil = 0,
    dodgeX = 1,
    dodgeZ = 0,
    dodgeSide = 1,
    dodgeEnd = 0,
    wind = {},
    dodged = {},
    pinnedAt = 0,
    lootTarget = "—",
    dodgeCount = 0,
    lootCount = 0,
    boonCount = 0,
    sellAt = 0,
    selling = false,
    path = nil,
    movePos = nil,
    spikes = {},
    spikeKey = "",
    hooked = false,
    conns = {},
    -- internals
    _applying = false,
    M = {},
    loopErr = nil,
    -- per account: alt accounts on the same executor used to inherit the main's dungeon,
    -- difficulty and Hardcore (a level 3 account started Crypt runs in Hardcore)
    prefsFile = "FrutuosoLootPixel/prefs_" .. tostring(game:GetService("Players").LocalPlayer.UserId) .. ".json",
    prefsShared = "FrutuosoLootPixel/prefs.json",
}

local PREF_KEYS = {
    "autoRun", "autoCombat", "autoSkills", "autoFinisher", "autoAdvance",
    "autoDodge", "autoLoot", "autoBoon", "autoTraps", "autoSell",
    "sellRarities", "sellWhenFull", "hardcore", "hcChoice", "kiteRange", "lowHpPct",
    "dungeon", "difficulty", "autoDaily", "autoEquip", "antiAfk", "autoStats",
    "autoVault", "autoCampfire", "autoStay", "autoBounty",
    "autoDiff", "autoForge", "autoMerchant", "keepGold",
    "autoBoost", "buyBoost", "boostKeys", "autoBagRow",
    "autoMidwinter", "mwCatchup", "mwPiece", "mwGot", "codesDone",
    "statName", "smartLoot", "autoTomes", "keepOtherTomes", "autoAbilities",
}

local RX = {}
local ui = {}

--// ===================== PREFS =====================
RX.savePrefs = function()
    if not S.booted or not S.alive then return end
    if type(writefile) ~= "function" then return end
    local data = {}
    for _, k in ipairs(PREF_KEYS) do data[k] = S[k] end
    local ok, encoded = pcall(function()
        return game:GetService("HttpService"):JSONEncode(data)
    end)
    if ok and type(encoded) == "string" then
        pcall(function() writefile(S.prefsFile, encoded) end)
    end
end

RX.loadPrefs = function()
    if type(isfile) ~= "function" or type(readfile) ~= "function" then return end
    local path = S.prefsFile
    local shared = false
    local okf, exists = pcall(function() return isfile(path) end)
    if not okf or not exists then
        -- first run of this account: start from the old shared file (if any), minus the
        -- choices that depend on the account (Hardcore, dungeon, difficulty)
        path = S.prefsShared
        shared = true
        okf, exists = pcall(function() return isfile(path) end)
        if not okf or not exists then return end
    end
    local okr, raw = pcall(function() return readfile(path) end)
    if not okr or type(raw) ~= "string" or #raw < 2 then return end
    local okd, data = pcall(function()
        return game:GetService("HttpService"):JSONDecode(raw)
    end)
    if not okd or type(data) ~= "table" then return end
    if shared then
        data.hardcore = nil
        data.dungeon = nil
        data.difficulty = nil
    end
    for _, k in ipairs(PREF_KEYS) do
        if type(data[k]) == type(S[k]) then S[k] = data[k] end
    end
end

--// ===================== GENERIC HELPERS =====================
RX.decode = function(raw, default)
    if type(raw) ~= "string" or #raw < 2 then return default end
    local ok, res = pcall(function()
        return game:GetService("HttpService"):JSONDecode(raw)
    end)
    if ok and type(res) == "table" then return res end
    return default
end

RX.fmt = function(n)
    n = tonumber(n) or 0
    if n >= 1e9 then return string.format("%.2fB", n / 1e9) end
    if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
    return tostring(math.floor(n))
end

RX.notify = function(text)
    S.message = tostring(text)
end

--// ===================== GAME ACCESSORS =====================
RX.pd = function()
    local cached = S.M.pd
    if cached and cached.Parent then return cached end
    S.M.pd = RS:FindFirstChild("PixelDungeon")
    return S.M.pd
end

RX.module = function(name)
    local cached = S.M[name]
    if cached then return cached end
    local pd = RX.pd()
    local m = pd and pd:FindFirstChild(name)
    if not m then return nil end
    local ok, res = pcall(require, m)
    if ok and type(res) == "table" then
        S.M[name] = res
        return res
    end
    return nil
end

RX.moduleChild = function(folder, name)
    local pd = RX.pd()
    local f = pd and pd:FindFirstChild(folder)
    return f and f:FindFirstChild(name)
end

RX.fire = function(name, ...)
    local r = RX.moduleChild("Remotes", name)
    if not r or not r.FireServer then return false end
    local args = table.pack(...)
    local ok = pcall(function()
        r:FireServer(table.unpack(args, 1, args.n))
    end)
    return ok
end

RX.invoke = function(name, ...)
    local r = RX.moduleChild("Remotes", name)
    if not r or not r.InvokeServer then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function()
        return r:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if not ok then return nil, tostring(res) end
    return res
end

RX.info = function()
    local out = {
        zone = tostring(P:GetAttribute("Zone") or "—"),
        lobby = false, inRun = false, door = false, room = "—",
        index = 0, roomCount = 0, wave = 0, waveCount = 0,
        runName = nil, hardcore = false,
        dungeon = "", difficulty = "",
    }
    local pd = RX.pd()
    if not pd then return out end
    out.lobby = pd:GetAttribute("InLobby") == true
    out.door = pd:GetAttribute("DoorOpen") == true
    out.dungeon = tostring(pd:GetAttribute("Dungeon") or "")
    out.difficulty = tostring(pd:GetAttribute("Difficulty") or "")
    local runs = pd:FindFirstChild("Runs")
    if runs then
        for _, r in ipairs(runs:GetChildren()) do
            if r:GetAttribute("Leader") == P.UserId then
                out.runName = r.Name
                out.hardcore = r:GetAttribute("Hardcore") == true
                out.room = tostring(r:GetAttribute("RoomId") or "—")
                out.index = tonumber(r:GetAttribute("RoomIndex")) or 0
                out.roomCount = tonumber(r:GetAttribute("RoomCount")) or 0
                out.wave = tonumber(r:GetAttribute("Wave")) or 0
                out.waveCount = tonumber(r:GetAttribute("WaveCount")) or 0
                break
            end
        end
    end
    out.inRun = (out.zone == "run") and (out.runName ~= nil)
    if out.room == "—" then
        out.room = tostring(pd:GetAttribute("RoomId") or "—")
    end
    if out.index == 0 then
        out.index = tonumber(pd:GetAttribute("RoomIndex")) or 0
    end
    out.pathPos = out.index
    -- with forks the server RoomIndex counts main-path slots (the skipped
    -- branch does not advance it), so always resolve the local floor row
    -- from the room id: floor.rooms[i].id == RoomId
    -- The same room id can appear twice on a floor (e.g. two "frost_shrine" treasure rooms:
    -- one on a branch, one on the main path). Taking the first match sent the character back
    -- to the branch and it circled there forever. Tie-break: the row whose step equals the
    -- server's path slot, then the row that contains the character, then the first one.
    local f = RX.floor()
    if f and type(f.rooms) == "table" and out.room ~= "—" then
        local cands = {}
        for i, rr in ipairs(f.rooms) do
            if type(rr) == "table" and tostring(rr.id) == out.room then
                cands[#cands + 1] = i
            end
        end
        if #cands == 1 then
            out.index = cands[1]
        elseif #cands > 1 then
            local pick = nil
            for _, i in ipairs(cands) do
                if tonumber(f.rooms[i].step) == out.pathPos then pick = i; break end
            end
            if not pick then
                local x = tonumber(P:GetAttribute("X")) or 0
                local z = tonumber(P:GetAttribute("Z")) or 0
                for _, i in ipairs(cands) do
                    local rr = f.rooms[i]
                    local x0, x1 = tonumber(rr.x0), tonumber(rr.x1)
                    local z0, z1 = tonumber(rr.z0), tonumber(rr.z1)
                    if x0 and x1 and z0 and z1 and x >= x0 - 2 and x <= x1 + 2
                        and z >= z0 - 2 and z <= z1 + 2 then
                        pick = i
                        break
                    end
                end
            end
            out.index = pick or cands[1]
        end
    end
    return out
end

RX.pos = function()
    local x = P:GetAttribute("X")
    local z = P:GetAttribute("Z")
    return tonumber(x) or 0, tonumber(z) or 0
end

RX.enemies = function(runName)
    local out = {}
    local pd = RX.pd()
    local root = pd and pd:FindFirstChild("Entities")
    if not root then return out end
    for _, e in ipairs(root:GetChildren()) do
        local kind = e:GetAttribute("Kind")
        if kind and (runName == nil or e:GetAttribute("Run") == runName) then
            local hp = tonumber(e:GetAttribute("HP")) or 0
            if hp > 0 then
                out[#out + 1] = {
                    inst = e,
                    kind = tostring(kind),
                    x = tonumber(e:GetAttribute("X")) or 0,
                    z = tonumber(e:GetAttribute("Z")) or 0,
                    hp = hp,
                    maxhp = tonumber(e:GetAttribute("MaxHP")) or 0,
                }
            end
        end
    end
    return out
end

RX.attackInfo = function()
    local id = RX.module("ItemData")
    local kind = tostring(P:GetAttribute("AttackType") or "melee")
    local def = id and id.ATTACKS and id.ATTACKS[kind] or nil
    local range = (def and tonumber(def.range)) or 2.4
    local cooldown = (def and tonumber(def.cooldown)) or 0.4
    local spd = (tonumber(P:GetAttribute("AttackSpeedMult")) or 1)
        * (tonumber(P:GetAttribute("PetAttackSpeedMult")) or 1)
    if spd <= 0 then spd = 1 end
    return range, cooldown / spd, kind
end

-- Shared.floor (built by the game client) has rooms and bridges:
-- rooms[i] = {index, id, cx, cz, z0, z1, x0, x1, kind, main, room = {...}}
-- bridges  = { {south = 1, north = 2, rect = {x0, x1, z0, z1}, ...}, ... }
RX.floor = function()
    local shared = RX.module("Shared")
    return shared and shared.floor or nil
end

RX.nextRoom = function(cur)
    local f = RX.floor()
    if not f or type(f.rooms) ~= "table" then return nil end
    local idx = tonumber(cur) or 0
    if type(f.bridges) == "table" then
        for _, b in ipairs(f.bridges) do
            if type(b) == "table" and b.south == idx and b.north then
                return b.north
            end
        end
        local best = nil
        for _, b in ipairs(f.bridges) do
            if type(b) == "table" then
                local other = nil
                if b.south == idx then other = b.north end
                if b.north == idx then other = b.south end
                if type(other) == "number" and other > idx then
                    if not best or other < best then best = other end
                end
            end
        end
        if best then return best end
    end
    local last = tonumber(f.mainCount) or #f.rooms
    if idx > 0 and idx < last then return idx + 1 end
    return nil
end

RX.roomTarget = function(idx)
    local f = RX.floor()
    if not f or type(f.rooms) ~= "table" then return nil end
    local r = f.rooms[idx] or f.rooms[tostring(idx)]
    if type(r) ~= "table" then return nil end
    return tonumber(r.cx), tonumber(r.cz)
end

-- door/doorway bridge that leaves the current room (drift layouts put the
-- doors on the sides, not only on the south/north axis centre)
RX.nextBridge = function(idx)
    local f = RX.floor()
    if not f or type(f.bridges) ~= "table" then return nil end
    local x, z = RX.pos()
    local best, bd = nil, math.huge
    for _, b in ipairs(f.bridges) do
        if type(b) == "table" and b.south == idx and b.north then
            local bx = tonumber(b.x) or 0
            local bz = tonumber(b.jz) or 0
            if not tonumber(b.jz) and type(b.rect) == "table" then
                bz = ((tonumber(b.rect.z0) or 0) + (tonumber(b.rect.z1) or 0)) / 2
            end
            local d = math.abs(bx - x) + math.abs(bz - z)
            if d < bd then
                best, bd = { x = bx, z = bz, north = b.north, b = b }, d
            end
        end
    end
    return best
end

-- waypoints along a bridge: pad corners first (L-shaped bridges), then the
-- far end of the last segment (the entrance of the next room)
RX.bridgePoints = function(b)
    local pts = {}
    if type(b) ~= "table" then return pts end
    if type(b.pads) == "table" then
        for _, pd in ipairs(b.pads) do
            if type(pd) == "table" and tonumber(pd.x) and tonumber(pd.z) then
                pts[#pts + 1] = { x = tonumber(pd.x), z = tonumber(pd.z) }
            end
        end
    end
    if #pts == 0 then
        local x = tonumber(b.xs) or tonumber(b.x) or 0
        local z = tonumber(b.zB) or tonumber(b.jz)
        if z then pts[1] = { x = x, z = z } end
    end
    local segs = b.segs
    local last = type(segs) == "table" and segs[#segs] or nil
    if type(last) == "table" and tonumber(last.z0) and tonumber(last.x0) then
        local lx = (tonumber(last.x0) + tonumber(last.x1)) / 2
        if tostring(last.dir) == "v" then
            pts[#pts + 1] = { x = lx, z = tonumber(last.z0) - 1.2 }
        else
            pts[#pts + 1] = { x = lx, z = (tonumber(last.z0) + tonumber(last.z1)) / 2 }
        end
    end
    return pts
end

RX.roomKind = function(idx)
    local f = RX.floor()
    if not f or type(f.rooms) ~= "table" then return "" end
    local r = f.rooms[idx] or f.rooms[tostring(idx)]
    if type(r) ~= "table" then return "" end
    return tostring(r.id or "") .. " " .. tostring(r.kind or "")
end

--// ===================== MOVEMENT / COMBAT =====================
RX.stepMove = function(dx, dz, x, z, shared)
    if shared and type(shared.resolveMove) == "function" then
        local ok, nx, nz = pcall(shared.resolveMove, x, z, dx, dz)
        if ok and type(nx) == "number" and type(nz) == "number" then
            return nx, nz
        end
    end
    return x + dx, z + dz
end

-- MOVEMENT
-- The client reads the movement axis from InputKit.move(), which returns
-- touchMove when its magnitude > 0.05. Driving IK.touchMove makes the client's
-- own loop predict the position, collide with Shared.resolveMove and send MoveU
-- at 20 Hz: full 8.2 u/s (measured). Sending MoveU ourselves only reaches ~2.4
-- u/s because the client keeps resending its own (lagging) position.
RX.ik = function()
    return RX.module("InputKit")
end

-- world direction -> screen joystick vector (isometric: world is screen + 45)
RX.joyFor = function(wx, wz)
    return wx - wz, wx + wz
end

RX.stopMove = function()
    local ik = RX.ik()
    if ik then
        pcall(function() ik.touchMove = Vector2.zero end)
    end
end

RX.dash = function()
    local ik = RX.ik()
    if not ik or type(ik._press) ~= "function" then return false end
    if (tonumber(P:GetAttribute("DashCharges")) or 0) <= 0 then return false end
    local now = os.clock()
    if now - (S.dashAt or 0) < 0.35 then return false end
    S.dashAt = now
    local ok = pcall(function() ik._press("dash", "touch") end)
    return ok
end

-- spike cells of the current room (room.room.spikes are relative to room cx/cz)
RX.roomSpikes = function()
    local info = RX.info()
    local key = tostring(info.runName) .. ":" .. tostring(info.index)
    if S.spikeKey == key then return S.spikes end
    S.spikeKey = key
    S.spikes = {}
    local f = RX.floor()
    if f and type(f.rooms) == "table" then
        local r = f.rooms[info.index] or f.rooms[tostring(info.index)]
        local room = r and r.room
        if type(room) == "table" and type(room.spikes) == "table" then
            local cx, cz = tonumber(r.cx) or 0, tonumber(r.cz) or 0
            for _, sp in ipairs(room.spikes) do
                local sx = tonumber(sp.X or sp[1]) or 0
                local sz = tonumber(sp.Y or sp[2]) or 0
                S.spikes[#S.spikes + 1] = { x = cx + sx, z = cz + sz }
            end
        end
    end
    return S.spikes
end

-- steer the world direction (ux, uz) away from spike cells
RX.avoidSpikes = function(x, z, ux, uz)
    if not S.autoTraps then return ux, uz end
    local spikes = RX.roomSpikes()
    if #spikes == 0 then return ux, uz end
    local px, pz = ux, uz
    for _, sp in ipairs(spikes) do
        local dx, dz = x - sp.x, z - sp.z
        local d2 = dx * dx + dz * dz
        if d2 < 10.24 then
            local d = math.sqrt(d2)
            local w = (3.2 - d) * 1.1
            px = px + (dx / (d + 0.01)) * w
            pz = pz + (dz / (d + 0.01)) * w
        end
    end
    local l = math.sqrt(px * px + pz * pz)
    if l < 0.01 then return ux, uz end
    return px / l, pz / l
end

-- keep combat movement inside the current room: the server only accepts
-- positions inside the active room, so drifting into a neighbour room's
-- rectangle (drift/climb layouts share a row) freezes the player.
RX.inRoom = function(x, z, margin)
    local info = RX.info()
    local f = RX.floor()
    local r = f and type(f.rooms) == "table" and f.rooms[info.index]
    if type(r) ~= "table" or not tonumber(r.x0) then return true end
    local m = margin or 0.9
    return x >= (r.x0 + m) and x <= (r.x1 - m)
        and z >= (r.z0 + m) and z <= (r.z1 - m)
end

RX.dirSafe = function(x, z, ux, uz)
    if ux == 0 and uz == 0 then return ux, uz end
    if RX.inRoom(x + ux * 1.8, z + uz * 1.8, 0.9) then return ux, uz end
    local info = RX.info()
    local f = RX.floor()
    local r = f and type(f.rooms) == "table" and f.rooms[info.index]
    if type(r) ~= "table" or not tonumber(r.x0) then return ux, uz end
    local dx = (tonumber(r.cx) or ((r.x0 + r.x1) / 2)) - x
    local dz = (tonumber(r.cz) or ((r.z0 + r.z1) / 2)) - z
    local l = math.sqrt(dx * dx + dz * dz)
    if l < 0.3 then return 0, 0 end
    return dx / l, dz / l
end

RX.setDir = function(dx, dz)
    local sx0, sz0 = RX.pos()
    dx, dz = RX.dirSafe(sx0, sz0, dx, dz)
    local ik = RX.ik()
    if ik and type(ik._press) == "function" then
        local sx, sy = RX.joyFor(dx, dz)
        pcall(function() ik.touchMove = Vector2.new(sx, sy) end)
        return true
    end
    return false
end

RX.moveAway = function(ex, ez, dt, useDash)
    local x, z = RX.pos()
    local dx, dz = x - ex, z - ez
    local dist = math.sqrt(dx * dx + dz * dz)
    if dist < 0.01 then return true end
    local ux, uz = dx / dist, dz / dist
    ux, uz = RX.avoidSpikes(x, z, ux, uz)
    -- wall behind me? slide sideways instead of pushing into it
    if RX.probeFree(x, z, ux * 1.2, uz * 1.2) < 0.5 then
        local px, pz = -uz, ux
        local f1 = RX.probeFree(x, z, px * 1.2, pz * 1.2)
        local f2 = RX.probeFree(x, z, -px * 1.2, -pz * 1.2)
        if f1 > 0.5 or f2 > 0.5 then
            local sg = f1 >= f2 and 1 or -1
            ux, uz = px * sg, pz * sg
        else
            RX.stopMove()
            S.pinnedAt = os.clock()
            return true
        end
    end
    if RX.setDir(ux, uz) then
        if useDash and dist < 3 then RX.dash() end
        return false
    end
    return false
end

--// ===================== NAVIGATION (collision grid) =====================
-- grid BFS over Shared.resolveMove (8.8 us/call -> ~15 ms for a whole room)
RX.cellKey = function(cx, cz) return cz * 4096 + cx end

RX.lineFree = function(x, z, tx, tz)
    local shared = RX.module("Shared")
    if not (shared and type(shared.resolveMove) == "function") then
        return true
    end
    local dx, dz = tx - x, tz - z
    local dist = math.sqrt(dx * dx + dz * dz)
    if dist < 0.01 then return true end
    local samples = math.min(9, math.max(2, math.ceil(dist / 1.5)))
    local cx, cz = x, z
    for i = 1, samples do
        local t = i / samples
        local ax, az = x + dx * t, z + dz * t
        local ok, rx, rz = pcall(shared.resolveMove, cx, cz, ax - cx, az - cz)
        if not ok or type(rx) ~= "number" then return false end
        local ex, ez = rx - ax, rz - az
        if ex * ex + ez * ez > 0.6 then return false end
        cx, cz = rx, rz
    end
    return true
end

RX.planPath = function(tx, tz)
    local shared = RX.module("Shared")
    if not (shared and type(shared.resolveMove) == "function") then
        return nil
    end
    local info = RX.info()
    local f = RX.floor()
    local r = f and type(f.rooms) == "table"
        and (f.rooms[info.index] or f.rooms[tostring(info.index)]) or nil
    local x0, x1, z0, z1 = -18, 18, -260, 10
    if r then
        x0, x1 = tonumber(r.x0) or x0, tonumber(r.x1) or x1
        z0, z1 = tonumber(r.z0) or z0, tonumber(r.z1) or z1
    end
    -- drift layouts: the goal may be in another room / through a side door
    local function grow(ax0, ax1, az0, az1)
        if tonumber(ax0) and tonumber(ax1) and tonumber(az0) and tonumber(az1) then
            x0 = math.min(x0, ax0 - 1)
            x1 = math.max(x1, ax1 + 1)
            z0 = math.min(z0, az0 - 1)
            z1 = math.max(z1, az1 + 1)
        end
    end
    local px0, pz0 = RX.pos()
    grow(px0 - 4, px0 + 4, pz0 - 4, pz0 + 4)
    if f then
        if type(f.rooms) == "table" then
            for _, rr in ipairs(f.rooms) do
                if type(rr) == "table" and tx >= (rr.x0 or 99) - 1
                    and tx <= (rr.x1 or -99) + 1 and tz >= (rr.z0 or 99) - 1
                    and tz <= (rr.z1 or -99) + 1 then
                    grow(rr.x0, rr.x1, rr.z0, rr.z1)
                end
            end
        end
        if type(f.bridges) == "table" then
            for _, b in ipairs(f.bridges) do
                if type(b) == "table" and type(b.rect) == "table"
                    and (b.south == info.index or b.north == info.index) then
                    grow(b.rect.x0, b.rect.x1, b.rect.z0, b.rect.z1)
                end
            end
        end
    end
    local step = 1.0
    local nx = math.floor((x1 - x0) / step) + 1
    local nz = math.floor((z1 - z0) / step) + 1
    if nx < 2 or nz < 2 or nx > 110 or nz > 110 then return nil end
    local function cellOf(px, pz)
        local cx = math.floor((px - x0) / step + 0.5)
        local cz = math.floor((pz - z0) / step + 0.5)
        return math.clamp(cx, 0, nx - 1), math.clamp(cz, 0, nz - 1)
    end
    local px, pz = RX.pos()
    local sx, sz = cellOf(px, pz)
    local gx, gz = cellOf(tx, tz)
    if sx == gx and sz == gz then return { x = tx, z = tz } end
    local startKey, goalKey = RX.cellKey(sx, sz), RX.cellKey(gx, gz)
    local prev = { [startKey] = 0 }
    local queue = { startKey }
    local head = 1
    local found = false
    local dirs = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }
    while head <= #queue and not found do
        local key = queue[head]
        head = head + 1
        local cz = math.floor(key / 4096)
        local cx = key - cz * 4096
        local cxp, czp = x0 + cx * step, z0 + cz * step
        for _, d in ipairs(dirs) do
            local ax, az = cx + d[1], cz + d[2]
            if ax >= 0 and az >= 0 and ax < nx and az < nz then
                local nk = RX.cellKey(ax, az)
                if not prev[nk] then
                    local nxp, nzp = x0 + ax * step, z0 + az * step
                    local ok, rx, rz = pcall(shared.resolveMove, cxp, czp,
                        nxp - cxp, nzp - czp)
                    if ok and type(rx) == "number" then
                        local ex, ez = rx - nxp, rz - nzp
                        if ex * ex + ez * ez < (step * 0.35) ^ 2 then
                            prev[nk] = key
                            if nk == goalKey then
                                found = true
                                break
                            end
                            queue[#queue + 1] = nk
                        end
                    end
                end
            end
        end
    end
    if not prev[goalKey] then return nil end
    local chain = {}
    local cur = goalKey
    while cur and cur ~= 0 do
        table.insert(chain, 1, cur)
        if cur == startKey then break end
        cur = prev[cur]
    end
    if chain[1] ~= startKey then table.insert(chain, 1, startKey) end
    local key = chain[math.min(#chain, 4)]
    local cz = math.floor(key / 4096)
    local cx = key - cz * 4096
    return { x = x0 + cx * step, z = z0 + cz * step }
end

RX.moveToward = function(tx, tz, dt, useDash)
    local x, z = RX.pos()
    if S.phase ~= "advance" and S.phase ~= "exit" then
        local info2 = RX.info()
        local f2 = RX.floor()
        local r2 = f2 and type(f2.rooms) == "table" and f2.rooms[info2.index]
        if type(r2) == "table" and tonumber(r2.x0) then
            local m2 = 0.9
            tx = math.clamp(tx, r2.x0 + m2, r2.x1 - m2)
            tz = math.clamp(tz, r2.z0 + m2, r2.z1 - m2)
        end
    end
    local dx, dz = tx - x, tz - z
    local dist = math.sqrt(dx * dx + dz * dz)
    if dist < 0.35 then
        RX.stopMove()
        return true
    end
    -- straight line blocked? follow the grid path
    if dist > 4 then
        local now = os.clock()
        local p = S.path
        if p and (now - p.at > 0.7 or math.abs(p.tx - tx) > 1.2
            or math.abs(p.tz - tz) > 1.2 or p.room ~= S.spikeKey) then
            p = nil
        end
        if not p then
            if RX.lineFree(x, z, tx, tz) then
                S.path = { tx = tx, tz = tz, at = now, room = S.spikeKey }
            else
                local wp = RX.planPath(tx, tz)
                S.path = { tx = tx, tz = tz, at = now, room = S.spikeKey,
                    x = wp and wp.x, z = wp and wp.z }
            end
            p = S.path
        end
        if p and p.x then
            local wx, wz = p.x - x, p.z - z
            local wd = math.sqrt(wx * wx + wz * wz)
            if wd > 0.05 then
                dx, dz, dist = wx, wz, wd
            end
        end
    end
    local ux, uz = dx / dist, dz / dist
    -- stuck (position not changing while pushing): sidestep + replan
    local mnow = os.clock()
    if not S.movePos then S.movePos = { x = x, z = z, at = mnow } end
    if math.abs(x - S.movePos.x) > 0.25 or math.abs(z - S.movePos.z) > 0.25 then
        S.movePos.x, S.movePos.z, S.movePos.at = x, z, mnow
    elseif mnow - S.movePos.at > 0.6 then
        ux, uz = -uz, ux
        S.path = nil
        S.movePos.at = mnow
    end
    ux, uz = RX.avoidSpikes(x, z, ux, uz)
    local ik = RX.ik()
    if ik and type(ik._press) == "function" then
        local sx, sy = RX.joyFor(ux, uz)
        pcall(function() ik.touchMove = Vector2.new(sx, sy) end)
        if useDash and dist > 12 then RX.dash() end
        return false
    end
    local shared = RX.module("Shared")
    local step = 1.2
    local nx, nz = RX.stepMove(ux * step, uz * step, x, z, shared)
    local moved = math.sqrt((nx - x) ^ 2 + (nz - z) ^ 2)
    if moved < step * 0.5 then
        local bestX, bestZ, bestScore = nx, nz, moved
        for _, ang in ipairs({ 0.9, -0.9, 1.6, -1.6 }) do
            local c, sn = math.cos(ang), math.sin(ang)
            local ax = ux * c - uz * sn
            local az = ux * sn + uz * c
            local px, pz = RX.stepMove(ax * step, az * step, x, z, shared)
            local mv = math.sqrt((px - x) ^ 2 + (pz - z) ^ 2)
            local score = mv + (px - x) * ux + (pz - z) * uz
            if score > bestScore then
                bestScore, bestX, bestZ = score, px, pz
            end
        end
        if bestScore > moved then nx, nz = bestX, bestZ end
    end
    RX.fire("MoveU", nx, nz, ux, uz, "walk", false, nil)
    return false
end

RX.serverNow = function()
    local ok, t = pcall(function() return workspace:GetServerTimeNow() end)
    if ok and type(t) == "number" then return t end
    return os.time()
end

-- Ability:FireServer(slotKey, aimDX, aimDZ, playerX, playerZ) - the client
-- sends the slot KEY ("Q"/"E"/"R"/"F") and the aim point RELATIVE to the
-- player (see DungeonClient tryAbility).
RX.skillsCast = function(target, x, z, dist, now)
    if now - S.skillAt < 0.25 then return end
    local slots = RX.decode(P:GetAttribute("Slots"), nil)
    if type(slots) ~= "table" then return end
    local shared = RX.module("Shared")
    local abilities = shared and shared.ABILITIES or nil
    local srv = RX.serverNow()
    for _, key in ipairs({ "Q", "E", "R", "F" }) do
        local name = slots[key]
        if type(name) == "string" and name ~= "" then
            local def = abilities and abilities[name] or nil
            local range = (def and tonumber(def.range)) or 9
            local cdKey = "CD_" .. name
            if shared and type(shared.cooldownKeys) == "function" then
                local ok, k = pcall(shared.cooldownKeys, P, name)
                if ok and type(k) == "string" then cdKey = k end
            end
            local cd = tonumber(P:GetAttribute(cdKey)) or 0
            if cd <= srv and dist <= range - 0.3 then
                S.skillAt = now
                S.skillName = key .. " " .. name
                RX.fire("Ability", key, target.x - x, target.z - z, x, z)
                return
            end
        end
    end
end

--// ===================== DROPS / WARNS / BOONS / DODGE =====================
-- Fx "drop" carries the floor loot: {id, kind, x, z, rarity, base, ...}
-- kind: "chest" (boss chest, reach 1.4), "item", "tome", "gold", "heal".
-- Fx "pickup" removes it. Fx "warn" = ground telegraph {x, z, r, t}.
-- Remotes.Momentum "boon" = the 3 cards offer {offer, choices, moment}.
RX.lootReach = { chest = 1.0, item = 1.25, tome = 1.25, gold = 2.6, heal = 1.5 }

RX.enemyDef = function(kind)
    local shared = RX.module("Shared")
    local defs = shared and shared.ENEMIES or nil
    local e = defs and defs[kind] or nil
    return type(e) == "table" and e or nil
end

RX.enemyScore = function(def)
    if not def then return 0 end
    if def.boss then return -8 end
    if def.ai == "summoner" then return -5 end
    if def.minion then return 3 end
    return 0
end

RX.hookEvents = function()
    if S.hooked then return end
    local fx = RX.moduleChild("Remotes", "Fx")
    local mom = RX.moduleChild("Remotes", "Momentum")
    if not (fx and mom) then return end
    S.hooked = true
    pcall(function()
        table.insert(S.conns, fx.OnClientEvent:Connect(function(action, data)
            if type(data) ~= "table" then return end
            if action == "drop" then
                local id = tostring(data.id or "")
                if id ~= "" then
                    S.drops[id] = {
                        id = id, kind = tostring(data.kind or ""),
                        x = tonumber(data.x) or 0,
                        z = tonumber(data.z) or 0,
                        amount = tonumber(data.amount) or 0,
                        at = os.clock(),
                    }
                end
            elseif action == "pickup" then
                local pid = tostring(data.id or "")
                if S.drops[pid] then S.lootCount = S.lootCount + 1 end
                S.drops[pid] = nil
            elseif action == "arrow" then
                local aid = tostring(data.id or "")
                if aid ~= "" then
                    S.arrows[aid] = {
                        x = tonumber(data.x) or 0, z = tonumber(data.z) or 0,
                        dx = tonumber(data.dx) or 0, dz = tonumber(data.dz) or 0,
                        speed = tonumber(data.speed) or 10, range = tonumber(data.range) or 12,
                        st = tonumber(data.st) or RX.serverNow(), at = os.clock(),
                    }
                end
            elseif action == "warnLine" then
                S.lines[#S.lines + 1] = {
                    x0 = tonumber(data.x0) or 0, z0 = tonumber(data.z0) or 0,
                    x1 = tonumber(data.x1) or 0, z1 = tonumber(data.z1) or 0,
                    w = tonumber(data.w) or 1.2, m = tonumber(data.margin) or 0.3,
                    t = tonumber(data.t) or 1, at = os.clock(),
                }
                if #S.lines > 16 then table.remove(S.lines, 1) end
            elseif action == "arrowEnd" then
                S.arrows[tostring(data.id or "")] = nil
            elseif action == "warn" or action == "cavein" then
                S.warns[#S.warns + 1] = {
                    x = tonumber(data.x) or 0, z = tonumber(data.z) or 0,
                    r = tonumber(data.r) or 3, t = tonumber(data.t) or 1,
                    at = os.clock(),
                }
                if #S.warns > 24 then table.remove(S.warns, 1) end
            end
        end))
    end)
    pcall(function()
        table.insert(S.conns, mom.OnClientEvent:Connect(function(action, data)
            if action == "boon" and type(data) == "table" then
                S.boon = { offer = data.offer, choices = data.choices or {},
                    moment = tostring(data.moment or ""), at = os.clock() }
                if S.autoBoon then pcall(RX.pickBoon) end
            elseif action == "boonTaken" then
                S.boon = nil
            end
        end))
    end)
end

RX.BOON_SCORE = { quick = 10, keen = 9, thunderclap = 8, rally = 7, frost = 7,
    purse = 6, magnet = 5, fleet = 5, stone = 4, vigor = 4, mend = 4,
    tailwind = 3, wingbeat = 3, rod = 3, fireproof = 1, snowstride = 1,
    grounded = 1 }

RX.pickBoon = function()
    local b = S.boon
    if not b then return false end
    local choices = b.choices
    if type(choices) ~= "table" or #choices == 0 then return false end
    local best, bs = 1, -1
    for i, c in ipairs(choices) do
        local id = tostring(type(c) == "table" and (c.id or c.name) or c)
        local sc = RX.BOON_SCORE[id:lower()] or 2
        if sc > bs then bs, best = sc, i end
    end
    local pick = choices[best]
    local cname = type(pick) == "table" and tostring(pick.name or pick.id)
        or tostring(best)
    RX.fire("Momentum", "boon", best, b.offer)
    S.boon = nil
    S.boonCount = (S.boonCount or 0) + 1
    S.boonNote = cname .. " (" .. tostring(b.moment) .. ")"
    return true
end

RX.lootPick = function(x, z, radius)
    local best, bd = nil, radius or 22
    local now = os.clock()
    for id, d in pairs(S.drops) do
        if now - d.at > 28 then
            S.drops[id] = nil
        else
            local dx, dz = d.x - x, d.z - z
            local dist = math.sqrt(dx * dx + dz * dz)
            if dist < bd then best, bd = d, dist end
        end
    end
    return best, bd
end

RX.probeFree = function(x, z, dx, dz)
    local ok, nx, nz = pcall(function()
        return RX.stepMove(dx, dz, x, z, RX.module("Shared"))
    end)
    if not ok then return 0 end
    return math.sqrt((nx - x) ^ 2 + (nz - z) ^ 2)
end

-- returns dodge dir x, z, isDanger
RX.pruneWarns = function(now)
    for i = #S.warns, 1, -1 do
        local w = S.warns[i]
        if now - w.at > w.t + 0.25 then table.remove(S.warns, i) end
    end
end

RX.danger = function(x, z, list, now)
    if S.dodgeUntil > now then
        return S.dodgeX, S.dodgeZ, true, true
    end
    local wx, wz, wr = nil, nil, 0
    for i = #S.warns, 1, -1 do
        local w = S.warns[i]
        if now - w.at > w.t + 0.25 then
            table.remove(S.warns, i)
        else
            local dx, dz = x - w.x, z - w.z
            local d = math.sqrt(dx * dx + dz * dz)
            if d < w.r + 1.0 then
                local margin = (w.r + 1.0) - d
                if margin > wr then wr, wx, wz = margin, dx, dz end
            end
        end
    end
    if wx then
        local d = math.sqrt(wx * wx + wz * wz)
        if d < 0.05 then return S.dodgeX, S.dodgeZ, true end
        return wx / d, wz / d, true
    end
    -- line telegraphs (boss beams, often fanned 3 at a time): if I stand in a strip, try 8
    -- directions and take the free one that ends inside the fewest strips
    local active = {}
    for i = #S.lines, 1, -1 do
        local L = S.lines[i]
        if now - L.at > L.t + 0.35 then
            table.remove(S.lines, i)
        else
            local lx, lz = L.x1 - L.x0, L.z1 - L.z0
            local len = math.sqrt(lx * lx + lz * lz)
            if len > 0.05 then
                active[#active + 1] = { x0 = L.x0, z0 = L.z0, ux = lx / len, uz = lz / len,
                    len = len, half = L.w / 2 + L.m + 0.7 }
            end
        end
    end
    if #active > 0 then
        local function inStrips(px, pz)
            local n, worst = 0, 0
            for _, L in ipairs(active) do
                local rx, rz = px - L.x0, pz - L.z0
                local along = rx * L.ux + rz * L.uz
                local side = math.abs(rx * L.uz - rz * L.ux)
                if along > -1 and along < L.len + 1 and side < L.half then
                    n = n + 1
                    worst = math.max(worst, L.half - side)
                end
            end
            return n, worst
        end
        local n0 = inStrips(x, z)
        if n0 > 0 then
            local bx, bz, bn, bw = nil, nil, math.huge, math.huge
            for k = 0, 7 do
                local ang = k * math.pi / 4
                local mx, mz = math.cos(ang), math.sin(ang)
                if RX.probeFree(x, z, mx * 1.2, mz * 1.2) >= 0.5 then
                    local n, w = inStrips(x + mx * 2, z + mz * 2)
                    if n < bn or (n == bn and w < bw) then bx, bz, bn, bw = mx, mz, n, w end
                end
            end
            if bx then
                S.lineDodges = S.lineDodges + 1
                return bx, bz, true
            end
        end
    end
    -- enemy arrows/bolts: step sideways when one will pass within reach in the next 0.7 s
    if next(S.arrows) then
        local srv = RX.serverNow()
        for id, a in pairs(S.arrows) do
            local t = srv - a.st
            if t > a.range / math.max(a.speed, 1) + 0.3 or now - a.at > 6 then
                S.arrows[id] = nil
            else
                local ax = a.x + a.dx * a.speed * t
                local az = a.z + a.dz * a.speed * t
                local rx, rz = x - ax, z - az
                local along = rx * a.dx + rz * a.dz -- distance ahead of the arrow
                local side = rx * a.dz - rz * a.dx  -- signed distance from its line
                local left = a.range - a.speed * t
                if along > -0.3 and along < math.min(left, a.speed * 0.7) + 0.6
                    and math.abs(side) < 1.1 then
                    local sgn = side >= 0 and 1 or -1
                    local mx, mz = a.dz * sgn, -a.dx * sgn
                    if RX.probeFree(x, z, mx * 1.2, mz * 1.2) < 0.5 then mx, mz = -mx, -mz end
                    S.arrows[id] = nil
                    S.arrowDodges = S.arrowDodges + 1
                    S.dodgeEnd = now + 0.3
                    return mx, mz, true
                end
            end
        end
    end
    if now - (S.dodgeEnd or 0) < 0.22 then
        return nil, nil, false
    end
    local windTbl = S.wind
    for _, e in ipairs(list) do
        local def = RX.enemyDef(e.kind)
        local key = e.inst.Name
        local wind = e.inst:GetAttribute("Windup") == true
            or tostring(e.inst:GetAttribute("Anim")) == "windup"
        if wind and not windTbl[key] then
            windTbl[key] = now
        elseif not wind then
            windTbl[key] = nil
            if S.dodged[key] then S.dodged[key] = nil end
        end
        if wind and def and windTbl[key] and not S.dodged[key] then
            local ar = tonumber(def.attackRange) or 2
            local windDur = tonumber(def.windup) or 0.6
            local remain = windDur - (now - windTbl[key])
            local dx, dz = x - e.x, z - e.z
            local d = math.sqrt(dx * dx + dz * dz)
            -- strike lands when the windup ends: sidestep in the last 0.45 s
            if d <= ar + 1.2 and remain <= 0.45 then
                local px, pz = -dz, dx
                local l = math.sqrt(px * px + pz * pz)
                if l < 0.05 then px, pz, l = 1, 0, 1 end
                px, pz = px / l, pz / l
                local ax, az = dx / math.max(d, 0.01), dz / math.max(d, 0.01)
                local function sideLen(mx, mz)
                    local a1 = RX.probeFree(x, z, mx * 1.2, mz * 1.2)
                    if a1 < 0.5 then return 0 end
                    local a2 = RX.probeFree(x + mx * 1.2, z + mz * 1.2,
                        mx * 1.2, mz * 1.2)
                    return a2 < 0.5 and 1 or 2
                end
                local f1 = sideLen(px + ax * 0.6, pz + az * 0.6)
                local f2 = sideLen(-px + ax * 0.6, -pz + az * 0.6)
                local sign = f1 >= f2 and 1 or -1
                local mx, mz = (px * sign + ax * 0.6), (pz * sign + az * 0.6)
                local ml = math.sqrt(mx * mx + mz * mz)
                S.dodgeEnd = now + 0.34
                S.dodged[key] = true
                return mx / ml, mz / ml, true
            end
        end
    end
    return nil, nil, false
end

RX.combatTick = function()
    local info = RX.info()
    S.zone = info.zone
    S.lobby = info.lobby
    S.room = info.room
    S.roomIndex = info.index
    S.pathPos = info.pathPos
    S.roomCount = info.roomCount
    local rk = tostring(info.index) .. ":" .. tostring(S.room)
    if S.routeRoom ~= rk then
        S.routeRoom = rk
        S.route = nil
        S.routeKey = nil
        S.routeI = nil
    end
    S.wave = info.wave
    S.waveCount = info.waveCount
    S.hp = tonumber(P:GetAttribute("HP")) or 0
    S.maxHp = tonumber(P:GetAttribute("MaxHP")) or 0
    S.gold = tonumber(P:GetAttribute("Gold")) or 0
    S.level = tonumber(P:GetAttribute("Level")) or 1
    S.xp = tonumber(P:GetAttribute("XP")) or 0
    S.xpNext = tonumber(P:GetAttribute("XPNext")) or 0
    -- session counters (runs finished, gold/xp per hour)
    if S.gold0 == nil then S.gold0 = S.gold end
    if S.xpPrev and S.xp > S.xpPrev then S.xpGain = S.xpGain + (S.xp - S.xpPrev) end
    S.xpPrev = S.xp
    if info.inRun then
        S.wasInRun = true
    elseif S.wasInRun and info.zone == "hub" then
        S.wasInRun = false
        S.runsDone = S.runsDone + 1
    end
    local now = os.clock()
    if S.autoFinisher then
        local pm = tonumber(P:GetAttribute("PartyMeter")) or 0
        local mx = tonumber(P:GetAttribute("PartyMeterMax")) or 0
        if mx > 0 and pm >= mx and now - S.finAt > 2 then
            S.finAt = now
            RX.fire("Combat", "finisher")
        end
    end
    if not (S.autoCombat or S.autoSkills or S.autoAdvance) then
        S.phase = "idle"
        S.enemies = 0
        RX.stopMove()
        return
    end
    if not info.inRun then
        S.phase = "not in run"
        S.enemies = 0
        S.target = "—"
        if next(S.drops) then table.clear(S.drops) end
        if #S.warns > 0 then table.clear(S.warns) end
        S.boon = nil
        return
    end
    if info.lobby then
        S.phase = "lobby"
        S.enemies = 0
        S.target = "—"
        RX.stopMove()
        return
    end
    local x, z = RX.pos()
    RX.hookEvents()
    local list = RX.enemies(info.runName)
    S.enemies = #list
    if #list == 0 then
        S.target = "—"
        if next(S.wind) then table.clear(S.wind) end
        if next(S.dodged) then table.clear(S.dodged) end
        S.pinnedAt = 0
        RX.pruneWarns(now)
        if S.autoLoot then
            local d, dd = RX.lootPick(x, z, 24)
            -- a drop that is not getting closer (blocked, already taken without a "pickup")
            -- is dropped after 5 s instead of holding the run for the full 28 s expiry
            if d then
                local ch = S.lootChase
                if not ch or ch.id ~= d.id then
                    S.lootChase = { id = d.id, since = now, best = dd }
                elseif dd < ch.best - 0.5 then
                    ch.best = dd
                    ch.since = now
                elseif now - ch.since > 5 then
                    S.drops[d.id] = nil
                    S.lootChase = nil
                    d = nil
                end
            end
            if d then
                local reach = RX.lootReach[d.kind] or 1.4
                S.lootNote = d.kind .. " " .. tostring(math.floor(dd * 10) / 10)
                if dd <= reach + 0.2 then
                    S.drops[d.id] = nil
                else
                    S.phase = "loot"
                    S.lootTarget = d.kind
                    RX.moveToward(d.x, d.z, 0.16, dd > 6)
                    return
                end
            end
        end
        if S.autoAdvance then
            local nb = RX.nextBridge(info.index)
            local nxt = nb and nb.north or RX.nextRoom(info.index)
            local tx, tz = nil, nil
            if nxt then tx, tz = RX.roomTarget(nxt) end
            if tx then
                S.phase = "advance"
                S.nextRoom = nxt
                if nb then
                    local key = tostring(info.index) .. ">" .. tostring(nxt)
                    if S.routeKey ~= key or not S.route then
                        S.routeKey = key
                        S.route = RX.bridgePoints(nb.b)
                        S.routeI = 1
                    end
                    local x, z = RX.pos()
                    local i = S.routeI or 1
                    while i <= #S.route do
                        local pt = S.route[i]
                        local dd = math.sqrt((pt.x - x) ^ 2 + (pt.z - z) ^ 2)
                        if dd <= 1.8 then
                            i = i + 1
                        else
                            break
                        end
                    end
                    S.routeI = i
                    if i <= #S.route then
                        tx, tz = S.route[i].x, S.route[i].z
                    end
                end
                RX.moveToward(tx, tz, 0.16, true)
            else
                S.phase = "exit"
                -- exit door of the last room: bottom centre (room.cx, room.z0)
                local f3 = RX.floor()
                local r3 = f3 and type(f3.rooms) == "table" and f3.rooms[info.index]
                local ex, ez = 0, 0
                if type(r3) == "table" and tonumber(r3.z0) then
                    ex = tonumber(r3.cx) or 0
                    ez = tonumber(r3.z0) or 0
                else
                    local _, zc = RX.pos()
                    ez = zc
                end
                RX.moveToward(ex, ez - 8, 0.16, true)
                if S.autoDodge then
                    -- keep dodging ground warnings while standing at the door
                    local lst3 = RX.enemies(info.runName)
                    if #lst3 > 0 then
                        local x3, z3 = RX.pos()
                        local ddx, ddz, danger, keep = RX.danger(x3, z3, lst3,
                            os.clock())
                        if danger and not keep then
                            S.dodgeUntil = os.clock() + 0.3
                            RX.setDir(ddx, ddz)
                        end
                    end
                end
            end
            return
        end
        S.phase = "room clear"
        RX.stopMove()
        return
    end
    -- target: boss/summoner first, minions last, nearest tie-break
    local best, bd, bscore = nil, math.huge, math.huge
    for _, e in ipairs(list) do
        local edx, edz = e.x - x, e.z - z
        local d = math.sqrt(edx * edx + edz * edz)
        local sc = d + RX.enemyScore(RX.enemyDef(e.kind))
        if sc < bscore then
            best, bd, bscore = e, d, sc
        end
    end
    if not best then return end
    S.target = best.kind
    -- dodge: ground warns (Fx "warn") or an enemy winding up close to me
    local range, cooldown = RX.attackInfo()
    if S.autoDodge then
        local ddx, ddz, danger, keep = RX.danger(x, z, list, now)
        if danger then
            S.phase = "dodge"
            S.dodgeX, S.dodgeZ = ddx, ddz
            if not keep then
                S.dodgeUntil = now + 0.34
                S.dodgeCount = S.dodgeCount + 1
            end
            RX.setDir(ddx, ddz)
            if (tonumber(P:GetAttribute("DashCharges")) or 0) > 0 then
                RX.dash()
            end
            if bd <= range - 0.3 and now >= S.nextAttack then
                S.nextAttack = now + cooldown * 1.06 + 0.03
                RX.fire("Attack", (best.x - x) / math.max(bd, 0.001),
                    (best.z - z) / math.max(bd, 0.001), x, z)
            end
            if S.autoSkills then RX.skillsCast(best, x, z, bd, now) end
            return
        end
    end
    -- low HP: back away from the pack (dash if possible) and keep shooting/casting
    if S.autoCombat and S.maxHp > 0 and S.hp / S.maxHp * 100 < (tonumber(S.lowHpPct) or 0) then
        local cx, cz, cn = 0, 0, 0
        for _, e in ipairs(list) do
            local d = math.sqrt((e.x - x) ^ 2 + (e.z - z) ^ 2)
            if d < 7 then cx, cz, cn = cx + e.x, cz + e.z, cn + 1 end
        end
        if cn > 0 then
            if S.phase ~= "low hp" then S.lowHpCount = S.lowHpCount + 1 end
            S.runLowHp = true
            S.phase = "low hp"
            RX.moveAway(cx / cn, cz / cn, 0.16, true)
            if bd <= range - 0.3 and now >= S.nextAttack then
                S.nextAttack = now + cooldown * 1.06 + 0.03
                RX.fire("Attack", (best.x - x) / math.max(bd, 0.001),
                    (best.z - z) / math.max(bd, 0.001), x, z)
            end
            if S.autoSkills then RX.skillsCast(best, x, z, bd, now) end
            return
        end
    end
    -- shield mobs (sand_shieldbearer: ai="shield", frontBlock=0.85, turn=2.2):
    -- hits from the front are mostly blocked, so orbit behind the shield and
    -- shoot from the back. Our 8.2 u/s orbit out-turns the mob.
    local bdef = RX.enemyDef(best.kind)
    if bdef and ((tonumber(bdef.frontBlock) or 0) > 0
        or bdef.ai == "shield") then
        local fx = tonumber(best.inst:GetAttribute("FX")) or 0
        local fz = tonumber(best.inst:GetAttribute("FZ")) or 0
        local fl = math.sqrt(fx * fx + fz * fz)
        local behind = -1
        if fl > 0.05 then
            behind = ((x - best.x) * fx + (z - best.z) * fz) / fl
        end
        local brad = tonumber(bdef.radius) or 0.5
        local orb = math.clamp(bd, brad + 1.5, brad + 3.0)
        local ok = fl > 0.05
        if behind > -0.1 then
            S.phase = "flank"
            if ok then
                RX.moveToward(best.x - (fx / fl) * orb,
                    best.z - (fz / fl) * orb, 0.16, bd > 9)
            else
                RX.moveToward(best.x, best.z, 0.16, bd > 9)
            end
        else
            S.phase = "backstab"
            RX.stopMove()
        end
        if behind < 0 and bd <= range - 0.3 and now >= S.nextAttack then
            S.nextAttack = now + cooldown * 1.06 + 0.03
            RX.fire("Attack", (best.x - x) / math.max(bd, 0.001),
                (best.z - z) / math.max(bd, 0.001), x, z)
        end
        if S.autoSkills then RX.skillsCast(best, x, z, bd, now) end
        return
    end
    local ux, uz = (best.x - x) / math.max(bd, 0.001),
        (best.z - z) / math.max(bd, 0.001)
    local kite = tonumber(S.kiteRange) or 0
    if S.autoCombat then
        if bd > range - 0.6 then
            S.phase = "chasing"
            RX.moveToward(best.x, best.z, 0.16, true)
        elseif kite > 0 and bd < kite and now - (S.pinnedAt or 0) > 1.2 then
            S.phase = "kiting"
            RX.moveAway(best.x, best.z, 0.16, true)
            if now >= S.nextAttack then
                S.nextAttack = now + cooldown * 1.06 + 0.03
                RX.fire("Attack", ux, uz, x, z)
            end
        else
            S.phase = "attacking"
            RX.stopMove()
            if now >= S.nextAttack then
                S.nextAttack = now + cooldown * 1.06 + 0.03
                RX.fire("Attack", ux, uz, x, z)
            end
        end
    end
    if S.autoSkills then RX.skillsCast(best, x, z, bd, now) end
end

--// ===================== TOWN REWARDS =====================
-- Vault (free opening) needs the character next to the vault station, so the run loop
-- waits while the character walks there. Campfire and Stay Reward are plain claims.
RX.stationPos = function(id)
    local hub = RX.module("HubData")
    for _, st in ipairs(type(hub) == "table" and hub.stations or {}) do
        if st.id == id then return tonumber(st.x) or 0, tonumber(st.z) or 0, tonumber(st.r) or 3 end
    end
    return nil
end

RX.hubCall = function(name, ...)
    local rem = RX.moduleChild("Remotes", name)
    if not rem then
        local pd = RX.pd()
        rem = pd and pd:FindFirstChild(name)
    end
    if not rem then return false, "no remote" end
    local args = { ... }
    local ok, a, b = pcall(function() return rem:InvokeServer(table.unpack(args)) end)
    if not ok then return false, tostring(a) end
    return a, b
end

-- Town navigation: HubData.layout.colliders (circles r / boxes hx,hz) on a 0.7 grid, A*
-- from the character to the station, then the waypoints are followed with the client's
-- own joystick (InputKit.touchMove). A straight line got stuck on the fountain and stalls.
RX.hubBlocked = function(x, z)
    local hub = RX.module("HubData")
    local L = type(hub) == "table" and hub.layout or nil
    if type(L) ~= "table" then return false end
    local hx, hz = tonumber(L.hx) or 34, tonumber(L.hz) or 28
    if math.abs(x) > hx - 0.8 or math.abs(z) > hz - 0.8 then return true end
    local m = 0.85
    for _, c in ipairs(L.colliders or {}) do
        local cx, cz = tonumber(c.x) or 0, tonumber(c.z) or 0
        if c.r then
            local r = tonumber(c.r) + m
            if (x - cx) ^ 2 + (z - cz) ^ 2 <= r * r then return true end
        elseif c.hx then
            if math.abs(x - cx) <= tonumber(c.hx) + m and math.abs(z - cz) <= (tonumber(c.hz) or 0) + m then
                return true
            end
        end
    end
    return false
end

RX.hubPath = function(sx, sz, tx, tz)
    local step = 0.7
    local function key(i, j) return i * 1000 + j end
    local function cell(v) return math.floor(v / step + 0.5) end
    local si, sj, ti, tj = cell(sx), cell(sz), cell(tx), cell(tz)
    local open, came, g = { { si, sj, 0 } }, {}, { [key(si, sj)] = 0 }
    local closed = {}
    local n = 0
    while #open > 0 and n < 12000 do
        n += 1
        local bi, bf = 1, math.huge
        for i, o in ipairs(open) do
            local f = o[3] + math.sqrt((o[1] - ti) ^ 2 + (o[2] - tj) ^ 2)
            if f < bf then bi, bf = i, f end
        end
        local cur = table.remove(open, bi)
        local ci, cj = cur[1], cur[2]
        local ck = key(ci, cj)
        if not closed[ck] then
            closed[ck] = true
            if math.abs(ci - ti) <= 1 and math.abs(cj - tj) <= 1 then
                local pts, k = {}, ck
                while k do
                    local i, j = math.floor(k / 1000 + 0.5), 0
                    j = k - i * 1000
                    table.insert(pts, 1, { x = i * step, z = j * step })
                    k = came[k]
                end
                pts[#pts + 1] = { x = tx, z = tz }
                return pts
            end
            for di = -1, 1 do
                for dj = -1, 1 do
                    if di ~= 0 or dj ~= 0 then
                        local ni, nj = ci + di, cj + dj
                        local nk = key(ni, nj)
                        if not closed[nk] and not RX.hubBlocked(ni * step, nj * step) then
                            local ng = cur[3] + ((di ~= 0 and dj ~= 0) and 1.414 or 1)
                            if not g[nk] or ng < g[nk] then
                                g[nk] = ng
                                came[nk] = ck
                                open[#open + 1] = { ni, nj, ng }
                            end
                        end
                    end
                end
            end
        end
    end
    return nil
end

-- the X/Z attributes lag ~0.4 s behind the client's predicted position, which made the
-- walker overshoot and circle; the game's own _G.__PD_myPos() is the live position
RX.livePos = function()
    local okG, G = pcall(getrenv)
    local fn = okG and type(G) == "table" and G._G and G._G.__PD_myPos
    if type(fn) == "function" then
        local ok, a, b = pcall(fn)
        if ok and type(a) == "number" and type(b) == "number" then return a, b end
    end
    return RX.pos()
end

-- walks to a town station; true once inside its radius
RX.walkTo = function(tx, tz, r)
    local x, z = RX.livePos()
    local d = math.sqrt((tx - x) ^ 2 + (tz - z) ^ 2)
    local G = S.hubGoal
    if d <= math.max(1, r - 0.6) then
        RX.stopMove()
        return true
    end
    local now = os.clock()
    if not G.path or (G.progAt and now - G.progAt > 2) then
        G.path = RX.hubPath(x, z, tx, tz) or { { x = tx, z = tz } }
        G.pi = 1
        G.progAt = now
        G.best = nil
    end
    local pt = G.path[G.pi]
    while pt and math.sqrt((pt.x - x) ^ 2 + (pt.z - z) ^ 2) < 0.9 and G.pi < #G.path do
        G.pi += 1
        pt = G.path[G.pi]
    end
    if not pt then return false end
    if not G.best or d < G.best - 0.3 then
        G.best = d
        G.progAt = now
    end
    local dx, dz = pt.x - x, pt.z - z
    local dd = math.max(0.001, math.sqrt(dx * dx + dz * dz))
    local ik = RX.ik()
    if ik then
        local sx, sy = RX.joyFor(dx / dd, dz / dd)
        pcall(function() ik.touchMove = Vector2.new(sx, sy) end)
    end
    return false
end

-- result cards / boards opened after a run block the joystick: close them before walking
RX.closeMenus = function()
    local kit = RX.module("UIKit")
    if P:GetAttribute("HardcoreClearOpen") == true then
        local top = P:FindFirstChild("PlayerGui") and P.PlayerGui:FindFirstChild("PDHardcoreTop")
        local btn = top and top:FindFirstChild("HardcoreContinue", true)
        if btn and type(firesignal) == "function" then pcall(firesignal, btn.Activated) end
    end
    if kit and type(kit.activeMenu) == "function" and kit.activeMenu() and type(kit.closeActive) == "function" then
        pcall(kit.closeActive)
    elseif P:GetAttribute("MenuOpen") == true then
        -- event windows (e.g. Midwinter) are not registered as the active menu: Esc closes them
        pcall(function()
            local vim = game:GetService("VirtualInputManager")
            vim:SendKeyEvent(true, Enum.KeyCode.Escape, false, game)
            task.wait(0.05)
            vim:SendKeyEvent(false, Enum.KeyCode.Escape, false, game)
        end)
    end
end

-- Forge (Inventory "upgrade" with ItemData.forgeQuote(item, "gold", ...) + request id).
-- Only steps with 100% chance and no Void Ingots / hammers; cheapest first; keeps keepGold.
RX.forgePlan = function()
    local inv = RX.decode(P:GetAttribute("Inventory"), nil)
    local ID = RX.module("ItemData")
    if type(inv) ~= "table" or type(inv.equipped) ~= "table" or not (ID and ID.forgeQuote) then return nil end
    local byId = {}
    for _, it in ipairs(inv.items or {}) do if type(it) == "table" and it.id then byId[it.id] = it end end
    local mult = tonumber(P:GetAttribute("ForgeMult")) or 1
    local ing = tonumber(P:GetAttribute("VoidIngots")) or 0
    local paid = tonumber(P:GetAttribute("VoidIngotsPaid")) or 0
    local best, bq
    for _, id in pairs(inv.equipped) do
        local it = byId[id]
        if it and it.base then
            local ok, q = pcall(ID.forgeQuote, it, "gold", mult, ing, paid)
            if ok and type(q) == "table" and tonumber(q.gold) and (tonumber(q.chance) or 0) >= 1
                and (tonumber(q.ingots) or 0) == 0 and (tonumber(q.hammers) or 0) == 0 then
                if not bq or q.gold < bq.gold then best, bq = it, q end
            end
        end
    end
    return best, bq
end

RX.forgeOne = function(it, q)
    local inv = RX.moduleChild("Remotes", "Inventory")
    if not inv then return false end
    local before = tonumber(it.plus) or 0
    local quote = table.clone(q)
    quote.request = game:GetService("HttpService"):GenerateGUID(false)
    inv:FireServer("upgrade", it.id, quote)
    local t0 = os.clock()
    while os.clock() - t0 < 3 do
        task.wait(0.15)
        local cur = RX.decode(P:GetAttribute("Inventory"), nil)
        for _, x in ipairs(type(cur) == "table" and cur.items or {}) do
            if x.id == it.id and (tonumber(x.plus) or 0) > before then return true end
        end
    end
    return false
end

-- Merchant: an offer is worth it when its Power beats the equipped piece of that slot
-- (offhand only if it fits the weapon; VIP offers only for VIP players).
RX.merchantPick = function()
    local ms = RX.decode(P:GetAttribute("MerchantStock"), nil)
    local qol, ID = RX.module("QoL"), RX.module("ItemData")
    if type(ms) ~= "table" or not (qol and qol.itemPower and qol.inventory) then return nil end
    local okI, inv = pcall(qol.inventory)
    if not okI or type(inv) ~= "table" then return nil end
    local level = tonumber(P:GetAttribute("Level")) or 1
    local gold = tonumber(P:GetAttribute("Gold")) or 0
    local byId = {}
    for _, it in ipairs(inv.items or {}) do if type(it) == "table" and it.id then byId[it.id] = it end end
    local eq = type(inv.equipped) == "table" and inv.equipped or {}
    local function powOf(it)
        if not it then return 0 end
        local ok, p = pcall(qol.itemPower, it, level)
        return ok and tonumber(p) or 0
    end
    local best, bgain
    for _, o in ipairs(type(ms.list) == "table" and ms.list or {}) do
        if type(o) == "table" and o.kind == "item" and not o.sold and (not o.vip or P:GetAttribute("VIP") == true)
            and (tonumber(o.req) or 0) <= level and (tonumber(o.price) or math.huge) <= gold - S.keepGold then
            local it = { id = "offer", base = o.base, rarity = o.rarity, stats = o.stats, ilvl = o.ilvl,
                req = o.req, plus = 0, src = o.src }
            local slot = o.slot or (ID and ID.BASES and ID.BASES[o.base] and ID.BASES[o.base].slot)
            local cur
            if slot == "ring1" or slot == "ring2" or slot == "ring" then
                local a, b = powOf(byId[eq.ring1]), powOf(byId[eq.ring2])
                cur = math.min(a, b)
            else
                cur = powOf(byId[eq[slot]])
            end
            local fits = true
            if slot == "shield" and qol.offFits then
                local okF, f = pcall(qol.offFits, it, inv)
                fits = okF and f == true
            end
            local gain = powOf(it) - cur
            if fits and gain > 0 and (not bgain or gain > bgain) then best, bgain = o, gain end
        end
    end
    return best, bgain
end

-- Auto difficulty: highest tier whose level gate is met and whose Recommended Power
-- (MomentumData.RECOMMENDED) the player reaches (15% more in Hardcore).
-- Auto Difficulty. The game itself calls a player "ready" at 95% of the recommended Power
-- (MomentumData.READY) and "under" below 80%. Normal mode uses READY, Hardcore asks 100%.
-- After 3 clean wins in a row (no low-HP moment) on the chosen tier, the next tier is tried
-- from 90% of its recommended Power; a death/abandon blocks a tier for 30 min.
RX.bestTier = function()
    local sh, md = RX.module("Shared"), RX.module("MomentumData")
    if not (sh and sh.DUNGEONS and md and md.RECOMMENDED) then return nil end
    local level = tonumber(P:GetAttribute("Level")) or 1
    local power = tonumber(P:GetAttribute("Power")) or 0
    local ready = tonumber(md.READY) or 0.95
    local need = S.hardcore and math.max(1, ready) or ready
    local list = {}
    for _, id in ipairs(sh.DUNGEON_ORDER or {}) do
        local def = sh.DUNGEONS[id]
        for _, dn in ipairs(sh.DIFFICULTY_ORDER or { "easy", "medium", "hard" }) do
            local d = def and def.difficulties and def.difficulties[dn]
            local rec = tonumber(md.RECOMMENDED[id .. "_" .. dn])
            if d and rec and rec > 0 and level >= (tonumber(d.level) or 1) then
                list[#list + 1] = { id = id, dn = dn, rec = rec, key = id .. "_" .. dn }
            end
        end
    end
    local now = os.clock()
    local best, bestI = nil, 0
    for i, t in ipairs(list) do
        if power >= t.rec * need and (S.tierBad[t.key] or 0) <= now then best, bestI = t, i end
    end
    local why = ""
    if best then
        why = "Power " .. math.floor(power / best.rec * 100 + 0.5) .. "%"
        -- earned a try on the next tier
        local nextT = list[bestI + 1]
        if nextT and (S.cleanStreak[best.key] or 0) >= 3 and (S.tierBad[nextT.key] or 0) <= now
            and power >= nextT.rec * 0.9 then
            best = nextT
            why = "trying · Power " .. math.floor(power / nextT.rec * 100 + 0.5) .. "% · 3 clean wins"
        end
    end
    -- blocked tiers (death/abandon) for the status line
    local blocked = {}
    for key, untilT in pairs(S.tierBad) do
        if untilT > now then
            blocked[#blocked + 1] = key:gsub("_", " ") .. " " .. math.ceil((untilT - now) / 60) .. "m"
        end
    end
    if #blocked > 0 then why = why .. " · blocked: " .. table.concat(blocked, ", ") end
    S.diffWhy = why
    if not best then return nil end
    return best.id, best.dn
end

RX.hubTick = function()
    local now = os.clock()
    -- Stay Reward: the attribute drops to 0 when it can be claimed
    if S.autoStay and P:GetAttribute("StayRewardAt") == 0 and now - S.stayAt > 20 then
        S.stayAt = now
        local res = RX.hubCall("StayReward", "claim")
        S.stayNote = (type(res) == "table" and res.ok) and "claimed" or "retry"
    end
    -- Campfire bank (gold/xp earned while resting)
    local cg = tonumber(P:GetAttribute("CampfireGold")) or 0
    local cx = tonumber(P:GetAttribute("CampfireXP")) or 0
    if S.autoCampfire and (cg > 0 or cx > 0) and now - S.campAt > 20 and not S.hubGoal
        and now > (S.hubBlock["campfire"] or 0) then
        S.campAt = now
        local ok, res = RX.hubCall("Campfire", "claim")
        if ok then
            S.campNote = "+" .. RX.fmt(cg) .. " g, +" .. RX.fmt(cx) .. " xp"
        elseif tostring(res):lower():find("walk") then
            S.hubGoal = { id = "campfire", action = "campfire", since = now }
        else
            S.campNote = tostring(res)
        end
    end
    -- Vault: check the free opening every 2 min
    if S.autoVault and not S.hubGoal and now > (S.hubBlock["vault"] or 0) and now - S.vaultCheckAt > 120 then
        S.vaultCheckAt = now
        local res = RX.hubCall("Vault", "state")
        local st = type(res) == "table" and res.state or nil
        if type(st) == "table" then
            if (tonumber(st.stash) or 0) > 0 then RX.hubCall("Vault", "collect") end
            if st.free == true and st.ready == true and st.pending ~= true then
                S.hubGoal = { id = "vault", action = "vault", since = now }
                S.vaultNote = "free · walking"
            else
                local left = tonumber(st.resetIn)
                S.vaultNote = left and ("next in " .. math.floor(left / 60) .. " min") or "not ready"
            end
        end
    end
    -- Forge: walk to the forge when an equipped piece has a 100% gold step we can afford
    if S.autoForge and not S.hubGoal and now > (S.hubBlock["forge"] or 0) and now - S.forgeCheckAt > 30 then
        S.forgeCheckAt = now
        local it, q = RX.forgePlan()
        local gold = tonumber(P:GetAttribute("Gold")) or 0
        if it and gold - q.gold >= S.keepGold then
            S.hubGoal = { id = "forge", action = "forge", since = now }
            S.forgeNote = "walking"
        else
            S.forgeNote = it and ("next " .. RX.fmt(q.gold) .. " g") or "nothing to forge"
        end
    end
    -- Merchant: walk there when an offer beats the equipped piece
    if S.autoMerchant and not S.hubGoal and now > (S.hubBlock["merchant"] or 0) and now - S.merchCheckAt > 30 then
        S.merchCheckAt = now
        local o, gain = RX.merchantPick()
        if o then
            S.hubGoal = { id = "merchant", action = "merchant", since = now, offer = o }
            S.merchNote = "buying " .. tostring(o.base) .. " (+" .. tostring(math.floor(gain)) .. ")"
        else
            S.merchNote = "nothing better"
        end
    end
    local G = S.hubGoal
    if not G then return false end
    if now - G.since > 25 then
        -- could not reach it: try again in 10 min
        RX.stopMove()
        S.hubGoal = nil
        S.hubBlock[G.id] = now + 600
        if G.action == "vault" then S.vaultNote = "could not reach the vault"
        elseif G.action == "forge" then S.forgeNote = "could not reach the forge"
        elseif G.action == "merchant" then S.merchNote = "could not reach the merchant" end
        return false
    end
    if not G.menusClosed then
        G.menusClosed = true
        RX.closeMenus()
    end
    local tx, tz, r = RX.stationPos(G.id)
    if not tx then
        S.hubGoal = nil
        return false
    end
    -- steer at 20 Hz (the 0.4 s run loop overshoots the waypoints at town speed)
    local arrived = false
    local lastClose = 0
    while S.alive and os.clock() - G.since <= 25 do
        if os.clock() - lastClose > 0.8 then
            local kit = RX.module("UIKit")
            if P:GetAttribute("MenuOpen") == true or (kit and kit.activeMenu and kit.activeMenu()) then
                lastClose = os.clock()
                RX.closeMenus()
            end
        end
        if RX.walkTo(tx, tz, r) then
            arrived = true
            break
        end
        task.wait(0.05)
    end
    if not arrived then return true end
    task.wait(0.2)
    if G.action == "vault" then
        local res = RX.hubCall("Vault", "open")
        task.wait(0.6)
        RX.hubCall("Vault", "collect")
        S.vaultNote = (type(res) == "table" and res.ok) and "opened" or tostring(type(res) == "table" and res.err or res)
        S.vaultCheckAt = now
    elseif G.action == "campfire" then
        local ok, res = RX.hubCall("Campfire", "claim")
        S.campNote = ok and "claimed" or tostring(res)
    elseif G.action == "forge" then
        local hubR = RX.moduleChild("Remotes", "Hub")
        if hubR then pcall(function() return hubR:InvokeServer("open", "forge") end) end
        task.wait(0.3)
        local n = 0
        for _ = 1, 8 do
            local it, q = RX.forgePlan()
            local gold = tonumber(P:GetAttribute("Gold")) or 0
            if not it or gold - q.gold < S.keepGold then break end
            if not RX.forgeOne(it, q) then
                S.hubBlock["forge"] = os.clock() + 600
                break
            end
            n += 1
            S.forgeCount += 1
        end
        S.forgeNote = n > 0 and ("+" .. n .. " (" .. S.forgeCount .. " total)") or "forge refused"
    elseif G.action == "merchant" then
        local o = G.offer
        local hub = RX.moduleChild("Remotes", "Hub")
        -- the server only sells after the station was opened (what pressing E does)
        pcall(function() return hub:InvokeServer("open", "merchant") end)
        task.wait(0.3)
        local ok, res, msg = pcall(function() return hub:InvokeServer("stockBuy", o.offerId) end)
        if ok and res then
            S.merchCount += 1
            S.merchNote = "bought " .. tostring(o.base)
            task.wait(0.6)
            -- protect the new piece from Auto Sell until it is equipped
            S.keepIds = S.keepIds or {}
            local cur = RX.decode(P:GetAttribute("Inventory"), nil)
            for _, it in ipairs(type(cur) == "table" and cur.items or {}) do
                if it.base == o.base then S.keepIds[tostring(it.id)] = os.clock() + 120 end
            end
            pcall(RX["equipBest"])
        else
            S.merchNote = tostring(msg or res)
            S.hubBlock["merchant"] = os.clock() + 600
        end
    end
    task.wait(0.3)
    RX.closeMenus()
    S.hubGoal = nil
    return false
end

-- Daily bounties (P.Bounties JSON): Hub:InvokeServer("bountyClaim", id | "hunt" | "spin").
-- Works from anywhere (no walking). Verified: +1840 gold and +3 race spins.
RX.bountyTick = function()
    local b = RX.decode(P:GetAttribute("Bounties"), nil)
    if type(b) ~= "table" then
        S.bountyNote = "—"
        return
    end
    local todo = {}
    for _, q in ipairs(type(b.list) == "table" and b.list or {}) do
        if type(q) == "table" and not q.claimed and (tonumber(q.progress) or 0) >= (tonumber(q.goal) or 1) then
            todo[#todo + 1] = tostring(q.id)
        end
    end
    local h = b.hunt
    if type(h) == "table" and not h.claimed and (tonumber(h.need) or 0) > 0
        and (tonumber(h.beaten) or 0) >= (tonumber(h.need) or 1) then
        todo[#todo + 1] = "hunt"
    end
    local sp = b.spin
    if type(sp) == "table" and not sp.claimed and (tonumber(sp.progress) or 0) >= (tonumber(sp.goal) or 1) then
        todo[#todo + 1] = "spin"
    end
    local hub = RX.moduleChild("Remotes", "Hub")
    if #todo == 0 or not hub then
        local left = 0
        for _, q in ipairs(type(b.list) == "table" and b.list or {}) do
            if type(q) == "table" and not q.claimed then left += 1 end
        end
        S.bountyNote = left > 0 and (tostring(left) .. " in progress") or "all claimed"
        return
    end
    for _, id in ipairs(todo) do
        local ok, res = pcall(function() return hub:InvokeServer("bountyClaim", id) end)
        if ok and res then S.bountyClaims += 1 end
        task.wait(0.3)
    end
    S.bountyNote = "claimed " .. tostring(S.bountyClaims)
end

--// ===================== AUTO RUN =====================
-- LastRunResult: victory / cashout (Hardcore "take the loot") / death / abandon / recall.
-- A death or abandon on a tier blocks it for Auto Difficulty for 30 min (one tier lower).
RX.trackResult = function()
    local res = P:GetAttribute("LastRunResult")
    local rid = tostring(P:GetAttribute("LastRunGoldAt") or "") .. tostring(res)
    if res == nil or rid == S.lastResult then return end
    local first = S.lastResult == nil
    S.lastResult = rid
    if first then return end -- the result that was already there when the script loaded
    local tier = tostring(P:GetAttribute("LastRunDungeon") or S.dungeon) .. "_"
        .. tostring(P:GetAttribute("LastRunDifficulty") or S.difficulty)
    table.insert(S.runLog, 1, { res = tostring(res), tier = tier, room = S.roomIndex, of = S.roomCount })
    while #S.runLog > 10 do table.remove(S.runLog) end
    local r = tostring(res):lower()
    if (r == "victory" or r == "cashout") and not S.runLowHp then
        S.cleanStreak[tier] = (S.cleanStreak[tier] or 0) + 1
    else
        S.cleanStreak[tier] = 0
    end
    S.runLowHp = false
    if r == "death" or r == "dead" or r == "died" or r == "abandon" then
        local fails = 0
        for i = 1, math.min(5, #S.runLog) do
            local e = S.runLog[i]
            local er = e.res:lower()
            if e.tier == tier and er ~= "victory" and er ~= "cashout" and er ~= "recall" then
                fails = fails + 1
            end
        end
        if fails >= 1 and S.autoDiff then
            S.tierBad[tier] = os.clock() + 1800
        end
    end
end

RX.runLogText = function()
    local short = { victory = "V", cashout = "C", death = "D", dead = "D", died = "D",
        abandon = "A", recall = "R" }
    local parts = {}
    for i = 1, math.min(8, #S.runLog) do
        local r = S.runLog[i].res:lower()
        parts[#parts + 1] = short[r] or r:sub(1, 3)
    end
    return #parts > 0 and table.concat(parts, " ") or "—"
end

RX.runTick = function()
    pcall(RX.trackResult)
    if not S.autoRun then
        S.runNote = "off"
        return
    end
    local pd = RX.pd()
    local hub = RX.moduleChild("Remotes", "Hub")
    if not (pd and hub) then return end
    local now = os.clock()
    if now - S.runAt < 1.6 then return end
    local zone = tostring(P:GetAttribute("Zone") or "")
    local lobby = pd:GetAttribute("InLobby") == true
    local party = RX.decode(P:GetAttribute("Party"), nil)
    if type(party) ~= "table" then party = {} end
    if zone == "run" and lobby then
        S.runAt = now
        local diff = tostring(party.difficulty or S.difficulty)
        RX.fire("Run", "start", diff)
        S.runNote = "starting " .. diff
        return
    end
    if zone ~= "hub" then
        S.runNote = "wait"
        return
    end
    if RX.hubTick() then
        S.runNote = "town: " .. tostring(S.hubGoal and S.hubGoal.id or "")
        return
    end
    -- the chosen tier must be open for this level (new/alt accounts): otherwise use the best
    -- one the level allows
    do
        local sh = RX.module("Shared")
        local def = sh and sh.DUNGEONS and sh.DUNGEONS[S.dungeon]
        local d = def and def.difficulties and def.difficulties[S.difficulty]
        local need = d and tonumber(d.level) or 1
        local level = tonumber(P:GetAttribute("Level")) or 1
        if (not d or level < need) and not S.autoDiff then
            local bd, bf = RX.bestTier()
            S.dungeon, S.difficulty = bd or "desert", bf or "easy"
            S._applying = true
            pcall(function()
                local dd, lf, df = ui["dungeonDropdown"], RX["dungeonLabelFor"], ui["difficultyDropdown"]
                if dd and lf then dd:SetValue(lf(S.dungeon)) end
                if df then df:SetValue(S.difficulty) end
            end)
            S._applying = false
        end
    end
    if S.autoDiff then
        local bd, bf = RX.bestTier()
        if bd and (bd ~= S.dungeon or bf ~= S.difficulty) then
            S.dungeon, S.difficulty = bd, bf
            S._applying = true
            pcall(function()
                local dd, lf, df = ui["dungeonDropdown"], RX["dungeonLabelFor"], ui["difficultyDropdown"]
                if dd and lf then dd:SetValue(lf(bd)) end
                if df then df:SetValue(bf) end
            end)
            S._applying = false
            RX.savePrefs()
        end
        S.diffNote = bd and (tostring(bd) .. " " .. tostring(bf)
            .. (S.diffWhy ~= "" and (" (" .. S.diffWhy .. ")") or "")) or "—"
    end
    local leader = party.leader == P.UserId
    if not leader then
        S.runAt = now
        local ok, res = pcall(function()
            return hub:InvokeServer("partyCreate", {
                minLevel = 1,
                dungeon = tostring(S.dungeon),
                difficulty = tostring(S.difficulty),
                public = false,
                hardcore = S.hardcore == true,
            })
        end)
        S.runNote = "party " .. tostring(ok and res)
        return
    end
    local hc = S.hardcore == true
    if party.dungeon ~= S.dungeon or party.difficulty ~= S.difficulty
        or (party.hardcore == true) ~= hc then
        S.runAt = now
        pcall(function()
            return hub:InvokeServer("partySet", {
                dungeon = tostring(S.dungeon),
                difficulty = tostring(S.difficulty),
                public = false,
                hardcore = hc,
            })
        end)
        S.runNote = "party set" .. (hc and " hc" or "")
        return
    end
    if not party.startsAt then
        S.runAt = now
        pcall(function() return hub:InvokeServer("partyStart") end)
        S.runNote = "party start"
    end
end

-- Hardcore: before the boss the game shows "take the loot or face the boss?" and waits
-- forever (CashOutStage = "cards"). HardcoreFn:InvokeServer("cashout") takes the loot,
-- ("fight") opens the boss room (dying there loses the run's loot).
RX.hardcoreChoice = function()
    local stage = P:GetAttribute("CashOutStage")
    if stage ~= "cards" then return end
    if S.hcChoice == "Manual" then
        S.hcNote = "waiting for you"
        return
    end
    local now = os.clock()
    if now - S.hcAt < 3 then return end
    S.hcAt = now
    local choice = S.hcChoice == "Fight Boss" and "fight" or "cashout"
    local fn = RX.moduleChild("Remotes", "HardcoreFn")
    if not fn then return end
    local ok, res = pcall(function() return fn:InvokeServer(choice, nil) end)
    S.hcNote = (choice == "fight" and "boss" or "loot taken") .. (ok and res ~= false and "" or " (retry)")
end

--// ===================== REWARDS / GEAR / STATS =====================
RX.daily = function()
    local pd = RX.pd()
    if not pd then return end
    local cr = pd:FindFirstChild("CharacterRemotes")
    local claim = cr and cr:FindFirstChild("ClaimDaily")
    if not claim then
        S.dailyNote = "no remote"
        return
    end
    local ok, res = pcall(function() return claim:InvokeServer() end)
    if not ok then
        S.dailyNote = "error"
        return
    end
    if type(res) == "table" then
        local parts = {}
        for k, v in pairs(res) do
            if type(v) ~= "table" then
                parts[#parts + 1] = tostring(k) .. "=" .. tostring(v)
            end
        end
        S.dailyNote = table.concat(parts, " "):sub(1, 60)
    else
        S.dailyNote = tostring(res)
    end
end

--// ===================== SHOP: BOOSTS / BAG =====================
-- Boosts bought with gold (or given by events) wait in BoostBag until used:
-- ShopRemotes.Act("useBoost", key, "b"|"t"). Buying: Act("buyGold", key), limited per day.
RX.BOOST_LABELS = { "Gold", "Drop", "XP", "Power" }
RX.shopRemote = function(name)
    return RX.moduleChild("ShopRemotes", name)
end

RX.shopAct = function(...)
    local act = RX.shopRemote("Act")
    if not act then return nil end
    local args = table.pack(...)
    local ok, res = pcall(function()
        return act:InvokeServer(table.unpack(args, 1, args.n))
    end)
    if not ok then return nil end
    return res
end

RX.shopTick = function()
    if not (S.autoBoost or S.buyBoost or S.autoBagRow) then return end
    local gs = RX.shopRemote("GetState")
    if not gs then
        S.boostNote = "no shop"
        return
    end
    local ok, st = pcall(function() return gs:InvokeServer() end)
    if not ok or type(st) ~= "table" then return end
    local gold = tonumber(st.gold) or tonumber(P:GetAttribute("Gold")) or 0
    local keep = tonumber(S.keepGold) or 0
    local notes = {}
    if (S.autoBoost or S.buyBoost) and type(st.boosts) == "table" then
        for key, on in pairs(S.boostKeys) do
            local b = st.boosts[key]
            if on and type(b) == "table" then
                local left = tonumber(b.left) or 0
                if left > 0 then
                    notes[#notes + 1] = key .. " " .. math.floor(left / 60) .. "m"
                else
                    local src = nil
                    if (tonumber(b.bagB) or 0) > 0 then
                        src = "b"
                    elseif (tonumber(b.bagT) or 0) > 0 then
                        src = "t"
                    end
                    local price = tonumber(b.price) or math.huge
                    if not src and S.buyBoost and (tonumber(b.goldLeft) or 0) > 0
                        and gold - price >= keep then
                        local r = RX.shopAct("buyGold", key)
                        if type(r) == "table" and r.ok then
                            gold = gold - price
                            src = "b"
                            task.wait(0.5)
                        end
                    end
                    if src and S.autoBoost then
                        local r = RX.shopAct("useBoost", key, src)
                        if type(r) == "table" and r.ok then
                            S.boostCount = S.boostCount + 1
                            notes[#notes + 1] = key .. " on"
                        else
                            notes[#notes + 1] = key .. " ?"
                        end
                        task.wait(0.5)
                    elseif src then
                        notes[#notes + 1] = key .. " in bag"
                    end
                end
            end
        end
        S.boostNote = #notes > 0 and table.concat(notes, " · ") or "waiting"
    end
    if S.autoBagRow and type(st.bag) == "table" then
        local cost = tonumber(st.bag.nextRow)
        if cost and cost > 0 and gold - cost >= keep then
            local r = RX.shopAct("buyBagRow")
            if type(r) == "table" and r.ok then
                S.bagRowsBought = S.bagRowsBought + 1
                S.bagNote = "+1 row (" .. RX.fmt(cost) .. ")"
            else
                S.bagNote = "buy failed"
            end
        elseif cost and cost > 0 then
            S.bagNote = "next row " .. RX.fmt(cost) .. " · size " .. tostring(st.bag.size or "?")
        else
            S.bagNote = "max · size " .. tostring(st.bag.size or "?")
        end
    end
end

--// ===================== MIDWINTER CALENDAR =====================
-- Midwinter:InvokeServer("get") -> state.calendar.doors[{day,state,rewards}]
-- ("door", day) opens a ready door, or a missed one with a catch-up.
-- Doors with a "choice" reward need ("door", day, pick, Class).
-- The server answers "busy" to calls closer than ~2 s apart.
RX.MW_PIECES = { "Auto", "Chest", "Leggings", "Gloves", "Ring" }
RX.mwPick = function(rewards)
    for _, rw in ipairs(rewards or {}) do
        if type(rw) == "table" and rw.kind == "choice" and type(rw.options) == "table" then
            local opts = rw.options
            if S.mwPiece ~= "Auto" then
                for _, o in ipairs(opts) do
                    if o.slot == S.mwPiece then return o.pick, o.id end
                end
            end
            for _, o in ipairs(opts) do
                if o.id and not S.mwGot[tostring(o.id)] then return o.pick, o.id end
            end
            if opts[1] then return opts[1].pick, opts[1].id end
        end
    end
    return nil, nil
end

RX.midwinterTick = function()
    local mw = RX.moduleChild("Remotes", "Midwinter")
    if not mw then
        S.mwNote = "no event"
        return
    end
    local ok, r = pcall(function() return mw:InvokeServer("get") end)
    if not ok or type(r) ~= "table" or type(r.state) ~= "table" then
        S.mwNote = "busy"
        return
    end
    local st = r.state
    local cal = st.calendar
    if st.on == false or type(cal) ~= "table" or type(cal.doors) ~= "table" then
        S.mwNote = "off"
        return
    end
    local catchups = tonumber(cal.catchups) or 0
    local opened, pending = 0, 0
    for _, d in ipairs(cal.doors) do
        if type(d) == "table" then
            local state = d.state
            local can = state == "ready" or (state == "missed" and S.mwCatchup and catchups > 0)
            if can then
                task.wait(2.5)
                local pick, pid = RX.mwPick(d.rewards)
                local okD, res
                if pick then
                    okD, res = pcall(function()
                        return mw:InvokeServer("door", d.day, pick, P:GetAttribute("Class"))
                    end)
                else
                    okD, res = pcall(function() return mw:InvokeServer("door", d.day) end)
                end
                local good = okD and type(res) == "table" and (res.state ~= nil or res.ok == true)
                if good then
                    opened = opened + 1
                    S.mwDoors = S.mwDoors + 1
                    if state == "missed" then catchups = catchups - 1 end
                    if pid then
                        S.mwGot[tostring(pid)] = true
                        RX.savePrefs()
                    end
                else
                    pending = pending + 1
                end
            elseif state == "missed" then
                pending = pending + 1
            end
        end
    end
    local note = "day " .. tostring(cal.day or "?")
    if opened > 0 then note = note .. " · opened " .. opened end
    if pending > 0 then note = note .. " · " .. pending .. " left" end
    note = note .. " · catch-ups " .. tostring(catchups)
    S.mwNote = note
end

--// ===================== CODES =====================
RX.redeemCodes = function(text)
    local codes = RX.moduleChild("Remotes", "Codes")
    if not codes then
        S.codeNote = "codes offline"
        return
    end
    local done, bad, last = 0, 0, ""
    for raw in tostring(text or ""):gmatch("[^,;%s]+") do
        local code = raw:upper():gsub("[^%w]", "")
        if #code >= 2 and #code <= 24 and not S.codesDone[code] then
            -- the server allows about 6 tries a minute ("Too many tries"): wait and retry once
            for attempt = 1, 2 do
                S.codeNote = "checking " .. code
                local ok, res = pcall(function() return codes:InvokeServer("redeem", code) end)
                local msg = ok and type(res) == "table" and tostring(res.msg or res.text or "") or "error"
                if ok and type(res) == "table" and res.ok then
                    done = done + 1
                    S.codesDone[code] = true
                    last = code .. " ok"
                    break
                end
                if attempt == 1 and msg:lower():find("too many") then
                    S.codeNote = "rate limit, waiting 60s"
                    task.wait(61)
                else
                    bad = bad + 1
                    if msg:lower():find("already") then S.codesDone[code] = true end
                    last = code .. ": " .. msg
                    break
                end
            end
            task.wait(2)
        end
    end
    S.codeNote = ("ok " .. done .. " · failed " .. bad .. (last ~= "" and (" · " .. last) or "")):sub(1, 70)
    RX.savePrefs()
end

RX.equipBest = function()
    local qol = RX.module("QoL")
    if not (qol and qol.bestPlan and qol.inventory) then
        S.gearNote = "no QoL"
        return 0
    end
    local ok, inv = pcall(qol.inventory)
    if not ok or type(inv) ~= "table" then
        S.gearNote = "no bag"
        return 0
    end
    local total = 0
    if type(inv.items) == "table" then total = #inv.items end
    S.bagCount = total
    local level = tonumber(P:GetAttribute("Level")) or 1
    local ok2, plan = pcall(qol.bestPlan, inv, level)
    if not ok2 or type(plan) ~= "table" then
        S.gearNote = "no plan"
        return 0
    end
    local n = 0
    for _, e in ipairs(plan) do
        local item = e.item
        if item and item.id and not item.fav and (tonumber(e.delta) or 0) > 0
            then
            RX.fire("Inventory", "equip", item.id, e.slot)
            n = n + 1
        end
    end
    -- QoL.bestPlan leaves the offhand ("shield" slot: orbs, lanterns...) out: equip the
    -- strongest offhand that fits the weapon when it beats the worn one (or the slot is empty)
    local ID = RX.module("ItemData")
    if qol.itemPower and ID and ID.BASES then
        local eqIds = {}
        for _, id in pairs(type(inv.equipped) == "table" and inv.equipped or {}) do eqIds[tostring(id)] = true end
        local worn, wornP, best, bestP = nil, 0, nil, 0
        for _, it in ipairs(inv.items or {}) do
            local b = it.base and ID.BASES[it.base]
            if type(b) == "table" and b.slot == "shield" and (tonumber(it.req) or 0) <= level then
                local okP, pw = pcall(qol.itemPower, it, level)
                pw = okP and tonumber(pw) or 0
                if eqIds[tostring(it.id)] then
                    worn, wornP = it, pw
                else
                    local fits = true
                    if qol.offFits then
                        local okF, f = pcall(qol.offFits, it, inv)
                        fits = okF and f == true
                    end
                    if fits and pw > bestP then best, bestP = it, pw end
                end
            end
        end
        if best and bestP > wornP then
            RX.fire("Inventory", "equip", best.id, "shield")
            n = n + 1
        end
    end
    S.gearNote = n > 0 and ("equipped " .. tostring(n)) or "best gear"
    return n
end

--// ===================== AUTO SELL (salvage) =====================
-- Remotes.Inventory:FireServer("salvage", itemId) - the client sends only the
-- id (DungeonClient send("salvage", id)). Equipped items are read from the
-- QoL inventory snapshot (inv.equipped[slot] = id) and are never sold; the
-- equipped set is refreshed right after the best-gear pass.
RX.RARITY = { common = 1, uncommon = 2, rare = 3, epic = 4, legendary = 5,
    mythical = 6 }
RX.SELL_LABELS = { "Common", "Uncommon", "Rare", "Epic", "All" }

RX.sellWanted = function(rarityName)
    local set = S.sellRarities
    if type(set) ~= "table" then return false end
    if set.All or set.all then return true end
    local label = tostring(rarityName or "common"):lower()
    for k, v in pairs(set) do
        if v and tostring(k):lower() == label then return true end
    end
    return false
end

RX.sellLabel = function()
    local set = S.sellRarities
    if type(set) ~= "table" then return "—" end
    local parts = {}
    for _, label in ipairs(RX.SELL_LABELS) do
        if set[label] then parts[#parts + 1] = label end
    end
    if #parts == 0 then return "—" end
    return table.concat(parts, "+")
end

RX.bagInfo = function()
    local qol = RX.module("QoL")
    local inv = nil
    if qol and qol.inventory then
        local ok, r = pcall(qol.inventory)
        if ok and type(r) == "table" then inv = r end
    end
    local cap = tonumber(P:GetAttribute("BagSize"))
        or (RX.module("ItemData") and tonumber(RX.module("ItemData").INVENTORY_SIZE))
        or 36
    local n = inv and type(inv.items) == "table" and #inv.items or 0
    return inv, n, cap
end

RX.equippedIds = function(inv)
    local set = {}
    if type(inv) == "table" and type(inv.equipped) == "table" then
        for _, it in pairs(inv.equipped) do
            local id = type(it) == "table" and it.id or it
            if id then set[tostring(id)] = true end
        end
    end
    return set
end

RX.sellSalvage = function(forceAll)
    local inv, nItems, cap = RX.bagInfo()
    if not inv then
        S.sellNote = "no bag"
        return 0
    end
    local eq = RX.equippedIds(inv)
    local n = 0
    for _, it in ipairs(inv.items or {}) do
        local id = tostring(it.id or "")
        if id ~= "" and not eq[id] and not it.fav and not it.locked
            and (it.kind ~= "tome" or forceAll and not S.autoTomes)
            and os.clock() > ((S.keepIds or {})[id] or 0) then
            local rarity = tostring(it.rarity or "common"):lower()
            if forceAll or RX.sellWanted(rarity) then
                RX.fire("Inventory", "salvage", it.id)
                n = n + 1
                task.wait(0.22)
            end
        end
    end
    if n > 0 then
        S.sellCount = (S.sellCount or 0) + n
        S.sellNote = "sold " .. tostring(n)
            .. (forceAll and " (bag full)" or (" " .. RX.sellLabel()))
    else
        S.sellNote = "nothing to sell"
    end
    S.bagCount = nItems - n
    return n
end

RX.sellTick = function()
    if not (S.autoSell or S.sellWhenFull) then return end
    local now = os.clock()
    if now - (S.sellAt or 0) < 1.8 or S.selling then return end
    local inv, nItems, cap = RX.bagInfo()
    local full = inv ~= nil and nItems >= cap
    if S.sellWhenFull and not full and not S.autoSell then
        S.sellNote = "bag " .. tostring(nItems) .. "/" .. tostring(cap)
        return
    end
    S.sellAt = now
    -- always equip the best first, then sell what is left
    local okE, eqN = pcall(RX["equipBest"])
    if okE and type(eqN) == "number" and eqN > 0 then
        S.sellNote = "equipped " .. tostring(eqN) .. " first"
        return
    end
    S.selling = true
    task.spawn(function()
        local okS, errS = pcall(function()
            local n = RX.sellSalvage(false)
            if n == 0 and full then
                -- bag still full and nothing matched the rarities: sell any spare
                RX.sellSalvage(true)
            end
        end)
        if not okS then S.sellNote = "err " .. tostring(errS):sub(1, 30) end
        S.selling = false
    end)
end

--// ===================== SMART LOOT / TOMES / SKILLS =====================
-- Farm score of a skill: damage multiplier per cast x enemies it can reach / cooldown.
-- Support skills (heals, shields, Vitality) score 0 so they are only slotted when nothing
-- else is known.
RX.abilityScore = function(id)
    local Sh = RX.module("Shared")
    local a = Sh and Sh.ABILITIES and Sh.ABILITIES[id]
    if type(a) ~= "table" then return 0 end
    local function n(k) return tonumber(a[k]) or 0 end
    local m = n("mult")
    local healOnly = a.role == "Healer" and n("burn") == 0 and n("splash") == 0 and n("mult") == 0
    if a.stat == "Vitality" or healOnly or n("cooldown") <= 0 then return 0 end
    if a.role == "Healer" and n("base") > 0 then return 0 end
    local per = m
    if n("hits") > 0 then
        per = m * n("hits") + n("blades") * n("bladeMult") * n("hits")
    elseif n("strikes") > 0 then
        per = m * n("strikes")
    elseif n("needles") > 0 then
        local most = n("most") > 0 and n("most") or n("needles")
        per = m * math.min(n("needles"), most)
    elseif type(a.rings) == "table" or type(a.radii) == "table" then
        per = m * #(a.rings or a.radii) * 0.7
    elseif n("meteors") > 0 then
        per = m + n("meteorMult") * n("meteors") * 0.35
    elseif n("echoes") > 0 then
        per = m + n("echoes") * n("echo")
    elseif n("answer") > 0 then
        per = m + n("answer") * n("burst")
    elseif n("duration") > 0 and n("guard") > 0 then
        per = m * 2 -- defensive skill with a small damage part
    elseif n("duration") > 0 and (n("every") > 0 or n("gap") > 0) then
        local step = n("every") > 0 and n("every") or n("gap")
        per = m * n("duration") / step
    end
    if n("reach") > 0 then per = per * 0.5 end -- only lashes while basic attacking
    if n("last") > 0 and n("lastRadius") > 0 then per = per + n("last") end
    if n("tickMult") > 0 then per = per + n("tickMult") * n("duration") / 0.25 end
    if n("groundMult") > 0 and n("every") > 0 then per = per + n("groundMult") * n("ground") / n("every") end
    if n("burn") > 0 then
        if n("burnFor") > 0 then
            per = per + n("burn") * n("burnFor") * math.max(1, n("stacks")) * 0.5
        elseif n("duration") > 0 and n("every") > 0 then
            per = per + n("burn") * n("duration") / n("every")
        end
    end
    local t = 1
    if n("targets") > 0 then
        t = n("targets")
    elseif n("jumps") > 0 then
        local f = n("falloff") > 0 and n("falloff") or 1
        local sum = 0
        for i = 0, n("jumps") do sum = sum + f ^ i end
        t = n("jumps") + 1
        per = per * sum / t
    elseif type(a.rings) == "table" or type(a.radii) == "table" then
        local big = 0
        for _, r in ipairs(a.rings or a.radii) do big = math.max(big, tonumber(r) or 0) end
        t = math.clamp(big * 0.9, 1, 6)
    elseif n("radius") > 0 then
        t = math.clamp(n("radius") * 0.9, 1, 6)
    elseif n("width") > 0 or n("arc") > 0 or n("cone") > 0 or n("half") > 0 or n("blades") > 0 then
        t = 3
    end
    local cc = (n("stun") > 0 or n("freeze") > 0) and 1.1 or 1
    return per * t * cc / n("cooldown")
end

RX.knownAbilities = function()
    local list = RX.decode(P:GetAttribute("Abilities"), {})
    local set = {}
    for _, id in ipairs(list) do set[tostring(id)] = true end
    return list, set
end

-- the free slot keys (Q E R F) minus the locked ones, up to AbilitySlots
RX.abilityKeys = function()
    local Sh = RX.module("Shared")
    local keys = (Sh and type(Sh.ABILITY_KEYS) == "table") and Sh.ABILITY_KEYS or { "Q", "E", "R", "F" }
    local locked = tostring(P:GetAttribute("SlotsLocked") or "")
    local max = tonumber(P:GetAttribute("AbilitySlots")) or 3
    local out = {}
    for _, k in ipairs(keys) do
        if P:GetAttribute("AllSlots") == true or not locked:find(k, 1, true) then
            if #out < max then out[#out + 1] = k end
        end
    end
    return out
end

RX.slotBestAbilities = function()
    local Sh = RX.module("Shared")
    if not (Sh and Sh.ABILITIES) then return 0 end
    local class = P:GetAttribute("Class")
    local list = RX.knownAbilities()
    local ranked = {}
    for _, id in ipairs(list) do
        local def = Sh.ABILITIES[id]
        if type(def) == "table" and (def.role == nil or def.role == class) then
            ranked[#ranked + 1] = { id = tostring(id), score = RX.abilityScore(id) }
        end
    end
    table.sort(ranked, function(a, b) return a.score > b.score end)
    local keys = RX.abilityKeys()
    local slots = RX.decode(P:GetAttribute("Slots"), {})
    local changes = 0
    local names = {}
    for i, key in ipairs(keys) do
        local want = ranked[i] and ranked[i].id
        if want then
            names[#names + 1] = key .. " " .. ((Sh.ABILITIES[want] and Sh.ABILITIES[want].name) or want)
            if slots[key] ~= want then
                RX.fire("Inventory", "slot", key, want)
                changes = changes + 1
                task.wait(0.8)
                slots = RX.decode(P:GetAttribute("Slots"), slots)
            end
        end
    end
    S.abilNote = (#names > 0 and table.concat(names, " · ") or "no skills"):sub(1, 70)
    return changes
end

RX.tomeTick = function(inv)
    local Sh = RX.module("Shared")
    if not (Sh and Sh.ABILITIES) then return 0, 0 end
    local class = P:GetAttribute("Class")
    local _, known = RX.knownAbilities()
    local read, sold = 0, 0
    for _, it in ipairs(inv.items or {}) do
        if it.kind == "tome" and it.id and not it.fav and not it.locked then
            local ab = tostring(it.ability or "")
            local def = Sh.ABILITIES[ab]
            local mine = type(def) == "table" and (def.role == nil or def.role == class)
            if mine and not known[ab] then
                RX.fire("Inventory", "read", it.id)
                known[ab] = true
                read = read + 1
                task.wait(1)
            elseif not (S.keepOtherTomes and not mine) then
                RX.fire("Inventory", "salvage", it.id)
                sold = sold + 1
                task.wait(0.25)
            end
        end
    end
    S.tomesRead = S.tomesRead + read
    S.tomesSold = S.tomesSold + sold
    if read > 0 or sold > 0 then
        S.tomeNote = "read " .. S.tomesRead .. " · sold " .. S.tomesSold
    elseif S.tomeNote == "—" then
        S.tomeNote = "no new tomes"
    end
    return read, sold
end

-- equip everything with more Power (QoL.bestPlan + offhand), then sell every spare piece
-- that is not stronger than the worn one, whatever its rarity. A stronger piece that needs
-- a higher level is kept for later.
RX.smartGear = function(inv)
    local qol = RX.module("QoL")
    local ID = RX.module("ItemData")
    if not (qol and qol.itemPower and ID and ID.BASES) then
        S.smartNote = "no QoL"
        return 0
    end
    local level = tonumber(P:GetAttribute("Level")) or 1
    local function power(it)
        local ok, pw = pcall(qol.itemPower, it, level)
        return ok and tonumber(pw) or 0
    end
    local byId = {}
    for _, it in ipairs(inv.items or {}) do byId[tostring(it.id)] = it end
    local worn = {}
    local eq = RX.equippedIds(inv)
    for slot, id in pairs(type(inv.equipped) == "table" and inv.equipped or {}) do
        local it = byId[tostring(type(id) == "table" and id.id or id)]
        local key = tostring(slot):gsub("%d+$", "")
        local pw = it and power(it) or 0
        if worn[key] == nil or pw < worn[key] then worn[key] = pw end
    end
    local sold, kept = 0, 0
    for _, it in ipairs(inv.items or {}) do
        local id = tostring(it.id or "")
        local b = it.base and ID.BASES[it.base]
        if id ~= "" and it.kind ~= "tome" and type(b) == "table" and not eq[id]
            and not it.fav and not it.locked
            and os.clock() > ((S.keepIds or {})[id] or 0) then
            local cur = worn[tostring(b.slot)] or 0
            local future = (tonumber(it.req) or 0) > level and power(it) > cur
            if future then
                kept = kept + 1
            else
                RX.fire("Inventory", "salvage", it.id)
                sold = sold + 1
                task.wait(0.22)
            end
        end
    end
    S.smartSold = S.smartSold + sold
    S.sellCount = (S.sellCount or 0) + sold
    S.smartNote = "sold " .. S.smartSold .. (kept > 0 and (" · kept " .. kept .. " for later") or "")
    return sold
end

RX.smartTick = function()
    if S.selling then return end
    local inv, nItems = RX.bagInfo()
    if not inv then return end
    local now = os.clock()
    -- only when the bag changed (new drops) or every 20 s
    if nItems == S.smartBag and now - S.smartAt < 20 then return end
    S.smartAt = now
    S.selling = true
    local ok, err = pcall(function()
        local read = 0
        if S.autoTomes then read = RX.tomeTick(inv) end
        if read > 0 and S.autoAbilities then
            task.wait(1)
            RX.slotBestAbilities()
        end
        if S.smartLoot then
            local n = RX["equipBest"]()
            if n > 0 then
                S.smartNote = "equipped " .. n .. " (more Power)"
                S.smartAt = 0 -- sell on the next pass, after the swap lands
            else
                local fresh = RX.bagInfo()
                if fresh then RX.smartGear(fresh) end
            end
        end
    end)
    if not ok then S.smartNote = "err " .. tostring(err):sub(1, 40) end
    local _, after = RX.bagInfo()
    S.smartBag = after
    S.bagCount = after
    S.selling = false
end

RX.spendStats = function()
    local pts = tonumber(P:GetAttribute("StatPoints")) or 0
    if pts <= 0 then
        S.statNote = "no points"
        return
    end
    -- SpendStat takes the stat NAME ("SpellPower"); the index was ignored by the server
    RX.fire("SpendStat", tostring(S.statName), pts)
    S.statNote = tostring(S.statName) .. " +" .. tostring(pts)
end

--// ===================== ANTI AFK =====================
-- The game has its own AFK timer (QoLClient): after 1110 s without real mouse/keyboard input
-- the client sends QoL "afk" and the server moves the player to another server. Its limits
-- live in a local table {warn = 960, move = 1020, hop = 1110}; with Anti AFK on they are
-- pushed out of reach (restored when Anti AFK is turned off or the script unloads).
RX.afkGuard = function()
    local now = os.clock()
    if S.antiAfk and S.alive and now - S.afkClickAt > 240 then
        -- Roblox's own 20 min idle kick
        S.afkClickAt = now
        pcall(function()
            local VU = game:GetService("VirtualUser")
            VU:CaptureController()
            VU:ClickButton2(Vector2.new(0, 0))
        end)
    end
    local fgc = getgenv().filtergc
    if type(fgc) ~= "function" then
        S.afkNote = "only Roblox idle (no filtergc)"
        return
    end
    -- there can be more than one copy (old client scripts after a rejoin): patch all of them
    local ok, res = pcall(fgc, "table", { Keys = { "hop", "warn", "move" } }, false)
    if not ok or type(res) ~= "table" then
        S.afkNote = "game timer not found"
        return
    end
    local orig = S.afkOrig or setmetatable({}, { __mode = "k" })
    S.afkOrig = orig
    local n = 0
    for _, t in ipairs(res) do
        local hop, warn, move = rawget(t, "hop"), rawget(t, "warn"), rawget(t, "move")
        if type(hop) == "number" and type(warn) == "number" and type(move) == "number" and hop > 0 then
            if S.antiAfk and S.alive then
                if hop < 1e8 then
                    orig[t] = { warn, move, hop } -- array: must not match the key filter itself
                    t.warn, t.move, t.hop = 1e9, 1e9, 1e9
                end
                n = n + 1
            elseif hop >= 1e8 then
                local o = orig[t] or { 960, 1020, 1110 }
                t.warn, t.move, t.hop = o[1], o[2], o[3]
                orig[t] = nil
            end
        end
    end
    if S.antiAfk and S.alive then
        S.afkNote = n > 0 and "server hop blocked" or "game timer not found"
    else
        S.afkNote = "off"
    end
end

RX.antiAfkInit = function()
    pcall(function()
        local VU = game:GetService("VirtualUser")
        P.Idled:Connect(function()
            if not (S.alive and S.antiAfk) then return end
            pcall(function()
                VU:CaptureController()
                VU:ClickButton2(Vector2.new(0, 0))
            end)
        end)
    end)
end

--// ===================== UI =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "LOOT PIXEL DUNGEONS",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v1.4")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Loot Pixel Dungeons!",
    Creator = "Tiny Tavern",
    Links = {
        { Title = "Community", Url = "discord.gg/GdpHRnqG8p",
            Icon = "message-circle" },
        { Title = "Website", Url = "https://frutuoso-hub.pages.dev/",
            Icon = "globe" },
    },
})

Window:AddDiscordTab({
    Title = "Frutuoso",
    Invite = "discord.gg/GdpHRnqG8p",
    Website = "https://frutuoso-hub.pages.dev/",
    Description = "Updates, support and new releases all land first here.",
})

--// --------------------- FARM TAB ---------------------
local FarmTab = Window:AddTab("Farm", "zap")
local FarmBox = UI:ControlBox(FarmTab, "Left", "Auto Run", "zap")

local dungeonLabels, dungeonIds = {}, {}
do
    local shared = RX.module("Shared")
    local order = shared and shared.DUNGEON_ORDER or { "desert", "crypt",
        "forge", "storm", "wyrm" }
    local defs = shared and shared.DUNGEONS or {}
    for _, id in ipairs(order) do
        local def = defs[id]
        if def and not def.hidden then
            local name = tostring(def.name or id)
            dungeonIds[name] = id
            dungeonLabels[#dungeonLabels + 1] = name
        end
    end
    if #dungeonLabels == 0 then dungeonLabels = { "DESERT TEMPLE" } end
    dungeonIds["DESERT TEMPLE"] = "desert"
end

local function dungeonLabelFor(id)
    for label, key in pairs(dungeonIds) do
        if key == id then return label end
    end
    return dungeonLabels[1]
end
RX.dungeonLabelFor = dungeonLabelFor

ui.dungeonDropdown = FarmBox:AddDropdown("Dungeon", {
    Text = "Dungeon",
    Default = 1,
    Values = dungeonLabels,
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local val = v
        if type(val) == "table" then val = next(val) end
        if type(val) == "number" then val = dungeonLabels[val] end
        local id = dungeonIds[tostring(val)]
        if id then S.dungeon = id end
        RX.savePrefs()
    end,
})

ui.difficultyDropdown = FarmBox:AddDropdown("Difficulty", {
    Text = "Difficulty",
    Default = 1,
    Values = { "easy", "medium", "hard" },
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local val = v
        if type(val) == "table" then val = next(val) end
        if type(val) == "number" then
            val = ({ "easy", "medium", "hard" })[val]
        end
        if val == "easy" or val == "medium" or val == "hard" then
            S.difficulty = val
        end
        RX.savePrefs()
    end,
})

ui.autoDiffToggle = FarmBox:AddToggle("AutoDifficulty", {
    Text = "Auto Difficulty (best for level/Power)",
    Default = S.autoDiff,
    Callback = function(v)
        if S._applying then return end
        S.autoDiff = v == true
        RX.savePrefs()
    end,
})
ui.autoRunToggle = FarmBox:AddToggle("AutoRun", {
    Text = "Auto Run",
    Default = S.autoRun,
    Callback = function(v)
        if S._applying then return end
        S.autoRun = v == true
        S.runAt = 0
        RX.savePrefs()
    end,
})
ui.hardcoreToggle = FarmBox:AddToggle("Hardcore", {
    Text = "Hardcore",
    Default = S.hardcore,
    Callback = function(v)
        if S._applying then return end
        S.hardcore = v == true
        RX.savePrefs()
    end,
})
ui.hcChoiceDropdown = FarmBox:AddDropdown("HardcoreChoice", {
    Text = "Before the boss (Hardcore)",
    Default = 1,
    Values = { "Take Loot", "Fight Boss", "Manual" },
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local val = v
        if type(val) == "table" then val = next(val) end
        if type(val) == "number" then val = ({ "Take Loot", "Fight Boss", "Manual" })[val] end
        if val == "Take Loot" or val == "Fight Boss" or val == "Manual" then S.hcChoice = val end
        RX.savePrefs()
    end,
})

UI.ButtonRow(FarmBox, {
    { Text = "Start Run", Func = function()
        S.autoRun = true
        S.runAt = 0
        RX.applyUI()
        RX.notify("auto run on")
    end },
    { Text = "Stop All", Func = function()
        S.autoRun = false
        S.autoCombat = false
        S.autoSkills = false
        S.autoAdvance = false
        S.autoFinisher = false
        RX.applyUI()
        RX.notify("stopped")
    end },
})

local CombatBox = UI:ControlBox(FarmTab, "Left", "Auto Combat", "sword")
ui.autoCombatToggle = CombatBox:AddToggle("AutoCombat", {
    Text = "Auto Combat",
    Default = S.autoCombat,
    Callback = function(v)
        if S._applying then return end
        S.autoCombat = v == true
        RX.savePrefs()
    end,
})
ui.autoSkillsToggle = CombatBox:AddToggle("AutoSkills", {
    Text = "Auto Skills",
    Default = S.autoSkills,
    Callback = function(v)
        if S._applying then return end
        S.autoSkills = v == true
        RX.savePrefs()
    end,
})
ui.autoFinisherToggle = CombatBox:AddToggle("AutoFinisher", {
    Text = "Auto Finisher",
    Default = S.autoFinisher,
    Callback = function(v)
        if S._applying then return end
        S.autoFinisher = v == true
        RX.savePrefs()
    end,
})
ui.autoAdvanceToggle = CombatBox:AddToggle("AutoAdvance", {
    Text = "Auto Advance",
    Default = S.autoAdvance,
    Callback = function(v)
        if S._applying then return end
        S.autoAdvance = v == true
        RX.savePrefs()
    end,
})
ui.autoDodgeToggle = CombatBox:AddToggle("AutoDodge", {
    Text = "Auto Dodge",
    Default = S.autoDodge,
    Callback = function(v)
        if S._applying then return end
        S.autoDodge = v == true
        RX.savePrefs()
    end,
})
ui.kiteSlider = CombatBox:AddSlider("KiteRange", {
    Text = "Keep Distance (0 = off)",
    Default = S.kiteRange,
    Min = 0,
    Max = 10,
    Rounding = 0,
    Callback = function(v)
        if S._applying then return end
        S.kiteRange = math.clamp(tonumber(v) or 0, 0, 10)
        RX.savePrefs()
    end,
})
ui.lowHpSlider = CombatBox:AddSlider("LowHpRetreat", {
    Text = "Back Away Below HP % (0 = off)",
    Default = S.lowHpPct,
    Min = 0,
    Max = 80,
    Rounding = 0,
    Callback = function(v)
        if S._applying then return end
        S.lowHpPct = math.clamp(tonumber(v) or 0, 0, 80)
        RX.savePrefs()
    end,
})
ui.autoTrapsToggle = CombatBox:AddToggle("AutoTraps", {
    Text = "Avoid Traps",
    Default = S.autoTraps,
    Callback = function(v)
        if S._applying then return end
        S.autoTraps = v == true
        RX.savePrefs()
    end,
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.fTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "hp", Label = "HP", Value = "0" },
        { Key = "gold", Label = "Gold", Value = "0" },
        { Key = "level", Label = "Level", Value = "1" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "Phase", Right = "Badge",
    Value = "idle", Tone = "Neutral" })
ui.fRoom = UI.Row(FarmStatus, { Label = "Room", Value = "—" })
ui.fWave = UI.Row(FarmStatus, { Label = "Wave", Value = "—" })
ui.fEnemies = UI.Row(FarmStatus, { Label = "Enemies", Value = "0" })
ui.fTarget = UI.Row(FarmStatus, { Label = "Target", Value = "—" })
ui.fRunNote = UI.Row(FarmStatus, { Label = "Run", Value = "off" })
ui.fRuns = UI.Row(FarmStatus, { Label = "Runs", Value = "0" })
ui.fLastRuns = UI.Row(FarmStatus, { Label = "Last runs", Value = "—" })
ui.fRates = UI.Row(FarmStatus, { Label = "Per hour", Value = "—" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—",
    Last = true })

--// --------------------- REWARDS TAB ---------------------
local RewardsTab = Window:AddTab("Rewards", "gift")
local RewardsBox = UI:ControlBox(RewardsTab, "Left", "Rewards", "gift")
ui.autoDailyToggle = RewardsBox:AddToggle("AutoDaily", {
    Text = "Auto Daily",
    Default = S.autoDaily,
    Callback = function(v)
        if S._applying then return end
        S.autoDaily = v == true
        RX.savePrefs()
    end,
})
ui.autoLootToggle = RewardsBox:AddToggle("AutoLoot", {
    Text = "Auto Loot",
    Default = S.autoLoot,
    Callback = function(v)
        if S._applying then return end
        S.autoLoot = v == true
        RX.savePrefs()
    end,
})
ui.autoBoonToggle = RewardsBox:AddToggle("AutoBoon", {
    Text = "Auto Boon Card",
    Default = S.autoBoon,
    Callback = function(v)
        if S._applying then return end
        S.autoBoon = v == true
        RX.savePrefs()
    end,
})
ui.autoVaultToggle = RewardsBox:AddToggle("AutoVault", {
    Text = "Auto Vault (free)",
    Default = S.autoVault,
    Callback = function(v)
        if S._applying then return end
        S.autoVault = v == true
        S.vaultCheckAt = 0
        RX.savePrefs()
    end,
})
ui.autoCampfireToggle = RewardsBox:AddToggle("AutoCampfire", {
    Text = "Auto Campfire",
    Default = S.autoCampfire,
    Callback = function(v)
        if S._applying then return end
        S.autoCampfire = v == true
        RX.savePrefs()
    end,
})
ui.autoStayToggle = RewardsBox:AddToggle("AutoStay", {
    Text = "Auto Stay Reward",
    Default = S.autoStay,
    Callback = function(v)
        if S._applying then return end
        S.autoStay = v == true
        RX.savePrefs()
    end,
})
ui.autoBountyToggle = RewardsBox:AddToggle("AutoBounty", {
    Text = "Auto Claim Bounties",
    Default = S.autoBounty,
    Callback = function(v)
        if S._applying then return end
        S.autoBounty = v == true
        S.bountyAt = 0
        RX.savePrefs()
    end,
})
UI.ButtonRow(RewardsBox, {
    { Text = "Claim Daily", Func = function()
        S.dailyAt = 0
        RX.daily()
        RX.notify("daily checked")
    end },
})
ui.shopBox = UI:ControlBox(RewardsTab, "Left", "Shop & Events", "shopping-cart")
ui.autoBoostToggle = ui.shopBox:AddToggle("AutoBoost", {
    Text = "Auto Use Boosts",
    Default = S.autoBoost,
    Callback = function(v)
        if S._applying then return end
        S.autoBoost = v == true
        S.shopAt = 0
        RX.savePrefs()
    end,
})
ui.buyBoostToggle = ui.shopBox:AddToggle("BuyBoost", {
    Text = "Buy Boosts With Gold",
    Default = S.buyBoost,
    Callback = function(v)
        if S._applying then return end
        S.buyBoost = v == true
        S.shopAt = 0
        RX.savePrefs()
    end,
})
ui.boostKeysDropdown = ui.shopBox:AddDropdown("BoostKeys", {
    Text = "Boosts",
    Default = { "Gold", "XP" },
    Values = RX.BOOST_LABELS,
    Multi = true,
    Callback = function(v)
        if S._applying then return end
        S.boostKeys = {}
        if type(v) == "table" then
            for name, on in pairs(v) do
                if on then S.boostKeys[tostring(name):lower()] = true end
            end
        elseif type(v) == "string" then
            S.boostKeys[v:lower()] = true
        end
        S.shopAt = 0
        RX.savePrefs()
    end,
})
ui.autoBagRowToggle = ui.shopBox:AddToggle("AutoBagRow", {
    Text = "Auto Expand Bag",
    Default = S.autoBagRow,
    Callback = function(v)
        if S._applying then return end
        S.autoBagRow = v == true
        S.shopAt = 0
        RX.savePrefs()
    end,
})
ui.autoMidwinterToggle = ui.shopBox:AddToggle("AutoMidwinter", {
    Text = "Auto Midwinter Calendar",
    Default = S.autoMidwinter,
    Callback = function(v)
        if S._applying then return end
        S.autoMidwinter = v == true
        S.mwAt = 0
        RX.savePrefs()
    end,
})
ui.mwCatchupToggle = ui.shopBox:AddToggle("MidwinterCatchup", {
    Text = "Use Catch-ups (missed days)",
    Default = S.mwCatchup,
    Callback = function(v)
        if S._applying then return end
        S.mwCatchup = v == true
        S.mwAt = 0
        RX.savePrefs()
    end,
})
ui.mwPieceDropdown = ui.shopBox:AddDropdown("MidwinterPiece", {
    Text = "Calendar Set Piece",
    Default = S.mwPiece,
    Values = RX.MW_PIECES,
    Callback = function(v)
        if S._applying then return end
        S.mwPiece = tostring(v or "Auto")
        RX.savePrefs()
    end,
})
ui.codeInput = ui.shopBox:AddInput("RedeemCodes", {
    Text = "Codes (comma separated)",
    Default = "",
    Finished = true,
    ClearTextOnFocus = false,
    ClearTextOnBlur = false,
    Placeholder = "CODE1, CODE2",
})
UI.ButtonRow(ui.shopBox, {
    { Text = "Redeem Codes", Func = function()
        local text = ui.codeInput and ui.codeInput.Value or ""
        task.spawn(RX.redeemCodes, text)
        RX.notify("redeeming codes")
    end },
    { Text = "Check Now", Func = function()
        S.shopAt = 0
        S.mwAt = 0
        RX.notify("shop/events checked")
    end },
})
local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rDaily = UI.Row(RewardsStatus, { Label = "Daily", Value = "—" })
ui.rBoon = UI.Row(RewardsStatus, { Label = "Boon", Value = "—" })
ui.rLoot = UI.Row(RewardsStatus, { Label = "Loot", Value = "—" })
ui.rBounty = UI.Row(RewardsStatus, { Label = "Bounties", Value = "—" })
ui.rVault = UI.Row(RewardsStatus, { Label = "Vault", Value = "—" })
ui.rCamp = UI.Row(RewardsStatus, { Label = "Campfire", Value = "—" })
ui.rStay = UI.Row(RewardsStatus, { Label = "Stay Reward", Value = "—" })
ui.rBoost = UI.Row(RewardsStatus, { Label = "Boosts", Value = "—" })
ui.rBagRow = UI.Row(RewardsStatus, { Label = "Bag", Value = "—" })
ui.rMidwinter = UI.Row(RewardsStatus, { Label = "Midwinter", Value = "—" })
ui.rCodes = UI.Row(RewardsStatus, { Label = "Codes", Value = "—",
    Last = true })

--// --------------------- GEAR TAB ---------------------
local GearTab = Window:AddTab("Gear", "shield")
local GearBox = UI:ControlBox(GearTab, "Left", "Gear", "shield")
ui.autoEquipToggle = GearBox:AddToggle("AutoEquip", {
    Text = "Auto Equip Best",
    Default = S.autoEquip,
    Callback = function(v)
        if S._applying then return end
        S.autoEquip = v == true
        RX.savePrefs()
    end,
})
ui.smartLootToggle = GearBox:AddToggle("SmartLoot", {
    Text = "Smart Loot (equip more Power, sell rest)",
    Default = S.smartLoot,
    Callback = function(v)
        if S._applying then return end
        S.smartLoot = v == true
        S.smartAt = 0
        RX.savePrefs()
    end,
})
ui.autoTomesToggle = GearBox:AddToggle("AutoTomes", {
    Text = "Auto Read Tomes (sell duplicates)",
    Default = S.autoTomes,
    Callback = function(v)
        if S._applying then return end
        S.autoTomes = v == true
        S.smartAt = 0
        RX.savePrefs()
    end,
})
ui.keepOtherTomesToggle = GearBox:AddToggle("KeepOtherTomes", {
    Text = "Keep Other Class Tomes",
    Default = S.keepOtherTomes,
    Callback = function(v)
        if S._applying then return end
        S.keepOtherTomes = v == true
        RX.savePrefs()
    end,
})
ui.autoAbilitiesToggle = GearBox:AddToggle("AutoAbilities", {
    Text = "Auto Best Skills (farm score)",
    Default = S.autoAbilities,
    Callback = function(v)
        if S._applying then return end
        S.autoAbilities = v == true
        S.abilAt = 0
        RX.savePrefs()
    end,
})
ui.autoSellToggle = GearBox:AddToggle("AutoSell", {
    Text = "Auto Sell",
    Default = S.autoSell,
    Callback = function(v)
        if S._applying then return end
        S.autoSell = v == true
        RX.savePrefs()
    end,
})
ui.sellRarityDropdown = GearBox:AddDropdown("SellRarity", {
    Text = "Sell Rarity",
    Default = { "Common" },
    Values = RX.SELL_LABELS,
    Multi = true,
    Callback = function(v)
        if S._applying then return end
        S.sellRarities = {}
        if type(v) == "table" then
            for name, on in pairs(v) do
                if on then S.sellRarities[tostring(name)] = true end
            end
        elseif type(v) == "string" then
            S.sellRarities[v] = true
        end
        RX.savePrefs()
    end,
})
ui.sellFullToggle = GearBox:AddToggle("SellWhenFull", {
    Text = "Sell When Full",
    Default = S.sellWhenFull,
    Callback = function(v)
        if S._applying then return end
        S.sellWhenFull = v == true
        RX.savePrefs()
    end,
})
ui.autoForgeToggle = GearBox:AddToggle("AutoForge", {
    Text = "Auto Forge (gold, 100% steps)",
    Default = S.autoForge,
    Callback = function(v)
        if S._applying then return end
        S.autoForge = v == true
        S.forgeCheckAt = 0
        S.hubBlock["forge"] = 0
        RX.savePrefs()
    end,
})
ui.autoMerchantToggle = GearBox:AddToggle("AutoMerchant", {
    Text = "Smart Merchant (buy upgrades)",
    Default = S.autoMerchant,
    Callback = function(v)
        if S._applying then return end
        S.autoMerchant = v == true
        S.merchCheckAt = 0
        S.hubBlock["merchant"] = 0
        RX.savePrefs()
    end,
})
ui.keepGoldSlider = GearBox:AddSlider("KeepGold", {
    Text = "Keep Gold (forge/merchant/boosts/bag)",
    Default = S.keepGold,
    Min = 0,
    Max = 200000,
    Rounding = 0,
    Callback = function(v)
        if S._applying then return end
        S.keepGold = math.max(0, math.floor(tonumber(v) or 0))
        RX.savePrefs()
    end,
})
UI.ButtonRow(GearBox, {
    { Text = "Equip Best", Func = function()
        local n = RX.equipBest()
        RX.notify("equipped " .. tostring(n))
    end },
    { Text = "Sell Now", Func = function()
        S.sellAt = 0
        if not S.autoSell then
            local n = RX.equipBest()
            if n == 0 then RX.sellSalvage() end
        end
        RX.notify("sell checked")
    end },
})
local GearStatus = UI:StatusBox(GearTab, "Right", "Status", "activity")
ui.gPower = UI.Row(GearStatus, { Label = "Power", Value = "0" })
ui.gBag = UI.Row(GearStatus, { Label = "Bag", Value = "0" })
ui.gNote = UI.Row(GearStatus, { Label = "Gear", Value = "—" })
ui.gSell = UI.Row(GearStatus, { Label = "Sell", Value = "—" })
ui.gForge = UI.Row(GearStatus, { Label = "Forge", Value = "—" })
ui.gMerch = UI.Row(GearStatus, { Label = "Merchant", Value = "—" })
ui.gSmart = UI.Row(GearStatus, { Label = "Smart Loot", Value = "—" })
ui.gTomes = UI.Row(GearStatus, { Label = "Tomes", Value = "—" })
ui.gSkills = UI.Row(GearStatus, { Label = "Skills", Value = "—",
    Last = true })

--// --------------------- PLAYER TAB ---------------------
local PlayerTab = Window:AddTab("Player", "user")
local PlayerBox = UI:ControlBox(PlayerTab, "Left", "Player", "user")
ui.antiAfkToggle = PlayerBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v)
        if S._applying then return end
        S.antiAfk = v == true
        pcall(RX.afkGuard)
        RX.savePrefs()
    end,
})
ui.autoStatsToggle = PlayerBox:AddToggle("AutoStats", {
    Text = "Auto Spend Stats",
    Default = S.autoStats,
    Callback = function(v)
        if S._applying then return end
        S.autoStats = v == true
        RX.savePrefs()
    end,
})
ui.statDropdown = PlayerBox:AddDropdown("Stat", {
    Text = "Stat",
    Default = 2,
    Values = { "PhysicalPower", "SpellPower", "Vitality" },
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local val = v
        if type(val) == "table" then val = next(val) end
        if type(val) == "number" then
            val = ({ "PhysicalPower", "SpellPower", "Vitality" })[val]
        end
        local names = { PhysicalPower = true, SpellPower = true,
            Vitality = true }
        if names[val] then S.statName = val end
        RX.savePrefs()
    end,
})
local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Status", "activity")
ui.pStat = UI.Row(PlayerStatus, { Label = "Stats", Value = "—" })
ui.pAfk = UI.Row(PlayerStatus, { Label = "Anti AFK", Value = "—" })
ui.pStatNote = UI.Row(PlayerStatus, { Label = "Note", Value = "—",
    Last = true })

--// --------------------- CONFIG TAB ---------------------
local ConfigTab = Window:AddTab("Config", "settings")
local ConfigBox = UI:ControlBox(ConfigTab, "Left", "Config", "settings")
-- (settings are saved automatically on every change; the Configuration box below saves
-- named configs)
UI.ButtonRow(ConfigBox, {
    { Text = "Reload UI", Func = function()
        task.spawn(function()
            -- users load the script from the worker, so reload from there
            local src = fetchRemoteSource({ SCRIPT_URL }, 1000)
            if not src then
                RX.notify("reload failed: script not reachable")
                return
            end
            local fn = loadstring(src, "=FrutuosoLootPixel")
            if fn then pcall(fn) end
        end)
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Unload", Func = function()
        local st = P.PlayerGui:FindFirstChild("FrutuosoLootPixelState")
        local c = st and st:FindFirstChild("FrutuosoLootPixelControl")
        if c then pcall(function() c:Invoke("Unload") end) end
    end },
    { Text = "Copy Game URL", Func = function()
        if type(setclipboard) == "function" then
            pcall(setclipboard,
                "https://www.roblox.com/games/" .. tostring(PLACE_ID))
        end
        RX.notify("url copied")
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Copy Script URL", Func = function()
        if type(setclipboard) == "function" then pcall(setclipboard, SCRIPT_URL)
        end
        RX.notify("url copied")
    end },
    { Text = "Discord", Func = function()
        if type(setclipboard) == "function" then
            pcall(setclipboard, "https://discord.gg/GdpHRnqG8p")
        end
        RX.notify("discord copied")
    end },
})

local okTheme = pcall(function()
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
end)

--// ===================== UI SYNC HELPERS =====================
RX.applyUI = function()
    S._applying = true
    pcall(function()
        if ui.autoRunToggle then ui.autoRunToggle:SetValue(S.autoRun) end
        if ui.autoCombatToggle then
            ui.autoCombatToggle:SetValue(S.autoCombat) end
        if ui.autoSkillsToggle then
            ui.autoSkillsToggle:SetValue(S.autoSkills) end
        if ui.autoFinisherToggle then
            ui.autoFinisherToggle:SetValue(S.autoFinisher) end
        if ui.autoAdvanceToggle then
            ui.autoAdvanceToggle:SetValue(S.autoAdvance) end
        if ui.autoDodgeToggle then
            ui.autoDodgeToggle:SetValue(S.autoDodge) end
        if ui.autoTrapsToggle then
            ui.autoTrapsToggle:SetValue(S.autoTraps) end
        if ui.autoLootToggle then
            ui.autoLootToggle:SetValue(S.autoLoot) end
        if ui.autoBoonToggle then
            ui.autoBoonToggle:SetValue(S.autoBoon) end
        if ui.hardcoreToggle then
            ui.hardcoreToggle:SetValue(S.hardcore) end
        if ui.hcChoiceDropdown then
            ui.hcChoiceDropdown:SetValue(S.hcChoice) end
        if ui.autoSellToggle then
            ui.autoSellToggle:SetValue(S.autoSell) end
        if ui.sellRarityDropdown then
            ui.sellRarityDropdown:SetValue(S.sellRarities) end
        if ui.sellFullToggle then
            ui.sellFullToggle:SetValue(S.sellWhenFull) end
        if ui.kiteSlider then ui.kiteSlider:SetValue(S.kiteRange) end
        if ui.lowHpSlider then ui.lowHpSlider:SetValue(S.lowHpPct) end
        if ui.autoDailyToggle then ui.autoDailyToggle:SetValue(S.autoDaily) end
        if ui.autoVaultToggle then ui.autoVaultToggle:SetValue(S.autoVault) end
        if ui.autoCampfireToggle then ui.autoCampfireToggle:SetValue(S.autoCampfire) end
        if ui.autoStayToggle then ui.autoStayToggle:SetValue(S.autoStay) end
        if ui.autoBountyToggle then ui.autoBountyToggle:SetValue(S.autoBounty) end
        if ui.autoDiffToggle then ui.autoDiffToggle:SetValue(S.autoDiff) end
        if ui.autoForgeToggle then ui.autoForgeToggle:SetValue(S.autoForge) end
        if ui.autoMerchantToggle then ui.autoMerchantToggle:SetValue(S.autoMerchant) end
        if ui.keepGoldSlider then ui.keepGoldSlider:SetValue(S.keepGold) end
        if ui.autoBoostToggle then ui.autoBoostToggle:SetValue(S.autoBoost) end
        if ui.buyBoostToggle then ui.buyBoostToggle:SetValue(S.buyBoost) end
        if ui.boostKeysDropdown then
            local sel = {}
            for _, label in ipairs(RX.BOOST_LABELS) do
                if S.boostKeys[label:lower()] then sel[label] = true end
            end
            ui.boostKeysDropdown:SetValue(sel)
        end
        if ui.autoBagRowToggle then ui.autoBagRowToggle:SetValue(S.autoBagRow) end
        if ui.autoMidwinterToggle then ui.autoMidwinterToggle:SetValue(S.autoMidwinter) end
        if ui.mwCatchupToggle then ui.mwCatchupToggle:SetValue(S.mwCatchup) end
        if ui.mwPieceDropdown then ui.mwPieceDropdown:SetValue(S.mwPiece) end
        if ui.autoEquipToggle then
            ui.autoEquipToggle:SetValue(S.autoEquip) end
        if ui.smartLootToggle then ui.smartLootToggle:SetValue(S.smartLoot) end
        if ui.autoTomesToggle then ui.autoTomesToggle:SetValue(S.autoTomes) end
        if ui.keepOtherTomesToggle then ui.keepOtherTomesToggle:SetValue(S.keepOtherTomes) end
        if ui.autoAbilitiesToggle then ui.autoAbilitiesToggle:SetValue(S.autoAbilities) end
        if ui.antiAfkToggle then ui.antiAfkToggle:SetValue(S.antiAfk) end
        if ui.autoStatsToggle then
            ui.autoStatsToggle:SetValue(S.autoStats) end
        if ui.dungeonDropdown then
            ui.dungeonDropdown:SetValue(dungeonLabelFor(S.dungeon)) end
        if ui.difficultyDropdown then
            ui.difficultyDropdown:SetValue(S.difficulty) end
        if ui.statDropdown then ui.statDropdown:SetValue(S.statName) end
    end)
    S._applying = false
end

RX.refreshLabels = function()
    if ui.fTiles then
        pcall(function()
            ui.fTiles:Set("hp", tostring(S.hp) .. "/" .. tostring(S.maxHp))
            ui.fTiles:Set("gold", RX.fmt(S.gold))
            ui.fTiles:Set("level", tostring(S.level))
        end)
    end
    if ui.fPhase then
        local tone = "Neutral"
        local ph = S.phase
        if ph == "attacking" or ph == "chasing" then tone = "Success" end
        if ph == "advance" or ph == "exit" or ph == "dodge" then
            tone = "Warning" end
        if ph == "loot" then tone = "Success" end
        if ph == "lobby" or ph == "not in run" then tone = "Muted" end
        ui.fPhase:SetValue(ph, tone)
    end
    if ui.fRoom then
        ui.fRoom:SetValue(tostring(S.room) .. "  " .. tostring(S.roomIndex)
            .. "/" .. tostring(S.roomCount))
    end
    if ui.fWave then
        ui.fWave:SetValue(tostring(S.wave) .. "/" .. tostring(S.waveCount))
    end
    if ui.fEnemies then ui.fEnemies:SetValue(tostring(S.enemies)) end
    if ui.fTarget then ui.fTarget:SetValue(tostring(S.target)) end
    if ui.fRunNote then
        local note = tostring(S.runNote)
        if S.hardcore and S.hcNote ~= "—" then note = note .. " · HC " .. tostring(S.hcNote) end
        if S.autoDiff and S.diffNote ~= "—" then note = note .. " · " .. tostring(S.diffNote) end
        ui.fRunNote:SetValue(note)
    end
    if ui.fMessage then
        ui.fMessage:SetValue(S.message ~= "" and S.message or "—")
    end
    if ui.rDaily then ui.rDaily:SetValue(tostring(S.dailyNote)) end
    if ui.rBoon then
        local bn = S.boonNote
        if S.boon then bn = "pick..." end
        ui.rBoon:SetValue(tostring(bn)) end
    if ui.rLoot then ui.rLoot:SetValue(tostring(S.lootNote)) end
    if ui.rBounty then ui.rBounty:SetValue(tostring(S.bountyNote)) end
    if ui.rVault then ui.rVault:SetValue(tostring(S.vaultNote)) end
    if ui.rCamp then ui.rCamp:SetValue(tostring(S.campNote)) end
    if ui.rStay then
        local at = tonumber(P:GetAttribute("StayRewardAt")) or 0
        local sn = S.stayNote
        if sn == "—" and at > 0 then
            local left = at - RX.serverNow()
            if left > 0 then sn = "in " .. math.floor(left / 3600) .. "h " .. math.floor(left % 3600 / 60) .. "m" end
        end
        ui.rStay:SetValue(tostring(sn))
    end
    if ui.rBoost then
        ui.rBoost:SetValue((S.autoBoost or S.buyBoost) and tostring(S.boostNote) or "off")
    end
    if ui.rBagRow then ui.rBagRow:SetValue(S.autoBagRow and tostring(S.bagNote) or "off") end
    if ui.rMidwinter then
        ui.rMidwinter:SetValue(S.autoMidwinter and tostring(S.mwNote) or "off")
    end
    if ui.rCodes then ui.rCodes:SetValue(tostring(S.codeNote)) end
    if ui.fRuns then ui.fRuns:SetValue(tostring(S.runsDone)) end
    if ui.fLastRuns then
        local txt = RX.runLogText()
        if S.arrowDodges > 0 or S.lowHpCount > 0 or S.lineDodges > 0 then
            txt = txt .. " · dodged " .. (S.arrowDodges + S.lineDodges) .. " · low hp " .. S.lowHpCount
        end
        ui.fLastRuns:SetValue(txt)
    end
    if ui.fRates then
        local el = os.clock() - (S.sessionAt or os.clock())
        if el > 60 then
            local g = math.max(0, (S.gold or 0) - (S.gold0 or S.gold or 0))
            ui.fRates:SetValue(RX.fmt(math.floor(g * 3600 / el)) .. " g · "
                .. RX.fmt(math.floor(S.xpGain * 3600 / el)) .. " xp")
        end
    end
    if ui.gPower then
        ui.gPower:SetValue(RX.fmt(tonumber(P:GetAttribute("Power")) or 0))
    end
    if ui.gBag then ui.gBag:SetValue(tostring(S.bagCount)) end
    if ui.gNote then ui.gNote:SetValue(tostring(S.gearNote)) end
    if ui.gSell then
        local sn = S.sellNote
        if S.autoSell or S.sellWhenFull then
            sn = sn .. " · " .. RX.sellLabel() .. (S.sellWhenFull and " full" or "")
        end
        ui.gSell:SetValue(tostring(sn)) end
    if ui.gForge then ui.gForge:SetValue(S.autoForge and tostring(S.forgeNote) or "off") end
    if ui.gMerch then ui.gMerch:SetValue(S.autoMerchant and tostring(S.merchNote) or "off") end
    if ui.gSmart then ui.gSmart:SetValue(S.smartLoot and tostring(S.smartNote) or "off") end
    if ui.gTomes then ui.gTomes:SetValue(S.autoTomes and tostring(S.tomeNote) or "off") end
    if ui.gSkills then ui.gSkills:SetValue(tostring(S.abilNote)) end
    if ui.pStat then
        ui.pStat:SetValue("points " .. tostring(P:GetAttribute("StatPoints")
            or 0))
    end
    if ui.pStatNote then ui.pStatNote:SetValue(tostring(S.statNote)) end
    if ui.pAfk then ui.pAfk:SetValue(S.antiAfk and tostring(S.afkNote) or "off") end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoLootPixelState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoLootPixelControl"
control.Parent = stateGui
getgenv().__FrutuosoLootPixelControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    pcall(RX.afkGuard) -- puts the game's AFK limits back
    pcall(RX.stopMove)
    pcall(function()
        for _, c in ipairs(S.conns or {}) do
            pcall(function() c:Disconnect() end)
        end
    end)
    pcall(function() UI:Destroy() end)
    if rawget(getgenv(), "__FrutuosoLootPixelControl") == control then
        getgenv().__FrutuosoLootPixelControl = nil
    end
    if rawget(getgenv(), "__frutuosoLootPixelDebug") then
        getgenv().__frutuosoLootPixelDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local info = RX.info()
    return {
        ok = true,
        alive = S.alive,
        autoRun = S.autoRun,
        autoCombat = S.autoCombat,
        autoSkills = S.autoSkills,
        autoFinisher = S.autoFinisher,
        autoAdvance = S.autoAdvance,
        autoDodge = S.autoDodge,
        autoLoot = S.autoLoot,
        autoBoon = S.autoBoon,
        autoTraps = S.autoTraps,
        hardcore = S.hardcore,
        kiteRange = S.kiteRange,
        boonNote = S.boonNote,
        lootNote = S.lootNote,
        dodgeCount = S.dodgeCount,
        lootCount = S.lootCount,
        boonCount = S.boonCount,
        autoSell = S.autoSell,
        sellWhenFull = S.sellWhenFull,
        sellRarities = S.sellRarities,
        sellLabel = RX.sellLabel(),
        sellNote = S.sellNote,
        sellCount = S.sellCount,
        dropCount = (function()
            local n = 0
            for _ in pairs(S.drops) do n = n + 1 end
            return n
        end)(),
        dungeon = S.dungeon,
        difficulty = S.difficulty,
        autoDaily = S.autoDaily,
        autoEquip = S.autoEquip,
        antiAfk = S.antiAfk,
        autoStats = S.autoStats,
        statName = S.statName,
        phase = S.phase,
        message = S.message,
        zone = info.zone,
        lobby = info.lobby,
        inRun = info.inRun,
        room = info.room,
        roomIndex = info.index,
        pathPos = info.pathPos,
        roomCount = info.roomCount,
        wave = info.wave,
        waveCount = info.waveCount,
        door = info.door,
        runName = info.runName,
        hardcore = info.hardcore,
        enemies = S.enemies,
        target = S.target,
        hp = S.hp,
        maxHp = S.maxHp,
        gold = S.gold,
        level = S.level,
        xp = S.xp,
        xpNext = S.xpNext,
        runNote = S.runNote,
        hcChoice = S.hcChoice,
        hcNote = S.hcNote,
        dailyNote = S.dailyNote,
        gearNote = S.gearNote,
        statNote = S.statNote,
        skillName = S.skillName,
        bagCount = S.bagCount,
        autoBoost = S.autoBoost,
        buyBoost = S.buyBoost,
        boostNote = S.boostNote,
        autoBagRow = S.autoBagRow,
        bagNote = S.bagNote,
        autoMidwinter = S.autoMidwinter,
        mwNote = S.mwNote,
        codeNote = S.codeNote,
        runLog = S.runLog,
        arrowDodges = S.arrowDodges,
        lowHpCount = S.lowHpCount,
        smartLoot = S.smartLoot,
        smartNote = S.smartNote,
        autoTomes = S.autoTomes,
        tomeNote = S.tomeNote,
        autoAbilities = S.autoAbilities,
        abilNote = S.abilNote,
        loopErr = S.loopErr,
    }
end

control.OnInvoke = function(cmd, arg)
    if cmd == "Status" then
        return RX.statusTable()
    elseif cmd == "Start" then
        S.autoRun = true
        S.autoCombat = true
        S.autoSkills = true
        S.autoAdvance = true
        S.runAt = 0
        RX.applyUI()
        RX.savePrefs()
        return { ok = true }
    elseif cmd == "Stop" then
        S.autoRun = false
        S.autoCombat = false
        S.autoSkills = false
        S.autoAdvance = false
        S.autoFinisher = false
        RX.applyUI()
        RX.savePrefs()
        return { ok = true }
    elseif cmd == "Configure" then
        if type(arg) == "table" then
            for k, v in pairs(arg) do
                if k == "autoRun" then S.autoRun = v == true
                elseif k == "autoCombat" then S.autoCombat = v == true
                elseif k == "autoSkills" then S.autoSkills = v == true
                elseif k == "autoFinisher" then S.autoFinisher = v == true
                elseif k == "autoAdvance" then S.autoAdvance = v == true
                elseif k == "autoDodge" then S.autoDodge = v == true
                elseif k == "autoLoot" then S.autoLoot = v == true
                elseif k == "autoBoon" then S.autoBoon = v == true
                elseif k == "autoTraps" then S.autoTraps = v == true
                elseif k == "hardcore" then S.hardcore = v == true
                elseif k == "autoSell" then S.autoSell = v == true
                elseif k == "sellWhenFull" then S.sellWhenFull = v == true
                elseif k == "sellRarity" then
                    local r = tostring(v or "")
                    for _, label in ipairs(RX.SELL_LABELS) do
                        if label:lower() == r:lower() then
                            S.sellRarities = { [label] = true }
                        end
                    end
                elseif k == "sellRarities" then
                    S.sellRarities = {}
                    if type(v) == "table" then
                        for name, on in pairs(v) do
                            if on then
                                local r = tostring(name or ""):lower()
                                for _, label in ipairs(RX.SELL_LABELS) do
                                    if label:lower() == r then
                                        S.sellRarities[label] = true
                                    end
                                end
                            end
                        end
                    end
                elseif k == "kiteRange" then
                    S.kiteRange = math.clamp(tonumber(v) or 0, 0, 10)
                elseif k == "dungeon" then S.dungeon = tostring(v)
                elseif k == "difficulty" then
                    local d = tostring(v)
                    if d == "easy" or d == "medium" or d == "hard" then
                        S.difficulty = d
                    end
                elseif k == "autoDaily" then S.autoDaily = v == true
                elseif k == "autoEquip" then S.autoEquip = v == true
                elseif k == "antiAfk" then S.antiAfk = v == true
                elseif k == "autoStats" then S.autoStats = v == true
                elseif k == "statName" then S.statName = tostring(v)
                end
            end
        end
        RX.applyUI()
        RX.savePrefs()
        return { ok = true }
    elseif cmd == "Fire" then
        local action = tostring(arg or "")
        if action == "run" then
            S.runAt = 0
            RX.runTick()
        elseif action == "daily" then
            RX.daily()
        elseif action == "equip" then
            return { ok = true, equipped = RX.equipBest() }
        elseif action == "stats" then
            RX.spendStats()
        elseif action == "refresh" then
            RX.refreshLabels()
        end
        return { ok = true }
    elseif cmd == "Unload" then
        return { ok = unload() }
    end
    return { ok = false, error = "unknown command" }
end

--// ===================== BOOT =====================
RX.loadPrefs()
RX.applyUI()
RX.antiAfkInit()
S.sessionAt = os.clock()
getgenv().__frutuosoLootPixelDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

S.booted = true
RX.savePrefs()
pcall(RX.refreshLabels)

--// ===================== LOOPS =====================
task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.combatTick)
        if not okC then S.loopErr = "combat: " .. tostring(errC) end
        task.wait(0.16)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.runTick)
        if not okC then S.loopErr = "run: " .. tostring(errC) end
        task.wait(0.4)
    end
end)

task.spawn(function()
    while S.alive do
        local now = os.clock()
        if S.autoDaily and now - S.dailyAt > 45 then
            S.dailyAt = now
            local okC, errC = pcall(RX.daily)
            if not okC then S.loopErr = "daily: " .. tostring(errC) end
        end
        if S.autoEquip and now - S.equipAt > 4 then
            S.equipAt = now
            local okC, errC = pcall(RX["equipBest"])
            if not okC then S.loopErr = "equip: " .. tostring(errC) end
        end
        if S.hardcore or P:GetAttribute("CashOutStage") == "cards" then
            local okH, errH = pcall(RX.hardcoreChoice)
            if not okH then S.loopErr = "hardcore: " .. tostring(errH) end
        end
        if S.autoBounty and now - S.bountyAt > 30 then
            S.bountyAt = now
            local okB, errB = pcall(RX.bountyTick)
            if not okB then S.loopErr = "bounty: " .. tostring(errB) end
        end
        if S.autoStats and now - S.statAt > 3 then
            S.statAt = now
            local okC, errC = pcall(RX.spendStats)
            if not okC then S.loopErr = "stats: " .. tostring(errC) end
        end
        if (S.smartLoot or S.autoTomes) and now - (S.smartCheck or 0) > 2 then
            S.smartCheck = now
            task.spawn(function()
                local okM, errM = pcall(RX.smartTick)
                if not okM then S.loopErr = "smart: " .. tostring(errM) end
            end)
        end
        if S.autoAbilities and now - S.abilAt > 30 then
            S.abilAt = now
            task.spawn(function()
                local okA, errA = pcall(RX.slotBestAbilities)
                if not okA then S.loopErr = "skills: " .. tostring(errA) end
            end)
        end
        if (S.autoSell or S.sellWhenFull) and not S.smartLoot then
            local okC, errC = pcall(RX.sellTick)
            if not okC then S.loopErr = "sell: " .. tostring(errC) end
        end
        task.wait(0.5)
    end
end)

task.spawn(function()
    task.wait(5)
    while S.alive do
        local now = os.clock()
        if (S.autoBoost or S.buyBoost or S.autoBagRow) and now - S.shopAt > 30 then
            S.shopAt = now
            local okS, errS = pcall(RX.shopTick)
            if not okS then S.loopErr = "shop: " .. tostring(errS) end
        end
        if now - S.afkAt > 20 then
            S.afkAt = now
            local okF, errF = pcall(RX.afkGuard)
            if not okF then S.loopErr = "afk: " .. tostring(errF) end
        end
        if S.autoMidwinter and now - S.mwAt > 120 then
            S.mwAt = now
            local okM, errM = pcall(RX.midwinterTick)
            if not okM then S.loopErr = "midwinter: " .. tostring(errM) end
        end
        task.wait(1)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.refreshLabels)
        if not okC then S.loopErr = "labels: " .. tostring(errC) end
        task.wait(0.4)
    end
end)

print("[Frutuoso HUB] Loot Pixel Dungeons loaded (" .. tostring(game.PlaceId)
    .. ")")
