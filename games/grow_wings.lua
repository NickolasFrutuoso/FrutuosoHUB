-- [[ Frutuoso HUB - Grow Wings! ]]
-- Script oficial do Grow Wings! (place 135213262003668) para o Frutuoso HUB.
-- Carregado pelo Dispatcher depois da key. Usa a Library do Frutuoso HUB.
-- Abas: Farm (auto catch) - Upgrades (arvore) - Pets - Rewards (gift/index) - Player - Config
-- Controle headless: ScreenGui FrutuosoGrowWingsState > BindableFunction FrutuosoGrowWingsControl
--   Status - Configure - Start - Stop - Fire - Unload
--
-- Mecanica confirmada ao vivo (v2708):
--   * Remotes em ReplicatedStorage.GrowWings.Remotes (E = RemoteEvent, F = RemoteFunction).
--   * Bichos selvagens sao modelos em workspace.GWClientPets com nome "w<numero>" (o nome E o Id)
--     e atributos Species / Size / Mutation. Bichos capturados ficam com Id "p<numero>".
--   * Captura: o CLIENTE (Client.PetRender) dispara Catch:FireServer(PetId) sozinho ao encostar
--     no bicho (CatchRadiusFor + Ability.ReachBonus). Disparar Catch na mao pelo executor leva
--     recusa do CatchGuard; por isso o script usa o modo "ima": teleporta em cima do bicho e fica
--     colado nele (re-pivot a cada ~0.18s) ate o cliente capturar. Bichos baixos (Y <= Max Height,
--     padrao 120) funcionam; os do ceu (Y 400+) sao rapidos demais e escapam.
--   * CatchGuard: MinRarity = Cosmic (Order 7). Teleportar para bicho Cosmic+ = strike
--     ("You were removed for teleporting to rare pets", 3 strikes em 30s). Ate Mythic (6) e seguro.
--   * Entregar: basta chegar no ninho (Feathers.NestPosition) com o bicho na mao -> recolhe sozinho.
--   * Molt:FireServer() cresce as asas (Stage) quando Feathers >= Config.Stages[Stage+1].Cost
--     e nao esta carregando bicho.
--   * Upgrade:InvokeServer(kind) com kind = "Training" | "Pens" | "Trampoline";
--     custo em Util.UpgradeCost(kind, nivel); atributos TrainingLevel / PenLevel / TrampolineLevel.
--   * PetAction:InvokeServer(verbo, id[, slot]) com verbo "Pen" | "Store" | "Sell"
--     (so com FlightState == "Grounded"). "Pen"(id, slot) troca o bicho do slot.
--   * Claims: ClaimDaily, EventPrompt("Claim"), FreePet("Check"/"Claim"), RedeemCode(code);
--     Gift: ClaimGift(i) com i = indice em Config.PlaytimeGifts (Minutos*60 <= GiftPlaytime);
--     Index: IndexClaim("All") resgata especies + zonas pendentes (devolve {Species, Zones, ...});
--     Arvore: SkyTree("Buy", nodeId) ou Upgrade(node.Upgrade) para Kind == "Spine"
--     (Config.SkyTree.List, Owns/CanReach/Price/CreepFor, attr TreeOwned).
--   * Bichos PARADOS em GWClientPets sao fantasmas (pasta orfa de PetRender.Start() antigo);
--     so os que se mexem podem ser capturados -> RX.activeBox escolhe a pasta que mexe e
--     pickWild exige movimento > 0.3 studs em 0.35 s.
--
-- CatchGuard (anti-cheat do servidor, lido em Shared.Config.CatchGuard):
--   * MinRarity = "Cosmic" (Order 7): teleportar para Cosmic+ = strike e kick
--     ("You were removed for teleporting to rare pets", 3 strikes em 30s). Ate Mythic (6) e liberado.
--   * Recusa: "It slipped out of your grip! Try again in a minute." -> depois de qualquer recusa
--     o servidor segura as capturas (~1 min). O script espera esse cooldown (slider Cooldown) em vez
--     de insistir. Medido ao vivo: ~0.6 captura/s com Max Height 120 e alvo por Rarity.
--   * Exhausted (stamina <= 0): nao captura; subir acima do teto gratis das asas
--     (Config.FreeClimbCap) gasta ClimbCostPerStud e pode deixar a stamina NEGATIVA na hora.
--     O script so mira bichos dentro do alcance (reachCap) e, quando a stamina fica baixa,
--     pousa numa ilha do ceu (workspace.GrowWingsWorld.Islands com SurfaceType=Rest) para
--     recuperar (Stamina.FullRecoverySeconds = 3) em vez de voltar pro ninho.
--   * PetRender (cliente) cria workspace.GWClientPets; se o cliente perder o render
--     (pasta some), o script chama Client.PetRender.Start() para restaurar (Auto Fix Render).

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local P = Players.LocalPlayer

local PLACE_ID = 135213262003668
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/grow_wings.lua"

--// ===================== CLEANUP DA INSTANCIA ANTERIOR =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoGrowWingsState")
        if state then
            local c = state:FindFirstChild("FrutuosoGrowWingsControl")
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

--// ===================== CARREGA A LIBRARY DO FRUTUOSO HUB =====================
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

--// ===================== ESTADO =====================
local S = {
    alive = true,
    booted = false,
    placeId = game.PlaceId,
    autoCatch = true,
    autoDeposit = true,
    teleport = true,
    autoMolt = true,
    autoTraining = false,
    autoPens = false,
    autoTramp = false,
    autoPen = true,
    autoSell = true,
    autoTree = true,
    autoGift = true,
    autoIndex = true,
    autoClaim = true,
    antiAfk = true,
    rarities = { Any = true },
    autoFeather = true,
    featherMode = "Walk",
    allowRare = false,
    allowHighClimb = true,
    rareUntil = 0,
    delay = 0.35,
    maxAlt = 3600,
    cooldown = 30,
    autoFixRender = true,
    autoClimb = true,
    sellBelow = 50,
    sellMax = "Common",
    sellKeep = 8,
    phase = "idle",
    message = "",
    target = "—",
    shots = 0,
    caught = 0,
    misses = 0,
    deposits = 0,
    upgrades = 0,
    sold = 0,
    penActions = 0,
    molts = 0,
    claims = 0,
    moltNeed = nil,
    moltHave = 0,
    resting = false,
    staminaRatio = 1,
    lastRestTp = 0,
    noRenderSince = 0,
    coolUntil = 0,
    renders = 0,
    planUntil = 0,
    aimTries = 0,
    restPlace = "—",
    restTarget = nil,
    anchorY = 0,
    movePos = {},
    moveAt = {},
    treeBought = 0,
    treeNext = nil,
    treeOwned = 0,
    gifts = 0,
    indexClaims = 0,
    giftReady = 0,
    indexReady = 0,
    indexDisc = 0,
    feathersGot = 0,
    featherN = 0,
    wantAbove = false,
    wantCount = 0,
    sky = nil,
    radar = nil,
    radarWanted = 0,
    radarTgt = nil,
    skyCycle = nil,
    freshUntil = 0,
    _lastFeathers = nil,
    islandCache = {},
    codeText = "",
    missUntil = {},
    busyUntil = 0,
    moltBusy = 0,
    upgBusy = 0,
    penBusy = 0,
    claimBusy = 0,
    prefsFile = "FrutuosoGrowWings/prefs.json",
    M = {},
}

local PREF_KEYS = {
    "autoCatch", "autoDeposit", "teleport", "autoMolt", "autoTraining", "autoPens",
    "autoTramp", "autoPen", "autoSell", "autoTree", "autoGift", "autoIndex", "autoClaim", "antiAfk",
    "rarities", "autoFeather", "featherMode", "allowRare", "allowHighClimb", "delay", "maxAlt", "cooldown", "autoFixRender", "autoClimb", "sellBelow",
    "sellMax", "sellKeep",
}

local RX = {}
local ui = {}

--// ===================== PREFS =====================
RX.savePrefs = function()
    if not S.booted or not S.alive then return end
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

--// ===================== REMOTE / MODULO =====================
RX.notify = function(text)
    S.message = tostring(text)
end

RX.gw = function()
    return RS:FindFirstChild("GrowWings")
end

-- Recria a pasta de bichos chamando Client.PetRender.Start(): a pasta ANTIGA vira fantasma (bichos
-- parados), por isso RX.wilds so aceita bicho que se mexe. NUNCA destruir as pastas: os PetTag do
-- PetRender ficam com Parent travado (NULL) e o update() passa a dar erro todo frame -> render morto.
RX.healRender = function()
    local M = RX.mod()
    local pr = M.PetRender
    if pr == nil then
        local cl = RX.gw() and RX.gw():FindFirstChild("Client")
        local m = cl and cl:FindFirstChild("PetRender")
        if m then local ok, res = pcall(require, m) if ok then M.PetRender = res pr = res end end
    end
    if not (pr and pr.Start) then return false end
    S._active = nil
    S._activeAt = 0
    S.movePos = {}
    S.moveAt = {}
    local ok = pcall(pr.Start)
    if ok then
        S.renders = (S.renders or 0) + 1
        S.lastMoveAt = os.clock()
    end
    return ok
end

RX.remote = function(name)
    local gw = RX.gw()
    local rem = gw and gw:FindFirstChild("Remotes")
    return rem and rem:FindFirstChild(name) or nil
end

RX.fire = function(name, ...)
    local r = RX.remote(name)
    if not r then return false end
    local args = { ... }
    return select(1, pcall(function() r:FireServer(table.unpack(args)) end))
end

RX.invoke = function(name, ...)
    local r = RX.remote(name)
    if not r then return false, "no remote" end
    local args = { ... }
    local packed = { pcall(function() return r:InvokeServer(table.unpack(args)) end) }
    if not packed[1] then return false, tostring(packed[2]) end
    return true, packed[2], packed[3], packed[4]
end

RX.mod = function()
    local M = S.M
    local gw = RX.gw()
    if not gw then return M end
    local function get(key, parent, name)
        if M[key] ~= nil then return M[key] end
        local box = parent and gw:FindFirstChild(parent)
        local m = box and box:FindFirstChild(name)
        if not m then return nil end
        local ok, res = pcall(require, m)
        if ok then M[key] = res end
        return M[key]
    end
    get("Config", "Shared", "Config")
    get("Util", "Shared", "Util")
    get("Store", "Client", "Store")
    get("Feathers", "Client", "Feathers")
    return M
end

--// ===================== PERSONAGEM / UTIL =====================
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

RX.nestPos = function()
    local M = RX.mod()
    if M.Feathers and M.Feathers.NestPosition then
        local ok, pos = pcall(M.Feathers.NestPosition)
        if ok and typeof(pos) == "Vector3" then return pos end
    end
    return nil
end

RX.money = function()
    return tonumber(P:GetAttribute("Money")) or 0
end

RX.attr = function(name, default)
    local v = P:GetAttribute(name)
    if v == nil then return default end
    return v
end

RX.snapshot = function()
    local M = RX.mod()
    return M.Store and M.Store.Snapshot or nil
end

RX.rarityOrder = function(name)
    local M = RX.mod()
    local cfg = M.Config
    local r = cfg and cfg.Rarities and cfg.Rarities[tostring(name or "")]
    return r and tonumber(r.Order) or nil
end

RX.rarityOf = function(species)
    local M = RX.mod()
    local cfg = M.Config
    local info = cfg and cfg.Species and cfg.Species[species]
    local rar = info and info.Rarity or "Common"
    return RX.rarityOrder(rar) or 1, rar
end

RX.incomeOf = function(pet)
    local M = RX.mod()
    local cfg = M.Config
    if not (cfg and cfg.PetIncome and pet) then return 0 end
    local ok, inc = pcall(cfg.PetIncome, pet.S, pet.Z, pet.M)
    if ok and type(inc) == "number" then return inc end
    return 0
end

