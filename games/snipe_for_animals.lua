-- [[ Frutuoso HUB - Snipe For Animals ]]
-- Official Snipe For Animals script (place 134649509355224) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm (auto snipe) - Upgrades - Pets - Rewards - Exploits - Player - Config
-- Headless control: ScreenGui FrutuosoSnipeState > BindableFunction FrutuosoSnipeControl
--   Status - Configure - Start - Stop - Fire - Unload
--
-- Mecanica confirmada ao vivo (v1145):
--   * Troca de tiro: ShotFx:FireServer(pos) e HerdShoot:FireServer(HerdId, lucky, tostring(seq))
--     SO funciona com o personagem na linha de tiro (tag ScopeZone) e com o Scope ativo.
--   * Servidor recusa ("HerdRefused" -> "Wait") tiro fora do alcance (ScopeReach.edge),
--     cadencia < ~0.3s (Herd.ShotCooldown) e lucky sem ticket (LuckySnipes).
--   * GunShopBuy(id) / GunShopEquip(id) funcionam de qualquer lugar (testado).
--   * Pets: EggAction via Inventory.send ("Equip"/"Unequip"/"EquipBest"/"Sell"/"SellAll").
--   * Farm upgrade: FarmUpgrade:FireServer() sem args, exige estar no painel do proprio plot.
--   * Dummy: AfkUpgrade(nextLevel) com o personagem na estacao (Origin) e AfkLeave para sair.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local CS = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local P = Players.LocalPlayer

local PLACE_ID = 134649509355224
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/snipe_for_animals.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoSnipeState")
        if state then
            local c = state:FindFirstChild("FrutuosoSnipeControl")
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
    booted = false,
    placeId = game.PlaceId,
    autoSnipe = true,
    autoScope = true,
    autoLeaveAfk = true,
    useLucky = false,
    targetMode = "Rarity",
    minTier = "Any",
    shotDelay = 0.42,
    autoGun = true,
    autoFarm = true,
    autoDummy = false,
    autoEquipBest = true,
    autoSell = true,
    autoTrail = true,
    autoChest = true,
    autoOffline = true,
    autoAfkTrain = false,
    antiAfk = true,
    walkSpeed = 16,
    jumpPower = 50,
    phase = "idle",
    message = "",
    shots = 0,
    caught = 0,
    refusals = 0,
    lastRefused = "",
    lastRefusedAt = 0,
    lastRefusedId = nil,
    seq = math.random(100000, 900000),
    lastShot = 0,
    lastGun = 0,
    lastFarm = 0,
    lastDummy = 0,
    lastTrail = 0,
    lastChest = 0,
    lastEquip = 0,
    lastSell = 0,
    lastAfkPoke = 0,
    upgrades = 0,
    sold = 0,
    offlineDone = false,
    testCadence = "—",
    testRange = "—",
    testLucky = "—",
    codeText = "",
    prefsFile = "FrutuosoSnipe/prefs.json",
    M = {},
}

local PREF_KEYS = {
    "autoSnipe", "autoScope", "autoLeaveAfk", "useLucky", "targetMode", "minTier", "shotDelay",
    "autoGun", "autoFarm", "autoDummy", "autoEquipBest", "autoSell", "autoTrail",
    "autoChest", "autoOffline", "autoAfkTrain", "antiAfk", "walkSpeed", "jumpPower",
}

local RX = {}
local ui = {}

--// ===================== PREFS =====================
RX.savePrefs = function()
    if not S.booted then return end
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

--// ===================== REMOTE / MODULE HELPERS =====================
RX.notify = function(text)
    S.message = tostring(text)
end

RX.remote = function(name)
    local rem = RS:FindFirstChild("Remotes")
    return rem and rem:FindFirstChild(name) or nil
end

RX.fire = function(name, ...)
    local r = RX.remote(name)
    if not r then return false end
    local args = { ... }
    return (pcall(function() r:FireServer(table.unpack(args)) end))
end

RX.invoke = function(name, ...)
    local r = RX.remote(name)
    if not r then return false, "no remote" end
    local args = { ... }
    local ok, res = pcall(function() return r:InvokeServer(table.unpack(args)) end)
    if not ok then return false, tostring(res) end
    return true, res
end

RX.mod = function()
    local M = S.M
    local shared = RS:FindFirstChild("Shared")
    if not shared then return M end
    local function get(key, name)
        if M[key] ~= nil then return M[key] end
        local m = shared:FindFirstChild(name)
        if not m then return nil end
        local ok, res = pcall(require, m)
        if ok then M[key] = res end
        return M[key]
    end
    get("Config", "Config")
    get("GunShop", "GunShop")
    get("Farm", "Farm")
    get("AfkStation", "AfkStation")
    get("Eggs", "Eggs")
    get("ScopeReach", "ScopeReach")
    get("AnimalIndex", "AnimalIndex")
    get("LuckySnipe", "LuckySnipe")
    local client = P.PlayerScripts:FindFirstChild("Client")
    if client then
        if M.Scope == nil then
            local m = client:FindFirstChild("Scope")
            if m then local ok, res = pcall(require, m) if ok then M.Scope = res end end
        end
        if M.Inventory == nil then
            local m = client:FindFirstChild("Inventory")
            if m then local ok, res = pcall(require, m) if ok then M.Inventory = res end end
        end
    end
    return M
end

RX.character = function()
    local ch = P.Character
    if not ch then return nil end
    return ch, ch:FindFirstChild("HumanoidRootPart"), ch:FindFirstChildOfClass("Humanoid")
end

RX.tp = function(pos, yOff)
    local ch, root = RX.character()
    if not root or not pos then return false end
    local y = tonumber(yOff) or 3
    pcall(function()
        root.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
        root.CFrame = CFrame.new(pos + Vector3.new(0, y, 0))
    end)
    return true
end

RX.zone = function()
    local zones = CS:GetTagged("ScopeZone")
    return zones[1]
end

RX.station = function()
    local st = workspace:FindFirstChild("AfkStations")
    return st and st:FindFirstChild(tostring(P.UserId)) or nil
end

RX.farm = function()
    local farms = workspace:FindFirstChild("Farms")
    if not farms then return nil end
    for _, f in ipairs(farms:GetChildren()) do
        if f:GetAttribute("Owner") == P.UserId then return f end
    end
    return nil
end

RX.herd = function()
    return workspace:FindFirstChild("HerdView")
end

RX.gunPad = function()
    local pads = CS:GetTagged("GunShopPad")
    return pads[1]
end

RX.money = function()
    return tonumber(P:GetAttribute("Money")) or 0
end

RX.edge = function()
    local M = RX.mod()
    if not (M.ScopeReach and M.ScopeReach.edge and M.ScopeReach.zoomOf) then return nil end
    local ok, edge = pcall(function() return M.ScopeReach.edge(M.ScopeReach.zoomOf(P)) end)
    if ok and type(edge) == "number" then return edge end
    return nil
end

RX.pets = function()
    local M = RX.mod()
    local inv = M.Inventory
    if not inv or type(inv.state) ~= "table" then return {}, {} end
    return inv.state.Pets or {}, inv.state.Equipped or {}
end

RX.petCap = function()
    local M = RX.mod()
    if not (M.Eggs and M.Eggs.penHolds) then return 8 end
    local lvl = tonumber(P:GetAttribute("FarmLevel")) or 1
    local ok, cap = pcall(M.Eggs.penHolds, lvl)
    if ok and type(cap) == "number" then return cap end
    return 8
end

RX.send = function(action, id)
    local M = RX.mod()
    if not (M.Inventory and M.Inventory.send) then return false end
    local ok
    if id ~= nil then ok = pcall(M.Inventory.send, action, id) else ok = pcall(M.Inventory.send, action) end
    return ok == true
end

