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
    for _, url in ipairs(urls or {}) do
        local sep = url:find("?") and "&" or "?"
        local okGet, fetched = pcall(function()
            return game:HttpGet(url .. sep .. "t=" .. os.time())
        end)
        if okGet and type(fetched) == "string" and #fetched > minBytes
            and not fetched:find("^404") then
            return fetched
        end
    end
    return nil
end

local LIB_URLS = {
    WORKER_BASE .. "/dl/Library.lua",
    "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB"
        .. "/main/Library.lua",
}
local librarySource = fetchRemoteSource(LIB_URLS, 10000)
if not librarySource and typeof(readfile) == "function" then
    local okRead, localSource = pcall(function()
        return readfile("FrutuosoHUB/Library.lua")
    end)
    if okRead and type(localSource) == "string" and #localSource > 1000 then
        librarySource = localSource
    end
end
assert(librarySource, "[Frutuoso HUB] failed to load the Library")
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
    local source = fetchRemoteSource(UIKIT_URLS, 1000)
    if not source and typeof(readfile) == "function" then
        local okRead, localSource = pcall(function()
            return readfile("FrutuosoHUB/UIKit.luau")
        end)
        if okRead and type(localSource) == "string" and #localSource > 1000 then
            source = localSource
        end
    end
    assert(source, "FrutuosoUIKit: could not load UIKit.luau")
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
    dungeon = "desert",
    difficulty = "easy",
    -- Rewards
    autoDaily = true,
    -- Gear
    autoEquip = false,
    -- Player
    antiAfk = true,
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
    -- internals
    _applying = false,
    M = {},
    loopErr = nil,
    prefsFile = "FrutuosoLootPixel/prefs.json",
}

local PREF_KEYS = {
    "autoRun", "autoCombat", "autoSkills", "autoFinisher", "autoAdvance",
    "dungeon", "difficulty", "autoDaily", "autoEquip", "antiAfk", "autoStats",
    "statName",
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
    local okf, exists = pcall(function() return isfile(S.prefsFile) end)
    if not okf or not exists then return end
    local okr, raw = pcall(function() return readfile(S.prefsFile) end)
    if not okr or type(raw) ~= "string" or #raw < 2 then return end
    local okd, data = pcall(function()
        return game:GetService("HttpService"):JSONDecode(raw)
    end)
    if not okd or type(data) ~= "table" then return end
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

RX.moveToward = function(tx, tz, dt, useDash)
    local x, z = RX.pos()
    local dx, dz = tx - x, tz - z
    local dist = math.sqrt(dx * dx + dz * dz)
    if dist < 0.35 then
        RX.stopMove()
        return true
    end
    local ux, uz = dx / dist, dz / dist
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

RX.combatTick = function()
    local info = RX.info()
    S.zone = info.zone
    S.lobby = info.lobby
    S.room = info.room
    S.roomIndex = info.index
    S.roomCount = info.roomCount
    S.wave = info.wave
    S.waveCount = info.waveCount
    S.hp = tonumber(P:GetAttribute("HP")) or 0
    S.maxHp = tonumber(P:GetAttribute("MaxHP")) or 0
    S.gold = tonumber(P:GetAttribute("Gold")) or 0
    S.level = tonumber(P:GetAttribute("Level")) or 1
    S.xp = tonumber(P:GetAttribute("XP")) or 0
    S.xpNext = tonumber(P:GetAttribute("XPNext")) or 0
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
        return
    end
    if info.lobby then
        S.phase = "lobby"
        S.enemies = 0
        S.target = "—"
        RX.stopMove()
        return
    end
    local list = RX.enemies(info.runName)
    S.enemies = #list
    if #list == 0 then
        S.target = "—"
        if S.autoAdvance then
            local nxt = RX.nextRoom(info.index)
            local tx, tz = nil, nil
            if nxt then tx, tz = RX.roomTarget(nxt) end
            if tx then
                S.phase = "advance"
                S.nextRoom = nxt
                RX.moveToward(tx, tz, 0.16, true)
            else
                S.phase = "exit"
                local _, z0 = RX.pos()
                RX.moveToward(0, z0 - 8, 0.16, true)
            end
            return
        end
        S.phase = "room clear"
        RX.stopMove()
        return
    end
    local x, z = RX.pos()
    local best, bd = nil, math.huge
    for _, e in ipairs(list) do
        local dx, dz = e.x - x, e.z - z
        local d = math.sqrt(dx * dx + dz * dz)
        if d < bd then
            best = e
            bd = d
        end
    end
    if not best then return end
    S.target = best.kind
    local ux, uz = (best.x - x) / math.max(bd, 0.001),
        (best.z - z) / math.max(bd, 0.001)
    local range, cooldown = RX.attackInfo()
    if S.autoCombat then
        if bd > range - 0.6 then
            S.phase = "chasing"
            RX.moveToward(best.x, best.z, 0.16, true)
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

--// ===================== AUTO RUN =====================
RX.runTick = function()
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
    local leader = party.leader == P.UserId
    if not leader then
        S.runAt = now
        local ok, res = pcall(function()
            return hub:InvokeServer("partyCreate", {
                minLevel = 1,
                dungeon = tostring(S.dungeon),
                difficulty = tostring(S.difficulty),
                public = false,
            })
        end)
        S.runNote = "party " .. tostring(ok and res)
        return
    end
    if party.dungeon ~= S.dungeon or party.difficulty ~= S.difficulty then
        S.runAt = now
        pcall(function()
            return hub:InvokeServer("partySet", {
                dungeon = tostring(S.dungeon),
                difficulty = tostring(S.difficulty),
                public = false,
            })
        end)
        S.runNote = "party set"
        return
    end
    if not party.startsAt then
        S.runAt = now
        pcall(function() return hub:InvokeServer("partyStart") end)
        S.runNote = "party start"
    end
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
    S.gearNote = n > 0 and ("equipped " .. tostring(n)) or "best gear"
    return n
end

RX.spendStats = function()
    local pts = tonumber(P:GetAttribute("StatPoints")) or 0
    if pts <= 0 then
        S.statNote = "no points"
        return
    end
    local shared = RX.module("Shared")
    local list = shared and shared.STATS or nil
    local idx = 1
    if type(list) == "table" then
        for i, name in ipairs(list) do
            if tostring(name) == tostring(S.statName) then idx = i end
        end
    end
    RX.fire("SpendStat", idx, pts)
    S.statNote = tostring(S.statName) .. " +" .. tostring(pts)
end

--// ===================== ANTI AFK =====================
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
Window:SetVersion("v1.0")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Loot Pixel Dungeons!",
    Creator = "Tiny Tavern",
    Links = {
        { Title = "Community", Url = "discord.gg/SPzDNe39p8",
            Icon = "message-circle" },
        { Title = "Website", Url = "https://frutuoso-hub.pages.dev/",
            Icon = "globe" },
    },
})