--// ===================== BICHOS SELVAGENS =====================
-- Modelos "w<id>" em workspace.GWClientPets; o nome do modelo E o Id usado em Catch:FireServer(Id).
RX.petFolders = function()
    local t = {}
    for _, c in ipairs(workspace:GetChildren()) do
        if c.Name == "GWClientPets" then t[#t + 1] = c end
    end
    return t
end

-- Pode existir mais de uma pasta GWClientPets (quando PetRender.Start() e chamado de novo e a
-- pasta antiga fica orfa com os bichos PARADOS = "bichos bugados"). A ativa e a que se mexe.
RX.activeBox = function()
    local folders = RX.petFolders()
    if #folders == 0 then return nil end
    if #folders == 1 then return folders[1] end
    for _, f in ipairs(folders) do
        if f:GetAttribute("ProbeAllMs") ~= nil then return f end
    end
    local now = os.clock()
    if S._active and S._active.Parent == workspace and now < (S._activeAt or 0) then return S._active end
    local snaps = {}
    for _, f in ipairs(folders) do
        local t = {}
        for _, m in ipairs(f:GetChildren()) do
            if m.Name:sub(1, 1) == "w" then t[m] = m:GetPivot().Position end
        end
        snaps[f] = t
    end
    task.wait(0.15)
    local best, bestMoved = folders[1], -1
    for _, f in ipairs(folders) do
        local moved = 0
        for m, p in pairs(snaps[f]) do
            if m.Parent == f then
                local ok, q = pcall(function() return m:GetPivot().Position end)
                if ok and (q - p).Magnitude > 0.25 then moved = moved + 1 end
            end
        end
        if moved > bestMoved then best, bestMoved = f, moved end
    end
    S._active = best
    S._activeAt = now + 0.8
    return best
end

RX.wilds = function()
    local out, seen = {}, {}
    local box = RX.activeBox()
    if not box then S.wildCount = 0 S.wildMoving = 0 return out end
    local now = os.clock()
    S.movePos = S.movePos or {}
    S.moveAt = S.moveAt or {}
    for _, m in ipairs(box:GetChildren()) do
        if m.Name:sub(1, 1) == "w" and not seen[m.Name] then
            local sp = m:GetAttribute("Species")
            if sp then
                local order, rar = RX.rarityOf(sp)
                local okp, pos = pcall(function() return m:GetPivot().Position end)
                if okp and typeof(pos) == "Vector3" then
                    seen[m.Name] = true
                    -- so bichos que se mexem podem ser capturados (os parados sao "fantasmas")
                    local rec = S.movePos[m.Name]
                    if not rec then
                        S.movePos[m.Name] = { p = pos, t = now }
                    elseif now - rec.t >= 0.35 then
                        if (pos - rec.p).Magnitude > 0.3 then
                            S.moveAt[m.Name] = now
                            S.lastMoveAt = now
                        end
                        rec.p = pos
                        rec.t = now
                    end
                    local moving = S.moveAt[m.Name] ~= nil and (now - S.moveAt[m.Name]) <= 2.5
                    out[#out + 1] = { id = m.Name, sp = sp, r = rar, order = order, pos = pos, model = m, moving = moving }
                end
            end
        end
    end
    local mv = 0
    for i = 1, #out do if out[i].moving then mv = mv + 1 end end
    S.wildCount = #out
    S.wildMoving = mv
    return out
end

RX.findPet = function(id)
    local box = RX.activeBox()
    return box and box:FindFirstChild(id) or nil
end

-- Limite seguro: CatchGuard.MinRarity (Cosmic = 7) da kick com strike; abaixo disso e livre.
RX.safeOrder = function()
    local M = RX.mod()
    local cfg = M.Config
    local guard = cfg and cfg.CatchGuard and cfg.CatchGuard.MinRarity or "Cosmic"
    return (RX.rarityOrder(guard) or 7) - 1
end

-- Altura maxima segura para teleportar: o jogo so deixa subir "de graca" ate FreeClimbCap(Y);
-- acima disso cada stud custa stamina (e um pulo grande deixa a stamina negativa na hora).
-- Usa a altura ANCORADA (ultimo ponto no chao / ilha) e nao a posicao atual: senao cada captura
-- em altura aumenta o alcance e o script escala para o ceu (bichos rapidos) ate esgotar a stamina.
RX.freeCap = function(y)
    local M = RX.mod()
    local cfg = M.Config
    y = tonumber(y) or tonumber(S.anchorY) or 0
    if cfg and cfg.FreeClimbCap then
        local ok, v = pcall(cfg.FreeClimbCap, y)
        if ok and type(v) == "number" and v > 0 and v < 1e8 then return v end
    end
    return y + 100
end

RX.reachCap = function(extra)
    local M = RX.mod()
    local cfg = M.Config
    local y = tonumber(S.anchorY) or 0
    local margin = tonumber(extra) or 55
    local cap = y + 100
    if cfg and cfg.FreeClimbCap then
        local ok, v = pcall(cfg.FreeClimbCap, y)
        if ok and type(v) == "number" and v > 0 and v < 1e8 then cap = v + margin end
    end
    return math.min(cap, tonumber(S.maxAlt) or 3000), y
end

-- Proxima ilha (Rest) acima da ancora: primeiro tenta um pulo de graca (dentro de
-- FreeClimbCap(ancora)+200); se nao houver, um pulo "pago" (passa do cap e gasta stamina) vai para o
-- TIER MAIS BAIXO acima do cap, so com stamina >= 92% e S.allowHighClimb.
RX.hopToward = function(goalY)
    local anchor = tonumber(S.anchorY) or 0
    local cap = RX.freeCap(anchor)
    local ratio = tonumber(S.staminaRatio) or 1
    local maxY = RX.CLIMB_MAX_Y or 3100
    local ch, root = RX.character()
    local pp = root and root.Position or Vector3.zero
    local function hdist(e)
        local dx, dz = e.spot.X - pp.X, e.spot.Z - pp.Z
        return math.sqrt(dx * dx + dz * dz)
    end
    -- (1) pulo de graca: dentro de cap+200; prefere ilha JA carregada e mais perto na horizontal
    --     (ilha longe demais ainda nao carregou por streaming -> o personagem cai antes de pousar)
    local best, bestSc
    for _, e in ipairs(RX.islandSpots()) do
        if e.name ~= "TheRoost" and e.name ~= "ChristmasIsland" then
            local y = e.spot.Y
            if y > anchor + 25 and y <= maxY and y <= cap + 200 and (not goalY or y <= goalY + 60) then
                local sc = (e.synthetic and 100000 or 0) + hdist(e)
                if not bestSc or sc < bestSc then best, bestSc = e, sc end
            end
        end
    end
    if best then return best, false end
    -- (2) pulo pago: tier mais baixo acima do cap (menor gasto); empatou no tier -> mais perto
    if S.allowHighClimb and ratio >= 0.92 then
        local cands = {}
        for _, e in ipairs(RX.islandSpots()) do
            if e.name ~= "TheRoost" and e.name ~= "ChristmasIsland" then
                local y = e.spot.Y
                if y > anchor + 25 and y <= maxY and y > cap + 200 and y <= cap + 650 and (not goalY or y <= goalY + 60) then
                    cands[#cands + 1] = e
                end
            end
        end
        if #cands > 0 then
            table.sort(cands, function(x, z)
                if math.abs(x.spot.Y - z.spot.Y) > 15 then return x.spot.Y < z.spot.Y end
                return ((x.synthetic and 100000 or 0) + hdist(x)) < ((z.synthetic and 100000 or 0) + hdist(z))
            end)
            return cands[1], true
        end
    end
    return nil
end

RX.nextHop = function()
    return RX.hopToward(nil)
end

-- Teto de altura alcancavel de graca: FreeClimbCap(topo da ilha mais alta) + 55. As ilhas Rest vao
-- ate o Tier 5 (~912 de Y) -> teto ~1200. Serve para (a) nao perseguir bicho alto demais (ex.: band
-- 7+ / Cosmic em Y 6000) e (b) limitar o slider Max Height.
RX.CLIMB_MAX_Y = 3100     -- acima disso o ThinAir (custo de stamina) explode: T9 = 80000x

-- Corrente de pulos: chao -> T1 -> T2 ... usando FreeClimbCap(ancora)+650, parando em CLIMB_MAX_Y.
-- Devolve (ancora mais alta alcancavel, reach = FreeClimbCap(ancora)+55).
RX.chainTop = function()
    if S._chain and os.clock() < (S._chainAt or 0) then return S._chainAnchor, S._chain end
    local spots = RX.islandSpots()
    local anchor = 4
    for _ = 1, 25 do
        local cap = RX.freeCap(anchor)
        local nxt
        for _, e in ipairs(spots) do
            if e.name ~= "TheRoost" and e.name ~= "ChristmasIsland" then
                local y = e.spot.Y
                if y > anchor + 25 and y <= math.min(cap + 650, RX.CLIMB_MAX_Y) then
                    if not nxt or y < nxt then nxt = y end
                end
            end
        end
        if not nxt then break end
        anchor = nxt
    end
    S._chainAnchor = anchor
    S._chain = RX.freeCap(anchor) + 55
    S._chainAt = os.clock() + 20
    return anchor, S._chain
end

RX.topIslandY = function()
    local a = RX.chainTop()
    return a
end

RX.maxTargetY = function()
    if S._maxTargetY and os.clock() < (S._maxTargetAt or 0) then return S._maxTargetY end
    local _, reach = RX.chainTop()
    local cap = math.min(reach, RX.CLIMB_MAX_Y + 900)
    local y = math.min(cap, tonumber(S.maxAlt) or 3600)
    S._maxTargetY = y
    S._maxTargetAt = os.clock() + 20
    return y
end

RX.wildWanted = function(w)
    if not w.moving then return false end
    if not RX.rarityWanted(w.r) then return false end
    if RX.isRare(w.order) then
        if not S.allowRare or os.clock() < (S.rareUntil or 0) then return false end
    end
    if w.pos.Y > RX.maxTargetY() then return false end
    return true
end

RX.wildAllowed = function(w, reach)
    if not RX.wildWanted(w) then return false end
    if w.pos.Y > math.min(reach, RX.maxTargetY()) then return false end
    return true
end

-- Ilhas do ceu (SurfaceType=Rest): pousar nelas recupera stamina. Ponto de pouso = maior peca "Top".
RX.islandSpots = function(force)
    local now = os.clock()
    if not force and S._spots and now < (S._spotsAt or 0) then return S._spots end
    local out = {}
    local M = RX.mod()
    local cfg = M.Config
    local w = workspace:FindFirstChild("GrowWingsWorld")
    local isl = w and w:FindFirstChild("Islands")
    S.islandCache = S.islandCache or {}
    local seen = {}
    if isl then
        for _, m in ipairs(isl:GetChildren()) do
            if m:IsA("Model") and m:GetAttribute("SurfaceType") == "Rest" then
                local spot = S.islandCache[m]
                if not spot then
                    local best, bestArea = nil, -1
                    for _, d in ipairs(m:GetDescendants()) do
                        if d:IsA("BasePart") and d.Name == "Top" then
                            local area = d.Size.X * d.Size.Z
                            if area > bestArea then best, bestArea = d, area end
                        end
                    end
                    if best then
                        spot = Vector3.new(best.Position.X, best.Position.Y + best.Size.Y / 2 + 3, best.Position.Z)
                    else
                        local mp = m:GetPivot().Position
                        spot = Vector3.new(mp.X, mp.Y + 14, mp.Z)
                    end
                    S.islandCache[m] = spot
                end
                local tier = tonumber(m:GetAttribute("Tier")) or tonumber(tostring(m.Name):match("Island_T(%d+)_")) or 0
                seen[m.Name] = true
                out[#out + 1] = { name = m.Name, spot = spot, tier = tier }
            end
        end
    end
    -- Ilhas de tiers mais altos NAO ficam no workspace (streaming): a posicao sai de
    -- Config.World.Tiers: angulo = (Angle-360) + (i-1)*360/Count, raio = R (i impar) / R2 (par),
    -- Y = Tiers.Y + 16 (topo medido: T6 1494, T7 2214, T8 2992).
    if cfg and cfg.World and cfg.World.Tiers then
        for tier, t in ipairs(cfg.World.Tiers) do
            if tier >= 6 and t.Y and t.R and t.Y <= (RX.CLIMB_MAX_Y or 3000) + 400 then
                local cnt = math.max(1, t.Count or 1)
                for i = 1, cnt do
                    local nm = "Island_T" .. tier .. "_" .. i
                    if not seen[nm] then
                        local ang = math.rad((t.Angle or 0) - 360 + (i - 1) * (360 / cnt))
                        local r = (i % 2 == 1) and t.R or (t.R2 or t.R)
                        out[#out + 1] = {
                            name = nm,
                            tier = tier,
                            spot = Vector3.new(r * math.cos(ang), t.Y + 45, r * math.sin(ang)),
                            synthetic = true,
                        }
                    end
                end
            end
        end
    end
    S._spots = out
    S._spotsAt = now + 1.5
    return out
end

-- Ilha mais proxima que da para alcancar sem gastar stamina (Y ate 100 acima de nos, nao muito abaixo)
RX.restSpot = function()
    local ch, root = RX.character()
    local pp = root and root.Position or Vector3.zero
    local best, bestScore
    for _, e in ipairs(RX.islandSpots()) do
        if e.name ~= "TheRoost" and e.name ~= "ChristmasIsland" then
            local dy = e.spot.Y - pp.Y
            if dy <= 100 and dy >= -900 then
                local d = Vector3.new(e.spot.X - pp.X, 0, e.spot.Z - pp.Z).Magnitude
                local score = d + math.abs(dy) * 0.5
                if not bestScore or score < bestScore then best, bestScore = e, score end
            end
        end
    end
    return best
end

-- Escolhe SEMPRE pelo mais raro primeiro (multi escolha: ex. Legendary+Mythic -> Mythic antes de
-- Legendary), desempatando por distancia. Tambem anota S.wantAbove (existe alvo desejado acima do
-- alcance -> vale subir de ilha) e S.wantCount (quantos alvos desejados estao visiveis).
RX.pickWild = function()
    local list = RX.wilds()
    local now = os.clock()
    local ch, root = RX.character()
    if not root then return nil end
    local pp = root.Position
    local reach = RX.reachCap()
    local limY = math.min(reach, RX.maxTargetY())
    local best, bestScore
    local wantAbove, wantCount = false, 0
    for _, w in ipairs(list) do
        if RX.wildWanted(w) then
            wantCount = wantCount + 1
            if w.pos.Y > limY then wantAbove = true end
            if w.pos.Y <= limY and (S.missUntil[w.id] or 0) <= now then
                local d = (w.pos - pp).Magnitude
                if S.teleport or d <= 30 then
                    local score = -w.order * 100000 + d
                    if not bestScore or score < bestScore then
                        best, bestScore = w, score
                    end
                end
            end
        end
    end
    S.wantAbove = wantAbove
    S.wantCount = wantCount
    return best
end

--// ===================== RARIDADES (MULTI ESCOLHA) =====================
-- S.rarities = { Any = true } ou { Legendary = true, Mythic = true } (formato do dropdown Multi).
RX.RARITY_LIST = { "Any", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic",
    "Cosmic", "Secret", "Exclusive", "Eternal", "Divine", "Ethereal" }

-- CatchGuard.MinRarity (="Cosmic", order 7): teleportar para raridade >= isso pode dar strike/kick.
-- "Rare Pets" (S.allowRare) libera essas raridades com UM unico teleporte e cooldown de 1 min.
RX.guardOrder = function()
    local M = RX.mod()
    local g = M.Config and M.Config.CatchGuard
    return (g and RX.rarityOrder(g.MinRarity)) or 7
end
RX.isRare = function(order)
    return (order or 0) >= RX.guardOrder()
end

RX.normRarities = function(v)
    local out = {}
    if type(v) == "table" then
        for k, x in pairs(v) do
            if x == true and type(k) == "string" then out[k] = true
            elseif type(x) == "string" then out[x] = true end
        end
    elseif type(v) == "string" and v ~= "" then
        out[v] = true
    end
    local has = false
    for k in pairs(out) do if k ~= "Any" then has = true end end
    if not has then out = { Any = true } end
    return out
end

RX.rarityWanted = function(rar)
    local sel = S.rarities
    if type(sel) ~= "table" then return true end
    if sel.Any == true then return true end
    if sel[rar] == true then return true end
    for _, v in pairs(sel) do if v == rar then return true end end
    return false
end

RX.rarityText = function()
    local sel = S.rarities
    if type(sel) ~= "table" or sel.Any == true then return "Any" end
    local t = {}
    for _, r in ipairs(RX.RARITY_LIST) do
        if r ~= "Any" and (sel[r] == true or sel[r] == r) then t[#t + 1] = r end
    end
    return #t > 0 and table.concat(t, "+") or "Any"
end

--// ===================== RADAR DO CEU (Runtime.Pets) =====================
-- PetRender so desenha bicho num raio de ~700-820 studs do jogador, entao quem esta no chao nao "ve"
-- um Mythic no band 5 (Y 588-900). Runtime.Pets tem TODOS os bichos do ceu (Configuration com
-- Species, State="Wild", CX/CY/CZ, Band): serve de radar para escolher a ilha certa antes de subir.
RX.skyRadar = function(force)
    local now = os.clock()
    if not force and S.radar and now - (S.radarAt or 0) < 0.8 then return S.radar end
    S.radarAt = now
    local out = {}
    local GW = RX.gw()
    local RT = GW and GW:FindFirstChild("Runtime")
    local pets = RT and RT:FindFirstChild("Pets")
    if pets then
        for _, m in ipairs(pets:GetChildren()) do
            if m:GetAttribute("State") == "Wild" then
                local sp = m:GetAttribute("Species")
                local band = tonumber(m:GetAttribute("Band")) or 0
                if sp and band > 0 then
                    local order, rar = RX.rarityOf(sp)
                    out[#out + 1] = {
                        id = m.Name, sp = sp, r = rar, order = order,
                        y = tonumber(m:GetAttribute("CY")) or 0,
                        band = band,
                        x = tonumber(m:GetAttribute("CX")) or 0,
                        z = tonumber(m:GetAttribute("CZ")) or 0,
                    }
                end
            end
        end
    end
    S.radar = out
    return out
end

-- Melhor alvo do radar: so raridades marcadas, ordem segura, altura alcancavel; mais raro primeiro
-- e, dentro da mesma raridade, o mais baixo (mais facil de alcancar).
RX.radarPick = function()
    local list = RX.skyRadar()
    local capY = RX.maxTargetY()
    local best, bestScore, wanted = nil, nil, 0
    local rareOK = S.allowRare and os.clock() >= (S.rareUntil or 0)
    local now = os.clock()
    S.radarSkip = S.radarSkip or {}
    for _, e in ipairs(list) do
        if (S.radarSkip[e.id] or 0) <= now and (not RX.isRare(e.order) or rareOK)
            and RX.rarityWanted(e.r) and e.y <= capY then
            wanted = wanted + 1
            local score = -e.order * 100000 + e.y
            if not bestScore or score < bestScore then best, bestScore = e, score end
        end
    end
    S.radarWanted = wanted
    -- quantos raros (>= Cosmic) existem na sky e quantos estao dentro do alcance (para o status)
    local rTot, rIn = 0, 0
    for _, e in ipairs(list) do
        if RX.isRare(e.order) then
            rTot = rTot + 1
            if e.y <= capY then rIn = rIn + 1 end
        end
    end
    S.rareSky = rTot
    S.rareReach = rIn
    return best
end

-- Ilha Rest mais baixa cuja altura ja alcanca o bicho (FreeClimbCap(ilha)+55 >= y).
RX.anchorFor = function(y)
    local M = RX.mod()
    local cfg = M.Config
    if not (cfg and cfg.FreeClimbCap) then return nil end
    local best
    for _, e in ipairs(RX.islandSpots()) do
        if e.name ~= "TheRoost" and e.name ~= "ChristmasIsland" then
            local ok, cap = pcall(cfg.FreeClimbCap, e.spot.Y)
            if ok and type(cap) == "number" and cap + 55 >= y then
                if not best or e.spot.Y < best.spot.Y then best = e end
            end
        end
    end
    return best
end

--// ===================== PENAS (fallback quando nao ha alvo) =====================
-- Penas ficam em workspace.GWFeathers.OutlinedGroup (modelos "GWFeather") e sao coletadas SOZINHAS
-- quando o jogador chega a ~9 studs (Config.Feathers.PenMagnet; Skypickup 9 no ceu).
-- Penas de pen: nascem a cada 70-110 s por pet do pen, ate 25 no chao (PenCap).
RX.featherList = function()
    local out = {}
    local fr = workspace:FindFirstChild("GWFeathers")
    local og = fr and fr:FindFirstChild("OutlinedGroup")
    if not og then return out end
    for _, m in ipairs(og:GetChildren()) do
        if m.Name == "GWFeather" then
            local ok, pos = pcall(function() return m:GetPivot().Position end)
            if ok and typeof(pos) == "Vector3" then out[#out + 1] = { pos = pos, model = m } end
        end
    end
    return out
end

-- Conta penas ganhas (delta do attr Feathers) e separa o que veio do pen/ceu
RX.featherCount = function()
    local now = os.clock()
    local f = tonumber(P:GetAttribute("Feathers")) or 0
    if S._lastFeathers == nil then S._lastFeathers = f end
    if f > S._lastFeathers then
        S.feathersGot = (S.feathersGot or 0) + (f - S._lastFeathers)
        S.lastFeatherAt = now
    end
    S._lastFeathers = f
end

-- Anda a pe (Humanoid:MoveTo) ate o ponto; reemite a cada ~0,3 s (MoveTo expira em 8 s).
RX.walkTo = function(pos, tol, now)
    local ch, root, hum = RX.character()
    if not hum or not root or not pos then return false end
    now = now or os.clock()
    local d = (pos - root.Position).Magnitude
    if d <= (tol or 4) then return true end
    if now - (S._moveToAt or 0) > 0.3 then
        S._moveToAt = now
        pcall(function() hum:MoveTo(pos) end)
    end
    return false
end

-- Modo WALK: so caminha pelo plot coletando pena (sem teleporte). O pickup e automatico ao chegar a
-- ~9 studs (PenMagnet). Se estiver no ceu/ilha, desce pro ninho uma vez (tp) e segue a pe.
RX.featherWalk = function(now, list, root, hum)
    local fc = tostring(P:GetAttribute("FlightState") or "Grounded")
    local pp = root.Position
    if not (fc == "Grounded" and pp.Y < 40) then
        local nest = RX.nestPos()
        if nest and now - (S.lastNestTp or 0) > 1.2 then
            RX.tp(nest, 4)
            S.lastNestTp = now
        end
        S.phase = "penas (descendo)"
        S.walkProg = nil
        return
    end
    if #list == 0 then
        S.phase = "penas (ninho)"
        S.walkProg = nil
        local nest = RX.nestPos()
        if nest then RX.walkTo(nest, 10, now) end
        return
    end
    local best, bd
    for _, e in ipairs(list) do
        local d = (e.pos - pp).Magnitude
        if not bd or d < bd then best, bd = e, d end
    end
    S.phase = "penas (walk)"
    S.featherDist = math.floor(bd)
    if bd <= 5 then
        -- em cima da pena: pickup e automatico, so espera o modelo sumir
        RX.walkTo(best.pos, 3, now)
        S.walkProg = nil
        return
    end
    -- travou (obstaculo): pula; se continuar sem progresso, tp curto so pra desencalhar
    local prog = S.walkProg
    if not prog or prog.id ~= best.model.Name or bd < prog.best - 1 then
        S.walkProg = { id = best.model.Name, best = bd, at = now, stuck = 0 }
    elseif now - prog.at > 2.2 then
        prog.at = now
        prog.best = bd
        prog.stuck = (prog.stuck or 0) + 1
        if prog.stuck >= 3 then
            RX.tp(best.pos, 2)
            prog.stuck = 0
        elseif hum then
            pcall(function() hum.Jump = true end)
            S._moveToAt = 0
        end
    end
    RX.walkTo(best.pos, 4, now)
end

-- Fica no plot (pen) coletando as penas que aparecem: teleporta pra pena mais perto, o servidor
-- coleta por proximidade. Sem pena no chao -> espera no ninho (elas nascem com o tempo).
RX.featherStep = function()
    local now = os.clock()
    S.phase = "penas"
    local list = RX.featherList()
    S.featherN = #list
    local ch, root, hum = RX.character()
    if not root then return end
    if S.featherMode == "Walk" then
        RX.featherWalk(now, list, root, hum)
        return
    end
    if #list == 0 then
        local nest = RX.nestPos()
        if nest and (root.Position - nest).Magnitude > 12 and now - (S.lastNestTp or 0) > 1.0 then
            RX.tp(nest, 4)
            S.lastNestTp = now
        end
        S.featherBusy = now + 0.4
        return
    end
    if now < (S.featherBusy or 0) then return end
    local pp = root.Position
    local best, bd
    for _, e in ipairs(list) do
        local d = (e.pos - pp).Magnitude
        if not bd or d < bd then best, bd = e, d end
    end
    if best then
        RX.tp(best.pos, 2)
        S.featherBusy = now + 0.4
        S.lastFeatherAt = now
    end
end

--// ===================== CEU: RESET A CADA 5 MIN =====================
-- Config.SkyReset: Period=300 s, FogSeconds=15 (fase >= 285 = nevoa/reset), SoonSeconds=60,
-- FreshWaveRareBoost=1.5 (leva nova vem mais rara). Fase = Config.SkyPhase(serverTime, SkyOffset).
RX.skyInfo = function()
    local M = RX.mod()
    local cfg = M.Config
    local sr = cfg and cfg.SkyReset
    if not sr then return nil end
    local GW = RX.gw()
    local RT = GW and GW:FindFirstChild("Runtime")
    local off = RT and (tonumber(RT:GetAttribute("SkyOffset")) or 0) or 0
    local ok, ph, cyc, fog = pcall(cfg.SkyPhase, workspace:GetServerTimeNow(), off)
    if not ok or type(ph) ~= "number" then return nil end
    local resetIn = math.max(0, sr.Period - ph)
    local fogLeft = 0
    if fog then
        fogLeft = math.max(0, (sr.FogSeconds or 15) - (ph - (sr.Period - (sr.FogSeconds or 15))))
        resetIn = resetIn + (sr.FogSeconds or 15)
    end
    return { phase = ph, cycle = cyc, fog = fog == true, fogLeft = fogLeft, resetIn = resetIn,
        soon = (sr.Period - ph) <= (sr.SoonSeconds or 60) }
end

RX.skyTick = function()
    local now = os.clock()
    local info = RX.skyInfo()
    S.sky = info
    if not info then return end
    if S.skyCycle ~= nil and info.cycle ~= S.skyCycle then
        -- resetou: leva nova (FreshWaveRareBoost) -> prioridade total para os bichos
        S.freshUntil = now + 20
        S.message = "ceu resetou: nova leva"
        S.missUntil = {}
    end
    S.skyCycle = info.cycle
    S.skyFog = info.fog
    S.skyEta = info.resetIn
end

--// ===================== AUTO CATCH (FLUXO PRINCIPAL) =====================
-- Fluxo: escolhe bicho -> teleporta embaixo -> espera o "delay" -> (re-mira 1x) -> Catch:FireServer(Id)
--        -> confirma CarryingPetId -> voa pro ninho -> repete.
-- Obs.: workspace.GWClientPets e recriado pelo cliente quando troca de camada (chao <-> ceu),
--       entao o alvo NAO pode depender do modelo continuar existindo: o Id e disparado assim mesmo.
RX.catchStep = function()
    local now = os.clock()
    local ch, root = RX.character()
    if not root then S.phase = "sem personagem"; return end
    RX.featherCount()

    -- 0) contador real de capturas (Stats.Catches do snapshot): pega tanto o carry quanto o banco automatico
    local snap0 = RX.snapshot()
    local totalCatches = snap0 and snap0.Stats and tonumber(snap0.Stats.Catches)
    if totalCatches then
        if S.lastStatsCatches == nil then S.lastStatsCatches = totalCatches end
        if totalCatches > S.lastStatsCatches then
            S.caught = (S.caught or 0) + (totalCatches - S.lastStatsCatches)
            S.lastStatsCatches = totalCatches
            S.lastCatchAt = now
        end
    end

    -- 1) confirma a captura anterior
    if S.pendingId and now - (S.pendingAt or 0) > 0.45 then
        local pid = S.pendingId
        S.pendingId = nil
        if tostring(P:GetAttribute("CarryingPetId") or "") == pid then
            S.caught = (S.caught or 0) + 1
            S.lastCatch = S.lastShotName or pid
        else
            S.misses = (S.misses or 0) + 1
            S.missUntil[pid] = now + 0.7
            -- CatchGuard: uma recusa segura as capturas por ~1 min; melhor esperar do que insistir
            S.coolUntil = now + (tonumber(S.cooldown) or 30)
        end
    end

    -- 2) entregando no ninho
    local carrying = tostring(P:GetAttribute("CarryingPetId") or "")
    if carrying ~= "" then
        if not S.autoDeposit then S.phase = "carregando"; return end
        S.phase = "depositing"
        local nest = RX.nestPos()
        if not nest then return end
        if S.busyUntil > now then return end
        if (root.Position - nest).Magnitude > 14 then
            RX.tp(nest, 5)
            S.busyUntil = now + 0.9
        else
            if now - (S.lastDepositTp or 0) > 1.5 then
                RX.tp(nest, 3)
                S.lastDepositTp = now
            end
            S.busyUntil = now + 0.5
        end
        return
    end
    S.lastDepositTp = nil
    if S.caught > (S.countedCaught or 0) then
        S.countedCaught = S.caught
        S.deposits = (S.deposits or 0) + 1
    end

    -- 2.5) cansaco: "Exhausted" nao captura e o servidor devolve pro ninho.
    --      Descansa no chao ate a stamina voltar antes de tentar de novo.
    local fc = tostring(P:GetAttribute("FlightState") or "Grounded")
    local stamina = tonumber(P:GetAttribute("Stamina")) or 0
    local maxStamina = math.max(tonumber(P:GetAttribute("MaxStamina")) or 1, 1)
    local ratio = stamina / maxStamina
    S.staminaRatio = ratio
    if fc == "Grounded" then S.anchorY = root.Position.Y end
    if fc == "Exhausted" then S.resting = true end
    if not S.resting and ratio < 0.15 then S.resting = true end
    -- em altura (ThinAir) cada tp custa muito: se a stamina caiu, pousa numa ilha e recarrega
    if not S.resting and (tonumber(S.anchorY) or 0) > 1200 and ratio < 0.45 then S.resting = true end
    if S.resting and not S.restSince then S.restSince = now end
    if S.resting then
        S.phase = "resting"
        -- stamina positiva => pousa numa ilha do ceu (perto, mesmo tier); negativa/exhausted => ninho
        local spot = nil
        if stamina > 0 and fc ~= "Exhausted" then
            spot = RX.restSpot()
        end
        -- em altura, se ja esta pousado numa ilha: NAO teleporta (cada tp em ThinAir custa stamina);
        -- so espera recuperar parado.
        if fc == "Grounded" and (tonumber(S.anchorY) or 0) > 1200 then
            S.restPlace = "ilha"
            spot = nil
            if ratio >= 0.35 then
                S.resting = false
                S.restSince = nil
                S.restTarget = nil
            else
                return
            end
        end
        if S.resting and spot then
            if S.restTarget ~= spot.name then
                S.restTarget = spot.name
                RX.tp(spot.spot, 0)
                S.lastRestTp = now
            elseif (root.Position - spot.spot).Magnitude > 10 or now - (S.lastRestTp or 0) > 0.9 then
                RX.tp(spot.spot, 0)
                S.lastRestTp = now
            end
            S.restPlace = spot.name
        elseif S.resting then
            S.restTarget = nil
            S.restPlace = "Nest"
            local nest = RX.nestPos()
            if nest then
                if (root.Position - nest).Magnitude > 14 or now - (S.lastRestTp or 0) > 0.8 then
                    RX.tp(nest, 4)
                    S.lastRestTp = now
                end
            end
        end
        -- timeout: se em 12 s nao recuperou (ilha sintetica que nao existe, etc.), vai pro ninho
        if S.resting and now - (S.restSince or now) > 12 and not spot then
            local nest = RX.nestPos()
            if nest and now - (S.lastNestTp or 0) > 1.5 then
                RX.tp(nest, 4)
                S.lastNestTp = now
            end
        end
        if fc == "Grounded" and ratio >= 0.35 then
            S.resting = false
            S.restSince = nil
            S.restTarget = nil
        else
            return
        end
    end

    if not S.autoCatch then S.phase = "idle"; return end
    if S.busyUntil > now then return end

    -- 2.6) render dos bichos: se a pasta GWClientPets sumir, tenta restaurar pelo proprio cliente
    local box = RX.activeBox()
    if not box then
        S.noRenderSince = S.noRenderSince == 0 and now or S.noRenderSince
        if now - S.noRenderSince > 1.5 then
            if S.autoFixRender and (S.renders or 0) < 10 then
                if RX.healRender() then
                    S.noRenderSince = 0
                    S.message = "render restaurado #" .. tostring(S.renders)
                end
            end
        end
        return
    end
    -- render vivo mas todos os bichos parados (PetRender morreu com erro): recria via Start()
    if not S.lastMoveAt then S.lastMoveAt = now end
    local frozen = (S.wildCount or 0) > 0 and (S.wildMoving or 0) == 0 and now - S.lastMoveAt > 3
    if frozen and now - (S.healBusy or 0) > 6 then
        if S.autoFixRender and (S.renders or 0) < 10 then
            S.healBusy = now
            if RX.healRender() then
                S.message = "render parado: recriado #" .. tostring(S.renders)
            end
            if now - S.noRenderSince > 12 then
                S.phase = "sem render"
                S.message = "pets sumiram (use Rejoin na aba Config)"
                return
            end
        end
    else
        S.noRenderSince = 0
    end

    -- 2.7) cooldown do CatchGuard depois de uma recusa
    if S.coolUntil and S.coolUntil > now then
        S.phase = "cooldown"
        return
    end

    -- 2.8) inventario cheio: nao da para capturar; com Auto Sell ligado o petTick libera espaco
    do
        local sn = RX.snapshot()
        local count = sn and sn.Pets and #sn.Pets or 0
        local cap = sn and tonumber(sn.InventoryCap) or 200
        if count >= cap - 1 then
            S.phase = "inventario cheio"
            if not S.autoSell then
                S.message = "inventario cheio (" .. tostring(count) .. "/" .. tostring(cap) .. "): ative Auto Sell"
                return
            end
            S.busyUntil = now + 0.5
            return
        end
    end

    -- 3) "ima": cola no bicho e deixa o PROPRIO cliente disparar Catch ao encostar
    --    (Catch:FireServer na mao leva recusa do CatchGuard; o disparo do cliente passa)
    if S.planId then
        local id = S.planId
        local m = RX.findPet(id)
        local carry = tostring(P:GetAttribute("CarryingPetId") or "")
        if carry == id then
            if S.planGuarded then
                S.planGuarded = false
                S.rareUntil = now + (tonumber(S.rareCooldown) or 60)
            end
            S.planId = nil
            S.caught = (S.caught or 0) + 1
            S.lastCatch = S.planName or id
            S.phase = "catching"
            S.busyUntil = now + 0.25
            return
        end
        if not m then
            -- sumiu da tela: provavelmente foi capturado (cliente) e banco; so limpa o alvo
            S.planId = nil
            S.busyUntil = now + 0.12
            return
        end
        if S.planGuarded then
            -- raridade vigiada (Cosmic+): UM teleporte so; o Catch e o do cliente ao encostar.
            -- Sem re-magnet (varios blinks = strike). Se nao capturar, espera o cooldown do guard.
            S.aimTries = (S.aimTries or 0) + 1
            if now > (S.planUntil or 0) then
                S.planId = nil
                S.planGuarded = false
                S.rareUntil = now + (tonumber(S.rareCooldown) or 60)
                S.misses = (S.misses or 0) + 1
                S.message = "raro nao capturou: espera 1 min (CatchGuard)"
                S.busyUntil = now + 0.25
            else
                S.phase = "raro"
                S.busyUntil = now + 0.12
            end
            return
        end
        -- em altura (ThinAir alto) cada teleporte custa muita stamina: limita as tentativas e para
        -- antes de zerar a stamina (senao vira Exhausted e o servidor devolve pro ninho)
        local ratioM = tonumber(S.staminaRatio) or 1
        local maxTries = (tonumber(S.anchorY) or 0) > 1200 and 4 or 12
        if ratioM < 0.4 or S.aimTries >= maxTries then
            S.planId = nil
            S.planGuarded = false
            S.misses = (S.misses or 0) + 1
            S.missUntil[id] = now + 4
            S.busyUntil = now + 0.15
            return
        end
        local okp, pos = pcall(function() return m:GetPivot().Position end)
        if okp and typeof(pos) == "Vector3" then
            RX.tp(pos, -1)
        end
        S.aimTries = (S.aimTries or 0) + 1
        if now > (S.planUntil or 0) or S.aimTries > 12 then
            S.planId = nil
            S.misses = (S.misses or 0) + 1
            S.missUntil[id] = now + 4
            S.busyUntil = now + 0.15
        else
            S.phase = "magnet"
            S.busyUntil = now + 0.18
        end
        return
    end

    -- 4) escolhe alvo (sempre do mais raro para o menos raro dentro das raridades marcadas)
    local w = RX.pickWild()
    if not w then
        -- pulo em andamento: espera pousar (nao deixa o featherStep puxar de volta pro chao)
        if (S.hopBusy or 0) > now then
            S.phase = "subindo"
            S.target = "—"
            return
        end
        -- Radar (Runtime.Pets): o alvo mais raro alcancavel pode estar fora do alcance do render.
        -- Se for preciso outra altura, sobe de ilha em ilha ate la; se ja estamos na altura, espera.
        local tgt = RX.radarPick()
        S.radarTgt = tgt and (tostring(tgt.sp) .. " · " .. tostring(tgt.r) .. " · y " .. tostring(math.floor(tgt.y))) or nil
        if tgt and S.autoClimb and now >= (S.noHopUntil or 0) then
            local need = RX.anchorFor(tgt.y)
            local anchor = tonumber(S.anchorY) or 0
            -- alvo e alcancavel de uma ilha MAIS BAIXA: desce para ela (nao fica esperando la em cima)
            if need and anchor > need.spot.Y + 80 and fc == "Grounded" then
                RX.tp(need.spot, 0)
                S.hopBusy = now + 1.0
                S.busyUntil = now + 1.0
                S.phase = "descendo"
                S.restPlace = need.name
                S.message = "descendo para " .. need.name
                return
            end
            if need and anchor + 20 < need.spot.Y and fc == "Grounded" and ratio > 0.35 then
                local hop, paid = RX.hopToward(need.spot.Y)
                if hop then
                    RX.tp(hop.spot, 0)
                    S.hopBusy = now + 1.2
                    S.busyUntil = now + 1.2
                    S.phase = paid and "subindo (pago)" or "subindo"
                    S.restPlace = hop.name
                    S.message = "subindo para " .. hop.name
                    return
                end
                -- so falta stamina para o pulo pago: espera recarregar pousado (nao desce pras penas)
                if S.allowHighClimb and ratio < 0.92 then
                    S.phase = "recarregando"
                    S.busyUntil = now + 0.2
                    return
                end
                S.noHopUntil = now + 8
            elseif need and anchor + 20 >= need.spot.Y then
                -- ja estamos na ilha certa: espera o modelo aparecer (nao desce pras penas)
                if S.waitTgt ~= tgt.id then
                    S.waitTgt = tgt.id
                    S.waitSince = now
                elseif now - (S.waitSince or now) > 6 then
                    -- modelo nunca aparece (ex.: pet fora do render): ignora esse id por 30 s
                    S.radarSkip = S.radarSkip or {}
                    S.radarSkip[tgt.id] = now + 30
                    S.waitTgt = nil
                else
                    S.phase = tgt.y > (RX.reachCap() or 0) and "sem alcance" or "aguardando"
                    S.target = S.radarTgt
                    S.busyUntil = now + 0.15
                    return
                end
            end
        end
        -- ainda assim, bicho desejado visivel acima do alcance: sobe para a proxima ilha
        if S.wantAbove and S.autoClimb and ratio > 0.5 and fc == "Grounded" and now >= (S.noHopUntil or 0) then
            local hop, paid = RX.nextHop()
            if hop then
                RX.tp(hop.spot, 0)
                S.hopBusy = now + 1.2
                S.busyUntil = now + 1.2
                S.phase = paid and "subindo (pago)" or "subindo"
                S.restPlace = hop.name
                S.message = "subindo para " .. hop.name
                return
            end
            if S.allowHighClimb and ratio < 0.92 then
                S.phase = "recarregando"
                S.busyUntil = now + 0.2
                return
            end
            -- nada acima alcancavel: nao fica subindo/descendo a toa, vai farmar pena por um tempo
            S.noHopUntil = now + 8
        end
        -- nenhum bicho desejado: farma penas no plot (pen). pickWild roda todo tick, entao bicho que
        -- aparecer (ex.: leva nova depois do reset do ceu) tem prioridade imediata.
        if S.autoFeather then
            RX.featherStep()
            S.target = "—"
            S.busyUntil = now + 0.12
            return
        end
        if S.wantCount and S.wantCount > 0 then
            S.phase = "sem alcance"
        else
            S.phase = "sem bicho"
        end
        S.target = "—"
        S.busyUntil = now + 0.2
        return
    end
    S.target = tostring(w.sp) .. " · " .. tostring(w.r) .. " · " .. tostring(w.id)
    S.planName = S.target
    if S.teleport and RX.isRare(w.order) then
        RX.tp(w.pos, -1)
        S.planId = w.id
        S.planGuarded = true
        S.shots = (S.shots or 0) + 1
        S.aimTries = 0
        S.planUntil = now + 0.9
        S.phase = "raro"
        S.busyUntil = now + 0.15
        return
    end
    if S.teleport then
        RX.tp(w.pos, -1)
        S.planId = w.id
        S.shots = (S.shots or 0) + 1
        S.aimTries = 0
        S.planUntil = now + 1.8
        S.phase = "magnet"
        S.busyUntil = now + 0.16
    else
        -- sem teleporte: so tenta se ja estiver perto
        local d = (w.pos - root.Position).Magnitude
        if d <= 24 then
            S.planId = w.id
            S.aimTries = 10
            S.planUntil = now + 1.2
            S.phase = "magnet"
            S.busyUntil = now + 0.16
        else
            S.phase = "longe"
            S.busyUntil = now + 0.25
        end
    end