--// ===================== REBANHO / RARIDADE =====================
-- Cada bicho tem um tier (Common..Event) e um stage; o rank vem de Eggs.TierRank.
RX.buildTiers = function()
    if S.tiers then return S.tiers end
    local M = RX.mod()
    local map = {}
    if M.AnimalIndex and M.AnimalIndex.stages then
        local oks, stages = pcall(M.AnimalIndex.stages)
        if oks and type(stages) == "table" then
            for si, st in ipairs(stages) do
                for _, an in ipairs(st.Animals or {}) do
                    if type(an) == "table" and an.name then
                        local tier = tostring(an.tier or "Common")
                        local rank = 1
                        if M.Eggs and type(M.Eggs.TierRank) == "table" and M.Eggs.TierRank[tier] then
                            rank = tonumber(M.Eggs.TierRank[tier]) or 1
                        end
                        map[tostring(an.name)] = {
                            tier = tier,
                            rank = rank,
                            stage = si,
                            stageName = tostring(st.name or ""),
                            shown = tostring(an.shown or an.name),
                            name = tostring(an.name),
                        }
                    end
                end
            end
        end
    end
    if next(map) ~= nil then S.tiers = map end
    return S.tiers or {}
end

RX.tierOf = function(name)
    local tiers = RX.buildTiers()
    local info = tiers[tostring(name)]
    if info then return info end
    local n = tostring(name)
    for k, v in pairs(tiers) do
        if #k < #n and n:sub(-#k) == k then return v end
    end
    return { tier = "?", rank = 0, stage = 0, stageName = "?", shown = tostring(name) }
end

RX.minRank = function()
    local map = { ["Any"] = 0, ["Uncommon+"] = 2, ["Rare+"] = 3, ["Epic+"] = 4, ["Legendary+"] = 5 }
    return map[tostring(S.minTier or "Any")] or 0
end

--// ===================== EVENTOS DO REBANHO =====================
RX.hookRefused = function()
    local r = RX.remote("HerdRefused")
    if r and not S.refusedConn then
        S.refusedConn = r.OnClientEvent:Connect(function(a1, a2)
            local now = os.clock()
            S.refusals = S.refusals + 1
            S.lastRefused = tostring(a2 or "?")
            S.lastRefusedAt = now
            if type(a1) == "number" then
                S.lastRefusedId = a1
                S.refusedAt = S.refusedAt or {}
                S.refusedAt[a1] = now
                -- fora da janela do kill-lock, um id recusado com "Wait" e fantasma
                -- (ja morto por outro jogador) ou inalcancavel: nao insistir nele.
                local sinceKill = now - (tonumber(S.lastKillAt) or -999)
                if sinceKill > 9.0 then
                    S.dead = S.dead or {}
                    S.dead[a1] = now
                end
            end
            local pause = tostring(a2) == "Wait" and 1.1 or 1.5
            S.lockUntil = math.max(S.lockUntil or 0, now + pause)
            S.phase = "refused"
        end)
    end
    local k = RX.remote("HerdKill")
    if k and not S.killConn then
        S.killConn = k.OnClientEvent:Connect(function(a1, a2, a3, a4, a5)
            local now = os.clock()
            if type(a1) == "number" then
                S.dead = S.dead or {}
                S.dead[a1] = now
            end
            if a2 == nil or a2 == P.UserId then
                S.kills = (S.kills or 0) + 1
                S.lastKill = tostring(a3 or "")
                local info = RX.tierOf(a3)
                local mut = (a5 ~= nil and a5 ~= false and tostring(a5) ~= "None") and (" " .. tostring(a5)) or ""
                S.lastCatch = string.format("%s%s [%s]", tostring(info.shown or a3), mut, tostring(info.tier))
                -- kill-lock do rebanho (Herd.KillLock = 4s no modulo; medido ~6-7s na pratica)
                S.lockUntil = now + 6.6
                S.lastKillAt = now
            end
        end)
    end
end

-- remove ids mortos/recusados que ja sairam do HerdView (evita acumular)
RX.pruneHerd = function()
    local hv = RX.herd()
    if not hv then return end
    local alive = {}
    for _, m in ipairs(hv:GetChildren()) do
        local id = m:GetAttribute("HerdId")
        if id then alive[id] = true end
    end
    if S.dead then for id in pairs(S.dead) do if not alive[id] then S.dead[id] = nil end end end
    if S.refusedAt then for id in pairs(S.refusedAt) do if not alive[id] then S.refusedAt[id] = nil end end end
end

--// ===================== SNIPE =====================
-- Escolhe o bicho dentro do alcance (parede MAX RANGE = ScopeReach.edge do zoom atual).
-- Modos: Rarity (tier maior primeiro, empate = mais perto), Near, Far.
RX.pickTarget = function(limit)
    local hv = RX.herd()
    if not hv then return nil end
    local now = os.clock()
    local dead = S.dead or {}
    local refusedAt = S.refusedAt or {}
    local recent = S.recent or {}
    local minRank = RX.minRank()
    local mode = tostring(S.targetMode or "Rarity")
    local best, bestZ, bestId, bestRank, bestScore
    for _, m in ipairs(hv:GetChildren()) do
        local id = m:GetAttribute("HerdId")
        local hb = id and m:FindFirstChild("Hitbox")
        if hb and not dead[id] then
            local z = m:GetPivot().Position.Z
            local tRef = refusedAt[id]
            local tShot = recent[id]
            local blocked = (tRef ~= nil and now - tRef < 1.6) or (tShot ~= nil and now - tShot < 1.0)
            if not blocked and z < limit then
                local info = RX.tierOf(m.Name)
                local rank = tonumber(info.rank) or 0
                if rank >= minRank then
                    local score
                    if mode == "Near" then
                        score = -z
                    elseif mode == "Far" then
                        score = z
                    else
                        score = rank * 100000 - z
                    end
                    if not bestScore or score > bestScore then
                        best, bestZ, bestId, bestRank, bestScore = m, z, id, rank, score
                    end
                end
            end
        end
    end
    return best, bestZ, bestId, bestRank
end

RX.shoot = function(model, lucky)
    local hb = model:FindFirstChild("Hitbox")
    if not hb then return false end
    local id = model:GetAttribute("HerdId")
    S.recent = S.recent or {}
    S.recent[id] = os.clock()
    S.recentN = (S.recentN or 0) + 1
    if S.recentN > 150 then
        S.recentN = 0
        local now = os.clock()
        for k, t in pairs(S.recent) do
            if now - t > 10 then S.recent[k] = nil end
        end
    end
    S.seq = S.seq + 1
    RX.fire("ShotFx", hb.Position)
    RX.fire("HerdShoot", id, lucky == true, tostring(S.seq))
    S.shots = S.shots + 1
    S.lastShot = os.clock()
    return true
end

-- Garante linha de tiro + scope. Retorna true quando pode atirar.
RX.ensureLine = function()
    local M = RX.mod()
    local Scope = M.Scope
    if P:GetAttribute("OnScopeLine") ~= true then return false end
    if Scope and Scope.isActive and Scope.isActive() then return true end
    pcall(function()
        if Scope and Scope.enter then return Scope.enter({ yaw = 0, pitch = 0, introDelay = 0.1 }) end
    end)
    task.wait(0.25)
    return Scope and Scope.isActive and Scope.isActive() or false
end