Window:AddDiscordTab({
    Title = "Frutuoso",
    Invite = "discord.gg/SPzDNe39p8",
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
UI.ButtonRow(RewardsBox, {
    { Text = "Claim Daily", Func = function()
        S.dailyAt = 0
        RX.daily()
        RX.notify("daily checked")
    end },
})
local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rDaily = UI.Row(RewardsStatus, { Label = "Daily", Value = "—",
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
UI.ButtonRow(GearBox, {
    { Text = "Equip Best", Func = function()
        local n = RX.equipBest()
        RX.notify("equipped " .. tostring(n))
    end },
})
local GearStatus = UI:StatusBox(GearTab, "Right", "Status", "activity")
ui.gPower = UI.Row(GearStatus, { Label = "Power", Value = "0" })
ui.gBag = UI.Row(GearStatus, { Label = "Bag", Value = "0" })
ui.gNote = UI.Row(GearStatus, { Label = "Gear", Value = "—",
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
ui.pStatNote = UI.Row(PlayerStatus, { Label = "Note", Value = "—",
    Last = true })

--// --------------------- CONFIG TAB ---------------------
local ConfigTab = Window:AddTab("Config", "settings")
local ConfigBox = UI:ControlBox(ConfigTab, "Left", "Config", "settings")
UI.ButtonRow(ConfigBox, {
    { Text = "Save", Func = function() RX.savePrefs()
        RX.notify("prefs saved") end },
    { Text = "Reload UI", Func = function()
        task.spawn(function()
            local src = nil
            local ok = pcall(function()
                src = readfile("FrutuosoHUB/games/loot_pixel_dungeons.lua")
            end)
            if ok and type(src) == "string" and #src > 1000 then
                local fn = loadstring(src, "=FrutuosoLootPixel")
                if fn then pcall(fn) end
            end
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
            pcall(setclipboard, "https://discord.gg/SPzDNe39p8")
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
        if ui.autoDailyToggle then ui.autoDailyToggle:SetValue(S.autoDaily) end
        if ui.autoEquipToggle then
            ui.autoEquipToggle:SetValue(S.autoEquip) end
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
        if ph == "advance" or ph == "exit" then tone = "Warning" end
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
    if ui.fRunNote then ui.fRunNote:SetValue(tostring(S.runNote)) end
    if ui.fMessage then
        ui.fMessage:SetValue(S.message ~= "" and S.message or "—")
    end
    if ui.rDaily then ui.rDaily:SetValue(tostring(S.dailyNote)) end
    if ui.gPower then
        ui.gPower:SetValue(RX.fmt(tonumber(P:GetAttribute("Power")) or 0))
    end
    if ui.gBag then ui.gBag:SetValue(tostring(S.bagCount)) end
    if ui.gNote then ui.gNote:SetValue(tostring(S.gearNote)) end
    if ui.pStat then
        ui.pStat:SetValue("points " .. tostring(P:GetAttribute("StatPoints")
            or 0))
    end
    if ui.pStatNote then ui.pStatNote:SetValue(tostring(S.statNote)) end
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
    pcall(RX.stopMove)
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
        dailyNote = S.dailyNote,
        gearNote = S.gearNote,
        statNote = S.statNote,
        skillName = S.skillName,
        bagCount = S.bagCount,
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
            local okC, errC = pcall(RX.equipBest)
            if not okC then S.loopErr = "equip: " .. tostring(errC) end
        end
        if S.autoStats and now - S.statAt > 3 then
            S.statAt = now
            local okC, errC = pcall(RX.spendStats)
            if not okC then S.loopErr = "stats: " .. tostring(errC) end
        end
        task.wait(0.5)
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