end

--// ===================== MOLT / CRESCER ASAS =====================
RX.moltTick = function(force)
    local now = os.clock()
    if now < (S.moltBusy or 0) then return end
    if not S.autoMolt and not force then return end
    local M = RX.mod()
    local cfg = M.Config
    local st = tonumber(P:GetAttribute("Stage")) or 1
    local stages = cfg and cfg.Stages
    S.moltHave = tonumber(P:GetAttribute("Feathers")) or 0
    if not stages or st >= #stages then S.moltNote = "max"; S.moltNeed = nil; return end
    local nxt = stages[st + 1]
    local cost = nxt and tonumber(nxt.Cost) or nil
    S.moltNeed = cost
    S.moltNote = nxt and tostring(nxt.Title) or nil
    if cost and S.moltHave >= cost and tostring(P:GetAttribute("CarryingPetId") or "") == "" then
        if RX.fire("Molt") then
            S.molts = (S.molts or 0) + 1
            S.moltBusy = now + 4
            S.message = "molt -> " .. tostring(st + 1) .. " " .. tostring(nxt.Title or "")
        end
    end
end

--// ===================== UPGRADES =====================
RX.upgradeInfo = function()
    local M = RX.mod()
    local U = M.Util
    local out = {}
    local defs = {
        { k = "Training", attr = "TrainingLevel" },
        { k = "Pens", attr = "PenLevel" },
        { k = "Trampoline", attr = "TrampolineLevel" },
    }
    for _, d in ipairs(defs) do
        local lvl = tonumber(P:GetAttribute(d.attr)) or 0
        local cost
        if U and U.UpgradeCost then
            local ok, c = pcall(U.UpgradeCost, d.k, lvl)
            if ok and type(c) == "number" then cost = c end
        end
        out[d.k] = { level = lvl, cost = cost }
    end
    return out