RX.snipeStep = function()
    S.phase = "idle"
    if not S.autoSnipe then return end
    if os.clock() < (S.busyUntil or 0) then S.phase = "busy"; return end
    if S.autoAfkTrain then S.phase = "afk mode"; return end

    local M = RX.mod()
    local Scope = M.Scope
    local ch, root, hum = RX.character()
    if not root or (hum and hum.Health <= 0) then S.phase = "no char"; return end

    local st = RX.station()
    local training = P:GetAttribute("AfkTraining") == true or (st and st:GetAttribute("Active") == true)
    if training then
        if S.autoLeaveAfk then
            S.phase = "leaving afk"
            RX.fire("AfkLeave")
            local z = RX.zone()
            if z then RX.tp(z.Position, 3) end
            task.wait(0.5)
        else
            S.phase = "afk"
        end
        return
    end

    local onLine = P:GetAttribute("OnScopeLine") == true
    local active = Scope and Scope.isActive and Scope.isActive() or false
    if not onLine or not active then
        if S.autoScope then
            S.phase = "scoping"
            local z = RX.zone()
            if z and (not onLine or (z.Position - root.Position).Magnitude > 6) then
                RX.tp(z.Position, 3)
                task.wait(0.45)
            end
            if not (Scope and Scope.isActive and Scope.isActive()) then
                pcall(function() Scope.enter({ yaw = 0, pitch = 0, introDelay = 0.1 }) end)
                task.wait(0.3)
            end
        end
        return
    end

    local now = os.clock()
    if S.lockUntil and now < S.lockUntil then
        S.phase = "kill lock"
        return
    end
    local delay = math.clamp(tonumber(S.shotDelay) or 0.42, 0.3, 3)
    if now - (S.lastShot or 0) < delay then S.phase = "cooldown"; return end

    RX.pruneHerd()
    local edge = RX.edge()
    if not edge then S.phase = "loading"; return end
    local limit = edge - 5
    local model, z, id, rank = RX.pickTarget(limit)
    if not model then S.phase = "waiting"; return end

    local tickets = tonumber(P:GetAttribute("LuckySnipes")) or 0
    local lucky = S.useLucky and tickets > 0
    RX.shoot(model, lucky)
    local info = RX.tierOf(model.Name)
    S.targetName = string.format("%s [%s] z=%.0f", tostring(model.Name), tostring(info.tier), z or 0)
    S.phase = "shot"
end

--// ===================== GUN SHOP =====================
RX.gunList = function()
    local M = RX.mod()
    local GunShop = M.GunShop
    if not GunShop then return {} end
    local out = {}
    if type(GunShop.ById) == "table" then
        for id, g in pairs(GunShop.ById) do
            out[#out + 1] = {
                Id = tonumber(g.Id or id) or id,
                Name = tostring(g.Name or ("Gun " .. tostring(id))),
                Price = tonumber(g.Price or g[4]) or 0,
                Order = tonumber(g.Order) or tonumber(g[1]) or tonumber(id) or 0,
            }
        end
    elseif type(GunShop.Guns) == "table" then
        for i, g in ipairs(GunShop.Guns) do
            out[#out + 1] = {
                Id = tonumber(g.Id or g[1]) or i,
                Name = tostring(g.Name or g[2] or ("Gun " .. i)),
                Price = tonumber(g.Price or g[4]) or 0,
                Order = tonumber(g.Order) or tonumber(g[1]) or i,
            }
        end
    end
    table.sort(out, function(a, b) return (a.Price or 0) < (b.Price or 0) end)
    return out
end

RX.nextGun = function()
    local M = RX.mod()
    local GunShop = M.GunShop
    if not GunShop then return nil end
    local owned = {}
    if GunShop.owned then
        local ok, res = pcall(GunShop.owned, P)
        if ok and type(res) == "table" then owned = res end
    end
    for _, g in ipairs(RX.gunList()) do
        if not owned[g.Id] then return g end
    end
    return nil
end

RX.gunTick = function()
    if not S.autoGun then return end
    if os.clock() - S.lastGun < 1.6 then return end
    local M = RX.mod()
    local GunShop = M.GunShop
    if not GunShop then return end
    S.lastGun = os.clock()
    local money = RX.money()

    local g = RX.nextGun()
    if g and money >= g.Price and g.Price > 0 then
        -- GunShopBuy exige estar no balcao: "Walk up to the shop!"
        local pad = RX.gunPad()
        local ch, root = RX.character()
        if pad and root and (root.Position - pad.Position).Magnitude > 7 then
            local Scope = M.Scope
            if Scope and Scope.isActive and Scope.isActive() then pcall(function() Scope.exit() end) end
            S.busyUntil = os.clock() + 1.2
            RX.tp(pad.Position, 3)
            task.wait(0.4)
        end
        RX.fire("GunShopBuy", g.Id)
        S.upgrades = S.upgrades + 1
        RX.notify("bought " .. tostring(g.Name))
        task.wait(0.45)
    end
    if GunShop.best then
        local ok, best = pcall(GunShop.best, P)
        if ok and best then
            local bestId = tonumber(best.Id or best[1])
            if bestId and tonumber(P:GetAttribute("GunId")) ~= bestId then
                RX.fire("GunShopEquip", bestId)
                RX.notify("equip " .. tostring(best.Name or bestId))
            end
        end
    end
end

--// ===================== FARM UPGRADE =====================
RX.farmInfo = function()
    local farm = RX.farm()
    local M = RX.mod()
    if not farm then return nil end
    local lvl = tonumber(farm:GetAttribute("Level")) or 1
    local maxLvl = tonumber(farm:GetAttribute("MaxLevel")) or 6
    local price = nil
    if lvl < maxLvl and M.Farm and type(M.Farm.Prices) == "table" then
        price = tonumber(M.Farm.Prices[lvl + 1])
    end
    return farm, lvl, maxLvl, price
end

RX.farmTick = function(force)
    if not S.autoFarm and not force then return end
    if os.clock() - S.lastFarm < 2.5 then return end
    local farm, lvl, maxLvl, price = RX.farmInfo()
    if not farm then return end
    S.lastFarm = os.clock()
    if lvl >= maxLvl or not price then return end
    if RX.money() < price then return end
    local up = farm:FindFirstChild("Upgrade")
    local screen = up and up:FindFirstChild("Screen")
    if screen and screen:IsA("BasePart") then
        local M = RX.mod()
        local Scope = M.Scope
        if Scope and Scope.isActive and Scope.isActive() then pcall(function() Scope.exit() end) end
        S.busyUntil = os.clock() + 1.6
        RX.tp(screen.Position, 3)
        task.wait(0.35)
    end
    RX.fire("FarmUpgrade")
    S.upgrades = S.upgrades + 1
    S.lastFarm = os.clock() + 3
    RX.notify("farm " .. tostring(lvl) .. " -> " .. tostring(lvl + 1))
end

--// ===================== AFK DUMMY =====================
RX.dummyInfo = function()
    local M = RX.mod()
    local lvl = tonumber(P:GetAttribute("AfkTargetLevel")) or 0
    if not (M.AfkStation and type(M.AfkStation.Levels) == "table") then return lvl, nil, nil end
    local nextLvl = lvl + 1
    local entry = M.AfkStation.Levels[nextLvl]
    if not entry then return lvl, nil, nil end
    return lvl, nextLvl, tonumber(entry.Price), tostring(entry.Name)
end

RX.dummyTick = function(force)
    if not S.autoDummy and not force then return end
    if os.clock() - S.lastDummy < 3 then return end
    local lvl, nextLvl, price = RX.dummyInfo()
    if not nextLvl then return end
    S.lastDummy = os.clock()
    if RX.money() < (price or 0) then return end

    local M = RX.mod()
    local Scope = M.Scope
    if Scope and Scope.isActive and Scope.isActive() then pcall(function() Scope.exit() end) end
    S.busyUntil = os.clock() + 3.0
    local st = RX.station()
    if st then
        local origin = st:GetAttribute("Origin")
        local pos = typeof(origin) == "CFrame" and origin.Position or origin
        if typeof(pos) == "Vector3" then RX.tp(pos, 3) end
        task.wait(1.1)
    end
    RX.fire("AfkUpgrade", nextLvl)
    S.upgrades = S.upgrades + 1
    S.lastDummy = os.clock() + 3
    task.wait(0.4)
    RX.fire("AfkLeave")
    RX.notify("dummy " .. tostring(lvl) .. " -> " .. tostring(nextLvl))
end

