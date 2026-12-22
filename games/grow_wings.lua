-- [[ Frutuoso HUB - Grow Wings! ]]
-- Script oficial do Grow Wings! (place 135213262003668) para o Frutuoso HUB.
-- Carregado pelo Dispatcher depois da key. Usa a Library do Frutuoso HUB.
-- Abas: Farm (auto catch) - Upgrades - Pets - Rewards - Player - Config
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
--   * Claims: ClaimDaily, ClaimGift, SkyTree, EventPrompt("Claim"), FreePet("Check"/"Claim"),
--     IndexClaim, RedeemCode(code) - todos RemoteFunction.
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
local LIB_URL = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua"
local librarySource
do
    local okGet, fetched = pcall(function() return game:HttpGet(LIB_URL .. "?t=" .. os.time()) end)
    if okGet and type(fetched) == "string" and #fetched > 10000 and not fetched:find("^404") then
        librarySource = fetched
    elseif typeof(readfile) == "function" then
        local okRead, localSource = pcall(function() return readfile("FrutuosoHUB/Library.lua") end)
        if okRead and type(localSource) == "string" and #localSource > 1000 then librarySource = localSource end
    end
    assert(librarySource, "[Frutuoso HUB] failed to load the Library")
end
local libFn, libErr = loadstring(librarySource, "=FrutuosoHUB")
assert(libFn, "Failed to compile Frutuoso HUB: " .. tostring(libErr))
local Library = libFn()
assert(Library and Library.CreateWindow, "Frutuoso HUB did not load")