end

RX.upgradeTick = function(force)
    local now = os.clock()
    if now < (S.upgBusy or 0) then return end
    local info = RX.upgradeInfo()
    local money = RX.money()
    local defs = {
        { k = "Training", on = S.autoTraining },
        { k = "Pens", on = S.autoPens },
        { k = "Trampoline", on = S.autoTramp },
    }
    for _, d in ipairs(defs) do
        local e = info[d.k]
        if e and (d.on or force) and e.cost and money >= e.cost then
            local ok, res = RX.invoke("Upgrade", d.k)
            S.upgBusy = now + 1.1
            if ok and res == true then
                S.upgrades = (S.upgrades or 0) + 1
                S.message = "upgrade " .. d.k .. " lv " .. tostring(e.level) .. " -> " .. tostring(e.level + 1)
            else
                S.message = "upgrade " .. d.k .. " recusado"
            end
            return
        end
    end
end

--// ===================== PETS (PEN / VENDER) =====================
RX.petTick = function(force)
    local now = os.clock()
    if now - (S._pruneAt or 0) > 30 then
        S._pruneAt = now
        for id, t in pairs(S.moveAt or {}) do
            if now - t > 20 then S.moveAt[id] = nil S.movePos[id] = nil end
        end
    end
    if not (S.autoPen or S.autoSell or force) then return end
    if now < (S.penBusy or 0) then return end
    if tostring(P:GetAttribute("FlightState")) ~= "Grounded" then S.penNote = "no ar"; return end
    S.penNote = "ok"
    local snap = RX.snapshot()
    if not snap or type(snap.Pets) ~= "table" then return end
    local pen = snap.Pen or {}
    local inPen, penSlot = {}, {}
    for slot, pid in pairs(pen) do
        if type(pid) == "string" then
            inPen[pid] = true
            penSlot[pid] = tonumber(slot) or slot
        end
    end
    local worstPen, worstInc, bestOut, bestInc, sellCand, sellInc, weakestOut, weakestInc
    local sellLim = RX.rarityOrder(S.sellMax) or 1
    local sellBelow = tonumber(S.sellBelow) or 50
    local cap = tonumber(snap.InventoryCap) or 200
    local keep = math.clamp(tonumber(S.sellKeep) or 8, 0, 60)
    local full = #snap.Pets >= (cap - keep)
    for _, p in ipairs(snap.Pets) do
        local inc = RX.incomeOf(p)
        local order = RX.rarityOf(p.S)
        if inPen[p.Id] then
            if not worstInc or inc < worstInc then worstPen, worstInc = p, inc end
        else
            if not bestInc or inc > bestInc then bestOut, bestInc = p, inc end
            if p.L ~= true then
                if not weakestInc or inc < weakestInc then weakestOut, weakestInc = p, inc end
                -- vende: abaixo do corte $/s, ou qualquer um (da raridade permitida) quando o
                -- inventario esta chegando no limite (cap - Keep Free)
                if order <= sellLim and (inc < sellBelow or full) then
                    if not sellInc or inc < sellInc then sellCand, sellInc = p, inc end
                end
            end
        end
    end
    S.penWorst = worstPen and (tostring(worstPen.S) .. " $" .. RX.fmt(worstInc)) or nil
    S.petsFull = full
    if full and not S.autoSell and not S._capWarn then
        S._capWarn = true
        S.message = "inventario cheio (" .. tostring(#snap.Pets) .. "/" .. tostring(cap) .. "): ative Auto Sell"
    elseif #snap.Pets < cap - keep - 10 then
        S._capWarn = false
    end
    S.penBestOut = bestOut and (tostring(bestOut.S) .. " $" .. RX.fmt(bestInc)) or nil
    S.penBestInc = worstInc

    -- vendendo com inventario cheio a prioridade e vender rapido
    if (S.autoSell or force) and sellCand and full then
        RX.sellOne(sellCand, 0.45)
        return
    end
    if (S.autoPen or force) and bestOut then
        local freeSlot
        for i = 1, (tonumber(snap.PenSlots) or 0) do
            if pen[tostring(i)] == nil then freeSlot = i break end
        end
        if freeSlot then
            local ok, a, b = RX.invoke("PetAction", "Pen", bestOut.Id)
            S.penBusy = now + 1.3
            if ok and a == true then
                S.penActions = (S.penActions or 0) + 1
                S.message = "pen " .. tostring(bestOut.Id) .. " " .. tostring(bestOut.S) .. " -> slot " .. tostring(freeSlot)
            else
                S.message = "pen recusado: " .. tostring(b)
            end
            return
        elseif worstPen and bestInc > worstInc * 1.0001 and penSlot[worstPen.Id] then
            local slot = penSlot[worstPen.Id]
            local ok, a, b = RX.invoke("PetAction", "Pen", bestOut.Id, slot)
            S.penBusy = now + 1.3
            if ok and a == true then
                S.penActions = (S.penActions or 0) + 1
                S.message = "swap slot " .. tostring(slot) .. ": " .. tostring(worstPen.S) .. " -> " .. tostring(bestOut.S)
            else
                S.message = "swap recusado: " .. tostring(b)
            end
            return
        end
    end
    if (S.autoSell or force) and sellCand then
        RX.sellOne(sellCand, 1.0)
    elseif full and weakestOut then
        S.message = "inventario cheio (" .. tostring(#snap.Pets) .. "/" .. tostring(cap) .. "): suba Sell Up To"
    end
end

RX.sellOne = function(pet, cd)
    local ok, a, b = RX.invoke("PetAction", "Sell", pet.Id)
    S.penBusy = os.clock() + (cd or 1.0)
    if ok and a == true then
        S.sold = (S.sold or 0) + 1
        S.message = "vendeu " .. tostring(pet.S) .. " " .. tostring(b or "")
    else
        S.message = "venda recusada: " .. tostring(b)
    end
end

--// ===================== CLAIMS =====================
RX.claimTick = function(force)
    local now = os.clock()
    if now < (S.claimBusy or 0) then return end
    if not S.autoClaim and not force then return end
    S.claimBusy = now + 6
    local got = {}
    local function one(cmd, ...)
        local ok, a, b = RX.invoke(cmd, ...)
        if ok and a == true then
            S.claims = (S.claims or 0) + 1
            got[#got + 1] = cmd .. (b and type(b) == "string" and (":" .. b:sub(1, 16)) or "")
        end
    end
    one("ClaimDaily")
    one("EventPrompt", "Claim")
    local okc, has = RX.invoke("FreePet", "Check")
    if okc and has == true then one("FreePet", "Claim") end
    if #got > 0 then
        S.message = "claims: " .. table.concat(got, ", ")
    elseif force then
        S.message = "nada para resgatar"
    end
end

--// ===================== PRESENTES (PlaytimeGifts) =====================
-- ClaimGift(i): i = indice em Config.PlaytimeGifts, exige GiftPlaytime >= Minutes*60.
RX.giftTick = function(force)
    local now = os.clock()
    if now < (S.giftBusy or 0) then return end
    if not S.autoGift and not force then return end
    S.giftBusy = now + 3
    local M = RX.mod()
    local cfg = M.Config
    local snap = RX.snapshot()
    local claimed = (snap and snap.Gifts and snap.Gifts.Claimed) or {}
    local pt = tonumber(P:GetAttribute("GiftPlaytime")) or 0
    local ready, done = 0, {}
    for i, g in ipairs(cfg and cfg.PlaytimeGifts or {}) do
        if not claimed[tostring(i)] then
            local need = (tonumber(g.Minutes) or 0) * 60
            if pt >= need then
                ready = ready + 1
                local ok, a, b = RX.invoke("ClaimGift", i)
                if ok and a == true then
                    S.gifts = (S.gifts or 0) + 1
                    done[#done + 1] = tostring(i) .. ":" .. tostring(b or "")
                end
                task.wait(0.15)
            end
        end
    end
    S.giftReady = ready
    if #done > 0 then
        S.message = "gift " .. table.concat(done, ", ")
    elseif force then
        S.message = "gift: nada para resgatar"
    end
end

--// ===================== INDEX (colecao) =====================
-- IndexClaim("All") resgata todas as recompensas pendentes (especies + zonas) e devolve
-- {Species={...}, Zones={...}, Potions, Growth}.
RX.indexTick = function(force)
    local now = os.clock()
    if now < (S.indexBusy or 0) then return end
    if not S.autoIndex and not force then return end
    S.indexBusy = now + 8
    local snap = RX.snapshot()
    local disc = (snap and snap.Discovered) or {}
    local nd = 0
    for _ in pairs(disc) do nd = nd + 1 end
    S.indexDisc = nd
    local ok, res = RX.invoke("IndexClaim", "All")
    if ok and type(res) == "table" then
        local ns = type(res.Species) == "table" and #res.Species or 0
        local nz = type(res.Zones) == "table" and #res.Zones or 0
        S.indexReady = ns + nz
        if ns + nz > 0 then
            S.indexClaims = (S.indexClaims or 0) + ns + nz
            S.message = "index: " .. tostring(ns) .. " pets, " .. tostring(nz) .. " zonas"
        elseif force then
            S.message = "index: nada para resgatar"
        end
    else
        S.indexReady = 0
        if force then S.message = "index: nada para resgatar " .. tostring(res):sub(1, 30) end
    end
end

--// ===================== ARVORE DE HABILIDADES (SkyTree) =====================
-- Config.SkyTree.List (146 nos): Spine (vira Upgrade(kind)), Branch, Cap, Bridge, Start.
-- Compra: SkyTree:InvokeServer("Buy", id) (Kind ~= Spine) ou Upgrade:InvokeServer(node.Upgrade).
RX.treeInfo = function()
    local M = RX.mod()
    local cfg = M.Config
    local T = cfg and cfg.SkyTree
    local snap = RX.snapshot()
    local upgrades = (snap and snap.Upgrades) or {}
    local owned = {}
    local ownedCount = 0
    for id in tostring(P:GetAttribute("TreeOwned") or ""):gmatch("[^,]+") do
        owned[id] = true
        ownedCount = ownedCount + 1
    end
    local list = {}
    if T and T.List then
        local bestY = tonumber(P:GetAttribute("BestY")) or 0
        for _, n in ipairs(T.List) do
            if n.Id ~= "Start" and not T.Owns(n, owned, upgrades) then
                local hid = cfg.NodeHidden and cfg.NodeHidden(n) or false
                if not hid and T.CanReach(n, owned, upgrades) then
                    local locked = false
                    if cfg.NodeLockZone then
                        local okz, lk = pcall(cfg.NodeLockZone, n, bestY)
                        if okz and lk then locked = true end
                    end
                    if not locked then
                        local okp, price = pcall(T.Price, n, T.CreepFor(n, owned))
                        if okp and type(price) == "number" then
                            list[#list + 1] = { n = n, price = price }
                        end
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b) return a.price < b.price end)
    return list, ownedCount
end

RX.treeTick = function(force)
    local now = os.clock()
    if now < (S.treeBusy or 0) then return end
    local list, ownedCount = RX.treeInfo()
    S.treeOwned = ownedCount
    S.treeNext = list[1] and { name = tostring(list[1].n.Name), price = list[1].price, id = list[1].n.Id } or nil
    if not S.autoTree and not force then return end
    local money = RX.money()
    for _, e in ipairs(list) do
        if e.price <= money then
            local n = e.n
            local ok, res
            if n.Kind == "Spine" then
                ok, res = RX.invoke("Upgrade", n.Upgrade)
            else
                ok, res = RX.invoke("SkyTree", "Buy", n.Id)
            end
            S.treeBusy = now + 0.9
            if ok and res == true then
                S.treeBought = (S.treeBought or 0) + 1
                S.message = "tree: " .. tostring(n.Name) .. " ($" .. RX.fmt(e.price) .. ")"
            else
                S.message = "tree recusado: " .. tostring(n.Name) .. " " .. tostring(res)
            end
            return
        end
    end
end

RX.redeemCode = function(code)
    code = tostring(code or ""):gsub("%s+", "")
    if code == "" then RX.notify("codigo vazio"); return end
    local ok, a, b = RX.invoke("RedeemCode", code)
    S.message = "code " .. code .. ": " .. tostring(a) .. (b and (" / " .. tostring(b)) or "")
end

--// ===================== ANTI AFK =====================
RX.antiAfkTick = function()
    if not S.antiAfk then return end
    local now = os.clock()
    if now < (S.nextAfk or 0) then return end
    S.nextAfk = now + 25
    pcall(function()
        local vu = game:GetService("VirtualUser")
        vu:CaptureController()
        vu:ClickButton2(Vector2.new())
    end)
end

--// ===================== REJOIN =====================
RX.rejoin = function()
    S.message = "rejoin..."
    task.spawn(function()
        task.wait(0.2)
        pcall(function()
            local TS = game:GetService("TeleportService")
            TS:TeleportToPlaceInstance(game.PlaceId, game.JobId, P)
        end)
    end)
end

--// ===================== JANELA =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "GROW WINGS!",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.6")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Grow Wings!",
    Creator = "Scute Studios",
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
local FarmTab = Window:AddTab("Farm", "zap")
local CatchBox = UI:ControlBox(FarmTab, "Left", "Auto Catch", "zap")
ui.autoCatchToggle = CatchBox:AddToggle("AutoCatch", {
    Text = "Auto Catch",
    Default = S.autoCatch,
    Callback = function(v) if S._applying then return end S.autoCatch = v == true; RX.savePrefs() end,
})
ui.autoDepositToggle = CatchBox:AddToggle("AutoDeposit", {
    Text = "Auto Deposit",
    Default = S.autoDeposit,
    Callback = function(v) if S._applying then return end S.autoDeposit = v == true; RX.savePrefs() end,
})
ui.teleportToggle = CatchBox:AddToggle("Teleport", {
    Text = "Teleport to Pet",
    Default = S.teleport,
    Callback = function(v) if S._applying then return end S.teleport = v == true; RX.savePrefs() end,
})
ui.rarityDropdown = CatchBox:AddDropdown("Rarities", {
    Text = "Rarities",
    Values = RX.RARITY_LIST,
    Default = S.rarities,
    Multi = true,
    Callback = function(v) if S._applying then return end S.rarities = RX.normRarities(v); RX.savePrefs() end,
})
ui.autoFeatherToggle = CatchBox:AddToggle("AutoFeather", {
    Text = "Auto Feather",
    Default = S.autoFeather,
    Callback = function(v) if S._applying then return end S.autoFeather = v == true; RX.savePrefs() end,
})
ui.allowHighClimbToggle = CatchBox:AddToggle("AllowHighClimb", {
    Text = "High Climb (stamina)",
    Default = S.allowHighClimb,
    Callback = function(v) if S._applying then return end S.allowHighClimb = v == true; RX.savePrefs() end,
})
ui.allowRareToggle = CatchBox:AddToggle("AllowRare", {
    Text = "Rare Pets (Cosmic+)",
    Default = S.allowRare,
    Callback = function(v) if S._applying then return end S.allowRare = v == true; RX.savePrefs() end,
})
ui.featherModeDropdown = CatchBox:AddDropdown("FeatherMode", {
    Text = "Feather Mode",
    Values = { "Walk", "Teleport" },
    Default = S.featherMode,
    Callback = function(v) if S._applying then return end S.featherMode = tostring(v) == "Teleport" and "Teleport" or "Walk"; RX.savePrefs() end,
})
ui.delaySlider = CatchBox:AddSlider("Delay", {
    Text = "Delay",
    Default = S.delay,
    Min = 0.2,
    Max = 1.5,
    Rounding = 2,
    Suffix = "s",
    Callback = function(v) S.delay = tonumber(v) or 0.35; RX.savePrefs() end,
})
ui.maxAltSlider = CatchBox:AddSlider("MaxHeight", {
    Text = "Max Height",
    Default = S.maxAlt,
    Min = 100,
    Max = 4000,
    Rounding = 0,
    Callback = function(v) S.maxAlt = tonumber(v) or 3600; S._maxTargetAt = 0; RX.savePrefs() end,
})
ui.coolSlider = CatchBox:AddSlider("Cooldown", {
    Text = "Cooldown",
    Default = S.cooldown,
    Min = 10,
    Max = 120,
    Rounding = 0,
    Suffix = "s",
    Callback = function(v) S.cooldown = tonumber(v) or 30; RX.savePrefs() end,
})
ui.autoClimbToggle = CatchBox:AddToggle("AutoClimb", {
    Text = "Auto Climb",
    Default = S.autoClimb,
    Callback = function(v) if S._applying then return end S.autoClimb = v == true; RX.savePrefs() end,
})
ui.fixRenderToggle = CatchBox:AddToggle("AutoFixRender", {
    Text = "Auto Fix Render",
    Default = S.autoFixRender,
    Callback = function(v) if S._applying then return end S.autoFixRender = v == true; RX.savePrefs() end,
})
UI.ButtonRow(CatchBox, {
    { Text = "Catch Now", Func = function() S.busyUntil = 0; S.planId = nil; S.coolUntil = 0; S.lastShotName = nil end },
    { Text = "Go to Nest", Func = function()
        local nest = RX.nestPos()
        if nest then RX.tp(nest, 5); RX.notify("tp ninho") end
    end },
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "cash", Label = "Cash", Value = "0" },
        { Key = "stage", Label = "Stage", Value = "0" },
        { Key = "wilds", Label = "Wilds", Value = "0" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "Phase", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.fTarget = UI.Row(FarmStatus, { Label = "Target", Value = "—" })
ui.fShots = UI.Row(FarmStatus, { Label = "Tries", Value = "0" })
ui.fCaught = UI.Row(FarmStatus, { Label = "Caught", Value = "0" })
ui.fMisses = UI.Row(FarmStatus, { Label = "Misses", Value = "0" })
ui.fDeposits = UI.Row(FarmStatus, { Label = "Deposits", Value = "0" })
ui.fCarrying = UI.Row(FarmStatus, { Right = "Badge", Label = "Carrying", Value = "no", Tone = "Neutral" })
ui.fMolt = UI.Row(FarmStatus, { Label = "Molt", Value = "—" })
ui.fCool = UI.Row(FarmStatus, { Label = "Cooldown", Value = "—" })
ui.fReach = UI.Row(FarmStatus, { Label = "Reach", Value = "—" })
ui.fRest = UI.Row(FarmStatus, { Label = "Rest", Value = "—" })
ui.fSky = UI.Row(FarmStatus, { Label = "Sky Reset", Value = "—" })
ui.fRadar = UI.Row(FarmStatus, { Label = "Radar", Value = "—" })
ui.fFeathers = UI.Row(FarmStatus, { Label = "Feathers", Value = "0" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== UPGRADES TAB (ARVORE DE HABILIDADES) =====================
local UpTab = Window:AddTab("Upgrades", "arrow-up-circle")
local UpBox = UI:ControlBox(UpTab, "Left", "Skill Tree", "arrow-up-circle")
ui.autoTreeToggle = UpBox:AddToggle("AutoTree", {
    Text = "Auto Buy Tree",
    Default = S.autoTree,
    Callback = function(v) if S._applying then return end S.autoTree = v == true; RX.savePrefs() end,
})
UI.ButtonRow(UpBox, {
    { Text = "Buy Node", Func = function() S.treeBusy = 0; RX.treeTick(true) end },
    { Text = "Refresh", Func = function() S.treeBusy = 0; RX.treeTick() end },
})
UI.ButtonRow(UpBox, {
    { Text = "Buy Training", Func = function() S.upgBusy = 0; RX.forceUpgrade("Training") end },
    { Text = "Buy Pens", Func = function() S.upgBusy = 0; RX.forceUpgrade("Pens") end },
})
UI.ButtonRow(UpBox, {
    { Text = "Buy Trampoline", Func = function() S.upgBusy = 0; RX.forceUpgrade("Trampoline") end },
    { Text = "Buy Any Spine", Func = function() S.upgBusy = 0; RX.upgradeTick(true) end },
})

local UpStatus = UI:StatusBox(UpTab, "Right", "Status", "activity")
ui.upTiles = UI.Tiles(UpStatus, {
    Columns = 4,
    Items = {
        { Key = "owned", Label = "Nodes", Value = "0" },
        { Key = "bought", Label = "Bought", Value = "0" },
        { Key = "training", Label = "Training", Value = "0" },
        { Key = "pens", Label = "Pens", Value = "0" },
    },
})
ui.uNext = UI.Row(UpStatus, { Label = "Next Node", Value = "—" })
ui.uNextCost = UI.Row(UpStatus, { Label = "Next Cost", Value = "—" })
ui.uTramp = UI.Row(UpStatus, { Label = "Trampoline", Value = "—" })
ui.uMessage = UI.Row(UpStatus, { Label = "Message", Value = "—", Last = true })

RX.forceUpgrade = function(kind)
    local info = RX.upgradeInfo()
    local e = info[kind]
    if not e then return end
    local money = RX.money()
    if not e.cost then S.message = kind .. ": sem custo"; return end
    if money < e.cost then S.message = kind .. ": falta dinheiro (" .. RX.fmt(e.cost - money) .. ")"; return end
    local ok, res = RX.invoke("Upgrade", kind)
    if ok and res == true then
        S.upgrades = (S.upgrades or 0) + 1
        S.message = "upgrade " .. kind .. " lv " .. tostring(e.level) .. " -> " .. tostring(e.level + 1)
    else
        S.message = "upgrade " .. kind .. " recusado"
    end
end

--// ===================== PETS TAB =====================
local PetsTab = Window:AddTab("Pets", "box")
local PetsBox = UI:ControlBox(PetsTab, "Left", "Pets", "box")
ui.autoPenToggle = PetsBox:AddToggle("AutoPen", {
    Text = "Auto Pen Best",
    Default = S.autoPen,
    Callback = function(v) if S._applying then return end S.autoPen = v == true; RX.savePrefs() end,
})
ui.autoSellToggle = PetsBox:AddToggle("AutoSell", {
    Text = "Auto Sell Weak",
    Default = S.autoSell,
    Callback = function(v) if S._applying then return end S.autoSell = v == true; RX.savePrefs() end,
})
ui.sellMaxDropdown = PetsBox:AddDropdown("SellMax", {
    Text = "Sell Up To",
    Values = { "Common", "Uncommon", "Rare", "Epic" },
    Default = S.sellMax,
    Multi = false,
    Callback = function(v) S.sellMax = tostring(v); RX.savePrefs() end,
})
ui.sellBelowSlider = PetsBox:AddSlider("SellBelow", {
    Text = "Sell Below",
    Default = S.sellBelow,
    Min = 10,
    Max = 500,
    Rounding = 0,
    Suffix = "/s",
    Callback = function(v) S.sellBelow = tonumber(v) or 50; RX.savePrefs() end,
})
ui.sellKeepSlider = PetsBox:AddSlider("SellKeep", {
    Text = "Keep Free",
    Default = S.sellKeep,
    Min = 0,
    Max = 40,
    Rounding = 0,
    Callback = function(v) S.sellKeep = tonumber(v) or 8; RX.savePrefs() end,
})
UI.ButtonRow(PetsBox, {
    { Text = "Pen Best", Func = function() S.penBusy = 0; RX.petTick(true) end },
    { Text = "Sell One", Func = function() S.penBusy = 0; RX.petTick(true) end },
})

local PetsStatus = UI:StatusBox(PetsTab, "Right", "Status", "activity")
ui.petTiles = UI.Tiles(PetsStatus, {
    Columns = 3,
    Items = {
        { Key = "pets", Label = "Pets", Value = "0" },
        { Key = "slots", Label = "Pen", Value = "0" },
        { Key = "sold", Label = "Sold", Value = "0" },
    },
})
ui.peIncome = UI.Row(PetsStatus, { Label = "Income/s", Value = "—" })
ui.peBest = UI.Row(PetsStatus, { Label = "Best Out", Value = "—" })
ui.peWorst = UI.Row(PetsStatus, { Label = "Weakest Pen", Value = "—" })
ui.peActions = UI.Row(PetsStatus, { Label = "Pen Actions", Value = "0" })
ui.peMessage = UI.Row(PetsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== REWARDS TAB =====================
local RewardsTab = Window:AddTab("Rewards", "gift")
local ClaimBox = UI:ControlBox(RewardsTab, "Left", "Claims", "gift")
ui.autoClaimToggle = ClaimBox:AddToggle("AutoClaim", {
    Text = "Auto Claim All",
    Default = S.autoClaim,
    Callback = function(v) if S._applying then return end S.autoClaim = v == true; RX.savePrefs() end,
})
ui.autoMoltToggle = ClaimBox:AddToggle("AutoMolt", {
    Text = "Auto Grow Wings",
    Default = S.autoMolt,
    Callback = function(v) if S._applying then return end S.autoMolt = v == true; RX.savePrefs() end,
})
ui.autoGiftToggle = ClaimBox:AddToggle("AutoGift", {
    Text = "Auto Gift",
    Default = S.autoGift,
    Callback = function(v) if S._applying then return end S.autoGift = v == true; RX.savePrefs() end,
})
ui.autoIndexToggle = ClaimBox:AddToggle("AutoIndex", {
    Text = "Auto Index",
    Default = S.autoIndex,
    Callback = function(v) if S._applying then return end S.autoIndex = v == true; RX.savePrefs() end,
})
UI.ButtonRow(ClaimBox, {
    { Text = "Claim All", Func = function() S.claimBusy = 0; RX.claimTick(true) end },
    { Text = "Grow Wings", Func = function() S.moltBusy = 0; RX.moltTick(true) end },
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
    { Text = "Daily", Func = function() local ok, a, b = RX.invoke("ClaimDaily"); S.message = "daily: " .. tostring(a) .. (b and (" " .. tostring(b)) or "") end },
})

local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rTiles = UI.Tiles(RewardsStatus, {
    Columns = 3,
    Items = {
        { Key = "feathers", Label = "Feathers", Value = "0" },
        { Key = "molts", Label = "Molts", Value = "0" },
        { Key = "claims", Label = "Claims", Value = "0" },
    },
})
ui.rFreePet = UI.Row(RewardsStatus, { Label = "Free Pet", Value = "—" })
ui.rGift = UI.Row(RewardsStatus, { Label = "Gift", Value = "—" })
ui.rGiftReady = UI.Row(RewardsStatus, { Label = "Gift Ready", Value = "0" })
ui.rIndex = UI.Row(RewardsStatus, { Label = "Index Pets", Value = "0" })
ui.rIndexClaims = UI.Row(RewardsStatus, { Label = "Index Claims", Value = "0" })
ui.rMessage = UI.Row(RewardsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PLAYER TAB =====================
local PlayerTab = Window:AddTab("Player", "user")
local UtilBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
ui.antiAfkToggle = UtilBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v) if S._applying then return end S.antiAfk = v == true; RX.savePrefs() end,
})
UI.ButtonRow(UtilBox, {
    { Text = "Go to Nest", Func = function() local nest = RX.nestPos(); if nest then RX.tp(nest, 5); RX.notify("tp ninho") end end },
    { Text = "Go to Home Pad", Func = function()
        local M = RX.mod()
        local deck = M.Feathers and M.Feathers.NestPosition and M.Feathers.NestPosition()
        if deck then RX.tp(deck, 5) end
    end },
})
UI.ButtonRow(UtilBox, {
    { Text = "Fly Up", Func = function() local ch, root = RX.character(); if root then root.CFrame = root.CFrame + Vector3.new(0, 120, 0) end end },
    { Text = "Unstuck", Func = function() local nest = RX.nestPos(); if nest then RX.tp(nest, 8) end end },
})

local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Status", "activity")
ui.plState = UI.Row(PlayerStatus, { Label = "Flight", Right = "Badge", Value = "—", Tone = "Neutral" })
ui.plAltitude = UI.Row(PlayerStatus, { Label = "Altitude", Value = "—" })
ui.plStamina = UI.Row(PlayerStatus, { Label = "Stamina", Value = "—" })
ui.plStage = UI.Row(PlayerStatus, { Label = "Stage", Value = "—" })
ui.plTutorial = UI.Row(PlayerStatus, { Label = "Tutorial", Value = "—" })
ui.plMessage = UI.Row(PlayerStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== CONFIG TAB =====================
local ConfigTab = Window:AddTab("Config", "settings")
local ConfigBox = UI:ControlBox(ConfigTab, "Left", "Config", "settings")
UI.ButtonRow(ConfigBox, {
    { Text = "Save", Func = function() RX.savePrefs(); RX.notify("prefs saved") end },
    { Text = "Reload UI", Func = function()
        task.spawn(function()
            local src = nil
            local ok = pcall(function() src = readfile("FrutuosoHUB/games/grow_wings.lua") end)
            if ok and type(src) == "string" and #src > 1000 then
                local fn = loadstring(src, "=FrutuosoGrowWings")
                if fn then pcall(fn) end
            end
        end)
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Unload", Func = function()
        local st = P.PlayerGui:FindFirstChild("FrutuosoGrowWingsState")
        local c = st and st:FindFirstChild("FrutuosoGrowWingsControl")
        if c then pcall(function() c:Invoke("Unload") end) end
    end },
    { Text = "Rejoin", Func = function() RX.rejoin() end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Copy Script URL", Func = function()
        if type(setclipboard) == "function" then pcall(setclipboard, SCRIPT_URL) end
        RX.notify("url copied")
    end },
    { Text = "Save Prefs", Func = function() RX.savePrefs(); RX.notify("prefs saved") end },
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

--// ===================== LABELS =====================
RX.fmt = function(n)
    if type(n) ~= "number" then return tostring(n) end
    if UI.Fmt and UI.Fmt.Num then return UI.Fmt.Num(n) end
    return tostring(math.floor(n))
end

RX.topWildInfo = function()
    local count, top, topName = 0, 0, "—"
    for _, w in ipairs(RX.wilds()) do
        count = count + 1
        if w.order > top then top, topName = w.order, w.sp .. " (" .. w.r .. ")" end
    end
    return count, topName, top
end

RX.refreshLabels = function()
    local M = RX.mod()
    local cfg = M.Config
    local snap = RX.snapshot()
    local wildCount, topName, top = RX.topWildInfo()

    if ui.farmTiles then
        pcall(function() ui.farmTiles:Set("cash", RX.fmt(RX.money())) end)
        pcall(function() ui.farmTiles:Set("stage", tostring(P:GetAttribute("Stage") or 1)) end)
        pcall(function() ui.farmTiles:Set("wilds", tostring(wildCount)) end)
    end
    if ui.fPhase then
        local tone = "Neutral"
        if S.phase == "catching" or S.phase == "aiming" or S.phase == "magnet" then tone = "Success"
        elseif S.phase == "depositing" or S.phase == "resting" or S.phase == "cooldown" then tone = "Warning"
        elseif S.phase == "erro remote" or S.phase == "sem render" then tone = "Danger" end
        ui.fPhase:SetValue(tostring(S.phase), tone)
    end
    if ui.fTarget then ui.fTarget:SetValue(tostring(S.target or "—")) end
    if ui.fShots then ui.fShots:SetValue(tostring(S.shots or 0)) end
    if ui.fCaught then ui.fCaught:SetValue(tostring(S.caught or 0)) end
    if ui.fMisses then ui.fMisses:SetValue(tostring(S.misses or 0)) end
    if ui.fDeposits then ui.fDeposits:SetValue(tostring(S.deposits or 0)) end
    if ui.fCarrying then
        local c = tostring(P:GetAttribute("CarryingPetId") or "")
        ui.fCarrying:SetValue(c ~= "" and tostring(P:GetAttribute("CarryCount") or 1) or "no", c ~= "" and "Success" or "Neutral")
    end
    if ui.fMolt then
        if S.moltNeed then
            ui.fMolt:SetValue(string.format("%s/%s -> %s", RX.fmt(S.moltHave or 0), RX.fmt(S.moltNeed), tostring(S.moltNote or "")))
        else
            ui.fMolt:SetValue(tostring(S.moltNote or "max"))
        end
    end
    if ui.fCool then
        local left = math.max((S.coolUntil or 0) - os.clock(), 0)
        ui.fCool:SetValue(left > 0 and (tostring(math.ceil(left)) .. "s") or "livre")
    end
    if ui.fReach then
        local reach, y = RX.reachCap()
        ui.fReach:SetValue(string.format("Y %.0f (voce %.0f)", reach, y))
    end
    if ui.fRest then ui.fRest:SetValue(tostring(S.restPlace or "—")) end
    if ui.fSky then
        local sk = S.sky
        if sk then
            local sec = math.max(0, math.floor(sk.resetIn or 0))
            local txt = string.format("%dm %02ds", sec // 60, sec % 60)
            if sk.fog then txt = "FOG " .. tostring(math.floor(sk.fogLeft or 0)) .. "s" end
            if sk.soon and not sk.fog then txt = "soon " .. txt end
            ui.fSky:SetValue(txt)
        else
            ui.fSky:SetValue("—")
        end
    end
    if ui.fRadar then
        if S.radarTgt then
            ui.fRadar:SetValue(tostring(S.radarTgt))
        elseif (S.rareSky or 0) > 0 then
            ui.fRadar:SetValue("— (raros " .. tostring(S.rareSky) .. " · " .. tostring(S.rareReach or 0) .. " no alcance)")
        else
            ui.fRadar:SetValue("— (" .. tostring(S.radarWanted or 0) .. " na sky)")
        end
    end
    if ui.fFeathers then
        ui.fFeathers:SetValue("+" .. RX.fmt(S.feathersGot or 0) .. " · " .. tostring(S.featherN or 0) .. " no chao")
    end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.upTiles then
        local info = RX.upgradeInfo()
        pcall(function() ui.upTiles:Set("owned", tostring(S.treeOwned or 0)) end)
        pcall(function() ui.upTiles:Set("bought", tostring(S.treeBought or 0)) end)
        pcall(function() ui.upTiles:Set("training", tostring(info.Training and info.Training.level or 0)) end)
        pcall(function() ui.upTiles:Set("pens", tostring(info.Pens and info.Pens.level or 0)) end)
    end
    if ui.uNext then ui.uNext:SetValue(S.treeNext and tostring(S.treeNext.name) or "—") end
    if ui.uNextCost then ui.uNextCost:SetValue(S.treeNext and ("$" .. RX.fmt(S.treeNext.price)) or "—") end
    if ui.uTramp then
        local e = RX.upgradeInfo().Trampoline
        ui.uTramp:SetValue(e and e.cost and ("Lv " .. e.level .. " -> " .. (e.level + 1) .. " · $" .. RX.fmt(e.cost)) or "—")
    end
    if ui.uMessage then ui.uMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.petTiles then
        pcall(function() ui.petTiles:Set("pets", tostring(snap and snap.Pets and #snap.Pets or 0)) end)
        pcall(function() ui.petTiles:Set("slots", tostring(snap and snap.PenSlots or 0)) end)
        pcall(function() ui.petTiles:Set("sold", tostring(S.sold or 0)) end)
    end
    if ui.peIncome then ui.peIncome:SetValue("$" .. RX.fmt(tonumber(P:GetAttribute("IncomePerSec")) or 0)) end
    if ui.peBest then ui.peBest:SetValue(tostring(S.penBestOut or "—")) end
    if ui.peWorst then ui.peWorst:SetValue(tostring(S.penWorst or "—")) end
    if ui.peActions then ui.peActions:SetValue(tostring(S.penActions or 0)) end
    if ui.peMessage then ui.peMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.rTiles then
        pcall(function() ui.rTiles:Set("feathers", RX.fmt(tonumber(P:GetAttribute("Feathers")) or 0)) end)
        pcall(function() ui.rTiles:Set("molts", tostring(S.molts or 0)) end)
        pcall(function() ui.rTiles:Set("claims", tostring(S.claims or 0)) end)
    end
    if ui.rFreePet then ui.rFreePet:SetValue(tostring(P:GetAttribute("FreePet") or "—")) end
    if ui.rGift then
        local gifts = snap and snap.Gifts
        local claimed = gifts and gifts.Claimed or {}
        local n = 0
        for _ in pairs(claimed) do n = n + 1 end
        ui.rGift:SetValue(tostring(n) .. " claim(s)")
    end
    if ui.rGiftReady then ui.rGiftReady:SetValue(tostring(S.giftReady or 0)) end
    if ui.rIndex then ui.rIndex:SetValue(tostring(S.indexDisc or 0)) end
    if ui.rIndexClaims then ui.rIndexClaims:SetValue(tostring(S.indexClaims or 0)) end
    if ui.rMessage then ui.rMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.plState then
        local fs = tostring(P:GetAttribute("FlightState") or "—")
        ui.plState:SetValue(fs, fs == "Grounded" and "Neutral" or "Success")
        local ch = P.Character
        ui.plAltitude:SetValue(ch and string.format("%.0f", ch:GetPivot().Position.Y) or "—")
        local st = tonumber(P:GetAttribute("Stamina")) or 0
        local mx = math.max(tonumber(P:GetAttribute("MaxStamina")) or 1, 1)
        ui.plStamina:SetValue(string.format("%d%%", math.floor(st / mx * 100)))
        ui.plStage:SetValue(tostring(P:GetAttribute("Stage") or 1))
        ui.plTutorial:SetValue(tostring(P:GetAttribute("Tutorial") or 0))
        ui.plMessage:SetValue(S.message ~= "" and S.message or "—")
    end
end

--// ===================== CONTROLE HEADLESS =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoGrowWingsState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoGrowWingsControl"
control.Parent = stateGui
getgenv().__FrutuosoGrowWingsControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    S.autoCatch = false
    S.autoDeposit = false
    S.autoMolt = false
    S.autoPen = false
    S.autoSell = false
    S.autoClaim = false
    S.autoTraining = false
    S.autoPens = false
    S.autoTramp = false
    pcall(function() UI:Destroy() end)
    if rawget(getgenv(), "__FrutuosoGrowWingsControl") == control then getgenv().__FrutuosoGrowWingsControl = nil end
    if rawget(getgenv(), "__frutuosoGrowWingsDebug") then getgenv().__frutuosoGrowWingsDebug = nil end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local snap = RX.snapshot()
    local cfg = RX.mod().Config
    local g = cfg and cfg.CatchGuard
    local wildCount, topName, top = RX.topWildInfo()
    local info = RX.upgradeInfo()
    return {
        ok = true,
        alive = S.alive,
        autoCatch = S.autoCatch,
        autoDeposit = S.autoDeposit,
        teleport = S.teleport,
        autoMolt = S.autoMolt,
        autoTraining = S.autoTraining,
        autoPens = S.autoPens,
        autoTramp = S.autoTramp,
        autoPen = S.autoPen,
        autoSell = S.autoSell,
        autoTree = S.autoTree,
        autoGift = S.autoGift,
        autoIndex = S.autoIndex,
        sellKeep = S.sellKeep,
        treeBought = S.treeBought or 0,
        treeOwned = S.treeOwned or 0,
        treeNext = S.treeNext,
        gifts = S.gifts or 0,
        indexClaims = S.indexClaims or 0,
        giftReady = S.giftReady or 0,
        indexReady = S.indexReady or 0,
        indexDisc = S.indexDisc or 0,
        autoClaim = S.autoClaim,
        antiAfk = S.antiAfk,
        rarities = S.rarities,
        rarityText = RX.rarityText(),
        autoFeather = S.autoFeather,
        featherMode = S.featherMode,
        featherDist = S.featherDist,
        allowRare = S.allowRare,
        allowHighClimb = S.allowHighClimb,
        climbMaxY = RX.CLIMB_MAX_Y,
        rareReadyIn = math.max(0, (S.rareUntil or 0) - os.clock()),
        featherN = S.featherN or 0,
        feathersGot = S.feathersGot or 0,
        wantAbove = S.wantAbove == true,
        wantCount = S.wantCount or 0,
        skyFog = S.skyFog == true,
        skyEta = S.skyEta or 0,
        radarTgt = S.radarTgt,
        radarWanted = S.radarWanted or 0,
        rareSky = S.rareSky or 0,
        rareReach = S.rareReach or 0,
        maxTargetY = RX.maxTargetY(),
        delay = S.delay,
        sellBelow = S.sellBelow,
        sellMax = S.sellMax,
        phase = S.phase,
        message = S.message,
        target = S.target,
        shots = S.shots,
        caught = S.caught,
        misses = S.misses,
        deposits = S.deposits,
        upgrades = S.upgrades,
        sold = S.sold,
        penActions = S.penActions,
        molts = S.molts,
        claims = S.claims,
        resting = S.resting,
        staminaRatio = S.staminaRatio,
        maxAlt = S.maxAlt,
        autoClimb = S.autoClimb,
        anchorY = S.anchorY,
        cooldown = S.cooldown,
        coolUntil = S.coolUntil,
        renders = S.renders or 0,
        money = RX.money(),
        feathers = tonumber(P:GetAttribute("Feathers")) or 0,
        stage = tonumber(P:GetAttribute("Stage")) or 1,
        growth = tonumber(P:GetAttribute("Growth")) or 0,
        incomePerSec = tonumber(P:GetAttribute("IncomePerSec")) or 0,
        carrying = tostring(P:GetAttribute("CarryingPetId") or ""),
        flightState = tostring(P:GetAttribute("FlightState") or ""),
        grounded = tostring(P:GetAttribute("FlightState")) == "Grounded",
        pets = snap and snap.Pets and #snap.Pets or 0,
        penSlots = snap and snap.PenSlots or 0,
        wilds = wildCount,
        topWild = topName,
        safeOrder = RX.safeOrder(),
        reach = (RX.reachCap()),
        restPlace = S.restPlace,
        guard = g and { minRarity = g.MinRarity, pad = g.Pad, strikes = g.KickStrikes } or nil,
        trainingLevel = info.Training and info.Training.level,
        pensLevel = info.Pens and info.Pens.level,
        trampLevel = info.Trampoline and info.Trampoline.level,
        hasConfig = cfg ~= nil,
        hasUtil = RX.mod().Util ~= nil,
        hasStore = RX.mod().Store ~= nil,
        hasFeathers = RX.mod().Feathers ~= nil,
    }
end

local function setToggle(field, key, value)
    S[field] = value == true
    if key and ui[key] then
        S._applying = true
        pcall(function() ui[key]:SetValue(value == true) end)
        S._applying = false
    end
    RX.savePrefs()
end

control.OnInvoke = function(cmd, arg)
    local ok, res = pcall(function()
        if cmd == "Status" then
            return RX.statusTable()
        elseif cmd == "Start" then
            setToggle("autoCatch", "autoCatchToggle", true)
            setToggle("autoDeposit", "autoDepositToggle", true)
            S.busyUntil = 0
            S.aimId = nil
            return { ok = true }
        elseif cmd == "Stop" then
            setToggle("autoCatch", "autoCatchToggle", false)
            S.aimId = nil
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoCatch" then setToggle("autoCatch", "autoCatchToggle", v)
                    elseif k == "autoDeposit" then setToggle("autoDeposit", "autoDepositToggle", v)
                    elseif k == "autoFixRender" then setToggle("autoFixRender", "fixRenderToggle", v)
                    elseif k == "autoClimb" then setToggle("autoClimb", "autoClimbToggle", v)
                    elseif k == "maxAlt" then S.maxAlt = math.clamp(tonumber(v) or 3600, 100, 4000)
                        S._maxTargetAt = 0; S._chainAt = 0
                        if ui.maxAltSlider then pcall(function() ui.maxAltSlider:SetValue(S.maxAlt) end) end
                    elseif k == "cooldown" then S.cooldown = math.clamp(tonumber(v) or 45, 10, 120)
                        if ui.coolSlider then pcall(function() ui.coolSlider:SetValue(S.cooldown) end) end
                    elseif k == "teleport" then setToggle("teleport", "teleportToggle", v)
                    elseif k == "autoMolt" then setToggle("autoMolt", "autoMoltToggle", v)
                    elseif k == "autoTraining" then setToggle("autoTraining", "autoTrainingToggle", v)
                    elseif k == "autoPens" then setToggle("autoPens", "autoPensToggle", v)
                    elseif k == "autoTramp" then setToggle("autoTramp", "autoTrampToggle", v)
                    elseif k == "autoPen" then setToggle("autoPen", "autoPenToggle", v)
                    elseif k == "autoSell" then setToggle("autoSell", "autoSellToggle", v)
                    elseif k == "autoTree" then setToggle("autoTree", "autoTreeToggle", v)
                    elseif k == "autoGift" then setToggle("autoGift", "autoGiftToggle", v)
                    elseif k == "autoIndex" then setToggle("autoIndex", "autoIndexToggle", v)
                    elseif k == "sellKeep" then S.sellKeep = math.clamp(tonumber(v) or 8, 0, 40)
                        if ui.sellKeepSlider then pcall(function() ui.sellKeepSlider:SetValue(S.sellKeep) end) end
                    elseif k == "autoClaim" then setToggle("autoClaim", "autoClaimToggle", v)
                    elseif k == "antiAfk" then setToggle("antiAfk", "antiAfkToggle", v)
                    elseif k == "delay" then S.delay = math.clamp(tonumber(v) or 0.35, 0.2, 1.5)
                        if ui.delaySlider then pcall(function() ui.delaySlider:SetValue(S.delay) end) end
                    elseif k == "sellBelow" then S.sellBelow = math.clamp(tonumber(v) or 50, 10, 500)
                        if ui.sellBelowSlider then pcall(function() ui.sellBelowSlider:SetValue(S.sellBelow) end) end
                    elseif k == "autoFeather" then setToggle("autoFeather", "autoFeatherToggle", v)
                    elseif k == "allowRare" then setToggle("allowRare", "allowRareToggle", v)
                    elseif k == "allowHighClimb" then setToggle("allowHighClimb", "allowHighClimbToggle", v)
                    elseif k == "featherMode" then
                        S.featherMode = tostring(v) == "Teleport" and "Teleport" or "Walk"
                        if ui.featherModeDropdown then pcall(function() ui.featherModeDropdown:SetValue(S.featherMode) end) end
                    elseif k == "rarities" or k == "rarity" then
                        local nv = RX.normRarities(v)
                        S.rarities = nv
                        if ui.rarityDropdown then
                            S._applying = true
                            pcall(function() ui.rarityDropdown:SetValue(nv) end)
                            S._applying = false
                        end
                    elseif k == "sellMax" then
                        S.sellMax = tostring(v)
                        if ui.sellMaxDropdown then pcall(function() ui.sellMaxDropdown:SetValue(S.sellMax) end) end
                    end
                end
            end
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "catch" then S.busyUntil = 0; S.planId = nil; S.coolUntil = 0; return { ok = true } end
            if action == "gonest" then local nest = RX.nestPos(); if nest then RX.tp(nest, 5) end; return { ok = true } end
            if action == "molt" then S.moltBusy = 0; RX.moltTick(true); return { ok = true } end
            if action == "upgrade" then S.upgBusy = 0; RX.upgradeTick(true); return { ok = true } end
            if action == "upgradetraining" then S.upgBusy = 0; RX.forceUpgrade("Training"); return { ok = true } end
            if action == "upgradepens" then S.upgBusy = 0; RX.forceUpgrade("Pens"); return { ok = true } end
            if action == "upgradetramp" then S.upgBusy = 0; RX.forceUpgrade("Trampoline"); return { ok = true } end
            if action == "pen" then S.penBusy = 0; RX.petTick(true); return { ok = true } end
            if action == "claims" then S.claimBusy = 0; RX.claimTick(true); return { ok = true } end
            if action == "rejoin" then RX.rejoin(); return { ok = true } end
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
setToggle("autoCatch", "autoCatchToggle", S.autoCatch)
setToggle("autoFixRender", "fixRenderToggle", S.autoFixRender)
setToggle("autoClimb", "autoClimbToggle", S.autoClimb)
setToggle("autoDeposit", "autoDepositToggle", S.autoDeposit)
setToggle("teleport", "teleportToggle", S.teleport)
setToggle("autoFeather", "autoFeatherToggle", S.autoFeather)
setToggle("allowRare", "allowRareToggle", S.allowRare)
setToggle("allowHighClimb", "allowHighClimbToggle", S.allowHighClimb)
setToggle("autoMolt", "autoMoltToggle", S.autoMolt)
setToggle("autoTraining", "autoTrainingToggle", S.autoTraining)
setToggle("autoPens", "autoPensToggle", S.autoPens)
setToggle("autoTramp", "autoTrampToggle", S.autoTramp)
setToggle("autoPen", "autoPenToggle", S.autoPen)
setToggle("autoSell", "autoSellToggle", S.autoSell)
setToggle("autoClaim", "autoClaimToggle", S.autoClaim)
setToggle("antiAfk", "antiAfkToggle", S.antiAfk)
pcall(function()
    if ui.rarityDropdown then
        S._applying = true
        pcall(function() ui.rarityDropdown:SetValue(RX.normRarities(S.rarities)) end)
        S._applying = false
    end
    if ui.delaySlider then ui.delaySlider:SetValue(S.delay) end
    if ui.coolSlider then ui.coolSlider:SetValue(S.cooldown) end
    if ui.maxAltSlider then ui.maxAltSlider:SetValue(S.maxAlt) end
    if ui.sellMaxDropdown then ui.sellMaxDropdown:SetValue(S.sellMax) end
    if ui.sellBelowSlider then ui.sellBelowSlider:SetValue(S.sellBelow) end
    if ui.sellKeepSlider then ui.sellKeepSlider:SetValue(S.sellKeep) end
    if ui.featherModeDropdown then ui.featherModeDropdown:SetValue(S.featherMode) end
end)

getgenv().__frutuosoGrowWingsDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

-- pastas GWClientPets antigas ficam como fantasmas (bichos parados): nao mexa nelas

S.booted = true
RX.savePrefs()
pcall(RX.refreshLabels)

--// ===================== LOOPS =====================
-- Loop principal: auto catch + entrega no ninho
task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.catchStep)
        if not okC then S.loopErr = "catch: " .. tostring(errC) end
        task.wait(0.06)
    end
end)

-- Loop de economia: upgrades, pets, claims, molt, anti afk
task.spawn(function()
    while S.alive do
        pcall(RX.skyTick)
        pcall(RX.moltTick)
        pcall(RX.upgradeTick)
        pcall(RX.treeTick)
        pcall(RX.petTick)
        pcall(RX.claimTick)
        pcall(RX.giftTick)
        pcall(RX.indexTick)
        pcall(RX.antiAfkTick)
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

print("[Frutuoso HUB] Grow Wings! loaded (" .. tostring(game.PlaceId) .. ")")