--// ===================== TRAILS =====================
RX.trailTick = function()
    if not S.autoTrail then return end
    if os.clock() - S.lastTrail < 4 then return end
    local M = RX.mod()
    local AI = M.AnimalIndex
    if not AI or not AI.claimable then return end
    S.lastTrail = os.clock()
    local okc, claimable = pcall(AI.claimable, P)
    if okc and type(claimable) == "table" then
        for stageName, can in pairs(claimable) do
            if can == true then
                RX.fire("ClaimTrail", stageName)
                RX.notify("claim trail " .. tostring(stageName))
                S.lastTrail = os.clock() + 4
                return
            end
        end
    end
    if AI.trail then
        local okt, worn = pcall(AI.trail, P)
        if okt and AI.stages then
            local bestStage, bestIdx = nil, -1
            local oks, stages = pcall(AI.stages)
            if oks and type(stages) == "table" then
                for i, st in ipairs(stages) do
                    local name = type(st) == "table" and st.Name or st
                    if name and claimable and claimable[name] == false then
                        -- ja reivindicada? claimable=false pode ser "ja tem" ou "bloqueada"
                    end
                    local okcl, claimedMap = pcall(AI.claimed, P)
                    if okcl and type(claimedMap) == "table" and name and claimedMap[name] and i > bestIdx then
                        bestIdx, bestStage = i, name
                    end
                end
            end
            if bestStage and worn ~= bestStage then
                RX.fire("EquipTrail", bestStage)
                RX.notify("equip trail " .. tostring(bestStage))
            end
        end
    end
end

--// ===================== FREE CHEST / OFFLINE =====================
RX.chestTick = function()
    if not S.autoChest then return end
    if os.clock() - S.lastChest < 60 then return end
    if S.lastChest == 0 then S.lastChest = os.clock() - 45 end
    S.lastChest = os.clock()
    RX.fire("FreeChestClaim")
end

RX.offlineCheck = function()
    if S.offlineDone then return end
    if os.clock() < 4 then return end
    S.offlineDone = true
    RX.fire("OfflineEarnings", "ask")
    task.wait(0.6)
    if S.autoOffline then RX.fire("OfflineEarnings", "claim") end
end

--// ===================== PETS =====================
RX.countTick = function()
    local pets = RX.pets()
    local n = #pets
    if S.lastPetCount and n > S.lastPetCount then
        S.caught = S.caught + (n - S.lastPetCount)
    end
    S.lastPetCount = n
end

RX.equipTick = function()
    if not S.autoEquipBest then return end
    if os.clock() - S.lastEquip < 2.5 then return end
    local pets = RX.pets()
    if #pets < 2 then return end
    S.lastEquip = os.clock()
    local bestIdle, worstEq = nil, nil
    for _, p in ipairs(pets) do
        local cash = tonumber(p.Cash) or 0
        if p.Equipped == true then
            if not worstEq or cash < worstEq then worstEq = cash end
        else
            if not bestIdle or cash > bestIdle then bestIdle = cash end
        end
    end
    if bestIdle and (worstEq == nil or bestIdle > worstEq) then
        RX.send("EquipBest")
        S.lastEquip = os.clock() + 2
    end
end