local UIKIT_URL = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/UIKit.luau"
local function loadUIKit()
    local source
    local okGet, fetched = pcall(function() return game:HttpGet(UIKIT_URL .. "?t=" .. os.time()) end)
    if okGet and type(fetched) == "string" and #fetched > 1000 and not fetched:find("^404") then
        source = fetched
    elseif typeof(readfile) == "function" then
        local okRead, localSource = pcall(function() return readfile("FrutuosoHUB/UIKit.luau") end)
        if okRead and type(localSource) == "string" and #localSource > 1000 then source = localSource end
    end
    assert(source, "FrutuosoUIKit: could not load UIKit.luau")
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
    autoTraining = true,
    autoPens = true,
    autoTramp = false,
    autoPen = true,
    autoSell = false,
    autoClaim = true,
    antiAfk = true,
    targetMode = "Rarity",
    rarity = "Any",
    delay = 0.35,
    maxAlt = 3000,
    cooldown = 30,
    autoFixRender = true,
    autoClimb = true,
    sellBelow = 50,
    sellMax = "Common",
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
    "autoTramp", "autoPen", "autoSell", "autoClaim", "antiAfk", "targetMode",
    "rarity", "delay", "maxAlt", "cooldown", "autoFixRender", "autoClimb", "sellBelow", "sellMax",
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
RX.activeBox = function()
    -- Pode existir mais de uma pasta GWClientPets (quando o render e reiniciado pelo script).
    -- A pasta ativa e a que o PetRender esta atualizando: tem ProbeAllMs ou os modelos se movem.
    local folders = {}
    for _, box in ipairs(workspace:GetChildren()) do
        if box.Name == "GWClientPets" then folders[#folders + 1] = box end
    end
    if #folders == 0 then return nil end
    if #folders == 1 then S._active = folders[1] return folders[1] end
    for _, box in ipairs(folders) do
        if box:GetAttribute("ProbeAllMs") ~= nil then S._active = box return box end
    end
    if S._active and S._active.Parent == workspace then return S._active end
    -- escolhe pela movimentacao dos bichos
    local samples = {}
    for _, box in ipairs(folders) do
        local sample
        for _, m in ipairs(box:GetChildren()) do
            if m.Name:sub(1, 1) == "w" then sample = m break end
        end
        samples[box] = sample and sample:GetPivot().Position
    end
    task.wait(0.12)
    for _, box in ipairs(folders) do
        local sample
        for _, m in ipairs(box:GetChildren()) do
            if m.Name:sub(1, 1) == "w" then sample = m break end
        end
        if sample and samples[box] and (sample:GetPivot().Position - samples[box]).Magnitude > 0.05 then
            S._active = box
            return box
        end
    end
    S._active = folders[1]
    return folders[1]
end

RX.wilds = function()
    local out, seen = {}, {}
    local box = RX.activeBox()
    if not box then return out end
    for _, m in ipairs(box:GetChildren()) do
        if m.Name:sub(1, 1) == "w" and not seen[m.Name] then
            local sp = m:GetAttribute("Species")
            if sp then
                local order, rar = RX.rarityOf(sp)
                local okp, pos = pcall(function() return m:GetPivot().Position end)
                if okp and typeof(pos) == "Vector3" then
                    seen[m.Name] = true
                    out[#out + 1] = { id = m.Name, sp = sp, r = rar, order = order, pos = pos, model = m }
                end
            end
        end
    end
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

-- Proxima ilha (Rest) acima da ancora que ainda da para alcancar sem estourar a stamina.
RX.nextHop = function()
    local reach = RX.reachCap(150)
    local ch, root = RX.character()
    local pp = root and root.Position or Vector3.zero
    local anchor = tonumber(S.anchorY) or 0
    local best, bestScore
    for _, e in ipairs(RX.islandSpots()) do
        if e.name ~= "TheRoost" and e.name ~= "ChristmasIsland" then
            local y = e.spot.Y
            if y > anchor + 25 and y <= math.min(reach, RX.HOP_MAX_Y) then
                local d = Vector3.new(e.spot.X - pp.X, 0, e.spot.Z - pp.Z).Magnitude
                local score = -y + d * 0.25
                if not bestScore or score < bestScore then best, bestScore = e, score end
            end
        end
    end
    return best
end

-- Bichos acima de ~520 studs ficam rapidos demais (corrente de vento) e o ima falha; acima
-- disso tambem comeca a custar stamina demais. Entao o alvo e limitado por altura.
RX.TARGET_MAX_Y = 520
RX.HOP_MAX_Y = 340

RX.wildAllowed = function(w, reach)
    if w.order > RX.safeOrder() then return false end
    if S.rarity ~= "Any" and w.r ~= S.rarity then return false end
    if w.pos.Y > math.min(reach, RX.TARGET_MAX_Y) then return false end
    return true
end

-- Ilhas do ceu (SurfaceType=Rest): pousar nelas recupera stamina. Ponto de pouso = maior peca "Top".
RX.islandSpots = function()
    local out = {}
    local w = workspace:FindFirstChild("GrowWingsWorld")
    local isl = w and w:FindFirstChild("Islands")
    if not isl then return out end
    S.islandCache = S.islandCache or {}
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
                    spot = Vector3.new(mp.X, mp.Y + 8, mp.Z)
                end
                S.islandCache[m] = spot
            end
            out[#out + 1] = { name = m.Name, spot = spot, tier = tonumber(m:GetAttribute("Tier")) or 0 }
        end
    end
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

RX.pickWild = function()
    local list = RX.wilds()
    local now = os.clock()
    local ch, root = RX.character()
    if not root then return nil end
    local pp = root.Position
    local reach = RX.reachCap()
    local best, bestScore
    for _, w in ipairs(list) do
        if RX.wildAllowed(w, reach) and (S.missUntil[w.id] or 0) <= now then
            local d = (w.pos - pp).Magnitude
            if S.teleport or d <= 30 then
                local score = d
                if S.targetMode == "Rarity" then score = -w.order * 100000 + d end
                if not bestScore or score < bestScore then
                    best, bestScore = w, score
                end
            end
        end
    end
    return best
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
    if S.resting then
        S.phase = "resting"
        -- stamina positiva => pousa numa ilha do ceu (perto, mesmo tier); negativa/exhausted => ninho
        local spot = nil
        if stamina > 0 and fc ~= "Exhausted" then
            spot = RX.restSpot()
        end
        if spot then
            if S.restTarget ~= spot.name then
                S.restTarget = spot.name
                RX.tp(spot.spot, 0)
                S.lastRestTp = now
            elseif (root.Position - spot.spot).Magnitude > 10 or now - (S.lastRestTp or 0) > 0.9 then
                RX.tp(spot.spot, 0)
                S.lastRestTp = now
            end
            S.restPlace = spot.name
        else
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
        if fc == "Grounded" and ratio >= 0.35 then
            S.resting = false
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
                local M = RX.mod()
                local pr = M.PetRender
                if pr == nil then
                    local cl = RX.gw() and RX.gw():FindFirstChild("Client")
                    local m = cl and cl:FindFirstChild("PetRender")
                    if m then local ok, res = pcall(require, m) if ok then M.PetRender = res pr = res end end
                end
                if pr and pr.Start then
                    pcall(pr.Start)
                    S.renders = (S.renders or 0) + 1
                    S.noRenderSince = 0
                    S.message = "render restaurado #" .. tostring(S.renders)
                end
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

    -- 4) escolhe alvo e gruda nele
    local w = RX.pickWild()
    if not w then
        -- raridade escolhida nao apareceu no alcance: sobe para a proxima ilha (Rest) alcancavel
        if S.rarity ~= "Any" and S.autoClimb and ratio > 0.5 and fc == "Grounded" and now >= (S.hopBusy or 0) then
            local hop = RX.nextHop()
            if hop then
                RX.tp(hop.spot, 0)
                S.hopBusy = now + 1.2
                S.busyUntil = now + 1.2
                S.phase = "subindo"
                S.restPlace = hop.name
                S.message = "subindo para " .. hop.name
                return
            end
        end
        if S.rarity ~= "Any" then S.phase = "sem " .. S.rarity else S.phase = "sem bicho" end
        S.target = "—"
        S.busyUntil = now + 0.2
        return
    end
    S.target = tostring(w.sp) .. " · " .. tostring(w.r) .. " · " .. tostring(w.id)
    S.planName = S.target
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
    local worstPen, worstInc, bestOut, bestInc, sellCand, sellInc
    local sellLim = RX.rarityOrder(S.sellMax) or 1
    local sellBelow = tonumber(S.sellBelow) or 50
    for _, p in ipairs(snap.Pets) do
        local inc = RX.incomeOf(p)
        local order = RX.rarityOf(p.S)
        if inPen[p.Id] then
            if not worstInc or inc < worstInc then worstPen, worstInc = p, inc end
        else
            if not bestInc or inc > bestInc then bestOut, bestInc = p, inc end
            if order <= sellLim and inc < sellBelow then
                if not sellInc or inc < sellInc then sellCand, sellInc = p, inc end
            end
        end
    end
    S.penWorst = worstPen and (tostring(worstPen.S) .. " $" .. RX.fmt(worstInc)) or nil
    local cap = tonumber(snap.InventoryCap) or 200
    if #snap.Pets >= cap - 5 and not S.autoSell and not S._capWarn then
        S._capWarn = true
        S.message = "inventario cheio (" .. tostring(#snap.Pets) .. "/" .. tostring(cap) .. "): ative Auto Sell"
    elseif #snap.Pets < cap - 15 then
        S._capWarn = false
    end
    S.penBestOut = bestOut and (tostring(bestOut.S) .. " $" .. RX.fmt(bestInc)) or nil
    S.penBestInc = worstInc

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
        local ok, a, b = RX.invoke("PetAction", "Sell", sellCand.Id)
        S.penBusy = now + 1.0
        if ok and a == true then
            S.sold = (S.sold or 0) + 1
            S.message = "vendeu " .. tostring(sellCand.S) .. " " .. tostring(b or "")
        else
            S.message = "venda recusada: " .. tostring(b)
        end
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
    one("ClaimGift")
    one("SkyTree")
    one("EventPrompt", "Claim")
    local okc, has = RX.invoke("FreePet", "Check")
    if okc and has == true then one("FreePet", "Claim") end
    one("IndexClaim")
    if #got > 0 then
        S.message = "claims: " .. table.concat(got, ", ")
    elseif force then
        S.message = "nada para resgatar"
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
Window:SetVersion("v0.2")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Grow Wings!",
    Creator = "Scute Studios",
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
ui.targetDropdown = CatchBox:AddDropdown("TargetMode", {
    Text = "Target",
    Values = { "Rarity", "Near" },
    Default = S.targetMode,
    Multi = false,
    Callback = function(v) S.targetMode = tostring(v); RX.savePrefs() end,
})
ui.rarityDropdown = CatchBox:AddDropdown("Rarity", {
    Text = "Rarity",
    Values = { "Any", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" },
    Default = S.rarity,
    Multi = false,
    Callback = function(v) S.rarity = tostring(v); RX.savePrefs() end,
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
    Max = 3000,
    Rounding = 0,
    Callback = function(v) S.maxAlt = tonumber(v) or 3000; RX.savePrefs() end,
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
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== UPGRADES TAB =====================
local UpTab = Window:AddTab("Upgrades", "arrow-up-circle")
local UpBox = UI:ControlBox(UpTab, "Left", "Upgrades", "arrow-up-circle")
ui.autoTrainingToggle = UpBox:AddToggle("AutoTraining", {
    Text = "Auto Upgrade Training",
    Default = S.autoTraining,
    Callback = function(v) if S._applying then return end S.autoTraining = v == true; RX.savePrefs() end,
})
ui.autoPensToggle = UpBox:AddToggle("AutoPens", {
    Text = "Auto Upgrade Pens",
    Default = S.autoPens,
    Callback = function(v) if S._applying then return end S.autoPens = v == true; RX.savePrefs() end,
})
ui.autoTrampToggle = UpBox:AddToggle("AutoTrampoline", {
    Text = "Auto Upgrade Trampoline",
    Default = S.autoTramp,
    Callback = function(v) if S._applying then return end S.autoTramp = v == true; RX.savePrefs() end,
})
UI.ButtonRow(UpBox, {
    { Text = "Buy Training", Func = function() S.upgBusy = 0; S._forceKind = "Training"; RX.forceUpgrade("Training") end },
    { Text = "Buy Pens", Func = function() S.upgBusy = 0; RX.forceUpgrade("Pens") end },
})
UI.ButtonRow(UpBox, {
    { Text = "Buy Trampoline", Func = function() S.upgBusy = 0; RX.forceUpgrade("Trampoline") end },
    { Text = "Buy Any", Func = function() S.upgBusy = 0; RX.upgradeTick(true) end },
})

local UpStatus = UI:StatusBox(UpTab, "Right", "Status", "activity")
ui.upTiles = UI.Tiles(UpStatus, {
    Columns = 4,
    Items = {
        { Key = "bought", Label = "Bought", Value = "0" },
        { Key = "training", Label = "Training", Value = "0" },
        { Key = "pens", Label = "Pens", Value = "0" },
        { Key = "tramp", Label = "Tramp", Value = "0" },
    },
})
ui.uTraining = UI.Row(UpStatus, { Label = "Next Training", Value = "—" })
ui.uPens = UI.Row(UpStatus, { Label = "Next Pens", Value = "—" })
ui.uTramp = UI.Row(UpStatus, { Label = "Next Trampoline", Value = "—" })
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
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.upTiles then
        local info = RX.upgradeInfo()
        pcall(function() ui.upTiles:Set("bought", tostring(S.upgrades or 0)) end)
        pcall(function() ui.upTiles:Set("training", tostring(info.Training and info.Training.level or 0)) end)
        pcall(function() ui.upTiles:Set("pens", tostring(info.Pens and info.Pens.level or 0)) end)
        pcall(function() ui.upTiles:Set("tramp", tostring(info.Trampoline and info.Trampoline.level or 0)) end)
    end
    if ui.uTraining then
        local e = RX.upgradeInfo().Training
        ui.uTraining:SetValue(e and e.cost and ("Lv " .. e.level .. " -> " .. (e.level + 1) .. " · $" .. RX.fmt(e.cost)) or "—")
    end
    if ui.uPens then
        local e = RX.upgradeInfo().Pens
        ui.uPens:SetValue(e and e.cost and ("Lv " .. e.level .. " -> " .. (e.level + 1) .. " · $" .. RX.fmt(e.cost)) or "—")
    end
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
        autoClaim = S.autoClaim,
        antiAfk = S.antiAfk,
        targetMode = S.targetMode,
        rarity = S.rarity,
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
                    elseif k == "maxAlt" then S.maxAlt = math.clamp(tonumber(v) or 3000, 100, 3000)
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
                    elseif k == "autoClaim" then setToggle("autoClaim", "autoClaimToggle", v)
                    elseif k == "antiAfk" then setToggle("antiAfk", "antiAfkToggle", v)
                    elseif k == "delay" then S.delay = math.clamp(tonumber(v) or 0.35, 0.2, 1.5)
                        if ui.delaySlider then pcall(function() ui.delaySlider:SetValue(S.delay) end) end
                    elseif k == "sellBelow" then S.sellBelow = math.clamp(tonumber(v) or 50, 10, 500)
                        if ui.sellBelowSlider then pcall(function() ui.sellBelowSlider:SetValue(S.sellBelow) end) end
                    elseif k == "targetMode" then
                        S.targetMode = tostring(v) == "Near" and "Near" or "Rarity"
                        if ui.targetDropdown then pcall(function() ui.targetDropdown:SetValue(S.targetMode) end) end
                    elseif k == "rarity" then
                        S.rarity = tostring(v)
                        if ui.rarityDropdown then pcall(function() ui.rarityDropdown:SetValue(S.rarity) end) end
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
setToggle("autoMolt", "autoMoltToggle", S.autoMolt)
setToggle("autoTraining", "autoTrainingToggle", S.autoTraining)
setToggle("autoPens", "autoPensToggle", S.autoPens)
setToggle("autoTramp", "autoTrampToggle", S.autoTramp)
setToggle("autoPen", "autoPenToggle", S.autoPen)
setToggle("autoSell", "autoSellToggle", S.autoSell)
setToggle("autoClaim", "autoClaimToggle", S.autoClaim)
setToggle("antiAfk", "antiAfkToggle", S.antiAfk)
pcall(function()
    if ui.targetDropdown then ui.targetDropdown:SetValue(S.targetMode) end
    if ui.rarityDropdown then ui.rarityDropdown:SetValue(S.rarity) end
    if ui.delaySlider then ui.delaySlider:SetValue(S.delay) end
    if ui.coolSlider then ui.coolSlider:SetValue(S.cooldown) end
    if ui.maxAltSlider then ui.maxAltSlider:SetValue(S.maxAlt) end
    if ui.sellMaxDropdown then ui.sellMaxDropdown:SetValue(S.sellMax) end
    if ui.sellBelowSlider then ui.sellBelowSlider:SetValue(S.sellBelow) end
end)

getgenv().__frutuosoGrowWingsDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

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
        pcall(RX.moltTick)
        pcall(RX.upgradeTick)
        pcall(RX.petTick)
        pcall(RX.claimTick)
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
