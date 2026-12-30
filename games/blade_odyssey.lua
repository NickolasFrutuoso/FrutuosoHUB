-- [[ Frutuoso HUB - BLADE ODYSSEY ]]
-- Official BLADE ODYSSEY script (PlaceId 136167497667219) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm (mobs/bosses) · Bounties · Progress (Traits/Races/Quests) ·
--       Relics (Void Dealer) · Teleport · Player · Config
-- Headless control: ScreenGui FrutuosoBladeState > BindableFunction FrutuosoBladeControl
--   Status · Catalog · Select · Start · Pause · Configure · Refresh · Unload

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local P = Players.LocalPlayer

-- Safe global environment: executors provide getgenv(); fall back to a table if missing.
local GLOBAL_ENV
do
    local ok, env = pcall(function() return getgenv() end)
    if ok and type(env) == "table" then GLOBAL_ENV = env else GLOBAL_ENV = {} end
end

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoBladeState")
        if state then
            local c = state:FindFirstChild("FrutuosoBladeControl")
            if c then pcall(function() c:Invoke("Unload") end) end
            if state.Parent then pcall(function() state:Destroy() end) end
        end
    end
    local getter = rawget(GLOBAL_ENV, "FrutuosoGetLibrary")
    if type(getter) == "function" then
        pcall(function()
            local lib = getter()
            if lib and lib.Unload then lib:Unload() end
        end)
    end
end
unloadPrevious()

-- Delay silencioso de 3 s antes de abrir (sem tela de loading / sem UI)
task.wait(3)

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
local Scheme = Library.Scheme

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
local Fmt = UI.Fmt

--// ===================== GAME SERVICES / MODULES =====================
local remotesFolder = RS:WaitForChild("Events", 20)
assert(remotesFolder, "[Frutuoso HUB] Blade Odyssey: game structure changed (Events/Remotes not found)")
remotesFolder = remotesFolder:WaitForChild("Remotes", 20)
assert(remotesFolder, "[Frutuoso HUB] Blade Odyssey: game structure changed (Events/Remotes not found)")
-- Proxy: Remotes.X / Remotes:FindFirstChild(...) keep the same syntax and a missing remote is nil.
local Remotes = setmetatable({
    FindFirstChild = function(_, n) return remotesFolder:FindFirstChild(n) end,
    WaitForChild = function(_, n, t) return remotesFolder:WaitForChild(n, t) end,
}, { __index = function(_, k) return remotesFolder:FindFirstChild(k) end })
local Modules = RS:WaitForChild("Modules", 20)
assert(Modules, "[Frutuoso HUB] Blade Odyssey: game structure changed (Modules not found)")
local Hold
do
    local ok, H = pcall(function() return require(Modules:WaitForChild("HoldAttack")) end)
    if ok and type(H) == "table" and type(H.setAuto) == "function" then
        Hold = H
    else
        Hold = { setAuto = function() end, isAuto = function() return false end }
    end
end
local function inv(remote, ...)
    if not remote then return false, "missing remote" end
    local args, n = { ... }, select("#", ...)
    local packed = table.pack(pcall(function() return remote:InvokeServer(table.unpack(args, 1, n)) end))
    if packed[1] then return true, packed[2], packed[3], packed[4] end
    return false, packed[2]
end
local function fire(remote, ...)
    if not remote then return false end
    local args, n = { ... }, select("#", ...)
    return pcall(function() remote:FireServer(table.unpack(args, 1, n)) end)
end

-- Void relic definitions (all 13 relics, rarities, prices, upgrade costs, open points)
local RC
do
    local ok, mod = pcall(function() return require(Modules:WaitForChild("VoidRelicConfig")) end)
    if ok and type(mod) == "table" and type(mod.RELICS) == "table" and type(mod.byId) == "table" then
        RC = mod
    end
end
local RELIC_IDS = {}
if RC then
    for _, def in ipairs(RC.RELICS) do RELIC_IDS[#RELIC_IDS + 1] = tostring(def.Id) end
    table.sort(RELIC_IDS)
end

-- Boss Rush / Dungeon Tower definitions (difficulties, upgrade kinds, shop)
local RX = {}
do
    local rushC, dungC
    local ok, mod = pcall(function() return require(Modules:WaitForChild("BossRushConfig")) end)
    if ok and type(mod) == "table" and type(mod.DIFFICULTIES) == "table" then rushC = mod end
    local ok2, mod2 = pcall(function() return require(Modules:WaitForChild("DungeonConfig")) end)
    if ok2 and type(mod2) == "table" then dungC = mod2 end
    RX.rushC = rushC
    RX.dungC = dungC
    local diffs = {}
    if rushC then
        for _, d in ipairs(rushC.DIFFICULTIES) do diffs[#diffs + 1] = tostring(d.Id) end
    end
    if #diffs == 0 then diffs = { "Easy", "Medium", "Hard", "Extreme" } end
    RX.diffs = diffs
    local upg = {}
    if rushC and type(rushC.UPGRADES) == "table" then
        for _, u in ipairs(rushC.UPGRADES) do
            upg[#upg + 1] = { id = tostring(u.Id), name = tostring(u.Name or u.Id) }
        end
    end
    if #upg == 0 then
        for _, id in ipairs({ "Damage", "Health", "Gold", "Experience" }) do
            upg[#upg + 1] = { id = id, name = id }
        end
    end
    RX.upg = upg
    RX.upgMax = 5
    if rushC and type(rushC.UPGRADE_COSTS) == "table" then RX.upgMax = #rushC.UPGRADE_COSTS end
end

local VU = game:GetService("VirtualUser")

-- Max height (studs) the root may rise above the ground floor (limits giant mobs)
local MAX_RISE = 8

-- Shared ground raycast (a single RaycastParams for the whole script)
local GROUND_RAY = RaycastParams.new()
GROUND_RAY.FilterType = Enum.RaycastFilterType.Exclude

-- Ground Y at (x, z), casting down from fromY + 3; ignores the character and the mob folders
local function groundYAt(x, z, fromY, character)
    local exclude = {}
    if character then exclude[#exclude + 1] = character end
    local mobs = workspace:FindFirstChild("Mobs")
    if mobs then exclude[#exclude + 1] = mobs end
    local clientMobs = workspace:FindFirstChild("ClientMobs")
    if clientMobs then exclude[#exclude + 1] = clientMobs end
    GROUND_RAY.FilterDescendantsInstances = exclude
    local hit = workspace:Raycast(Vector3.new(x, fromY + 3, z), Vector3.new(0, -500, 0), GROUND_RAY)
    return hit and hit.Position.Y or nil
end

--// ===================== STATE =====================
local S = {
    alive = true,
    -- farm
    running = false,
    hop = { list = {}, idx = 0, next = 0, island = "", builtAt = 0 },
    lastHP = nil,
    stuckAt = 0,
    waitingSince = nil,
    badTargets = {},          -- [model] = os.clock() + 15 (stuck targets ignored by findAliveTarget)
    stuckLogged = false,
    folderOrder = { "Mobs", "ClientMobs", "WorldBoss" }, -- folder priority (decided by the diagnostics logs)
    repositionEps = 0,        -- M1 test (b): skip repositioning the root when already within eps of the destination
    reholdOnSwitch = false,   -- M1 test (c): Hold.setAuto(false) + true when switching targets
    diagLog = {},             -- last diagnostics lines (read through the control Status)
    selectedTarget = nil,
    selected = {},            -- multi-target selection (mobs + bosses)
    _syncM1 = false,
    farmType = "Behind",
    distance = 6,
    height = 0,
    orbitSpeed = 90,
    autoM1 = true,
    autoTravel = true,
    status = "Idle",
    reason = "",
    kills = 0,
    motion = nil,
    targetModel = nil,
    targetHum = nil,
    targetRoot = nil,
    travel = nil,
    tried = {},
    islandOf = {},
    farGoal = false,      -- multi-target farm: target being reached on another island
    badHint = {},         -- [name] = true: the island hint was wrong (target alive elsewhere)
    mobTurn = 0,          -- several normal mobs selected: whose turn it is
    mobTurnKills = 0,     -- kills since the last mob rotation
    orbitAngle = 0,
    holdOn = false,
    lastTravel = 0,
    nextTool = 0,
    nextHold = 0,
    nextUI = 0,
    castSince = nil, invisSince = nil, visForce = false, respawnFixAt = 0,
    camWatch = { scriptSince = 0, subjectSince = 0, fixed = 0 },
    castAnchored = nil, lastSafePos = nil, waterGuardAt = 0, waterSaves = 0, safeCheckAt = 0,
    -- bounties
    bounty = { auto = false, next = 0, data = nil, done = 0, set = {}, activeKey = nil,
        autoSet = false, prevSel = nil, prevTarget = nil, prevRunning = false, silent = false, lastMsg = "",
        skipKey = nil, skipUntil = 0 },
    -- quests / passes (old Auto Claim flags + new Auto Complete engine)
    quests = {
        auto = false, next = 0, last = "", goldenClaimed = 0,
        complete = false, restart = true, silent = false, cNext = 0, dataNext = 0, uiNext = 0,
        tasks = {}, task = nil, phase = "idle", message = "", mode = "idle",
        collectKey = nil, farmTarget = nil, done = 0, claimed = 0, restarted = 0,
        rawBp = nil, rawGolden = nil, snapshot = nil, forceFetch = false,
        bpDefs = nil, seasonId = nil, bpPremium = false, restartCost = 5000,
        resetText = "", combatReady = false, weaponSnap = nil, restartTry = {},
        stopPending = false, startPending = false, castWait = false,
        selected = nil, labelByKey = nil, keyByLabel = nil, dropdownLabels = {},
        dropdownSilent = false, dropdownSig = "", dropdownValueSig = "",
        fetching = false, fetchReady = false, farmTargets = false, bountyByQuest = false,
        raceHome = false, rollNext = 0, rolls = 0,
    },
    -- collectibles (map items, E prompt)
    collect = {
        auto = false, set = {}, silent = false, next = 0, uiNext = 0, currentKey = nil, activeKey = nil,
        phase = "idle", message = "", collected = 0, nodes = 0, fired = 0, cursor = 0,
        fireAt = 0, pending = nil, promptAt = {}, invPrev = nil, keyCount = 0, lastTp = -100,
        snapshot = nil, stopPending = false, startPending = false,
    },
    -- traits
    trait = { auto = false, next = 0, target = "", keep = {}, data = nil, rolled = 0, message = "",
        eqSig = "", silent = false, lastTp = 0,
        routine = false, batch = 5, rerolling = false, routineMsg = "", routineNext = 0,
        relicPaused = false, bountyWas = false },
    -- races
    race = { auto = false, next = 0, target = "", targets = {}, message = "", list = {} },
    -- fishing
    fish = { nextScan = 0, auto = false, sell = true, limit = 100, next = 0, fired = 0, bag = 0, sold = 0, soldBag = 0,
        phase = "idle", message = "", lastTp = 0, lastSell = 0, sellStarted = 0, silent = false },
    -- relics
    relic = { auto = false, next = 0, data = nil, message = "", lastTp = 0, atDealer = false },
    -- relic farm cycle: buy -> upgrade -> equip -> farm -> open -> next (loop)
    relicFarm = {
        auto = false, next = 0, upgrade = true, upgradeTier = 3, useBounties = true, target = "", targets = {},
        selected = {}, cursor = 0, activeId = nil, activeItem = nil,
        mode = "", phase = "idle", message = "",
        opened = 0, bought = 0, progress = 0, required = 0, traces = 0,
        equippedByUs = nil, displaced = nil, snapshot = nil, silent = false,
        tierById = {},
        -- batch cycle: buy every selected relic -> upgrade all -> farm/open each -> buy again
        plan = "", cycleDone = {}, cycles = 0, waitId = "", waitSince = 0,
    },
    -- arena runs (Boss Rush / Dungeon Tower): the farm drives the fight inside the arena
    arena = { on = false, kind = "", snapshot = nil, lastRow = 0 },
    rush = {
        auto = false, silent = false, craftKey = true, difficulty = "Easy", next = 0,
        phase = "idle", message = "", lastResult = "",
        active = false, wasActive = false, wave = 0, keys = 0, coins = 0, clears = 0, best = 0, level = 0,
        finished = 0, info = nil, upgrades = nil, recipe = nil, lastTp = 0, lastNear = 0, pivotAt = 0,
        startedAt = 0, clearsPrev = 0,
        upAuto = false, upSel = {}, upMsg = "", upBought = 0, upNext = 0,
        mAuto = false, mSel = {}, mMsg = "", mBought = 0, mNext = 0, mInfo = nil,
    },
    dungeon = {
        auto = false, silent = false, craftKey = true, next = 0,
        phase = "idle", message = "", lastResult = "",
        active = false, wasActive = false, wave = 0, keys = 0, best = 0, runs = 0, nearby = false,
        info = nil, recipe = nil, lastTp = 0, lastNear = 0, startedAt = 0, runsPrev = 0, finished = 0,
        mAuto = false, mSel = {}, mMsg = "", mBought = 0, mNext = 0, mInfo = nil,
    },
    -- world boss (Abyss Dragon): auto-fight while it is on the map
    worldboss = { auto = false, silent = false, next = 0, active = false, present = false, name = "", message = "", snapshot = nil },
    voidp = { auto = false, silent = false, next = 0, active = false, present = false, traveling = false, island = "", openedAt = 0,
        lastTp = 0, key = "", message = "", snapshot = nil },
    -- Netherwing chest: opens while chest keys are available
    chest = { auto = false, silent = false, next = 0, opened = 0, keys = 0, season = "", message = "" },
    -- session loot tracker (resets when the script starts or with Reset)
    loot = { t0 = os.clock(), acts = {}, order = {}, spent = {}, gold = 0, goldSpent = 0,
        runs = { Rush = 0, Dungeon = 0, ["World Boss"] = 0, ["Void Portal"] = 0 },
        prev = {}, tag = nil, tagUntil = 0, dirty = true, uiNext = 0, ready = false, goldPrev = nil },
    -- merchant
    merchant = { name = "", info = nil, message = "" },
    -- esp
    esp = { mobs = false, bosses = false, drawings = {} },
    -- tracker (gold/h: conta apenas o ouro GANHO, ignorando gastos)
    tracker = { goldPrev = nil, t0 = os.clock(), earned = 0, goldPerHour = 0 },
    -- weapons & skills
    weapon = { list = {}, current = "", skills = {}, selected = {}, auto = false, next = 0, idx = 0, delay = 0.6, castCount = 0, message = "", nearAt = 0, pick = {}, sysSet = false },
    -- misc
    antiAfk = true,
    autoEquip = true,
    esps = true,
    connections = {},
}

local ROWS = {}
local FARM_MOB_LABELS, FARM_MOB_NAMES = {}, {}     -- dropdown "Mobs": nome->rotulo / rotulo->nome
local FARM_BOSS_LABELS, FARM_BOSS_NAMES = {}, {}  -- dropdown "Bosses"
local MOB_NAMES, BOSS_NAMES = {}, {}
local ui = {}
local selectTarget, toggleTarget, updateLabels, releaseMotion, setRunning, refreshRows, rebuildCatalog, setBountyAuto
local traitRerollOnce, traitAtAltar, goToNpcFn, fishSellNowFn
local setRushAuto, setDungeonAuto
local getNetWorth -- forward

--// ===================== BODY / MOVEMENT =====================
local function body()
    local c = P.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    local root = c and c:FindFirstChild("HumanoidRootPart")
    if h and root and h.Health > 0 then return c, h, root end
    return nil
end

releaseMotion = function()
    if not S.motion then return end
    local root = S.motion.root
    local character = root and root.Parent
    if S.castAnchored and S.castAnchored == root then
        pcall(function() root.Anchored = false end)
        S.castAnchored = nil
    end
    if character and root.Parent then
        -- Move the character onto solid ground before restoring collision. Never leave it
        -- high over water/void (falling into the sea killed the character after kills/casts).
        local minBottom = math.huge
        for _, part in ipairs(character:GetChildren()) do
            if part:IsA("BasePart") then
                local bottom = part.Position.Y - part.Size.Y / 2
                if bottom < minBottom then minBottom = bottom end
            end
        end
        if minBottom < math.huge then
            local feetOffset = root.Position.Y - minBottom
            local function landingAt(x, z, fromY)
                local gy = groundYAt(x, z, fromY + 8, character)
                if not gy then return nil end
                local standY = gy + feetOffset + 0.4
                if math.abs(standY - root.Position.Y) > 45 then return nil end
                return Vector3.new(x, standY, z)
            end
            local safePos = landingAt(root.Position.X, root.Position.Z, root.Position.Y)
            if not safePos and S.lastSafePos then
                local sp = S.lastSafePos
                local flat = Vector3.new(sp.X - root.Position.X, 0, sp.Z - root.Position.Z)
                if flat.Magnitude < 120 then
                    safePos = landingAt(sp.X, sp.Z, sp.Y)
                end
            end
            if not safePos then
                -- Small ring search for a solid spot nearby (island edge / floating island).
                for _, r in ipairs({ 10, 20, 30, 40 }) do
                    for _, dir in ipairs({ Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }) do
                        safePos = landingAt(root.Position.X + dir.X * r, root.Position.Z + dir.Z * r, root.Position.Y)
                        if safePos then break end
                    end
                    if safePos then break end
                end
            end
            if safePos then
                root.CFrame = CFrame.new(safePos) * root.CFrame.Rotation
                root.AssemblyLinearVelocity = Vector3.zero
                root.AssemblyAngularVelocity = Vector3.zero
            end
        end
    end
    if S.motion.humanoid and S.motion.humanoid.Parent then
        S.motion.humanoid.AutoRotate = S.motion.autoRotate
        if S.motion.stateMachine ~= nil then
            S.motion.humanoid.EvaluateStateMachine = S.motion.stateMachine
        end
        if S.motion.humanoid:GetState() == Enum.HumanoidStateType.Physics then
            S.motion.humanoid:ChangeState(Enum.HumanoidStateType.Running)
        end
    end
    if S.motion.collisions then
        for part in pairs(S.motion.collisions) do
            if part.Parent then part.CanCollide = true end
        end
    end
    S.motion = nil
end

local function ensureMotion(root)
    if S.motion and S.motion.root == root then return S.motion end
    releaseMotion()
    local character = root.Parent
    local h = character and character:FindFirstChildOfClass("Humanoid")
    local collisions = {}
    if character then
        for _, part in ipairs(character:GetChildren()) do
            if part:IsA("BasePart") and part.CanCollide then
                collisions[part] = true
                part.CanCollide = false
            end
        end
    end
    S.motion = {
        root = root,
        humanoid = h,
        autoRotate = (h and h.AutoRotate) ~= false,
        stateMachine = h and h.EvaluateStateMachine,
        collisions = collisions,
        lastPlaced = 0,
    }
    if h then h.AutoRotate = false end
    return S.motion
end

local function placeCharacter(root, destination, look)
    if not root.Parent then return end
    if S.motion and S.motion.root == root then S.motion.lastPlaced = os.clock() end
    if look then
        root.CFrame = CFrame.lookAt(destination, look)
    else
        root.CFrame = CFrame.new(destination)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    local character = root.Parent
    if S.motion and S.motion.root == root then
        -- The game re-enables CanCollide on the limbs when the form changes; re-assert every frame.
        for _, part in ipairs(character:GetChildren()) do
            if part:IsA("BasePart") and part.CanCollide then
                S.motion.collisions[part] = true
                part.CanCollide = false
            end
        end
    end
    local hum = character:FindFirstChildOfClass("Humanoid")
    if hum and S.motion and hum:GetState() == Enum.HumanoidStateType.Running then
        hum:ChangeState(Enum.HumanoidStateType.Physics)
    end
end

-- Simple teleport next to a point (NPC/station): root right at the spot, no physics.
local function simpleTeleport(pos, lookAt)
    local _, h, root = body()
    if not root then return false end
    releaseMotion()
    if lookAt then
        root.CFrame = CFrame.lookAt(pos, lookAt)
    else
        root.CFrame = CFrame.new(pos)
    end
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    if h then
        h.AutoRotate = true
        if h:GetState() == Enum.HumanoidStateType.Physics then
            h:ChangeState(Enum.HumanoidStateType.Running)
        end
    end
    return true
end

-- Teleporta para junto de um ponto fixo (centro da arena / Dungeon Tower).
-- Usado por RX.rushTick e RX.dungeonTick antes de iniciar a corrida.
local function teleportNearPos(pos)
    if typeof(pos) ~= "Vector3" then return false end
    local _, h, root = body()
    if not root then return false end
    releaseMotion()
    local dest = Vector3.new(pos.X, pos.Y + 5, pos.Z)
    root.CFrame = CFrame.lookAt(dest, Vector3.new(dest.X, dest.Y, dest.Z - 10))
    root.AssemblyLinearVelocity = Vector3.zero
    root.AssemblyAngularVelocity = Vector3.zero
    if h then
        h.AutoRotate = true
        if h:GetState() == Enum.HumanoidStateType.Physics then
            h:ChangeState(Enum.HumanoidStateType.Running)
        end
    end
    return true
end

local function ensureTool(h)
    local ch = P.Character
    if not ch then return false end
    if ch:FindFirstChildOfClass("Tool") then return true end
    for _, statName in ipairs({ "CurrentWeapon", "CurrentFruit", "CurrentPower" }) do
        local ok, value = pcall(function() return P.Stats[statName].Value end)
        if ok and type(value) == "string" and value ~= "" then
            local tool = P.Backpack:FindFirstChild(value)
            if tool and tool:IsA("Tool") then
                pcall(function() h:EquipTool(tool) end)
                return false
            end
        end
    end
    for _, tool in ipairs(P.Backpack:GetChildren()) do
        if tool:IsA("Tool") then
            pcall(function() h:EquipTool(tool) end)
            return false
        end
    end
    return false
end

--// ===================== CATALOG (NAME + LEVEL + ISLAND) =====================
local BASE_BOSSES = {
    { "Bandit Chief", 120 },
    { "Pirate Captain", 200 },
    { "Magma Demon", 450 },
    { "Giant Statue", 850 },
    { "Ice General", 1000 },
    { "Bero", 1600 },
    { "Ghoul", 1800 },
    { "Colossal Titan", 1900 },
    { "Starscourge Demigod", 2000 },
    { "Thunder God", 2000 },
    { "Berserker Armor", 2200 },
    { "Rize", 2250 },
}

local HINTS = {
    ["Bandit"] = "Mushroom Village",
    ["Pirate"] = "Floating Village",
    ["Caveman"] = "Skull Island",
    ["Desert Statue"] = "Red Valley",
    ["Ice Knight"] = "Snow Peaks",
    ["Fallen Angel"] = "Sky Island",
    ["Titan"] = "Shiganshina District",
    ["Redmane"] = "Ancient Tree",
    ["Skull Knight"] = "Shadow Realm",
    ["Abyssal Beast"] = "Shadow Realm",
    ["Ghoul"] = "Neon Oasis",
    ["Bandit Chief"] = "Mushroom Village",
    ["Pirate Captain"] = "Floating Village",
    ["Bero"] = "Snow Peaks",
    ["Magma Demon"] = "Skull Island", -- spawns on Skull Island (was "Rush Altar": farm got stuck)
    ["Giant Statue"] = "Red Valley",
    ["Ice General"] = "Snow Peaks",
    ["Colossal Titan"] = "Shiganshina District",
    ["Thunder God"] = "Sky Island",
    ["Berserker Armor"] = "Shadow Realm",
    ["Rize"] = "Neon Oasis",
    ["Starscourge Demigod"] = "Ancient Tree",
    ["Gunko"] = "Elbaf",
    ["Leopard Lucci"] = "Elbaf",
}

local MOBS, BOSSES = {}, {}
local BOUNTIES = {}
local BOUNTY_BY_KEY = {}

local function readLevel(model)
    local stats = model:FindFirstChild("Stats")
    local lv = stats and stats:FindFirstChild("Level")
    return lv and tonumber(lv.Value) or nil
end

local function buildCatalog()
    local mobs, bosses, seen = {}, {}, {}
    local function add(list, name, level, hint)
        name = tostring(name or "")
        if name == "" or seen[name] then return end
        seen[name] = true
        list[#list + 1] = { name = name, level = tonumber(level) or 0 }
        if hint then HINTS[name] = tostring(hint) end
    end

    BOUNTIES = {}
    BOUNTY_BY_KEY = {}
    local okBC, BC = pcall(function() return require(Modules:WaitForChild("BountyConfig")) end)
    if okBC and type(BC) == "table" and type(BC.BOUNTIES) == "table" then
        for _, b in ipairs(BC.BOUNTIES) do
            BOUNTIES[#BOUNTIES + 1] = b
            BOUNTY_BY_KEY[b.Key] = b
            add(mobs, b.Mob or b.Name, b.Level, b.Island)
        end
    end

    local templates = RS:FindFirstChild("MobTemplates")
    if templates then
        for _, m in ipairs(templates:GetChildren()) do
            add(mobs, m.Name, readLevel(m))
        end
    end
    for _, b in ipairs(BASE_BOSSES) do add(bosses, b[1], b[2]) end

    for _, folderName in ipairs({ "Mobs", "ClientMobs" }) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if m.Name ~= "Training Dummy" and not seen[m.Name] and m:FindFirstChildOfClass("Humanoid") then
                    add(bosses, m.Name, readLevel(m))
                end
            end
        end
    end

    local function sortList(list)
        table.sort(list, function(a, b)
            if a.level ~= b.level then return a.level < b.level end
            return a.name < b.name
        end)
    end
    sortList(mobs)
    sortList(bosses)
    MOBS, BOSSES = mobs, bosses
end
buildCatalog()

local function mobModelRoot(m)
    local h = m:FindFirstChildOfClass("Humanoid")
    if not h then return nil end
    local root = h.RootPart or m:FindFirstChild("HumanoidRootPart")
    if not root then
        for _, d in ipairs(m:GetDescendants()) do
            if d:IsA("BasePart") and d.Name == "HumanoidRootPart" then
                root = d
                break
            end
        end
    end
    return root, h
end

local function findAnyModel(name)
    for _, folderName in ipairs(S.folderOrder) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if m.Name == name then
                    local root, h = mobModelRoot(m)
                    if root and h then return m, h, root end
                end
            end
        end
    end
    return nil
end

-- Detects a dead target even when Health lags behind / the mob is in death ragdoll
local function isTargetDead(model, humanoid)
    if not model or not model.Parent or not humanoid or not humanoid.Parent then return true end
    if humanoid.Health <= 0 then return true end
    if humanoid:GetState() == Enum.HumanoidStateType.Dead then return true end
    if model:GetAttribute("Dead") or model:GetAttribute("DeadTag") then return true end
    if model:FindFirstChild("Dead") or model:FindFirstChild("DeadTag") then return true end
    return false
end

local function findAliveTarget(name, origin)
    local best, bestH, bestR, bestD
    local ox, oz = 0, 0
    if origin then ox, oz = origin.X, origin.Z end
    local now = os.clock()
    -- Scans the folders in priority order (S.folderOrder): uses the first one with
    -- a truly live target (outside the stuck blacklist).
    for _, folderName in ipairs(S.folderOrder) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            local found = false
            for _, m in ipairs(folder:GetChildren()) do
                -- Void Portal: only the Voided copies (workspace.Mobs models) are valid targets
                if m.Name == name and (not S.voidp.active
                    or (folderName == "Mobs" and m:GetAttribute("Voided") == true)) then
                    local bad = S.badTargets[m]
                    if bad and bad <= now then S.badTargets[m] = nil bad = nil end
                    local root, h = mobModelRoot(m)
                    if root and h and not isTargetDead(m, h) and not bad then
                        local dx, dz = root.Position.X - ox, root.Position.Z - oz
                        local d = math.sqrt(dx * dx + dz * dz)
                        if not bestD or d < bestD then
                            best, bestH, bestR, bestD = m, h, root, d
                            found = true
                        end
                    end
                end
            end
            if found then break end
        end
    end
    return best, bestH, bestR
end

--// ===================== ISLAND TRAVEL (PORTALS) =====================
local function portalList()
    local list = {}
    local portals = workspace:FindFirstChild("Portals")
    if not portals then return list end
    local myLevel = 0
    local ok, lv = pcall(function() return P.Stats.Level.Value end)
    if ok and tonumber(lv) then myLevel = tonumber(lv) end
    for _, p in ipairs(portals:GetChildren()) do
        local level = tonumber(p:GetAttribute("Level")) or 0
        if myLevel >= level then
            list[#list + 1] = {
                name = p.Name,
                portalName = tostring(p:GetAttribute("PortalName") or p.Name),
                level = level,
                part = p:FindFirstChildWhichIsA("BasePart", true),
            }
        end
    end
    table.sort(list, function(a, b) return a.level < b.level end)
    return list
end

-- Island of a target from where the game keeps its model: workspace.Mobs has every boss
-- (even unstreamed ones) and Model:GetPivot() works without parts; nearest portal wins.
RX["guessIsland"] = function(targetName)
    local folder = workspace:FindFirstChild("Mobs")
    local portals = workspace:FindFirstChild("Portals")
    if not (folder and portals) then return nil end
    local m
    for _, c in ipairs(folder:GetChildren()) do
        if c.Name == targetName and c:IsA("Model") and not c:GetAttribute("BossRush") and not c:GetAttribute("Dungeon") then
            m = c
            break
        end
    end
    if not m then return nil end
    local okP, piv = pcall(function() return m:GetPivot().Position end)
    if not okP or not piv or piv.Magnitude < 1 then return nil end
    local best, bd
    for _, p in ipairs(portals:GetChildren()) do
        local part = p:FindFirstChildWhichIsA("BasePart", true)
        local pos = part and part.Position
        if not pos then
            local ok2, pv = pcall(function() return p:GetPivot().Position end)
            pos = ok2 and pv or nil
        end
        if pos then
            local d = Vector2.new(pos.X - piv.X, pos.Z - piv.Z).Magnitude
            if not bd or d < bd then best, bd = p.Name, d end
        end
    end
    if bd and bd < 1500 then return best end
    return nil
end

local function pickPortal(targetName)
    local list = portalList()
    -- the known island (HINTS / learned) comes first: an unstreamed boss model reports a junk
    -- pivot, so guessIsland sent Bero to Red Valley and the farm then tried every portal
    local known = S.islandOf[targetName] or HINTS[targetName]
    if S.badHint and S.badHint[targetName] and known == HINTS[targetName] then known = S.islandOf[targetName] end
    if known then
        for _, p in ipairs(list) do
            if p.name == known then return p end
        end
    end
    local hint = known or RX["guessIsland"](targetName)
    local ordered = {}
    if hint then
        for _, p in ipairs(list) do
            if p.name == hint then ordered[#ordered + 1] = p end
        end
    end
    for _, p in ipairs(list) do
        if p.name ~= hint then ordered[#ordered + 1] = p end
    end
    for _, p in ipairs(ordered) do
        if not S.tried[p.name] then return p end
    end
    return nil
end

local function travelTick(targetName, root)
    local portalsFolder = workspace:FindFirstChild("Portals")
    local t = S.travel
    if t then
        local portal = portalsFolder and portalsFolder:FindFirstChild(t.name)
        local part = portal and portal:FindFirstChildWhichIsA("BasePart", true)
        local near = part and (root.Position - part.Position).Magnitude < 350
        if near and os.clock() - t.started > 0.5 then
            t.arrivedAt = t.arrivedAt or os.clock()
            if findAnyModel(targetName) then
                -- only remember the island once the target was actually found there
                S.islandOf[targetName] = t.name
                S.travel = nil
                S.tried = {}
                return
            end
            if os.clock() - t.arrivedAt > 3.5 then S.travel = nil end
        elseif os.clock() - t.started > 6 then
            S.travel = nil
        end
        S.status = "Traveling"
        S.reason = t.name
        return
    end
    if os.clock() - S.lastTravel < 2 then return end
    local nextPortal = pickPortal(targetName)
    local known = S.islandOf[targetName] or HINTS[targetName]
    if nextPortal and known and nextPortal.name == known and nextPortal.part
        and (root.Position - nextPortal.part.Position).Magnitude < 1200 then
        -- on its island already: the boss is dead or respawning, wait here
        S.status = "Waiting for spawn"
        S.reason = tostring(targetName) .. " (" .. known .. ")"
        return
    end
    if not nextPortal then
        S.status = "Target not found"
        S.reason = "No unlocked island has this target"
        -- every island was tried (the boss can be dead/respawning or not streamed in yet when
        -- the farm arrives): start over after a short pause instead of giving up for good
        if not RX["triedResetAt"] then
            RX["triedResetAt"] = os.clock() + 45 -- not sooner: each round is a string of teleports
        elseif os.clock() >= RX["triedResetAt"] then
            RX["triedResetAt"] = nil
            S.tried = {}
        end
        return
    end
    RX["triedResetAt"] = nil
    S.tried[nextPortal.name] = true
    S.lastTravel = os.clock()
    S.travel = { name = nextPortal.name, started = os.clock() }
    S.status = "Traveling"
    S.reason = nextPortal.name
    fire(Remotes.RequestTeleport, nextPortal.portalName)
end

--// ===================== FARM: SELECTION / LOOP =====================
local function refreshRows()
    -- A selecao vive em dois dropdowns multi-select dentro de Auto Farm: Mobs e Bosses.
    if ui.farmMobsDropdown or ui.farmBossesDropdown then
        local mobChosen, bossChosen = {}, {}
        for name in pairs(S.selected or {}) do
            local ml = FARM_MOB_LABELS[name]
            if ml then mobChosen[ml] = true end
            local bl = FARM_BOSS_LABELS[name]
            if bl then bossChosen[bl] = true end
        end
        S.farmTargetsSilent = true
        if ui.farmMobsDropdown then pcall(function() ui.farmMobsDropdown:SetValue(mobChosen) end) end
        if ui.farmBossesDropdown then pcall(function() ui.farmBossesDropdown:SetValue(bossChosen) end) end
        S.farmTargetsSilent = false
    end
end

local function fmtNum(n)
    n = tonumber(n) or 0
    if n >= 1e9 then return string.format("%.2fB", n / 1e9) end
    if n >= 1e6 then return string.format("%.2fM", n / 1e6) end
    if n >= 1e3 then return string.format("%.1fK", n / 1e3) end
    return tostring(math.floor(n))
end

-- Farm status box (read-only): updated by the farm actions and by refreshAllLabels every tick.
updateLabels = function()
    if ui.farmTiles then
        local picked = 0
        for _ in pairs(S.selected or {}) do picked += 1 end
        ui.farmTiles:Set("kills", tostring(tonumber(S.kills) or 0))
        ui.farmTiles:Set("goldh", fmtNum(S.tracker and S.tracker.goldPerHour or 0))
        ui.farmTiles:Set("selected", tostring(picked))
    end
    if ui.farmTargetRow then
        local tgt = S.selectedTarget
        ui.farmTargetRow:SetValue(tgt ~= nil and tostring(tgt) or "—", tgt and "Neutral" or "Muted")
    end
    if ui["worldBossRow"] then
        local W = S.worldboss
        local v, tone = "—", "Muted"
        if W.active then v, tone = "fighting " .. tostring(W.name), "Success"
        elseif W.present then v, tone = "present", "Warning"
        elseif W.auto then v, tone = "watching", "Neutral" end
        local nb = RX["wbNextInfo"] and RX["wbNextInfo"]()
        if nb and not W.active then v = v .. "  ·  next " .. nb end
        ui["worldBossRow"]:SetValue(v, tone)
    end
    if ui["voidRow"] then
        local V = S.voidp
        local v, tone = "\u{2014}", "Muted"
        if V.active then v, tone = (V.message ~= "" and V.message or "farming"), "Success"
        elseif V.present then v, tone = (V.message ~= "" and V.message or "open"), "Warning"
        elseif V.auto then v, tone = "watching", "Neutral" end
        ui["voidRow"]:SetValue(v, tone)
    end
    if ui.farmStateRow then
        local st = (S.status ~= nil and S.status ~= "") and tostring(S.status) or (S.running and "Running" or "Idle")
        ui.farmStateRow:SetValue(st, S.running and "Success" or "Neutral")
    end
end

local function resetFarmProgress()
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    S.orbitAngle = 0
    S.hop = { list = {}, name = "", idx = 0, next = 0, island = "", builtAt = 0 }
    S.waitingSince = nil
    S.lastHP = nil
    S.stuckAt = os.clock()
    S.stuckLogged = false
    S.badTargets = {}
end

selectTarget = function(name, silent)
    if not name or not ROWS[name] then return false end
    S.selected = {}
    S.selected[name] = true
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    resetFarmProgress()
    S.selectedTarget = name
    S.status = S.running and "Searching target" or "Ready"
    S.reason = name
    refreshRows()
    if not silent then pcall(updateLabels) end
    return true
end

-- Multi-select: clicking a mob/boss row toggles it in the selection.
toggleTarget = function(name)
    if not name or not ROWS[name] then return false end
    -- user clicked a row: the selection is manual again (Auto Bounties no longer owns it)
    S.bounty.autoSet = false
    if S.selected[name] then
        S.selected[name] = nil
    else
        S.selected[name] = true
    end
    if next(S.selected) == nil then
        if S.running then
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
        releaseMotion()
        if S.holdOn then
            pcall(function() Hold.setAuto(false) end)
            S.holdOn = false
        end
        S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        S.selectedTarget = nil
        S.status = "Select a target"
        S.reason = ""
    else
        resetFarmProgress()
        if S.selectedTarget and not S.selected[S.selectedTarget] then
            S.selectedTarget = nil
        end
        S.status = S.running and "Searching target" or "Ready"
        S.reason = ""
    end
    refreshRows()
    pcall(updateLabels)
    return true
end

-- Priority order: bosses first (higher level first), then mobs (higher level first).
local function priorityList()
    local list = {}
    for nm in pairs(S.selected) do list[#list + 1] = nm end
    table.sort(list, function(a, b)
        local ab = BOSS_NAMES[a] == true
        local bb = BOSS_NAMES[b] == true
        if ab ~= bb then return ab end
        local la = (ROWS[a] and ROWS[a].level) or 0
        local lb = (ROWS[b] and ROWS[b].level) or 0
        if la ~= lb then return la > lb end
        return a < b
    end)
    -- rotate the normal mobs (bosses keep their order in front)
    local bosses, mobs = {}, {}
    for _, nm in ipairs(list) do
        if BOSS_NAMES[nm] == true then bosses[#bosses + 1] = nm else mobs[#mobs + 1] = nm end
    end
    if #mobs > 1 then
        local turn = (S.mobTurn or 0) % #mobs
        local out = bosses
        for i = 1, #mobs do out[#out + 1] = mobs[((i - 1 + turn) % #mobs) + 1] end
        return out
    end
    return list
end

setRunning = function(v)
    if v and next(S.selected) == nil then
        S.running = false
        S.status = "Select a target"
        S.reason = ""
        task.defer(function()
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end)
        return
    end
    S.running = v == true
    if S.running then
        resetFarmProgress()
        S.status = "Starting"
        S.reason = S.selectedTarget or ""
    else
        releaseMotion()
        if S.holdOn then
            pcall(function() Hold.setAuto(false) end)
            S.holdOn = false
        end
        S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        S.travel = nil
        S.tried = {}
        S.status = "Idle"
        S.reason = ""
    end
end

-- Island the character is on (nearest portal) - used to find the spawners
local function currentIslandName()
    local _, _, root = body()
    if not root then return nil end
    local best, bestD
    for _, p in ipairs(portalList()) do
        if p.part then
            local d = (root.Position - p.part.Position).Magnitude
            if not bestD or d < bestD then best, bestD = p.name, d end
        end
    end
    if bestD and bestD < 4000 then return best end
    return nil
end

-- Spawn parts (Workspace.Spawners.<Island> named after the mob): where the mob spawns
local function spawnerList(mobName, islandName)
    local sp = workspace:FindFirstChild("Spawners")
    if not sp or not islandName then return {} end
    -- only the pads of this island: never scan every Spawners folder (that used to hop the
    -- character straight to another island, bypassing the portal)
    local folderName = tostring(islandName)
    if not sp:FindFirstChild(folderName) and folderName == "Mushroom Village" then
        folderName = "Mushroom Island"
    end
    local folder = sp:FindFirstChild(folderName)
    if not folder then return {} end
    local list = {}
    for _, c in ipairs(folder:GetChildren()) do
        if c:IsA("BasePart") and c.Name == mobName then list[#list + 1] = c end
    end
    return list
end

-- No live mob: hop between the mob spawn points (0.55 s each). Standing on the
-- spawner both marks presence for the respawn and leaves the character in the right
-- spot when the mob spawns - instead of waiting still on the corpse.
local function hopTick(root)
    local name = S.selectedTarget
    if not name then return false end
    -- only hop spawner pads of the island the character is on; otherwise farmStep falls
    -- through to travelTick (portal travel)
    local here = currentIslandName()
    local island = S.islandOf[name] or HINTS[name] or here
    if here and island ~= here then return false end
    local now = os.clock()
    if S.hop.name ~= name or S.hop.island ~= tostring(island) or #S.hop.list == 0 or now - (S.hop.builtAt or 0) > 3 then
        S.hop.list = spawnerList(name, island)
        S.hop.name = name
        S.hop.island = tostring(island)
        S.hop.builtAt = now
        if S.hop.idx > #S.hop.list then S.hop.idx = 0 end
    end
    local list = S.hop.list
    if #list == 0 then return false end
    if now < S.hop.next then return true end
    S.hop.next = now + 0.55
    S.hop.idx = (S.hop.idx % #list) + 1
    local part = list[S.hop.idx]
    if not part or not part.Parent then
        S.hop.list = {}
        return false
    end
    S.status = "Spawner " .. S.hop.idx .. "/" .. #list
    S.reason = name
    local dest = part.Position + Vector3.new(0, 3, 0)
    local look = Vector3.new(part.Position.X + 1, dest.Y, part.Position.Z)
    if S.motion and S.motion.root == root then
        placeCharacter(root, dest, look)
    else
        simpleTeleport(dest, look)
    end
    return true
end

-- How many models with this name exist in each folder and how many are alive
local function folderStats(name)
    local parts = {}
    for _, folderName in ipairs({ "Mobs", "ClientMobs" }) do
        local folder = workspace:FindFirstChild(folderName)
        local total, alive = 0, 0
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if m.Name == name then
                    total += 1
                    local _, h = mobModelRoot(m)
                    if h and not isTargetDead(m, h) then alive += 1 end
                end
            end
        end
        parts[#parts + 1] = string.format("%s %d/%d alive", folderName, alive, total)
    end
    return table.concat(parts, " . ")
end

-- Stuck log: target, state, tool, hold, distance, folders. Stored in S.diagLog and printed.
local function diagStuck(model, hum, tr, proot)
    local ch = P.Character
    local tool = ch and ch:FindFirstChildOfClass("Tool")
    local parentName = tostring(model.Parent and model.Parent.Name or "?")
    local dist = (proot and tr) and (proot.Position - tr.Position).Magnitude or -1
    local okH, isAuto = true, (S.autoM1 == true)
    local line = string.format("[Frutuoso Farm][diag] %s (%s) hp=%s/%s state=%s tool=%s holdOn=%s isAuto=%s dist=%.1f cfgDist=%.0f cfgHeight=%.0f | %s",
        tostring(model.Name), parentName,
        tostring(math.floor(hum.Health)), tostring(math.floor(hum.MaxHealth)),
        tostring(hum:GetState()):gsub("Enum%.HumanoidStateType%.", ""),
        tool and tool.Name or "NONE", tostring(S.holdOn), tostring(okH and isAuto),
        dist, S.distance, S.height, folderStats(model.Name))
    print(line)
    S.reason = string.format("stuck %s[%s] hp=%d tool=%s hold=%s auto=%s d=%.1f",
        tostring(model.Name), parentName, math.floor(hum.Health), tool and tool.Name or "NONE",
        tostring(S.holdOn), tostring(okH and isAuto), dist)
    S.diagLog[#S.diagLog + 1] = string.format("%.2f %s", os.clock(), line)
    while #S.diagLog > 40 do table.remove(S.diagLog, 1) end
    return dist
end

-- Multi-target farm: a selected target on another island has no parts streamed in, so
-- findAliveTarget cannot see it, but its workspace.Mobs model (with the Humanoid) exists.
-- Returns the first selected name (priority order) that is alive somewhere else.
RX["farFarmTarget"] = function(list)
    local folder = workspace:FindFirstChild("Mobs")
    if not folder then return nil end
    local wanted = {}
    for _, nm in ipairs(list) do wanted[nm] = true end
    local alive = {}
    for _, m in ipairs(folder:GetChildren()) do
        if wanted[m.Name] and not alive[m.Name] and m:IsA("Model") then
            local h = m:FindFirstChildOfClass("Humanoid")
            if h and h.Health > 0 and not m:GetAttribute("BossRush") and not m:GetAttribute("Dungeon") then
                alive[m.Name] = true
            end
        end
    end
    for _, nm in ipairs(list) do
        if alive[nm] then return nm end
    end
    return nil
end

local function farmStep()
    if not S.alive or not S.running then return end
    if RX and RX.castBusy and RX.castBusy() then return end
    local ch, h, root = body()
    if not h or not root then
        S.status = "No character"
        S.reason = ""
        return
    end
    if h.Health <= 0 then
        if S.holdOn then
            pcall(function() Hold.setAuto(false) end)
            S.holdOn = false
        end
        S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        releaseMotion()
        S.status = "Dead"
        S.reason = "Waiting for respawn"
        return
    end
    local name = S.selectedTarget
    if next(S.selected) == nil then
        releaseMotion()
        S.status = "Select a target"
        S.reason = ""
        return
    end

    if S.targetModel and S.targetHum and S.targetHum.Parent then
        if isTargetDead(S.targetModel, S.targetHum) then
            S.kills += 1
            -- several normal mobs selected: rotate to the next one every 15 kills (mobs never
            -- run out, so before the farm stayed on the highest-level one forever)
            local deadName = S.targetModel.Name
            if not BOSS_NAMES[deadName] then
                S.mobTurnKills = (S.mobTurnKills or 0) + 1
                if S.mobTurnKills >= 15 then
                    S.mobTurnKills = 0
                    S.mobTurn = (S.mobTurn or 0) + 1
                end
            end
            -- Does NOT turn off Auto M1 on kill: the attack stays on and already catches the
            -- next mob as soon as it appears (there used to be a 1 s re-arm delay).
            S.hop.next = 0
            S.waitingSince = nil
            S.lastHP = nil
            S.stuckAt = os.clock()
            releaseMotion()
            S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        end
    elseif S.targetModel then
        S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        releaseMotion()
    end

    -- Arena runs: only mobs spawned for the current run are valid targets. World mobs with
    -- the same name (Colossal Titan, Giant Statue...) live on other islands and must never be
    -- picked, otherwise the farm teleports the character out of the arena.
    if S.targetModel and S.arena.on then
        local attr = S.arena.kind == "rush" and "BossRush" or "Dungeon"
        local own = S.targetModel:GetAttribute("OwnerId")
        if S.targetModel:GetAttribute(attr) ~= true or (own ~= nil and own ~= P.UserId) then
            S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
            S.lastHP = nil
            S.stuckAt = os.clock()
            releaseMotion()
        end
    end

    -- Watchdog: target HP not changing. At 1.5 s logs the diagnostics and, if stuck
    -- on the target with M1 on, blacklists the model (15 s) and drops it;
    -- at 3 s drops it anyway.
    if S.targetModel and S.targetHum and S.targetHum.Parent then
        local hp = S.targetHum.Health
        if S.lastHP == nil or hp ~= S.lastHP then
            S.lastHP = hp
            S.stuckAt = os.clock()
            S.stuckLogged = false
        else
            local stuck = os.clock() - S.stuckAt
            if stuck > 1.5 and not S.stuckLogged then
                S.stuckLogged = true
                local _, _, proot = body()
                local tr = S.targetRoot
                local dist = diagStuck(S.targetModel, S.targetHum, tr, proot)
                if (S.autoM1 or S.weapon.auto) and dist <= S.distance + 3 then
                    S.badTargets[S.targetModel] = os.clock() + 15
                    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
                    S.lastHP = nil
                    S.stuckAt = os.clock()
                    S.hop.next = 0
                    releaseMotion()
                    S.status = "Target stuck"
                    return
                end
            end
            if stuck > 3 then
                S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
                S.lastHP = nil
                S.stuckAt = os.clock()
                S.stuckLogged = false
                S.hop.next = 0
                releaseMotion()
                S.status = "Target stuck"
                return
            end
        end
    end

    if not S.targetModel then
        local list = priorityList()
        local m, th, tr, picked
        -- Arena: target ONLY the mobs of the current run (by attribute), preferring the
        -- nearest one; never fall back to a same-named world mob on another island.
        if S.arena.on then
            local bestD
            for _, a in ipairs(RX.arenaMobList(S.arena.kind)) do
                local r, ah = mobModelRoot(a.model)
                if r and ah and not isTargetDead(a.model, ah) then
                    local d = (r.Position - root.Position).Magnitude
                    if not bestD or d < bestD then
                        m, th, tr, picked = a.model, ah, r, a.name
                        bestD = d
                    end
                end
            end
        end
        -- Arena: if no run mob is alive (between waves / after a kill), WAIT inside the arena.
        -- NEVER fall through to findAliveTarget(name), which would grab the same-named world
        -- boss on another island and teleport the character out of the run.
        if not m and S.arena.on then
            releaseMotion()
            if S.holdOn then
                pcall(function() Hold.setAuto(false) end)
                S.holdOn = false
            end
            S.status = "Waiting for wave"
            S.reason = S.arena.kind
            S.waitingSince = nil
            return
        end
        if not m and #list == 0 then
            releaseMotion()
            S.status = "Select a target"
            S.reason = ""
            return
        end
        -- 1) highest-priority selected target that has a live model (world farm only)
        if not m then
            for _, tname in ipairs(list) do
                m, th, tr = findAliveTarget(tname, root.Position)
                if m then
                    picked = tname
                    break
                end
            end
        end
        -- boss priority: a normal mob was picked here, but a selected boss is alive on another
        -- island (workspace.Mobs keeps every boss) -> go for the boss
        if picked and not S.arena.on and S.autoTravel and not BOSS_NAMES[picked] then
            local bosses = {}
            for _, tname in ipairs(list) do if BOSS_NAMES[tname] then bosses[#bosses + 1] = tname end end
            local farFn = #bosses > 0 and RX and RX["farFarmTarget"]
            local goal = farFn and farFn(bosses)
            if goal then
                m, th, tr, picked = nil, nil, nil, nil
                if S.farGoal ~= goal then
                    S.farGoal = goal
                    S.travel = nil
                    S.tried = {}
                end
                S.selectedTarget = goal
                releaseMotion()
                travelTick(goal, root)
                return
            end
        end
        -- several normal mobs: the mob whose turn it is (rotation every 15 kills) wins even
        -- if another selected mob is alive here; travel to its island
        if picked and not S.arena.on and S.autoTravel and not BOSS_NAMES[picked] then
            local turnMob
            for _, tname in ipairs(list) do
                if not BOSS_NAMES[tname] then
                    turnMob = tname
                    break
                end
            end
            local nMobs = 0
            for _, tname in ipairs(list) do if not BOSS_NAMES[tname] then nMobs += 1 end end
            if nMobs > 1 and turnMob and turnMob ~= picked then
                m, th, tr, picked = nil, nil, nil, nil
                if S.selectedTarget ~= turnMob then
                    S.selectedTarget = turnMob
                    S.travel = nil
                    S.tried = {}
                end
                releaseMotion()
                travelTick(turnMob, root)
                return
            end
        end
        if picked then
            if S.selectedTarget ~= picked then
                S.selectedTarget = picked
                S.tried = {}
                S.hop = { list = {}, name = "", idx = 0, next = 0, island = "", builtAt = 0 }
                S.waitingSince = nil
                S.stuckLogged = false
            end
            S.targetModel, S.targetHum, S.targetRoot = m, th, tr
            S.travel = nil
            S.tried = {}
            S.lastHP = nil
            S.stuckAt = os.clock()
            S.waitingSince = nil
            S.stuckLogged = false

        else
            releaseMotion()
            -- Arena run (Boss Rush / Dungeon): never hop islands or travel away;
            -- just hold position until the next wave spawns. Also applies while the
            -- Boss Rush / Dungeon automation is on (the island guard owns the movement).
            if S.arena.on or S.rush.auto or S.dungeon.auto then
                if S.holdOn then
                    pcall(function() Hold.setAuto(false) end)
                    S.holdOn = false
                end
                S.waitingSince = nil
                S.status = "Waiting for wave"
                S.reason = S.arena.on and S.arena.kind or ""
                return
            end
            -- 2) no live target: hop the spawners of the selected targets in priority order
            local hopped = false
            for _, tname in ipairs(list) do
                S.selectedTarget = tname
                if S.autoTravel and hopTick(root) then
                    hopped = true
                    break
                end
            end
            if hopped then
                S.waitingSince = nil
                return
            end
            if S.holdOn then
                pcall(function() Hold.setAuto(false) end)
                S.holdOn = false
            end
            -- 3) another selected target is alive on a different island: go there instead of
            -- waiting here or cycling islands for the dead one (portal of its island first)
            if S.autoTravel and #list > 1 then
                local farFn = RX and RX["farFarmTarget"]
                local goal = farFn and farFn(list)
                if goal then
                    if S.farGoal ~= goal then
                        S.farGoal = goal
                        S.travel = nil
                        S.tried = {}
                    end
                    S.selectedTarget = goal
                    S.waitingSince = nil
                    travelTick(goal, root)
                    return
                end
            end
            S.farGoal = false
            -- every selected boss is dead: farm a selected normal mob meanwhile (mobs are
            -- always alive somewhere), the boss check below brings the farm back on respawn
            if S.autoTravel and #list > 1 then
                local mob
                for _, tname in ipairs(list) do
                    if not BOSS_NAMES[tname] then
                        mob = tname
                        break
                    end
                end
                if mob and BOSS_NAMES[list[1]] then
                    if S.selectedTarget ~= mob then
                        S.selectedTarget = mob
                        S.travel = nil
                        S.tried = {}
                    end
                    S.waitingSince = nil
                    travelTick(mob, root)
                    return
                end
            end
            local first = list[1]
            S.selectedTarget = first
            -- every selected target is dead: wait for the respawn on the island of the first one
            -- instead of cycling through every island looking for it
            local gi = RX and RX["guessIsland"]
            local home = S.islandOf[first] or HINTS[first] or (gi and gi(first))
            -- a wrong island hint used to mean waiting here forever (Magma Demon was listed on
            -- "Rush Altar"): if its model is alive somewhere else, this island is wrong; drop
            -- the hint and travel through the other islands
            if home and currentIslandName() == home and not findAnyModel(first) then
                local farFn = RX and RX["farFarmTarget"]
                if S.autoTravel and farFn and farFn({ first }) then
                    S.badHint = S.badHint or {}
                    if not S.badHint[first] then
                        S.badHint[first] = true
                        if S.islandOf[first] == home then S.islandOf[first] = nil end
                        S.travel = nil
                        S.tried = { [home] = true }
                    end
                    home = nil
                end
            end
            if home and currentIslandName() == home and not findAnyModel(first) then
                S.waitingSince = nil
                S.status = "Waiting for respawn"
                S.reason = first
                return
            end
            if findAnyModel(first) then
                -- waiting for respawn: 3 s cap, 25 s when this is the island where the
                -- target was found before (bosses respawn in ~15 s; hopping islands lost them)
                S.waitingSince = S.waitingSince or os.clock()
                local cap = (S.islandOf[first] and currentIslandName() == S.islandOf[first]) and 25 or 3
                if os.clock() - S.waitingSince > cap then
                    S.waitingSince = nil
                    if S.autoTravel then
                        travelTick(first, root)
                    else
                        S.status = "No target"
                        S.reason = "Enable travel or go to the island"
                    end
                else
                    S.status = "Waiting for respawn"
                    S.reason = first
                end
            else
                S.waitingSince = nil
                if S.autoTravel then
                    travelTick(first, root)
                else
                    S.status = "No target"
                    S.reason = "Enable travel or go to the island"
                end
            end
            return
        end
    end

    S.status = S.farmType
    S.reason = name

    if os.clock() >= S.nextTool then
        S.nextTool = os.clock() + 1
        if not ch:FindFirstChildOfClass("Tool") then
            S.holdOn = false
            pcall(ensureTool, h)
        end
    end

    -- Auto Attack e Auto Skills usam os toggles nativos do jogo (RX.nativeSkillsTick).
end

local hbErr = { n = 0, last = 0, msg = "" }
-- Water check: GROUND_RAY treats the water surface as ground, so a "Behind" spot next to the
-- shore could put the character over the sea; when placement stopped (target dead / respawn
-- wait) it dropped into the water and died. True when (x, z) is over Terrain water.
RX["overWater"] = function(x, z, fromY, character)
    local params = RX["waterRay"]
    if not params then
        params = RaycastParams.new()
        params.FilterType = Enum.RaycastFilterType.Exclude
        params.IgnoreWater = false
        RX["waterRay"] = params
    end
    local exclude = {}
    if character then exclude[#exclude + 1] = character end
    for _, fn in ipairs({ "Mobs", "ClientMobs", "WorldBoss" }) do
        local f = workspace:FindFirstChild(fn)
        if f then exclude[#exclude + 1] = f end
    end
    params.FilterDescendantsInstances = exclude
    local hit = workspace:Raycast(Vector3.new(x, fromY + 60, z), Vector3.new(0, -600, 0), params)
    return hit ~= nil and hit.Material == Enum.Material.Water
end

local function heartbeatStep(dt)
    if not S.alive then return end
    -- Ground safety (arena modes): the farm keeps CanCollide=false in HumanoidStateType.Physics,
    -- so if placement stops (cast, dead target, knockback) the character falls through the
    -- 1-stud arena floor. Runs before castGuard and never touches the root during a cast.
    -- Also in the normal farm: between kills (target dead, respawn wait, next target search)
    -- placement stops while the character is still noclipped, it sank through the floor into
    -- the sea under the island and died instantly (measured: 3 deaths in 75 s at Ancient Tree,
    -- root Y 9.5 -> 4.1 -> dead).
    if (S.arena.on or S.rush.auto or S.dungeon.auto or S.running) and RX["groundSafety"] then
        pcall(RX["groundSafety"])
    end
    -- While the game is casting a skill (e.g. Judgment Cut cutscene), never move the root or
    -- change its state; teleporting/moving during a cast leaves the character invisible and
    -- stuck in CastingSkill. Also recovers leftover Vanish loops / stuck casts.
    if RX and RX.castGuard and RX.castGuard() then return end
    -- Arena / island guard: while a Boss Rush or Dungeon automation is on, keep the character
    -- inside the arena (during a run) or inside the Rush Altar island (between runs).
    -- Boss knockbacks and explosions can throw it far away; leaving ends the run.
    if RX and RX.arenaCenter and (S.arena.on or S.rush.auto or S.dungeon.auto) then
        local ch0, h0, root0 = body()
        if root0 then
            local c, r, maxDy, reach
            if S.arena.on then
                c = RX.arenaCenter(S.arena.kind)
                r, maxDy, reach = (RX["arenaRadius"] or 135) * 0.9, 90, 10
            else
                c, r = RX.islandGuard()
                maxDy = 220
            end
            if c then
                if not reach then reach = math.min(r * 0.5, 60) end
                local flat = Vector3.new(root0.Position.X - c.X, 0, root0.Position.Z - c.Z)
                local dy = root0.Position.Y - c.Y
                if flat.Magnitude > r or dy > maxDy or dy < -maxDy then
                    local dir = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(1, 0, 0)
                    simpleTeleport(Vector3.new(c.X + dir.X * reach, c.Y + 5, c.Z + dir.Z * reach), c)
                    if S.motion then S.motion.lastPlaced = os.clock() end
                    return
                end
            end
        end
    end
    if not S.running then return end
    local m, th, tr = S.targetModel, S.targetHum, S.targetRoot
    if not (m and m.Parent and th and th.Parent and tr and tr.Parent) or isTargetDead(m, th) then
        -- no target to stand on (dead / respawning): if the character ended up swimming, put it
        -- back on the last safe spot of this island instead of letting it drown
        local now = os.clock()
        if not S.arena.on and now - (S.waterGuardAt or 0) > 0.5 then
            S.waterGuardAt = now
            local _, hW, rW = body()
            local safe = S.lastSafePos
            if hW and rW and safe and hW:GetState() == Enum.HumanoidStateType.Swimming
                and (rW.Position - safe).Magnitude < 400 then
                releaseMotion()
                simpleTeleport(safe + Vector3.new(0, 2, 0), safe)
                S.waterSaves = (S.waterSaves or 0) + 1
            end
        end
        return
    end
    local ch, h, root = body()
    if not h or not root then return end
    ensureMotion(root)

    -- Mobs with a server combat box (HitboxSize/HitboxOffset attributes, e.g. Giant Statue and
    -- Colossal Titan): stand INSIDE that box and face its center. Standing S.distance behind
    -- the root could leave the character just outside the narrow box, so skills (which test
    -- against the box) missed while M1 still connected. In arena runs every mob with both
    -- attributes uses the box (small boxes like Thunder God use the box center, 3-4 studs).
    local anchorPos = tr.Position
    local combatBox = false
    local hbSize = m:GetAttribute("HitboxSize")
    local hbOff = m:GetAttribute("HitboxOffset")
    local inArena = S.arena.on == true
    if inArena and (typeof(hbSize) ~= "Vector3" or typeof(hbOff) ~= "CFrame") then
        -- Boss Rush clones do not carry the hitbox attributes; the world copy (same name in
        -- workspace.Mobs/ClientMobs) does. Reuse its HitboxSize/HitboxOffset.
        local foundBox = false
        for _, folderName in ipairs({ "Mobs", "ClientMobs" }) do
            local folder = workspace:FindFirstChild(folderName)
            if folder then
                for _, twin in ipairs(folder:GetChildren()) do
                    if twin ~= m and twin.Name == m.Name then
                        local sz2 = twin:GetAttribute("HitboxSize")
                        local of2 = twin:GetAttribute("HitboxOffset")
                        if typeof(sz2) == "Vector3" and typeof(of2) == "CFrame" then
                            hbSize, hbOff = sz2, of2
                            foundBox = true
                            break
                        end
                    end
                end
            end
            if foundBox then break end
        end
    end
    local hbOffDist = typeof(hbOff) == "CFrame" and hbOff.Position.Magnitude or 0
    local useBox = typeof(hbSize) == "Vector3" and (
        (inArena and typeof(hbOff) == "CFrame")
        or hbSize.Y >= 18 or math.max(hbSize.X, hbSize.Z) >= 18 or hbOffDist >= 5
    )
    if useBox then
        combatBox = true
        if typeof(hbOff) == "CFrame" then
            local c = (tr.CFrame * hbOff).Position
            if inArena or (c - tr.Position).Magnitude < 120 then
                anchorPos = c
            end
        end
    end
    local dist = S.distance
    if combatBox then
        local minDim = math.min(hbSize.X, hbSize.Z)
        local cap = math.min(12, math.max(2, minDim * 0.25))
        if inArena and minDim < 12 then
            -- small box (e.g. Thunder God 10.3x13.5x6.2): center anchor, 3-4 studs,
            -- never beyond 90% of the box half-extent along the placement axis
            cap = math.min(3.5, minDim * 0.45)
            cap = math.max(1.5, cap)
        end
        dist = math.max(1, math.min(dist, cap))
    end
    local base = CFrame.new(anchorPos) * tr.CFrame.Rotation
    -- 1) Horizontal position (XZ) per TP mode
    local flatPos, lookFlat

    if S.farmType == "Orbit" then
        S.orbitAngle = (S.orbitAngle + math.rad(S.orbitSpeed) * dt) % (math.pi * 2)
        local offset = Vector3.new(math.sin(S.orbitAngle) * dist, 0, math.cos(S.orbitAngle) * dist)
        flatPos = base:PointToWorldSpace(offset)
        lookFlat = anchorPos
    elseif S.farmType == "Above" then
        flatPos = anchorPos
        local flat = Vector3.new(tr.CFrame.LookVector.X, 0, tr.CFrame.LookVector.Z)
        if flat.Magnitude < 0.01 then flat = Vector3.new(0.01, 0, 0) end
        lookFlat = anchorPos + flat.Unit * 0.5
    elseif S.farmType == "In front" then
        flatPos = base:PointToWorldSpace(Vector3.new(0, 0, -dist))
        lookFlat = anchorPos
    else
        flatPos = base:PointToWorldSpace(Vector3.new(0, 0, dist))
        lookFlat = anchorPos
    end

    -- 1b) never stand over water: try the other sides of the target, else stand on its own spot
    local ow = RX and RX["overWater"]
    if not inArena and ow and ow(flatPos.X, flatPos.Z, anchorPos.Y, ch) then
        local found = false
        for k = 1, 7 do
            local ang = k * math.pi / 4
            local p = base:PointToWorldSpace(Vector3.new(math.sin(ang) * dist, 0, math.cos(ang) * dist))
            if not ow(p.X, p.Z, anchorPos.Y, ch) then
                flatPos = p
                found = true
                break
            end
        end
        if not found then flatPos = Vector3.new(anchorPos.X, anchorPos.Y, anchorPos.Z) end
        lookFlat = anchorPos
    end

    -- 2) Height: player chest (root) at the mob chest (root) height, with the real ground
    -- as minimum floor (bigger mobs no longer push the root under the terrain).
    -- On giant mobs the rise is limited to MAX_RISE above the floor.
    local rootAboveGround = h.HipHeight + root.Size.Y / 2
    local ground = groundYAt(flatPos.X, flatPos.Z, anchorPos.Y, ch)
    local y = anchorPos.Y
    -- Big bosses (server combat box): stand at the boss ROOT height, not at the box center.
    -- Short area skills (Rime Tempest: 12 studs tall) are measured against the boss root: Titan and
    -- Statue have the box below the root (floor too low), the Abyss Dragon has it 17 studs above
    -- (box center too high). The ground clamp below still applies.
    if combatBox then y = tr.Position.Y end
    if ground then
        y = math.max(y, ground + rootAboveGround + 0.5)
    end
    if S.farmType == "Above" then
        y = y + math.max(S.height, 4)
    else
        y = y + S.height
    end
    if ground then
        local cap = ground + rootAboveGround + MAX_RISE
        if combatBox then
            cap = math.max(cap, math.min(tr.Position.Y + math.max(S.height, 0), ground + rootAboveGround + 60))
        end
        y = math.min(y, cap)
    end

    local dest = Vector3.new(flatPos.X, y, flatPos.Z)
    local look = Vector3.new(lookFlat.X, dest.Y, lookFlat.Z)
    if ground and anchorPos.Y - ground <= 35 and os.clock() - (S.safeCheckAt or 0) > 0.5 then
        S.safeCheckAt = os.clock()
        if ow and not ow(flatPos.X, flatPos.Z, anchorPos.Y, ch) then
            S.lastSafePos = Vector3.new(flatPos.X, ground + rootAboveGround + 0.5, flatPos.Z)
        end
    end
    S.lastDest = { dest.X, dest.Y, dest.Z, S.height }
    S.lastGroundY = ground

    -- test (b): if already glued to the destination, do not rewrite the CFrame every frame
    if S.repositionEps > 0 and (root.Position - dest).Magnitude < S.repositionEps then
        if S.motion then S.motion.lastPlaced = os.clock() end
        return
    end
    placeCharacter(root, dest, look)
end

table.insert(S.connections, RunService.Heartbeat:Connect(function(dt)
    local ok, err = pcall(heartbeatStep, dt)
    if ok then return end
    hbErr.n += 1
    local now = os.clock()
    if now - hbErr.last < 5 then return end
    hbErr.last = now
    hbErr.msg = tostring(err):sub(1, 160)
    print("[Frutuoso HUB] Blade Odyssey heartbeat errors: " .. hbErr.n .. " (last: " .. hbErr.msg .. ")")
end))

--// ===================== WINDOW (FRUTUOSO HUB) =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "Blade Odyssey",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.1")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Blade Odyssey",
    Creator = "TaleSun Studios",
    Links = {
        { Title = "Community", Url = "discord.gg/GdpHRnqG8p", Icon = "message-circle" },
        { Title = "Website", Url = "https://frutuoso-hub.pages.dev/", Icon = "globe" },
    },
})

-- Discord tab (hidden from the tab bar; opened by the Discord button in the sidebar/footer)
Window:AddDiscordTab({
    Title = "Frutuoso",
    Invite = "discord.gg/GdpHRnqG8p",
    Website = "https://frutuoso-hub.pages.dev/",
    Description = "Updates, support and new releases all land in the server first.",
})

--// ===================== WEAPONS & SKILLS =====================
local SkillsFolder = RS:FindFirstChild("Skills")

-- The skills folder of a weapon is not always named exactly like the weapon (spaces,
-- hyphens, case: e.g. "Anti Magic" vs "Antimagic"). Exact name first, then a match that
-- ignores case and anything that is not a letter or digit.
RX["skillFolderFor"] = function(weaponName)
    local function normName(s)
        return (tostring(s or ""):lower():gsub("[^%w]", ""))
    end
    if not SkillsFolder or type(weaponName) ~= "string" or weaponName == "" then return nil end
    local exact = SkillsFolder:FindFirstChild(weaponName)
    if exact then return exact end
    -- renamed items whose skills still live under the old folder name (checked against the
    -- Items module: these are the only ones without a matching folder)
    local ALIAS = { ["Anti Magic"] = "Demon Slayer", ["Maneuver Gear"] = "ODM Gear" }
    local alias = ALIAS[weaponName] and SkillsFolder:FindFirstChild(ALIAS[weaponName])
    if alias then return alias end
    local want = normName(weaponName)
    if want == "" then return nil end
    for _, f in ipairs(SkillsFolder:GetChildren()) do
        if normName(f.Name) == want then return f end
    end
    -- Renamed weapons keep their old skills folder ("Anti Magic" uses "Demon Slayer"):
    -- pick the folder holding the most unlocked skills (AvailableSkills level > 0) that is
    -- not the folder of another equipped item (fruit / power / weapon).
    local av = P:FindFirstChild("AvailableSkills")
    if not av then return nil end
    local unlocked = {}
    for _, c in ipairs(av:GetChildren()) do
        local key = c:IsA("ValueBase") and tostring(c.Value) or ""
        if key ~= "" and key ~= "BasicAttack" then unlocked[c.Name] = true end
    end
    local taken = {}
    for _, statName in ipairs({ "CurrentWeapon", "CurrentFruit", "CurrentPower" }) do
        local ok, v = pcall(function() return P.Stats[statName].Value end)
        if ok and type(v) == "string" and v ~= weaponName then
            local f = SkillsFolder:FindFirstChild(v)
            if f then taken[f] = true end
        end
    end
    local best, bestN = nil, 0
    for _, f in ipairs(SkillsFolder:GetChildren()) do
        if not taken[f] then
            local n = 0
            for _, c in ipairs(f:GetChildren()) do
                if unlocked[c.Name] then n += 1 end
            end
            if n > bestN then best, bestN = f, n end
        end
    end
    return best
end

local function weaponSkills(weaponName)
    local list = {}
    if not weaponName or weaponName == "" then return list end
    local av = P:FindFirstChild("AvailableSkills")
    local folder = RX["skillFolderFor"](weaponName)
    if not (av and folder) then return list end
    -- AvailableSkills: StringValue whose Value is the key (Z/X/C/V/B) or "BasicAttack" for
    -- the M1 combo; SkillLevel is the level that unlocks it. The first skill (Z) unlocks at
    -- level 0, so "level > 0" dropped it and every weapon showed one skill less.
    for _, c in ipairs(av:GetChildren()) do
        local level = tonumber(c:GetAttribute("SkillLevel")) or 0
        local key = c:IsA("ValueBase") and tostring(c.Value) or ""
        local isSkill = key ~= "" and key ~= "BasicAttack"
        if not c:IsA("ValueBase") then isSkill = level > 0 end
        if isSkill and folder:FindFirstChild(c.Name) then
            list[#list + 1] = { name = c.Name, level = level }
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        return a.name < b.name
    end)
    return list
end

local function refreshSkills()
    S.weapon.skills = weaponSkills(S.weapon.current)
    local names = {}
    for _, sk in ipairs(S.weapon.skills) do names[#names + 1] = sk.name end
    for nm in pairs(S.weapon.selected) do
        local found = false
        for _, v in ipairs(names) do
            if v == nm then
                found = true
                break
            end
        end
        if not found then S.weapon.selected[nm] = nil end
    end
    -- Skills the player picked by hand for this weapon survive death, respawn, re-equip and Auto Quest.
    local pick = S.weapon.pick[S.weapon.current]
    if #names > 0 and pick and next(pick) then
        S.weapon.selected = {}
        for _, v in ipairs(names) do
            if pick[v] then S.weapon.selected[v] = true end
        end
    end
    local hasSkills = #names > 0
    if #names == 0 then names = { "—" } end
    if ui.skillsDropdown then
        S.weapon.sysSet = true
        pcall(function() ui.skillsDropdown:SetValues(names) end)
        if hasSkills then pcall(function() ui.skillsDropdown:SetValue(S.weapon.selected) end) end
        S.weapon.sysSet = false
    end
    if ui.weaponInfoRow then
        ui.weaponInfoRow:SetValue(S.weapon.current ~= "" and S.weapon.current or "—")
    end
    if ui.weaponSkillsRow then
        ui.weaponSkillsRow:SetValue(tostring(#S.weapon.skills))
    end
    if ui.weaponMsgRow then
        local msg = S.weapon.message or ""
        ui.weaponMsgRow:SetValue(msg ~= "" and msg or "—", msg ~= "" and "Neutral" or "Muted")
    end
end

-- Native Auto Skills: the game's HUD shows a per-skill "AutoToggle" button
-- (PlayerGui.Main.Skills.Inner.Grid.<SkillName>.AutoToggle). Firing Activated turns it on/off;
-- the game itself deactivates it after a death, so this watchdog keeps every skill toggle ON
-- (the AutoAttack one is left alone: our Hold handles the M1 auto attack).
function RX.nativeSkillsTick()
    if os.clock() < (S.weapon.next or 0) then return end
    S.weapon.next = os.clock() + 0.4
    local pg = P:FindFirstChild("PlayerGui")
    local main = pg and pg:FindFirstChild("Main")
    local skills = main and main:FindFirstChild("Skills")
    local grid = skills and (skills:FindFirstChild("Grid") or (skills:FindFirstChild("Inner") and skills.Inner:FindFirstChild("Grid")))
    if not grid then return end
    -- Auto Attack: usa o AutoToggle "AutoAttack" do jogo (ativo so enquanto o farm roda)
    local wantAttack = S.autoM1 == true and S.running == true
    local wantSkills = S.weapon.auto == true
    -- Area skills (ex.: Judgment Cut) stay where they were cast. In Rush/Dungeon and on bosses,
    -- leave the native auto skills on only while the character is already next to a live target.
    local waiting = false
    local tm = S.targetModel
    if wantSkills and (S.arena.on or S.rush.auto or S.dungeon.auto or (S.running and tm and tm:FindFirstChild("IsBoss"))) then
        local th, tr = S.targetHum, S.targetRoot
        local _, _, root = body()
        local near = false
        if S.running and tm and tm.Parent and th and th.Parent and tr and tr.Parent and root and not isTargetDead(tm, th) then
            local flat = Vector3.new(root.Position.X - tr.Position.X, 0, root.Position.Z - tr.Position.Z)
            -- huge bosses (Abyss Dragon: 86 x 134 root box) keep the character far from their
            -- centre, so the reach grows with the size of the target's root box
            local reach = math.max(25, (S.distance or 6) + 15)
            local hrp = tm:FindFirstChild("HumanoidRootPart")
            for _, part in ipairs({ tr, hrp }) do
                if part and part:IsA("BasePart") then
                    reach = math.max(reach, math.max(part.Size.X, part.Size.Z) * 0.5 + 15)
                end
            end
            if S.worldboss.active then reach = math.max(reach, 90) end
            near = flat.Magnitude <= reach
        end
        if not near then
            S.weapon.nearAt = 0
        elseif S.weapon.nearAt == 0 then
            S.weapon.nearAt = os.clock()
        end
        if not near or os.clock() - S.weapon.nearAt < 0.5 then
            wantSkills = false
            waiting = true
        end
    end
    local selected = S.weapon.selected or {}
    local hasSelected = next(selected) ~= nil
    local on, turned = 0, 0
    for _, frame in ipairs(grid:GetChildren()) do
        local btn = frame:FindFirstChild("AutoToggle")
        if btn and btn:IsA("ImageButton") then
            local icon = btn:FindFirstChild("Icon")
            local isOn = icon ~= nil and (tonumber(icon.ImageTransparency) or 1) < 0.15
            local want
            if frame.Name == "AutoAttack" then
                want = wantAttack
            else
                -- ONLY skills checked in the Skills dropdown; others are turned off
                want = wantSkills and hasSelected and selected[frame.Name] == true
            end
            if isOn ~= want then
                pcall(function() firesignal(btn.Activated) end)
                turned += 1
            elseif isOn then
                on += 1
            end
        end
    end
    S.weapon.castCount = on
    if waiting then
        S.weapon.message = "waiting for boss"
    elseif wantSkills and not hasSelected then
        S.weapon.message = "select skills"
    elseif turned > 0 and wantSkills then
        S.weapon.message = "auto skills on"
    end
end

local function buildWeaponList()
    local set, list = {}, {}
    local function add(nm)
        if type(nm) ~= "string" or nm == "" or nm == "—" or set[nm] then return end
        -- equipped items always show; the skills list may be empty if the game has no
        -- skills folder for it (before, the weapon was dropped from the list)
        set[nm] = true
        list[#list + 1] = nm
    end
    -- somente o que esta EQUIPADO (weapon, fruit e power atuais); inventario nao entra
    for _, statName in ipairs({ "CurrentWeapon", "CurrentFruit", "CurrentPower" }) do
        local ok, v = pcall(function() return P.Stats[statName].Value end)
        if ok then add(v) end
    end
    table.sort(list)
    S.weapon.list = list
    return list
end

local function equipWeapon(name)
    if type(name) ~= "string" or name == "" then return false end
    S.weapon.current = name
    S.weapon.message = "equipping..."
    S.weapon.selected = {}
    S.weapon.idx = 0
    local tool = P.Backpack:FindFirstChild(name)
    if not tool then
        -- weapon lives in the inventory: ask the game to equip it, then grab the tool
        fire(Remotes.Weapons.RequestEquipWeapon, name)
    else
        local ch = P.Character
        local h = ch and ch:FindFirstChildOfClass("Humanoid")
        if h then
            S.holdOn = false
            pcall(function() h:EquipTool(tool) end)
        end
    end
    refreshSkills()
    task.spawn(function()
        task.wait(1.0)
        local ch = P.Character
        local h = ch and ch:FindFirstChildOfClass("Humanoid")
        local tool2 = P.Backpack:FindFirstChild(name)
        local inHand = ch and ch:FindFirstChildOfClass("Tool")
        if tool2 and h and (not inHand or inHand.Name ~= name) then
            S.holdOn = false
            pcall(function() h:EquipTool(tool2) end)
        end
        task.wait(0.6)
        S.weapon.message = ""
        refreshSkills()
    end)
    return true
end

local function refreshWeapons()
    local list = buildWeaponList()
    local ok, cur = pcall(function() return P.Stats.CurrentWeapon.Value end)
    if ok and type(cur) == "string" and cur ~= "" then
        local has = false
        for _, nm in ipairs(list) do
            if nm == S.weapon.current then
                has = true
                break
            end
        end
        if not has then S.weapon.current = cur end
    end
    if #list == 0 then list = { "—" } end
    if ui.weaponDropdown then
        pcall(function() ui.weaponDropdown:SetValues(list) end)
        if S.weapon.current ~= "" then
            S.weapon.silent = true
            pcall(function() ui.weaponDropdown:SetValue(S.weapon.current) end)
            S.weapon.silent = false
        end
    end
    refreshSkills()
end

-- the list used to refresh only on load and on the Refresh button: a weapon equipped
-- after the script started never showed up
task.defer(function()
    local st = P:FindFirstChild("Stats") or P:WaitForChild("Stats", 20)
    if not st then return end
    for _, statName in ipairs({ "CurrentWeapon", "CurrentFruit", "CurrentPower" }) do
        local v = st:FindFirstChild(statName)
        if v then
            table.insert(S.connections, v.Changed:Connect(function()
                task.delay(0.5, function()
                    if S.alive then pcall(refreshWeapons) end
                end)
            end))
        end
    end
end)

-- Auto Attack (M1) checkbox (single toggle in the Farm box; mirrored from headless Configure)
local function setAutoM1(v, from)
    S.autoM1 = v == true
    S.weapon.next = 0
    if S._syncM1 then return end
    S._syncM1 = true
    if from ~= "m1" and ui.m1Toggle then pcall(function() ui.m1Toggle:SetValue(S.autoM1) end) end
    S._syncM1 = false
end

--// ===================== CUSTOM LIST (NAME + LEVEL) =====================
local function buildTargetList(groupbox, entries, height, rowsTable)
    local holder = Instance.new("Frame")
    holder.Name = "TargetList"
    holder.BackgroundTransparency = 1
    holder.Size = UDim2.new(1, 0, 0, height)
    holder.Parent = groupbox.Container

    local scroll = Instance.new("ScrollingFrame")
    scroll.Name = "List"
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.Size = UDim2.new(1, 0, 1, 0)
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.ScrollBarThickness = 3
    scroll.ScrollBarImageColor3 = Scheme.MutedColor
    scroll.ScrollBarImageTransparency = 0.35
    scroll.Parent = holder

    local layout = Instance.new("UIListLayout")
    layout.Padding = UDim.new(0, 3)
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Parent = scroll

    for index, item in ipairs(entries) do
        local row = Instance.new("TextButton")
        row.Name = item.name
        row.LayoutOrder = index
        row.AutoButtonColor = false
        row.Text = ""
        row.Size = UDim2.new(1, 0, 0, 26)
        row.BackgroundColor3 = Scheme.MainColor
        row.BorderSizePixel = 0
        row.Parent = scroll

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 4)
        corner.Parent = row

        local stroke = Instance.new("UIStroke")
        stroke.Color = Scheme.OutlineColor
        stroke.Thickness = 1
        stroke.Transparency = 1
        stroke.Parent = row

        local accent = Instance.new("Frame")
        accent.Name = "Accent"
        accent.AnchorPoint = Vector2.new(0, 0.5)
        accent.Position = UDim2.new(0, 0, 0.5, 0)
        accent.Size = UDim2.new(0, 2, 1, -10)
        accent.BackgroundColor3 = Scheme.AccentColor
        accent.BorderSizePixel = 0
        accent.Visible = false
        accent.Parent = row

        local nameLabel = Instance.new("TextLabel")
        nameLabel.Name = "Name"
        nameLabel.BackgroundTransparency = 1
        nameLabel.Position = UDim2.new(0, 10, 0, 0)
        nameLabel.Size = UDim2.new(1, -90, 1, 0)
        nameLabel.FontFace = Scheme.Font
        nameLabel.TextSize = 14
        nameLabel.TextXAlignment = Enum.TextXAlignment.Left
        nameLabel.TextColor3 = Scheme.FontColor
        nameLabel.Text = item.name
        nameLabel.Parent = row

        local levelLabel = Instance.new("TextLabel")
        levelLabel.Name = "Level"
        levelLabel.BackgroundTransparency = 1
        levelLabel.AnchorPoint = Vector2.new(1, 0)
        levelLabel.Position = UDim2.new(1, -10, 0, 0)
        levelLabel.Size = UDim2.new(0, 80, 1, 0)
        levelLabel.FontFace = Scheme.Font
        levelLabel.TextSize = 13
        levelLabel.TextXAlignment = Enum.TextXAlignment.Right
        levelLabel.TextColor3 = Scheme.MutedColor
        levelLabel.Text = "Lv. " .. tostring(item.level)
        levelLabel.Parent = row

        rowsTable[item.name] = {
            row = row,
            stroke = stroke,
            accent = accent,
            nameLabel = nameLabel,
            levelLabel = levelLabel,
            level = item.level,
        }

        row.MouseEnter:Connect(function()
            if not S.selected[item.name] then row.BackgroundColor3 = Scheme.ControlColor end
        end)
        row.MouseLeave:Connect(function()
            if not S.selected[item.name] then row.BackgroundColor3 = Scheme.MainColor end
        end)
        row.MouseButton1Click:Connect(function()
            if toggleTarget then toggleTarget(item.name) end
        end)
    end
    return holder
end

local function dropdownValue(dd, fallback)
    if not dd then return fallback end
    local ok, v = pcall(function()
        if type(dd.GetValue) == "function" then return dd:GetValue() end
        return dd.Value
    end)
    if ok and v ~= nil and v ~= "" then return v end
    return fallback
end

--// ===================== FARM TAB =====================
do
--// ===================== ACCESSORY PRESETS (one per farm activity) =====================
-- The Player tab holds up to 5 accessory presets; each farm tab picks which preset it uses.
-- While that activity runs, the preset's accessories are equipped (within AccessorySlots). With several automations on,
-- the preset of the highest-priority activity wins (same order as the automations). With no
-- activity, or an empty preset, nothing is touched. Relic farm keeps one slot for the relic
-- (it must stay worn to charge) and never removes a relic item.
do
    local AP = { presets = {}, choice = {}, drops = {}, order = {}, next = 0, msg = "", shown = "", listKey = "", listNext = 0 }
    local PRESET_COUNT = 5
    local CHOICES = { "None" }
    for i = 1, PRESET_COUNT do
        AP.presets[i] = {}
        CHOICES[#CHOICES + 1] = "Preset " .. i
    end
    S.accPreset = AP
    local NONE = "\u{2014}"
    local LABELS = {
        rush = "Boss Rush", dungeon = "Dungeon", worldboss = "World Boss", void = "Void Portal",
        relic = "Relic Farm", quests = "Quests", bounty = "Bounties", collect = "Collect",
        fish = "Fishing", farm = "Farm",
    }

    local function accRemote(name)
        local folder = Remotes:FindFirstChild("Accessories")
        return folder and folder:FindFirstChild(name)
    end
    local function wornList()
        local list = {}
        local ok, val = pcall(function() return P.Stats.CurrentAccessory.Value end)
        if not ok or type(val) ~= "string" then return list end
        for item in string.gmatch(val, "[^,]+") do
            item = item:match("^%s*(.-)%s*$")
            if item ~= "" and item ~= "None" then list[#list + 1] = item end
        end
        return list
    end
    local function slotCount()
        local ok, v = pcall(function() return P.Stats.AccessorySlots.Value end)
        return (ok and tonumber(v)) or #wornList()
    end
    local function owns(name)
        local inv = P:FindFirstChild("Inventory")
        local it = inv and inv:FindFirstChild(name)
        if not it then return false end
        local ok, v = pcall(function() return it.Value end)
        return not ok or tonumber(v) == nil or tonumber(v) > 0
    end
    local function isRelic(name)
        if RC and type(RC.isRelic) == "function" then
            local ok, r = pcall(RC.isRelic, name)
            if ok then return r == true end
        end
        return false
    end
    -- owned accessories (relics are left out: the relic farm handles them)
    local function ownedAccessories()
        local set, list = {}, {}
        local okI, Items = pcall(require, Modules:FindFirstChild("Items"))
        local entries = okI and type(Items) == "table" and type(Items.items) == "table" and Items.items or {}
        for _, e in ipairs(entries) do
            local nm = type(e) == "table" and e[1]
            if type(nm) == "string" and e[2] == "Accessory" and not set[nm] and not isRelic(nm) and owns(nm) then
                set[nm] = true
                list[#list + 1] = nm
            end
        end
        for _, w in ipairs(wornList()) do
            if not set[w] and not isRelic(w) then
                set[w] = true
                list[#list + 1] = w
            end
        end
        table.sort(list)
        return list
    end

    -- farm tab: which preset this activity uses
    RX["accAddPreset"] = function(box, key, text)
        AP.choice[key] = 0
        AP.order[#AP.order + 1] = key
        pcall(function()
            box:AddDropdown("AccUse_" .. key, {
                Text = text or "Accessory Preset",
                Values = CHOICES,
                Default = 1,
                Callback = function(v)
                    AP.choice[key] = tonumber(tostring(v or ""):match("^Preset (%d+)$")) or 0
                    AP.next = 0
                end,
            })
        end)
    end

    -- Player tab: the 5 presets (accessory multi-selects)
    RX["accBuildPresets"] = function(box)
        for i = 1, PRESET_COUNT do
            local okD, drop = pcall(function()
                return box:AddDropdown("AccSet_" .. i, {
                    Text = "Preset " .. i,
                    Values = { NONE },
                    Default = 1,
                    Multi = true,
                    Searchable = true,
                    Callback = function(v)
                        local set = {}
                        if type(v) == "table" then
                            for nm, on in pairs(v) do
                                if on and nm ~= NONE then set[tostring(nm)] = true end
                            end
                        end
                        AP.presets[i] = set
                        AP.next = 0
                    end,
                })
            end)
            if okD and drop then AP.drops[i] = drop end
        end
    end

    RX["accRefresh"] = function(force)
        local list = ownedAccessories()
        if #list == 0 then list = { NONE } end
        local k = table.concat(list, "|")
        if not force and k == AP.listKey then return end
        AP.listKey = k
        for _, drop in pairs(AP.drops) do
            pcall(function() drop:SetValues(list) end)
        end
    end

    -- current activity, highest priority first (same order as the automations)
    local function activity()
        local kind = S.arena.on and S.arena.kind or ""
        if S.rush.auto or kind == "rush" then return "rush" end
        if S.dungeon.auto or kind == "dungeon" or P:GetAttribute("InDungeon") == true then return "dungeon" end
        if S.worldboss.active then return "worldboss" end
        if S.voidp.active then return "void" end
        if S.relicFarm.auto then return "relic" end
        if S.quests.complete then return "quests" end
        if S.bounty.auto then return "bounty" end
        if S.collect.auto then return "collect" end
        if S.fish.auto then return "fish" end
        if S.running then return "farm" end
        return nil
    end

    local function show(text, tone)
        if AP.shown == text then return end
        AP.shown = text
        pcall(function() if ui["accRow"] then ui["accRow"]:SetValue(text, tone) end end)
    end

    RX["accTick"] = function()
        local now = os.clock()
        if now >= AP.listNext then
            AP.listNext = now + 20
            pcall(RX["accRefresh"])
        end
        if now < AP.next then return end
        AP.next = now + 1.5
        local key = activity()
        local idx = key and AP.choice[key] or 0
        local preset = idx > 0 and AP.presets[idx] or nil
        if not key or not preset or next(preset) == nil then
            show(NONE, "Muted")
            return
        end
        local label = (LABELS[key] or key) .. " (P" .. idx .. ")"
        local ch = P.Character
        local h = ch and ch:FindFirstChildOfClass("Humanoid")
        if not h or h.Health <= 0 then return end
        if RX["castBusy"] and RX["castBusy"]() then return end
        local worn = wornList()
        local isWorn = {}
        for _, w in ipairs(worn) do isWorn[w] = true end
        local slots = slotCount()
        local relicMode = key == "relic"
        -- relic farm: one slot stays for the relic, relic items are never removed here
        local cap = relicMode and math.max(slots - 1, 0) or slots
        local want = {}
        for nm in pairs(preset) do
            if owns(nm) or isWorn[nm] then want[#want + 1] = nm end
        end
        table.sort(want)
        while #want > cap do table.remove(want) end
        local wantSet = {}
        for _, nm in ipairs(want) do wantSet[nm] = true end
        local missing
        for _, nm in ipairs(want) do
            if not isWorn[nm] then
                missing = nm
                break
            end
        end
        if not missing then
            show(label .. ": " .. #want .. "/" .. cap .. (relicMode and " + relic" or ""), "Success")
            return
        end
        -- slots usable by the preset right now
        local used = 0
        for _, w in ipairs(worn) do
            if not (relicMode and isRelic(w)) then used += 1 end
        end
        if used < cap and #worn < slots then
            fire(accRemote("RequestEquipAccessory"), missing)
            show(label .. ": equipping " .. missing, "Neutral")
            AP.next = now + 2
            return
        end
        for i = #worn, 1, -1 do
            local w = worn[i]
            if not wantSet[w] and not (relicMode and isRelic(w)) then
                fire(accRemote("RequestUnequipAccessory"), w)
                show(label .. ": removing " .. w, "Neutral")
                AP.next = now + 1
                return
            end
        end
        show(label .. ": no free slot", "Warning")
    end
end

local FarmTab = Window:AddTab("Farm", "crosshair")
-- catalogos separados: um dropdown para Mobs e outro para Bosses (dentro de Auto Farm)
local farmMobChoices, farmBossChoices = {}, {}
do
    local function addRow(item, labels, names, choices, seen)
        if not item or not item.name then return end
        if not ROWS[item.name] then ROWS[item.name] = { level = item.level } end
        if not labels[item.name] and not seen[item.name] then
            local label = tostring(item.name) .. " · Lv. " .. tostring(item.level)
            names[label] = item.name
            labels[item.name] = label
            seen[item.name] = true
            choices[#choices + 1] = label
        end
    end
    local seenMob, seenBoss = {}, {}
    for _, item in ipairs(MOBS) do addRow(item, FARM_MOB_LABELS, FARM_MOB_NAMES, farmMobChoices, seenMob) end
    for _, item in ipairs(BOSSES) do addRow(item, FARM_BOSS_LABELS, FARM_BOSS_NAMES, farmBossChoices, seenBoss) end
    if #farmMobChoices == 0 then farmMobChoices = { "—" } end
    if #farmBossChoices == 0 then farmBossChoices = { "—" } end
end

local function applyFarmTargetSelection()
    if S.farmTargetsSilent then return end
    local sel = {}
    local function collect(dd, nameMap)
        if not dd then return end
        local ok, v = pcall(function()
            if type(dd.GetValue) == "function" then return dd:GetValue() end
            return dd.Value
        end)
        if ok and type(v) == "table" then
            for label in pairs(v) do
                local nm = nameMap[tostring(label)]
                if nm and ROWS[nm] then sel[nm] = true end
            end
        end
    end
    collect(ui.farmMobsDropdown, FARM_MOB_NAMES)
    collect(ui.farmBossesDropdown, FARM_BOSS_NAMES)
    S.bounty.autoSet = false
    S.selected = sel
    releaseMotion()
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    if next(S.selected) == nil then
        if S.running then setRunning(false); pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end) end
        S.selectedTarget = nil
        S.status = "Select a target"
        S.reason = ""
    else
        resetFarmProgress()
        if not S.selectedTarget or not S.selected[S.selectedTarget] then S.selectedTarget = nil end
        S.status = S.running and "Searching target" or "Ready"
        S.reason = ""
    end
    pcall(updateLabels)
end

local FarmBox = UI:ControlBox(FarmTab, "Left", "Auto Farm", "crosshair")
ui.farmMobsDropdown = FarmBox:AddDropdown("FarmMobs", {
    Text = "Mobs",
    Values = farmMobChoices,
    Multi = true,
    Searchable = true,
    Callback = function() applyFarmTargetSelection() end,
})
ui.farmBossesDropdown = FarmBox:AddDropdown("FarmBosses", {
    Text = "Bosses",
    Values = farmBossChoices,
    Multi = true,
    Searchable = true,
    Callback = function() applyFarmTargetSelection() end,
})
ui.farmToggle = FarmBox:AddToggle("FarmEnabled", {
    Text = "Auto Farm",
    Default = false,
    Callback = function(v) if setRunning then setRunning(v) end end,
})
ui.typeDropdown = FarmBox:AddDropdown("FarmMode", {
    Text = "TP Mode",
    Values = { "Behind", "In front", "Above", "Orbit" },
    Default = 1,
    Callback = function(v) S.farmType = tostring(v or "Behind") end,
})
ui.distanceSlider = FarmBox:AddSlider("Distance", {
    Text = "Distance",
    Default = 6, Min = 1, Max = 30, Rounding = 0,
    Callback = function(v) S.distance = tonumber(v) or 6 end,
})
ui.heightSlider = FarmBox:AddSlider("Height", {
    Text = "Height",
    Default = 0, Min = 0, Max = 30, Rounding = 0,
    Callback = function(v) S.height = tonumber(v) or 0 end,
})
ui.orbitSlider = FarmBox:AddSlider("OrbitSpeed", {
    Text = "Orbit speed",
    Default = 90, Min = 10, Max = 360, Rounding = 0, Suffix = "°/s",
    Callback = function(v) S.orbitSpeed = tonumber(v) or 90 end,
})
ui.m1Toggle = FarmBox:AddToggle("AutoM1", {
    Text = "Auto Attack (M1)",
    Default = true,
    Callback = function(v) setAutoM1(v, "m1") end,
})
ui.travelToggle = FarmBox:AddToggle("AutoTravel", {
    Text = "Auto Travel",
    Default = true,
    Callback = function(v) S.autoTravel = v == true end,
})
ui.worldBossToggle = FarmBox:AddToggle("AutoWorldBoss", {
    Text = "Auto World Boss",
    Default = false,
    Callback = function(v)
        if S.worldboss.silent then return end
        RX["setWorldBossAuto"](v == true)
    end,
})
ui.voidToggle = FarmBox:AddToggle("AutoVoidPortal", {
    Text = "Auto Void Portal",
    Default = false,
    Callback = function(v)
        if S.voidp.silent then return end
        RX["setVoidAuto"](v == true)
    end,
})
RX["accAddPreset"](FarmBox, "farm", "Farm Accessory Preset")
RX["accAddPreset"](FarmBox, "worldboss", "World Boss Accessory Preset")
RX["accAddPreset"](FarmBox, "void", "Void Portal Accessory Preset")

local WeaponBox = UI:ControlBox(FarmTab, "Left", "Weapons & Skills", "swords")
ui.weaponDropdown = WeaponBox:AddDropdown("WeaponSelect", {
    Text = "Weapon",
    Values = { "—" },
    Default = 1,
    Searchable = true,
    Callback = function(v)
        if S.weapon.silent then return end
        local nm = tostring(v or "")
        if nm ~= "" and nm ~= "—" then equipWeapon(nm) end
    end,
})
WeaponBox:AddButton({
    Text = "Refresh",
    Func = function()
        refreshWeapons()
        S.weapon.message = "refreshed"
        refreshSkills()
        task.delay(1.6, function()
            if S.weapon.message == "refreshed" then
                S.weapon.message = ""
                pcall(refreshSkills)
            end
        end)
    end,
})
ui.skillsDropdown = WeaponBox:AddDropdown("SkillSelect", {
    Text = "Skills",
    Values = { "—" },
    Default = 1,
    Multi = true,
    Searchable = true,
    Callback = function(v)
        S.weapon.selected = {}
        if type(v) == "table" then
            for nm in pairs(v) do S.weapon.selected[tostring(nm)] = true end
        end
        S.weapon.next = 0
        if not S.weapon.sysSet and S.weapon.current ~= "" then
            local copy = {}
            for nm in pairs(S.weapon.selected) do
                if nm ~= "—" then copy[nm] = true end
            end
            S.weapon.pick[S.weapon.current] = copy
        end
    end,
})
ui.weaponAutoSkills = WeaponBox:AddToggle("AutoSkills", {
    Text = "Auto Skills",
    Default = false,
    Callback = function(v)
        S.weapon.auto = v == true
        S.weapon.next = 0
        S.weapon.message = S.weapon.auto and "auto skills" or ""
    end,
})

--// Farm status (somente leitura; atualizado em updateLabels)
local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "kills", Label = "Kills", Value = "0" },
        { Key = "goldh", Label = "Gold/h", Value = "—" },
        { Key = "selected", Label = "Selected", Value = "0" },
    },
})
ui.farmTargetRow = UI.Row(FarmStatus, { Label = "Target", Value = "—" })
ui.farmStateRow = UI.Row(FarmStatus, { Label = "State", Right = "Badge", Value = "Idle", Tone = "Neutral" })
ui.worldBossRow = UI.Row(FarmStatus, { Label = "World Boss", Value = "—" })
ui.voidRow = UI.Row(FarmStatus, { Label = "Void Portal", Value = "—" })
ui.weaponSkillsRow = UI.Row(FarmStatus, { Label = "Skills", Value = "0", Last = true })
end

--// ===================== BOUNTIES TAB =====================
do
local BountyTab = Window:AddTab("Bounties", "scroll")
local BountyBox = UI:ControlBox(BountyTab, "Left", "Bounties", "scroll")
ui.bountyToggle = BountyBox:AddToggle("AutoBounty", {
    Text = "Auto Bounties",
    Default = false,
    Callback = function(v)
        if S.bounty.silent then return end
        setBountyAuto(v)
    end,
})
RX["accAddPreset"](BountyBox, "bounty")
local bountyKeys = {}
for _, b in ipairs(BOUNTIES) do bountyKeys[#bountyKeys + 1] = tostring(b.Key or b.Mob) end
ui.bountyDropdown = BountyBox:AddDropdown("BountyFarm", {
    Text = "Bounties to farm",
    Values = bountyKeys,
    Default = 1,
    Multi = true,
    Searchable = true,
    Callback = function(v)
        S.bounty.set = {}
        if type(v) == "table" then
            for k in pairs(v) do S.bounty.set[tostring(k)] = true end
        end
        S.bounty.next = 0
    end,
})
-- default: every bounty enabled (the highest gold offer among the checked ones is taken)
do
    local all = {}
    for _, k in ipairs(bountyKeys) do all[tostring(k)] = true end
    S.bounty.set = all
    pcall(function() ui.bountyDropdown:SetValue(all) end)
end
BountyBox:AddButton({
    Text = "Refresh",
    Func = function()
        S.bounty.next = 0
        local ok, b = inv(Remotes.BountyRequest, "Get")
        if ok and type(b) == "table" then
            S.bounty.data = b
            S.bounty.next = os.clock() + 2.5
        end
    end,
})

local BountyStatus = UI:StatusBox(BountyTab, "Right", "Status", "activity")
ui.bountyCard = UI.ProgressCard(BountyStatus, { Title = "Active", Right = "—", Progress = 0 })
ui.bountyOffersCaption = UI.Caption(BountyStatus, "Offers")
ui.bountyOffers = UI.ValueList(BountyStatus, { Empty = "No offers" })
ui.bountyFooter = UI.Footer(BountyStatus, {
    Items = {
        { Icon = "check", Text = "Completed: —" },
        { Icon = "clock", Text = "New offer in: —" },
    },
})
end

--// ===================== PROGRESS TAB =====================
local ProgTab = Window:AddTab("Progress", "bar-chart-3")

-- Traits
local traitConfigOK, TraitConfig = pcall(function() return require(Modules:WaitForChild("TraitConfig")) end)
local TRAIT_LABELS, TRAIT_ID_BY_LABEL, TRAIT_IDS = {}, {}, {}
do
if traitConfigOK and type(TraitConfig) == "table" and type(TraitConfig.TRAITS) == "table" then
    for _, t in ipairs(TraitConfig.TRAITS) do
        local id = t.Id or t.id or t.Name or t.Key
        if id then
            local label = tostring(t.DisplayName or t.Title or t.Name or id)
            if not TRAIT_ID_BY_LABEL[label] then
                TRAIT_ID_BY_LABEL[label] = tostring(id)
                TRAIT_LABELS[#TRAIT_LABELS + 1] = label
                TRAIT_IDS[#TRAIT_IDS + 1] = tostring(id)
            end
        end
    end
end
if #TRAIT_LABELS == 0 then
    TRAIT_LABELS = { "Gilded", "Prospector", "Midas" }
    for _, l in ipairs(TRAIT_LABELS) do TRAIT_ID_BY_LABEL[l] = l end
end

local TraitsBox = UI:ControlBox(ProgTab, "Left", "Traits", "bar-chart-3")
ui.traitSlotDropdown = TraitsBox:AddDropdown("TraitSlot", {
    Text = "Item",
    Values = { "—" },
    Default = 1,
    Searchable = true,
    Callback = function(v)
        if S.trait.silent then return end
        S.trait.target = tostring(v or "")
        S.trait.next = 0
    end,
})
ui.traitKeepDropdown = TraitsBox:AddDropdown("TraitKeep", {
    Text = "Keep Traits",
    Values = TRAIT_LABELS,
    Default = 1,
    Multi = true,
    Searchable = true,
    Callback = function(v)
        S.trait.keep = {}
        if type(v) == "table" then
            for label in pairs(v) do
                local id = TRAIT_ID_BY_LABEL[tostring(label)]
                if id then S.trait.keep[id] = true end
            end
        end
    end,
})
-- no keep filter until the user picks one (empty filter would discard every roll)
do
    if ui.traitKeepDropdown then
        pcall(function() ui.traitKeepDropdown:SetValue({}) end)
    end
end
ui.traitAutoToggle = TraitsBox:AddToggle("TraitAuto", {
    Text = "Auto Reroll",
    Default = false,
    Callback = function(v) S.trait.auto = v == true; S.trait.next = 0; S.trait.lastTp = 0 end,
})
ui.traitRoutineToggle = TraitsBox:AddToggle("TraitFarmRoutine", {
    Text = "Trait Farm Routine",
    Default = false,
    Tooltip = "Relic Farm on the crystal relics with Bounties + World Boss, rerolls at the altar when enough crystals are saved",
    Callback = function(v)
        local f = RX and RX["setTraitRoutine"]
        if f then f(v == true) end
    end,
})
ui.traitBatchSlider = TraitsBox:AddSlider("TraitFarmBatch", {
    Text = "Reroll at crystals",
    Default = 5,
    Min = 1,
    Max = 30,
    Rounding = 0,
    Callback = function(v) S.trait.batch = math.max(1, math.floor(tonumber(v) or 5)) end,
})
TraitsBox:AddButton({
    Text = "Reroll Once",
    Func = function()
        task.spawn(function()
            if not traitAtAltar(false) then
                if not workspace:FindFirstChild("Interactables") or not (workspace.Interactables:FindFirstChild("Trait Altar") and workspace.Interactables["Trait Altar"]:FindFirstChildWhichIsA("BasePart", true)) then
                    fire(Remotes.RequestTeleport, "Red Valley")
                    S.trait.message = "traveling to Red Valley"
                    local t0 = os.clock()
                    while os.clock() - t0 < 10 and S.alive do
                        task.wait(0.3)
                        if traitAtAltar(false) then break end
                    end
                end
                local t0 = os.clock()
                while os.clock() - t0 < 4 and S.alive and not traitAtAltar(false) do
                    task.wait(0.25)
                end
            end
            if traitAtAltar(false) then
                traitRerollOnce()
            else
                S.trait.message = "could not reach the Trait Altar"
            end
            S.trait.next = 0
        end)
    end,
})

-- Races
local RacesBox = UI:ControlBox(ProgTab, "Left", "Races", "crown")
ui.raceDropdown = RacesBox:AddDropdown("RaceTarget", {
    Text = "Target Races",
    Values = { "—" },
    Default = 1,
    Multi = true,
    Searchable = true,
    Callback = function(v)
        S.race.targets = {}
        S.race.target = ""
        if type(v) == "table" then
            for nm in pairs(v) do S.race.targets[tostring(nm)] = true end
        end
        for _, nm in ipairs(S.race.list) do
            if S.race.targets[nm] then
                S.race.target = nm
                break
            end
        end
        S.race.next = 0
    end,
})
ui.raceAutoToggle = RacesBox:AddToggle("RaceAuto", {
    Text = "Auto Roll",
    Default = false,
    Callback = function(v) S.race.auto = v == true; S.race.next = 0 end,
})
RacesBox:AddButton({
    Text = "Change Race",
    Func = function()
        if S.race.target == "" or S.race.target == "—" then return end
        local ok, res, err = inv(Remotes.RequestRaceChange, S.race.target)
        S.race.message = ok and ("change: " .. tostring(res) .. (err and (" / " .. tostring(err)) or "")) or "failed"
    end,
})

--// Progress status (somente leitura)
local ProgStatus = UI:StatusBox(ProgTab, "Right", "Status", "activity")
ui.traitsCaption = UI.Caption(ProgStatus, "Traits")
ui.traitCrystalsRow = UI.Row(ProgStatus, { Label = "Crystals", Value = "0" })
ui.traitGoldRow = UI.Row(ProgStatus, { Label = "Gold", Value = "0", Tone = "Gold" })
ui.traitPityRow = UI.Row(ProgStatus, { Label = "Pity", Right = "Chips" })
ui.traitRoutineRow = UI.Row(ProgStatus, { Label = "Trait Farm", Value = "off" })
ui.raceCaption = UI.Caption(ProgStatus, "Race")
ui.raceBadge = UI.Row(ProgStatus, { Label = "State", Right = "Badge", Value = "idle", Tone = "Neutral", Last = true })
end

--// ===================== RELICS TAB =====================
do
local RelicTab = Window:AddTab("Relics", "skull")

local RelicBox = UI:ControlBox(RelicTab, "Left", "Relic Farm", "skull")
ui.relicToggle = RelicBox:AddToggle("RelicFarmAuto", {
    Text = "Auto Relic Farm",
    Default = false,
    Callback = function(v)
        if S.relicFarm.silent then return end
        if setRelicFarm then setRelicFarm(v == true) end
    end,
})
RX["accAddPreset"](RelicBox, "relic")
ui.relicUpgradeDropdown = RelicBox:AddDropdown("RelicUpgrade", {
    Text = "Upgrade",
    Values = { "I", "II", "III" },
    Default = 3,
    Callback = function(v)
        local map = { I = 1, II = 2, III = 3 }
        S.relicFarm.upgradeTier = map[tostring(v)] or 3
        S.relicFarm.upgrade = S.relicFarm.upgradeTier > 1
        S.relicFarm.next = 0
    end,
})
ui.relicBountiesToggle = RelicBox:AddToggle("RelicBounties", {
    Text = "Bounties",
    Default = true,
    Callback = function(v)
        local on = v == true
        S.relicFarm.useBounties = on
        if on then
            -- Bounties checked -> no mob target (the dropdown stays empty)
            S.relicFarm.target = ""
            S.relicFarm.targets = {}
            pcall(function() if ui.relicTargetDropdown then ui.relicTargetDropdown:SetValue({}) end end)
        end
        S.relicFarm.next = 0
    end,
})
local relicChoices = {}
if #RELIC_IDS > 0 then
    for _, id in ipairs(RELIC_IDS) do relicChoices[#relicChoices + 1] = id end
end
if #relicChoices == 0 then relicChoices = { "—" } end
ui.relicSelect = RelicBox:AddDropdown("RelicPick", {
    Text = "Relics",
    Values = relicChoices,
    Multi = true,
    Searchable = true,
    Callback = function(v)
        S.relicFarm.selected = {}
        if type(v) == "table" then
            for k in pairs(v) do S.relicFarm.selected[tostring(k)] = true end
        end
        S.relicFarm.cursor = 0
        S.relicFarm.next = 0
    end,
})
RX.targetName = {}
RX.targetLabel = {}
local relicTargets = {}
do
    local seen = {}
    local function addTarget(name, level)
        name = tostring(name or "")
        if name == "" or seen[name] then return end
        seen[name] = true
        local lvl = tonumber(level) or 0
        local label = name
        if lvl > 0 then label = name .. " · Lv. " .. tostring(math.floor(lvl)) end
        relicTargets[#relicTargets + 1] = label
        RX.targetName[label] = name
        RX.targetLabel[name] = label
    end
    for _, m in ipairs(MOBS or {}) do addTarget(m.name, m.level) end
    for _, b in ipairs(BOSSES or {}) do addTarget(b.name, b.level) end
    if #relicTargets == 0 then relicTargets = { "—" } end
end
ui.relicTargetDropdown = RelicBox:AddDropdown("RelicTarget", {
    Text = "Farm Targets",
    Values = relicTargets,
    Searchable = true,
    Multi = true,
    Callback = function(v)
        -- several mobs/bosses can be picked: the farm alternates between them (same engine
        -- as the multi-target Auto Farm)
        local names = {}
        if type(v) == "table" then
            for label, on in pairs(v) do
                if on and label ~= "—" then names[#names + 1] = RX.targetName[label] or label end
            end
        elseif v ~= nil and tostring(v) ~= "" and tostring(v) ~= "—" then
            names[1] = RX.targetName[tostring(v)] or tostring(v)
        end
        table.sort(names)
        S.relicFarm.targets = names
        S.relicFarm.target = names[1] or ""
        if #names > 0 then
            -- picking a mob target turns Bounties off
            S.relicFarm.useBounties = false
            pcall(function() if ui.relicBountiesToggle then ui.relicBountiesToggle:SetValue(false) end end)
        end
        S.relicFarm.next = 0
    end,
})

local function relicVoidRefresh()
    local ok, d = inv(Remotes.VoidDealerRequest, "Get")
    if ok and type(d) == "table" then
        S.relic.data = d
        S.relic.next = 0
        S.relicFarm.next = 0
    end
end
local function relicVoidOpen()
    local ok, d = inv(Remotes.VoidDealerRequest, "Get")
    if not (ok and type(d) == "table") then return end
    local opened = 0
    for _, r in ipairs(d.Relics or {}) do
        local name = r.Item or r.Name
        local prog, need = tonumber(r.Progress) or 0, tonumber(r.Need or r.Required or r.Max or r.Points)
        local ready = r.Ready == true or (need and prog >= need)
        if name and ready then
            local okO = inv(Remotes.VoidDealerRequest, "Open", name)
            if okO then opened += 1 end
        end
    end
    S.relic.message = "opened " .. opened .. " relic(s)"
end
RelicBox:AddButton({ Text = "Open Relics", Func = relicVoidOpen })

--// Relics status: Status Relic (card/rows) + Status Void (stock + Refresh)
local RelicStatus = UI:StatusBox(RelicTab, "Right", "Status Relic", "activity")
ui.relicCard = UI.ProgressCard(RelicStatus, { Title = "Relic", Right = "—", Progress = 0 })
ui.relicActiveRow = UI.Row(RelicStatus, { Label = "Active", Value = "—" })
ui.relicOpenedRow = UI.Row(RelicStatus, { Label = "Opened", Value = "0" })
ui.relicStatusRow = UI.Row(RelicStatus, { Label = "Status", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.relicTracesRow = UI.Row(RelicStatus, { Label = "Traces", Value = "—", Tone = "Gold", Last = true })

local VoidStatus = UI:StatusBox(RelicTab, "Right", "Status Void", "activity")
ui.relicStockList = UI.ValueList(VoidStatus, { Empty = "No stock" })
ui.relicRefreshBtn = UI.ButtonRow(VoidStatus, { { Text = "Refresh", Func = relicVoidRefresh } })
end

--// ===================== BOSS RUSH TAB =====================
function RX.merchantInfo(mname)
    local ok, info = inv(Remotes.Merchant.GetMerchantInfo, mname)
    if ok and type(info) == "table" and type(info.Items) == "table" then return info end
    return nil
end

function RX.merchantItemNames(info)
    local names = {}
    for _, it in ipairs((info and info.Items) or {}) do
        local nm = tostring(it.Item or it.Name or "")
        if nm ~= "" then names[#names + 1] = nm end
    end
    return names
end

function RX.merchantSelectAll(names)
    local all = {}
    for _, nm in ipairs(names) do all[nm] = true end
    return all
end

-- estoque do merchant como chips de status: "Item  preco/owned"
function RX.merchantStockChips(info)
    local chips = {}
    for _, it in ipairs((info and info.Items) or {}) do
        local nm = tostring(it.Item or it.Name or "")
        if nm ~= "" then
            local parts = {}
            for _, r in ipairs(it.Requirements or {}) do
                local rn = tostring(r[1] or r.Name or r.Item or "")
                local need = tonumber(r[2] or r.Amount or r.Count) or 0
                if rn ~= "" and need > 0 then parts[#parts + 1] = fmtNum(need) .. " " .. rn end
            end
            chips[#chips + 1] = {
                Text = nm,
                Value = it.Owned and "owned" or (parts[1] or "—"),
                Tone = it.Owned and "Muted" or "Gold",
            }
        end
    end
    return chips
end

do
local RushTab = Window:AddTab("Rush", "swords")

local RushBox = UI:ControlBox(RushTab, "Left", "Boss Rush", "swords")
ui.rushToggle = RushBox:AddToggle("RushAuto", {
    Text = "Auto Boss Rush",
    Default = false,
    Callback = function(v)
        if S.rush.silent then return end
        if setRushAuto then setRushAuto(v == true) end
    end,
})
RX["accAddPreset"](RushBox, "rush")
ui.rushCraftToggle = RushBox:AddToggle("RushCraftKey", {
    Text = "Craft Key",
    Default = true,
    Callback = function(v) S.rush.craftKey = v == true end,
})
ui.rushDiffDropdown = RushBox:AddDropdown("RushDifficulty", {
    Text = "Difficulty",
    Values = RX.diffs,
    Default = 1,
    Callback = function(v) S.rush.difficulty = tostring(v or "Easy") end,
})

local RushUpBox = UI:ControlBox(RushTab, "Left", "Upgrades", "swords")
local rushUpgNames = {}
for _, u in ipairs(RX.upg) do rushUpgNames[#rushUpgNames + 1] = u.name end
ui.rushUpSelect = RushUpBox:AddDropdown("RushUpPick", {
    Text = "Upgrades",
    Values = rushUpgNames,
    Multi = true,
    Callback = function(v)
        S.rush.upSel = {}
        if type(v) == "table" then
            for k in pairs(v) do S.rush.upSel[tostring(k)] = true end
        end
        S.rush.upNext = 0
    end,
})
ui.rushUpAuto = RushUpBox:AddToggle("RushUpAuto", {
    Text = "Auto Upgrade",
    Default = false,
    Callback = function(v)
        S.rush.upAuto = v == true
        S.rush.upNext = 0
    end,
})
do
    S.rush.upSel = {}
    for _, u in ipairs(RX.upg) do S.rush.upSel[u.name] = true end
    pcall(function() ui.rushUpSelect:SetValue(S.rush.upSel) end)
end

local RushMerchBox = UI:ControlBox(RushTab, "Left", "Merchant", "scroll")
ui.rushMerchToggle = RushMerchBox:AddToggle("RushMerchantAuto", {
    Text = "Auto Buy",
    Default = false,
    Callback = function(v)
        S.rush.mAuto = v == true
        S.rush.mNext = 0
    end,
})
local rushMerchInit = RX.merchantInfo("Rush Merchant")
local rushMerchNames = RX.merchantItemNames(rushMerchInit)
if #rushMerchNames == 0 then rushMerchNames = { "—" } end
ui.rushMerchSelect = RushMerchBox:AddDropdown("RushMerchantPick", {
    Text = "Items",
    Values = rushMerchNames,
    Multi = true,
    Callback = function(v)
        S.rush.mSel = {}
        if type(v) == "table" then
            for k in pairs(v) do S.rush.mSel[tostring(k)] = true end
        end
        S.rush.mNext = 0
    end,
})
do
    S.rush.mSel = RX.merchantSelectAll(rushMerchNames)
    pcall(function() ui.rushMerchSelect:SetValue(S.rush.mSel) end)
end

--// Rush status (duas caixas: corrida | loja)
local RushStatus = UI:StatusBox(RushTab, "Right", "Status · Boss Rush", "activity")
ui.rushTiles = UI.Tiles(RushStatus, {
    Columns = 4,
    Items = {
        { Key = "wave", Label = "Wave", Value = "—" },
        { Key = "keys", Label = "Keys", Value = "0" },
        { Key = "coins", Label = "Coins", Value = "0", Tone = "Gold" },
        { Key = "clears", Label = "Clears", Value = "0" },
    },
})
ui.rushUpCaption = UI.Caption(RushStatus, "Upgrades")
ui.rushUpChips = UI.Chips(RushStatus, { Empty = "—" })
ui.rushBestRow = UI.Row(RushStatus, { Label = "Best", Value = "0" })
ui.rushStatusRow = UI.Row(RushStatus, { Label = "Status", Value = "—" })
ui.rushLastRow = UI.Row(RushStatus, { Label = "Last", Value = "—", Last = true })

end

--// ===================== DUNGEON TAB =====================
do
local DungeonTab = Window:AddTab("Dungeon", "crown")

local DungeonBox = UI:ControlBox(DungeonTab, "Left", "Dungeon", "crown")
ui.dungeonToggle = DungeonBox:AddToggle("DungeonAuto", {
    Text = "Auto Dungeon",
    Default = false,
    Callback = function(v)
        if S.dungeon.silent then return end
        if setDungeonAuto then setDungeonAuto(v == true) end
    end,
})
RX["accAddPreset"](DungeonBox, "dungeon")
ui.dungeonCraftToggle = DungeonBox:AddToggle("DungeonCraftKey", {
    Text = "Craft Key",
    Default = true,
    Callback = function(v) S.dungeon.craftKey = v == true end,
})

local DungeonMerchBox = UI:ControlBox(DungeonTab, "Left", "Dungeon Merchant", "scroll")
ui.dungeonMerchToggle = DungeonMerchBox:AddToggle("DungeonMerchantAuto", {
    Text = "Auto Buy",
    Default = false,
    Callback = function(v)
        S.dungeon.mAuto = v == true
        S.dungeon.mNext = 0
    end,
})
local dungeonMerchInit = RX.merchantInfo("Dungeon Merchant")
local dungeonMerchNames = RX.merchantItemNames(dungeonMerchInit)
if #dungeonMerchNames == 0 then dungeonMerchNames = { "—" } end
ui.dungeonMerchSelect = DungeonMerchBox:AddDropdown("DungeonMerchantPick", {
    Text = "Items",
    Values = dungeonMerchNames,
    Multi = true,
    Searchable = true,
    Callback = function(v)
        S.dungeon.mSel = {}
        if type(v) == "table" then
            for k in pairs(v) do S.dungeon.mSel[tostring(k)] = true end
        end
        S.dungeon.mNext = 0
    end,
})
do
    S.dungeon.mSel = RX.merchantSelectAll(dungeonMerchNames)
    pcall(function() ui.dungeonMerchSelect:SetValue(S.dungeon.mSel) end)
end

local DungeonStatus = UI:StatusBox(DungeonTab, "Right", "Status", "activity")
ui.dungeonCaption = UI.Caption(DungeonStatus, "Dungeon")
ui.dungeonTiles = UI.Tiles(DungeonStatus, {
    Columns = 4,
    Items = {
        { Key = "wave", Label = "Wave", Value = "—" },
        { Key = "keys", Label = "Keys", Value = "0" },
        { Key = "runs", Label = "Runs", Value = "0" },
        { Key = "best", Label = "Best", Value = "0" },
    },
})
ui.dungeonStatusRow = UI.Row(DungeonStatus, { Label = "Status", Value = "—" })
ui.dungeonLastRow = UI.Row(DungeonStatus, { Label = "Last", Value = "—", Last = true })

end

--// ===================== FISHING TAB =====================
do
local FishTab = Window:AddTab("Fishing", "fish")
local FishBox = UI:ControlBox(FishTab, "Left", "Fishing", "fish")
ui.fishAutoToggle = FishBox:AddToggle("FishAuto", {
    Text = "Auto Fish",
    Default = false,
    Callback = function(v)
        if S.fish.silent then return end
        S.fish.auto = v == true
        S.fish.next = 0
        S.fish.lastTp = 0
        S.fish.phase = "idle"
        S.fish.message = ""
        if S.fish.auto then
            -- fishing teleports the character away: stop the mob farm so both do not fight
            if S.relicFarm.auto and setRelicFarm then
                setRelicFarm(false)
                pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
            end
            if S.rush.auto and setRushAuto then
                setRushAuto(false)
                pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(false) end end)
            end
            if S.dungeon.auto and setDungeonAuto then
                setDungeonAuto(false)
                pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(false) end end)
            end
            if S.running then
                setRunning(false)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
            end
        end
    end,
})
RX["accAddPreset"](FishBox, "fish")
ui.fishSellToggle = FishBox:AddToggle("FishAutoSell", {
    Text = "Auto Sell Fish",
    Default = true,
    Callback = function(v) S.fish.sell = v == true end,
})
ui.fishLimitSlider = FishBox:AddSlider("FishSellAt", {
    Text = "Sell At",
    Default = 100,
    Min = 10,
    Max = 200,
    Rounding = 0,
    Callback = function(v) S.fish.limit = tonumber(v) or 100 end,
})
FishBox:AddButton({
    Text = "Sell Now",
    Func = function()
        task.spawn(function()
            local ok, err = pcall(fishSellNowFn)
            if not ok then S.fish.message = "sell failed: " .. tostring(err):sub(1, 50) end
        end)
    end,
})

local FishStatus = UI:StatusBox(FishTab, "Right", "Status", "activity")
ui.fishBagCard = UI.ProgressCard(FishStatus, { Title = "Fish in bag", Right = "—", Progress = 0 })
ui.fishSoldRow = UI.Row(FishStatus, { Label = "Sold", Value = "0" })
ui.fishStatusRow = UI.Row(FishStatus, { Label = "Status", Value = "—", Last = true })
end

--// ===================== COLLECT TAB =====================
RX.collectCfg = {
    order = { "Mushroom", "Apple", "Desert Spices", "Spicy Fruit", "Frozen Flower", "Ancient Ice", "Rose" },
    items = {
        ["Mushroom"]      = { island = "Mushroom Village", obj = "Mushroom", action = "Collect" },
        ["Apple"]         = { island = "Mushroom Village", obj = "Apple", action = "Collect" },
        ["Desert Spices"] = { island = "Red Valley", obj = "Desert Spices", action = "Collect", pathHas = "CactusFlower" },
        ["Spicy Fruit"]   = { island = "Skull Island", obj = "Spicy Fruit", action = "Collect" },
        ["Frozen Flower"] = { island = "Snow Peaks", obj = "Frozen Flower", action = "Collect" },
        ["Ancient Ice"]   = { island = "Snow Peaks", obj = "Ancient Ice", action = "Mine" },
        ["Rose"]          = { island = "Sky Island", obj = "Rose", action = "Collect" },
    },
    maps = {
        { Name = "Mushroom Village", Value = "Mushroom" },
        { Name = "Mushroom Village", Value = "Apple" },
        { Name = "Red Valley", Value = "Desert Spices" },
        { Name = "Skull Island", Value = "Spicy Fruit" },
        { Name = "Snow Peaks", Value = "Frozen Flower" },
        { Name = "Snow Peaks", Value = "Ancient Ice" },
        { Name = "Sky Island", Value = "Rose" },
    },
}
do
    local CollectTab = Window:AddTab("Collect", "leaf")
    local CollectBox = UI:ControlBox(CollectTab, "Left", "Collect", "leaf")
    ui.collectToggle = CollectBox:AddToggle("CollectAuto", {
        Text = "Auto Collect",
        Default = false,
        Callback = function(v)
            if S.collect.silent then return end
            RX.setCollectAuto(v == true)
        end,
    })
    RX["accAddPreset"](CollectBox, "collect")
    local collectChoices = {}
    for _, k in ipairs(RX.collectCfg.order) do collectChoices[#collectChoices + 1] = k end
    ui.collectItems = CollectBox:AddDropdown("CollectItems", {
        Text = "Items",
        Values = collectChoices,
        Multi = true,
        Searchable = true,
        Callback = function(v)
            if S.collect.silent then return end
            S.collect.set = {}
            if type(v) == "table" then
                for k in pairs(v) do
                    if RX.collectCfg.items[tostring(k)] then S.collect.set[tostring(k)] = true end
                end
            end
            S.collect.next = 0
            S.collect.keyCount = 0
            if S.collect.auto then
                S.collect.currentKey = nil
                S.collect.pending = nil
            end
        end,
    })
    do
        local all = {}
        for _, k in ipairs(RX.collectCfg.order) do all[k] = true end
        S.collect.set = all
        S.collect.silent = true
        pcall(function() ui.collectItems:SetValue(all) end)
        S.collect.silent = false
    end
    CollectBox:AddButton({
        Text = "Refresh",
        Func = function()
            S.collect.nodes = 0
            S.collect.next = 0
            S.collect.pending = nil
            S.collect.lastTp = -100
            pcall(RX.collectUpdateStatus)
        end,
    })

    local CollectStatus = UI:StatusBox(CollectTab, "Right", "Status", "activity")
    ui.collectStatusBox = CollectStatus
    pcall(function() CollectStatus:SetPoppedOut(false) end)
    ui.collectTiles = UI.Tiles(CollectStatus, {
        Columns = 2,
        Items = {
            { Key = "collected", Label = "Collected", Value = "0" },
            { Key = "nodes", Label = "Nodes", Value = "0" },
        },
    })
    ui.collectItemRow = UI.Row(CollectStatus, { Label = "Item", Value = "—" })
    ui.collectMapRow = UI.Row(CollectStatus, { Label = "Map", Value = "—" })
    ui.collectStateRow = UI.Row(CollectStatus, { Label = "Status", Right = "Badge", Value = "Idle", Tone = "Neutral" })
    ui.collectMapCaption = UI.Caption(CollectStatus, "Maps")
    ui.collectMapList = UI.ValueList(CollectStatus, { Empty = "No items" })
    pcall(function() ui.collectMapList:SetItems(RX.collectCfg.maps) end)
end

--// ===================== QUESTS TAB =====================
do
    local QuestsTab = Window:AddTab("Quests", "list-checks")
    local QuestsBox = UI:ControlBox(QuestsTab, "Left", "Quests", "list-checks")
    ui.questsAutoToggle = QuestsBox:AddToggle("QuestsAutoComplete", {
        Text = "Auto Complete",
        Default = false,
        Callback = function(v)
            if S.quests.silent then return end
            RX.setQuestsAuto(v == true)
        end,
    })
    RX["accAddPreset"](QuestsBox, "quests")
    ui.questsSelect = QuestsBox:AddDropdown("QuestsSelect", {
        Text = "Select Quests",
        Values = {},
        Multi = true,
        Searchable = true,
        Callback = function(v)
            local Q = S.quests
            if Q.dropdownSilent then return end
            local map = Q.keyByLabel or {}
            local picked = {}
            if type(v) == "table" then
                for label, on in pairs(v) do
                    if on == true or (on ~= false and type(label) ~= "number") then
                        local key = map[tostring(label)]
                        if key then picked[key] = true end
                    end
                end
            end
            local sel = {}
            for key in pairs(Q.selected or {}) do sel[key] = false end
            for _, t in ipairs(Q.tasks or {}) do
                local key = tostring(t.sys) .. ":" .. tostring(t.id)
                sel[key] = picked[key] == true
            end
            -- config autoload (a config saved before the quest line existed) must not untick it
            if os.clock() < (RX["pathGuardUntil"] or 0) then
                for key, on in pairs(sel) do
                    if not on and tostring(key):sub(1, 5) == "path:" then sel[key] = true end
                end
            end
            Q.selected = sel
            if RX and RX.questsValueSig then Q.dropdownValueSig = RX.questsValueSig(sel) end
            if Q.complete then
                Q.forceFetch = true
                Q.dataNext = 0
                Q.cNext = 0
            end
            pcall(RX.questsUpdateStatus)
        end,
    })
    ui.questsRestartToggle = QuestsBox:AddToggle("QuestsAutoRestart", {
        Text = "Auto Restart (Pass)",
        Default = true,
        Callback = function(v) S.quests.restart = v == true end,
    })
    ui.chestAutoToggle = QuestsBox:AddToggle("ChestAutoOpen", {
        Text = "Auto Open Chest (Pass)",
        Default = false,
        Callback = function(v)
            if S.chest.silent then return end
            RX["setChestAuto"](v == true)
        end,
    })
    QuestsBox:AddButton({
        Text = "Refresh",
        Func = function()
            S.quests.forceFetch = true
            S.quests.cNext = 0
            S.quests.dataNext = 0
            S.quests.guildNext = 0
            pcall(function()
                RX.questsFetch()
                RX.questsSyncDropdown()
                RX.questsUpdateStatus()
            end)
        end,
    })

    local QuestStatus = UI:StatusBox(QuestsTab, "Right", "Status", "activity")
    ui.questStatusBox = QuestStatus
    pcall(function() QuestStatus:SetPoppedOut(false) end)
    ui.questAutoTiles = UI.Tiles(QuestStatus, {
        Columns = 3,
        Items = {
            { Key = "done", Label = "Done", Value = "0" },
            { Key = "claimed", Label = "Claimed", Value = "0" },
            { Key = "restarted", Label = "Restarted", Value = "0" },
        },
    })
    ui.questTaskRow = UI.Row(QuestStatus, { Label = "Task", Value = "—" })
    ui.questProgressRow = UI.Row(QuestStatus, { Label = "Progress", Value = "—" })
    ui.questStateRow = UI.Row(QuestStatus, { Label = "State", Right = "Badge", Value = "Idle", Tone = "Neutral", Last = true })
    ui.questBpCaption = UI.Caption(QuestStatus, "Battle Pass")
    ui.questBpList = UI.ValueList(QuestStatus, { Empty = "No quests" })
    ui.questGoldenCaption = UI.Caption(QuestStatus, "Golden")
    ui.questGoldenList = UI.ValueList(QuestStatus, { Empty = "No quests" })
    ui.questGuildCaption = UI.Caption(QuestStatus, "Guild")
    ui.questGuildList = UI.ValueList(QuestStatus, { Empty = "No guild quests" })
    ui.questPathCaption = UI.Caption(QuestStatus, "Paths")
    ui.questPathList = UI.ValueList(QuestStatus, { Empty = "No path quests" })
end

--// ===================== LOOT TAB =====================
-- Session loot: every inventory gain is credited to the activity that was running (see lootTick).
do
    local LootTab = Window:AddTab("Loot", "package")
    local LootBox = UI:StatusBox(LootTab, "Left", "Session", "activity")
    ui.lootBox = LootBox
    ui.lootTiles = UI.Tiles(LootBox, {
        Columns = 3,
        Items = {
            { Key = "time", Label = "Time", Value = "0m" },
            { Key = "gold", Label = "Gold", Value = "0" },
            { Key = "gph", Label = "Gold/h", Value = "0" },
        },
    })
    ui.lootRunsCaption = UI.Caption(LootBox, "Runs")
    ui.lootRunsList = UI.ValueList(LootBox, { Empty = "—" })
    ui.lootActsCaption = UI.Caption(LootBox, "By activity")
    ui.lootActsList = UI.ValueList(LootBox, { Empty = "Nothing yet" })
    ui.lootSpentCaption = UI.Caption(LootBox, "Spent")
    ui.lootSpentList = UI.ValueList(LootBox, { Empty = "Nothing spent" })
    UI.ButtonRow(LootBox, { { Text = "Reset", Func = function()
        local f = RX and RX["lootReset"]
        if f then pcall(f) end
    end } })
    local ItemsBox = UI:StatusBox(LootTab, "Right", "Items", "package")
    ui.lootItemsBox = ItemsBox
    ui.lootSections = {}
    for _, name in ipairs({ "Farm", "Bounties", "Quests", "Rush", "Dungeon", "World Boss", "Void Portal",
        "Relics", "Collect", "Fishing", "Chests", "Other" }) do
        local cap = UI.Caption(ItemsBox, name)
        local list = UI.ValueList(ItemsBox, { Empty = "—" })
        ui.lootSections[name] = { cap = cap, list = list, shown = true }
    end
end

--// ===================== TELEPORT TAB =====================
do
local TPTab = Window:AddTab("Teleport", "map-pin")
local IslandsBox = UI:ControlBox(TPTab, "Left", "Islands", "map-pin")
local islandNames = {}
for _, p in ipairs(portalList()) do islandNames[#islandNames + 1] = p.name end
if #islandNames == 0 then islandNames = { "Mushroom Village" } end
ui.islandDropdown = IslandsBox:AddDropdown("IslandSelect", {
    Text = "Island",
    Values = islandNames,
    Default = 1,
    Searchable = true,
})
IslandsBox:AddButton({
    Text = "Teleport",
    Func = function()
        local name = tostring(dropdownValue(ui.islandDropdown, islandNames[1]) or islandNames[1])
        local portals = workspace:FindFirstChild("Portals")
        local portal = portals and portals:FindFirstChild(name)
        local portalName = portal and tostring(portal:GetAttribute("PortalName") or portal.Name) or name
        fire(Remotes.RequestTeleport, portalName)
        S.islandOf["__tp"] = name
        if ui.tpStatusRow then ui.tpStatusRow:SetValue("traveling to " .. name) end
    end,
})

local NpcsBox = UI:ControlBox(TPTab, "Left", "NPCs & Stations", "map-pin")
local npcNames = {}
do
    local I = workspace:FindFirstChild("Interactables")
    if I then
        local seenNpc = {}
        for _, c in ipairs(I:GetChildren()) do
            if c.Name ~= "Merchants" and not seenNpc[c.Name] then
                seenNpc[c.Name] = true
                npcNames[#npcNames + 1] = c.Name
            end
        end
        local mer = I:FindFirstChild("Merchants")
        if mer then
            for _, c in ipairs(mer:GetChildren()) do
                local n = c.Name .. " (Merchant)"
                if not seenNpc[n] then
                    seenNpc[n] = true
                    npcNames[#npcNames + 1] = n
                end
            end
        end
    end
    table.sort(npcNames)
    if #npcNames == 0 then npcNames = { "Trait Altar" } end
end
ui.npcDropdown = NpcsBox:AddDropdown("NpcSelect", {
    Text = "NPC",
    Values = npcNames,
    Default = 1,
    Searchable = true,
})

local NPC_ISLAND_FALLBACK = {
    ["Trait Altar"] = "Red Valley",
    ["Void Dealer"] = "Neon Oasis",
    ["Void Artisan"] = "Neon Oasis",
    ["Blacksmith"] = "Red Valley",
}
local function npcPartPos(want)
    local I = workspace:FindFirstChild("Interactables")
    local function partOf(model)
        if not model then return nil end
        return model:FindFirstChildWhichIsA("BasePart", true)
    end
    if want:find(" %(Merchant%)$") then
        local name = want:gsub(" %(Merchant%)$", "")
        local mer = I and I:FindFirstChild("Merchants")
        if mer then
            for _, m in ipairs(mer:GetChildren()) do
                if m.Name == name then
                    local p = partOf(m)
                    if p then return p.Position end
                end
            end
        end
        return nil
    end
    local m = I and I:FindFirstChild(want)
    local p = partOf(m)
    if p then return p.Position end
    local E = workspace:FindFirstChild("Environment")
    if E then
        for _, isl in ipairs(E:GetChildren()) do
            local om = isl:FindFirstChild(want, true)
            local op = partOf(om)
            if op then return op.Position end
        end
    end
    return nil
end
local function islandOfNpc(want)
    local name = want:gsub(" %(Merchant%)$", "")
    local E = workspace:FindFirstChild("Environment")
    if E then
        for _, isl in ipairs(E:GetChildren()) do
            if isl:FindFirstChild(name, true) then return isl.Name end
        end
    end
    return NPC_ISLAND_FALLBACK[name]
end
local function npcPortalName(island)
    local portals = workspace:FindFirstChild("Portals")
    local p = portals and portals:FindFirstChild(island)
    if p then return tostring(p:GetAttribute("PortalName") or p.Name) end
    return island
end
local function npcTeleportTo(pos)
    local _, _, root = body()
    if not root then return false end
    local flat = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
    if flat.Magnitude < 0.5 then flat = Vector3.new(3, 0, 0) end
    flat = flat.Unit * 5
    return simpleTeleport(Vector3.new(pos.X + flat.X, pos.Y + 4, pos.Z + flat.Z), pos)
end
local function setNpcStatus(text)
    S.npcMessage = tostring(text or "")
end
local function goToNpc(want)
    want = tostring(want or "")
    if want == "" or want == "—" then return end
    local pos = npcPartPos(want)
    if pos then
        npcTeleportTo(pos)
        setNpcStatus("going to " .. want)
        return
    end
    local island = islandOfNpc(want)
    if island then
        setNpcStatus("traveling to " .. island .. " for " .. want)
        fire(Remotes.RequestTeleport, npcPortalName(island))
        local t0 = os.clock()
        while os.clock() - t0 < 12 and S.alive do
            task.wait(0.3)
            pos = npcPartPos(want)
            if pos then
                npcTeleportTo(pos)
                setNpcStatus("went to " .. want .. " (" .. island .. ")")
                return
            end
        end
        setNpcStatus(want .. " did not load on " .. island)
        return
    end
    for _, pl in ipairs(portalList()) do
        setNpcStatus("searching " .. want .. " on " .. pl.name)
        fire(Remotes.RequestTeleport, pl.portalName)
        local t0 = os.clock()
        while os.clock() - t0 < 2.5 and S.alive do
            task.wait(0.25)
            pos = npcPartPos(want)
            if pos then
                npcTeleportTo(pos)
                setNpcStatus("went to " .. want .. " (" .. pl.name .. ")")
                return
            end
        end
    end
    setNpcStatus(want .. " not found on any unlocked island")
end
goToNpcFn = goToNpc
NpcsBox:AddButton({
    Text = "Teleport",
    Func = function()
        local want = tostring(dropdownValue(ui.npcDropdown, npcNames[1]) or npcNames[1])
        task.spawn(function()
            local ok, err = pcall(goToNpc, want)
            if not ok then setNpcStatus("failed: " .. tostring(err):sub(1, 60)) end
        end)
    end,
})
end

--// ===================== PLAYER TAB =====================
do
local PlayerTab = Window:AddTab("Player", "activity")
local EspBox = UI:ControlBox(PlayerTab, "Left", "ESP & Utilities", "monitor")
ui.espMobsToggle = EspBox:AddToggle("EspMobs", {
    Text = "ESP mobs",
    Default = false,
    Callback = function(v) S.esp.mobs = v == true end,
})
ui.espBossesToggle = EspBox:AddToggle("EspBosses", {
    Text = "ESP bosses",
    Default = false,
    Callback = function(v) S.esp.bosses = v == true end,
})
ui.antiAfkToggle = EspBox:AddToggle("AntiAfk", {
    Text = "Anti-AFK",
    Default = true,
    Callback = function(v) S.antiAfk = v == true end,
})

do
    local StatBox = UI:ControlBox(PlayerTab, "Left", "Stats", "bar-chart-3")
    local MAX_STAT = 5000
    local KEYS = { Vitality = "VitalityStat", Weapon = "WeaponStat", Physical = "PhysicalStat", Magic = "MagicStat" }
    local CHOICES = { "Vitality", "Weapon", "Physical", "Magic", "None" }
    local cfg = { on = false, next = 0, order = { "Weapon", "Vitality", "None", "None" } }

    local function statRemote(name)
        local folder = Remotes:FindFirstChild("Stats")
        return folder and folder:FindFirstChild(name)
    end

    StatBox:AddToggle("AutoStats", {
        Text = "Auto Stats",
        Default = false,
        Callback = function(v)
            cfg.on = v == true
            cfg.next = 0
        end,
    })
    for i, label in ipairs({ "1st priority", "2nd priority", "3rd priority", "4th priority" }) do
        StatBox:AddDropdown("StatPriority" .. i, {
            Text = label,
            Values = CHOICES,
            Default = cfg.order[i],
            Callback = function(v)
                cfg.order[i] = tostring(v or "None")
                cfg.next = 0
            end,
        })
    end
    StatBox:AddButton({
        Text = "Reset Stats",
        Risky = true,
        DoubleClick = true,
        Func = function()
            -- resetting drops Vitality to 0: never during a Boss Rush / Dungeon run
            if S.arena.on or P:GetAttribute("InDungeon") == true
                or #RX["arenaMobList"]("rush") > 0 or #RX["arenaMobList"]("dungeon") > 0 then
                pcall(function() Library:Notify({ Title = "Stats", Description = "Finish the run before resetting", Time = 3 }) end)
                return
            end
            cfg.next = os.clock() + 1.5
            local ok = fire(statRemote("ResetStats"))
            pcall(function() Library:Notify({ Title = "Stats", Description = ok and "Stats reset" or "Reset unavailable", Time = 3 }) end)
        end,
    })

    RX["statsTick"] = function()
        if not cfg.on then return end
        local now = os.clock()
        if now < cfg.next then return end
        cfg.next = now + 0.5
        local stats = P:FindFirstChild("Stats")
        local free = stats and stats:FindFirstChild("StatPoints")
        local points = free and tonumber(free.Value) or 0
        if points <= 0 then return end
        for i = 1, 4 do
            local key = KEYS[cfg.order[i]]
            local value = key and stats:FindFirstChild(key)
            local current = value and tonumber(value.Value)
            if current and current < MAX_STAT then
                fire(statRemote("AddPoint"), key, math.min(points, MAX_STAT - current))
                cfg.next = now + 1
                return
            end
        end
    end
end

do
    local AccBox = UI:ControlBox(PlayerTab, "Left", "Accessory Presets", "shirt")
    RX["accBuildPresets"](AccBox)
end
do
    -- Max Performance (single toggle): turns off the game's own visual settings (saved on the
    -- account through Remotes.UpdateSettingsInfo, like the game's Settings menu), hides every
    -- particle/beam/trail/light/explosion, damage numbers, post effects, shadows, textures and
    -- decals, flattens materials and terrain decoration. Turning it off restores everything.
    local PerfBox = UI:ControlBox(PlayerTab, "Left", "Performance", "gauge")
    local PF = { mobFx = false, dmg = false, low = false, all = false, saved = {}, light = nil, next = 0,
        mat = {}, tex = {}, terrain = nil, snap = nil, busy = false, wantAgain = false }
    S.perf = PF
    PerfBox:AddToggle("PerfMax", {
        Text = "Max Performance",
        Default = false,
        Callback = function(v)
            local apply = PF["applyMax"]
            if apply then task.spawn(apply, v == true) end
        end,
    })

    local function gameSettings()
        return P:FindFirstChild("Stats") and P.Stats:FindFirstChild("Settings")
    end
    local function gameSetting(key)
        local st = gameSettings()
        local v = st and st:FindFirstChild(key)
        if v then return v.Value == true end
        return true
    end

    -- mob / boss effects
    local FX_CLASSES = { "ParticleEmitter", "Beam", "Trail", "Fire", "Smoke", "Sparkles", "Light", "Explosion" }
    local function isFx(d)
        for _, c in ipairs(FX_CLASSES) do
            if d:IsA(c) then return true end
        end
        return false
    end
    local function fxFolders()
        if PF.all then return { workspace } end
        local list = {}
        for _, n in ipairs({ "Mobs", "ClientMobs", "Bosses", "WorldBoss" }) do
            local f = workspace:FindFirstChild(n)
            if f then list[#list + 1] = f end
        end
        return list
    end
    -- attack effects are mostly disabled emitters fired with :Emit() bursts, which ignore
    -- Enabled: particle emitters are also made fully transparent
    local CLEAR = NumberSequence.new(1)
    local function hideFx(d)
        if d:IsA("Explosion") then
            d.Visible = false
            return
        end
        if PF.saved[d] == nil then
            PF.saved[d] = { en = d.Enabled, tr = d:IsA("ParticleEmitter") and d.Transparency or nil }
        end
        d.Enabled = false
        if d:IsA("ParticleEmitter") then d.Transparency = CLEAR end
    end
    local function sweepFx()
        for _, f in ipairs(fxFolders()) do
            for _, d in ipairs(f:GetDescendants()) do
                if isFx(d) and not d:IsA("Explosion") and (PF.saved[d] == nil or d.Enabled) then pcall(hideFx, d) end
            end
        end
    end
    local function restoreFx()
        for d, was in pairs(PF.saved) do
            if d.Parent then
                pcall(function()
                    d.Enabled = was.en
                    if was.tr then d.Transparency = was.tr end
                end)
            end
        end
        PF.saved = {}
    end
    for _, f in ipairs(fxFolders()) do
        table.insert(S.connections, f.DescendantAdded:Connect(function(d)
            if PF.mobFx and isFx(d) then task.defer(function() pcall(hideFx, d) end) end
        end))
    end

    -- damage numbers (pooled BillboardGuis named DamageNumber in PlayerGui)
    local function watchDamage(g)
        if not (g:IsA("BillboardGui") and g.Name == "DamageNumber") then return end
        if PF.dmg then g.Enabled = false end
        table.insert(S.connections, g:GetPropertyChangedSignal("Enabled"):Connect(function()
            if PF.dmg and g.Enabled then g.Enabled = false end
        end))
    end
    local pg = P:FindFirstChild("PlayerGui")
    if pg then
        for _, g in ipairs(pg:GetChildren()) do watchDamage(g) end
        table.insert(S.connections, pg.ChildAdded:Connect(watchDamage))
    end

    -- low graphics: post effects + global shadows
    local Lighting = game:GetService("Lighting")
    local function setLow(on)
        if on then
            if not PF.light then
                PF.light = { shadows = Lighting.GlobalShadows, fx = {} }
                for _, c in ipairs(Lighting:GetChildren()) do
                    if c:IsA("PostEffect") and c.Enabled and not c:IsA("BlurEffect") then
                        PF.light.fx[c] = true
                        c.Enabled = false
                    end
                end
                Lighting.GlobalShadows = false
            end
        elseif PF.light then
            for c in pairs(PF.light.fx) do
                if c.Parent then pcall(function() c.Enabled = true end) end
            end
            pcall(function() Lighting.GlobalShadows = PF.light.shadows end)
            PF.light = nil
        end
    end

    -- Max Performance extras: textures/decals hidden, flat materials, terrain decoration and water
    -- waves off. Characters are left alone (the farm checks their parts). Everything is restored.
    local function isCharacterPart(d)
        local m = d:FindFirstAncestorOfClass("Model")
        while m do
            if m:FindFirstChildOfClass("Humanoid") and game:GetService("Players"):GetPlayerFromCharacter(m) then return true end
            m = m.Parent and m.Parent:FindFirstAncestorOfClass("Model")
        end
        return false
    end
    local function flatten(d)
        if d:IsA("BasePart") and not d:IsA("Terrain") then
            if d.Material ~= Enum.Material.SmoothPlastic and PF.mat[d] == nil and not isCharacterPart(d) then
                PF.mat[d] = d.Material
                d.Material = Enum.Material.SmoothPlastic
            end
        elseif (d:IsA("Decal") or d:IsA("Texture")) and PF.tex[d] == nil and d.Transparency < 1 and not isCharacterPart(d) then
            PF.tex[d] = d.Transparency
            d.Transparency = 1
        end
    end
    local function flattenAll()
        local list = workspace:GetDescendants()
        for i, d in ipairs(list) do
            if not PF.all then return end
            pcall(flatten, d)
            if i % 3000 == 0 then task.wait() end
        end
    end
    local function unflattenAll()
        local n = 0
        for d, m in pairs(PF.mat) do
            if d.Parent then pcall(function() d.Material = m end) end
            n += 1
            if n % 3000 == 0 then task.wait() end
        end
        for d, t in pairs(PF.tex) do
            if d.Parent then pcall(function() d.Transparency = t end) end
        end
        PF.mat, PF.tex = {}, {}
    end
    local function setTerrain(on)
        local T0 = workspace.Terrain
        if on and not PF.terrain then
            PF.terrain = { deco = T0.Decoration, waves = T0.WaterWaveSize, refl = T0.WaterReflectance }
            pcall(function() T0.Decoration = false end)
            pcall(function() T0.WaterWaveSize = 0 end)
            pcall(function() T0.WaterReflectance = 0 end)
        elseif not on and PF.terrain then
            pcall(function() T0.Decoration = PF.terrain.deco end)
            pcall(function() T0.WaterWaveSize = PF.terrain.waves end)
            pcall(function() T0.WaterReflectance = PF.terrain.refl end)
            PF.terrain = nil
        end
    end
    table.insert(S.connections, workspace.DescendantAdded:Connect(function(d)
        if not PF.all then return end
        if isFx(d) then
            task.defer(function() pcall(hideFx, d) end)
        elseif d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Texture") then
            task.defer(function() pcall(flatten, d) end)
        end
    end))

    local GAME_KEYS = { "ShowYourVFX", "ShowOtherPlayersVFX", "ShowOtherPlayersDamage", "RenderShadows", "ShowCutscenes", "UseCameraShake" }
    local function setGameSettings(values)
        local st = gameSettings()
        local r = Remotes:FindFirstChild("UpdateSettingsInfo")
        if not (st and r) then return end
        local all, changed = {}, false
        for _, c in ipairs(st:GetChildren()) do
            if c:IsA("BoolValue") then all[c.Name] = c.Value end
        end
        for k, v in pairs(values) do
            if all[k] ~= nil and all[k] ~= v then
                all[k] = v
                changed = true
            end
        end
        if changed then pcall(function() r:FireServer(all) end) end
    end
    PF.applyMax = function(on)
        -- rapid clicks: the running pass finishes, then the state is matched to the final toggle
        if PF.busy then
            PF.wantAgain = true
            return
        end
        PF.busy = true
        if on and not PF.all then
            -- the game's own settings are saved on the account: remember them, turn them off
            PF.snap = {}
            local off = {}
            for _, k in ipairs(GAME_KEYS) do
                PF.snap[k] = gameSetting(k)
                off[k] = false
            end
            setGameSettings(off)
            PF.dmg = true
            if pg then
                for _, g in ipairs(pg:GetChildren()) do
                    if g:IsA("BillboardGui") and g.Name == "DamageNumber" then g.Enabled = false end
                end
            end
            pcall(setLow, true)
            PF.mobFx = true
            PF.all = true
            sweepFx()
            setTerrain(true)
            flattenAll()
        elseif not on and PF.all then
            PF.all = false
            PF.mobFx = false
            PF.dmg = false
            restoreFx()
            pcall(setLow, false)
            setTerrain(false)
            unflattenAll()
            if PF.snap then setGameSettings(PF.snap) end
            PF.snap = nil
        end
        PF.busy = false
        local tg = Library.Toggles.PerfMax
        if PF.wantAgain or (tg and tg.Value ~= PF.all) then
            PF.wantAgain = false
            if tg and tg.Value ~= PF.all then task.defer(PF.applyMax, tg.Value) end
        end
    end

    -- effects re-enabled later by the game (boss phases, void aura) are caught by a light sweep
    RX["perfTick"] = function()
        if not PF.mobFx and not PF.all then return end
        local now = os.clock()
        if now < PF.next then return end
        PF.next = now + 3
        sweepFx()
    end
    RX["perfRestore"] = function()
        if PF.snap then pcall(setGameSettings, PF.snap) end
        PF.snap = nil
        PF.all = false
        PF.mobFx = false
        PF.dmg = false
        restoreFx()
        pcall(setLow, false)
        pcall(setTerrain, false)
        pcall(unflattenAll)
    end
end
local StatsBox2 = UI:StatusBox(PlayerTab, "Right", "Status", "activity")
ui.playerTiles = UI.Tiles(StatsBox2, {
    Columns = 2,
    Items = {
        { Key = "level", Label = "Level", Value = "—" },
        { Key = "gold", Label = "Gold", Value = "—", Tone = "Gold" },
        { Key = "goldh", Label = "Gold/h", Value = "—" },
        { Key = "kills", Label = "Kills", Value = "0" },
    },
})
ui.pRaceRow = UI.Row(StatsBox2, { Label = "Race", Value = "—" })
ui.pWeaponRow = UI.Row(StatsBox2, { Label = "Weapon", Value = "—" })
ui.pFruitRow = UI.Row(StatsBox2, { Label = "Fruit", Value = "—" })
ui.pPowerRow = UI.Row(StatsBox2, { Label = "Power", Value = "—" })
ui.accRow = UI.Row(StatsBox2, { Label = "Accessories", Value = "—" })
ui.pTimeRow = UI.Row(StatsBox2, { Label = "Session", Value = "0 min", Last = true })
end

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
        local c = rawget(GLOBAL_ENV, "__FrutuosoBladeControl")
        if c then pcall(function() c:Invoke("Unload") end) else if Library then Library:Unload() end end
    end,
})

local InterfaceBox = UI:ControlBox(ConfigTab, "Left", "Interface", "monitor")
local ConfigStatus = UI:StatusBox(ConfigTab, "Right", "Status", "activity")
local SizeRow = UI.Row(ConfigStatus, { Label = "Window", Value = "—", Last = true })
local function RefreshSizeLabel()
    local Frame = Window.MainFrame
    if not Frame then
        return
    end
    local Abs, Size = Frame.AbsolutePosition, Frame.AbsoluteSize
    pcall(function()
        SizeRow:SetValue(
            string.format(
                "%d×%d @ %d,%d",
                math.floor(Size.X / Library.DPIScale + 0.5),
                math.floor(Size.Y / Library.DPIScale + 0.5),
                math.floor(Abs.X + 0.5),
                math.floor(Abs.Y + 0.5)
            )
        )
    end)
end
do
InterfaceBox:AddButton({
    Text = "Copy size & position",
    Func = function()
        local Frame = Window.MainFrame
        if Frame and setclipboard then
            setclipboard(string.format("size %d, %d | position %d, %d",
                math.floor(Frame.AbsoluteSize.X), math.floor(Frame.AbsoluteSize.Y),
                math.floor(Frame.AbsolutePosition.X), math.floor(Frame.AbsolutePosition.Y)))
        end
    end,
})
-- Floating open button (logo circle): "For Mobile & Mac Only" hides it on Windows PCs, which
-- open the menu with the keybind; "Both Mobile & PC" shows it everywhere.
local function ApplyToggleButton()
    local on = true
    local tg = Library.Toggles.ToggleButton
    if tg then on = tg.Value == true end
    local mode = Library.Options.ToggleButtonMode and Library.Options.ToggleButtonMode.Value
    if on and mode == "For Mobile & Mac Only" then
        on = Library.IsMobile == true or Library.DevicePlatform == Enum.Platform.OSX
    end
    Library:SetToggleButtonVisible(on)
end
RX["applyToggleButton"] = ApplyToggleButton
InterfaceBox:AddToggle("ToggleButton", {
    Text = "Toggle Button",
    Default = true,
    Callback = function() ApplyToggleButton() end,
})
InterfaceBox:AddDropdown("ToggleButtonMode", {
    Text = "Toggle Button Mode",
    Values = { "For Mobile & Mac Only", "Both Mobile & PC" },
    Default = 2,
    Callback = function() ApplyToggleButton() end,
})
-- Tracks held mouse/touch pointers so UI Scale only applies on release
local UserInputService = game:GetService("UserInputService")
Library._PointersDown = 0
if not Library._PointerTrackerConn then
    Library._PointerTrackerConn = UserInputService.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Library._PointersDown = (Library._PointersDown or 0) + 1
        end
    end)
    table.insert(S.connections, Library._PointerTrackerConn)
    table.insert(S.connections, UserInputService.InputEnded:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Library._PointersDown = math.max(0, (Library._PointersDown or 1) - 1)
            if Library._PendingUIScale ~= nil then
                local Pending = Library._PendingUIScale
                Library._PendingUIScale = nil
                Library:SetUserScale(Pending)
            end
        end
    end))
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
    Default = 1,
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

-- Themes + configuration (bundled addons: auto save / load / theme editor)
local ThemeManager = Library.ThemeManager
local SaveManager = Library.SaveManager
ThemeManager:SetLibrary(Library)
SaveManager:SetLibrary(Library)
SaveManager:IgnoreThemeSettings()
-- the menu keybind is saved with the config (theme colors stay with the ThemeManager)
ThemeManager:SetFolder("FrutuosoHUB")
SaveManager:SetFolder("FrutuosoHUB/" .. tostring(game.PlaceId))
SaveManager:BuildConfigSection(ConfigTab)
ThemeManager:ApplyToTab(ConfigTab)
end

--// ===================== SUBSYSTEMS (TICKS) =====================
local function invCount(name)
    local inv = P:FindFirstChild("Inventory")
    local it = inv and inv:FindFirstChild(name)
    if not it then return 0 end
    local ok, v = pcall(function() return it.Value end)
    if ok and tonumber(v) then return tonumber(v) end
    return 1
end

local function statValue(name)
    local ok, v = pcall(function() return P.Stats[name].Value end)
    if ok then return v end
    return nil
end

local function bountyMobName(key)
    local b = BOUNTY_BY_KEY[key]
    return b and tostring(b.Mob or b.Name) or tostring(key)
end

local function bountyAllowed(key)
    -- dropdown "Bounties to farm": only the checked bounties are taken
    if S.bounty.set[key] == true or S.bounty.set[tostring(key)] == true then return true end
    local b = BOUNTY_BY_KEY[key]
    local mob = b and (b.Mob or b.Name)
    if mob and (S.bounty.set[mob] == true or S.bounty.set[tostring(mob)] == true) then return true end
    return false
end

local function selectedMobSet()
    -- mob names currently selected by the user (boss/mob rows)
    local set = {}
    for nm in pairs(S.selected) do set[tostring(nm)] = true end
    return set
end

local function hasSelection()
    return next(S.selected) ~= nil
end

-- Turns Auto Bounties on/off. Turning it off gives the farm selection back to the user
-- (if the bounties had picked the target, the previous selection/state is restored).
setBountyAuto = function(v)
    v = v == true
    if S.bounty.auto == v then return end
    S.bounty.auto = v
    S.bounty.next = 0
    if not v then
        S.bounty.activeKey = nil
        if S.bounty.boardPause then
            local was = S.bounty.boardWasRunning
            S.bounty.boardPause = nil
            S.bounty.boardWasRunning = nil
            if was and hasSelection() and not S.running then
                setRunning(true)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
            end
        end
        if S.bounty.autoSet then
            S.bounty.autoSet = false
            releaseMotion()
            if S.holdOn then
                pcall(function() Hold.setAuto(false) end)
                S.holdOn = false
            end
            resetFarmProgress()
            local prev = {}
            for nm in pairs(S.bounty.prevSel or {}) do prev[nm] = true end
            S.selected = prev
            S.selectedTarget = S.bounty.prevTarget
            if not S.selectedTarget or not S.selected[S.selectedTarget] then
                S.selectedTarget = next(S.selected)
            end
            refreshRows()
            if S.bounty.prevRunning == false and S.running then
                setRunning(false)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
            end
            S.status = S.running and (hasSelection() and "Searching target" or "Select a target") or "Idle"
            S.reason = ""
            pcall(updateLabels)
        end
        S.bounty.prevSel, S.bounty.prevTarget, S.bounty.prevRunning = nil, nil, false
    end
end

-- Auto Bounties assume o farm quando a bounty ativa/oferta nao e um alvo escolhido pelo usuario;
-- guarda a selecao original para restaurar ao desligar.
local function bountyTakeover()
    if S.bounty.autoSet then return end
    local copy = {}
    for k in pairs(S.selected or {}) do copy[k] = true end
    S.bounty.prevSel = copy
    S.bounty.prevTarget = S.selectedTarget
    S.bounty.prevRunning = S.running
    S.bounty.autoSet = true
end

local function bountyTick()
    if not S.bounty.auto or os.clock() < S.bounty.next then return end
    S.bounty.next = os.clock() + 2.5
    local ok, b = inv(Remotes.BountyRequest, "Get")
    if not (ok and type(b) == "table") then return end
    S.bounty.data = b
    local active = type(b.Active) == "table" and b.Active or nil
    if active and (active.Key or active.Mob) then
        local activeKey = active.Key or active.Mob
        S.bounty.activeKey = activeKey
        local done = active.Complete == true
            or (active.Progress and active.Goal and tonumber(active.Progress) >= tonumber(active.Goal))
        if done then
            local okc = inv(Remotes.BountyRequest, "Claim", active.QuestId or active.Id)
            if okc then S.bounty.done += 1 end
            S.bounty.next = os.clock() + 1.5
        elseif not bountyAllowed(activeKey) then
            -- excluded from "Bounties to farm": abandon it so a wanted offer can be taken
            local now = os.clock()
            if S.bounty.skipKey ~= activeKey or now >= (S.bounty.skipUntil or 0) then
                S.bounty.skipKey = activeKey
                S.bounty.skipUntil = now + 10
                local okAb, resAb = inv(Remotes.BountyRequest, "Abandon")
                local msg = type(resAb) == "string" and resAb or ""
                S.bounty.lastMsg = #msg > 0 and msg or "abandoned excluded bounty"
                S.bounty.next = now + 3
            end
        else
            local mob = bountyMobName(activeKey)
            if ROWS[mob] then
                if S.bounty.autoSet then
                    -- bounties own the selection: keep following the active bounty mob
                    if S.selectedTarget ~= mob then
                        S.selected = { [mob] = true }
                        S.selectedTarget = mob
                        releaseMotion()
                        resetFarmProgress()
                        S.status = S.running and "Searching target" or "Ready"
                        S.reason = mob
                        refreshRows()
                        pcall(updateLabels)
                    end
                    if not S.running then
                        S.bounty.boardPause = nil
                        S.bounty.boardWasRunning = nil
                        setRunning(true)
                        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
                    end
                elseif not hasSelection() then
                    -- nothing selected by the user: take over the farm for this bounty
                    S.bounty.prevSel = {}
                    S.bounty.prevTarget = nil
                    S.bounty.prevRunning = S.running
                    S.bounty.autoSet = true
                    selectTarget(mob, true)
                    if not S.running then
                        S.bounty.boardPause = nil
                        S.bounty.boardWasRunning = nil
                        setRunning(true)
                        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
                    end
                elseif S.selected[mob] then
                    -- the user already selected this mob: just keep the farm running
                    if not S.running then
                        S.bounty.boardPause = nil
                        S.bounty.boardWasRunning = nil
                        setRunning(true)
                        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
                    end
                else
                    -- user selected other mobs: Auto Bounties takes over the farm for the active bounty
                    -- (original selection is restored when the toggle turns off)
                    bountyTakeover()
                    if S.selectedTarget ~= mob then
                        S.selected = { [mob] = true }
                        S.selectedTarget = mob
                        releaseMotion()
                        resetFarmProgress()
                        S.status = S.running and "Searching target" or "Ready"
                        S.reason = mob
                        refreshRows()
                        pcall(updateLabels)
                    end
                    if not S.running then
                        S.bounty.boardPause = nil
                        S.bounty.boardWasRunning = nil
                        setRunning(true)
                        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
                    end
                end
            end
        end
    else
        S.bounty.activeKey = nil
        local offers = b.Offers or {}
        local picked = selectedMobSet()
        local manual = hasSelection() and not S.bounty.autoSet
        local bestIdx, bestGold
        local fallbackIdx, fallbackGold
        for i, off in ipairs(offers) do
            local key = type(off) == "table" and (off.Key or off.Mob) or off
            local cfg = BOUNTY_BY_KEY[key]
            if cfg and bountyAllowed(key) then
                local mob = tostring(cfg.Mob or cfg.Name or key)
                local gold = tonumber(cfg.Gold) or 0
                if not fallbackGold or gold > fallbackGold then
                    fallbackIdx, fallbackGold = i, gold
                end
                -- prefer an offer that matches the user's farm selection
                if (not manual) or picked[mob] then
                    if not bestGold or gold > bestGold then
                        bestIdx, bestGold = i, gold
                    end
                end
            end
        end
        -- no offer matches the manual selection: take the best allowed offer anyway
        -- (the active bounty branch will take over the farm and restore the selection on off)
        if not bestIdx and fallbackIdx then bestIdx, bestGold = fallbackIdx, fallbackGold end
        if bestIdx then
            -- Try the server first, from wherever the character is: the old code always
            -- travelled to the Bounty Board before every Accept (and back again), even when
            -- the server would have taken it. The board trip is only made when the server
            -- really answers TooFar, and it is kept as short as possible.
            local okA, resA, errA = inv(Remotes.BountyRequest, "Accept", bestIdx)
            if okA and resA == true then
                S.bounty.lastMsg = ""
                S.bounty.tpAt = nil
                S.bounty.next = os.clock() + 1.2
            else
                local code = type(errA) == "string" and errA or ""
                if code:lower():find("far") then
                    if not S.bounty.boardPause then
                        S.bounty.boardPause = true
                        S.bounty.boardWasRunning = S.running
                        if S.running then
                            setRunning(false)
                            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
                        end
                    end
                    local nowT = os.clock()
                    -- one RequestTeleport per trip (re-sent only if the first one was lost, or if
                    -- the Accept is still TooFar after arriving: the spawn point is next to the board)
                    if nowT - (S.bounty.tpAt or 0) > 5 then
                        S.bounty.tpAt = nowT
                        fire(Remotes.RequestTeleport, "Mushroom Village")
                    end
                    S.bounty.lastMsg = "traveling to Bounty Board"
                    -- poll fast while travelling so the Accept goes out as soon as we arrive
                    S.bounty.next = nowT + 0.5
                else
                    S.bounty.lastMsg = code ~= "" and code or "accept failed"
                    S.bounty.next = os.clock() + (code == "Cooldown" and 5 or 2)
                end
            end
        else
            S.bounty.lastMsg = (#offers > 0) and "No wanted offer" or "No offers"
            if S.bounty.boardPause then
                local was = S.bounty.boardWasRunning
                S.bounty.boardPause = nil
                S.bounty.boardWasRunning = nil
                if was and hasSelection() and not S.running then
                    setRunning(true)
                    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
                end
            end
        end
    end
end

local function claimGoldenAndPass()
    local claimed = 0
    local ok, g = inv(Remotes.RequestGoldenQuests)
    if ok and type(g) == "table" then
        -- Real shape: g.Daily = { Ids = {..}, Progress = {[id]=n}, Claimed = {[id]=true} }
        S.quests.daily = g.Daily or {}
        S.quests.weekly = g.Weekly or {}
        for _, secName in ipairs({ "Daily", "Weekly" }) do
            local sec = g[secName]
            if type(sec) == "table" then
                local ids, prog, clm = sec.Ids or {}, sec.Progress or {}, sec.Claimed or {}
                for k, idv in pairs(ids) do
                    local id = tostring(idv)
                    local pr = prog[id]; if pr == nil then pr = prog[k] end
                    local cl = clm[id]; if cl == nil then cl = clm[k] end
                    local def = RX.questsGoldenDef and RX.questsGoldenDef(id)
                    local goal = def and tonumber(def.Goal) or 0
                    local claimedFlag = cl == true or (cl ~= nil and cl ~= false)
                    local complete = goal > 0 and (tonumber(pr) or 0) >= goal
                    if complete and not claimedFlag then
                        local okc, res = inv(Remotes.RequestClaimGoldenQuest, id)
                        if okc and res ~= false then claimed += 1 end
                    end
                end
            end
        end
    end
    local bp = Remotes:FindFirstChild("BattlePass")
    local claimAll = bp and bp:FindFirstChild("ClaimAllTiers")
    local bpOk = false
    if claimAll then
        local okc = pcall(function() claimAll:InvokeServer() end)
        bpOk = okc
    end
    return claimed, bpOk
end

local function questsTick()
    if not S.quests.auto or os.clock() < S.quests.next then return end
    S.quests.next = os.clock() + 6
    local claimed = claimGoldenAndPass()
    S.quests.goldenClaimed += claimed
    S.quests.last = "claimed " .. claimed
end

local function traitEquippedList(td)
    -- names of the equipped weapon / power / fruit (slot order)
    local list = {}
    local eq = td and td.Equipped
    if type(eq) == "table" then
        local slots = {}
        for k in pairs(eq) do slots[#slots + 1] = k end
        table.sort(slots, function(a, b)
            local na, nb = tonumber(a), tonumber(b)
            if na and nb then return na < nb end
            return tostring(a) < tostring(b)
        end)
        for _, k in ipairs(slots) do
            local nm = eq[k]
            if nm and tostring(nm) ~= "" then list[#list + 1] = tostring(nm) end
        end
    end
    return list
end

local function traitCurrent(td, name)
    local cur
    for _, it in ipairs(td and td.Items or {}) do
        if it.Name == name then cur = it.Trait end
    end
    return cur
end

local function traitAltarPos()
    local I = workspace:FindFirstChild("Interactables")
    local m = I and I:FindFirstChild("Trait Altar")
    local p = m and m:FindFirstChildWhichIsA("BasePart", true)
    return p and p.Position
end

traitAtAltar = function(auto)
    local _, _, root = body()
    if not root then return false end
    local pos = traitAltarPos()
    if not pos then
        if auto and os.clock() - (S.trait.lastTp or 0) > 8 then
            S.trait.lastTp = os.clock()
            fire(Remotes.RequestTeleport, "Red Valley")
            S.trait.message = "traveling to Red Valley"
        end
        return false
    end
    local flat = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
    if flat.Magnitude > 10 then
        if flat.Magnitude < 0.5 then flat = Vector3.new(4, 0, 0) end
        flat = flat.Unit * 5
        simpleTeleport(Vector3.new(pos.X + flat.X, pos.Y + 4, pos.Z + flat.Z), pos)
        S.trait.message = "going to the Trait Altar"
        return false
    end
    return true
end

traitRerollOnce = function()
    local ok, td = inv(Remotes.TraitRequest, "Get")
    if not (ok and type(td) == "table") then return false, "NoData" end
    S.trait.data = td
    local item = S.trait.target
    if item == "" or item == "—" then item = traitEquippedList(td)[1] end
    if not item then
        S.trait.message = "select an equipped item"
        return false, "NoItem"
    end
    local keepIds = {}
    for id in pairs(S.trait.keep) do keepIds[#keepIds + 1] = id end
    if #keepIds == 0 then
        for _, id in ipairs(TRAIT_IDS) do keepIds[#keepIds + 1] = id end
    end
    local okR, a, b = pcall(function() return Remotes.TraitRequest:InvokeServer("Reroll", item, keepIds) end)
    if not okR then
        S.trait.message = "failed: " .. tostring(a):sub(1, 40)
        return false, "Failed"
    end
    if a == true and type(b) == "table" then
        S.trait.rolled += 1
        local rolled = tostring(b.Rolled or "?")
        S.trait.message = "rolled: " .. rolled .. (b.Kept == false and " (discarded)" or "")
        S.trait.next = os.clock() + 1.2
        return true, rolled
    end
    local code = type(b) == "string" and b or tostring(b)
    local msgs = {
        NoCrystals = "no Trait Crystal",
        NoGold = "not enough gold",
        TooFar = "too far from the Trait Altar",
        NotOwned = "item not owned",
        NotEligible = "item cannot roll",
        NoData = "data still loading",
        Busy = "busy",
    }
    S.trait.message = msgs[code] or ("reroll: " .. code)
    if code == "Busy" or code == "NoData" then S.trait.next = os.clock() + 1.0 end
    return false, code
end

local function traitStopAuto(reason)
    S.trait.auto = false
    pcall(function() if ui.traitAutoToggle then ui.traitAutoToggle:SetValue(false) end end)
    S.trait.message = reason
end

local function traitTick()
    if not S.trait.auto or os.clock() < S.trait.next then return end
    S.trait.next = os.clock() + 1.6
    if not traitAtAltar(true) then return end
    local ok, td = inv(Remotes.TraitRequest, "Get")
    if not (ok and type(td) == "table") then return end
    S.trait.data = td
    local item = S.trait.target
    if item == "" or item == "—" then item = traitEquippedList(td)[1] end
    if not item then
        traitStopAuto("select an equipped item")
        return
    end
    local cur = traitCurrent(td, item)
    if cur and S.trait.keep[cur] then
        traitStopAuto("kept: " .. tostring(cur))
        return
    end
    local crystals = tonumber(td.Crystals) or 0
    local gold = tonumber(td.Gold) or 0
    local cost = tonumber(td.GoldCost) or 2500
    if crystals < 1 then
        traitStopAuto("no Trait Crystal")
        return
    end
    if gold < cost then
        traitStopAuto("not enough gold")
        return
    end
    local okR, code = traitRerollOnce()
    if not okR and code ~= "TooFar" and code ~= "Busy" and code ~= "NoData" then
        if code == "NoCrystals" or code == "NoGold" or code == "NotOwned" or code == "NotEligible" then
            traitStopAuto(S.trait.message)
        end
    end
end

-- ===================== TRAIT FARM ROUTINE =====================
-- Trait Crystal sources (game data): World Boss = 1 per kill (every 3 h); Giant Statue, Colossal
-- Titan, Berserker Armor and Leopard Lucci = 1% per kill; Void Dealer relics (crystal chance
-- per opening): Gloom T3 15% (30 pts, in stock ~70% of rotations), Singularity T1 23.7%,
-- Oblivion/Entropy T3 17.5%, Rift T3 11.7%. Relic charge measured: bounty mobs ~1 point/s
-- (a 150-point relic in ~2.5 min), the crystal bosses only ~1 point per 50 s (travel and
-- respawns), so the routine runs the Relic Farm on those relics with Bounties (they also pay
-- the reroll gold), keeps Auto World Boss on, and goes to the Trait Altar to reroll whenever
-- enough crystals are saved.
RX["TRAIT_RELICS"] = { "Gloom", "Rift", "Oblivion", "Entropy", "Singularity" }

-- Pause/resume the Relic Farm WITHOUT setRelicFarm(false): that puts the old accessory back
-- and the relic loses its charge (seen: 90/150 back to 0). The relic stays equipped while the
-- character goes to the Trait Altar.
RX["traitPauseRelic"] = function(pause)
    if pause then
        if S.trait.relicPaused or not S.relicFarm.auto then return end
        S.trait.relicPaused = true
        S.relicFarm.auto = false
        S.trait.bountyWas = S.bounty.auto == true
        if S.bounty.auto then setBountyAuto(false) end
        if S.running then
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
        releaseMotion()
    else
        if not S.trait.relicPaused then return end
        S.trait.relicPaused = false
        S.relicFarm.auto = true
        S.relicFarm.next = 0
        if S.trait.bountyWas then setBountyAuto(true) end
        S.trait.bountyWas = false
    end
end

RX["traitRoutineSetup"] = function()
    local sel = {}
    for _, id in ipairs(RX["TRAIT_RELICS"]) do
        if RC and RC.byId[id] then sel[id] = true end
    end
    S.relicFarm.selected = sel
    pcall(function() if ui.relicSelect then ui.relicSelect:SetValue(sel) end end)
    S.relicFarm.selected = sel
    S.relicFarm.tierById = { Singularity = 1 }
    S.relicFarm.upgradeTier = 3
    S.relicFarm.upgrade = true
    pcall(function() if ui.relicUpgradeDropdown then ui.relicUpgradeDropdown:SetValue("III") end end)
    S.relicFarm.useBounties = true
    S.relicFarm.target = ""
    S.relicFarm.targets = {}
    pcall(function() if ui.relicBountiesToggle then ui.relicBountiesToggle:SetValue(true) end end)
    pcall(function() if ui.relicTargetDropdown then ui.relicTargetDropdown:SetValue({}) end end)
    if not S.worldboss.auto then
        pcall(function() RX["setWorldBossAuto"](true) end)
        pcall(function() if ui.worldBossToggle then ui.worldBossToggle:SetValue(true) end end)
    end
    RX["traitRelicOn"](true)
end

RX["setTraitRoutine"] = function(v)
    v = v == true
    if S.trait.routine == v then return end
    S.trait.routine = v
    S.trait.rerolling = false
    S.trait.routineNext = 0
    if v then
        RX["traitRoutineSetup"]()
        S.trait.routineMsg = "farming crystals"
    else
        S.relicFarm.tierById = {}
        if S.trait.auto then
            S.trait.auto = false
            pcall(function() if ui.traitAutoToggle then ui.traitAutoToggle:SetValue(false) end end)
        end
        RX["traitPauseRelic"](false)
        RX["traitRelicOn"](false)
        S.trait.routineMsg = "off"
    end
end

RX["traitRoutineTick"] = function()
    if not S.trait.routine or os.clock() < (S.trait.routineNext or 0) then return end
    S.trait.routineNext = os.clock() + 2
    local crystals = invCount("Trait Crystal")
    local keepAny = next(S.trait.keep or {}) ~= nil
    if S.trait.rerolling then
        if S.trait.auto then
            S.trait.routineMsg = "rerolling at the altar (" .. tostring(crystals) .. " crystals)"
            return
        end
        -- Auto Reroll stopped (out of crystals, or a kept trait landed): back to farming
        S.trait.rerolling = false
        RX["traitPauseRelic"](false)
        S.trait.routineMsg = "farming crystals · " .. tostring(S.trait.message or "")
        return
    end
    local item = S.trait.target
    if (item == "" or item == "—") and S.trait.data then item = traitEquippedList(S.trait.data)[1] end
    local cur = S.trait.data and item and traitCurrent(S.trait.data, item) or nil
    local done = cur ~= nil and S.trait.keep[cur] == true
    if not keepAny then
        S.trait.routineMsg = "farming crystals (" .. tostring(crystals) .. ") · pick Keep Traits to reroll"
    elseif done then
        S.trait.routineMsg = "kept " .. tostring(cur) .. " · saving crystals (" .. tostring(crystals) .. ")"
    elseif crystals >= math.max(1, tonumber(S.trait.batch) or 5) then
        S.trait.rerolling = true
        RX["traitPauseRelic"](true)
        S.trait.auto = true
        S.trait.next = 0
        S.trait.lastTp = 0
        pcall(function() if ui.traitAutoToggle then ui.traitAutoToggle:SetValue(true) end end)
        S.trait.routineMsg = "going to reroll " .. tostring(crystals) .. " crystals"
        return
    else
        S.trait.routineMsg = "farming crystals " .. tostring(crystals) .. "/" .. tostring(S.trait.batch)
    end
    if not S.relicFarm.auto and not S.trait.relicPaused and not S.worldboss.active and not S.voidp.active then
        RX["traitRelicOn"](true)
    end
end

local function raceHasTargets()
    for _ in pairs(S.race.targets or {}) do return true end
    return false
end

local function raceTick()
    if not S.race.auto or os.clock() < S.race.next then return end
    S.race.next = os.clock() + 2
    if not raceHasTargets() then
        S.race.message = "select at least one target race"
        return
    end
    local cur = tostring(statValue("Race") or "")
    if S.race.targets[cur] then
        S.race.auto = false
        pcall(function() if ui.raceAutoToggle then ui.raceAutoToggle:SetValue(false) end end)
        S.race.message = "reached: " .. cur
        return
    end
    if invCount("Essence of Rebirth") <= 0 then
        S.race.auto = false
        pcall(function() if ui.raceAutoToggle then ui.raceAutoToggle:SetValue(false) end end)
        S.race.message = "no Essence of Rebirth"
        return
    end
    local okR, res, isNew = pcall(function() return Remotes.RollRandomRace:InvokeServer() end)
    if okR then
        S.race.message = "roll: " .. tostring(res) .. (isNew and " (new)" or "")
    else
        S.race.message = "failed: " .. tostring(res):sub(1, 40)
    end
end

--// ===================== FISHING (FISH POND + FISHERMAN) =====================
-- Reference spot on the wooden hangar/pier in Floating Village (in front of the Fish Pond prompt)
local FISH_SPOT = Vector3.new(245, 20.3, 1648.4)

local function fishCount()
    local n = 0
    local inv = P:FindFirstChild("Inventory")
    if not inv then return 0 end
    for _, it in ipairs(inv:GetChildren()) do
        local ln = it.Name:lower()
        if (ln:find("fish") and not ln:find("bones")) or ln:find("mackerel") or ln:find("carpe") or ln:find("tuna")
            or ln:find("salmon") or ln:find("trout") or ln:find("cod") or ln:find("bass") or ln:find("eel")
            or ln:find("shark") or ln:find("squid") or ln:find("octopus") or ln:find("crab") or ln:find("herring")
            or ln:find("anchovy") or ln:find("pike") then
            n += tonumber(it.Value) or 0
        end
    end
    return n
end

local function fishPondPrompt()
    local E = workspace:FindFirstChild("Environment")
    local fv = E and E:FindFirstChild("Floating Village")
    local pond = fv and fv:FindFirstChild("Fish Pond")
    local prompt = pond and pond:FindFirstChild("ProximityPrompt")
    if prompt and prompt.ActionText == "Fish" then return prompt end
    -- fallback: any proximity prompt with ActionText "Fish" (full-map scan: at most every 5 s,
    -- this runs on every fishing tick while the pond is not streamed in)
    local now = os.clock()
    if now < (S.fish.nextScan or 0) then return nil end
    S.fish.nextScan = now + 5
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.ActionText == "Fish" then return d end
    end
    return nil
end

local function fishermanPos()
    local I = workspace:FindFirstChild("Interactables")
    local mer = I and I:FindFirstChild("Merchants")
    local fm = mer and mer:FindFirstChild("Fisherman")
    local p = fm and fm:FindFirstChildWhichIsA("BasePart", true)
    return p and p.Position
end

local function fishAtSpot()
    local _, _, root = body()
    if not root then return false end
    local dx = root.Position.X - FISH_SPOT.X
    local dz = root.Position.Z - FISH_SPOT.Z
    return (dx * dx + dz * dz) < 36 and math.abs(root.Position.Y - FISH_SPOT.Y) < 8
end

local function sellFishRequest()
    local ok = fire(Remotes.Merchant and Remotes.Merchant.SellAllFish)
    return ok
end

fishSellNowFn = function()
    local fp = fishermanPos()
    if not fp then
        fire(Remotes.RequestTeleport, "Floating Village")
        local t0 = os.clock()
        while os.clock() - t0 < 12 and S.alive and not fp do
            task.wait(0.3)
            fp = fishermanPos()
        end
    end
    if not fp then
        S.fish.message = "Fisherman not found"
        return
    end
    local _, _, root = body()
    if not root then return end
    simpleTeleport(fp + Vector3.new(4, 4, 4), fp)
    task.wait(0.5)
    local before = fishCount()
    sellFishRequest()
    local t0 = os.clock()
    while os.clock() - t0 < 2.5 and fishCount() >= before and before > 0 do
        task.wait(0.2)
        if os.clock() - t0 > 0.8 then sellFishRequest() end
    end
    S.fish.bag = fishCount()
    S.fish.message = "sold " .. tostring(math.max(0, before - S.fish.bag)) .. " fish"
    S.fish.next = 0
end

local function fishTick()
    if not S.fish.auto or os.clock() < S.fish.next then return end
    S.fish.next = os.clock() + 0.12
    local _, _, root = body()
    if not root then return end
    S.fish.bag = fishCount()

    -- selling phase: hold position next to the Fisherman until the fish are gone
    if S.fish.phase == "sell" then
        local now = os.clock()
        if S.fish.bag <= 0 then
            S.fish.sold += S.fish.soldBag
            S.fish.soldBag = 0
            S.fish.phase = "idle"
            S.fish.message = "sold all fish, going back to the pond"
            S.fish.next = now + 0.4
        elseif S.fish.bag ~= S.fish.lastBag then
            -- still dropping: a late catch may have slipped in after the first sell
            S.fish.lastBag = S.fish.bag
            S.fish.lastProgress = now
        elseif now - (S.fish.sellStarted or 0) > 1.4 and now - (S.fish.lastProgress or S.fish.sellStarted or 0) > 1.6 then
            -- nothing more being sold: count what left the bag and go back
            S.fish.sold += math.max(0, (S.fish.soldBag or 0) - S.fish.bag)
            S.fish.soldBag = 0
            S.fish.phase = "idle"
            S.fish.sellCooldownUntil = now + 5
            S.fish.message = S.fish.bag > 0 and ("sold, " .. tostring(S.fish.bag) .. " left") or "sold all fish, going back to the pond"
            S.fish.next = now + 0.4
        elseif now - (S.fish.lastSell or 0) > 0.6 then
            S.fish.lastSell = now
            sellFishRequest()
        end
        return
    end

    local prompt = fishPondPrompt()
    if not prompt then
        if os.clock() - (S.fish.lastTp or 0) > 6 then
            S.fish.lastTp = os.clock()
            fire(Remotes.RequestTeleport, "Floating Village")
            S.fish.message = "traveling to Floating Village"
        end
        return
    end

    -- must stand on the wooden hangar/pier (prompt range spot)
    if not fishAtSpot() then
        simpleTeleport(FISH_SPOT, Vector3.new(FISH_SPOT.X, FISH_SPOT.Y, FISH_SPOT.Z - 12))
        S.fish.message = "going to the fishing spot"
        S.fish.next = os.clock() + 0.25
        return
    end

    local limit = tonumber(S.fish.limit) or 100
    if S.fish.sell and S.fish.bag >= limit and S.fish.bag > 0 and os.clock() >= (S.fish.sellCooldownUntil or 0) then
        local fp = fishermanPos()
        if fp then
            local now = os.clock()
            S.fish.soldBag = S.fish.bag
            S.fish.phase = "sell"
            S.fish.sellStarted = now
            S.fish.lastSell = 0
            S.fish.lastBag = S.fish.bag
            S.fish.lastProgress = now
            S.fish.message = "teleporting to the Fisherman (" .. tostring(S.fish.bag) .. " fish)"
            simpleTeleport(fp + Vector3.new(4, 4, 4), fp)
            S.fish.next = os.clock() + 0.5
            return
        end
    end

    -- instant E: fire the Fish Pond prompt without holding
    if fireproximityprompt then
        pcall(function() fireproximityprompt(prompt) end)
        S.fish.fired += 1
        if S.fish.message ~= "fishing" then S.fish.message = "fishing" end
    else
        S.fish.message = "fireproximityprompt unavailable"
    end
end

local function dealerPos()
    local I = workspace:FindFirstChild("Interactables")
    local m = I and I:FindFirstChild("Void Dealer")
    local p = m and m:FindFirstChildWhichIsA("BasePart", true)
    if not p then
        local m2 = workspace:FindFirstChild("Void Dealer", true)
        p = m2 and m2:FindFirstChildWhichIsA("BasePart", true)
    end
    return p and p.Position
end

--// ===================== RELIC FARM (buy -> upgrade -> equip -> farm -> open -> loop) =====================
local function accessories()
    local list = {}
    local ok, val = pcall(function() return P.Stats.CurrentAccessory.Value end)
    if not ok or type(val) ~= "string" then return list end
    for item in string.gmatch(val, "[^,]+") do
        item = item:match("^%s*(.-)%s*$")
        if item ~= "" and item ~= "None" then list[#list + 1] = item end
    end
    return list
end

local function wearing(item)
    return table.find(accessories(), item) ~= nil
end

local function accessorySlotCount()
    local n = tonumber(statValue("AccessorySlots"))
    if n and n > 0 then return n end
    return #accessories()
end

local function relicReady(list, id)
    for entry in string.gmatch(tostring(list or ""), "[^,]+") do
        entry = entry:match("^%s*(.-)%s*$")
        if entry == id then return true end
    end
    return false
end

local function relicIsReady(id)
    return relicReady(P:GetAttribute("VoidRelicReady"), id)
end

local function relicConfirmed(item)
    return item ~= nil and invCount(item) > 0 and wearing(item) and P:GetAttribute("VoidRelicItem") == item
end

local function bestOwnedRelic(id)
    if not RC then return nil end
    local maxTier = RC.MAX_TIER or 3
    for tier = maxTier, 1, -1 do
        local name = RC.itemName(id, tier)
        local count = invCount(name)
        if count > 0 then return name, tier, count end
    end
    return nil
end

local function relicInventorySnapshot()
    local snap = {}
    local inv = P:FindFirstChild("Inventory")
    if inv then
        for _, c in ipairs(inv:GetChildren()) do
            local ok, v = pcall(function() return c.Value end)
            snap[c.Name] = ok and (tonumber(v) or 1) or 1
        end
    end
    return snap
end

local function inventoryDrops(before, after)
    local drops = {}
    for name, n in pairs(after) do
        local prev = before[name] or 0
        if n > prev then drops[#drops + 1] = name .. " +" .. tostring(n - prev) end
    end
    table.sort(drops)
    return drops
end

local function relicStockOffer(d, id)
    for _, st in ipairs((d and d.Stock) or {}) do
        if not st.Bought and tostring(st.Id) == id then return st end
    end
    return nil
end

local function relicGoDealer()
    local _, _, root = body()
    if not root then return false end
    local pos = dealerPos()
    if not pos then
        if os.clock() - (S.relic.lastTp or 0) > 8 then
            S.relic.lastTp = os.clock()
            fire(Remotes.RequestTeleport, "Neon Oasis")
            S.relicFarm.message = "traveling to Neon Oasis"
        end
        return false
    end
    local flat = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
    if flat.Magnitude > 9 then
        if flat.Magnitude < 0.5 then flat = Vector3.new(1, 0, 0) end
        flat = flat.Unit * 5
        simpleTeleport(Vector3.new(pos.X + flat.X, pos.Y + 4, pos.Z + flat.Z), pos)
        S.relicFarm.message = "going to the Void Dealer"
        return false
    end
    return true
end

local function copySet(set)
    local out = {}
    for k, v in pairs(set or {}) do out[k] = v end
    return out
end

-- Pauses the farm/bounties while the character has to stand at the Void Dealer
-- (otherwise the farm's auto-travel would teleport the character back to the mob).
local function relicSuspendFarm()
    if S.bounty.auto then S.bounty.auto = false end
    if S.running then
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    end
end

local function selectedRelicList()
    local list = {}
    for id in pairs(S.relicFarm.selected or {}) do
        if RC and RC.byId[id] then list[#list + 1] = id end
    end
    table.sort(list, function(a, b)
        local ia = (RC.byId[a] and RC.byId[a].Index) or 0
        local ib = (RC.byId[b] and RC.byId[b].Index) or 0
        if ia ~= ib then return ia < ib end
        return a < b
    end)
    return list
end

function relicFarmRestore(restoreAccessory)
    local snap = S.relicFarm.snapshot
    if S.bounty.autoSet then setBountyAuto(false) end
    if snap then
        local wantBounty = snap.bountyAuto == true
        if wantBounty and not S.bounty.auto then
            setBountyAuto(true)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(true) end end)
        elseif not wantBounty and S.bounty.auto then
            setBountyAuto(false)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(false) end end)
        end
        S.selected = copySet(snap.selected)
        S.selectedTarget = snap.target
        if S.selectedTarget and not S.selected[S.selectedTarget] then
            S.selectedTarget = next(S.selected)
        end
        resetFarmProgress()
        refreshRows()
        if snap.running and next(S.selected) ~= nil then
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        else
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
        pcall(updateLabels)
    end
    if restoreAccessory ~= false then
        local ours = S.relicFarm.equippedByUs
        if ours and wearing(ours) then
            pcall(function() Remotes.Accessories.RequestUnequipAccessory:FireServer(ours) end)
            local dl = os.clock() + 1.2
            repeat task.wait(0.05) until not wearing(ours) or os.clock() > dl
        end
        local saved = S.relicFarm.displaced
        if saved and not wearing(saved) then
            local dl = os.clock() + 1.2
            repeat task.wait(0.05) until #accessories() < accessorySlotCount() or os.clock() > dl
            if #accessories() < accessorySlotCount() then
                pcall(function() Remotes.Accessories.RequestEquipAccessory:FireServer(saved) end)
                local dl2 = os.clock() + 1.5
                repeat task.wait(0.05) until wearing(saved) or os.clock() > dl2
            end
        end
    end
    S.relicFarm.equippedByUs = nil
    S.relicFarm.displaced = nil
end

function setRelicFarm(v)
    if S.worldboss.active then RX["wbEnd"]() end
    if S.voidp.active then RX["vpEnd"]() end
    v = v == true
    if S.relicFarm.auto == v then return end
    if v then
        if not RC then
            S.relicFarm.message = "VoidRelicConfig missing"
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
            return
        end
        if next(S.relicFarm.selected) == nil then
            S.relicFarm.message = "Select a relic"
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
            return
        end
        if S.fish.auto then
            S.fish.auto = false
            pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(false) end end)
        end
        if setRushAuto and S.rush.auto then setRushAuto(false) end
        if setDungeonAuto and S.dungeon.auto then setDungeonAuto(false) end
        S.relicFarm.snapshot = {
            running = S.running,
            selected = copySet(S.selected),
            target = S.selectedTarget,
            bountyAuto = S.bounty.auto,
        }
        S.relicFarm.auto = true
        S.relicFarm.phase = "pick"
        S.relicFarm.mode = ""
        S.relicFarm.cursor = 0
        S.relicFarm.activeId = nil
        S.relicFarm.activeItem = nil
        S.relicFarm.opened = 0
        S.relicFarm.bought = 0
        S.relicFarm.plan = ""
        S.relicFarm.cycleDone = {}
        S.relicFarm.progress = 0
        S.relicFarm.required = 0
        S.relicFarm.message = "starting"
        S.relicFarm.next = 0
    else
        S.relicFarm.auto = false
        S.relicFarm.phase = "idle"
        S.relicFarm.activeId = nil
        S.relicFarm.activeItem = nil
        S.relicFarm.mode = ""
        S.relicFarm.message = "stopped"
        relicFarmRestore(true)
    end
end

-- Trait Farm Routine helper (defined after setRelicFarm so the global is known here)
RX["traitRelicOn"] = function(v)
    if not setRelicFarm then return end
    S.relicFarm.silent = true
    pcall(setRelicFarm, v == true)
    pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(S.relicFarm.auto) end end)
    S.relicFarm.silent = false
end

local function relicApplyTarget()
    local mode = S.relicFarm.mode
    local tgt = S.relicFarm.target or ""
    local wantBounties = S.relicFarm.useBounties == true
    if wantBounties then
        if not S.bounty.auto then
            setBountyAuto(true)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(true) end end)
        end
        if not S.bounty.autoSet and (hasSelection() or S.running) then
            -- hand the farm to the bounty automation (it takes over and what it saved is restored later)
            releaseMotion()
            if S.holdOn then
                pcall(function() Hold.setAuto(false) end)
                S.holdOn = false
            end
            S.selected = {}
            S.selectedTarget = nil
            resetFarmProgress()
            if S.running then setRunning(false) end
            refreshRows()
            pcall(updateLabels)
        end
    else
        if S.bounty.autoSet then setBountyAuto(false) end
        if S.bounty.auto then
            setBountyAuto(false)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(false) end end)
        end
        local names = {}
        for _, nm in ipairs(type(S.relicFarm.targets) == "table" and S.relicFarm.targets or {}) do
            if ROWS[nm] then names[#names + 1] = nm end
        end
        if #names == 0 and ROWS[tgt] then names[1] = tgt end
        if #names > 0 then
            local same = true
            local count = 0
            for _ in pairs(S.selected) do count += 1 end
            if count ~= #names then same = false end
            for _, nm in ipairs(names) do if not S.selected[nm] then same = false end end
            if not same then
                S.selected = {}
                for _, nm in ipairs(names) do S.selected[nm] = true end
                resetFarmProgress()
                S.selectedTarget = nil
                refreshRows()
                pcall(updateLabels)
            end
            if not S.running then
                setRunning(true)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
            end
        else
            -- Bounties unchecked and no mob chosen: stand by without farming
            if S.running or S.holdOn then
                releaseMotion()
                if S.holdOn then
                    pcall(function() Hold.setAuto(false) end)
                    S.holdOn = false
                end
                setRunning(false)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
            end
        end
    end
end

local function relicEquip(item)
    if relicConfirmed(item) then return true end
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    for _, old in ipairs(accessories()) do
        if old ~= item and RC.isRelic(old) then
            pcall(function() Remotes.Accessories.RequestUnequipAccessory:FireServer(old) end)
            local dl = os.clock() + 1.2
            repeat task.wait(0.05) until not wearing(old) or os.clock() > dl
        end
    end
    if not wearing(item) and #accessories() >= accessorySlotCount() then
        local worn = accessories()
        local remove = worn[#worn]
        if remove and remove ~= item then
            if not S.relicFarm.displaced and not RC.isRelic(remove) then
                S.relicFarm.displaced = remove
            end
            pcall(function() Remotes.Accessories.RequestUnequipAccessory:FireServer(remove) end)
            local dl = os.clock() + 1.2
            repeat task.wait(0.05) until not wearing(remove) or os.clock() > dl
        end
    end
    if not body() then return false end
    if not wearing(item) then
        pcall(function() Remotes.Accessories.RequestEquipAccessory:FireServer(item) end)
        S.relicFarm.equippedByUs = item
    end
    local dl = os.clock() + 1.8
    repeat
        if relicConfirmed(item) then
            S.relicFarm.message = "equipped " .. item
            return true
        end
        task.wait(0.05)
    until os.clock() > dl
    S.relicFarm.message = "equip not confirmed: " .. item
    return false
end

-- Batch cycle with several relics selected: 1) buy every selected relic of this cycle that
-- is not owned, 2) upgrade every owned copy to its tier, 3) farm/open them one by one,
-- 4) once all of them were opened (or are not in stock) start the cycle again.
-- Before this the cheapest relic (Dust) won every round: it was the only one the traces could
-- pay for right away, so the others never got bought.
-- S.relicFarm.plan tells relicTick what the pick is for ("buy" / "upgrade" / "farm").
local function relicPickActive(d, traces)
    local list = selectedRelicList()
    if #list == 0 then return nil, "Select a relic", nil, "need" end
    local rf = S.relicFarm
    if type(rf.cycleDone) ~= "table" then rf.cycleDone = {} end
    local done = rf.cycleDone
    local function tierFor(id)
        local t = math.min(tonumber(rf.upgradeTier) or 3, RC.MAX_TIER or 3)
        local o = tonumber(rf.tierById and rf.tierById[id])
        if o and o < t then t = o end
        return t
    end
    -- 1) buy
    local shortBuy, missing = nil, 0
    for idx, id in ipairs(list) do
        if not done[id] and not bestOwnedRelic(id) then
            local offer = relicStockOffer(d, id)
            if offer then
                local price = tonumber(offer.Price) or math.huge
                if price <= traces then
                    rf.plan = "buy"
                    return id, nil, idx
                end
                if not shortBuy then shortBuy = { id = id, idx = idx, price = price } end
            else
                missing += 1
            end
        end
    end
    -- 2) upgrade (only once nothing is left to buy, so the traces go to the purchases first)
    if not shortBuy then
        for idx, id in ipairs(list) do
            local item, tier = bestOwnedRelic(id)
            if item and tier and tier < tierFor(id) and RC.byId[id] then
                local okC, cost = pcall(function() return RC.upgradeCost(RC.byId[id], tier + 1) end)
                cost = okC and tonumber(cost) or math.huge
                if cost <= traces then
                    rf.plan = "upgrade"
                    return id, nil, idx
                end
            end
        end
    end
    -- 3) farm the owned copies in turn (those at their tier first; a lower one only when the
    -- traces are short, so the cycle never stalls)
    local n = #list
    local start = ((rf.cursor or 0) % n) + 1
    local lower
    for step = 0, n - 1 do
        local idx = ((start - 1 + step) % n) + 1
        local id = list[idx]
        local item, tier = bestOwnedRelic(id)
        if item then
            if (tier or 1) >= tierFor(id) then
                rf.plan = "farm"
                return id, nil, idx
            end
            if not lower then lower = { id = id, idx = idx } end
        end
    end
    if lower then
        rf.plan = "farm"
        return lower.id, nil, lower.idx
    end
    -- 4) nothing owned
    rf.plan = ""
    if shortBuy then
        -- a relic the traces never reach would hold the whole cycle: skip it after 10 min
        local now = os.clock()
        if rf.waitId ~= shortBuy.id then
            rf.waitId, rf.waitSince = shortBuy.id, now
        elseif now - (tonumber(rf.waitSince) or now) > 600 then
            done[shortBuy.id] = true
            rf.waitId = ""
            return nil, "skipped " .. shortBuy.id .. " this cycle (not enough traces for 10 min)", nil, "wait"
        end
        return nil, "Not enough traces for " .. shortBuy.id .. " (need " .. tostring(shortBuy.price) .. ", have " .. tostring(traces) .. ")", shortBuy.idx, "wait"
    end
    if next(done) ~= nil then
        table.clear(done)
        rf.cycles = (tonumber(rf.cycles) or 0) + 1
        return nil, "cycle " .. tostring(rf.cycles) .. " done, buying again", nil, "wait"
    end
    if missing > 0 then return nil, "Waiting for the selected relics in shop", nil, "wait" end
    return nil, "Waiting for shop", nil, "wait"
end

local function relicTick()
    if not S.relicFarm.auto or os.clock() < S.relicFarm.next then return end
    S.relicFarm.next = os.clock() + 0.5
    local _, h, root = body()
    if not h or not root then
        S.relicFarm.message = "no character"
        return
    end
    if h.Health <= 0 then
        S.relicFarm.message = "dead, waiting respawn"
        return
    end

    local okG, d = inv(Remotes.VoidDealerRequest, "Get")
    if okG and type(d) == "table" then S.relic.data = d end
    d = S.relic.data
    if not (d and type(d.Stock) == "table") then
        S.relicFarm.message = "Void Dealer data unavailable"
        return
    end
    local traces = invCount("Void Trace")
    S.relicFarm.traces = traces

    local id = S.relicFarm.activeId
    if not id or not S.relicFarm.selected[id] or S.relicFarm.plan ~= "farm" then
        local picked, msg, idx, why = relicPickActive(d, traces)
        if not picked then
            S.relicFarm.activeId = nil
            S.relicFarm.activeItem = nil
            S.relicFarm.mode = "wait"
            S.relicFarm.phase = "wait"
            S.relicFarm.message = msg or "Waiting for shop"
            if why == "wait" and idx then S.relicFarm.cursor = idx - 1 end
            relicApplyTarget()
            return
        end
        S.relicFarm.activeId = picked
        S.relicFarm.activeItem = nil
        S.relicFarm.cursor = idx or 1
        S.relicFarm.progress, S.relicFarm.required = 0, 0
        id = picked
    end

    local def = RC.byId[id]
    local item, tier = bestOwnedRelic(id)
    local targetTier = math.min(tonumber(S.relicFarm.upgradeTier) or 3, RC.MAX_TIER or 3)
    -- per-relic tier (Trait Farm: Singularity has the most crystals at tier I)
    local tierOvr = S.relicFarm.tierById and S.relicFarm.tierById[id]
    local tierNum = tonumber(tierOvr)
    if tierNum and tierNum < targetTier then targetTier = tierNum end

    -- 1) ready copy -> open it
    if item and relicIsReady(id) then
        S.relicFarm.phase = "open"
        S.relicFarm.mode = "farm"
        relicApplyTarget()
        local before = invCount(item)
        local snap = relicInventorySnapshot()
        local okO = inv(Remotes.VoidDealerRequest, "Open", item)
        local dl = os.clock() + 2.5
        local opened = false
        repeat
            if invCount(item) < before then opened = true; break end
            task.wait(0.08)
        until os.clock() > dl
        if opened then
            local drops = inventoryDrops(snap, relicInventorySnapshot())
            S.relicFarm.opened += 1
            if type(S.relicFarm.cycleDone) == "table" then S.relicFarm.cycleDone[id] = true end
            S.relicFarm.lastResult = "opened " .. item .. (#drops > 0 and (" — " .. table.concat(drops, ", ")) or "")
            S.relicFarm.message = S.relicFarm.lastResult
            S.relicFarm.activeId = nil
            S.relicFarm.activeItem = nil
            S.relicFarm.progress, S.relicFarm.required = 0, 0
        elseif okO then
            S.relicFarm.message = "open not confirmed: " .. item
        else
            S.relicFarm.message = "open failed: " .. item
        end
        S.relicFarm.next = os.clock() + 0.6
        return
    end

    -- 2) no copy -> buy from the current shop stock
    if not item then
        local offer = relicStockOffer(d, id)
        if not offer then
            S.relicFarm.mode = "wait"
            S.relicFarm.phase = "wait"
            S.relicFarm.message = "Waiting for " .. id .. " in shop"
            relicApplyTarget()
            return
        end
        local price = tonumber(offer.Price) or math.huge
        if traces < price then
            S.relicFarm.mode = "wait"
            S.relicFarm.phase = "wait"
            S.relicFarm.message = "Not enough traces for " .. id .. " (need " .. tostring(price) .. ", have " .. tostring(traces) .. ")"
            relicApplyTarget()
            return
        end
        S.relicFarm.mode = "farm"
        S.relicFarm.phase = "buy"
        relicSuspendFarm()
        if not relicGoDealer() then return end
        local itemName = tostring(offer.Item or RC.itemName(id, 1))
        local beforeQ = invCount(itemName)
        S.relicFarm.message = "buying " .. itemName
        local okB = inv(Remotes.VoidDealerRequest, "Buy", offer.Slot)
        local dl = os.clock() + 2.5
        local bought = false
        repeat
            if invCount(itemName) > beforeQ then bought = true; break end
            task.wait(0.08)
        until os.clock() > dl
        if bought then
            S.relicFarm.bought += 1
            S.relicFarm.message = "bought " .. itemName
        elseif okB then
            S.relicFarm.message = "buy not confirmed: " .. itemName
        else
            S.relicFarm.message = "buy failed: " .. itemName
        end
        S.relicFarm.next = os.clock() + 0.5
        return
    end

    -- 3) owned below the chosen tier -> upgrade one tier
    if tier and tier < targetTier and def and S.relicFarm.plan ~= "farm" then
        local nextTier = tier + 1
        local okC, cost = pcall(function() return RC.upgradeCost(def, nextTier) end)
        cost = tonumber(cost) or 0
        if traces < cost then
            S.relicFarm.mode = "wait"
            S.relicFarm.phase = "wait"
            S.relicFarm.message = "Not enough traces to upgrade " .. item .. " (need " .. tostring(cost) .. ")"
            relicApplyTarget()
            return
        end
        S.relicFarm.mode = "farm"
        S.relicFarm.phase = "upgrade"
        relicSuspendFarm()
        if not relicGoDealer() then return end
        local nextName = RC.itemName(id, nextTier)
        local beforeQ, beforeN = invCount(item), invCount(nextName)
        S.relicFarm.message = "upgrading " .. item
        local okU = inv(Remotes.VoidDealerRequest, "Upgrade", item)
        local dl = os.clock() + 2.5
        local upgraded = false
        repeat
            if invCount(item) < beforeQ and invCount(nextName) > beforeN then upgraded = true; break end
            task.wait(0.08)
        until os.clock() > dl
        if upgraded then
            S.relicFarm.message = "upgraded to " .. nextName
        elseif okU then
            S.relicFarm.message = "upgrade not confirmed: " .. item
        else
            S.relicFarm.message = "upgrade failed: " .. item
        end
        S.relicFarm.next = os.clock() + 0.5
        return
    end

    -- 4) equip the best owned copy
    S.relicFarm.mode = "farm"
    S.relicFarm.phase = "equip"
    S.relicFarm.activeItem = item
    if not relicConfirmed(item) then
        relicEquip(item)
        S.relicFarm.next = os.clock() + 0.4
        return
    end

    -- 5) farming: make sure the farm is running on the chosen target and track charge
    S.relicFarm.phase = "farm"
    relicApplyTarget()
    local prog = tonumber(P:GetAttribute("VoidRelicProgress")) or 0
    local need = tonumber(P:GetAttribute("VoidRelicRequired"))
    if not need or need <= 0 then
        need = (def and RC.RARITIES and RC.RARITIES[def.Rarity] and RC.RARITIES[def.Rarity].OpenPoints) or 0
    end
    S.relicFarm.progress, S.relicFarm.required = prog, need
    S.relicFarm.message = "farming " .. item .. " (" .. tostring(prog) .. "/" .. tostring(need) .. ")"
end

--// ===================== BOSS RUSH & DUNGEON TOWER =====================
function RX.arenaMobList(kind)
    local out = {}
    local attr = kind == "rush" and "BossRush" or "Dungeon"
    for _, folderName in ipairs({ "Mobs", "ClientMobs" }) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if m:GetAttribute(attr) == true then
                    local owner = m:GetAttribute("OwnerId")
                    if owner == nil or owner == P.UserId then
                        local root, h = mobModelRoot(m)
                        if root and h and not isTargetDead(m, h) then
                            out[#out + 1] = {
                                model = m,
                                name = m.Name,
                                wave = tonumber(m:GetAttribute("BossRushWave") or m:GetAttribute("DungeonWave")) or 0,
                            }
                        end
                    end
                end
            end
        end
    end
    return out
end

RX["arenaRadius"] = 135

function RX.arenaIslandLoaded()
    -- StreamingEnabled lists the island folder before its parts exist; the arena only counts as
    -- loaded when the parts (arenaCenter/rushAltarPos need BaseParts) are really streamed in.
    return RX.arenaCenter("rush") ~= nil or RX.rushAltarPos() ~= nil
end

-- Streaming fallback: Model:GetPivot() works even with zero BaseParts (empty shell model).
function RX.rushArenaPivot()
    local E = workspace:FindFirstChild("Environment")
    local isl = E and E:FindFirstChild("Rush Altar")
    local arena = isl and isl:FindFirstChild("BossRushArena")
    if not arena then return nil end
    for _, m in ipairs({ arena:FindFirstChild("Boss Rush Keeper"), arena:FindFirstChild("Center"), arena }) do
        if m then
            local ok, cf = pcall(function() return m:GetPivot() end)
            if ok and typeof(cf) == "CFrame" and cf.Position.Magnitude > 0 then
                return cf.Position
            end
        end
    end
    return nil
end

function RX.rushAltarPos()
    local E = workspace:FindFirstChild("Environment")
    local isl = E and E:FindFirstChild("Rush Altar")
    local arena = isl and isl:FindFirstChild("BossRushArena")
    if not arena then return nil end
    for _, nm in ipairs({ "Boss Rush Keeper", "SummonCore", "Center" }) do
        local m = arena:FindFirstChild(nm)
        local p = m and m:FindFirstChildWhichIsA("BasePart", true)
        if p then return p.Position end
    end
    local p = arena:FindFirstChildWhichIsA("BasePart", true)
    return p and p.Position or nil
end

function RX.dungeonTowerPos()
    local I = workspace:FindFirstChild("Interactables")
    local tower = I and I:FindFirstChild("Dungeon Tower")
    local p = tower and tower:FindFirstChildWhichIsA("BasePart", true)
    return p and p.Position or nil
end

function RX.resultOf(res)
    if type(res) == "table" then
        return tostring(res.Result or res[1] or "ok"), res.Detail
    end
    if res == nil then return "ok", nil end
    return tostring(res), nil
end

function RX.nameList(set, maxN)
    local names = {}
    for k in pairs(set or {}) do names[#names + 1] = tostring(k) end
    table.sort(names)
    if maxN and #names > maxN then
        return table.concat(names, ", ", 1, maxN) .. " +" .. tostring(#names - maxN)
    end
    return #names > 0 and table.concat(names, ", ") or "—"
end

function RX.recipeReady(recipe)
    if type(recipe) ~= "table" or #recipe == 0 then return true, nil end
    local missing = {}
    for _, r in ipairs(recipe) do
        local name = tostring(r.Name or r[1] or "")
        local need = tonumber(r.Amount or r[2] or r.Count) or 0
        local have = name == "Gold" and (tonumber(statValue("Gold")) or 0) or invCount(name)
        if have < need then
            missing[#missing + 1] = string.format("%s %s/%s", name, fmtNum(have), fmtNum(need))
        end
    end
    if #missing > 0 then return false, table.concat(missing, ", ") end
    return true, nil
end

-- Suspends the user's farm / bounty automation while a Boss Rush or Dungeon automation owns
-- the character (it has to stay on the Rush Altar island: nothing may travel away).
function RX.farmSuspend()
    if S.arena.snapshot ~= nil then return end
    S.arena.snapshot = {
        running = S.running,
        selected = copySet(S.selected),
        target = S.selectedTarget,
        bountyAuto = S.bounty.auto,
    }
    if S.bounty.autoSet then setBountyAuto(false) end
    if S.bounty.auto then
        setBountyAuto(false)
        pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(false) end end)
    end
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    setRunning(false)
    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    refreshRows()
    pcall(updateLabels)
end

function RX.farmRestore()
    local snap = S.arena.snapshot
    if snap == nil then return end
    S.arena.snapshot = nil
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    if snap then
        if snap.bountyAuto and not S.bounty.auto then
            setBountyAuto(true)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(true) end end)
        end
        S.selected = copySet(snap.selected)
        S.selectedTarget = snap.target
        if S.selectedTarget and not S.selected[S.selectedTarget] then
            S.selectedTarget = next(S.selected)
        end
        refreshRows()
        if snap.running and next(S.selected) ~= nil then
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        else
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
    else
        S.status = "Idle"
        refreshRows()
    end
    pcall(updateLabels)
end

-- Island bounds (Rush Altar: Boss Rush arena on one side, Dungeon Tower on the other).
function RX.islandGuard()
    local a = RX.rushAltarPos()
    local t = RX.dungeonTowerPos()
    if a and t then
        local c = (a + t) * 0.5
        return c, (a - t).Magnitude * 0.5 + 200
    end
    local p = a or t
    return p, 700
end

function RX.arenaBegin(kind)
    S.arena.on = true
    S.arena.kind = kind
    RX.farmSuspend()
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    setRunning(false)
    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
end

function RX.arenaEnd()
    S.arena.on = false
    S.arena.kind = ""
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    setRunning(false)
    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
    refreshRows()
    pcall(updateLabels)
end

function RX.arenaCenter(kind)
    local E = workspace:FindFirstChild("Environment")
    local isl = E and E:FindFirstChild("Rush Altar")
    if not isl then return nil end
    if kind == "rush" then
        local arena = isl:FindFirstChild("BossRushArena")
        for _, nm in ipairs({ "Center", "Floor", "SummonCore" }) do
            local m = arena and arena:FindFirstChild(nm)
            local p = m and (m:IsA("BasePart") and m or m:FindFirstChildWhichIsA("BasePart", true))
            if p then return p.Position end
        end
        return nil
    end
    local interior = isl:FindFirstChild("Interior")
    local ac = interior and interior:FindFirstChild("ArenaCenter")
    local p = ac and (ac:IsA("BasePart") and ac or ac:FindFirstChildWhichIsA("BasePart", true))
    return p and p.Position or nil
end

-- Ground safety (arena modes): the farm keeps CanCollide=false in HumanoidStateType.Physics;
-- when placement stops (cast, dead target, knockback) gravity pulls the root through the
-- 1-stud arena floor. Only acts when the root is clearly below the floor (or falling fast)
-- and never touches the root during a cast cutscene.
function RX.groundSafety()
    local now = os.clock()
    if (S.respawnFixAt or 0) > 0 and now - S.respawnFixAt < 6 then return end
    local ch, h, root = body()
    if not h or not root then return end
    -- During a cast the root is anchored by castGuard: only keep it above the floor, never
    -- release motion or change its state (the cast cutscene must not be disturbed).
    if (RX["castBusy"] and RX["castBusy"]()) or S.castAnchored ~= nil then
        pcall(RX["floorFix"], root, ch, h)
        return
    end
    -- (b) motion active but placeCharacter has not run for >0.15 s: restore collision/state
    if S.motion and (S.motion.root ~= root or now - (S.motion.lastPlaced or 0) > 0.15) then
        releaseMotion()
        ch, h, root = body()
        if not h or not root then return end
    end
    local kind = S.arena.on and S.arena.kind or nil
    local c = kind and RX.arenaCenter(kind) or nil
    local rag = h.HipHeight + root.Size.Y / 2
    local gy = groundYAt(root.Position.X, root.Position.Z, root.Position.Y, ch)
    if not gy then
        -- the root may already be under the floor: cast from the arena/last known ground
        local fromY = root.Position.Y
        if c then fromY = math.max(fromY, c.Y) end
        if S.lastGroundY then fromY = math.max(fromY, S.lastGroundY) end
        if S.lastSafePos then fromY = math.max(fromY, S.lastSafePos.Y) end
        gy = groundYAt(root.Position.X, root.Position.Z, fromY + 20, ch)
    end
    local vy = root.AssemblyLinearVelocity.Y
    -- (a) below the floor or falling fast: back to the top of the ground at the same XZ
    -- (threshold -0.5: never below ground + rootAboveGround - 0.5, same as floorFix)
    if gy and (root.Position.Y < gy + rag - 0.5 or vy < -40) then
        root.CFrame = CFrame.new(root.Position.X, gy + rag + 1, root.Position.Z) * root.CFrame.Rotation
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        if S.motion then S.motion.lastPlaced = now end
    end
    -- (c) far below the arena center: pull the root back to the arena center (+5 in Y)
    if c and root.Position.Y < c.Y - 8 then
        simpleTeleport(Vector3.new(c.X, c.Y + 5, c.Z), c)
        if S.motion then S.motion.lastPlaced = os.clock() end
    end
end

-- Hands the arena wave to the normal farm loop: selects the nearest live arena mob by
-- name and keeps the farm running on it (farmStep never travels while S.arena.on).
function RX.arenaDrive(kind)
    local _, _, root = body()
    if not root then return nil, 0, 0 end
    local list = RX.arenaMobList(kind)
    if #list == 0 then
        releaseMotion()
        if S.holdOn then
            pcall(function() Hold.setAuto(false) end)
            S.holdOn = false
        end
        S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        S.status = "Waiting for wave"
        S.reason = kind
        -- Boss knockbacks can throw the character out of the arena; the server then
        -- ends the run (leave grace). Pull the character back to the arena center.
        local c = RX.arenaCenter(kind)
        if c then
            local flat = Vector3.new(root.Position.X - c.X, 0, root.Position.Z - c.Z)
            if flat.Magnitude > 30 then
                local dir = flat.Magnitude > 0.1 and flat.Unit or Vector3.new(1, 0, 0)
                simpleTeleport(Vector3.new(c.X + dir.X * 10, c.Y + 5, c.Z + dir.Z * 10), c)
            end
        end
        return nil, 0, 0
    end
    local best, bestD, wave = nil, nil, 0
    for _, a in ipairs(list) do
        local _, _, r = mobModelRoot(a.model)
        local d = r and (r.Position - root.Position).Magnitude or 9e9
        if not bestD or d < bestD then best, bestD, wave = a, d, a.wave end
    end
    if not best then return nil, 0, 0 end
    if S.selectedTarget ~= best.name or next(S.selected) ~= best.name then
        S.selected = { [best.name] = true }
        S.selectedTarget = best.name
        S.tried = {}
        S.travel = nil
        S.waitingSince = nil
        if S.targetModel and S.targetModel.Name ~= best.name then
            S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        end
        if os.clock() - (S.arena.lastRow or 0) > 0.5 then
            S.arena.lastRow = os.clock()
            refreshRows()
        end
    end
    if not S.running then
        setRunning(true)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
    end
    return best.name, wave, #list
end

function RX.rushRefreshInfo()
    local ok, res = inv(Remotes.BossRushRequest, "Info")
    local inf = ok and type(res) == "table" and res.Info or nil
    if type(inf) == "table" then
        local R = S.rush
        R.info = inf
        R.active = inf.Active == true
        R.keys = tonumber(inf.Keys) or 0
        R.coins = tonumber(inf.Coins) or 0
        R.clears = tonumber(inf.Clears) or 0
        R.best = tonumber(inf.BestWave) or 0
        R.level = tonumber(inf.Level) or 0
        R.upgrades = inf.Upgrades
        R.recipe = inf.Recipe
    end
    return inf
end

function RX.dungeonRefreshInfo()
    local ok, res = inv(Remotes.DungeonRequest, "Info")
    local inf = ok and type(res) == "table" and res.Info or nil
    if type(inf) == "table" then
        local D = S.dungeon
        D.info = inf
        D.active = inf.Active == true
        D.keys = tonumber(inf.Keys) or 0
        D.best = tonumber(inf.Best) or 0
        D.runs = tonumber(inf.Runs) or 0
        D.nearby = inf.Nearby == true
        D.recipe = inf.Recipe
    end
    return inf
end

function RX.merchantHave(name)
    if name == "Gold" then return tonumber(statValue("Gold")) or 0 end
    return invCount(name)
end

function RX.merchantAutoTick(kind, state)
    if not state.mAuto or os.clock() < (state.mNext or 0) then return end
    state.mNext = os.clock() + 0.6
    local mname = kind == "rush" and "Rush Merchant" or "Dungeon Merchant"
    local info = RX.merchantInfo(mname)
    if not info then
        state.mMsg = "merchant unavailable"
        return
    end
    state.mInfo = info
    local firstMiss, firstMissing
    for _, it in ipairs(info.Items or {}) do
        local ikey = tostring(it.Item or it.Name or "")
        if state.mSel[ikey] and not it.Owned then
            local afford, missing = true, {}
            for _, r in ipairs(it.Requirements or {}) do
                local nm = tostring(r[1] or r.Name or r.Item or "")
                local need = tonumber(r[2] or r.Amount or r.Count) or 0
                local have = RX.merchantHave(nm)
                if have < need then
                    afford = false
                    missing[#missing + 1] = nm .. " " .. fmtNum(have) .. "/" .. fmtNum(need)
                end
            end
            if afford then
                local okB, resB = inv(Remotes.Merchant.BuyMerchantItem, info.Id or mname, it.Key or ikey)
                if okB and resB ~= false then
                    state.mBought += 1
                    state.mMsg = "bought " .. ikey
                    state.mNext = os.clock() + 1.0
                else
                    state.mMsg = "buy failed: " .. ikey .. " (" .. tostring(resB) .. ")"
                end
                return
            elseif not firstMiss then
                firstMiss, firstMissing = ikey, missing
            end
        end
    end
    if firstMiss then
        local short = firstMissing
        if #short > 3 then short = { firstMissing[1], firstMissing[2], firstMissing[3] } end
        state.mMsg = "waiting: " .. firstMiss .. " needs " .. table.concat(short, ", ") .. (#firstMissing > 3 and (" +" .. tostring(#firstMissing - 3)) or "")
    else
        state.mMsg = "nothing selected"
    end
end

function RX.rushUpgradeTick()
    local R = S.rush
    if not R.upAuto or os.clock() < (R.upNext or 0) then return end
    R.upNext = os.clock() + 0.6
    local up = R.upgrades or {}
    local coins = tonumber(R.coins) or 0
    local best, bestLv, bestCost
    for _, u in ipairs(RX.upg) do
        if R.upSel[u.name] == true or R.upSel[u.id] == true then
            local lv = tonumber(up[u.id]) or 0
            if lv < RX.upgMax then
                local cost = tonumber(RX.rushC and RX.rushC.UPGRADE_COSTS and RX.rushC.UPGRADE_COSTS[lv + 1]) or 0
                if cost <= coins and (not bestLv or lv < bestLv) then
                    best, bestLv, bestCost = u, lv, cost
                end
            end
        end
    end
    if not best then
        local anyLeft = false
        for _, u in ipairs(RX.upg) do
            if (R.upSel[u.name] == true or R.upSel[u.id] == true) and (tonumber(up[u.id]) or 0) < RX.upgMax then
                anyLeft = true
            end
        end
        R.upMsg = anyLeft and ("saving coins (" .. fmtNum(coins) .. ")") or "maxed"
        return
    end
    local ok, res = inv(Remotes.BossRushRequest, "Upgrade", best.id)
    local rs = RX.resultOf(res)
    if ok and (rs == "Upgraded" or rs == "Ok" or rs == "ok") then
        R.upBought += 1
        R.upMsg = string.format("upgraded %s %d→%d", best.name, bestLv, bestLv + 1)
        if type(R.upgrades) == "table" then R.upgrades[best.id] = bestLv + 1 end
        R.coins = math.max(0, coins - bestCost)
        R.upNext = os.clock() + 0.35
    else
        R.upMsg = "upgrade failed: " .. rs
        R.upNext = os.clock() + 1.5
    end
end

function RX.rushTick()
    local R = S.rush
    if not (R.auto or R.upAuto or R.mAuto) then
        if S.arena.on and S.arena.kind == "rush" then RX.arenaEnd() end
        if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
        return
    end
    if os.clock() < R.next then return end
    R.next = os.clock() + 0.45
    local ch, h, root = body()
    if not h or not root then return end
    RX.rushRefreshInfo()
    RX.rushUpgradeTick()
    RX.merchantAutoTick("rush", R)
    if not R.auto then
        if S.arena.on and S.arena.kind == "rush" then RX.arenaEnd() end
        if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
        return
    end
    if R.active then
        R.waitActiveUntil = nil
        if not R.wasActive then
            R.wasActive = true
            R.endedAt = nil
            R.startedAt = os.clock()
            R.wave = 0
            RX.arenaBegin("rush")
            R.phase = "fight"
        end
        if S.arena.on and S.arena.kind == "rush" then
            local nm, wave = RX.arenaDrive("rush")
            if nm then
                R.wave = math.max(tonumber(R.wave) or 0, tonumber(wave) or 0)
                R.phase = "fight"
                R.message = string.format("wave %d · %s", R.wave, nm)
            else
                R.message = string.format("wave %d · next wave", R.wave or 0)
            end
        end
        return
    end
    if R.wasActive then
        R.wasActive = false
        R.finished += 1
        S.loot.runs.Rush += 1
        S.loot.dirty = true
        if not (R.endedAt and os.clock() - R.endedAt < 5) then
            local cleared = (tonumber(R.clears) or 0) > (tonumber(R.clearsPrev) or 0)
            R.lastResult = cleared and ("cleared · wave " .. tostring(R.wave or 0)) or ("ended at wave " .. tostring(R.wave or 0))
        end
        R.message = R.lastResult
        RX.arenaEnd()
        if not R.auto then return end
    end
    -- StreamingEnabled: the Rush Altar folder can exist without BaseParts (unstreamed shell),
    -- so only proceed when arenaCenter/rushAltarPos return a real position and we are near it.
    local now = os.clock()
    local pos = RX.arenaCenter("rush") or RX.rushAltarPos()
    local flatDist = nil
    if pos then
        flatDist = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z).Magnitude
    end
    if not pos or (flatDist and flatDist > 300) then
        R.phase = "prepare"
        -- (b) far away or no position: the game's own teleport to Rush Altar, every 8 s
        if now - (R.lastTp or 0) > 8 then
            R.lastTp = now
            R.pivotAt = 0
            fire(Remotes.RequestTeleport, "Rush Altar")
            R.message = "traveling to Rush Altar"
            return
        end
        if not pos then
            -- (c) no parts yet: wait for streaming, then hop with the BossRushArena/Keeper pivot
            -- (Model:GetPivot works without BaseParts) and wait up to ~6 s for the parts
            if (R.pivotAt or 0) > 0 and now - R.pivotAt < 6 then
                R.message = "going to the arena"
                return
            end
            if (R.lastTp or 0) > 0 and now - R.lastTp >= 2 then
                local pv = RX.rushArenaPivot()
                if pv then
                    R.pivotAt = now
                    teleportNearPos(pv)
                    R.message = "going to the arena"
                    return
                end
            end
        end
        R.message = "traveling to Rush Altar"
        return
    end
    -- stand inside the arena (the server refuses Start from outside: "NotInArena")
    if flatDist > 30 then
        if now - (R.lastNear or 0) > 2 then
            R.lastNear = now
            teleportNearPos(pos)
        end
        R.phase = "prepare"
        R.message = "going to the arena"
        return
    end
    if R.waitActiveUntil and os.clock() < R.waitActiveUntil then return end
    R.clearsPrev = tonumber(R.clears) or 0
    if R.keys < 1 then
        if not R.craftKey then
            R.phase = "wait"
            R.message = "no Rush Key (Craft Key off)"
            return
        end
        local ready, missing = RX.recipeReady(R.recipe)
        if not ready then
            R.phase = "wait"
            R.message = "missing materials: " .. tostring(missing)
            return
        end
        R.phase = "craft"
        local okC, resC = inv(Remotes.BossRushRequest, "CraftKey")
        local rs = RX.resultOf(resC)
        if okC and (rs == "Crafted" or rs == "Ok" or rs == "ok") then
            R.message = "crafted Rush Key"
            R.next = os.clock() + 0.5
        else
            R.message = "craft failed: " .. rs
        end
        return
    end
    R.phase = "start"
    -- (d) never ask the server to Start from outside the arena (answers NotInArena)
    local center = RX.arenaCenter("rush") or RX.rushAltarPos()
    local flatNow = center and Vector3.new(root.Position.X - center.X, 0, root.Position.Z - center.Z).Magnitude or nil
    if not center or not flatNow or flatNow > 100 then
        R.phase = "prepare"
        R.message = center and "going to the arena" or "traveling to Rush Altar"
        if center and now - (R.lastNear or 0) > 2 then
            R.lastNear = now
            teleportNearPos(center)
        end
        return
    end
    local okS, resS = inv(Remotes.BossRushRequest, "Start", R.difficulty or "Easy")
    local rs2, detail = RX.resultOf(resS)
    if okS and (rs2 == "Started" or rs2 == "Ok" or rs2 == "ok") then
        R.message = "starting " .. tostring(R.difficulty or "Easy")
        R.waitActiveUntil = os.clock() + 5
        R.next = os.clock() + 1.0
    else
        R.message = "start failed: " .. rs2 .. (detail and (" " .. tostring(detail)) or "")
        R.next = os.clock() + 1.5
    end
end

function RX.dungeonTick()
    local D = S.dungeon
    if not (D.auto or D.mAuto) then
        if S.arena.on and S.arena.kind == "dungeon" then RX.arenaEnd() end
        if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
        return
    end
    if os.clock() < D.next then return end
    D.next = os.clock() + 0.45
    local ch, h, root = body()
    if not h or not root then return end
    RX.dungeonRefreshInfo()
    RX.merchantAutoTick("dungeon", D)
    if not D.auto then
        if S.arena.on and S.arena.kind == "dungeon" then RX.arenaEnd() end
        if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
        return
    end
    if D.active then
        D.waitActiveUntil = nil
        if not D.wasActive then
            D.wasActive = true
            D.startedAt = os.clock()
            D.wave = 0
            RX.arenaBegin("dungeon")
            D.phase = "fight"
        end
        if S.arena.on and S.arena.kind == "dungeon" then
            local nm, wave, count = RX.arenaDrive("dungeon")
            if nm then
                D.wave = math.max(tonumber(D.wave) or 0, tonumber(wave) or 0)
                D.phase = "fight"
                D.message = string.format("wave %d · %s ×%d", D.wave, nm, count or 1)
            else
                D.message = string.format("wave %d · next wave", D.wave or 0)
            end
        end
        return
    end
    if D.wasActive then
        D.wasActive = false
        D.finished += 1
        S.loot.runs.Dungeon += 1
        S.loot.dirty = true
        D.lastResult = "ended at wave " .. tostring(D.wave or 0)
        D.message = D.lastResult
        RX.arenaEnd()
        if not D.auto then return end
    end
    if not RX.arenaIslandLoaded() then
        D.phase = "prepare"
        if os.clock() - (D.lastTp or 0) > 8 then
            D.lastTp = os.clock()
            fire(Remotes.RequestTeleport, "Rush Altar")
        end
        D.message = "traveling to Rush Altar"
        return
    end
    local pos = RX.dungeonTowerPos()
    if pos then
        local flat = Vector3.new(root.Position.X - pos.X, 0, root.Position.Z - pos.Z)
        if flat.Magnitude > 26 then
            if os.clock() - (D.lastNear or 0) > 2 then
                D.lastNear = os.clock()
                teleportNearPos(pos)
            end
            D.phase = "prepare"
            D.message = "going to the Dungeon Tower"
            return
        end
    end
    if D.waitActiveUntil and os.clock() < D.waitActiveUntil then return end
    if D.keys < 1 then
        if not D.craftKey then
            D.phase = "wait"
            D.message = "no Dungeon Key (Craft Key off)"
            return
        end
        local ready, missing = RX.recipeReady(D.recipe)
        if not ready then
            D.phase = "wait"
            D.message = "missing materials: " .. tostring(missing)
            return
        end
        D.phase = "craft"
        local okC, resC = inv(Remotes.DungeonRequest, "CraftKey")
        local rs = RX.resultOf(resC)
        if okC and (rs == "Crafted" or rs == "Ok" or rs == "ok") then
            D.message = "crafted Dungeon Key"
            D.next = os.clock() + 0.5
        else
            D.message = "craft failed: " .. rs
        end
        return
    end
    D.phase = "start"
    local okS, resS = inv(Remotes.DungeonRequest, "Start")
    local rs2, detail = RX.resultOf(resS)
    if okS and (rs2 == "Started" or rs2 == "Ok" or rs2 == "ok") then
        D.message = "starting run"
        D.waitActiveUntil = os.clock() + 5
        D.next = os.clock() + 1.0
    else
        D.message = "start failed: " .. rs2 .. (detail and (" " .. tostring(detail)) or "")
        D.next = os.clock() + 1.5
    end
end

function RX.leaveRun(kind)
    if kind == "rush" then
        pcall(function() Remotes.BossRush:FireServer("Quit") end)
        pcall(function() inv(Remotes.BossRushRequest, "Leave") end)
    else
        pcall(function() Remotes.Dungeon:FireServer("Quit") end)
        pcall(function() inv(Remotes.DungeonRequest, "Leave") end)
    end
end

setRushAuto = function(v)
    if S.worldboss.active then RX["wbEnd"]() end
    if S.voidp.active then RX["vpEnd"]() end
    v = v == true
    local R = S.rush
    if R.auto == v then return end
    if v then
        if S.relicFarm.auto and setRelicFarm then
            setRelicFarm(false)
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
        end
        if S.fish.auto then
            S.fish.auto = false
            pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(false) end end)
        end
        if setDungeonAuto and S.dungeon.auto then setDungeonAuto(false) end
        R.auto = true
        R.phase = "prepare"
        R.message = "starting"
        R.lastResult = ""
        R.wasActive = false
        R.wave = 0
        R.finished = 0
        R.next = 0
        R.lastTp = 0
        R.lastNear = 0
        R.pivotAt = 0
        R.waitActiveUntil = nil
        R.clearsPrev = tonumber(R.clears) or 0
        RX.farmSuspend()
    else
        R.auto = false
        R.phase = "idle"
        R.message = "stopped"
        R.wasActive = false
        R.waitActiveUntil = nil
        if (S.arena.on and S.arena.kind == "rush") or R.active then
            RX.arenaEnd()
            if R.active then RX.leaveRun("rush") end
        end
        if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
    end
end

setDungeonAuto = function(v)
    if S.worldboss.active then RX["wbEnd"]() end
    if S.voidp.active then RX["vpEnd"]() end
    v = v == true
    local D = S.dungeon
    if D.auto == v then return end
    if v then
        if S.relicFarm.auto and setRelicFarm then
            setRelicFarm(false)
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
        end
        if S.fish.auto then
            S.fish.auto = false
            pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(false) end end)
        end
        if setRushAuto and S.rush.auto then setRushAuto(false) end
        D.auto = true
        D.phase = "prepare"
        D.message = "starting"
        D.lastResult = ""
        D.wasActive = false
        D.wave = 0
        D.finished = 0
        D.next = 0
        D.lastTp = 0
        D.lastNear = 0
        D.waitActiveUntil = nil
        D.runsPrev = tonumber(D.runs) or 0
        RX.farmSuspend()
    else
        D.auto = false
        D.phase = "idle"
        D.message = "stopped"
        D.wasActive = false
        D.waitActiveUntil = nil
        if (S.arena.on and S.arena.kind == "dungeon") or D.active then
            RX.arenaEnd()
            if D.active then RX.leaveRun("dungeon") end
        end
        if not (S.rush.auto or S.dungeon.auto) then RX.farmRestore() end
    end
end

--// ===================== ESP =====================
local function rebuildNameSets()
    MOB_NAMES, BOSS_NAMES = {}, {}
    for _, m in ipairs(MOBS) do MOB_NAMES[m.name] = true end
    for _, b in ipairs(BOSSES) do BOSS_NAMES[b.name] = true end
end
rebuildNameSets()

local function clearEsp()
    for _, d in ipairs(S.esp.drawings) do
        pcall(function() d:Remove() end)
    end
    S.esp.drawings = {}
end

local function espTick()
    if not S.esp.mobs and not S.esp.bosses then
        if #S.esp.drawings > 0 then clearEsp() end
        return
    end
    clearEsp()
    if type(Drawing) ~= "table" then return end
    local cam = workspace.CurrentCamera
    local _, _, root = body()
    if not cam or not root then return end
    for _, folderName in ipairs({ "Mobs", "ClientMobs" }) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                local want = (BOSS_NAMES[m.Name] and S.esp.bosses) or (MOB_NAMES[m.Name] and S.esp.mobs)
                if want then
                    local r, h = mobModelRoot(m)
                    if r and h and h.Health > 0 then
                        local okS, sp = pcall(function() return cam:WorldToViewportPoint(r.Position) end)
                        if okS and sp.Z > 0 then
                            local txt = Drawing.new("Text")
                            txt.Text = string.format("%s  %d/%d  %dm", m.Name, math.floor(h.Health), math.floor(h.MaxHealth),
                                math.floor((root.Position - r.Position).Magnitude))
                            txt.Size = 13
                            txt.Color = BOSS_NAMES[m.Name] and Color3.fromRGB(255, 170, 80) or Color3.fromRGB(235, 235, 235)
                            txt.Outline = true
                            txt.Position = Vector2.new(sp.X - 20, sp.Y - 22)
                            txt.Visible = true
                            S.esp.drawings[#S.esp.drawings + 1] = txt
                        end
                    end
                end
            end
        end
    end
end

--// ===================== LABELS (PERIODIC REFRESH) =====================
local nextInfoRefresh = 0
local function refreshInfo()
    if os.clock() < nextInfoRefresh then return end
    nextInfoRefresh = os.clock() + 3
    -- Traits
    local okT, td = inv(Remotes.TraitRequest, "Get")
    if okT and type(td) == "table" then
        S.trait.data = td
        local eq = traitEquippedList(td)
        if #eq == 0 then eq = { "—" } end
        local eqSig = table.concat(eq, "|")
        if eqSig ~= (S.trait.eqSig or "") then
            S.trait.eqSig = eqSig
            if S.trait.target == "" or not table.find(eq, S.trait.target) then
                S.trait.target = eq[1]
            end
            if ui.traitSlotDropdown then
                S.trait.silent = true
                pcall(function()
                    ui.traitSlotDropdown:SetValues(eq)
                    ui.traitSlotDropdown:SetValue(S.trait.target)
                end)
                S.trait.silent = false
            end
        end
        local cur = traitCurrent(td, S.trait.target)
        local pLegend = td.Pity and (td.Pity.Legendary or 0) or 0
        local pMyth = td.Pity and (td.Pity.Mythic or 0) or 0
        if ui.traitCrystalsRow then ui.traitCrystalsRow:SetValue(fmtNum(td.Crystals or 0)) end
        if ui.traitRoutineRow then
            ui.traitRoutineRow:SetValue(S.trait.routine and tostring(S.trait.routineMsg) or "off")
        end
        if ui.traitGoldRow then ui.traitGoldRow:SetValue(fmtNum(td.Gold or 0)) end
        if ui.traitPityRow then
            ui.traitPityRow:SetChips({
                { Text = "L", Value = tostring(tonumber(pLegend) or 0), Tone = "Warning" },
                { Text = "M", Value = tostring(tonumber(pMyth) or 0), Tone = "Danger" },
            })
        end
        if ui.traitTile then
            ui.traitTile:SetLabel("trait", "Trait (" .. tostring(S.trait.target ~= "" and S.trait.target or "—") .. ")")
            ui.traitTile:Set("trait", tostring(cur or "—"))
        end
        if ui.traitStatusRow then
            local tmsg = S.trait.message
            ui.traitStatusRow:SetValue(tmsg ~= "" and tmsg or "—", tmsg ~= "" and "Neutral" or "Muted")
        end
    end
    -- Fishing bag count
    if not S.fish.auto then S.fish.bag = fishCount() end
    -- Relic
    local okV, vd = inv(Remotes.VoidDealerRequest, "Get")
    if okV and type(vd) == "table" then
        S.relic.data = vd
        if ui.relicTracesRow then ui.relicTracesRow:SetValue(fmtNum(vd.Traces or 0)) end
        if ui.relicRotationBadge then ui.relicRotationBadge:SetValue(tostring(vd.Rotation or "—"), "Neutral") end
        if ui.relicStockList then
            local stockItems = {}
            for _, st in ipairs(vd.Stock or {}) do
                local bought = st.Bought == true
                stockItems[#stockItems + 1] = {
                    Name = tostring(st.Item),
                    Value = tostring(tonumber(st.Price) or 0) .. " Traces",
                    Dim = bought,
                    Tag = bought and "[bought]" or nil,
                    Tone = bought and "Muted" or "Gold",
                }
            end
            ui.relicStockList:SetItems(stockItems)
        end
        if ui.relicStatusRow then
            local rmsg = S.relicFarm.message
            local rtone = S.relicFarm.auto and "Success" or (rmsg ~= "" and "Neutral" or "Muted")
            ui.relicStatusRow:SetValue(rmsg ~= "" and rmsg or "idle", rtone)
        end
    end
    if ui.relicActiveRow then
        local act = S.relicFarm.activeItem or S.relicFarm.activeId
        ui.relicActiveRow:SetValue(act ~= nil and tostring(act) or "—", act ~= nil and "Neutral" or "Muted")
    end
    if ui.relicCard then
        if S.relicFarm.auto and (tonumber(S.relicFarm.required) or 0) > 0 then
            local title = S.relicFarm.activeItem or S.relicFarm.activeId or "Relic"
            ui.relicCard:Set(tostring(title), tonumber(S.relicFarm.progress) or 0, tonumber(S.relicFarm.required) or 0)
        else
            ui.relicCard:Set("Relic", nil, nil)
        end
    end
    if ui.relicOpenedRow then
        ui.relicOpenedRow:SetValue(tostring(tonumber(S.relicFarm.opened) or 0))
    end
    -- Boss Rush
    RX.rushRefreshInfo()
    local R = S.rush
    if ui.rushTiles then
        ui.rushTiles:Set("wave", R.active and tostring(tonumber(R.wave) or 0) or "—")
        ui.rushTiles:Set("keys", tostring(tonumber(R.keys) or 0))
        ui.rushTiles:Set("coins", fmtNum(tonumber(R.coins) or 0), "Gold")
        ui.rushTiles:Set("clears", tostring(tonumber(R.clears) or 0))
    end
    if ui.rushBestRow then ui.rushBestRow:SetValue(tostring(tonumber(R.best) or 0)) end
    if ui.rushStatusRow then
        ui.rushStatusRow:SetValue(R.message ~= "" and R.message or "—", R.message ~= "" and "Neutral" or "Muted")
    end
    if ui.rushLastRow then
        ui.rushLastRow:SetValue(R.lastResult ~= "" and R.lastResult or "—", R.lastResult ~= "" and "Neutral" or "Muted")
    end
    if ui.rushUpChips then
        local chips = {}
        for _, u in ipairs(RX.upg) do
            local lv = tonumber(R.upgrades and R.upgrades[u.id]) or 0
            chips[#chips + 1] = { Text = u.name, Value = tostring(lv), Tone = (lv >= RX.upgMax) and "Success" or (lv > 0 and "Neutral" or "Muted") }
        end
        ui.rushUpChips:SetItems(chips)
    end

    -- Dungeon
    RX.dungeonRefreshInfo()
    local D = S.dungeon
    if ui.dungeonTiles then
        ui.dungeonTiles:Set("wave", D.active and tostring(tonumber(D.wave) or 0) or "—")
        ui.dungeonTiles:Set("keys", tostring(tonumber(D.keys) or 0))
        ui.dungeonTiles:Set("runs", tostring(tonumber(D.runs) or 0))
        ui.dungeonTiles:Set("best", tostring(tonumber(D.best) or 0))
    end
    if ui.dungeonStatusRow then
        ui.dungeonStatusRow:SetValue(D.message ~= "" and D.message or "—", D.message ~= "" and "Neutral" or "Muted")
    end
    if ui.dungeonLastRow then
        ui.dungeonLastRow:SetValue(D.lastResult ~= "" and D.lastResult or "—", D.lastResult ~= "" and "Neutral" or "Muted")
    end

end

local function refreshAllLabels()
    pcall(updateLabels)
    -- Bounties
    local b = S.bounty.data
    local activeBounty = b and type(b.Active) == "table" and b.Active
    local hasActive = activeBounty and (activeBounty.Key or activeBounty.Mob)
    if ui.bountyCard then
        if hasActive then
            ui.bountyCard:Set(tostring(activeBounty.Key or activeBounty.Mob), tonumber(activeBounty.Progress) or 0, tonumber(activeBounty.Goal) or 0)
        else
            ui.bountyCard:Set("No active bounty", nil, nil)
        end
    end
    local offerItems = {}
    if b and type(b.Offers) == "table" then
        for _, off in ipairs(b.Offers) do
            local key = type(off) == "table" and (off.Key or off.Mob) or off
            local cfg = BOUNTY_BY_KEY[key]
            offerItems[#offerItems + 1] = { Name = tostring(key), Value = cfg and fmtNum(cfg.Gold) or "—" }
        end
    end
    if ui.bountyOffers then ui.bountyOffers:SetItems(offerItems) end
    local done = b and (b.Completed or 0) or 0
    local inSec = (b and b.OffersRefreshAt and b.Now) and math.max(0, (b.OffersRefreshAt - b.Now)) or 0
    if ui.bountyFooter then
        ui.bountyFooter:Set(1, "Completed: " .. tostring(done))
        ui.bountyFooter:Set(2, "New offer in: " .. Fmt.Time(inSec))
    end
    -- Quests
    local d, w = S.quests.daily, S.quests.weekly
    if ui.questsTiles then
        ui.questsTiles:Set("daily", tostring(type(d) == "table" and #d or 0))
        ui.questsTiles:Set("weekly", tostring(type(w) == "table" and #w or 0))
        ui.questsTiles:Set("claimed", S.quests.last ~= "" and S.quests.last or tostring(S.quests.goldenClaimed))
    end
    if ui.passRow then
        local auto = S.quests.auto
        ui.passRow:SetValue(auto and "auto claiming" or "manual", auto and "Success" or "Neutral")
    end
    -- Races
    local race = tostring(statValue("Race") or "—")
    local ess = invCount("Essence of Rebirth")
    if ui.raceRow then ui.raceRow:SetValue(race) end
    if ui.raceEssencesRow then ui.raceEssencesRow:SetValue(tostring(ess)) end
    if ui.raceBadge then
        local badgeTone = S.race.auto and "Success" or (S.race.message ~= "" and "Neutral" or "Muted")
        ui.raceBadge:SetValue(S.race.message ~= "" and S.race.message or "idle", badgeTone)
    end
    -- Fishing
    if ui.fishBagCard then
        ui.fishBagCard:Set("Fish in bag", tonumber(S.fish.bag) or 0, tonumber(S.fish.limit) or 100)
    end
    if ui.fishSoldRow then ui.fishSoldRow:SetValue(tostring(tonumber(S.fish.sold) or 0)) end
    if ui.fishStatusRow then
        ui.fishStatusRow:SetValue(S.fish.message ~= "" and S.fish.message or "—", S.fish.message ~= "" and "Neutral" or "Muted")
    end
    -- Player
    local level = tonumber(statValue("Level")) or 0
    local gold = tonumber(statValue("Gold")) or 0
    if ui.playerTiles then
        ui.playerTiles:Set("level", tostring(level))
        ui.playerTiles:Set("gold", fmtNum(gold), "Gold")
        ui.playerTiles:Set("goldh", fmtNum(S.tracker.goldPerHour))
        ui.playerTiles:Set("kills", tostring(S.kills or 0))
    end
    if ui.pRaceRow then ui.pRaceRow:SetValue(race) end
    if ui.pWeaponRow then ui.pWeaponRow:SetValue(tostring(statValue("CurrentWeapon") or "—")) end
    if ui.pFruitRow then ui.pFruitRow:SetValue(tostring(statValue("CurrentFruit") or "—")) end
    if ui.pPowerRow then ui.pPowerRow:SetValue(tostring(statValue("CurrentPower") or "—")) end
    if ui.pTimeRow then
        local mins = math.floor((os.clock() - S.tracker.t0) / 60)
        ui.pTimeRow:SetValue(tostring(mins) .. " min")
    end
end

--// read-only debug handle for tests/tools (kit audit, UI state); not used by the script logic
if rawget(GLOBAL_ENV, "FrutuosoDev") == true then
    GLOBAL_ENV.__frutuosoBladeDebug = {
        RX = RX,
        kit = UI,
        ui = ui,
        state = S,
        refreshAllLabels = refreshAllLabels,
        refreshInfo = refreshInfo,
        refreshSkills = refreshSkills,
        refreshWeapons = refreshWeapons,
        updateLabels = updateLabels,
    }
end

local function trackerTick()
    local now = os.clock()
    local gold = tonumber(statValue("Gold")) or 0
    local T = S.tracker
    if T.goldPrev == nil then
        -- primeira leitura: usa o gold atual como baseline (antes ficava 0 e o total virava "gold/h")
        T.goldPrev = gold
        T.t0 = now
        T.earned = 0
        T.goldPerHour = 0
        return
    end
    local delta = gold - T.goldPrev
    T.goldPrev = gold
    if delta > 0 then T.earned += delta end
    local elapsed = now - T.t0
    if elapsed > 5 then
        T.goldPerHour = T.earned / elapsed * 3600
    end
end

--// ===================== HEADLESS CONTROL =====================
do
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoBladeState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
local guiParent = P:WaitForChild("PlayerGui")
if typeof(gethui) == "function" then
    local ok, hidden = pcall(gethui)
    if ok and hidden then guiParent = hidden end
end
stateGui.Parent = guiParent

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoBladeControl"
control.Parent = stateGui
GLOBAL_ENV.__FrutuosoBladeControl = control

local function unload()
    if not S.alive then return true end
    pcall(function() if RX["perfRestore"] then RX["perfRestore"]() end end)
    S.alive = false
    S.running = false
    S.bounty.auto = false
    S.fish.auto = false
    S.quests.auto = false
    S.trait.auto = false
    S.race.auto = false
    S.relic.auto = false
    if S.relicFarm.auto then
        S.relicFarm.auto = false
        pcall(function() relicFarmRestore(true) end)
    end
    S.rush.auto = false
    S.rush.upAuto = false
    S.rush.mAuto = false
    S.dungeon.auto = false
    S.dungeon.mAuto = false
    S.arena.snapshot = nil
    if S.arena.on then pcall(RX.arenaEnd) end
    S.chest.auto = false
    if S.worldboss.auto or S.worldboss.active then
        S.worldboss.auto = false
        pcall(RX["wbEnd"])
    end
    S.worldboss.snapshot = nil
    if S.voidp.auto or S.voidp.active then
        S.voidp.auto = false
        pcall(RX["vpEnd"])
    end
    S.voidp.snapshot = nil
    S.selected = {}
    S.selectedTarget = nil
    S.running = false
    if S.castAnchored then
        if S.castAnchored.Parent then pcall(function() S.castAnchored.Anchored = false end) end
        S.castAnchored = nil
    end
    releaseMotion()
    pcall(function() Hold.setAuto(false) end)
    S.holdOn = false
    clearEsp()
    pcall(function() UI:Destroy() end)
    for _, conn in ipairs(S.connections) do
        pcall(function() conn:Disconnect() end)
    end
    table.clear(S.connections)
    if rawget(GLOBAL_ENV, "__FrutuosoBladeControl") == control then
        GLOBAL_ENV.__FrutuosoBladeControl = nil
    end
    if rawget(GLOBAL_ENV, "__frutuosoBladeDebug") then
        GLOBAL_ENV.__frutuosoBladeDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() RunService:UnbindFromRenderStep("FrutuosoBladeVisFix") end)
    pcall(function() Library:Unload() end)
    return true
end

local function statusTable()
    local _, _, root = body()
    local th, tr = S.targetHum, S.targetRoot
    return {
        alive = S.alive,
        running = S.running,
        status = S.status,
        reason = S.reason,
        target = S.selectedTarget,
        selected = (function()
            local arr = {}
            for nm in pairs(S.selected) do arr[#arr + 1] = nm end
            table.sort(arr)
            return arr
        end)(),
        weapon = S.weapon.current,
        weaponList = S.weapon.list,
        weaponSkills = S.weapon.skills,
        weaponSelected = S.weapon.selected,
        weaponAuto = S.weapon.auto,
        weaponCasts = S.weapon.castCount or 0,
        farmType = S.farmType,
        distance = S.distance,
        height = S.height,
        autoM1 = S.autoM1,
        autoTravel = S.autoTravel,
        kills = S.kills,
        level = tonumber(statValue("Level")) or 0,
        gold = tonumber(statValue("Gold")) or 0,
        goldPerHour = S.tracker.goldPerHour,
        race = tostring(statValue("Race") or ""),
        fishAuto = S.fish.auto,
        fishSell = S.fish.sell,
        fishLimit = S.fish.limit,
        fishBag = S.fish.bag,
        fishSold = S.fish.sold,
        fishPhase = S.fish.phase,
        fishMessage = S.fish.message,
        fishFired = S.fish.fired,
        bountyAuto = S.bounty.auto,
        bountyAutoSet = S.bounty.autoSet,
        bountyLastMsg = S.bounty.lastMsg,
        bountyActive = S.bounty.activeKey,
        questsAuto = S.quests.auto,
        traitAuto = S.trait.auto,
        traitTarget = S.trait.target,
        raceAuto = S.race.auto,
        raceTargets = S.race.targets,
        raceTarget = S.race.target,
        raceList = S.race.list,
        relicAuto = S.relicFarm.auto,
        relicFarm = {
            auto = S.relicFarm.auto,
            phase = S.relicFarm.phase,
            mode = S.relicFarm.mode,
            activeId = S.relicFarm.activeId,
            activeItem = S.relicFarm.activeItem,
            target = S.relicFarm.target,
            targets = S.relicFarm.targets,
            upgrade = S.relicFarm.upgrade,
            upgradeTier = S.relicFarm.upgradeTier,
            useBounties = S.relicFarm.useBounties,
            message = S.relicFarm.message,
            lastResult = S.relicFarm.lastResult,
            opened = S.relicFarm.opened,
            bought = S.relicFarm.bought,
            progress = S.relicFarm.progress,
            required = S.relicFarm.required,
            traces = S.relicFarm.traces,
            displaced = S.relicFarm.displaced,
            equippedByUs = S.relicFarm.equippedByUs,
            selected = (function()
                local arr = {}
                for id in pairs(S.relicFarm.selected or {}) do arr[#arr + 1] = id end
                table.sort(arr)
                return arr
            end)(),
            relayData = S.relic.data,
        },
        arena = { on = S.arena.on, kind = S.arena.kind },
        worldBoss = { auto = S.worldboss.auto, active = S.worldboss.active, present = S.worldboss.present, name = S.worldboss.name, message = S.worldboss.message },
        chest = { auto = S.chest.auto, opened = S.chest.opened, keys = S.chest.keys, season = S.chest.season, message = S.chest.message },
        rushAuto = S.rush.auto,
        rush = {
            auto = S.rush.auto, phase = S.rush.phase, message = S.rush.message, lastResult = S.rush.lastResult,
            active = S.rush.active, wave = S.rush.wave, keys = S.rush.keys, coins = S.rush.coins,
            clears = S.rush.clears, best = S.rush.best, difficulty = S.rush.difficulty, craftKey = S.rush.craftKey,
            upAuto = S.rush.upAuto, upMsg = S.rush.upMsg, upBought = S.rush.upBought,
            upSel = (function() local arr = {} for k in pairs(S.rush.upSel or {}) do arr[#arr + 1] = k end table.sort(arr) return arr end)(),
            upgrades = S.rush.upgrades,
            mAuto = S.rush.mAuto, mMsg = S.rush.mMsg, mBought = S.rush.mBought,
            mSel = (function() local arr = {} for k in pairs(S.rush.mSel or {}) do arr[#arr + 1] = k end table.sort(arr) return arr end)(),
            finished = S.rush.finished,
        },
        dungeonAuto = S.dungeon.auto,
        dungeon = {
            auto = S.dungeon.auto, phase = S.dungeon.phase, message = S.dungeon.message, lastResult = S.dungeon.lastResult,
            active = S.dungeon.active, wave = S.dungeon.wave, keys = S.dungeon.keys, best = S.dungeon.best,
            runs = S.dungeon.runs, nearby = S.dungeon.nearby, craftKey = S.dungeon.craftKey, finished = S.dungeon.finished,
            mAuto = S.dungeon.mAuto, mMsg = S.dungeon.mMsg, mBought = S.dungeon.mBought,
            mSel = (function() local arr = {} for k in pairs(S.dungeon.mSel or {}) do arr[#arr + 1] = k end table.sort(arr) return arr end)(),
        },
        holding = S.holdOn == true,
        motion = S.motion ~= nil,
        targetHealth = th and th.Health or nil,
        targetDistance = (root and tr) and (root.Position - tr.Position).Magnitude or nil,
        targetPos = tr and { tr.Position.X, tr.Position.Y, tr.Position.Z } or nil,
        lastDest = S.lastDest,
        lastGroundY = S.lastGroundY,
        rootPos = root and { root.Position.X, root.Position.Y, root.Position.Z } or nil,
        bountyData = S.bounty.data,
        relicData = S.relic.data,
        traitData = S.trait.data,
        diagLog = S.diagLog,
        badTargets = (function()
            local n = 0
            local now = os.clock()
            for _, exp in pairs(S.badTargets) do if exp > now then n += 1 end end
            return n
        end)(),
    }
end

control.OnInvoke = function(action, data)
    if action == "Status" then
        return statusTable()
    elseif action == "Catalog" then
        return { mobs = MOBS, bosses = BOSSES, bounties = BOUNTIES }
    elseif action == "Select" then
        if type(data) == "table" and data.targets then
            S.bounty.autoSet = false
            S.selected = {}
            for _, nm in ipairs(data.targets) do
                if ROWS[nm] then S.selected[nm] = true end
            end
            releaseMotion()
            if S.holdOn then
                pcall(function() Hold.setAuto(false) end)
                S.holdOn = false
            end
            resetFarmProgress()
            S.selectedTarget = nil
            S.status = S.running and "Searching target" or "Ready"
            S.reason = ""
            refreshRows()
            pcall(updateLabels)
            return true
        end
        if type(data) == "table" then data = data[1] or data.name end
        local ok = selectTarget(tostring(data))
        return ok
    elseif action == "Start" then
        if type(data) == "table" and data.target then selectTarget(tostring(data.target), true) end
        if next(S.selected) == nil then return false, "no target" end
        setRunning(true)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        return true
    elseif action == "Pause" then
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        return true
    elseif action == "Configure" and type(data) == "table" then
        if type(data.targets) == "table" then
            S.bounty.autoSet = false
            S.selected = {}
            for _, nm in ipairs(data.targets) do
                if ROWS[nm] then S.selected[nm] = true end
            end
            releaseMotion()
            if S.holdOn then
                pcall(function() Hold.setAuto(false) end)
                S.holdOn = false
            end
            resetFarmProgress()
            S.selectedTarget = nil
            S.status = S.running and "Searching target" or "Ready"
            S.reason = ""
            refreshRows()
            pcall(updateLabels)
        elseif data.target then
            selectTarget(tostring(data.target), true)
        end
        if data.farmType then
            S.farmType = tostring(data.farmType)
            pcall(function() if ui.typeDropdown then ui.typeDropdown:SetValue(S.farmType) end end)
        end
        if data.distance then
            S.distance = tonumber(data.distance) or S.distance
            pcall(function() if ui.distanceSlider then ui.distanceSlider:SetValue(S.distance) end end)
        end
        if data.height then
            S.height = tonumber(data.height) or S.height
            pcall(function() if ui.heightSlider then ui.heightSlider:SetValue(S.height) end end)
        end
        if data.autoM1 ~= nil then
            S.autoM1 = data.autoM1 == true
            pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(S.autoM1) end end)
        end
        if data.autoTravel ~= nil then
            S.autoTravel = data.autoTravel == true
            pcall(function() if ui.travelToggle then ui.travelToggle:SetValue(S.autoTravel) end end)
        end
        if data.fishAuto ~= nil then
            S.fish.silent = true
            pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(data.fishAuto == true) end end)
            S.fish.silent = false
            S.fish.auto = data.fishAuto == true
            S.fish.next = 0
            S.fish.lastTp = 0
            S.fish.phase = "idle"
            S.fish.message = ""
        end
        if data.fishSell ~= nil then
            S.fish.sell = data.fishSell == true
            pcall(function() if ui.fishSellToggle then ui.fishSellToggle:SetValue(S.fish.sell) end end)
        end
        if data.fishLimit then
            S.fish.limit = tonumber(data.fishLimit) or S.fish.limit
            pcall(function() if ui.fishLimitSlider then ui.fishLimitSlider:SetValue(S.fish.limit) end end)
        end
        if type(data.bountyFarm) == "table" then
            local sel = {}
            for _, k in ipairs(data.bountyFarm) do sel[tostring(k)] = true end
            S.bounty.set = sel
            S.bounty.next = 0
            if ui.bountyDropdown then pcall(function() ui.bountyDropdown:SetValue(sel) end) end
        end
        if data.bountyAuto ~= nil then
            S.bounty.silent = true
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(data.bountyAuto == true) end end)
            S.bounty.silent = false
            setBountyAuto(data.bountyAuto == true)
        end
        if data.questsAuto ~= nil then
            S.quests.auto = data.questsAuto == true
            S.quests.next = 0
            pcall(function() if ui.questsToggle then ui.questsToggle:SetValue(S.quests.auto) end end)
        end
        if data.traitAuto ~= nil then
            S.trait.auto = data.traitAuto == true
            S.trait.next = 0
            pcall(function() if ui.traitAutoToggle then ui.traitAutoToggle:SetValue(S.trait.auto) end end)
        end
        if data.raceTarget or data.raceTargets then
            local sel = {}
            if type(data.raceTargets) == "table" then
                for _, nm in ipairs(data.raceTargets) do sel[tostring(nm)] = true end
            end
            if data.raceTarget then sel[tostring(data.raceTarget)] = true end
            S.race.targets = {}
            for nm in pairs(sel) do S.race.targets[nm] = true end
            S.race.target = ""
            for _, nm in ipairs(S.race.list) do
                if S.race.targets[nm] then
                    S.race.target = nm
                    break
                end
            end
            if ui.raceDropdown then
                pcall(function() ui.raceDropdown:SetValue(sel) end)
            end
            S.race.next = 0
        end
        if data.raceAuto ~= nil then
            S.race.auto = data.raceAuto == true
            S.race.next = 0
            pcall(function() if ui.raceAutoToggle then ui.raceAutoToggle:SetValue(S.race.auto) end end)
        end
        if data.relicAuto ~= nil then
            setRelicFarm(data.relicAuto == true)
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(S.relicFarm.auto) end end)
        end
        if type(data.relicFarm) == "table" then
            local rf = data.relicFarm
            if type(rf.relics) == "table" then
                S.relicFarm.selected = {}
                for _, id in ipairs(rf.relics) do
                    if RC and RC.byId[tostring(id)] then S.relicFarm.selected[tostring(id)] = true end
                end
                S.relicFarm.cursor = 0
                pcall(function()
                    if ui.relicSelect then
                        local map = {}
                        for id in pairs(S.relicFarm.selected) do map[id] = true end
                        ui.relicSelect:SetValue(map)
                    end
                end)
            end
            if rf.target then
                local tg = tostring(rf.target)
                if tg == "" or tg == "Bounties" or tg == "—" then
                    -- empty / "Bounties" means: no mob target (Bounties mode)
                    if tg == "Bounties" then S.relicFarm.useBounties = true end
                    S.relicFarm.target = ""
                    S.relicFarm.targets = {}
                    pcall(function() if ui.relicTargetDropdown then ui.relicTargetDropdown:SetValue({}) end end)
                    if tg == "Bounties" then
                        pcall(function() if ui.relicBountiesToggle then ui.relicBountiesToggle:SetValue(true) end end)
                    end
                else
                    S.relicFarm.target = RX.targetName[tg] or tg
                    S.relicFarm.targets = { S.relicFarm.target }
                    S.relicFarm.useBounties = false
                    local label = RX.targetLabel[S.relicFarm.target] or tg
                    pcall(function() if ui.relicTargetDropdown then ui.relicTargetDropdown:SetValue({ [label] = true }) end end)
                    pcall(function() if ui.relicBountiesToggle then ui.relicBountiesToggle:SetValue(false) end end)
                end
            end
            if rf.useBounties ~= nil then
                local on = rf.useBounties ~= false
                S.relicFarm.useBounties = on
                if on then
                    S.relicFarm.target = ""
                    S.relicFarm.targets = {}
                    pcall(function() if ui.relicTargetDropdown then ui.relicTargetDropdown:SetValue({}) end end)
                end
                pcall(function() if ui.relicBountiesToggle then ui.relicBountiesToggle:SetValue(on) end end)
            end
            if rf.upgradeTier ~= nil or rf.upgrade ~= nil then
                local tier = tonumber(rf.upgradeTier)
                if not tier then
                    local map = { I = 1, II = 2, III = 3 }
                    tier = map[tostring(rf.upgradeTier or "")]
                end
                if not tier and rf.upgrade ~= nil then tier = (rf.upgrade == true) and 3 or 1 end
                tier = math.max(1, math.min(3, tonumber(tier) or 3))
                S.relicFarm.upgradeTier = tier
                S.relicFarm.upgrade = tier > 1
                pcall(function()
                    if ui.relicUpgradeDropdown then
                        ui.relicUpgradeDropdown:SetValue(({ "I", "II", "III" })[tier])
                    end
                end)
            end
            S.relicFarm.next = 0
            if rf.enabled ~= nil then
                setRelicFarm(rf.enabled == true)
                pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(S.relicFarm.auto) end end)
            end
        end
        if data.rushAuto ~= nil then
            setRushAuto(data.rushAuto == true)
            pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(S.rush.auto) end end)
        end
        if type(data.rush) == "table" then
            local r = data.rush
            if r.craftKey ~= nil then
                S.rush.craftKey = r.craftKey ~= false
                pcall(function() if ui.rushCraftToggle then ui.rushCraftToggle:SetValue(S.rush.craftKey) end end)
            end
            if r.difficulty then
                S.rush.difficulty = tostring(r.difficulty)
                pcall(function() if ui.rushDiffDropdown then ui.rushDiffDropdown:SetValue(S.rush.difficulty) end end)
            end
            if r.autoUpgrade ~= nil or r.upMode ~= nil then
                local onAu
                if r.autoUpgrade ~= nil then
                    onAu = r.autoUpgrade == true
                else
                    onAu = tostring(r.upMode) ~= "Off"
                end
                S.rush.upAuto = onAu
                S.rush.upNext = 0
                pcall(function() if ui.rushUpAuto then ui.rushUpAuto:SetValue(S.rush.upAuto) end end)
            end
            if type(r.upgrades) == "table" then
                S.rush.upSel = {}
                for _, nm in ipairs(r.upgrades) do S.rush.upSel[tostring(nm)] = true end
                pcall(function()
                    if ui.rushUpSelect then
                        local map = {}
                        for nm in pairs(S.rush.upSel) do map[nm] = true end
                        ui.rushUpSelect:SetValue(map)
                    end
                end)
                S.rush.upNext = 0
            end
            if r.merchantAuto ~= nil then
                S.rush.mAuto = r.merchantAuto == true
                S.rush.mNext = 0
                pcall(function() if ui.rushMerchToggle then ui.rushMerchToggle:SetValue(S.rush.mAuto) end end)
            end
            if type(r.merchantItems) == "table" then
                S.rush.mSel = {}
                for _, nm in ipairs(r.merchantItems) do S.rush.mSel[tostring(nm)] = true end
                pcall(function() ui.rushMerchSelect:SetValue(S.rush.mSel) end)
                S.rush.mNext = 0
            end
            S.rush.next = 0
            if r.enabled ~= nil then
                setRushAuto(r.enabled == true)
                pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(S.rush.auto) end end)
            end
        end
        if data.dungeonAuto ~= nil then
            setDungeonAuto(data.dungeonAuto == true)
            pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(S.dungeon.auto) end end)
        end
        if type(data.dungeon) == "table" then
            local d = data.dungeon
            if d.craftKey ~= nil then
                S.dungeon.craftKey = d.craftKey ~= false
                pcall(function() if ui.dungeonCraftToggle then ui.dungeonCraftToggle:SetValue(S.dungeon.craftKey) end end)
            end
            if d.merchantAuto ~= nil then
                S.dungeon.mAuto = d.merchantAuto == true
                S.dungeon.mNext = 0
                pcall(function() if ui.dungeonMerchToggle then ui.dungeonMerchToggle:SetValue(S.dungeon.mAuto) end end)
            end
            if type(d.merchantItems) == "table" then
                S.dungeon.mSel = {}
                for _, nm in ipairs(d.merchantItems) do S.dungeon.mSel[tostring(nm)] = true end
                pcall(function() ui.dungeonMerchSelect:SetValue(S.dungeon.mSel) end)
                S.dungeon.mNext = 0
            end
            S.dungeon.next = 0
            if d.enabled ~= nil then
                setDungeonAuto(d.enabled == true)
                pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(S.dungeon.auto) end end)
            end
        end
        if data.weapon then
            local nm = tostring(data.weapon)
            if nm ~= "" then equipWeapon(nm) end
        end
        if data.skillsAuto ~= nil then
            S.weapon.auto = data.skillsAuto == true
            S.weapon.next = 0
            pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(S.weapon.auto) end end)
        end
        if type(data.skills) == "table" then
            S.weapon.selected = {}
            for _, nm in ipairs(data.skills) do S.weapon.selected[tostring(nm)] = true end
            S.weapon.idx = 0
        end
        if data.skillsDelay then S.weapon.delay = tonumber(data.skillsDelay) or S.weapon.delay end
        if data.autoM1 ~= nil then setAutoM1(data.autoM1, nil) end
        if data.repositionEps ~= nil then
            S.repositionEps = tonumber(data.repositionEps) or 0
        end
        if type(data.folderOrder) == "table" then
            S.folderOrder = data.folderOrder
            S.badTargets = {}
        end
        if data.reholdOnSwitch ~= nil then
            S.reholdOnSwitch = data.reholdOnSwitch == true
        end
        if data.espMobs ~= nil then
            S.esp.mobs = data.espMobs == true
            pcall(function() if ui.espMobsToggle then ui.espMobsToggle:SetValue(S.esp.mobs) end end)
        end
        if data.espBosses ~= nil then
            S.esp.bosses = data.espBosses == true
            pcall(function() if ui.espBossesToggle then ui.espBossesToggle:SetValue(S.esp.bosses) end end)
        end
        if data.collectAuto ~= nil then
            RX.setCollectAuto(data.collectAuto == true)
        end
        if type(data.collectItems) == "table" then
            S.collect.set = {}
            for _, nm in ipairs(data.collectItems) do
                if RX.collectCfg.items[tostring(nm)] then S.collect.set[tostring(nm)] = true end
            end
            S.collect.silent = true
            pcall(function() if ui.collectItems then ui.collectItems:SetValue(S.collect.set) end end)
            S.collect.silent = false
            S.collect.currentKey = nil
            S.collect.next = 0
        end
        if data.questsAuto ~= nil then
            RX.setQuestsAuto(data.questsAuto == true)
        end
        if data.questsRestart ~= nil then
            S.quests.restart = data.questsRestart == true
            pcall(function() if ui.questsRestartToggle then ui.questsRestartToggle:SetValue(S.quests.restart) end end)
        end
        if data.worldBossAuto ~= nil then RX["setWorldBossAuto"](data.worldBossAuto == true) end
        if data.voidAuto ~= nil then RX["setVoidAuto"](data.voidAuto == true) end
        if data.chestAuto ~= nil then RX["setChestAuto"](data.chestAuto == true) end
        return true
    elseif action == "GoNpc" then
        task.spawn(function()
            if goToNpcFn then pcall(goToNpcFn, tostring(data)) end
        end)
        return true
    elseif action == "Refresh" then
        buildCatalog()
        rebuildNameSets()
        refreshWeapons()
        refreshRows()
        S.bounty.data = nil
        local okB, b = inv(Remotes.BountyRequest, "Get")
        if okB and type(b) == "table" then S.bounty.data = b end
        S.relic.data = nil
        local okV, vd = inv(Remotes.VoidDealerRequest, "Get")
        if okV and type(vd) == "table" then S.relic.data = vd end
        S.relicFarm.next = 0
        S.rush.next = 0
        S.dungeon.next = 0
        return true
    elseif action == "Unload" then
        return unload()
    end
end
end

--// ===================== ANTI-AFK =====================
table.insert(S.connections, P.Idled:Connect(function()
    if not S.antiAfk then return end
    pcall(function()
        VU:CaptureController()
        VU:ClickButton2(Vector2.new())
    end)
end))

--// ===================== INITIALIZATION =====================
do
    -- Boss Rush result feed: the game reports the run outcome (Cleared / Reason) on the
    -- BossRush remote ("Ended"); wave numbers come from its "Wave" event.
    local rb = Remotes:FindFirstChild("BossRush")
    if rb and rb:IsA("RemoteEvent") then
        table.insert(S.connections, rb.OnClientEvent:Connect(function(name, payload)
            if name == "Ended" and type(payload) == "table" then
                local cleared = payload.Cleared == true
                local reason = tostring(payload.Reason or "")
                local wc = tonumber(payload.WavesCleared) or tonumber(S.rush.wave) or 0
                local waves = tonumber(payload.Waves) or 15
                S.rush.result = payload
                S.rush.endedAt = os.clock()
                S.rush.lastResult = cleared and ("cleared " .. tostring(wc) .. "/" .. tostring(waves))
                    or string.format("%s %d/%d", reason ~= "" and reason:lower() or "ended", wc, waves)
                S.rush.message = S.rush.lastResult
            elseif name == "Wave" and type(payload) == "table" then
                if tonumber(payload.Wave) then S.rush.eventWave = tonumber(payload.Wave) end
            end
        end))
    end
    local dg = Remotes:FindFirstChild("Dungeon")
    if dg and dg:IsA("RemoteEvent") then
        table.insert(S.connections, dg.OnClientEvent:Connect(function(name, payload)
            if type(payload) == "table" and name == "Ended" then
                S.dungeon.result = payload
                S.dungeon.endedAt = os.clock()
            end
        end))
    end
end

do
    -- Races: fills the dropdown with the game races
    local okR, list = inv(Remotes.RequestRacesInfo)
    if okR and type(list) == "table" then
        local names = {}
        for _, r in ipairs(list) do
            if type(r) == "table" and r.Name then names[#names + 1] = tostring(r.Name) end
        end
        table.sort(names)
        if #names > 0 then
            S.race.list = names
            if ui.raceDropdown then
                pcall(function() ui.raceDropdown:SetValues(names) end)
            end
            S.race.targets = {}
            S.race.target = ""
        end
    end
end


--// ===================== COLLECT ENGINE =====================
function RX.collectPrompts(item)
    local out = {}
    local E = workspace:FindFirstChild("Environment")
    local isl = E and E:FindFirstChild(item.island)
    if not isl then return out end
    for _, p in ipairs(isl:GetDescendants()) do
        if p:IsA("ProximityPrompt") and p.Enabled and p.Parent and p.Parent:IsA("BasePart") then
            local ok = tostring(p.ObjectText) == tostring(item.obj) and tostring(p.ActionText) == tostring(item.action or "Collect")
            if ok and item.pathHas then ok = p:GetFullName():find(item.pathHas, 1, true) ~= nil end
            if ok then out[#out + 1] = p end
        end
    end
    return out
end

function RX.collectUpdateStatus()
    if not ui.collectTiles then return end
    local C, Q = S.collect, S.quests
    local active = Q.collectKey or (C.auto and C.currentKey) or C.activeKey
    local item = active and RX.collectCfg.items[active] or nil
    ui.collectTiles:Set("collected", tostring(tonumber(C.collected) or 0))
    ui.collectTiles:Set("nodes", tostring(tonumber(C.nodes) or 0))
    if ui.collectItemRow then
        ui.collectItemRow:SetValue(active and tostring(active) or "—", active and "Neutral" or "Muted")
    end
    if ui.collectMapRow then
        ui.collectMapRow:SetValue(item and item.island or "—")
    end
    if ui.collectStateRow then
        local running = C.auto or Q.collectKey ~= nil
        local st = (C.message ~= "" and tostring(C.message)) or (running and "running" or "idle")
        ui.collectStateRow:SetValue(st, running and "Success" or "Muted")
    end
end

function RX.castBusy()
    local st = P:FindFirstChild("Stats")
    local cs = st and st:FindFirstChild("CastingSkill")
    if cs == nil or cs.Value ~= true then return false end
    -- Basic / Finisher are the normal weapon attacks (CombatFeel); only a Skill cast is a
    -- real cast (must-not-move cutscene). Anchoring during basic attacks froze the farm.
    local kind = P:GetAttribute("CombatFeelCastKind")
    if kind == "Basic" or kind == "Finisher" then return false end
    return true
end

function RX.clearCharInvisibility()
    local ch = P.Character
    if not ch then return 0 end
    local cleared = 0
    for _, d in ipairs(ch:GetDescendants()) do
        if d:IsA("BasePart") or d:IsA("Decal") then
            if (d.LocalTransparencyModifier or 0) > 0.5 then
                d.LocalTransparencyModifier = 0
                cleared += 1
            end
        end
    end
    return cleared
end

function RX.forceRespawnFix(reason)
    local now = os.clock()
    if (S.respawnFixAt or 0) > 0 and now - S.respawnFixAt < 6 then return end
    S.respawnFixAt = now
    S.castSince = nil
    S.invisSince = nil
    S.visForce = false
    local ch, h, root = body()
    if root then
        S.castAnchored = nil
        pcall(function() root.Anchored = false end)
        pcall(releaseMotion)
        S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
        S.travel = nil
        S.tried = {}
        pcall(function()
            root.CFrame = CFrame.new(root.Position.X, -800, root.Position.Z)
            root.AssemblyLinearVelocity = Vector3.zero
            root.AssemblyAngularVelocity = Vector3.zero
        end)
    end
    if S.quests then S.quests.message = "recovering character" end
    S.status = "Recovering"
    pcall(updateLabels)
end

-- Height clamp used by castGuard / groundSafety: if the root is below ground + rootAboveGround - 0.5,
-- put it on top of the real ground (same XZ), zeroing the velocities. Works on an anchored root too.
RX["floorFix"] = function(root, ch, h)
    if not root or not root.Parent or not h then return false end
    local c = (S.arena.on and S.arena.kind ~= "") and RX.arenaCenter(S.arena.kind) or nil
    local rag = h.HipHeight + root.Size.Y / 2
    local gy = groundYAt(root.Position.X, root.Position.Z, root.Position.Y, ch)
    if not gy then
        local fromY = root.Position.Y
        if c then fromY = math.max(fromY, c.Y) end
        if S.lastGroundY then fromY = math.max(fromY, S.lastGroundY) end
        if S.lastSafePos then fromY = math.max(fromY, S.lastSafePos.Y) end
        gy = groundYAt(root.Position.X, root.Position.Z, fromY + 20, ch)
    end
    if gy and root.Position.Y < gy + rag - 0.5 then
        root.CFrame = CFrame.new(root.Position.X, gy + rag + 1, root.Position.Z) * root.CFrame.Rotation
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
        return true
    end
    return false
end

function RX.castGuard()
    local now = os.clock()
    local st = P:FindFirstChild("Stats")
    local cs = st and st:FindFirstChild("CastingSkill")
    local castBusy = cs ~= nil and cs.Value == true
    if castBusy then
        -- only real skill casts (CombatFeelCastKind == "Skill") are anchored; Basic/Finisher
        -- are the normal weapon attacks and must not freeze placement
        local kind = P:GetAttribute("CombatFeelCastKind")
        if kind == "Basic" or kind == "Finisher" then castBusy = false end
    end
    if castBusy then
        S.castSince = S.castSince or now
        if S.motion then
            local _, _, rootA = body()
            if rootA and S.castAnchored ~= rootA then
                if S.castAnchored and S.castAnchored.Parent then
                    pcall(function() S.castAnchored.Anchored = false end)
                end
                -- never anchor the root below the floor (skill cast sinking fix)
                local chA = rootA.Parent
                local hA = chA and chA:FindFirstChildOfClass("Humanoid")
                pcall(RX["floorFix"], rootA, chA, hA)
                S.castAnchored = rootA
                pcall(function()
                    rootA.AssemblyLinearVelocity = Vector3.zero
                    rootA.AssemblyAngularVelocity = Vector3.zero
                    rootA.Anchored = true
                end)
            elseif rootA then
                -- cast in progress: keep the anchored root above the floor
                local chA = rootA.Parent
                local hA = chA and chA:FindFirstChildOfClass("Humanoid")
                pcall(RX["floorFix"], rootA, chA, hA)
            end
        end
        if now - S.castSince >= 15 then
            RX.forceRespawnFix("cast")
        end
        return true
    end
    if S.castAnchored then
        local rA = S.castAnchored
        S.castAnchored = nil
        if rA and rA.Parent then
            -- same height correction before releasing the anchor at the end of the cast
            local chA = rA.Parent
            local hA = chA and chA:FindFirstChildOfClass("Humanoid")
            pcall(RX["floorFix"], rA, chA, hA)
            pcall(function() rA.Anchored = false end)
        end
    end
    S.castSince = nil
    if (S.respawnFixAt or 0) > 0 and now - S.respawnFixAt < 3 then
        return true
    end
    local ch = P.Character
    if ch then
        local total, hidden = 0, 0
        for _, d in ipairs(ch:GetChildren()) do
            if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" then
                total += 1
                if (d.LocalTransparencyModifier or 0) >= 0.99 then hidden += 1 end
            end
        end
        if total >= 4 and hidden == total then
            S.invisSince = S.invisSince or now
            if now - S.invisSince > 0.6 then S.visForce = true end
        else
            S.invisSince = nil
        end
    end
    if S.visForce then
        local cleared = RX.clearCharInvisibility()
        if cleared and cleared > 0 then
            -- keep the character visible over the game's leftover Vanish loop
        end
    end
    return false
end

pcall(function()
    RunService:BindToRenderStep("FrutuosoBladeVisFix", Enum.RenderPriority.Last.Value, function()
        if not S.alive or not S.visForce then return end
        local st = P:FindFirstChild("Stats")
        local cs = st and st:FindFirstChild("CastingSkill")
        if cs and cs.Value == true then return end
        RX.clearCharInvisibility()
    end)
end)

function RX.setCollectAuto(v)
    if S.worldboss.active then RX["wbEnd"]() end
    if S.voidp.active then RX["vpEnd"]() end
    local C, Q = S.collect, S.quests
    v = v == true
    if v then
        if C.startPending then return end
        if RX.castBusy() then
            C.startPending = true
            C.message = "starting after cast"
            S.weapon.auto = false
            S.weapon.next = 0
            pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(false) end end)
            RX.collectUpdateStatus()
            return
        end
    else
        if C.startPending then
            C.startPending = false
            C.message = ""
            pcall(function()
                S.collect.silent = true
                if ui.collectToggle then ui.collectToggle:SetValue(false) end
                S.collect.silent = false
            end)
            RX.collectUpdateStatus()
            return
        end
        if RX.castBusy() then
            if C.auto then
                C.auto = false
                C.stopPending = true
                C.message = "stopping after cast"
                pcall(function()
                    S.collect.silent = true
                    if ui.collectToggle then ui.collectToggle:SetValue(false) end
                    S.collect.silent = false
                end)
                RX.collectUpdateStatus()
            end
            return
        end
    end
    if C.auto == v and not (not v and (C.stopPending or C.snapshot ~= nil)) then return end
    if v then
        if Q.complete then
            C.message = "Auto Complete is on"
            pcall(function()
                S.collect.silent = true
                if ui.collectToggle then ui.collectToggle:SetValue(false) end
                S.collect.silent = false
            end)
            return
        end
        C.auto = true
        C.next = 0
        C.lastTp = -100
        C.pending = nil
        C.cursor = 0
        C.keyCount = 0
        C.fired = 0
        C.collected = 0
        C.message = ""
        C.phase = "pick"
        C.invPrev = {}
        local inv = P:FindFirstChild("Inventory")
        if inv then
            for _, k in ipairs(RX.collectCfg.order) do
                local it = inv:FindFirstChild(k)
                if it then C.invPrev[k] = tonumber(it.Value) or 0 end
            end
        end
        C.currentKey = nil
        for _, k in ipairs(RX.collectCfg.order) do
            if (C.set or {})[k] then C.currentKey = k; break end
        end
        if not C.currentKey then C.message = "select items" end
        local copy = {}
        for k in pairs(S.selected or {}) do copy[k] = true end
        C.snapshot = { running = S.running, selected = copy, target = S.selectedTarget, bountyAuto = S.bounty.auto }
        if S.bounty.auto then
            setBountyAuto(false)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(false) end end)
        end
        if S.fish.auto then
            S.fish.auto = false
            pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(false) end end)
        end
        if S.rush.auto and setRushAuto then
            setRushAuto(false)
            pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(false) end end)
        end
        if S.dungeon.auto and setDungeonAuto then
            setDungeonAuto(false)
            pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(false) end end)
        end
        if S.relicFarm.auto and setRelicFarm then
            pcall(setRelicFarm, false)
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
        end
        releaseMotion()
        if S.running then
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
    else
        C.auto = false
        C.stopPending = false
        C.pending = nil
        C.phase = "idle"
        C.message = ""
        C.nodes = 0
        C.currentKey = nil
        local snap = C.snapshot
        C.snapshot = nil
        releaseMotion()
        setRunning(false)
        if snap then
            local copy = {}
            for k in pairs(snap.selected or {}) do copy[k] = true end
            S.selected = copy
            S.selectedTarget = snap.target
            if S.selectedTarget and not S.selected[S.selectedTarget] then S.selectedTarget = next(S.selected) end
            refreshRows()
            if snap.running and next(S.selected) ~= nil then
                setRunning(true)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
            else
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
            end
            if snap.bountyAuto and not S.bounty.auto then
                setBountyAuto(true)
                pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(true) end end)
            end
        end
        refreshRows()
        pcall(updateLabels)
    end
    pcall(function()
        S.collect.silent = true
        if ui.collectToggle then ui.collectToggle:SetValue(C.auto) end
        S.collect.silent = false
    end)
    RX.collectUpdateStatus()
end

function RX.collectTick()
    local C, Q = S.collect, S.quests
    if C.startPending then
        if RX.castBusy() then
            if os.clock() >= (C.uiNext or 0) then C.uiNext = os.clock() + 0.5; RX.collectUpdateStatus() end
            return
        end
        C.startPending = false
        RX.setCollectAuto(true)
        return
    end
    if C.stopPending then
        if RX.castBusy() then
            if os.clock() >= (C.uiNext or 0) then C.uiNext = os.clock() + 0.5; RX.collectUpdateStatus() end
            return
        end
        C.stopPending = false
        RX.setCollectAuto(false)
        return
    end
    local active = C.auto or Q.collectKey ~= nil
    if not active or not S.alive then return end
    if RX.castBusy() then
        local nowC = os.clock()
        C.message = "waiting cast"
        if nowC >= (C.uiNext or 0) then C.uiNext = nowC + 0.5; RX.collectUpdateStatus() end
        return
    end
    local now = os.clock()
    local inv = P:FindFirstChild("Inventory")
    if inv then
        if not C.invPrev then C.invPrev = {} end
        for _, k in ipairs(RX.collectCfg.order) do
            local it = inv:FindFirstChild(k)
            local cur = it and tonumber(it.Value) or nil
            if cur then
                local prev = C.invPrev[k]
                if prev == nil then C.invPrev[k] = cur end
                if prev and cur > prev then C.collected = (tonumber(C.collected) or 0) + (cur - prev) end
                C.invPrev[k] = cur
            end
        end
    end
    local key = Q.collectKey
    if key and not RX.collectCfg.items[key] then key = nil end
    if not key and C.auto then
        local sel = C.set or {}
        if not (C.currentKey and sel[C.currentKey]) then
            C.currentKey = nil
            for _, k in ipairs(RX.collectCfg.order) do
                if sel[k] then C.currentKey = k; break end
            end
        end
        key = C.currentKey
    end
    if not key then
        C.activeKey = nil
        C.nodes = 0
        C.pending = nil
        if C.phase ~= "idle" then
            C.phase = "idle"
            C.message = C.auto and "select items" or ""
        end
        if now >= (C.uiNext or 0) then C.uiNext = now + 0.5; RX.collectUpdateStatus() end
        return
    end
    C.activeKey = key
    local item = RX.collectCfg.items[key]
    if C.pending then
        local p = C.pending
        if not p.Parent or not p.Enabled then
            C.pending = nil
            C.fireAt = 0
            C.next = now + 0.05
        elseif now >= (C.fireAt or 0) then
            local _, _, root = body()
            local part = p.Parent
            if root and part and (root.Position - part.Position).Magnitude <= 18 then
                local ok = pcall(function() fireproximityprompt(p) end)
                if ok then
                    C.fired = (C.fired or 0) + 1
                    C.keyCount = (C.keyCount or 0) + 1
                end
                C.promptAt[p] = now
            end
            C.pending = nil
            C.fireAt = 0
            C.next = now + 0.3
            if C.auto and not Q.collectKey and (C.keyCount or 0) >= 8 then
                C.keyCount = 0
                local order = RX.collectCfg.order
                local startIdx = 1
                for i, k in ipairs(order) do
                    if k == key then startIdx = i + 1; break end
                end
                for i = 0, #order - 1 do
                    local k = order[((startIdx - 1 + i) % #order) + 1]
                    if (C.set or {})[k] then C.currentKey = k; break end
                end
                C.phase = "travel"
                C.lastTp = -100
                C.cursor = 0
                C.promptAt = {}
            end
            if now >= (C.uiNext or 0) then C.uiNext = now + 0.25; RX.collectUpdateStatus() end
        end
        return
    end
    if now < (C.next or 0) then return end
    local prompts = RX.collectPrompts(item)
    local valid = {}
    for _, p in ipairs(prompts) do
        if p.Enabled and p.Parent and now - (C.promptAt[p] or -100) >= 1.1 then valid[#valid + 1] = p end
    end
    C.nodes = #prompts
    if #valid == 0 then
        if #prompts > 0 then
            C.phase = "wait"
            C.message = "waiting " .. key
            C.next = now + 0.25
        else
            C.phase = "travel"
            local here = currentIslandName() == item.island
            C.message = here and ("waiting " .. key .. " respawn") or ("going to " .. item.island)
            if now - (C.lastTp or -100) > (here and 60 or 7) then
                fire(Remotes.RequestTeleport, item.island)
                C.lastTp = now
            end
            C.next = now + 0.5
        end
        if now >= (C.uiNext or 0) then C.uiNext = now + 0.5; RX.collectUpdateStatus() end
        return
    end
    C.cursor = ((C.cursor or 0) % #valid) + 1
    local p = valid[C.cursor]
    local part = p.Parent
    local okT = pcall(function()
        local chC, hC, rootC = body()
        if not (chC and hC and rootC) then error("no character") end
        local rootAbove = (tonumber(hC.HipHeight) or 2) + rootC.Size.Y / 2
        local function spotAt(x, z)
            local gy = groundYAt(x, z, part.Position.Y + 10, chC)
            if not gy then return nil end
            if gy < part.Position.Y - 15 or gy > part.Position.Y + 8 then return nil end
            return Vector3.new(x, gy + rootAbove + 0.6, z)
        end
        local dest = spotAt(part.Position.X, part.Position.Z)
        if not dest then
            dest = spotAt(part.Position.X + 1.8, part.Position.Z + 1.8)
            if not dest then dest = spotAt(part.Position.X - 1.8, part.Position.Z - 1.8) end
        end
        if not dest then error("no ground under prompt") end
        local look = Vector3.new(part.Position.X, dest.Y, part.Position.Z)
        if math.abs(look.X - dest.X) < 0.1 and math.abs(look.Z - dest.Z) < 0.1 then
            look = Vector3.new(dest.X + 1, dest.Y, dest.Z)
        end
        simpleTeleport(dest, look)
    end)
    if not okT then
        C.pending = nil
        C.next = now + 0.4
        C.message = "waiting for ground"
        if now >= (C.uiNext or 0) then C.uiNext = now + 0.5; RX.collectUpdateStatus() end
        return
    end
    C.pending = p
    C.fireAt = now + 0.32
    C.phase = "collect"
    C.message = "collecting " .. key
    C.next = now + 0.05
    if now >= (C.uiNext or 0) then C.uiNext = now + 0.5; RX.collectUpdateStatus() end
end

--// ===================== QUEST AUTO COMPLETE =====================
function RX.questsEnsureDefs(seasonId)
    local Q = S.quests
    if Q.bpDefs and Q.seasonId == seasonId then return Q.bpDefs end
    local map = {}
    local BP = RS:FindFirstChild("BattlePasses")
    local seasonObj = BP and seasonId and BP:FindFirstChild(tostring(seasonId))
    local seasonMod = seasonObj and seasonObj:FindFirstChild("Season")
    local okS, season = false, nil
    if seasonMod then okS, season = pcall(require, seasonMod) end
    if not okS or type(season) ~= "table" then return map end
    local sharedMod = RS.Modules and RS.Modules:FindFirstChild("BattlePass")
    local sharedCfg = sharedMod and sharedMod:FindFirstChild("BattlePassShared")
    local okSh, Shared = false, nil
    if sharedCfg then okSh, Shared = pcall(require, sharedCfg) end
    for _, track in ipairs({ "Free", "Premium" }) do
        local list = season.Quests and season.Quests[track]
        if type(list) == "table" then
            for _, d in ipairs(list) do
                local id = d.Id and tostring(d.Id)
                if id then
                    local cost = 5000
                    if okSh and Shared and type(Shared.GetRestartCost) == "function" then
                        local okc, c = pcall(Shared.GetRestartCost, season, d)
                        if okc and tonumber(c) then cost = tonumber(c) end
                    end
                    map[id] = {
                        id = id, track = track, cat = tostring(d.Category or ""),
                        target = d.Target or d.Stat, goal = tonumber(d.Goal) or 1,
                        desc = tostring(d.Description or d.Name or id), cost = cost,
                    }
                end
            end
        end
    end
    Q.bpDefs = map
    Q.seasonId = seasonId
    return map
end

function RX.questsGoldenDef(id)
    local Q = S.quests
    Q.gdefs = Q.gdefs or {}
    local cached = Q.gdefs[id]
    if cached ~= nil then return cached ~= false and cached or nil end
    if not RX.goldenMod then
        local mod = RS.Modules:FindFirstChild("GoldenQuests")
        local dm = mod and mod:FindFirstChild("GoldenQuestData")
        if dm then
            local ok, m = pcall(require, dm)
            if ok and type(m) == "table" then RX.goldenMod = m end
        end
    end
    if RX.goldenMod and type(RX.goldenMod.GetDefById) == "function" then
        local ok, def = pcall(RX.goldenMod.GetDefById, id)
        if ok and type(def) == "table" then
            Q.gdefs[id] = def
            return def
        end
    end
    Q.gdefs[id] = false
    return nil
end

-- Daily guild quests. Kill quests are farmed, gold quests farm damage, play time only waits.
-- Cached for 10 s (the claim uses the position in the list).
function RX.questsGuildTasks()
    local Q = S.quests
    if Q.guildTasks and os.clock() < (Q.guildNext or 0) then return Q.guildTasks end
    local req = Remotes:FindFirstChild("RequestGuild")
    if not req then return {} end
    if RX["guildCfg"] == nil then
        local dir = Modules:WaitForChild("Guilds", 5)
        local okM, mod = pcall(require, dir and dir:WaitForChild("GuildConfig", 5))
        if okM and type(mod) == "table" then RX["guildCfg"] = mod end
    end
    local gc = RX["guildCfg"]
    local ok, g = inv(req)
    if not ok or type(g) ~= "table" or not (gc and gc.GetQuest) then return Q.guildTasks or {} end
    local out = {}
    local list = (type(g.Quests) == "table" and g.Quests.List) or {}
    for i, q in ipairs(list) do
        local def = type(q) == "table" and gc.GetQuest(q.Id) or nil
        if def then
            local obj = type(def.Objective) == "table" and def.Objective or {}
            local cat, target, gtargets = "Other", nil, nil
            if obj.Event == "DefeatEnemy" then
                cat, target = "MobKilled", "Bandit"
            elseif obj.Event == "DefeatBoss" and obj.Target ~= nil and ROWS[tostring(obj.Target)] then
                cat, target = "MobKilled", tostring(obj.Target)
            elseif obj.Event == "DefeatBoss" then
                local ab = RX["questsAnyBoss"]
                local main, blist = nil, nil
                if ab then main, blist = ab() end
                cat, target, gtargets = "MobKilled", main or RX.questsPickDamageTarget(), blist
            elseif obj.Stat == "Gold" then
                cat = "Gold"
            elseif obj.Type == "PlayTime" then
                cat = "PlayTime"
            end
            out[#out + 1] = {
                sys = "guild", id = tostring(q.Id), index = i, cat = cat, target = target,
                targets = gtargets,
                goal = tonumber(def.Goal) or 1, progress = tonumber(q.Progress) or 0,
                claimed = q.Claimed == true, desc = tostring(def.Description or q.Id),
            }
        end
    end
    Q.guildTasks = out
    Q.guildNext = os.clock() + 10
    return out
end

-- "Kill X enemies anywhere": the fastest mob to farm
RX["questsPickAnyMob"] = function()
    for _, nm in ipairs({ "Desert Statue", "Bandit", "Pirate" }) do
        if ROWS[nm] then return nm end
    end
    return "Bandit"
end

-- "Defeat any boss": bosses that share ONE island, so the farm waits there for respawns instead
-- of teleporting island to island after every kill (the 3 weakest were on 3 different islands:
-- reported as "random teleports" on AFK). Only bosses at or under the player's level; the island
-- with the most of them wins, ties go to the weaker bosses.
RX["questsAnyBoss"] = function()
    local list = {}
    local okL, lvl = pcall(statValue, "Level")
    lvl = okL and tonumber(lvl) or 0
    local byIsland, order = {}, {}
    for _, b in ipairs(BASE_BOSSES) do
        local nm, blvl = b[1], b[2]
        local isl = HINTS[nm]
        if ROWS[nm] and isl and (lvl <= 0 or blvl <= lvl) then
            if not byIsland[isl] then byIsland[isl] = {}; order[#order + 1] = isl end
            table.insert(byIsland[isl], nm)
        end
    end
    local bestIsl
    for _, isl in ipairs(order) do
        if not bestIsl or #byIsland[isl] > #byIsland[bestIsl] then bestIsl = isl end
    end
    if bestIsl then
        for _, nm in ipairs(byIsland[bestIsl]) do
            if #list < 3 then list[#list + 1] = nm end
        end
        return list[1], list
    end
    for _, b in ipairs(BASE_BOSSES) do
        local nm = b[1]
        if ROWS[nm] and #list < 3 then list[#list + 1] = nm end
    end
    if #list == 0 then
        for _, b in ipairs(BOSSES or {}) do
            if ROWS[b.name] and #list < 3 then list[#list + 1] = b.name end
        end
    end
    return list[1], list
end

-- Which mob to farm for a dropped item: normal mobs from ReplicatedStorage.MobTemplates (their
-- Drops list, usable from any island), bosses from their workspace.Mobs model (bosses stay
-- loaded). Score = drop chance, bosses weighted down (they take longer to kill). Cached.
RX["questsDropMob"] = function(item)
    local Q = S.quests
    Q.dropCache = Q.dropCache or {}
    local c = Q.dropCache[item]
    if c ~= nil and (c ~= false or os.clock() < (Q.dropRetry or 0)) then return c or nil end
    local best, bestScore
    local function consider(mobName, model)
        if not ROWS[mobName] then return end
        local drops = model and model:FindFirstChild("Drops")
        local it = drops and drops:FindFirstChild(item)
        if not it then return end
        local chance = tonumber(it:GetAttribute("DropChance")) or 0
        local score = chance * (BOSS_NAMES[mobName] and 0.3 or 1)
        if not bestScore or score > bestScore then best, bestScore = mobName, score end
    end
    local mt = game:GetService("ReplicatedStorage"):FindFirstChild("MobTemplates")
    if mt then
        for _, m in ipairs(mt:GetChildren()) do consider(m.Name, m) end
    end
    local folder = workspace:FindFirstChild("Mobs")
    if folder then
        for _, m in ipairs(folder:GetChildren()) do
            if m:IsA("Model") and not m:GetAttribute("BossRush") and not m:GetAttribute("Dungeon") then
                consider(m.Name, m)
            end
        end
    end
    Q.dropCache[item] = best or false
    if not best then Q.dropRetry = os.clock() + 30 end
    return best
end

-- Fish quests: the script's own fishing (Floating Village pond) runs while the quest needs it.
RX["questsStopFish"] = function()
    local Q = S.quests
    if not Q.fishByQuest then return end
    Q.fishByQuest = false
    S.fish.auto = false
    S.fish.phase = "idle"
    S.fish.message = ""
end
RX["questsStartFish"] = function(now)
    local Q = S.quests
    if RX.castBusy() then
        -- keep the task and retry next tick (a long skill cast used to drop the quest forever)
        RX.questsCombatOff()
        Q.message = "waiting cast"
        return true
    end
    RX["questsStopBounty"]()
    RX.questsCombatOff()
    Q.collectKey = nil
    S.collect.pending = nil
    if S.running then
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    end
    releaseMotion()
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    Q.fishByQuest = true
    S.fish.auto = true
    S.fish.next = 0
    S.fish.lastTp = 0
    S.fish.phase = "idle"
    Q.mode = "fish"
    Q.farmTarget = nil
    Q.taskSince = now
    Q.message = "fishing"
    return true
end

-- "Earn X Gold" quests: Auto Bounties does the work (each bounty pays 500-6000 gold on top
-- of the kills). The quest engine turns it on while such a quest is active and off after.
RX["questsStopBounty"] = function()
    local Q = S.quests
    if not Q.bountyByQuest then return end
    Q.bountyByQuest = false
    setBountyAuto(false)
    pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(false) end end)
end
RX["questsStartBounty"] = function(now)
    local Q = S.quests
    if RX.castBusy() then
        -- keep the Gold/Level task and retry next tick; stop new casts so the current one ends
        RX.questsCombatOff()
        Q.message = "waiting cast"
        return true
    end
    RX["questsStopFish"]()
    Q.collectKey = nil
    S.collect.pending = nil
    RX.questsEnsureCombat()
    if not S.bounty.auto then
        S.selected = {}
        S.selectedTarget = nil
        setBountyAuto(true)
        pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(true) end end)
    end
    Q.bountyByQuest = true
    Q.mode = "bounty"
    Q.farmTarget = nil
    Q.farmTargets = false
    Q.taskSince = now
    Q.message = "bounties (gold / xp)"
    return true
end

-- "Roll a race" quests (Gambler Path): a roll costs 1 Essence of Rebirth. Tested: the roll only
-- discovers the race, the equipped one stays. As a safeguard the race the player had is
-- remembered and put back with RequestRaceChange if it ever changes.
RX["questsRaceNow"] = function()
    return tostring(statValue("Race") or "")
end
RX["questsRestoreRace"] = function()
    local Q = S.quests
    local home = Q.raceHome
    if not home then return true end
    if RX["questsRaceNow"]() == home then
        Q.raceHome = false
        return true
    end
    local ok, res, code = pcall(function() return Remotes.RequestRaceChange:InvokeServer(home) end)
    if ok and (res == true or code == "AlreadyEquipped" or res == "AlreadyEquipped") then
        Q.raceHome = false
        Q.message = "race back to " .. home
        return true
    end
    Q.message = "race restore failed: " .. tostring(code or res)
    return false
end
RX["questsRollRace"] = function(now)
    local Q = S.quests
    if now < (Q.rollNext or 0) then return true end
    Q.rollNext = now + 2.5
    if invCount("Essence of Rebirth") <= 0 then
        Q.message = "roll race: no Essence of Rebirth"
        return false
    end
    if not Q.raceHome then Q.raceHome = RX["questsRaceNow"]() end
    local ok, res = pcall(function() return Remotes.RollRandomRace:InvokeServer() end)
    if ok and res then
        Q.rolls = (tonumber(Q.rolls) or 0) + 1
        Q.message = "rolled " .. tostring(res) .. " (keeps " .. tostring(Q.raceHome) .. ")"
        Q.forceFetch = true
        return true
    end
    Q.message = "roll race failed"
    return false
end

-- Sequential quest lines (Ghoul Path / Gambler Path): one quest at a time. Request<Id>() returns
-- { Ids, Index, Progress, Total }; RequestClaim<Id>(questId) claims and moves to the next one.
-- Each line is one fixed task in the list (sys "path", id ghoul/gambler) so the selection sticks
-- while the quest advances. Objectives the engine cannot do yet are marked "Manual".
-- Start a locked quest line: the NPC with JourneyNpc = <Path> (e.g. Charlotte on the Sky Island
-- tower) opens it on the first talk. Teleport next to it, fire its DialoguePrompt, close the
-- dialogue (Dialogue "Close" with the token). One try per line every 60 s.
RX["questsUnlockPath"] = function(mod)
    local Q = S.quests
    Q.unlockTry = Q.unlockTry or {}
    if os.clock() < (Q.unlockTry[mod] or 0) then return false end
    Q.unlockTry[mod] = os.clock() + 60
    local holder = workspace:FindFirstChild("Interactables")
    local npc
    for _, m in ipairs(holder and holder:GetChildren() or {}) do
        if m:GetAttribute("JourneyNpc") == mod then npc = m; break end
    end
    local hrp = npc and npc:FindFirstChild("HumanoidRootPart")
    local prompt = hrp and hrp:FindFirstChild("DialoguePrompt")
    if not (prompt and fireproximityprompt) then return false end
    local _, _, root = body()
    if not root then return false end
    releaseMotion()
    local dest = (hrp.CFrame * CFrame.new(0, 0, -6)).Position
    root.CFrame = CFrame.lookAt(dest, hrp.Position)
    task.wait(1.2)
    local dlg = Remotes:FindFirstChild("Dialogue")
    local token
    local conn = dlg and dlg.OnClientEvent:Connect(function(kind, tk) if kind == "Open" then token = tk end end)
    pcall(function() fireproximityprompt(prompt) end)
    local t0 = os.clock()
    while not token and os.clock() - t0 < 5 do task.wait(0.1) end
    if conn then conn:Disconnect() end
    if token and dlg then pcall(function() dlg:FireServer("Close", token) end) end
    Q.message = "talked to " .. tostring(npc.Name) .. " to start " .. tostring(mod)
    Q.pathNext = 0
    return true
end

RX["questsPathTasks"] = function()
    local Q = S.quests
    if Q.pathTasks and os.clock() < (Q.pathNext or 0) then return Q.pathTasks end
    local out = {}
    local lines = Modules:FindFirstChild("QuestLines")
    for _, p in ipairs({
        { id = "hero", mod = "HeroPath", label = "Hero Path", short = "Hr" },
        { id = "ghoul", mod = "GhoulPath", label = "Ghoul Path", short = "Gh" },
        { id = "gambler", mod = "GamblerPath", label = "Gambler Path", short = "Gb" },
        -- v6.5 King of Beasts update: Charlotte's Tea Party (50 quests, ends with the Soul Fruit)
        { id = "charlotte", mod = "CharlottePath", label = "Charlotte Path", short = "Ch" },
    }) do
        local req = Remotes:FindFirstChild("Request" .. p.mod)
        local ms = lines and lines:FindFirstChild(p.mod)
        -- locked line (Journeys.<Path> = false): talk to its NPC once to start it
        local jv = P:FindFirstChild("Journeys") and P.Journeys:FindFirstChild(p.mod)
        if jv and jv:IsA("BoolValue") and jv.Value ~= true then
            if S.quests.auto then pcall(RX["questsUnlockPath"], p.mod) end
            req = nil
        end
        if req and ms then
            local okM, mod = pcall(require, ms)
            local ok, d = inv(req)
            if okM and type(mod) == "table" and ok and type(d) == "table" and type(d.Ids) == "table" then
                local idx = tonumber(d.Index) or 1
                local total = tonumber(d.Total) or #d.Ids
                local qid = d.Ids[idx] or d.Ids[tostring(idx)]
                local def = nil
                if qid and type(mod.GetDefById) == "function" then
                    local okD, dd = pcall(mod.GetDefById, qid)
                    if okD and type(dd) == "table" then def = dd end
                end
                if def and idx <= total then
                    local obj = type(def.Objective) == "table" and def.Objective or {}
                    local cat, target = "Manual", nil
                    local ev, tg = obj.Event, obj.Target
                    local targets = nil
                    if obj.Type == "Event" and ev == "DefeatEnemy" and type(tg) == "table" then
                        -- several possible enemies (Charlotte Path): farm the ones the farm knows
                        local list = {}
                        for _, name in pairs(tg) do
                            if ROWS[tostring(name)] then list[#list + 1] = tostring(name) end
                        end
                        if #list > 0 then cat, target, targets = "MobKilled", list[1], list end
                    elseif obj.Type == "Event" and ev == "DefeatWorldBoss" then
                        -- killed by Auto World Boss when the boss (Abyss Dragon / King of Beasts)
                        -- is up; the quest only waits for it
                        cat = "WorldBoss"
                        if not S.worldboss.auto then
                            pcall(function() RX["setWorldBossAuto"](true) end)
                            pcall(function() if ui.worldBossToggle then ui.worldBossToggle:SetValue(true) end end)
                        end
                    elseif obj.Type == "Event" and ev == "DungeonFloor" then
                        -- "Clear floor N of the Dungeon Tower": Auto Dungeon runs until the quest
                        -- is claimed, then the run is left
                        cat, target = "Arena", "dungeon"
                    elseif obj.Type == "Event" and (ev == "BossRushWave" or ev == "BossRushClear") then
                        -- Boss Rush wave/clear; Target = allowed difficulties (nil = any)
                        cat, target = "Arena", "rush"
                        if type(tg) == "table" then
                            targets = {}
                            for i = 1, 8 do if tg[i] then targets[#targets + 1] = tostring(tg[i]) end end
                        end
                    elseif obj.Type == "Event" and ev == "DefeatVoided" then
                        -- voided enemies only spawn during a Void Portal: Auto Void Portal waits for it
                        cat = "Void"
                        if not S.voidp.auto then
                            pcall(function() RX["setVoidAuto"](true) end)
                            S.quests.voidByQuest = true
                        end
                    elseif obj.Type == "Event" and ev == "CompleteGoldenQuest" then
                        cat = "Golden" -- done by the Golden quests in this same list
                    elseif obj.Type == "Event" and (ev == "DefeatEnemy" or ev == "DefeatBoss") then
                        if tg == nil and ev == "DefeatBoss" then
                            -- "Defeat any boss": a normal mob does not count (it farmed Desert
                            -- Statues for this before)
                            local main, list = RX["questsAnyBoss"]()
                            if main then cat, target, targets = "MobKilled", main, list end
                        elseif tg == nil then
                            cat, target = "MobKilled", RX["questsPickAnyMob"]()
                        elseif ROWS[tostring(tg)] then
                            cat, target = "MobKilled", tostring(tg)
                        end
                    elseif obj.Type == "Event" and ev == "Collect" and tg ~= nil
                        and RX.collectCfg and RX.collectCfg.items[tostring(tg)] then
                        cat, target = "CollectItem", tostring(tg)
                    elseif obj.Type == "Event" and ev == "Collect" and tg ~= nil then
                        -- dropped item: farm the mob that drops it (the server counts the drop)
                        local mob = RX["questsDropMob"](tostring(tg))
                        if mob then cat, target = "MobKilled", mob end
                    elseif obj.Type == "Event" and ev == "Fish" then
                        cat = "Fish"
                    elseif obj.Type == "Event" and ev == "RollRace" then
                        cat = "RollRace"
                    elseif obj.Type == "StatGain" and obj.Stat == "Gold" then
                        cat = "Gold" -- earned gold: bounties pay it (mob kills barely do)
                    elseif (obj.Type == "StatReach" or obj.Type == "StatGain") and tostring(obj.Stat or ""):lower():find("level") then
                        cat = "Level" -- reach/gain levels: bounties give the most XP too
                    elseif obj.Type == "Event" and tostring(ev or ""):lower():find("level") then
                        cat = "Level" -- "level up N times" (Hero Path)
                    elseif obj.Type == "PlayTime" then
                        cat = "PlayTime"
                    end
                    out[#out + 1] = {
                        sys = "path", id = p.id, path = p.mod, label = p.label, short = p.short,
                        qid = tostring(qid), index = idx, total = total, cat = cat, target = target,
                        targets = targets,
                        goal = tonumber(def.Goal) or 1, progress = tonumber(d.Progress) or 0,
                        claimed = false, desc = tostring(def.Description or def.Name or qid),
                    }
                end
            elseif not ok then
                -- the request failed (timeout / rate limit): keep the last known quest of this line,
                -- dropping it made the decider switch tasks and leave a Dungeon/Boss Rush run
                for _, old in ipairs(Q.pathTasks or {}) do
                    if old.id == p.id then out[#out + 1] = old; break end
                end
            end
        end
    end
    Q.pathTasks = out
    Q.pathNext = os.clock() + 5
    return out
end

function RX.questsFetch()
    local Q = S.quests
    local tasks, rawG, rawBp = {}, nil, nil
    local okG, g = inv(Remotes.RequestGoldenQuests)
    if okG and type(g) == "table" then
        rawG = g
        for _, secName in ipairs({ "Daily", "Weekly" }) do
            local sec = g[secName]
            if type(sec) == "table" then
                local ids, prog, clm = sec.Ids or {}, sec.Progress or {}, sec.Claimed or {}
                local keys = {}
                for k, v in pairs(ids) do keys[#keys + 1] = { k = k, id = tostring(v) } end
                table.sort(keys, function(a, b) return tostring(a.k) < tostring(b.k) end)
                for _, kv in ipairs(keys) do
                    local id = kv.id
                    local def = RX.questsGoldenDef(id)
                    if def then
                        local pr = prog[id]; if pr == nil then pr = prog[kv.k] end
                        local cl = clm[id]; if cl == nil then cl = clm[kv.k] end
                        local claimed = cl == true or (cl ~= nil and cl ~= false)
                        tasks[#tasks + 1] = {
                            sys = "golden", section = secName, id = id,
                            cat = tostring(def.Category or ""), target = def.Target or def.Stat,
                            goal = tonumber(def.Goal) or 1, progress = tonumber(pr) or 0,
                            claimed = claimed, desc = tostring(def.Description or def.Name or id),
                        }
                    end
                end
            end
        end
    end
    local bp = Remotes:FindFirstChild("BattlePass")
    if bp and bp:FindFirstChild("GetData") then
        local okB, d = inv(bp.GetData)
        if okB and type(d) == "table" then
            rawBp = d
            Q.bpPremium = d.Premium == true
            Q.seasonId = d.SeasonId
            local defs = RX.questsEnsureDefs(d.SeasonId)
            local qd = d.Quests or {}
            local prog, clm, rst = qd.Progress or {}, qd.Claimed or {}, qd.Restarted or {}
            for _, track in ipairs({ "Free", "Premium" }) do
                local ids = qd[track] or {}
                local keys = {}
                for k, v in pairs(ids) do keys[#keys + 1] = { k = k, id = tostring(v) } end
                table.sort(keys, function(a, b) return tostring(a.k) < tostring(b.k) end)
                for _, kv in ipairs(keys) do
                    local id = kv.id
                    local def = defs[id]
                    if def then
                        local pr = prog[id]; if pr == nil then pr = prog[kv.k] end
                        local cl = clm[id]; if cl == nil then cl = clm[kv.k] end
                        local rs = rst[id]; if rs == nil then rs = rst[kv.k] end
                        local claimed = cl == true or (cl ~= nil and cl ~= false)
                        local restarted = rs == true or (rs ~= nil and rs ~= false)
                        tasks[#tasks + 1] = {
                            sys = "bp", track = track, id = id, cat = def.cat, target = def.target,
                            goal = def.goal, progress = tonumber(pr) or 0, claimed = claimed,
                            restarted = restarted, desc = def.desc, cost = def.cost or 5000,
                        }
                    end
                end
            end
        end
    end
    for _, t in ipairs(RX.questsGuildTasks()) do tasks[#tasks + 1] = t end
    for _, t in ipairs(RX["questsPathTasks"]()) do tasks[#tasks + 1] = t end
    Q.rawGolden, Q.rawBp = rawG, rawBp
    Q.tasks = tasks
    Q.fetchedAt = os.clock()
    local rem = nil
    if rawG and type(rawG.Daily) == "table" and tonumber(rawG.Daily.RemainingSeconds) then
        rem = tonumber(rawG.Daily.RemainingSeconds)
    end
    if rawBp and type(rawBp.Quests) == "table" then
        local ra = tonumber(rawBp.Quests.ResetsAt)
        if ra then
            local left = ra - workspace:GetServerTimeNow()
            if left > 0 and (not rem or left < rem) then rem = left end
        end
    end
    Q.resetText = rem and Fmt.Time(math.max(0, math.floor(rem))) or "—"
end

function RX.questsClaim(t)
    local Q = S.quests
    S.loot.tag, S.loot.tagUntil = "Quests", os.clock() + 4
    if t.sys == "golden" then
        local ok, res = inv(Remotes.RequestClaimGoldenQuest, t.id)
        if ok and res ~= false then return true end
        Q.message = "claim failed: " .. tostring(res):sub(1, 40)
        return false
    elseif t.sys == "bp" then
        local bp = Remotes:FindFirstChild("BattlePass")
        local r = bp and bp:FindFirstChild("ClaimQuest")
        if not r then return false end
        local ok, res = inv(r, t.id)
        if ok and res ~= false then return true end
        Q.message = "claim failed: " .. tostring(res):sub(1, 40)
        return false
    elseif t.sys == "guild" then
        local act = Remotes:FindFirstChild("GuildAction")
        if not act then return false end
        local ok, res = inv(act, "ClaimQuest", t.index)
        Q.guildNext = 0
        if ok and res ~= false then return true end
        Q.message = "claim failed: " .. tostring(res):sub(1, 40)
        return false
    elseif t.sys == "path" then
        local r = Remotes:FindFirstChild("RequestClaim" .. tostring(t.path))
        if not r then return false end
        local ok, res = inv(r, t.qid)
        Q.pathNext = 0
        local failed = res == false or (type(res) == "table" and (res.Success == false or res.success == false))
        if ok and not failed then return true end
        Q.message = "claim failed: " .. tostring(type(res) == "table" and (res.Error or res.Reason or res.Message) or res):sub(1, 40)
        return false
    end
    return false
end

function RX.questsRestart(t)
    local Q = S.quests
    local bp = Remotes:FindFirstChild("BattlePass")
    local r = bp and bp:FindFirstChild("RestartQuest")
    if not r then return false end
    local ok, res = inv(r, t.id)
    if ok and res ~= false then return true end
    Q.message = "restart failed: " .. tostring(res):sub(1, 40)
    return false
end

function RX.questsEnsureCombat()
    local Q = S.quests
    Q.combatReady = true
    if not S.autoM1 then
        S.autoM1 = true
        pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(true) end end)
    end
    if not S.autoTravel then
        S.autoTravel = true
        pcall(function() if ui.travelToggle then ui.travelToggle:SetValue(true) end end)
    end
    if not S.weapon.auto then
        S.weapon.auto = true
        pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(true) end end)
    end
    -- Fast skills only: skip the Judgment Cut cutscene (it hides the character and locks
    -- the cast for several seconds; teleports/movement during it can hang the VFX).
    local names, n, m, same = {}, 0, 0, true
    local pick = S.weapon.pick[S.weapon.current]
    for _, sk in ipairs(S.weapon.skills or {}) do
        if pick and next(pick) then
            if pick[sk.name] then names[sk.name] = true; n += 1 end
        elseif sk.name ~= "Judgment Cut" then
            names[sk.name] = true; n += 1
        end
    end
    if n == 0 then
        for _, sk in ipairs(S.weapon.skills or {}) do names[sk.name] = true; n += 1 end
    end
    for k in pairs(names) do if not (S.weapon.selected or {})[k] then same = false end end
    for k in pairs(S.weapon.selected or {}) do m += 1; if not names[k] then same = false end end
    if not same or n ~= m then
        S.weapon.selected = names
        S.weapon.sysSet = true
        pcall(function() if ui.skillsDropdown then ui.skillsDropdown:SetValue(names) end end)
        S.weapon.sysSet = false
    end
    S.weapon.next = 0
end

function RX.questsCombatOff()
    local Q = S.quests
    Q.combatReady = false
    if S.weapon.auto then
        S.weapon.auto = false
        S.weapon.next = 0
        pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(false) end end)
    end
end

function RX.questsRestoreCombat()
    local snap = S.quests.weaponSnap
    S.quests.weaponSnap = nil
    S.quests.combatReady = false
    if not snap then return end
    S.autoM1 = snap.autoM1 == true
    pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(S.autoM1) end end)
    S.autoTravel = snap.autoTravel == true
    pcall(function() if ui.travelToggle then ui.travelToggle:SetValue(S.autoTravel) end end)
    S.weapon.auto = snap.weaponAuto == true
    pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(S.weapon.auto) end end)
    local sel = {}
    for k in pairs(snap.weaponSelected or {}) do sel[k] = true end
    S.weapon.selected = sel
    S.weapon.sysSet = true
    pcall(function() if ui.skillsDropdown then ui.skillsDropdown:SetValue(sel) end end)
    S.weapon.sysSet = false
    S.weapon.next = 0
end

function RX.questsStartFarm(target, now, targets)
    local Q = S.quests
    if RX.castBusy() then return false end
    if not ROWS[target] then return false end
    RX["questsStopFish"]()
    RX["questsStopBounty"]()
    Q.collectKey = nil
    S.collect.pending = nil
    RX.questsEnsureCombat()
    S.selected = { [target] = true }
    Q.farmTargets = false
    if type(targets) == "table" and #targets > 1 then
        local set = {}
        for _, nm in ipairs(targets) do
            if ROWS[nm] then
                S.selected[nm] = true
                set[#set + 1] = nm
            end
        end
        Q.farmTargets = set
    end
    S.selectedTarget = target
    S.bounty.autoSet = false
    S.tried = {}
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    S.hop = { list = {}, name = "", idx = 0, next = 0, island = "", builtAt = 0 }
    S.waitingSince = nil
    S.lastHP = nil
    S.stuckAt = os.clock()
    S.stuckLogged = false
    S.status = "Starting"
    pcall(refreshRows)
    if not S.running then
        setRunning(true)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
    else
        resetFarmProgress()
    end
    Q.mode = "farm"
    Q.farmTarget = target
    Q.taskSince = now
    Q.message = "farming " .. target
    return true
end

function RX.questsStartCollect(t, now)
    local Q = S.quests
    if RX.castBusy() then return false end
    local key = tostring(t.target or "")
    if not RX.collectCfg.items[key] then return false end
    RX["questsStopFish"]()
    RX["questsStopBounty"]()
    RX.questsCombatOff()
    Q.mode = "collect"
    Q.collectKey = key
    Q.farmTarget = nil
    Q.taskSince = now
    Q.message = "collecting " .. key
    if S.running then
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    end
    releaseMotion()
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.status = "Collect"
    pcall(refreshRows)
    local C = S.collect
    C.activeKey = key
    C.currentKey = key
    C.next = 0
    C.lastTp = -100
    C.pending = nil
    C.fireAt = 0
    C.cursor = 0
    C.keyCount = 0
    C.promptAt = {}
    C.phase = "travel"
    C.message = "going to " .. tostring(RX.collectCfg.items[key].island)
    C.invPrev = {}
    local inv = P:FindFirstChild("Inventory")
    if inv then
        for _, k in ipairs(RX.collectCfg.order) do
            local it = inv:FindFirstChild(k)
            if it then C.invPrev[k] = tonumber(it.Value) or 0 end
        end
    end
    return true
end

-- Quest needs a Dungeon Tower floor / Boss Rush wave or clear: turn the arena automation on
-- (difficulty the quest allows) and keep it until the quest is claimed; then leave the run.
RX["questsStartArena"] = function(t, now)
    local Q = S.quests
    RX["questsStopFish"]()
    RX["questsStopBounty"]()
    if S.running and not S.arena.on then
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    end
    Q.collectKey = nil
    S.collect.pending = nil
    Q.farmTarget = nil
    if t.target == "rush" then
        -- lowest difficulty the quest accepts (a run that fails restarts and never ends the line)
        local want = "Easy"
        if type(t.targets) == "table" and #t.targets > 0 then
            -- by rank, not by list position
            local rank = { Easy = 1, Medium = 2, Hard = 3, Extreme = 4 }
            want = t.targets[1]
            for _, d in ipairs(t.targets) do
                if (rank[d] or 99) < (rank[want] or 99) then want = d end
            end
        end
        if Q.arenaKind ~= "rush" then
            RX["questsStopArena"]()
            Q.arenaDiffHome = S.rush.difficulty
        end
        if S.rush.difficulty ~= want and not S.rush.active then
            S.rush.difficulty = want
            pcall(function() if ui.rushDiffDropdown then ui.rushDiffDropdown:SetValue(want) end end)
        end
        if not S.rush.auto then
            setRushAuto(true)
            pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(true) end end)
        end
        Q.arenaKind = "rush"
        Q.message = "boss rush " .. want .. ": " .. tostring(S.rush.message or "")
    else
        if Q.arenaKind ~= "dungeon" then RX["questsStopArena"]() end
        if not S.dungeon.auto then
            setDungeonAuto(true)
            pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(true) end end)
        end
        Q.arenaKind = "dungeon"
        Q.message = "dungeon: " .. tostring(S.dungeon.message or "")
    end
    Q.mode = "arena"
    return true
end

RX["questsStopArena"] = function()
    local Q = S.quests
    local k = Q.arenaKind
    if not k then return end
    Q.arenaKind = nil
    if Q.mode == "arena" then Q.mode = "idle" end
    if k == "rush" then
        if S.rush.auto then
            setRushAuto(false)
            pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(false) end end)
        end
        if Q.arenaDiffHome then
            S.rush.difficulty = Q.arenaDiffHome
            pcall(function() if ui.rushDiffDropdown then ui.rushDiffDropdown:SetValue(Q.arenaDiffHome) end end)
            Q.arenaDiffHome = nil
        end
    elseif S.dungeon.auto then
        setDungeonAuto(false)
        pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(false) end end)
    end
end

-- While the World Boss / a Void Portal holds the farm the quest tick is paused: keep fetching
-- and claim finished quests anyway (the Voided kills quest sat at 50/50 until the portal closed)
RX["questsEventTick"] = function()
    local Q = S.quests
    if not Q.complete or Q.startPending or Q.stopPending then return end
    local now = os.clock()
    if not Q.fetching and now >= (Q.evNext or 0) then
        Q.evNext = now + 3
        Q.fetching = true
        task.spawn(function()
            pcall(RX.questsFetch)
            Q.fetching = false
            Q.evReady = true
        end)
    end
    if not Q.evReady then return end
    Q.evReady = false
    for _, t in ipairs(Q.tasks or {}) do
        local locked = t.sys == "bp" and t.track == "Premium" and not Q.bpPremium
        if not locked and not t.claimed and (tonumber(t.progress) or 0) >= (tonumber(t.goal) or 1) then
            if RX.questsClaim(t) then
                Q.claimed = (tonumber(Q.claimed) or 0) + 1
                Q.done = (tonumber(Q.done) or 0) + 1
                Q.message = "claimed " .. tostring(t.target or t.desc or t.id)
                Q.evNext = 0
            end
            break
        end
    end
    RX["questsVoidRelease"]()
    pcall(RX.questsUpdateStatus)
end

-- Auto Void Portal turned on for a Voided quest: turn it off again once no such quest is left
RX["questsVoidRelease"] = function()
    local Q = S.quests
    if not Q.voidByQuest or #(Q.tasks or {}) == 0 then return end
    for _, t in ipairs(Q.tasks or {}) do
        if t.cat == "Void" and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1) then return end
    end
    Q.voidByQuest = false
    if S.voidp.auto then pcall(function() RX["setVoidAuto"](false) end) end
end

function RX.questsStopActions()
    local Q = S.quests
    if RX.castBusy() then return end
    RX["questsStopFish"]()
    RX["questsStopBounty"]()
    RX.questsCombatOff()
    if S.running then
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    end
    Q.collectKey = nil
    S.collect.pending = nil
    S.collect.phase = "idle"
    S.collect.nodes = 0
    Q.mode = "idle"
    Q.farmTarget = nil
    releaseMotion()
end

function RX.questsValueSig(sel)
    local Q = S.quests
    local map = Q.keyByLabel or {}
    local parts = {}
    for _, label in ipairs(Q.dropdownLabels or {}) do
        local key = map[label]
        if key and sel and sel[key] == true then parts[#parts + 1] = label end
    end
    return table.concat(parts, "|")
end

function RX.questsSyncDropdown()
    local Q = S.quests
    local dd = ui.questsSelect
    if not dd then return end
    local tasks = Q.tasks or {}
    local values, labelByKey, keyByLabel, seenLabel = {}, {}, {}, {}
    for _, t in ipairs(tasks) do
        local key = tostring(t.sys) .. ":" .. tostring(t.id)
        if not labelByKey[key] then
            local prefix = ""
            if t.sys == "golden" then
                prefix = (t.section == "Weekly") and "Weekly · " or "Daily · "
            elseif t.sys == "guild" then
                prefix = "Guild · "
            elseif t.sys == "path" then
                prefix = ""
            else
                prefix = (t.track == "Premium") and "Pass Premium · " or "Pass · "
            end
            local base = prefix .. tostring(t.desc or t.target or t.id)
            if t.sys == "path" then base = tostring(t.label) end
            local label = base
            local n = 2
            while seenLabel[label] do
                label = base .. " (" .. n .. ")"
                n += 1
            end
            seenLabel[label] = true
            values[#values + 1] = label
            labelByKey[key] = label
            keyByLabel[label] = key
        end
    end
    Q.labelByKey, Q.keyByLabel, Q.dropdownLabels = labelByKey, keyByLabel, values
    local old = Q.selected or {}
    local newSel, selectedByLabel, sigParts = {}, {}, {}
    for _, label in ipairs(values) do
        local key = keyByLabel[label]
        local on = true
        if old[key] ~= nil then on = old[key] == true end
        newSel[key] = on
        if on then selectedByLabel[label] = true end
        sigParts[#sigParts + 1] = key .. "=" .. label
    end
    Q.selected = newSel
    local sig = table.concat(sigParts, "|")
    local valueSig = RX.questsValueSig(newSel)
    Q.dropdownSilent = true
    if sig ~= (Q.dropdownSig or "") then
        Q.dropdownSig = sig
        pcall(function() dd:SetValues(values) end)
    end
    if valueSig ~= (Q.dropdownValueSig or "") then
        Q.dropdownValueSig = valueSig
        pcall(function() dd:SetValue(selectedByLabel) end)
    end
    Q.dropdownSilent = false
end

function RX.questsPickDamageTarget()
    for _, nm in ipairs({ "Giant Statue", "Colossal Titan", "Bandit Chief" }) do
        if ROWS[nm] then return nm end
    end
    for _, b in ipairs(BOSSES or {}) do
        if ROWS[b.name] then return b.name end
    end
    return "Bandit"
end

function RX.questsDecide(now)
    local Q = S.quests
    local tasks = Q.tasks or {}
    local function usable(t)
        if t.sys == "bp" and t.track == "Premium" and not Q.bpPremium then return false end
        -- a path quest asks for Golden quests: do them even when not selected
        if t.sys == "golden" and Q.needGolden then return true end
        local key = tostring(t.sys) .. ":" .. tostring(t.id)
        if Q.selected ~= nil and Q.selected[key] == false then return false end
        return true
    end
    Q.needGolden = false
    for _, t in ipairs(tasks) do
        if t.sys == "path" and t.cat == "Golden" and not t.claimed
            and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
            and (Q.selected == nil or Q.selected["path:" .. tostring(t.id)] ~= false) then
            Q.needGolden = true
        end
    end
    if #tasks == 0 then
        Q.task = nil
        Q.mode = "idle"
        Q.phase = "idle"
        Q.message = "Waiting for reset"
        RX.questsStopActions()
        return
    end
    if Q.task then
        local found
        for _, t in ipairs(tasks) do
            if t.sys == Q.task.sys and t.id == Q.task.id then found = t; break end
        end
        Q.task = found
        if Q.task and (Q.task.claimed or not usable(Q.task)) then Q.task = nil end
    end
    -- 1) claim finished quests (also the ones not selected: a finished quest only needs the
    -- claim, leaving it unclaimed only loses the reward)
    for _, t in ipairs(tasks) do
        local locked = t.sys == "bp" and t.track == "Premium" and not Q.bpPremium
        if not locked and not t.claimed and (tonumber(t.progress) or 0) >= (tonumber(t.goal) or 1) then
            if RX.questsClaim(t) then
                Q.claimed = (tonumber(Q.claimed) or 0) + 1
                Q.done = (tonumber(Q.done) or 0) + 1
                Q.message = "claimed " .. tostring(t.target or t.desc or t.id)
                Q.forceFetch = true
                Q.cNext = now + 0.8
                Q.task = nil
                return
            else
                Q.cNext = now + 2.0
                Q.forceFetch = true
                return
            end
        end
    end
    RX["questsVoidRelease"]()
    -- 2) restart claimed Battle Pass quests (spend gold once per mission)
    if Q.restart then
        for _, t in ipairs(tasks) do
            if t.sys == "bp" and t.claimed and not t.restarted and (t.track == "Free" or Q.bpPremium) then
                local cost = tonumber(t.cost) or 5000
                local gold = tonumber(statValue("Gold")) or 0
                local key = t.sys .. ":" .. t.id
                if gold >= cost and now >= (Q.restartTry[key] or 0) then
                    Q.restartTry[key] = now + 15
                    if RX.questsRestart(t) then
                        Q.restarted = (tonumber(Q.restarted) or 0) + 1
                        Q.message = "restarted " .. tostring(t.target or t.desc or t.id)
                        Q.forceFetch = true
                        Q.cNext = now + 0.9
                        Q.task = nil
                        return
                    end
                end
            end
        end
    end
    -- 2b) race rolls are instant (no travel): do them right away, then put the race back
    local rollLeft = false
    for _, t in ipairs(tasks) do
        if usable(t) and not t.claimed and t.cat == "RollRace"
            and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1) then
            if RX["questsRollRace"](now) then
                rollLeft = true
            end
            break
        end
    end
    if not rollLeft and Q.raceHome and now >= (Q.rollNext or 0) then
        Q.rollNext = now + 3
        RX["questsRestoreRace"]()
    end
    -- 3) keep the current task action if still valid
    local cur = Q.task
    if cur and (cur.claimed or not usable(cur) or (tonumber(cur.progress) or 0) >= (tonumber(cur.goal) or 1)) then
        cur = nil
        Q.task = nil
    end
    if cur then
        if cur.cat == "CollectItem" then
            if Q.mode ~= "collect" or Q.collectKey ~= cur.target then
                if not RX.questsStartCollect(cur, now) then
                    Q.task = nil
                    cur = nil
                end
            end
        elseif cur.cat == "MobKilled" then
            local target = tostring(cur.target or "")
            if ROWS[target] then
                if Q.mode ~= "farm" or Q.farmTarget ~= target then RX.questsStartFarm(target, now, cur.targets) end
            else
                Q.task = nil
                cur = nil
            end
        elseif cur.cat == "Damage" or cur.cat == "SkillUsed" then
            local target = Q.farmTarget
            if not target or target == "" or not ROWS[target] then target = RX.questsPickDamageTarget() end
            if Q.mode ~= "farm" or Q.farmTarget ~= target then RX.questsStartFarm(target, now) end
        elseif cur.cat == "Fish" then
            if Q.mode ~= "fish" or not S.fish.auto then RX["questsStartFish"](now) end
        elseif cur.cat == "Gold" or cur.cat == "Level" then
            if Q.mode ~= "bounty" or not S.bounty.auto then RX["questsStartBounty"](now) end
        elseif cur.cat == "Arena" then
            RX["questsStartArena"](cur, now)
        else
            Q.task = nil
            cur = nil
        end
    end
    if cur then
        Q.phase = "working"
        Q.taskSince = Q.taskSince or now
        -- a skill cast left "waiting cast" (or "starting") on screen: show the action again
        if Q.message == "waiting cast" or Q.message == "starting" then
            if Q.mode == "collect" and Q.collectKey then
                Q.message = "collecting " .. tostring(Q.collectKey)
            elseif Q.mode == "farm" and Q.farmTarget then
                Q.message = "farming " .. tostring(Q.farmTarget)
            elseif Q.mode == "fish" then
                Q.message = "fishing"
            end
        end
        return
    end
    -- 4) pick a new unfinished quest (CollectItem -> MobKilled -> Damage/SkillUsed)
    local pick
    if Q.arenaKind then
        -- inside a Dungeon / Boss Rush run for a quest: finish it before anything else
        for _, t in ipairs(tasks) do
            if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
                and t.cat == "Arena" then
                pick = t; break
            end
        end
    end
    for _, t in ipairs(tasks) do
        if pick then break end
        if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
            and t.cat == "CollectItem" and RX.collectCfg.items[tostring(t.target or "")] then
            pick = t; break
        end
    end
    if not pick then
        for _, t in ipairs(tasks) do
            if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
                and t.cat == "MobKilled" and ROWS[tostring(t.target or "")] then
                pick = t; break
            end
        end
    end
    if not pick then
        for _, t in ipairs(tasks) do
            if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
                and (t.cat == "Damage" or t.cat == "SkillUsed") then
                pick = t; break
            end
        end
    end
    if not pick then
        for _, t in ipairs(tasks) do
            if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
                and (t.cat == "Gold" or t.cat == "Level") then
                pick = t; break
            end
        end
    end
    if not pick then
        for _, t in ipairs(tasks) do
            if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
                and t.cat == "Fish" then
                pick = t; break
            end
        end
    end
    if not pick then
        for _, t in ipairs(tasks) do
            if usable(t) and not t.claimed and (tonumber(t.progress) or 0) < (tonumber(t.goal) or 1)
                and t.cat == "Arena" then
                pick = t; break
            end
        end
    end
    if not pick then
        Q.task = nil
        Q.mode = "idle"
        Q.phase = "idle"
        local anySelected = false
        for _, t in ipairs(tasks) do
            local key = tostring(t.sys) .. ":" .. tostring(t.id)
            if Q.selected == nil or Q.selected[key] ~= false then anySelected = true; break end
        end
        if not anySelected and #tasks > 0 then
            Q.message = "No quests selected"
        else
            Q.message = (Q.rawGolden or Q.rawBp) and "Waiting for reset" or "No quest data"
            for _, t in ipairs(tasks) do
                if t.cat == "PlayTime" and usable(t) and not t.claimed then Q.message = "waiting play time" end
            end
            for _, t in ipairs(tasks) do
                if t.sys == "path" and t.cat == "Manual" and usable(t) then
                    Q.message = "do manually: " .. tostring(t.label) .. " · " .. tostring(t.desc)
                    break
                elseif t.sys == "path" and usable(t) and (t.cat == "Void" or t.cat == "Golden" or t.cat == "WorldBoss") then
                    Q.message = (t.cat == "Void" and "waiting Void Portal: " or (t.cat == "Golden"
                        and "waiting Golden quests: " or "waiting World Boss: ")) .. tostring(t.desc)
                    Q.waitBounty = Q.message
                    break
                end
            end
        end
        if Q.waitBounty then
            -- waiting for the World Boss / a Void Portal: farm bounties meanwhile (Auto World
            -- Boss / Auto Void Portal take over when it shows up, then this resumes)
            RX["questsStopArena"]()
            RX["questsStartBounty"](now)
            Q.message = Q.waitBounty .. " · bounties meanwhile"
            Q.waitBounty = nil
            return
        end
        RX["questsStopArena"]()
        RX.questsStopActions()
        return
    end
    Q.task = pick
    Q.phase = "working"
    Q.taskSince = now
    if pick.cat ~= "Arena" then RX["questsStopArena"]() end
    if pick.cat == "Arena" then
        RX["questsStartArena"](pick, now)
    elseif pick.cat == "CollectItem" then
        if RX.questsStartCollect(pick, now) then
            Q.message = "collecting " .. tostring(pick.target)
        else
            Q.task = nil
        end
    elseif pick.cat == "MobKilled" then
        RX.questsStartFarm(tostring(pick.target), now, pick.targets)
        Q.message = "farming " .. (type(pick.targets) == "table" and #pick.targets > 1
            and table.concat(pick.targets, " / ") or tostring(pick.target))
    elseif pick.cat == "Fish" then
        if not RX["questsStartFish"](now) then Q.task = nil end
    elseif pick.cat == "Gold" or pick.cat == "Level" then
        if not RX["questsStartBounty"](now) then Q.task = nil end
    else
        local nm = RX.questsPickDamageTarget()
        RX.questsStartFarm(nm, now)
        Q.message = "farming " .. nm
    end
end

function RX.questsUpdateStatus()
    if not ui.questAutoTiles then return end
    local Q = S.quests
    ui.questAutoTiles:Set("done", tostring(tonumber(Q.done) or 0))
    ui.questAutoTiles:Set("claimed", tostring(tonumber(Q.claimed) or 0))
    ui.questAutoTiles:Set("restarted", tostring(tonumber(Q.restarted) or 0))
    local task = Q.task
    if ui.questTaskRow then
        local label = "—"
        if task then
            label = tostring(task.desc or task.target or task.id)
            if task.cat == "Damage" or task.cat == "SkillUsed" or (task.sys == "path" and task.cat == "MobKilled") then
                if Q.farmTarget and not label:find(tostring(Q.farmTarget), 1, true) then
                    label = label .. " · " .. tostring(Q.farmTarget)
                end
            end
        end
        ui.questTaskRow:SetValue(label, task and "Neutral" or "Muted")
    end
    if ui.questProgressRow then
        local v = "—"
        if task then v = tostring(tonumber(task.progress) or 0) .. "/" .. tostring(tonumber(task.goal) or 1) end
        ui.questProgressRow:SetValue(v)
    end
    if ui.questStateRow then
        local st = (Q.message ~= "" and tostring(Q.message)) or (Q.complete and "running" or "idle")
        local tone = "Neutral"
        if not Q.complete then
            tone = "Muted"
        elseif Q.mode == "farm" or Q.mode == "collect" then
            tone = "Success"
        elseif Q.mode == "idle" then
            tone = "Warning"
        end
        ui.questStateRow:SetValue(st, tone)
    end
    if ui.questResetRow then ui.questResetRow:SetValue(Q.resetText ~= "" and Q.resetText or "—") end
    local bpItems, gItems, guildItems, pathItems = {}, {}, {}, {}
    for _, t in ipairs(Q.tasks or {}) do
        local prog = math.min(tonumber(t.progress) or 0, tonumber(t.goal) or 1)
        local locked = t.sys == "bp" and t.track == "Premium" and not Q.bpPremium
        local item = {
            Name = tostring(t.desc or t.target or t.id),
            Value = tostring(prog) .. "/" .. tostring(tonumber(t.goal) or 1),
            Tag = locked and "locked" or (t.claimed and (t.restarted and "2x" or "done") or (t.restarted and "2x" or nil)),
            Tone = (locked or t.claimed) and "Muted" or "Gold",
            Dim = locked or t.claimed == true,
        }
        if t.sys == "golden" then
            item.Name = (t.section == "Weekly" and "W: " or "D: ") .. item.Name
            gItems[#gItems + 1] = item
        elseif t.sys == "guild" then
            item.Name = "G: " .. item.Name
            guildItems[#guildItems + 1] = item
        elseif t.sys == "path" then
            item.Name = tostring(t.short) .. " " .. tostring(t.index) .. "/" .. tostring(t.total) .. ": " .. item.Name
            if t.cat == "Manual" then item.Tag = "manual" end
            pathItems[#pathItems + 1] = item
        else
            item.Name = (t.track == "Premium" and "P: " or "") .. item.Name
            bpItems[#bpItems + 1] = item
        end
    end
    if ui.questBpList then ui.questBpList:SetItems(bpItems) end
    if ui.questGoldenList then ui.questGoldenList:SetItems(gItems) end
    if ui.questGuildList then ui.questGuildList:SetItems(guildItems) end
    if ui["questPathList"] then ui["questPathList"]:SetItems(pathItems) end
end

function RX.setQuestsAuto(v)
    if S.worldboss.active then RX["wbEnd"]() end
    if S.voidp.active then RX["vpEnd"]() end
    local Q = S.quests
    v = v == true
    if v then
        if Q.startPending then return end
        if RX.castBusy() then
            Q.startPending = true
            Q.message = "starting after cast"
            S.weapon.auto = false
            S.weapon.next = 0
            pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(false) end end)
            RX.questsUpdateStatus()
            return
        end
    else
        if Q.startPending then
            Q.startPending = false
            Q.message = ""
            pcall(function()
                S.quests.silent = true
                if ui.questsAutoToggle then ui.questsAutoToggle:SetValue(false) end
                S.quests.silent = false
            end)
            RX.questsUpdateStatus()
            return
        end
        if RX.castBusy() then
            if Q.complete then
                Q.complete = false
                Q.stopPending = true
                Q.forceFetch = false
                Q.message = "stopping after cast"
                S.weapon.auto = false
                S.weapon.next = 0
                pcall(function() if ui.weaponAutoSkills then ui.weaponAutoSkills:SetValue(false) end end)
                pcall(function()
                    S.quests.silent = true
                    if ui.questsAutoToggle then ui.questsAutoToggle:SetValue(false) end
                    S.quests.silent = false
                end)
                RX.questsUpdateStatus()
            end
            return
        end
    end
    if Q.complete == v and not (not v and (Q.stopPending or Q.snapshot ~= nil)) then return end
    if v then
        Q.complete = true
        Q.forceFetch = true
        Q.cNext = 0
        Q.dataNext = 0
        Q.uiNext = 0
        Q.task = nil
        Q.mode = "idle"
        Q.phase = "idle"
        Q.message = "starting"
        Q.combatReady = false
        Q.collectKey = nil
        Q.farmTarget = nil
        Q.done, Q.claimed, Q.restarted = 0, 0, 0
        Q.restartTry = {}
        local copy = {}
        for k in pairs(S.selected or {}) do copy[k] = true end
        local wcopy = {}
        for k in pairs(S.weapon.selected or {}) do wcopy[k] = true end
        Q.snapshot = {
            running = S.running, selected = copy, target = S.selectedTarget, bountyAuto = S.bounty.auto,
            fishAuto = S.fish.auto, rushAuto = S.rush.auto, dungeonAuto = S.dungeon.auto,
            relicAuto = S.relicFarm.auto, collectAuto = S.collect.auto,
        }
        Q.weaponSnap = {
            autoM1 = S.autoM1, autoTravel = S.autoTravel,
            weaponAuto = S.weapon.auto, weaponSelected = wcopy,
        }
        if S.collect.auto then RX.setCollectAuto(false) end
        if S.bounty.auto then
            setBountyAuto(false)
            pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(false) end end)
        end
        if S.fish.auto then
            S.fish.auto = false
            pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(false) end end)
        end
        if S.rush.auto and setRushAuto then
            setRushAuto(false)
            pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(false) end end)
        end
        if S.dungeon.auto and setDungeonAuto then
            setDungeonAuto(false)
            pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(false) end end)
        end
        if S.relicFarm.auto and setRelicFarm then
            pcall(setRelicFarm, false)
            pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(false) end end)
        end
        releaseMotion()
        if S.running then
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
        S.selected = {}
        S.selectedTarget = nil
        resetFarmProgress()
        pcall(refreshRows)
        pcall(updateLabels)
    else
        Q.complete = false
        Q.stopPending = false
        Q.castWait = false
        Q.forceFetch = false
        if S.collect.message == "Auto Complete is on" then S.collect.message = "" end
        Q.task = nil
        Q.collectKey = nil
        Q.mode = "idle"
        Q.phase = "idle"
        Q.message = ""
        Q.farmTarget = nil
        RX["questsStopFish"]()
        RX["questsStopBounty"]()
        pcall(RX["questsStopArena"])
        pcall(RX["questsRestoreRace"])
        S.collect.pending = nil
        S.collect.phase = "idle"
        S.collect.nodes = 0
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        releaseMotion()
        RX.questsRestoreCombat()
        local snap = Q.snapshot
        Q.snapshot = nil
        S.selected = {}
        S.selectedTarget = nil
        resetFarmProgress()
        pcall(refreshRows)
        if snap then
            local copy = {}
            for k in pairs(snap.selected or {}) do copy[k] = true end
            S.selected = copy
            S.selectedTarget = snap.target
            if S.selectedTarget and not S.selected[S.selectedTarget] then S.selectedTarget = next(S.selected) end
            pcall(refreshRows)
            if snap.running and next(S.selected) ~= nil then
                setRunning(true)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
            else
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
            end
            if snap.bountyAuto and not S.bounty.auto then
                setBountyAuto(true)
                pcall(function() if ui.bountyToggle then ui.bountyToggle:SetValue(true) end end)
            end
            if snap.fishAuto and not S.fish.auto then
                pcall(function() if ui.fishAutoToggle then ui.fishAutoToggle:SetValue(true) end end)
            end
            if snap.rushAuto and not S.rush.auto and setRushAuto then
                setRushAuto(true)
                pcall(function() if ui.rushToggle then ui.rushToggle:SetValue(true) end end)
            end
            if snap.dungeonAuto and not S.dungeon.auto and setDungeonAuto then
                setDungeonAuto(true)
                pcall(function() if ui.dungeonToggle then ui.dungeonToggle:SetValue(true) end end)
            end
            if snap.relicAuto and not S.relicFarm.auto and setRelicFarm then
                pcall(setRelicFarm, true)
                pcall(function() if ui.relicToggle then ui.relicToggle:SetValue(true) end end)
            end
            if snap.collectAuto and not S.collect.auto then
                RX.setCollectAuto(true)
                pcall(function()
                    S.collect.silent = true
                    if ui.collectToggle then ui.collectToggle:SetValue(true) end
                    S.collect.silent = false
                end)
            end
        end
        pcall(updateLabels)
    end
    pcall(function()
        S.quests.silent = true
        if ui.questsAutoToggle then ui.questsAutoToggle:SetValue(Q.complete) end
        S.quests.silent = false
    end)
    RX.questsUpdateStatus()
    RX.collectUpdateStatus()
end

function RX.questsAutoTick()
    local Q = S.quests
    if Q.startPending then
        if RX.castBusy() then
            if os.clock() >= (Q.uiNext or 0) then Q.uiNext = os.clock() + 0.5; RX.questsUpdateStatus() end
            return
        end
        Q.startPending = false
        RX.setQuestsAuto(true)
        return
    end
    if Q.stopPending then
        if RX.castBusy() then
            if os.clock() >= (Q.uiNext or 0) then Q.uiNext = os.clock() + 0.5; RX.questsUpdateStatus() end
            return
        end
        Q.stopPending = false
        RX.setQuestsAuto(false)
        return
    end
    if not Q.complete or not S.alive then return end
    if RX.castBusy() then
        local nowCast = os.clock()
        Q.castWait = true
        Q.message = "waiting cast"
        if nowCast >= (Q.uiNext or 0) then Q.uiNext = nowCast + 0.5; RX.questsUpdateStatus() end
        return
    end
    if Q.castWait then
        Q.castWait = false
        Q.forceFetch = true
        Q.dataNext = 0
        Q.cNext = 0
    end
    local now = os.clock()
    -- The fetch invokes 4-6 remotes (~0.5-0.8 s). Run it in its own thread: blocking the main
    -- loop that long froze the farm movement and the noclipped character fell through the floor
    -- and died (the "keeps resetting my character" report).
    if (Q.forceFetch or now >= (Q.dataNext or 0)) and not Q.fetching then
        Q.forceFetch = false
        Q.dataNext = now + 3.0
        Q.fetching = true
        task.spawn(function()
            pcall(RX.questsFetch)
            Q.fetching = false
            Q.fetchReady = true
        end)
    end
    if Q.fetchReady then
        Q.fetchReady = false
        RX.questsSyncDropdown()
        RX.questsDecide(os.clock())
        RX.questsUpdateStatus()
    end
    if Q.mode == "farm" and Q.farmTarget and not S.running and not S.arena.on then
        if Q.task and not Q.task.claimed and (tonumber(Q.task.progress) or 0) < (tonumber(Q.task.goal) or 1) then
            if not S.selected[Q.farmTarget] then
                S.selected = { [Q.farmTarget] = true }
                for _, nm in ipairs(Q.farmTargets or {}) do S.selected[nm] = true end
                S.selectedTarget = Q.farmTarget
            end
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        end
    end
    if now >= (Q.uiNext or 0) then
        Q.uiNext = now + 0.5
        RX.questsUpdateStatus()
        RX.collectUpdateStatus()
    end
end

--// ===================== WORLD BOSS / CHEST / GUILD =====================
-- The Abyss Dragon is a Model with the IsWorldBoss attribute inside workspace.WorldBoss (or
-- Mobs) and spawns on a global 3 h timer. While it is alive, Auto World Boss hands the farm
-- over to it (same snapshot/restore idea as the arena) and gives the selection back after.
function RX.findWorldBoss()
    for _, folderName in ipairs({ "WorldBoss", "Mobs", "ClientMobs" }) do
        local folder = workspace:FindFirstChild(folderName)
        if folder then
            for _, m in ipairs(folder:GetChildren()) do
                if m:IsA("Model") and m:GetAttribute("IsWorldBoss") == true then
                    local root, h = mobModelRoot(m)
                    if root and h and not isTargetDead(m, h) then return m, h, root end
                end
            end
        end
    end
    return nil
end

-- Next spawn: WorldBoss remote attribute NextSpawnAt (server time) and the boss kind the game
-- picks for that spawn (WorldBossConfig.kindForSpawn: Abyss Dragon or King of Beasts).
RX["wbNextInfo"] = function()
    local r = Remotes:FindFirstChild("WorldBoss")
    local at = r and tonumber(r:GetAttribute("NextSpawnAt"))
    if not at then return nil end
    local left = math.max(0, math.floor(at - workspace:GetServerTimeNow()))
    local kind = ""
    pcall(function()
        local cfg = require(Modules:WaitForChild("WorldBossConfig", 2))
        local k = cfg.kindForSpawn and cfg.kindForSpawn(at)
        local def = k and cfg.forKind and cfg.forKind(k)
        kind = def and tostring(def.BossName or k) or tostring(k or "")
    end)
    return (kind ~= "" and (kind .. " in ") or "in ") .. string.format("%dh%02d", left // 3600, (left % 3600) // 60)
end

-- Server flag: true while the boss is up, even when its model is not streamed in yet.
function RX.wbLive()
    local r = Remotes:FindFirstChild("WorldBoss")
    if r and r:GetAttribute("Active") == true then
        return true, tostring(r:GetAttribute("BossName") or "Abyss Dragon")
    end
    return false
end

-- Far from the arena the model does not exist on the client: travel there first.
function RX.wbTravel()
    local W = S.worldboss
    local now = os.clock()
    if now - (W.lastTp or 0) < 4 then return end
    local _, _, root = body()
    if not root then return end
    local ok, cfg = pcall(require, Modules:WaitForChild("WorldBossConfig", 5))
    local center = ok and type(cfg) == "table" and cfg.Arena and cfg.Arena.Center or nil
    if not center then
        W.message = "arena position unavailable"
        return
    end
    local dist = (root.Position - center).Magnitude
    if dist <= 140 then
        W.message = "waiting for " .. W.name
        return
    end
    W.lastTp = now
    W.message = "going to the arena"
    if dist > 900 then
        fire(Remotes.RequestTeleport, "Shadow Realm")
    else
        teleportNearPos(center)
    end
end

function RX.wbBegin(m, bossName)
    if S.voidp.active then RX["vpEnd"]() end
    local W = S.worldboss
    local nm = m and m.Name or bossName
    if ROWS[nm] == nil then ROWS[nm] = { name = nm, level = m and readLevel(m) or 0 } end
    if BOSS_NAMES[nm] == nil then BOSS_NAMES[nm] = true end
    W.name = nm
    W.snapshot = {
        running = S.running, selected = copySet(S.selected), target = S.selectedTarget,
        autoM1 = S.autoM1, autoTravel = S.autoTravel,
    }
    if not S.autoM1 then
        S.autoM1 = true
        pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(true) end end)
    end
    S.autoTravel = true
    S.weapon.next = 0
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = { [nm] = true }
    S.selectedTarget = nm
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    W.active = true
    W.message = "fighting " .. nm
    W.traveling = m == nil
    if W.traveling then
        W.message = "going to the arena"
        W.lastTp = 0
        setRunning(false)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    else
        setRunning(true)
        pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
    end
    refreshRows()
    pcall(updateLabels)
end

function RX.wbEnd()
    local W = S.worldboss
    if not W.active then return end
    S.loot.runs["World Boss"] += 1
    S.loot.dirty = true
    local snap = W.snapshot
    W.active = false
    W.snapshot = nil
    W.name = ""
    W.message = "ended"
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    setRunning(false)
    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    if snap then
        S.autoM1 = snap.autoM1 == true
        pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(S.autoM1) end end)
        S.autoTravel = snap.autoTravel == true
        S.weapon.next = 0
        S.selected = copySet(snap.selected)
        S.selectedTarget = snap.target
        if S.selectedTarget and not S.selected[S.selectedTarget] then
            S.selectedTarget = next(S.selected)
        end
        refreshRows()
        if snap.running and next(S.selected) ~= nil then
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        end
    end
    pcall(updateLabels)
end

function RX.setWorldBossAuto(v)
    local W = S.worldboss
    v = v == true
    W.auto = v
    W.next = 0
    W.message = v and "watching" or ""
    if not v and W.active then RX["wbEnd"]() end
    S.worldboss.silent = true
    pcall(function() if ui.worldBossToggle then ui.worldBossToggle:SetValue(v) end end)
    S.worldboss.silent = false
    pcall(updateLabels)
end

function RX.worldBossTick()
    local W = S.worldboss
    if not W.auto then
        if W.active then RX["wbEnd"]() end
        return
    end
    local now = os.clock()
    if now < W.next then return end
    W.next = now + 0.5
    if S.arena.on then
        W.present = false
        return
    end
    -- only Boss Rush / Dungeon have priority; everything else is paused for the boss
    if not W.active and (S.rush.auto or S.dungeon.auto or P:GetAttribute("InDungeon") == true
        or #RX.arenaMobList("rush") > 0 or #RX.arenaMobList("dungeon") > 0) then
        W.present = false
        W.message = "waiting: Rush/Dungeon"
        return
    end
    if W.active then
        -- the user took the selection over (or paused): stop the world boss automation
        if S.selectedTarget ~= W.name or not S.selected[W.name] or (not W.traveling and not S.running) then
            W.auto = false
            W.message = "cancelled"
            local stopped = not W.traveling and not S.running
            RX["wbEnd"]()
            if stopped and S.running then
                setRunning(false)
                pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
            end
            S.worldboss.silent = true
            pcall(function() if ui.worldBossToggle then ui.worldBossToggle:SetValue(false) end end)
            S.worldboss.silent = false
            return
        end
    end
    local m = RX.findWorldBoss()
    local live, bossName = RX.wbLive()
    if m then
        W.present = true
        if not W.active then
            RX.wbBegin(m)
        elseif W.traveling then
            W.traveling = false
            W.message = "fighting " .. W.name
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        end
    elseif live then
        W.present = true
        if not W.active then
            RX.wbBegin(nil, bossName)
        elseif not W.traveling then
            W.traveling = true
            releaseMotion()
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
        RX.wbTravel()
    else
        W.present = false
        W.traveling = false
        if W.active then
            RX["wbEnd"]()
        elseif W.message == "waiting: Rush/Dungeon" then
            W.message = "watching"
        end
    end
end

--// ===================== VOID PORTAL =====================
-- Timed event: every ROLL_INTERVAL (6 min) a portal may open on a random island for DURATION
-- (6 min). While it is open the island mobs carry Voided = true on their workspace.Mobs model
-- (50% stronger, more XP/gold, Void Trace drops). The VoidPortal remote announces
-- "Opened"/"Active"/"Closed" with the island name (same names as workspace.Portals).
-- Auto Void Portal hands the farm over to the Voided mobs (World Boss style snapshot) and gives
-- the previous activity back when the portal closes. Rush/Dungeon/World Boss come first.
pcall(function()
    local r = Remotes:FindFirstChild("VoidPortal")
    if not r then return end
    table.insert(S.connections, r.OnClientEvent:Connect(function(kind, island)
        local V = S.voidp
        if kind == "Opened" or kind == "Active" then
            V.island = tostring(island or "")
            V.openedAt = os.clock()
        elseif kind == "Closed" and (V.island == "" or tostring(island or "") == V.island) then
            V.island = ""
        end
    end))
end)

-- Voided models in workspace.Mobs (they exist even when their parts are not streamed in)
RX["vpScan"] = function()
    local list, names, seen = {}, {}, {}
    local folder = workspace:FindFirstChild("Mobs")
    if not folder then return list, names end
    for _, m in ipairs(folder:GetChildren()) do
        if m:IsA("Model") and m:GetAttribute("Voided") == true and m:GetAttribute("BossRush") ~= true
            and m:GetAttribute("Dungeon") ~= true and m:GetAttribute("IsWorldBoss") ~= true then
            list[#list + 1] = m
            if not seen[m.Name] then
                seen[m.Name] = true
                names[#names + 1] = m.Name
            end
        end
    end
    return list, names
end

RX["vpKey"] = function(set)
    local t = {}
    for nm, on in pairs(set or {}) do
        if on then t[#t + 1] = nm end
    end
    table.sort(t)
    return table.concat(t, "|")
end

RX["vpApply"] = function(pick)
    local V = S.voidp
    local set = {}
    for _, nm in ipairs(pick) do
        set[nm] = true
        if ROWS[nm] == nil then ROWS[nm] = { name = nm, level = 0 } end
    end
    local key = RX["vpKey"](set)
    if key == V.key then return end
    V.key = key
    S.selected = set
    if not (S.selectedTarget and set[S.selectedTarget]) then S.selectedTarget = pick[1] end
    refreshRows()
end

RX["vpBegin"] = function(pick)
    local V = S.voidp
    V.snapshot = {
        running = S.running, selected = copySet(S.selected), target = S.selectedTarget,
        autoM1 = S.autoM1, autoTravel = S.autoTravel,
    }
    if not S.autoM1 then
        S.autoM1 = true
        pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(true) end end)
    end
    -- travel is done here (straight to the portal island); the farm must not hop elsewhere
    S.autoTravel = false
    S.weapon.next = 0
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    V.key = ""
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    V.active = true
    V.traveling = true
    V.lastTp = 0
    RX["vpApply"](pick)
    setRunning(false)
    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    pcall(updateLabels)
end

RX["vpEnd"] = function()
    local V = S.voidp
    if not V.active then return end
    local snap = V.snapshot
    V.active = false
    V.traveling = false
    V.snapshot = nil
    V.key = ""
    V.message = "ended"
    releaseMotion()
    if S.holdOn then
        pcall(function() Hold.setAuto(false) end)
        S.holdOn = false
    end
    S.selected = {}
    S.selectedTarget = nil
    S.targetModel, S.targetHum, S.targetRoot = nil, nil, nil
    S.travel = nil
    S.tried = {}
    resetFarmProgress()
    setRunning(false)
    pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
    if snap then
        S.autoM1 = snap.autoM1 == true
        pcall(function() if ui.m1Toggle then ui.m1Toggle:SetValue(S.autoM1) end end)
        S.autoTravel = snap.autoTravel == true
        S.weapon.next = 0
        S.selected = copySet(snap.selected)
        S.selectedTarget = snap.target
        if S.selectedTarget and not S.selected[S.selectedTarget] then
            S.selectedTarget = next(S.selected)
        end
        refreshRows()
        if snap.running and next(S.selected) ~= nil then
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        end
    end
    pcall(updateLabels)
end

RX["setVoidAuto"] = function(v)
    local V = S.voidp
    v = v == true
    V.auto = v
    V.next = 0
    V.message = v and "watching" or ""
    if not v and V.active then RX["vpEnd"]() end
    V.silent = true
    pcall(function() if ui["voidToggle"] then ui["voidToggle"]:SetValue(v) end end)
    V.silent = false
    pcall(updateLabels)
end

-- Far from the island: the game's own teleport to the island, else hop to a Voided mob pivot.
RX["vpTravel"] = function(alive)
    local V = S.voidp
    local now = os.clock()
    if now - (V.lastTp or 0) < 4 then return end
    local _, _, root = body()
    if not root then return end
    local best, bestD
    for _, m in ipairs(alive) do
        local okP, pv = pcall(function() return m:GetPivot().Position end)
        if okP and pv.Magnitude > 1 then
            local d = (pv - root.Position).Magnitude
            if not bestD or d < bestD then best, bestD = pv, d end
        end
    end
    local portals = workspace:FindFirstChild("Portals")
    local pm = V.island ~= "" and portals and portals:FindFirstChild(V.island) or nil
    local canIsland = pm ~= nil
    if pm and not best then
        -- already on the island (the game teleport lands next to its portal): wait for the mobs
        local okP, pp = pcall(function() return pm:GetPivot().Position end)
        if okP and (pp - root.Position).Magnitude < 600 then
            V.message = "waiting for voided mobs on " .. V.island
            return
        end
    end
    V.lastTp = now
    if canIsland and (not bestD or bestD > 900) then
        fire(Remotes.RequestTeleport, V.island)
        V.message = "going to " .. V.island
    elseif best then
        teleportNearPos(best)
        V.message = "going to the portal"
    else
        V.message = "looking for the portal"
    end
end

RX["voidTick"] = function()
    local V = S.voidp
    if not V.auto then
        if V.active then RX["vpEnd"]() end
        return
    end
    local now = os.clock()
    if now < V.next then return end
    V.next = now + 0.5
    if V.island ~= "" and now - (V.openedAt or 0) > 400 then V.island = "" end
    if S.arena.on or S.rush.auto or S.dungeon.auto or P:GetAttribute("InDungeon") == true
        or S.worldboss.active then
        if V.active then RX["vpEnd"]() end
        V.message = S.worldboss.active and "waiting: World Boss" or "waiting: Rush/Dungeon"
        return
    end
    local all, names = RX["vpScan"]()
    -- regular mobs first (they die fast, so more Void Trace rolls); bosses only if alone
    local pick = {}
    for _, nm in ipairs(names) do
        if not BOSS_NAMES[nm] then pick[#pick + 1] = nm end
    end
    if #pick == 0 then pick = names end
    if #pick == 0 and V.island == "" then
        V.present = false
        if V.active then RX["vpEnd"]() end
        V.message = "watching"
        return
    end
    V.present = true
    if V.active then
        -- the user took the farm over (paused it or changed the selection): stop the automation
        if (not V.traveling and not S.running) or (V.key ~= "" and RX["vpKey"](S.selected) ~= V.key) then
            V.auto = false
            RX["vpEnd"]()
            V.message = "cancelled"
            V.silent = true
            pcall(function() if ui["voidToggle"] then ui["voidToggle"]:SetValue(false) end end)
            V.silent = false
            return
        end
    end
    if not V.active then RX["vpBegin"](pick) end
    if #pick > 0 then RX["vpApply"](pick) end
    local wanted = {}
    for _, nm in ipairs(pick) do wanted[nm] = true end
    local live, alive = false, {}
    for _, m in ipairs(all) do
        if wanted[m.Name] then
            local h = m:FindFirstChildOfClass("Humanoid")
            if not h or h.Health > 0 then
                alive[#alive + 1] = m
                local r = mobModelRoot(m)
                if r and h and not isTargetDead(m, h) then live = true end
            end
        end
    end
    local where = V.island ~= "" and (" on " .. V.island) or ""
    if live then
        if V.traveling or not S.running then
            V.traveling = false
            setRunning(true)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(true) end end)
        end
        V.message = "farming voided mobs" .. where
    elseif #alive > 0 or #pick == 0 then
        if not V.traveling then
            V.traveling = true
            releaseMotion()
            setRunning(false)
            pcall(function() if ui.farmToggle then ui.farmToggle:SetValue(false) end end)
        end
        RX["vpTravel"](alive)
    else
        V.message = "waiting for respawn" .. where
    end
end

-- Netherwing Chest: OpenChest spends one chest key (GetData.ChestItemCount tells how many).
function RX.chestTick()
    local C = S.chest
    if not C.auto then return end
    local now = os.clock()
    if now < C.next then return end
    C.next = now + 1.7
    local bp = Remotes:FindFirstChild("BattlePass")
    local get, open = bp and bp:FindFirstChild("GetData"), bp and bp:FindFirstChild("OpenChest")
    if not (get and open) then
        C.message = "no remote"
        return
    end
    local okD, d = inv(get)
    if not okD or type(d) ~= "table" then
        C.message = "data failed"
        return
    end
    C.season = tostring(d.SeasonId or "")
    C.keys = tonumber(d.ChestItemCount) or 0
    if C.keys <= 0 then
        C.message = "no keys"
        return
    end
    S.loot.tag, S.loot.tagUntil = "Chests", os.clock() + 2.5
    local ok, res = inv(open)
    if ok and res ~= false then
        C.opened += 1
        C.keys -= 1
        C.message = "opened"
    else
        C.message = "open failed: " .. tostring(res):sub(1, 36)
    end
end

function RX.setChestAuto(v)
    local C = S.chest
    C.auto = v == true
    C.next = 0
    C.message = C.auto and "starting" or ""
    S.chest.silent = true
    pcall(function() if ui.chestAutoToggle then ui.chestAutoToggle:SetValue(C.auto) end end)
    S.chest.silent = false
end

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
pcall(function() RX["applyToggleButton"]() end)
Library:SetIslandEnabled(true)

refreshRows()
refreshWeapons()
refreshAllLabels()
-- SaveManager can restore a popped-out state keyed by the old config; keep the new tabs docked.
pcall(function() if ui.collectStatusBox then ui.collectStatusBox:SetPoppedOut(false) end end)
pcall(function() if ui.questStatusBox then ui.questStatusBox:SetPoppedOut(false) end end)
pcall(RX.collectUpdateStatus)
pcall(RX.questsUpdateStatus)

task.spawn(function()
    pcall(function()
        RX.questsFetch()
        RX.questsSyncDropdown()
        RX.questsUpdateStatus()
    end)
    -- Autoload config: applied only after the dynamic lists are filled (accessories, weapons and
    -- skills, quests); a multi dropdown drops any saved value that is not in its list yet.
    pcall(function() RX["accRefresh"](true) end)
    pcall(refreshWeapons)
    task.wait(1)
    if S.alive and Library.SaveManager then
        -- quest lines (Charlotte Path...) stay selected: a config saved before the line existed
        -- has no entry for it and the autoload unticked it (Auto Quests then idled)
        RX["pathGuardUntil"] = os.clock() + 30
        pcall(function() Library.SaveManager:LoadAutoloadConfig() end)
    end
end)

-- Camera watchdog: some game effects (death camera, skill cinematics, NPC dialogue, cutscenes)
-- set the camera to Scriptable or point it at another part and only give it back on their own
-- end. When the farm teleports in the middle of one, the camera stays frozen far from the
-- character. While an automation is on, give the camera back to the character.
RX["cameraWatch"] = function()
    local cam = workspace.CurrentCamera
    local ch = P.Character
    local h = ch and ch:FindFirstChildOfClass("Humanoid")
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    local W = S.camWatch
    local busy = not (cam and h and root) or h.Health <= 0
    local auto = S.running or S.bounty.auto or S.fish.auto or S.collect.auto or S.relic.auto
        or S.rush.auto or S.dungeon.auto or S.worldboss.active or S.quests.auto or S.quests.complete
    if busy or not auto or RX.castBusy() then
        W.scriptSince, W.subjectSince = 0, 0
        return
    end
    local now = os.clock()
    if cam.CameraType == Enum.CameraType.Scriptable then
        if W.scriptSince == 0 then W.scriptSince = now end
    else
        W.scriptSince = 0
    end
    local subj = cam.CameraSubject
    local mine = subj ~= nil and (subj == h or subj:IsDescendantOf(ch))
    if mine then
        W.subjectSince = 0
    elseif W.subjectSince == 0 then
        W.subjectSince = now
    end
    local stuck = (W.scriptSince > 0 and now - W.scriptSince >= 8)
        or (W.subjectSince > 0 and now - W.subjectSince >= 3)
    if not stuck then return end
    W.scriptSince, W.subjectSince = 0, 0
    W.fixed = (W.fixed or 0) + 1
    cam.CameraSubject = h
    cam.CameraType = Enum.CameraType.Custom
    for _, d in ipairs(ch:GetDescendants()) do
        if (d:IsA("BasePart") or d:IsA("Decal")) and d.Name ~= "HumanoidRootPart"
            and (d.LocalTransparencyModifier or 0) > 0.5 then
            d.LocalTransparencyModifier = 0
        end
    end
end

--// ===================== SESSION LOOT =====================
RX["lootActivity"] = function()
    local L = S.loot
    if L.tag and os.clock() < (L.tagUntil or 0) then return L.tag end
    if S.worldboss.active then return "World Boss" end
    if S.voidp.active then return "Void Portal" end
    if S.rush.auto or S.rush.active then return "Rush" end
    if S.dungeon.auto or S.dungeon.active then return "Dungeon" end
    if S.relicFarm.auto then return "Relics" end
    if S.fish.auto then return "Fishing" end
    if S.collect.auto or S.quests.collectKey then return "Collect" end
    if S.bounty.auto then return "Bounties" end
    if S.quests.complete then return "Quests" end
    if S.running then return "Farm" end
    return "Other"
end

RX["lootAdd"] = function(name, d)
    local L = S.loot
    if d == 0 or d ~= d then return end
    if d > 0 then
        local act = RX["lootActivity"]()
        local a = L.acts[act]
        if not a then
            a = { items = {}, gold = 0, n = 0 }
            L.acts[act] = a
        end
        if name == "$gold" then
            a.gold += d
            L.gold += d
        else
            a.items[name] = (a.items[name] or 0) + d
            a.n += d
        end
    else
        if name == "$gold" then
            L.goldSpent += -d
        else
            L.spent[name] = (L.spent[name] or 0) - d
        end
    end
    L.dirty = true
end

RX["lootInit"] = function()
    local L = S.loot
    if L.ready then return end
    local invF = P:FindFirstChild("Inventory")
    local st = P:FindFirstChild("Stats")
    local gold = st and st:FindFirstChild("Gold")
    if not invF or not gold then return end
    L.ready = true
    local function watch(v, isNew)
        if not v:IsA("ValueBase") or L.prev[v] ~= nil then return end
        local cur = tonumber(v.Value) or 0
        L.prev[v] = isNew and 0 or cur
        if isNew and cur ~= 0 then
            L.prev[v] = cur
            RX["lootAdd"](v.Name, cur)
        end
        table.insert(S.connections, v.Changed:Connect(function(nv)
            nv = tonumber(nv) or 0
            local old = L.prev[v]
            if old == nil then return end
            L.prev[v] = nv
            RX["lootAdd"](v.Name, nv - old)
        end))
    end
    for _, v in ipairs(invF:GetChildren()) do watch(v, false) end
    table.insert(S.connections, invF.ChildAdded:Connect(function(v) watch(v, true) end))
    table.insert(S.connections, invF.ChildRemoved:Connect(function(v)
        local old = L.prev[v]
        if old == nil then return end
        L.prev[v] = nil
        RX["lootAdd"](v.Name, -old)
    end))
    L.goldPrev = tonumber(gold.Value) or 0
    table.insert(S.connections, gold.Changed:Connect(function(nv)
        nv = tonumber(nv) or 0
        local old = L.goldPrev or nv
        L.goldPrev = nv
        RX["lootAdd"]("$gold", nv - old)
    end))
end

RX["lootReset"] = function()
    local L = S.loot
    L.t0 = os.clock()
    L.acts, L.spent = {}, {}
    L.gold, L.goldSpent = 0, 0
    for k in pairs(L.runs) do L.runs[k] = 0 end
    L.dirty = true
    L.uiNext = 0
end

do
local function lootTime(sec)
    sec = math.max(0, math.floor(sec))
    local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
    if h > 0 then return string.format("%dh %02dm", h, m) end
    return string.format("%dm", m)
end

-- Rarity the way the game rates drops (BattlePassShared.Rarities: Mythic <= 1%, Legendary <= 5%,
-- Epic <= 12%, Rare <= 25%, Uncommon <= 45%, same colors), from the lowest drop chance of the item
-- on any mob.
local LOOT_RARITIES = {
    { Name = "Mythic", Max = 0.01, Color = Color3.fromRGB(255, 80, 120), Rank = 6 },
    { Name = "Legendary", Max = 0.05, Color = Color3.fromRGB(255, 196, 60), Rank = 5 },
    { Name = "Epic", Max = 0.12, Color = Color3.fromRGB(196, 100, 255), Rank = 4 },
    { Name = "Rare", Max = 0.25, Color = Color3.fromRGB(80, 160, 255), Rank = 3 },
    { Name = "Uncommon", Max = 0.45, Color = Color3.fromRGB(110, 220, 120), Rank = 2 },
    { Name = "Common", Max = 1, Color = Color3.fromRGB(200, 200, 210), Rank = 1 },
}
RX["lootRarity"] = function(item)
    local L = S.loot
    L.rar = L.rar or {}
    local c = L.rar[item]
    if c ~= nil and (c ~= false or os.clock() < (L.rarRetry or 0)) then return c or nil end
    local best
    local function scan(folder)
        if not folder then return end
        for _, m in ipairs(folder:GetChildren()) do
            local drops = m:FindFirstChild("Drops")
            local it = drops and drops:FindFirstChild(item)
            local ch = it and tonumber(it:GetAttribute("DropChance"))
            if ch and ch > 0 and (not best or ch < best) then best = ch end
        end
    end
    scan(game:GetService("ReplicatedStorage"):FindFirstChild("MobTemplates"))
    scan(workspace:FindFirstChild("Mobs"))
    local res = false
    if best then
        for i = 1, #LOOT_RARITIES do
            local r = LOOT_RARITIES[i]
            if best <= r.Max then res = r; break end
        end
    end
    L.rar[item] = res
    if not res then L.rarRetry = os.clock() + 60 end
    return res or nil
end

local function lootSorted(map)
    local arr = {}
    for k, v in pairs(map) do arr[#arr + 1] = { k, v } end
    table.sort(arr, function(a, b)
        if a[2] ~= b[2] then return a[2] < b[2] end
        return a[1] < b[1]
    end)
    return arr
end

RX["lootTick"] = function()
    local L = S.loot
    if not L.ready then RX["lootInit"]() end
    local now = os.clock()
    if now < L.uiNext then return end
    L.uiNext = now + 1
    local el = now - L.t0
    if ui.lootTiles then
        ui.lootTiles:Set("time", lootTime(el))
        ui.lootTiles:Set("gold", fmtNum(L.gold), "Gold")
        ui.lootTiles:Set("gph", fmtNum(el > 60 and math.floor(L.gold * 3600 / el) or 0), "Gold")
    end
    if not L.dirty then return end
    L.dirty = false
    local runs = {}
    for _, k in ipairs({ "Rush", "Dungeon", "World Boss", "Void Portal" }) do
        if (L.runs[k] or 0) > 0 then runs[#runs + 1] = { Name = k, Value = tostring(L.runs[k]) } end
    end
    if ui.lootRunsList then ui.lootRunsList:SetItems(runs) end
    local acts = {}
    for name, a in pairs(L.acts) do
        acts[#acts + 1] = { Name = name, Value = fmtNum(a.n) .. " items · " .. fmtNum(a.gold) .. " g", sort = a.gold + a.n }
    end
    table.sort(acts, function(x, y) return x.sort > y.sort end)
    if ui.lootActsList then ui.lootActsList:SetItems(acts) end
    local spent = {}
    if L.goldSpent > 0 then spent[#spent + 1] = { Name = "Gold", Value = fmtNum(L.goldSpent), Tone = "Muted" } end
    for _, e in ipairs(lootSorted(L.spent)) do spent[#spent + 1] = { Name = e[1], Value = fmtNum(e[2]), Tone = "Muted" } end
    if ui.lootSpentList then ui.lootSpentList:SetItems(spent) end
    local changed = false
    for name, sec in pairs(ui.lootSections or {}) do
        local a = L.acts[name]
        local items = {}
        if a then
            local arr = lootSorted(a.items)
            local rank = {}
            for _, e in ipairs(arr) do
                local r = RX["lootRarity"](e[1])
                rank[e[1]] = r
            end
            table.sort(arr, function(x, y)
                local rx, ry = rank[x[1]], rank[y[1]]
                local kx, ky = rx and rx.Rank or 0, ry and ry.Rank or 0
                if kx ~= ky then return kx > ky end
                if x[2] ~= y[2] then return x[2] < y[2] end
                return x[1] < y[1]
            end)
            for _, e in ipairs(arr) do
                local r = rank[e[1]]
                items[#items + 1] = {
                    Name = e[1],
                    Tag = (r and r.Rank >= 4) and r.Name or nil,
                    Value = "+" .. fmtNum(e[2]),
                    Tone = r and r.Color or "Neutral",
                }
            end
        end
        local show = #items > 0
        if show then sec.list:SetItems(items) end
        if sec.shown ~= show then
            sec.shown = show
            changed = true
            pcall(function() sec.cap.Frame.Visible = show end)
            pcall(function() sec.list.Frame.Visible = show end)
        end
    end
    if changed and ui.lootItemsBox and ui.lootItemsBox.Resize then pcall(ui.lootItemsBox.Resize, ui.lootItemsBox) end
    if ui.lootBox and ui.lootBox.Resize then pcall(ui.lootBox.Resize, ui.lootBox) end
end
end
pcall(RX["lootInit"])

task.spawn(function()
    -- a failing subsystem must not stop the others, but the error has to show up in the console
    local lastLog = {}
    local function step(name, fn)
        local ok, err = pcall(fn)
        if ok then return end
        local now = os.clock()
        if now - (lastLog[name] or -60) < 10 then return end
        lastLog[name] = now
        print("[Frutuoso HUB] Blade Odyssey " .. name .. " error: " .. tostring(err):sub(1, 160))
    end
    while S.alive do
        local ok, err = pcall(farmStep)
        if not ok then
            S.status = "Error"
            S.reason = tostring(err):sub(1, 160)
        end
        local now = os.clock()
        if now >= S.nextUI then
            S.nextUI = now + 0.15
            pcall(updateLabels)
        end
        if not (S.worldboss.active or S.voidp.active) then step("bountyTick", bountyTick) end
        step("statsTick", RX.statsTick)
        step("accTick", RX["accTick"])
        step("perfTick", RX["perfTick"])
        if not (S.worldboss.active or S.voidp.active) then step("questsAutoTick", RX.questsAutoTick) else step("questsEventTick", RX["questsEventTick"]) end
        if not (S.worldboss.active or S.voidp.active) then step("collectTick", RX.collectTick) end
        if not (S.worldboss.active or S.voidp.active) then step("fishTick", fishTick) end
        step("questsTick", questsTick)
        if not (S.worldboss.active or S.voidp.active) then step("traitTick", traitTick) end
        if not (S.worldboss.active or S.voidp.active) then step("traitRoutineTick", RX["traitRoutineTick"]) end
        step("raceTick", raceTick)
        if not (S.worldboss.active or S.voidp.active) then step("relicTick", relicTick) end
        step("rushTick", RX.rushTick)
        step("dungeonTick", RX.dungeonTick)
        step("worldBossTick", RX.worldBossTick)
        step("voidTick", RX["voidTick"])
        step("chestTick", RX.chestTick)
        step("nativeSkillsTick", RX.nativeSkillsTick)
        step("trackerTick", trackerTick)
        step("cameraWatch", RX["cameraWatch"])
        step("lootTick", RX["lootTick"])
        task.wait(0.05)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(espTick)
        task.wait(0.25)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(refreshInfo)
        pcall(refreshAllLabels)
        pcall(RefreshSizeLabel)
        task.wait(0.5)
    end
end)
pcall(RefreshSizeLabel)

print("[Frutuoso HUB] Blade Odyssey loaded")