RX.sellTick = function(forceExtras)
    if not S.autoSell and not forceExtras then return end
    if os.clock() - S.lastSell < 3 then return end
    local pets = RX.pets()
    local cap = RX.petCap()
    if #pets <= cap and not forceExtras then return end
    S.lastSell = os.clock()
    local pool = {}
    for _, p in ipairs(pets) do
        if p.Equipped ~= true and p.Id ~= nil then
            pool[#pool + 1] = p
        end
    end
    table.sort(pool, function(a, b) return (tonumber(a.Cash) or 0) < (tonumber(b.Cash) or 0) end)
    local excess = #pets - cap
    if forceExtras then excess = #pool end
    if excess > 0 and pool[1] then
        RX.send("Sell", pool[1].Id)
        S.sold = S.sold + 1
        S.lastSell = os.clock() + 1.2
        RX.notify("sold " .. tostring(pool[1].Animal or pool[1].Id))
    end
end

RX.sellAllUnequipped = function()
    local pets = RX.pets()
    local n = 0
    for _, p in ipairs(pets) do
        if p.Equipped ~= true and p.Id ~= nil and n < 25 then
            RX.send("Sell", p.Id)
            S.sold = S.sold + 1
            n = n + 1
            task.wait(0.28)
        end
    end
    RX.notify("sold " .. tostring(n))
end

--// ===================== AFK TRAIN =====================
RX.afkTick = function()
    if not S.autoAfkTrain then return end
    if P:GetAttribute("AfkTraining") == true then
        S.phase = "afk training"
        return
    end
    local st = RX.station()
    if not st then return end
    local origin = st:GetAttribute("Origin")
    local pos = typeof(origin) == "CFrame" and origin.Position or origin
    if typeof(pos) ~= "Vector3" then return end
    local M = RX.mod()
    local Scope = M.Scope
    if Scope and Scope.isActive and Scope.isActive() then pcall(function() Scope.exit() end) end
    RX.tp(pos, 3)
    S.phase = "go afk"
    task.wait(0.8)
end

--// ===================== PLAYER / ANTI AFK =====================
RX.playerTick = function()
    local ch, root, hum = RX.character()
    if hum then
        pcall(function()
            local ws = math.clamp(tonumber(S.walkSpeed) or 16, 8, 120)
            local jp = math.clamp(tonumber(S.jumpPower) or 50, 30, 200)
            if math.abs(hum.WalkSpeed - ws) > 0.01 then hum.WalkSpeed = ws end
            if math.abs(hum.JumpPower - jp) > 0.01 then hum.JumpPower = jp end
        end)
    end
    if S.antiAfk and os.clock() - S.lastAfkPoke > 45 then
        S.lastAfkPoke = os.clock()
        local M = RX.mod()
        local Scope = M.Scope
        if not (Scope and Scope.isActive and Scope.isActive()) and type(mousemoverel) == "function" then
            pcall(function() mousemoverel(2, 0) mousemoverel(-2, 0) end)
        end
    end
end

--// ===================== EXPLOIT TESTS (ao vivo) =====================
-- Resultados ja confirmados no servidor: cadencia < 0.3s -> HerdRefused "Wait";
-- tiro fora do edge -> "Wait"; lucky=true sem ticket -> sem efeito.
RX.testShots = function(n, gap, mode, lucky)
    local edge = RX.edge()
    if not edge then return nil, 0 end
    local refBefore = S.refusals
    local fired = 0
    for _ = 1, n do
        local m
        if mode == "far" then
            local hv = RX.herd()
            local best, bz
            if hv then
                for _, c in ipairs(hv:GetChildren()) do
                    if c:GetAttribute("HerdId") and c:FindFirstChild("Hitbox") then
                        local z = c:GetPivot().Position.Z
                        if z > edge + 40 and (not bz or z < bz) then best, bz = c, z end
                    end
                end
            end
            m = best
        else
            m = RX.pickTarget(edge - 10)
        end
        if m then
            RX.shoot(m, lucky)
            fired = fired + 1
        end
        task.wait(gap)
    end
    task.wait(0.8)
    return fired, S.refusals - refBefore
end

RX.runTest = function(kind)
    if not RX.ensureLine() then
        local z = RX.zone()
        if z then RX.tp(z.Position, 3) task.wait(0.9) end
        RX.ensureLine()
    end
    if kind == "cadence" then
        local fired, ref = RX.testShots(5, 0.09, "near", false)
        S.testCadence = "refused " .. tostring(ref) .. "/" .. tostring(fired or 0)
        RX.notify("cadence test: " .. tostring(ref) .. " refused")
    elseif kind == "range" then
        local fired, ref = RX.testShots(3, 0.5, "far", false)
        S.testRange = "refused " .. tostring(ref) .. "/" .. tostring(fired or 0)
        RX.notify("range test: " .. tostring(ref) .. " refused")
    elseif kind == "lucky" then
        local pets = RX.pets()
        local before = {}
        for _, p in ipairs(pets) do if p.Id then before[p.Id] = true end end
        local fired, ref = RX.testShots(3, 0.6, "near", true)
        task.wait(0.4)
        local gained, mutated = 0, 0
        for _, p in ipairs((RX.pets())) do
            if p.Id and not before[p.Id] then
                gained = gained + 1
                if p.Mutation and p.Mutation ~= "" then mutated = mutated + 1 end
            end
        end
        S.testLucky = "caught " .. tostring(gained) .. ", mut " .. tostring(mutated)
        RX.notify("lucky test: " .. tostring(gained) .. " caught")
    end
end

RX.redeemCode = function(code)
    code = tostring(code or ""):gsub("%s+", "")
    if code == "" then RX.notify("empty code"); return end
    local ok, res = RX.invoke("RedeemCode", code)
    RX.notify("code " .. code .. ": " .. tostring(ok and (type(res) == "table" and (res.ok and "ok" or tostring(res.reason or res.code or "sent")) or tostring(res)) or res))
end

RX.goTo = function(which)
    if which == "line" then
        local z = RX.zone()
        if z then RX.tp(z.Position, 3); RX.notify("tp line") end
    elseif which == "farm" then
        local farm = RX.farm()
        local up = farm and farm:FindFirstChild("Upgrade")
        local screen = up and up:FindFirstChild("Screen")
        if screen then RX.tp(screen.Position, 3); RX.notify("tp farm") end
    elseif which == "station" then
        local st = RX.station()
        if st then
            local origin = st:GetAttribute("Origin")
            local pos = typeof(origin) == "CFrame" and origin.Position or origin
            if typeof(pos) == "Vector3" then RX.tp(pos, 3); RX.notify("tp station") end
        end
    end
end

--// ===================== WINDOW + HOME + DISCORD =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "SNIPE FOR ANIMALS",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.2")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Snipe For Animals",
    Creator = "Marde Studios",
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
local SnipeBox = UI:ControlBox(FarmTab, "Left", "Snipe", "zap")
ui.autoSnipeToggle = SnipeBox:AddToggle("AutoSnipe", {
    Text = "Auto Snipe",
    Default = S.autoSnipe,
    Callback = function(v) S.autoSnipe = v == true; RX.savePrefs() end,
})
ui.autoScopeToggle = SnipeBox:AddToggle("AutoScope", {
    Text = "Auto Scope",
    Default = S.autoScope,
    Callback = function(v) S.autoScope = v == true; RX.savePrefs() end,
})
ui.autoLeaveToggle = SnipeBox:AddToggle("AutoLeaveAfk", {
    Text = "Leave AFK",
    Default = S.autoLeaveAfk,
    Callback = function(v) S.autoLeaveAfk = v == true; RX.savePrefs() end,
})
ui.targetDropdown = SnipeBox:AddDropdown("TargetMode", {
    Text = "Target",
    Values = { "Rarity", "Near", "Far" },
    Default = S.targetMode,
    Multi = false,
    Callback = function(v) S.targetMode = tostring(v); RX.savePrefs() end,
})
ui.minTierDropdown = SnipeBox:AddDropdown("MinTier", {
    Text = "Min Tier",
    Values = { "Any", "Uncommon+", "Rare+", "Epic+", "Legendary+" },
    Default = S.minTier,
    Multi = false,
    Callback = function(v) S.minTier = tostring(v); RX.savePrefs() end,
})
ui.delaySlider = SnipeBox:AddSlider("ShotDelay", {
    Text = "Delay",
    Default = S.shotDelay,
    Min = 0.3,
    Max = 3,
    Rounding = 1,
    Suffix = "s",
    Callback = function(v) S.shotDelay = tonumber(v) or 0.42; RX.savePrefs() end,
})
UI.ButtonRow(SnipeBox, {
    { Text = "Snipe Now", Func = function() S.lastShot = 0; RX.notify("snipe") end },
    { Text = "Go to Line", Func = function() RX.goTo("line") end },
})
UI.ButtonRow(SnipeBox, {
    { Text = "Leave Training", Func = function() RX.fire("AfkLeave"); RX.notify("leave afk") end },
    { Text = "Scope", Func = function() RX.ensureLine(); RX.notify("scope") end },
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "cash", Label = "Cash", Value = "0" },
        { Key = "range", Label = "Range", Value = "0" },
        { Key = "pets", Label = "Pets", Value = "0" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "Phase", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.fTarget = UI.Row(FarmStatus, { Label = "Target", Value = "—" })
ui.fShots = UI.Row(FarmStatus, { Label = "Shots", Value = "0" })
ui.fKills = UI.Row(FarmStatus, { Label = "Kills", Value = "0" })
ui.fRefused = UI.Row(FarmStatus, { Label = "Refused", Value = "0" })
ui.fReach = UI.Row(FarmStatus, { Label = "Reach", Value = "—" })
ui.fGun = UI.Row(FarmStatus, { Label = "Gun", Value = "—" })
ui.fLastCatch = UI.Row(FarmStatus, { Label = "Last catch", Value = "—" })
ui.fIncome = UI.Row(FarmStatus, { Label = "Income", Value = "—" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== UPGRADES TAB =====================
local UpTab = Window:AddTab("Upgrades", "arrow-up-circle")
local UpBox = UI:ControlBox(UpTab, "Left", "Upgrades", "arrow-up-circle")
ui.autoGunToggle = UpBox:AddToggle("AutoGun", {
    Text = "Auto Gun",
    Default = S.autoGun,
    Callback = function(v) S.autoGun = v == true; RX.savePrefs() end,
})
ui.autoFarmToggle = UpBox:AddToggle("AutoFarm", {
    Text = "Auto Upgrade Farm",
    Default = S.autoFarm,
    Callback = function(v) S.autoFarm = v == true; RX.savePrefs() end,
})
ui.autoDummyToggle = UpBox:AddToggle("AutoDummy", {
    Text = "Auto Upgrade Dummy",
    Default = S.autoDummy,
    Callback = function(v) S.autoDummy = v == true; RX.savePrefs() end,
})
UI.ButtonRow(UpBox, {
    { Text = "Buy Gun", Func = function() S.lastGun = 0; RX.gunTick(); RX.notify("gun check") end },
    { Text = "Equip Best", Func = function()
        local M = RX.mod()
        if M.GunShop and M.GunShop.best then
            local ok, best = pcall(M.GunShop.best, P)
            if ok and best then RX.fire("GunShopEquip", tonumber(best.Id or best[1])); RX.notify("equip best gun") end
        end
    end },
})
UI.ButtonRow(UpBox, {
    { Text = "Upgrade Farm", Func = function() S.lastFarm = 0; RX.farmTick(true) end },
    { Text = "Upgrade Dummy", Func = function() S.lastDummy = 0; RX.dummyTick(true) end },
})

local UpStatus = UI:StatusBox(UpTab, "Right", "Status", "activity")
ui.upTiles = UI.Tiles(UpStatus, {
    Columns = 3,
    Items = {
        { Key = "bought", Label = "Bought", Value = "0" },
        { Key = "farm", Label = "Farm", Value = "1" },
        { Key = "dummy", Label = "Dummy", Value = "1" },
    },
})
ui.uGun = UI.Row(UpStatus, { Label = "Next Gun", Value = "—" })
ui.uFarm = UI.Row(UpStatus, { Label = "Farm Cost", Value = "—" })
ui.uDummy = UI.Row(UpStatus, { Label = "Dummy Cost", Value = "—" })
ui.uMessage = UI.Row(UpStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PETS TAB =====================
local PetsTab = Window:AddTab("Pets", "box")
local PetsBox = UI:ControlBox(PetsTab, "Left", "Pets", "box")
ui.autoEquipToggle = PetsBox:AddToggle("AutoEquipBest", {
    Text = "Auto Equip Best",
    Default = S.autoEquipBest,
    Callback = function(v) S.autoEquipBest = v == true; RX.savePrefs() end,
})
ui.autoSellToggle = PetsBox:AddToggle("AutoSell", {
    Text = "Auto Sell Extras",
    Default = S.autoSell,
    Callback = function(v) S.autoSell = v == true; RX.savePrefs() end,
})
UI.ButtonRow(PetsBox, {
    { Text = "Equip Best", Func = function() RX.send("EquipBest"); RX.notify("equip best") end },
    { Text = "Sell Extras", Func = function() S.lastSell = 0; RX.sellTick(true); RX.notify("sell extras") end },
})
UI.ButtonRow(PetsBox, {
    { Text = "Sell Unequipped", Func = function() RX.sellAllUnequipped() end },
    { Text = "Sell All", Func = function() RX.send("SellAll"); RX.notify("sell all") end },
})

local PetsStatus = UI:StatusBox(PetsTab, "Right", "Status", "activity")
ui.petTiles = UI.Tiles(PetsStatus, {
    Columns = 3,
    Items = {
        { Key = "pets", Label = "Pets", Value = "0" },
        { Key = "cap", Label = "Pen", Value = "0" },
        { Key = "sold", Label = "Sold", Value = "0" },
    },
})
ui.peEquipped = UI.Row(PetsStatus, { Label = "Equipped", Value = "—" })
ui.peEarning = UI.Row(PetsStatus, { Label = "Earning", Value = "—" })
ui.peMessage = UI.Row(PetsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== REWARDS TAB =====================
local RewardsTab = Window:AddTab("Rewards", "gift")
local ClaimBox = UI:ControlBox(RewardsTab, "Left", "Claims", "gift")
ui.autoTrailToggle = ClaimBox:AddToggle("AutoTrail", {
    Text = "Auto Trails",
    Default = S.autoTrail,
    Callback = function(v) S.autoTrail = v == true; RX.savePrefs() end,
})
ui.autoChestToggle = ClaimBox:AddToggle("AutoChest", {
    Text = "Auto Free Chest",
    Default = S.autoChest,
    Callback = function(v) S.autoChest = v == true; RX.savePrefs() end,
})
ui.autoOfflineToggle = ClaimBox:AddToggle("AutoOffline", {
    Text = "Auto Offline Claim",
    Default = S.autoOffline,
    Callback = function(v) S.autoOffline = v == true; RX.savePrefs() end,
})
UI.ButtonRow(ClaimBox, {
    { Text = "Free Chest", Func = function() RX.fire("FreeChestClaim"); RX.notify("free chest") end },
    { Text = "Offline Claim", Func = function() RX.fire("OfflineEarnings", "claim"); RX.notify("offline claim") end },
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
    { Text = "Claim Trails", Func = function() S.lastTrail = 0; RX.trailTick(); RX.notify("trails") end },
})

local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rTrail = UI.Row(RewardsStatus, { Label = "Trail", Right = "Badge", Value = "—", Tone = "Neutral" })
ui.rClaimable = UI.Row(RewardsStatus, { Label = "Trails Ready", Value = "0" })
ui.rChest = UI.Row(RewardsStatus, { Label = "Free Chest", Value = "—" })
ui.rMessage = UI.Row(RewardsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== EXPLOITS TAB =====================
local ExploitsTab = Window:AddTab("Exploits", "shield")
local ExBox = UI:ControlBox(ExploitsTab, "Left", "Exploits", "shield")
ui.useLuckyToggle = ExBox:AddToggle("UseLucky", {
    Text = "Lucky Snipe",
    Default = S.useLucky,
    Callback = function(v) S.useLucky = v == true; RX.savePrefs() end,
})
UI.ButtonRow(ExBox, {
    { Text = "Test Cadence", Func = function() RX.runTest("cadence") end },
    { Text = "Test Range", Func = function() RX.runTest("range") end },
})
UI.ButtonRow(ExBox, {
    { Text = "Test Lucky", Func = function() RX.runTest("lucky") end },
    { Text = "Test All", Func = function() RX.runTest("cadence") RX.runTest("range") RX.runTest("lucky") end },
})

local ExStatus = UI:StatusBox(ExploitsTab, "Right", "Status", "activity")
ui.exLucky = UI.Row(ExStatus, { Label = "Lucky Tickets", Value = "0" })
ui.exCadence = UI.Row(ExStatus, { Label = "Cadence <0.3s", Value = "—", Last = false })
ui.exRange = UI.Row(ExStatus, { Label = "Beyond Range", Value = "—", Last = false })
ui.exLuckyT = UI.Row(ExStatus, { Label = "Lucky forced", Value = "—", Last = false })
ui.exRefused = UI.Row(ExStatus, { Label = "Last Refusal", Value = "—", Last = false })
ui.exMessage = UI.Row(ExStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PLAYER TAB =====================
local PlayerTab = Window:AddTab("Player", "user")
local UtilBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
ui.antiAfkToggle = UtilBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v) S.antiAfk = v == true; RX.savePrefs() end,
})
ui.autoAfkToggle = UtilBox:AddToggle("AutoAfkTrain", {
    Text = "Auto AFK Train",
    Default = S.autoAfkTrain,
    Callback = function(v)
        S.autoAfkTrain = v == true
        if S.autoAfkTrain then RX.notify("afk train on") else RX.fire("AfkLeave"); RX.notify("afk train off") end
        RX.savePrefs()
    end,
})
ui.speedSlider = UtilBox:AddSlider("WalkSpeed", {
    Text = "Speed",
    Default = 16,
    Min = 12,
    Max = 100,
    Rounding = 0,
    Callback = function(v) S.walkSpeed = tonumber(v) or 16; RX.savePrefs() end,
})
ui.jumpSlider = UtilBox:AddSlider("JumpPower", {
    Text = "Jump",
    Default = 50,
    Min = 30,
    Max = 150,
    Rounding = 0,
    Callback = function(v) S.jumpPower = tonumber(v) or 50; RX.savePrefs() end,
})
UI.ButtonRow(UtilBox, {
    { Text = "Go to Line", Func = function() RX.goTo("line") end },
    { Text = "Go to Farm", Func = function() RX.goTo("farm") end },
})
UI.ButtonRow(UtilBox, {
    { Text = "Go to Station", Func = function() RX.goTo("station") end },
    { Text = "Leave AFK", Func = function() RX.fire("AfkLeave"); RX.notify("leave afk") end },
})

local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Status", "activity")
ui.plAfk = UI.Row(PlayerStatus, { Label = "AFK Training", Right = "Badge", Value = "no", Tone = "Neutral" })
ui.plOnLine = UI.Row(PlayerStatus, { Label = "On Line", Right = "Badge", Value = "no", Tone = "Neutral" })
ui.plScope = UI.Row(PlayerStatus, { Label = "Scope", Right = "Badge", Value = "no", Tone = "Neutral" })
ui.plGun = UI.Row(PlayerStatus, { Label = "Gun", Value = "—" })
ui.plMessage = UI.Row(PlayerStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== CONFIG TAB =====================
local ConfigTab = Window:AddTab("Config", "settings")
local ConfigBox = UI:ControlBox(ConfigTab, "Left", "Config", "settings")
UI.ButtonRow(ConfigBox, {
    { Text = "Save", Func = function() RX.savePrefs(); RX.notify("prefs saved") end },
    { Text = "Reload UI", Func = function()
        task.spawn(function()
            local src = nil
            local ok = pcall(function() src = readfile("FrutuosoHUB/games/snipe_for_animals.lua") end)
            if ok and type(src) == "string" and #src > 1000 then
                local fn = loadstring(src, "=FrutuosoSnipe")
                if fn then pcall(fn) end
            end
        end)
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Unload", Func = function()
        local st = P.PlayerGui:FindFirstChild("FrutuosoSnipeState")
        local c = st and st:FindFirstChild("FrutuosoSnipeControl")
        if c then pcall(function() c:Invoke("Unload") end) end
    end },
    { Text = "Copy Script URL", Func = function()
        if type(setclipboard) == "function" then pcall(setclipboard, SCRIPT_URL) end
        RX.notify("url copied")
    end },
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
RX.fmt = function(n)
    if type(n) ~= "number" then return tostring(n) end
    if UI.Fmt and UI.Fmt.Num then return UI.Fmt.Num(n) end
    return tostring(math.floor(n))
end

RX.refreshLabels = function()
    local M = RX.mod()
    local money = RX.money()
    local ls = P:FindFirstChild("leaderstats")
    local range = ls and ls:FindFirstChild("Range") and ls.Range.Value or 0
    local earning = ls and ls:FindFirstChild("Earning") and tostring(ls.Earning.Value) or "—"
    local pets = RX.pets()
    local cap = RX.petCap()

    if ui.farmTiles then
        pcall(function() ui.farmTiles:Set("cash", RX.fmt(money)) end)
        pcall(function() ui.farmTiles:Set("range", tostring(math.floor(tonumber(range) or 0))) end)
        pcall(function() ui.farmTiles:Set("pets", tostring(#pets)) end)
    end
    if ui.fPhase then
        local tone = "Neutral"
        if S.phase == "shot" then tone = "Success"
        elseif S.phase == "refused" or S.phase == "leaving afk" or S.phase == "kill lock" then tone = "Warning" end
        ui.fPhase:SetValue(tostring(S.phase), tone)
    end
    if ui.fTarget then ui.fTarget:SetValue(tostring(S.targetName or "—")) end
    if ui.fShots then ui.fShots:SetValue(tostring(S.shots)) end
    if ui.fKills then ui.fKills:SetValue(tostring(S.kills or 0)) end
    if ui.fRefused then ui.fRefused:SetValue(tostring(S.refusals)) end
    if ui.fReach then
        local edge = RX.edge()
        local zoom = tonumber(P:GetAttribute("ScopeZoom")) or 1
        ui.fReach:SetValue(edge and string.format("z %.0f · zoom %.2f", edge, zoom) or "—")
    end
    if ui.fGun then
        local GunShop = M.GunShop
        local gunId = tonumber(P:GetAttribute("GunId")) or 0
        local g = GunShop and GunShop.ById and GunShop.ById[gunId]
        ui.fGun:SetValue(g and tostring(g.Name) or ("#" .. tostring(gunId)))
    end
    if ui.fLastCatch then ui.fLastCatch:SetValue(S.lastCatch or "—") end
    if ui.fIncome then ui.fIncome:SetValue(earning) end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.upTiles then
        local _, lvl = RX.farmInfo()
        local dLvl = RX.dummyInfo()
        pcall(function() ui.upTiles:Set("bought", tostring(S.upgrades)) end)
        pcall(function() ui.upTiles:Set("farm", tostring(lvl or 1)) end)
        pcall(function() ui.upTiles:Set("dummy", tostring(dLvl or 1)) end)
    end
    if ui.uGun then
        local g = RX.nextGun()
        ui.uGun:SetValue(g and (tostring(g.Name) .. " · " .. RX.fmt(g.Price)) or "—")
    end
    if ui.uFarm then
        local _, lvl, maxLvl, price = RX.farmInfo()
        if lvl and lvl >= (maxLvl or 6) then ui.uFarm:SetValue("max")
        else ui.uFarm:SetValue(price and ("Lv " .. tostring(lvl + 1) .. " · " .. RX.fmt(price)) or "—") end
    end
    if ui.uDummy then
        local lvl, nextLvl, price, name = RX.dummyInfo()
        ui.uDummy:SetValue(nextLvl and ((tostring(name or ("Lv " .. nextLvl))) .. " · " .. RX.fmt(price or 0)) or "max")
    end
    if ui.uMessage then ui.uMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.petTiles then
        pcall(function() ui.petTiles:Set("pets", tostring(#pets)) end)
        pcall(function() ui.petTiles:Set("cap", tostring(cap)) end)
        pcall(function() ui.petTiles:Set("sold", tostring(S.sold)) end)
    end
    if ui.peEquipped then
        local _, eq = RX.pets()
        ui.peEquipped:SetValue(tostring(#eq) .. " / " .. tostring(cap))
    end
    if ui.peEarning then ui.peEarning:SetValue(earning) end
    if ui.peMessage then ui.peMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.rTrail and M.AnimalIndex then
        local okt, worn = pcall(M.AnimalIndex.trail, P)
        if okt and not worn then worn = nil end
        ui.rTrail:SetValue(tostring(worn or "none"), worn and "Success" or "Neutral")
        local ready = 0
        if M.AnimalIndex.claimable then
            local okc, claimable = pcall(M.AnimalIndex.claimable, P)
            if okc and type(claimable) == "table" then
                for _, can in pairs(claimable) do if can == true then ready = ready + 1 end end
            end
        end
        ui.rClaimable:SetValue(tostring(ready))
        if ui.rChest then
            local ago = math.floor((os.clock() - (S.lastChest or 0)))
            ui.rChest:SetValue(tostring(math.clamp(60 - ago, 0, 60)) .. "s")
        end
        if ui.rMessage then ui.rMessage:SetValue(S.message ~= "" and S.message or "—") end
    end

    if ui.exLucky then
        ui.exLucky:SetValue(tostring(tonumber(P:GetAttribute("LuckySnipes")) or 0))
        ui.exCadence:SetValue(tostring(S.testCadence))
        ui.exRange:SetValue(tostring(S.testRange))
        ui.exLuckyT:SetValue(tostring(S.testLucky))
        local last = S.lastRefused ~= "" and (tostring(S.lastRefused) .. " (" .. tostring(S.refusals) .. ")") or "—"
        ui.exRefused:SetValue(last)
        ui.exMessage:SetValue(S.message ~= "" and S.message or "—")
    end

    if ui.plAfk then
        local afk = P:GetAttribute("AfkTraining") == true
        ui.plAfk:SetValue(afk and "yes" or "no", afk and "Success" or "Neutral")
        local onLine = P:GetAttribute("OnScopeLine") == true
        ui.plOnLine:SetValue(onLine and "yes" or "no", onLine and "Success" or "Neutral")
        local sc = M.Scope and M.Scope.isActive and M.Scope.isActive() or false
        ui.plScope:SetValue(sc and "yes" or "no", sc and "Success" or "Neutral")
        local owned = P:GetAttribute("OwnedGuns")
        ui.plGun:SetValue("#" .. tostring(P:GetAttribute("GunId") or "?") .. " (" .. tostring(owned or "") .. ")")
        ui.plMessage:SetValue(S.message ~= "" and S.message or "—")
    end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoSnipeState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoSnipeControl"
control.Parent = stateGui
getgenv().__FrutuosoSnipeControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    S.autoSnipe = false
    S.autoGun = false
    S.autoFarm = false
    S.autoDummy = false
    S.autoTrail = false
    S.autoChest = false
    S.autoAfkTrain = false
    S.autoSell = false
    pcall(function() RX.fire("AfkLeave") end)
    local M = RX.mod()
    if M.Scope and M.Scope.isActive and M.Scope.isActive() then pcall(function() M.Scope.exit() end) end
    pcall(function() if S.refusedConn then S.refusedConn:Disconnect() end end)
    pcall(function() UI:Destroy() end)
    if rawget(getgenv(), "__FrutuosoSnipeControl") == control then getgenv().__FrutuosoSnipeControl = nil end
    if rawget(getgenv(), "__frutuosoSnipeDebug") then getgenv().__frutuosoSnipeDebug = nil end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local M = RX.mod()
    local farm, lvl, maxLvl, price = RX.farmInfo()
    local dLvl, dNext, dPrice = RX.dummyInfo()
    local pets = RX.pets()
    local g = RX.nextGun()
    local ls = P:FindFirstChild("leaderstats")
    return {
        ok = true,
        alive = S.alive,
        autoSnipe = S.autoSnipe,
        autoScope = S.autoScope,
        autoLeaveAfk = S.autoLeaveAfk,
        useLucky = S.useLucky,
        targetMode = S.targetMode,
        minTier = S.minTier,
        shotDelay = S.shotDelay,
        autoGun = S.autoGun,
        autoFarm = S.autoFarm,
        autoDummy = S.autoDummy,
        autoEquipBest = S.autoEquipBest,
        autoSell = S.autoSell,
        autoTrail = S.autoTrail,
        autoChest = S.autoChest,
        autoOffline = S.autoOffline,
        autoAfkTrain = S.autoAfkTrain,
        antiAfk = S.antiAfk,
        phase = S.phase,
        message = S.message,
        shots = S.shots,
        kills = S.kills or 0,
        refusals = S.refusals,
        lastRefused = S.lastRefused,
        upgrades = S.upgrades,
        sold = S.sold,
        testCadence = S.testCadence,
        testRange = S.testRange,
        testLucky = S.testLucky,
        money = RX.money(),
        range = ls and ls.Range.Value or 0,
        earning = ls and tostring(ls.Earning.Value) or "",
        pets = #pets,
        cap = RX.petCap(),
        farmLevel = lvl,
        farmPrice = price,
        dummyLevel = dLvl,
        dummyNext = dNext,
        dummyPrice = dPrice,
        nextGun = g and (tostring(g.Name) .. ":" .. tostring(g.Price)) or nil,
        onLine = P:GetAttribute("OnScopeLine") == true,
        scopeActive = M.Scope and M.Scope.isActive and M.Scope.isActive() or false,
        afkTraining = P:GetAttribute("AfkTraining") == true,
        gunId = P:GetAttribute("GunId"),
        ownedGuns = P:GetAttribute("OwnedGuns"),
        luckyTickets = tonumber(P:GetAttribute("LuckySnipes")) or 0,
        hasScope = M.Scope ~= nil,
        hasInventory = M.Inventory ~= nil,
        hasGunShop = M.GunShop ~= nil,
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
            setToggle("autoSnipe", "autoSnipeToggle", true)
            setToggle("autoGun", "autoGunToggle", true)
            S.lastShot = 0
            return { ok = true }
        elseif cmd == "Stop" then
            setToggle("autoSnipe", "autoSnipeToggle", false)
            setToggle("autoAfkTrain", "autoAfkToggle", false)
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoSnipe" then setToggle("autoSnipe", "autoSnipeToggle", v)
                    elseif k == "autoScope" then setToggle("autoScope", "autoScopeToggle", v)
                    elseif k == "autoLeaveAfk" then setToggle("autoLeaveAfk", "autoLeaveToggle", v)
                    elseif k == "useLucky" then setToggle("useLucky", "useLuckyToggle", v)
                    elseif k == "autoGun" then setToggle("autoGun", "autoGunToggle", v)
                    elseif k == "autoFarm" then setToggle("autoFarm", "autoFarmToggle", v)
                    elseif k == "autoDummy" then setToggle("autoDummy", "autoDummyToggle", v)
                    elseif k == "autoEquipBest" then setToggle("autoEquipBest", "autoEquipToggle", v)
                    elseif k == "autoSell" then setToggle("autoSell", "autoSellToggle", v)
                    elseif k == "autoTrail" then setToggle("autoTrail", "autoTrailToggle", v)
                    elseif k == "autoChest" then setToggle("autoChest", "autoChestToggle", v)
                    elseif k == "autoOffline" then setToggle("autoOffline", "autoOfflineToggle", v)
                    elseif k == "autoAfkTrain" then setToggle("autoAfkTrain", "autoAfkToggle", v)
                    elseif k == "antiAfk" then setToggle("antiAfk", "antiAfkToggle", v)
                    elseif k == "shotDelay" then S.shotDelay = math.clamp(tonumber(v) or 0.45, 0.3, 3)
                    elseif k == "targetMode" then
                        local m = tostring(v)
                        if m ~= "Rarity" and m ~= "Far" then m = "Near" end
                        S.targetMode = m
                    elseif k == "minTier" then S.minTier = tostring(v)
                    elseif k == "walkSpeed" then S.walkSpeed = tonumber(v) or 16
                    elseif k == "jumpPower" then S.jumpPower = tonumber(v) or 50
                    end
                end
            end
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "snipe" then S.lastShot = 0; return { ok = true } end
            if action == "goline" then RX.goTo("line"); return { ok = true } end
            if action == "gofarm" then RX.goTo("farm"); return { ok = true } end
            if action == "gostation" then RX.goTo("station"); return { ok = true } end
            if action == "afkleave" then RX.fire("AfkLeave"); return { ok = true } end
            if action == "scope" then RX.ensureLine(); return { ok = true } end
            if action == "gun" then S.lastGun = 0; RX.gunTick(); return { ok = true } end
            if action == "equipgun" then
                local M = RX.mod()
                if M.GunShop and M.GunShop.best then
                    local okb, best = pcall(M.GunShop.best, P)
                    if okb and best then RX.fire("GunShopEquip", tonumber(best.Id or best[1])) end
                end
                return { ok = true }
            end
            if action == "farm" then S.lastFarm = 0; RX.farmTick(true); return { ok = true } end
            if action == "dummy" then S.lastDummy = 0; RX.dummyTick(true); return { ok = true } end
            if action == "equipbest" then RX.send("EquipBest"); return { ok = true } end
            if action == "sellextras" then S.lastSell = 0; RX.sellTick(true); return { ok = true } end
            if action == "sellunequipped" then RX.sellAllUnequipped(); return { ok = true } end
            if action == "sellall" then RX.send("SellAll"); return { ok = true } end
            if action == "chest" then RX.fire("FreeChestClaim"); return { ok = true } end
            if action == "offline" then RX.fire("OfflineEarnings", "claim"); return { ok = true } end
            if action == "trails" then S.lastTrail = 0; RX.trailTick(); return { ok = true } end
            if action == "testcadence" then RX.runTest("cadence"); return { ok = true } end
            if action == "testrange" then RX.runTest("range"); return { ok = true } end
            if action == "testlucky" then RX.runTest("lucky"); return { ok = true } end
            if action == "testall" then RX.runTest("cadence") RX.runTest("range") RX.runTest("lucky") return { ok = true } end
            if action:sub(1, 4) == "code" then RX.redeemCode(action:sub(5)); return { ok = true } end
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
RX.hookRefused()
setToggle("autoSnipe", "autoSnipeToggle", S.autoSnipe)
setToggle("autoScope", "autoScopeToggle", S.autoScope)
setToggle("autoLeaveAfk", "autoLeaveToggle", S.autoLeaveAfk)
setToggle("useLucky", "useLuckyToggle", S.useLucky)
setToggle("autoGun", "autoGunToggle", S.autoGun)
setToggle("autoFarm", "autoFarmToggle", S.autoFarm)
setToggle("autoDummy", "autoDummyToggle", S.autoDummy)
setToggle("autoEquipBest", "autoEquipToggle", S.autoEquipBest)
setToggle("autoSell", "autoSellToggle", S.autoSell)
setToggle("autoTrail", "autoTrailToggle", S.autoTrail)
setToggle("autoChest", "autoChestToggle", S.autoChest)
setToggle("autoOffline", "autoOfflineToggle", S.autoOffline)
setToggle("autoAfkTrain", "autoAfkToggle", S.autoAfkTrain)
setToggle("antiAfk", "antiAfkToggle", S.antiAfk)
pcall(function()
    if ui.targetDropdown then ui.targetDropdown:SetValue(S.targetMode) end
    if ui.minTierDropdown then ui.minTierDropdown:SetValue(S.minTier) end
    if ui.delaySlider then ui.delaySlider:SetValue(S.shotDelay) end
    if ui.speedSlider then ui.speedSlider:SetValue(S.walkSpeed) end
    if ui.jumpSlider then ui.jumpSlider:SetValue(S.jumpPower) end
end)

getgenv().__frutuosoSnipeDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

S.booted = true
RX.savePrefs()
pcall(RX.refreshLabels)

--// ===================== LOOPS =====================
-- Loop principal do snipe (rapido)
task.spawn(function()
    while S.alive do
        local okA, errA = pcall(RX.afkTick)
        if not okA then S.loopErr = "afk: " .. tostring(errA) end
        local okS, errS = pcall(RX.snipeStep)
        if not okS then S.loopErr = "snipe: " .. tostring(errS) end
        task.wait(0.06)
    end
end)

-- Loop de economia / compras / claims
task.spawn(function()
    while S.alive do
        pcall(RX.offlineCheck)
        pcall(RX.countTick)
        pcall(RX.gunTick)
        pcall(RX.farmTick)
        pcall(RX.dummyTick)
        pcall(RX.equipTick)
        pcall(RX.sellTick)
        pcall(RX.trailTick)
        pcall(RX.chestTick)
        task.wait(0.2)
    end
end)

-- Loop de personagem / anti afk
task.spawn(function()
    while S.alive do
        pcall(RX.playerTick)
        task.wait(0.35)
    end
end)

-- Loop de UI
task.spawn(function()
    while S.alive do
        pcall(RX.refreshLabels)
        task.wait(0.3)
    end
end)

print("[Frutuoso HUB] Snipe For Animals loaded (" .. tostring(game.PlaceId) .. ")")
