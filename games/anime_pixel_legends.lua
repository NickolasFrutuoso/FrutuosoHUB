-- [[ Frutuoso HUB - Anime Pixel Legends ]]
-- Script oficial do Anime Pixel Legends (place 127888232241302) para o Frutuoso HUB.
-- Carregado pelo Dispatcher depois da key. Usa a Library do Frutuoso HUB.
-- Abas: Farm (auto story) - Summon (auto roll) - Rewards (daily/offline/codes) - Player - Config
-- Controle headless: ScreenGui FrutuosoAnimePixelState > BindableFunction FrutuosoAnimePixelControl
--   Status - Configure - Start - Stop - Fire - Unload
--
-- Mecanica confirmada ao vivo (placeVersion 917):
--   * Remotes em ReplicatedStorage.Remotes (RemoteEvent / RemoteFunction).
--   * Dados do jogador: require(ReplicatedStorage.Client.PlayerData).Get():
--       gems, level, xp, story (estrelas por fase, 1..65), storyHard, storyNight, storyAbyss,
--       storyAuto, auto, speed, pity, owned, rolls, best.
--   * Historia: Story:InvokeServer("start", fase, dificuldade) -> {ok=true} ou {ok=false, msg="BEAT 1-3 ON NORMAL TO OPEN 1-4"}.
--     "retry" e "leave" tambem existem. O servidor roda a luta em tempo real (waves) e manda eventos
--     no RemoteEvent Battle: "state", "wave", "attack", "hit", "die", "xp", "drop", ..., e no fim
--     "storyend" com {win, stage, diff, gems, stars, drops, ...}.
--   * Auto do proprio jogo: Setting:FireServer("storyAuto", true | "repeat" | false)
--     ("storyAuto" = mapa apos mapa ate perder; "repeat" = repete a mesma fase).
--     Setting:FireServer("speed", n) com n <= Defs.MaxSpeed(dados) (normalmente 2).
--     Setting:FireServer("auto", bool) = auto summon do banner.
--     Setting:FireServer("raidAuto", bool).
--   * Roll: Roll:InvokeServer(qtd, bannerId?, free?, featured?, extra?) ->
--       {ok=true, results={{key, stars, evo, new, dupe}, ...}} ou {ok=false, msg="Summoning too fast - wait a second"}.
--     Custo: Defs.RollCost = 100 gemas (1x), Defs.Roll10Cost = 1000 (10x). Cooldown medido ~1.4 s entre rolls.
--     Raridade de cada unidade: Defs.RarityOf(key) -> tabela {name="Mythic", stars=6, ...}
--     (Rare 79.98%, Epic 15%, Legendary 5%, Mythic 0.02%).
--   * Coletas: Claim:InvokeServer("daily") , ("offline") , ("milestone", id).
--     Code:InvokeServer(codigo) -> {ok=false, msg="That code doesn't exist"} quando invalido.
--   * Fases: Story.Next(tabelaDeEstrelas) = primeira fase liberada com 0 estrelas;
--     Story.DiffUnlocked(dados, diff) = trava de dificuldade; Story.Count = 65; Story.Diffs 1..4.
--
-- Notas de seguranca: nao existe anti-cheat de teleporte conhecido neste jogo; o script so usa os
-- remotes oficiais (nada de escrever gemas/niveis). O auto roll respeita uma reserva minima de gemas.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local P = Players.LocalPlayer

local PLACE_ID = 127888232241302
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/anime_pixel_legends.lua"

--// ===================== CLEANUP DA INSTANCIA ANTERIOR =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoAnimePixelState")
        if state then
            local c = state:FindFirstChild("FrutuosoAnimePixelControl")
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
    -- Farm
    autoStory = true,
    storyMode = "Next",
    difficulty = 1,
    stage = 1,
    autoSpeed = true,
    autoDrop = true,
    target = "—",
    phase = "idle",
    message = "",
    inBattle = false,
    battleAt = 0,
    battleStage = 0,
    battleDiff = 0,
    started = 0,
    battles = 0,
    wins = 0,
    losses = 0,
    lossStreak = 0,
    lastDrop = "—",
    -- Summon
    autoRoll = false,
    rollCount = 1,
    minGems = 1000,
    stopMythic = true,
    rollsTotal = 0,
    gemsSpent = 0,
    mythicCount = 0,
    mythicName = "—",
    bestPull = 0,
    bestPullName = "—",
    pullText = "—",
    pullStats = {},
    rollAt = 0,
    rollCoolUntil = 0,
    -- Rewards
    autoDaily = true,
    autoOffline = true,
    autoClaim = true,
    autoFree = true,
    autoHatch = true,
    claims = 0,
    claimCount = 0,
    milestones = 0,
    missions = 0,
    lastClaim = "—",
    claimLoopAt = 0,
    groupAt = 0,
    freePulls = 0,
    freeAt = 0,
    freeCoolUntil = 0,
    hatches = 0,
    lastHatch = "—",
    hatchAt = 0,
    dailyAt = -1e9,
    offlineAt = -1e9,
    codes = 0,
    lastCode = "—",
    codeText = "",
    -- Player
    antiAfk = true,
    afkAt = 0,
    -- interno
    storyCoolUntil = 0,
    _setStoryAuto = nil,
    _speed = nil,
    _battleConn = nil,
    _applying = false,
    prefsFile = "FrutuosoAnimePixel/prefs.json",
    M = {},
    loopErr = nil,
}

local PREF_KEYS = {
    "autoStory", "storyMode", "difficulty", "stage", "autoSpeed", "autoDrop",
    "autoRoll", "rollCount", "minGems", "stopMythic",
    "autoDaily", "autoOffline", "autoClaim", "autoFree", "autoHatch", "antiAfk",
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
        if type(data[k]) == type(S[k]) then
            S[k] = data[k]
        elseif k == "difficulty" and type(data[k]) == "number" then
            S[k] = data[k]
        end
    end
    S.difficulty = math.clamp(tonumber(S.difficulty) or 1, 1, 4)
    S.stage = math.clamp(tonumber(S.stage) or 1, 1, 65)
    S.rollCount = (tonumber(S.rollCount) == 10) and 10 or 1
end

--// ===================== UTIL / MODULOS =====================
RX.notify = function(text)
    S.message = tostring(text)
end

RX.mod = function()
    local M = S.M
    local function get(key, parent, name)
        if M[key] ~= nil then return M[key] end
        local box = RS:FindFirstChild(parent)
        local m = box and box:FindFirstChild(name)
        if not m then return nil end
        local ok, res = pcall(require, m)
        if ok then M[key] = res end
        return M[key]
    end
    get("PlayerData", "Client", "PlayerData")
    get("State", "Client", "State")
    get("Defs", "Shared", "Defs")
    get("Story", "Shared", "Story")
    get("Meta", "Shared", "Meta")
    get("Pets", "Shared", "Pets")
    return M
end

RX.data = function()
    local M = RX.mod()
    if M.PlayerData and M.PlayerData.Get then
        local ok, d = pcall(M.PlayerData.Get)
        if ok and type(d) == "table" then return d end
    end
    if M.State and M.State.Peek then
        local ok, d = pcall(M.State.Peek)
        if ok and type(d) == "table" then return d end
    end
    return nil
end

RX.remote = function(name)
    local rem = RS:FindFirstChild("Remotes")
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
    return true, packed[2]
end

RX.fmt = function(n)
    if type(n) ~= "number" then return tostring(n) end
    if UI.Fmt and UI.Fmt.Num then return UI.Fmt.Num(n) end
    return tostring(math.floor(n))
end

--// ===================== RARIDADES =====================
RX.rarityList = function()
    local M = RX.mod()
    local defs = M.Defs
    local list = {}
    if defs and type(defs.Rarities) == "table" then
        for i = 1, #defs.Rarities do
            local r = defs.Rarities[i]
            list[i] = tostring((type(r) == "table" and (r.name or r.Name)) or r)
        end
    end
    if #list == 0 then list = { "Rare", "Epic", "Legendary", "Mythic" } end
    return list
end

-- retorna o indice da raridade (1..n), o nome da unidade e o nome da raridade
RX.rankOfKey = function(key)
    local M = RX.mod()
    local defs = M.Defs
    if not defs then return 0, tostring(key), "?" end
    local unitName = tostring(key)
    if defs.Def then
        local ok, d = pcall(defs.Def, key)
        if ok and type(d) == "table" then unitName = tostring(d.name or unitName) end
    end
    local idx, rname = 0, nil
    if defs.RarityOf then
        local ok, rd = pcall(defs.RarityOf, key)
        if ok and type(rd) == "table" then
            rname = tostring(rd.name or rd.Name or "")
            if type(defs.Rarities) == "table" then
                for i = 1, #defs.Rarities do
                    local r = defs.Rarities[i]
                    if type(r) == "table" and (r.name or r.Name) == rname then idx = i break end
                end
            end
        end
    end
    if idx == 0 and defs.Def then
        local ok, d = pcall(defs.Def, key)
        if ok and type(d) == "table" then idx = tonumber(d.rarity) or 0 end
    end
    if rname == nil or rname == "" then
        rname = RX.rarityList()[idx] or ("R" .. tostring(idx))
    end
    if rname == "Mythic" and idx < 4 then idx = 4 end
    return idx, unitName, rname
end

RX.diffNames = function()
    local M = RX.mod()
    local list = {}
    if M.Story and type(M.Story.Diffs) == "table" then
        for i, d in ipairs(M.Story.Diffs) do
            list[i] = tostring((type(d) == "table" and d.name) or ("DIFF " .. i))
        end
    end
    if #list == 0 then list = { "NORMAL", "HARD", "NIGHTMARE", "ABYSS" } end
    return list
end

RX.diffName = function(diff)
    local list = RX.diffNames()
    return list[math.clamp(tonumber(diff) or 1, 1, #list)]
end

--// ===================== HISTORIA (AUTO STORY) =====================
local DIFF_FIELDS = { "story", "storyHard", "storyNight", "storyAbyss" }

RX.starTable = function(diff)
    local d = RX.data()
    if not d then return nil end
    local field = DIFF_FIELDS[math.clamp(tonumber(diff) or 1, 1, 4)]
    local t = d[field]
    if type(t) ~= "table" then t = d.story end
    return t, field, d
end

RX.pickStage = function(diff)
    local M = RX.mod()
    local Sm = M.Story
    local stars, field, d = RX.starTable(diff)
    if not stars then return nil end
    local count = (Sm and tonumber(Sm.Count)) or 65
    if S.storyMode == "Repeat" then
        return math.clamp(tonumber(S.stage) or 1, 1, count)
    end
    if S.storyMode == "Highest" then
        local hi = 0
        for k, v in pairs(stars) do
            local n = tonumber(k)
            if n and type(v) == "number" and v > 0 and n > hi then hi = n end
        end
        return hi > 0 and hi or nil
    end
    if Sm and Sm.Next then
        local ok, nx = pcall(Sm.Next, stars)
        if ok and type(nx) == "number" then return nx end
    end
    return nil
end

RX.hookBattle = function()
    if S._battleConn then return end
    local B = RX.remote("Battle")
    if not B then return end
    S._battleConn = B.OnClientEvent:Connect(function(kind, payload)
        if kind == "state" then
            S.inBattle = true
            S.battleAt = os.clock()
        elseif kind == "wave" then
            S.battleAt = os.clock()
        elseif kind == "storyend" and type(payload) == "table" then
            S.inBattle = false
            S.battles = (S.battles or 0) + 1
            local win = payload.win == true
            if win then
                S.wins = (S.wins or 0) + 1
                S.lossStreak = 0
                S.phase = "idle"
            else
                S.losses = (S.losses or 0) + 1
                S.lossStreak = (S.lossStreak or 0) + 1
                S.phase = "lost"
            end
            S.lastDrop = string.format("%s · fase %s · %s gemas", win and "WIN" or "LOSE", tostring(payload.stage), tostring(payload.gems or 0))
            if (not win) and S.autoDrop and S.lossStreak >= 2 and (tonumber(S.difficulty) or 1) > 1 then
                S.difficulty = math.max(1, (tonumber(S.difficulty) or 1) - 1)
                S.lossStreak = 0
                RX.syncDifficultyUI()
                RX.notify("2 derrotas -> " .. RX.diffName(S.difficulty))
            end
            if (not win) and S.storyMode == "Next" then
                S.storyCoolUntil = os.clock() + 1.2
            end
        end
    end)
end

RX.storyTick = function()
    if not S.alive then return end
    local M = RX.mod()
    local Story = RX.remote("Story")
    local Setting = RX.remote("Setting")
    if not (Story and Setting) then return end

    if not S.autoStory then
        if S._setStoryAuto ~= nil then
            pcall(function() Setting:FireServer("storyAuto", false) end)
            S._setStoryAuto = nil
        end
        if not S.inBattle then S.phase = "idle" end
        return
    end

    if S.inBattle then
        if os.clock() - (S.battleAt or 0) > 300 then
            S.inBattle = false
        else
            S.phase = "battle"
            return
        end
    end
    if os.clock() < (S.storyCoolUntil or 0) then return end

    local d = RX.data()
    local Sm = M.Story
    local diff = math.clamp(tonumber(S.difficulty) or 1, 1, 4)
    if Sm and Sm.DiffUnlocked and d then
        local ok, unlocked = pcall(Sm.DiffUnlocked, d, diff)
        if ok and unlocked == false then
            diff = 1
            if (tonumber(S.difficulty) or 1) ~= 1 then
                S.difficulty = 1
                RX.syncDifficultyUI()
                RX.notify("dificuldade " .. tostring(diff) .. " travada -> NORMAL")
            end
        end
    end

    local stage = RX.pickStage(diff)
    if not stage then
        stage = (Sm and tonumber(Sm.Count)) or 65
    end

    local autoMode = (S.storyMode == "Next") and true or "repeat"
    if S._setStoryAuto ~= autoMode then
        pcall(function() Setting:FireServer("storyAuto", autoMode) end)
        S._setStoryAuto = autoMode
        task.wait(0.25)
    end

    S.phase = "starting"
    S.target = string.format("fase %d · %s", stage, RX.diffName(diff))
    local ok, res = pcall(function() return Story:InvokeServer("start", stage, diff) end)
    if ok and type(res) == "table" and res.ok then
        S.battleStage = stage
        S.battleDiff = diff
        S.inBattle = true
        S.battleAt = os.clock()
        S.started = (S.started or 0) + 1
        S.message = "battle " .. stage .. " · " .. RX.diffName(diff)
    else
        local msg = ""
        if type(res) == "table" then msg = tostring(res.msg or res[2] or "") else msg = tostring(res or "") end
        S.message = "recusa: " .. msg
        S.phase = "refused"
        S.storyCoolUntil = os.clock() + 3
        if (msg:find("ON NORMAL") or msg:find("TO OPEN") or msg:find("BEAT")) and (tonumber(S.difficulty) or 1) ~= 1 then
            S.difficulty = 1
            RX.syncDifficultyUI()
            RX.notify("fase travada -> NORMAL")
        end
    end
end

RX.leaveBattle = function()
    local Story = RX.remote("Story")
    if not Story then return end
    pcall(function() Story:InvokeServer("leave") end)
    S.inBattle = false
    S.phase = "idle"
    S.message = "saiu da batalha"
end

--// ===================== VELOCIDADE =====================
RX.applySpeed = function()
    local Setting = RX.remote("Setting")
    local M = RX.mod()
    local d = RX.data()
    if not (Setting and M.Defs) then return end
    local max = 1
    if M.Defs.MaxSpeed then
        local ok, v = pcall(M.Defs.MaxSpeed, d)
        if ok and type(v) == "number" then max = v end
    end
    local want = S.autoSpeed and max or 1
    if S._speed ~= want then
        S._speed = want
        pcall(function() Setting:FireServer("speed", want) end)
    end
end

--// ===================== SUMMON (AUTO ROLL) =====================
RX.rollCostOf = function(count)
    local M = RX.mod()
    local defs = M.Defs
    if count >= 10 then return tonumber(defs and defs.Roll10Cost) or 1000 end
    return tonumber(defs and defs.RollCost) or 100
end

RX.doRoll = function(count, manual)
    local Roll = RX.remote("Roll")
    if not Roll then return false, "no remote" end
    count = (tonumber(count) == 10) and 10 or 1
    local M = RX.mod()
    local defs = M.Defs
    local d = RX.data()
    local cost = RX.rollCostOf(count)
    local gems = tonumber(d and d.gems) or 0
    if (not manual) and gems < cost + (tonumber(S.minGems) or 0) then
        S.rollPhase = "sem gemas"
        S.message = string.format("gemas %s < %s + reserva %s", RX.fmt(gems), RX.fmt(cost), RX.fmt(S.minGems or 0))
        S.rollCoolUntil = os.clock() + 2
        return false, "gems"
    end
    local ok, res = pcall(function() return Roll:InvokeServer(count, nil, nil, nil, nil) end)
    if not ok then
        S.message = "roll erro: " .. tostring(res):sub(1, 80)
        S.rollCoolUntil = os.clock() + 1.5
        return false, tostring(res)
    end
    if type(res) == "table" and res.ok then
        local parts = {}
        local bestIdx, bestName = 0, "—"
        for _, x in ipairs(res.results or {}) do
            local key = tostring(x.key or "?")
            local idx, uname, rname = RX.rankOfKey(key)
            parts[#parts+1] = rname .. " " .. uname .. (x.new and " (novo)" or (x.dupe and (" x" .. tostring(x.dupe)) or ""))
            S.pullStats[rname] = (S.pullStats[rname] or 0) + 1
            if idx > bestIdx then bestIdx, bestName = idx, uname end
            if idx > (S.bestPull or 0) then
                S.bestPull = idx
                S.bestPullName = uname
            end
            if idx >= 4 then
                S.mythicCount = (S.mythicCount or 0) + 1
                S.mythicName = uname
                S.message = "MYTHIC! " .. uname
            end
        end
        S.rollsTotal = (S.rollsTotal or 0) + #(res.results or {})
        S.gemsSpent = (S.gemsSpent or 0) + cost
        S.rollPhase = nil
        S.pullText = table.concat(parts, " · ")
        if S.stopMythic and bestIdx >= 4 and S.autoRoll then
            S.autoRoll = false
            if ui.autoRollToggle then
                S._applying = true
                pcall(function() ui.autoRollToggle:SetValue(false) end)
                S._applying = false
            end
            RX.notify("MYTHIC (" .. bestName .. ") -> auto roll parado")
            RX.savePrefs()
        end
        return true, res
    end
    local msg = ""
    if type(res) == "table" then msg = tostring(res.msg or "") else msg = tostring(res) end
    if msg:find("too fast") or msg:find("too quickly") then
        S.rollPhase = "espera"
        S.rollCoolUntil = os.clock() + 1.45
    elseif msg:find("gem") or msg:find("Gem") or msg:find("enough") then
        S.rollCoolUntil = os.clock() + 3
    else
        S.rollCoolUntil = os.clock() + 1.5
    end
    S.message = "roll: " .. msg
    return false, msg
end

RX.rollTick = function()
    if not S.alive or not S.autoRoll then return end
    if os.clock() < (S.rollCoolUntil or 0) then return end
    if os.clock() - (S.rollAt or 0) < 1.5 then return end
    S.rollAt = os.clock()
    RX.doRoll(S.rollCount)
end

--// ===================== COLETAS (AUTO CLAIM DE TUDO) =====================
-- Pontos de coleta confirmados no jogo:
--   Claim:InvokeServer("daily") | ("offline") | ("group") | ("all")
--   Claim:InvokeServer("milestone", id)   -> IndexRewards (own8..own80) e Achievements (Meta.Achievements)
--   Claim:InvokeServer("mission", id) e ("bonus") -> missoes diarias (Meta.Missions) + bonus de todas
--   Roll:InvokeServer(10, nil, "free")    -> 10 pulls gratis a cada 24h (Defs.FreeEvery / FreePulls)
--   Pet:InvokeServer("hatch", n)          -> choca ovos de pet (Pets.Eggs(d, "egg"))
-- "all" resgata as conquistas em bloco e devolve reward.count; index/missoes vao um por um.
-- Meta.Claimable(d) devolve {milestones, daily, index, missions} (booleans) - usado so no status.

RX.claimSummary = function()
    local M = RX.mod()
    local Meta = M.Meta
    local d = RX.data()
    if not d then return 0, 0, false, false end
    local milestones, missions, bonus = 0, 0, false
    if Meta then
        local function scan(list)
            if type(list) ~= "table" then return end
            for _, e in ipairs(list) do
                local id = e.id
                if id and not (d.ms and d.ms[id]) then
                    local ok, prog = pcall(Meta.MilestoneProgress, d, e)
                    if ok and type(prog) == "number" and type(e.goal) == "number" and prog >= e.goal then
                        milestones = milestones + 1
                    end
                end
            end
        end
        scan(Meta.IndexRewards)
        scan(Meta.Achievements)
        local q = d.quest or {}
        local done = q.done or {}
        local prog = q.prog or {}
        local allDone = true
        for _, mm in ipairs(Meta.Missions or {}) do
            if not done[mm.id] then
                allDone = false
                if (tonumber(prog[mm.stat]) or 0) >= (tonumber(mm.goal) or 0) then
                    missions = missions + 1
                end
            end
        end
        bonus = (not q.bonus) and allDone
    end
    return milestones, missions, bonus, (d.daily and d.daily.claimed == true)
end

RX.claimOne = function(kind, id)
    local Claim = RX.remote("Claim")
    if not Claim then return false end
    local ok, r = pcall(function() return Claim:InvokeServer(kind, id) end)
    if ok and type(r) == "table" and r.ok then
        S.claims = (S.claims or 0) + 1
        return true, r
    end
    return false, r
end

RX.claimTick = function(force)
    if not S.alive then return end
    local Claim = RX.remote("Claim")
    if not Claim then return end
    local M = RX.mod()
    local Meta = M.Meta
    local Defs = M.Defs
    local d = RX.data()
    if not d then return end

    -- offline: tenta a cada 2 min (so devolve algo quando ha)
    if (S.autoOffline or force == "offline") and os.clock() - (S.offlineAt or 0) > 120 then
        S.offlineAt = os.clock()
        local ok, r = pcall(function() return Claim:InvokeServer("offline") end)
        if ok and type(r) == "table" and r.ok then
            S.claims = (S.claims or 0) + 1
            S.lastClaim = "offline"
            S.message = "offline colhido"
        end
    end

    -- daily (login streak)
    if force == "daily" then S.dailyAt = -1e9 end
    if (S.autoDaily or force == "daily") and os.clock() - (S.dailyAt or 0) > 1800 then
        S.dailyAt = os.clock()
        if (not (d.daily and d.daily.claimed)) or force == "daily" then
            local ok, r = pcall(function() return Claim:InvokeServer("daily") end)
            if ok and type(r) == "table" then
                if r.ok then
                    S.claims = (S.claims or 0) + 1
                    S.lastClaim = "daily"
                    S.message = "daily colhido"
                elseif force == "daily" then
                    S.message = "daily: " .. tostring(r.msg)
                end
            end
        end
    end

    if not S.autoClaim and force == nil then return end
    local t = os.clock()
    if force == nil and t - (S.claimLoopAt or 0) < 8 then return end
    S.claimLoopAt = t

    local did = 0

    -- 1) conquistas em bloco
    local okA, rA = pcall(function() return Claim:InvokeServer("all") end)
    if okA and type(rA) == "table" and rA.ok then
        did = did + 1
        S.claims = (S.claims or 0) + 1
        local rw = rA.reward or {}
        S.lastClaim = string.format("all x%s (+%s gemas)", tostring(rw.count or 0), RX.fmt(tonumber(rw.gems) or 0))
        S.message = "claim all: +" .. RX.fmt(tonumber(rw.gems) or 0) .. " gemas"
    end

    -- 2) milestones (IndexRewards + Achievements) um por um
    if Meta then
        local readyM = {}
        local function scan(list)
            if type(list) ~= "table" then return end
            for _, e in ipairs(list) do
                local id = e.id
                if id and not (d.ms and d.ms[id]) then
                    local ok, prog = pcall(Meta.MilestoneProgress, d, e)
                    if ok and type(prog) == "number" and type(e.goal) == "number" and prog >= e.goal then
                        readyM[#readyM + 1] = id
                    end
                end
            end
        end
        scan(Meta.IndexRewards)
        scan(Meta.Achievements)
        for i = 1, math.min(#readyM, 4) do
            local okm = RX.claimOne("milestone", readyM[i])
            if okm then
                did = did + 1
                S.milestones = (S.milestones or 0) + 1
                S.lastClaim = "milestone " .. tostring(readyM[i])
            end
            task.wait(0.2)
        end

        -- 3) missoes diarias + bonus
        local q = d.quest or {}
        local done = q.done or {}
        local prog = q.prog or {}
        local allDone = true
        local mready = {}
        for _, mm in ipairs(Meta.Missions or {}) do
            if not done[mm.id] then
                allDone = false
                if (tonumber(prog[mm.stat]) or 0) >= (tonumber(mm.goal) or 0) then
                    mready[#mready + 1] = mm.id
                end
            end
        end
        for i = 1, math.min(#mready, 5) do
            local okk = RX.claimOne("mission", mready[i])
            if okk then
                did = did + 1
                S.missions = (S.missions or 0) + 1
                S.lastClaim = "mission " .. tostring(mready[i])
            end
            task.wait(0.2)
        end
        if (not q.bonus) and allDone then
            local okb = RX.claimOne("bonus")
            if okb then
                did = did + 1
                S.missions = (S.missions or 0) + 1
                S.lastClaim = "bonus"
            end
        end
    end

    -- 4) grupo do jogo (1x por hora; so tenta se o jogador estiver no grupo)
    if t - (S.groupAt or 0) > 3600 then
        S.groupAt = t
        local gid = Defs and tonumber(Defs.Group)
        if gid then
            local okg, ing = pcall(function() return P:IsInGroup(gid) end)
            if okg and ing then
                local okgr, rgr = pcall(function() return Claim:InvokeServer("group") end)
                if okgr and type(rgr) == "table" and rgr.ok then
                    did = did + 1
                    S.claims = (S.claims or 0) + 1
                    S.lastClaim = "group"
                end
            end
        end
    end

    if did > 0 then
        S.claimCount = (S.claimCount or 0) + did
    end
end

--// ===================== FREE PULL (10x gratis por dia) =====================
RX.freeTick = function(force)
    if not S.alive then return end
    if force ~= true and not S.autoFree then return end
    if os.clock() < (S.freeCoolUntil or 0) then
        if force ~= true then return end
    end
    if os.clock() - (S.freeAt or 0) < 90 and force ~= true then return end
    local Roll = RX.remote("Roll")
    if not Roll then return end
    S.freeAt = os.clock()
    local ok, res = pcall(function() return Roll:InvokeServer(10, nil, "free", nil, nil) end)
    if not ok then
        S.freeCoolUntil = os.clock() + 60
        return
    end
    if type(res) == "table" and res.ok then
        local list = res.results or {}
        S.freePulls = (S.freePulls or 0) + #list
        S.rollsTotal = (S.rollsTotal or 0) + #list
        local parts = {}
        local top, topName = 0, "—"
        for _, x in ipairs(list) do
            local idx, uname, rname = RX.rankOfKey(tostring(x.key or "?"))
            parts[#parts + 1] = rname .. " " .. uname
            S.pullStats[rname] = (S.pullStats[rname] or 0) + 1
            if idx > top then top, topName = idx, uname end
            if idx > (S.bestPull or 0) then
                S.bestPull = idx
                S.bestPullName = uname
            end
            if idx >= 4 then
                S.mythicCount = (S.mythicCount or 0) + 1
                S.mythicName = uname
            end
        end
        S.pullText = table.concat(parts, " · ")
        S.lastClaim = "free 10x"
        S.message = "free 10x: " .. tostring(#list) .. " pulls"
        if top >= 4 then S.message = "MYTHIC (free)! " .. topName end
        S.freeCoolUntil = os.clock() + 3600
    else
        local msg = (type(res) == "table" and tostring(res.msg or "")) or tostring(res)
        if msg:find("free") or msg:find("Free") then
            S.freeCoolUntil = os.clock() + 1800
            S.message = "free: " .. msg
        else
            S.freeCoolUntil = os.clock() + 300
            S.message = "free: " .. msg
        end
    end
end

--// ===================== AUTO HATCH (ovos de pet) =====================
RX.hatchTick = function(force)
    if not S.alive then return end
    if force ~= true and not S.autoHatch then return end
    if os.clock() - (S.hatchAt or 0) < 3 then return end
    local M = RX.mod()
    local Pets = M.Pets
    local Pet = RX.remote("Pet")
    local d = RX.data()
    if not (Pets and Pet and d) then return end
    local eggs = 0
    local okc, c = pcall(Pets.Eggs, d, "egg")
    if okc and type(c) == "number" then eggs = c end
    if eggs <= 0 then
        if force == true then S.message = "hatch: sem ovos" end
        return
    end
    S.hatchAt = os.clock()
    local many = tonumber(Pets.HatchMany) or 1
    local n = math.min(eggs, math.max(many, 1))
    local room = tonumber(Pets.Room(d)) or n
    if room < n then n = room end
    if n <= 0 then
        S.message = "hatch: pets cheios (" .. tostring(Pets.Count(d)) .. "/" .. tostring(Pets.Cap(d)) .. ")"
        S.hatchAt = os.clock() + 60
        return
    end
    local ok, r = pcall(function() return Pet:InvokeServer("hatch", n) end)
    if ok and type(r) == "table" and r.ok then
        local got = type(r.results) == "table" and #r.results or n
        S.hatches = (S.hatches or 0) + got
        S.lastHatch = "+" .. tostring(got) .. " pets"
        S.message = "hatch " .. tostring(got)
    else
        S.message = "hatch: " .. tostring(type(r) == "table" and r.msg or r)
        S.hatchAt = os.clock() + 30
    end
end

RX.redeemCode = function(code)
    local Code = RX.remote("Code")
    if not Code then return end
    code = tostring(code or S.codeText or "")
    code = code:gsub("%s+", "")
    if code == "" then
        S.message = "digite um code"
        return
    end
    local ok, r = pcall(function() return Code:InvokeServer(code) end)
    if ok and type(r) == "table" and r.ok then
        S.codes = (S.codes or 0) + 1
        S.lastCode = code .. " OK"
        S.message = "code resgatado: " .. code
    else
        local msg = (type(r) == "table" and tostring(r.msg or "")) or tostring(r)
        S.lastCode = code .. " ✗"
        S.message = "code " .. code .. ": " .. msg
    end
end

--// ===================== ANTI AFK =====================
RX.antiAfkTick = function()
    if not S.antiAfk then return end
    if os.clock() - (S.afkAt or 0) < 90 then return end
    S.afkAt = os.clock()
    pcall(function()
        local Vu = game:GetService("VirtualUser")
        Vu:CaptureController()
        Vu:ClickButton1(Vector2.new(0, 0))
    end)
end

--// ===================== REJOIN =====================
RX.rejoin = function()
    if queue_on_teleport then
        pcall(queue_on_teleport, "loadstring(game:HttpGet('" .. SCRIPT_URL .. "'))()")
    end
    pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId) end)
end

--// ===================== JANELA =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "ANIME PIXEL LEGENDS",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.2")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Anime Pixel Legends",
    Creator = "FairsGames",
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
local StoryBox = UI:ControlBox(FarmTab, "Left", "Auto Story", "zap")
ui.autoStoryToggle = StoryBox:AddToggle("AutoStory", {
    Text = "Auto Story",
    Default = S.autoStory,
    Callback = function(v) if S._applying then return end S.autoStory = v == true; RX.savePrefs() end,
})
ui.storyModeDropdown = StoryBox:AddDropdown("StoryMode", {
    Text = "Mode",
    Values = { "Next", "Repeat", "Highest" },
    Default = S.storyMode,
    Callback = function(v) if S._applying then return end S.storyMode = tostring(v); RX.savePrefs() end,
})
ui.difficultyDropdown = StoryBox:AddDropdown("Difficulty", {
    Text = "Difficulty",
    Values = RX.diffNames(),
    Default = RX.diffName(S.difficulty),
    Callback = function(v)
        if S._applying then return end
        local list = RX.diffNames()
        for i, name in ipairs(list) do
            if name == tostring(v) then S.difficulty = i break end
        end
        RX.savePrefs()
    end,
})
ui.stageSlider = StoryBox:AddSlider("Stage", {
    Text = "Stage (Repeat)",
    Default = S.stage,
    Min = 1,
    Max = 65,
    Rounding = 0,
    Callback = function(v) S.stage = math.clamp(tonumber(v) or 1, 1, 65); RX.savePrefs() end,
})
ui.autoSpeedToggle = StoryBox:AddToggle("AutoSpeed", {
    Text = "Max Battle Speed",
    Default = S.autoSpeed,
    Callback = function(v) if S._applying then return end S.autoSpeed = v == true; S._speed = nil; RX.applySpeed(); RX.savePrefs() end,
})
ui.autoDropToggle = StoryBox:AddToggle("AutoDrop", {
    Text = "Lower Diff on Lose",
    Default = S.autoDrop,
    Callback = function(v) if S._applying then return end S.autoDrop = v == true; RX.savePrefs() end,
})
UI.ButtonRow(StoryBox, {
    { Text = "Play Now", Func = function() S.storyCoolUntil = 0; S.inBattle = false; S.lossStreak = 0; S.phase = "idle" end },
    { Text = "Leave", Func = function() RX.leaveBattle() end },
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.farmTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "gems", Label = "Gems", Value = "0" },
        { Key = "level", Label = "Level", Value = "0" },
        { Key = "xp", Label = "XP", Value = "0" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "Phase", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.fTarget = UI.Row(FarmStatus, { Label = "Target", Value = "—" })
ui.fSpeed = UI.Row(FarmStatus, { Label = "Speed", Value = "1x" })
ui.fWins = UI.Row(FarmStatus, { Label = "Wins", Value = "0" })
ui.fLosses = UI.Row(FarmStatus, { Label = "Losses", Value = "0" })
ui.fBattles = UI.Row(FarmStatus, { Label = "Battles", Value = "0" })
ui.fLast = UI.Row(FarmStatus, { Label = "Last", Value = "—" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== SUMMON TAB =====================
local SummonTab = Window:AddTab("Summon", "star")
local RollBox = UI:ControlBox(SummonTab, "Left", "Auto Roll", "star")
ui.autoRollToggle = RollBox:AddToggle("AutoRoll", {
    Text = "Auto Roll",
    Default = S.autoRoll,
    Callback = function(v) if S._applying then return end S.autoRoll = v == true; S.rollCoolUntil = 0; RX.savePrefs() end,
})
ui.rollCountDropdown = RollBox:AddDropdown("RollCount", {
    Text = "Rolls",
    Values = { "1x", "10x" },
    Default = S.rollCount == 10 and "10x" or "1x",
    Callback = function(v) if S._applying then return end S.rollCount = (tostring(v) == "10x") and 10 or 1; RX.savePrefs() end,
})
ui.minGemsSlider = RollBox:AddSlider("MinGems", {
    Text = "Keep Gems",
    Default = S.minGems,
    Min = 0,
    Max = 20000,
    Rounding = 0,
    Callback = function(v) S.minGems = math.clamp(tonumber(v) or 0, 0, 20000); RX.savePrefs() end,
})
ui.stopMythicToggle = RollBox:AddToggle("StopMythic", {
    Text = "Stop on Mythic",
    Default = S.stopMythic,
    Callback = function(v) if S._applying then return end S.stopMythic = v == true; RX.savePrefs() end,
})
UI.ButtonRow(RollBox, {
    { Text = "Roll 1x", Func = function() RX.rollCoolUntil = 0; RX.doRoll(1, true) end },
    { Text = "Roll 10x", Func = function() RX.rollCoolUntil = 0; RX.doRoll(10, true) end },
})

local SummonStatus = UI:StatusBox(SummonTab, "Right", "Status", "activity")
ui.rollTiles = UI.Tiles(SummonStatus, {
    Columns = 3,
    Items = {
        { Key = "rolls", Label = "Rolls", Value = "0" },
        { Key = "spent", Label = "Spent", Value = "0" },
        { Key = "mythic", Label = "Mythics", Value = "0" },
    },
})
ui.sBest = UI.Row(SummonStatus, { Label = "Best Pull", Value = "—" })
ui.sMythic = UI.Row(SummonStatus, { Label = "Last Mythic", Value = "—" })
ui.sRare = UI.Row(SummonStatus, { Label = "Rare", Value = "0" })
ui.sEpic = UI.Row(SummonStatus, { Label = "Epic", Value = "0" })
ui.sLeg = UI.Row(SummonStatus, { Label = "Legendary", Value = "0" })
ui.sMyth = UI.Row(SummonStatus, { Label = "Mythic", Value = "0" })
ui.sState = UI.Row(SummonStatus, { Label = "State", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.sLast = UI.Row(SummonStatus, { Label = "Last Roll", Value = "—" })
ui.sMessage = UI.Row(SummonStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== REWARDS TAB =====================
local RewardsTab = Window:AddTab("Rewards", "gift")
local ClaimBox = UI:ControlBox(RewardsTab, "Left", "Daily & Codes", "gift")
ui.autoDailyToggle = ClaimBox:AddToggle("AutoDaily", {
    Text = "Auto Daily",
    Default = S.autoDaily,
    Callback = function(v) if S._applying then return end S.autoDaily = v == true; RX.savePrefs() end,
})
ui.autoOfflineToggle = ClaimBox:AddToggle("AutoOffline", {
    Text = "Auto Offline",
    Default = S.autoOffline,
    Callback = function(v) if S._applying then return end S.autoOffline = v == true; RX.savePrefs() end,
})
ui.autoClaimToggle = ClaimBox:AddToggle("AutoClaim", {
    Text = "Auto Claim All",
    Default = S.autoClaim,
    Callback = function(v) if S._applying then return end S.autoClaim = v == true; S.claimLoopAt = 0; RX.savePrefs() end,
})
ui.autoFreeToggle = ClaimBox:AddToggle("AutoFree", {
    Text = "Auto Free Pull",
    Default = S.autoFree,
    Callback = function(v) if S._applying then return end S.autoFree = v == true; S.freeCoolUntil = 0; RX.savePrefs() end,
})
ui.autoHatchToggle = ClaimBox:AddToggle("AutoHatch", {
    Text = "Auto Hatch Pets",
    Default = S.autoHatch,
    Callback = function(v) if S._applying then return end S.autoHatch = v == true; RX.savePrefs() end,
})
UI.ButtonRow(ClaimBox, {
    { Text = "Daily", Func = function() S.dailyAt = -1e9; RX.claimTick("daily") end },
    { Text = "Offline", Func = function() S.offlineAt = -1e9; RX.claimTick("offline") end },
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
    { Text = "Claim All", Func = function() S.dailyAt = -1e9; S.offlineAt = -1e9; S.claimLoopAt = 0; RX.claimTick("daily"); RX.claimTick("offline"); RX.claimTick(true) end },
})
UI.ButtonRow(ClaimBox, {
    { Text = "Free Pull", Func = function() RX.freeTick(true) end },
    { Text = "Hatch", Func = function() RX.hatchTick(true) end },
})

local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rTiles = UI.Tiles(RewardsStatus, {
    Columns = 3,
    Items = {
        { Key = "claims", Label = "Claims", Value = "0" },
        { Key = "codes", Label = "Codes", Value = "0" },
        { Key = "free", Label = "Free", Value = "0" },
    },
})
ui.rDaily = UI.Row(RewardsStatus, { Label = "Daily", Value = "—" })
ui.rOffline = UI.Row(RewardsStatus, { Label = "Offline", Value = "—" })
ui.rLastCode = UI.Row(RewardsStatus, { Label = "Last Code", Value = "—" })
ui.rClaim = UI.Row(RewardsStatus, { Label = "Last Claim", Value = "—" })
ui.rMilestones = UI.Row(RewardsStatus, { Label = "Ready Now", Value = "—" })
ui.rFree = UI.Row(RewardsStatus, { Label = "Free Pull", Value = "—" })
ui.rHatch = UI.Row(RewardsStatus, { Label = "Hatch", Value = "—" })
ui.rMessage = UI.Row(RewardsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PLAYER TAB =====================
local PlayerTab = Window:AddTab("Player", "user")
local UtilBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
ui.antiAfkToggle = UtilBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v) if S._applying then return end S.antiAfk = v == true; RX.savePrefs() end,
})

local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Status", "activity")
ui.plState = UI.Row(PlayerStatus, { Label = "State", Right = "Badge", Value = "—", Tone = "Neutral" })
ui.plTarget = UI.Row(PlayerStatus, { Label = "Target", Value = "—" })
ui.plAuto = UI.Row(PlayerStatus, { Label = "Story Auto", Value = "—" })
ui.plRoll = UI.Row(PlayerStatus, { Label = "Roll Auto", Value = "—" })
ui.plMessage = UI.Row(PlayerStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== CONFIG TAB =====================
local ConfigTab = Window:AddTab("Config", "settings")
local ConfigBox = UI:ControlBox(ConfigTab, "Left", "Config", "settings")
UI.ButtonRow(ConfigBox, {
    { Text = "Save", Func = function() RX.savePrefs(); RX.notify("prefs salvos") end },
    { Text = "Reload UI", Func = function()
        task.spawn(function()
            local src = nil
            local ok = pcall(function() src = readfile("FrutuosoHUB/games/anime_pixel_legends.lua") end)
            if ok and type(src) == "string" and #src > 1000 then
                local fn = loadstring(src, "=FrutuosoAnimePixel")
                if fn then pcall(fn) end
            end
        end)
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Unload", Func = function()
        local st = P.PlayerGui:FindFirstChild("FrutuosoAnimePixelState")
        local c = st and st:FindFirstChild("FrutuosoAnimePixelControl")
        if c then pcall(function() c:Invoke("Unload") end) end
    end },
    { Text = "Rejoin", Func = function() RX.rejoin() end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Copy Script URL", Func = function()
        if type(setclipboard) == "function" then pcall(setclipboard, SCRIPT_URL) end
        RX.notify("url copiada")
    end },
    { Text = "Save Prefs", Func = function() RX.savePrefs(); RX.notify("prefs salvos") end },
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

--// ===================== SINCRONIZAR UI =====================
RX.syncDifficultyUI = function()
    if ui.difficultyDropdown then
        S._applying = true
        pcall(function() ui.difficultyDropdown:SetValue(RX.diffName(S.difficulty)) end)
        S._applying = false
    end
end

--// ===================== LABELS =====================
RX.refreshLabels = function()
    local M = RX.mod()
    local d = RX.data()
    local gems = tonumber(d and d.gems) or 0
    local level = tonumber(d and d.level) or 0
    local xp = tonumber(d and d.xp) or 0

    if ui.farmTiles then
        pcall(function() ui.farmTiles:Set("gems", RX.fmt(gems)) end)
        pcall(function() ui.farmTiles:Set("level", tostring(level)) end)
        pcall(function() ui.farmTiles:Set("xp", RX.fmt(xp)) end)
    end
    if ui.fPhase then
        local tone = "Neutral"
        if S.phase == "battle" or S.phase == "starting" then tone = "Success"
        elseif S.phase == "sem gemas" or S.phase == "lost" then tone = "Warning"
        elseif S.phase == "refused" then tone = "Danger" end
        ui.fPhase:SetValue(tostring(S.phase), tone)
    end
    if ui.fTarget then ui.fTarget:SetValue(tostring(S.target or "—")) end
    if ui.fSpeed then ui.fSpeed:SetValue(tostring(S._speed or (S.autoSpeed and "max" or 1)) .. "x") end
    if ui.fWins then ui.fWins:SetValue(tostring(S.wins or 0)) end
    if ui.fLosses then ui.fLosses:SetValue(tostring(S.losses or 0)) end
    if ui.fBattles then ui.fBattles:SetValue(tostring(S.battles or 0)) end
    if ui.fLast then ui.fLast:SetValue(tostring(S.lastDrop or "—")) end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.rollTiles then
        pcall(function() ui.rollTiles:Set("rolls", RX.fmt(S.rollsTotal or 0)) end)
        pcall(function() ui.rollTiles:Set("spent", RX.fmt(S.gemsSpent or 0)) end)
        pcall(function() ui.rollTiles:Set("mythic", tostring(S.mythicCount or 0)) end)
    end
    local list = RX.rarityList()
    if ui.sBest then
        ui.sBest:SetValue(S.bestPull and S.bestPull > 0 and ((list[S.bestPull] or ("R" .. S.bestPull)) .. " · " .. tostring(S.bestPullName or "—")) or "—")
    end
    if ui.sMythic then ui.sMythic:SetValue(tostring(S.mythicName or "—")) end
    if ui.sRare then ui.sRare:SetValue(tostring(S.pullStats["Rare"] or 0)) end
    if ui.sEpic then ui.sEpic:SetValue(tostring(S.pullStats["Epic"] or 0)) end
    if ui.sLeg then ui.sLeg:SetValue(tostring(S.pullStats["Legendary"] or 0)) end
    if ui.sMyth then ui.sMyth:SetValue(tostring(S.pullStats["Mythic"] or 0)) end
    if ui.sState then
        local rp = S.autoRoll and "auto" or "off"
        local tone = S.autoRoll and "Success" or "Neutral"
        if S.rollPhase == "sem gemas" then rp = "sem gemas" tone = "Warning"
        elseif S.rollPhase == "espera" then rp = "cooldown" tone = "Warning" end
        ui.sState:SetValue(rp, tone)
    end
    if ui.sLast then ui.sLast:SetValue((S.pullText ~= "" and S.pullText ~= "—") and S.pullText:sub(1, 80) or "—") end
    if ui.sMessage then ui.sMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.rTiles then
        pcall(function() ui.rTiles:Set("claims", tostring(S.claims or 0)) end)
        pcall(function() ui.rTiles:Set("codes", tostring(S.codes or 0)) end)
        pcall(function() ui.rTiles:Set("free", tostring(S.freePulls or 0)) end)
    end
    if ui.rClaim then ui.rClaim:SetValue(S.lastClaim ~= "" and S.lastClaim or "—") end
    if ui.rMilestones then
        local rm, rmi, rb, rd = RX.claimSummary()
        local txt = tostring(rm) .. " milestones · " .. tostring(rmi) .. " missions"
        if rb then txt = txt .. " · bonus" end
        if rd then txt = txt .. " · daily ok" end
        ui.rMilestones:SetValue(txt)
    end
    if ui.rFree then
        local left = math.max((S.freeCoolUntil or 0) - os.clock(), 0)
        ui.rFree:SetValue(left > 0 and ("prox. " .. tostring(math.ceil(left / 60)) .. " min") or (S.autoFree and "tentando" or "off"))
    end
    if ui.rHatch then
        local M2 = RX.mod()
        local d2 = d
        local eggs = 0
        if M2.Pets and d2 then
            local okc, c = pcall(M2.Pets.Eggs, d2, "egg")
            if okc and type(c) == "number" then eggs = c end
        end
        ui.rHatch:SetValue(tostring(eggs) .. " ovos · hatches " .. tostring(S.hatches or 0))
    end
    if ui.rDaily then
        local left = math.max(1800 - (os.clock() - (S.dailyAt or 0)), 0)
        ui.rDaily:SetValue(S.autoDaily and (left > 0 and ("check em " .. tostring(math.ceil(left)) .. "s") or "agora") or "off")
    end
    if ui.rOffline then
        local left = math.max(120 - (os.clock() - (S.offlineAt or 0)), 0)
        ui.rOffline:SetValue(S.autoOffline and (left > 0 and ("check em " .. tostring(math.ceil(left)) .. "s") or "agora") or "off")
    end
    if ui.rLastCode then ui.rLastCode:SetValue(tostring(S.lastCode or "—")) end
    if ui.rMessage then ui.rMessage:SetValue(S.message ~= "" and S.message or "—") end

    if ui.plState then
        local tone = "Neutral"
        if S.inBattle then tone = "Success" elseif S.phase == "refused" then tone = "Danger" end
        ui.plState:SetValue(S.inBattle and "in battle" or tostring(S.phase), tone)
        ui.plTarget:SetValue(tostring(S.target or "—"))
        local dmod = M.Defs
        ui.plAuto:SetValue(tostring(S._setStoryAuto ~= nil and S._setStoryAuto or "off"))
        ui.plRoll:SetValue(S.autoRoll and ("on · " .. tostring(S.rollCount) .. "x") or "off")
        ui.plMessage:SetValue(S.message ~= "" and S.message or "—")
    end
end

--// ===================== CONTROLE HEADLESS =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoAnimePixelState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoAnimePixelControl"
control.Parent = stateGui
getgenv().__FrutuosoAnimePixelControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    S.autoStory = false
    S.autoRoll = false
    S.autoDaily = false
    S.autoOffline = false
    pcall(function()
        local Setting = RX.remote("Setting")
        if Setting then
            Setting:FireServer("storyAuto", false)
            Setting:FireServer("speed", 1)
        end
    end)
    if S._battleConn then
        pcall(function() S._battleConn:Disconnect() end)
        S._battleConn = nil
    end
    pcall(function() UI:Destroy() end)
    if rawget(getgenv(), "__FrutuosoAnimePixelControl") == control then getgenv().__FrutuosoAnimePixelControl = nil end
    if rawget(getgenv(), "__frutuosoAnimePixelDebug") then getgenv().__frutuosoAnimePixelDebug = nil end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local d = RX.data()
    return {
        ok = true,
        alive = S.alive,
        autoStory = S.autoStory,
        storyMode = S.storyMode,
        difficulty = S.difficulty,
        difficultyName = RX.diffName(S.difficulty),
        stage = S.stage,
        autoSpeed = S.autoSpeed,
        speed = S._speed,
        autoDrop = S.autoDrop,
        phase = S.phase,
        target = S.target,
        message = S.message,
        inBattle = S.inBattle,
        wins = S.wins,
        losses = S.losses,
        battles = S.battles,
        started = S.started,
        lastDrop = S.lastDrop,
        autoRoll = S.autoRoll,
        rollCount = S.rollCount,
        minGems = S.minGems,
        stopMythic = S.stopMythic,
        rollsTotal = S.rollsTotal,
        gemsSpent = S.gemsSpent,
        mythicCount = S.mythicCount,
        mythicName = S.mythicName,
        bestPull = S.bestPull,
        bestPullName = S.bestPullName,
        pullText = S.pullText,
        rollPhase = S.rollPhase,
        autoDaily = S.autoDaily,
        autoOffline = S.autoOffline,
        claims = S.claims,
        codes = S.codes,
        lastCode = S.lastCode,
        autoClaim = S.autoClaim,
        autoFree = S.autoFree,
        autoHatch = S.autoHatch,
        claimCount = S.claimCount,
        milestones = S.milestones,
        missions = S.missions,
        lastClaim = S.lastClaim,
        freePulls = S.freePulls,
        hatches = S.hatches,
        lastHatch = S.lastHatch,
        antiAfk = S.antiAfk,
        gems = tonumber(d and d.gems) or 0,
        level = tonumber(d and d.level) or 0,
        xp = tonumber(d and d.xp) or 0,
        storyAuto = tostring(d and d.storyAuto),
        loopErr = S.loopErr,
        prefsFile = S.prefsFile,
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
            setToggle("autoStory", "autoStoryToggle", true)
            S.storyCoolUntil = 0
            S.inBattle = false
            return { ok = true }
        elseif cmd == "Stop" then
            setToggle("autoStory", "autoStoryToggle", false)
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoStory" then setToggle("autoStory", "autoStoryToggle", v)
                    elseif k == "storyMode" then
                        S.storyMode = tostring(v)
                        if ui.storyModeDropdown then
                            S._applying = true
                            pcall(function() ui.storyModeDropdown:SetValue(S.storyMode) end)
                            S._applying = false
                        end
                    elseif k == "difficulty" then
                        S.difficulty = math.clamp(tonumber(v) or 1, 1, 4)
                        RX.syncDifficultyUI()
                    elseif k == "stage" then
                        S.stage = math.clamp(tonumber(v) or 1, 1, 65)
                        if ui.stageSlider then pcall(function() ui.stageSlider:SetValue(S.stage) end) end
                    elseif k == "autoSpeed" then setToggle("autoSpeed", "autoSpeedToggle", v); S._speed = nil; RX.applySpeed()
                    elseif k == "autoDrop" then setToggle("autoDrop", "autoDropToggle", v)
                    elseif k == "autoRoll" then setToggle("autoRoll", "autoRollToggle", v); S.rollCoolUntil = 0
                    elseif k == "rollCount" then
                        S.rollCount = (tonumber(v) == 10) and 10 or 1
                        if ui.rollCountDropdown then
                            S._applying = true
                            pcall(function() ui.rollCountDropdown:SetValue(S.rollCount == 10 and "10x" or "1x") end)
                            S._applying = false
                        end
                    elseif k == "minGems" then
                        S.minGems = math.clamp(tonumber(v) or 0, 0, 20000)
                        if ui.minGemsSlider then pcall(function() ui.minGemsSlider:SetValue(S.minGems) end) end
                    elseif k == "stopMythic" then setToggle("stopMythic", "stopMythicToggle", v)
                    elseif k == "autoDaily" then setToggle("autoDaily", "autoDailyToggle", v)
                    elseif k == "autoOffline" then setToggle("autoOffline", "autoOfflineToggle", v)
                    elseif k == "autoClaim" then setToggle("autoClaim", "autoClaimToggle", v); S.claimLoopAt = 0
                    elseif k == "autoFree" then setToggle("autoFree", "autoFreeToggle", v); S.freeCoolUntil = 0
                    elseif k == "autoHatch" then setToggle("autoHatch", "autoHatchToggle", v)
                    elseif k == "antiAfk" then setToggle("antiAfk", "antiAfkToggle", v)
                    end
                end
            end
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "story" then S.storyCoolUntil = 0; S.inBattle = false; return { ok = true } end
            if action == "leave" then RX.leaveBattle(); return { ok = true } end
            if action == "roll" then S.rollCoolUntil = 0; local okr = RX.doRoll(1, true); return { ok = okr == true } end
            if action == "roll10" then S.rollCoolUntil = 0; local okr = RX.doRoll(10, true); return { ok = okr == true } end
            if action == "daily" then S.dailyAt = -1e9; RX.claimTick("daily"); return { ok = true } end
            if action == "offline" then S.offlineAt = -1e9; RX.claimTick("offline"); return { ok = true } end
            if action == "claimall" then S.dailyAt = -1e9; S.offlineAt = -1e9; S.claimLoopAt = 0; RX.claimTick(true); return { ok = true } end
            if action == "free" then RX.freeTick(true); return { ok = true } end
            if action == "hatch" then RX.hatchTick(true); return { ok = true } end
            if action:sub(1, 4) == "code" then RX.redeemCode(action:sub(5)); return { ok = true } end
            if action == "rejoin" then RX.rejoin(); return { ok = true } end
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
setToggle("autoStory", "autoStoryToggle", S.autoStory)
setToggle("autoSpeed", "autoSpeedToggle", S.autoSpeed)
setToggle("autoDrop", "autoDropToggle", S.autoDrop)
setToggle("autoRoll", "autoRollToggle", S.autoRoll)
setToggle("stopMythic", "stopMythicToggle", S.stopMythic)
setToggle("autoDaily", "autoDailyToggle", S.autoDaily)
setToggle("autoOffline", "autoOfflineToggle", S.autoOffline)
setToggle("autoClaim", "autoClaimToggle", S.autoClaim)
setToggle("autoFree", "autoFreeToggle", S.autoFree)
setToggle("autoHatch", "autoHatchToggle", S.autoHatch)
setToggle("antiAfk", "antiAfkToggle", S.antiAfk)
pcall(function()
    if ui.storyModeDropdown then
        S._applying = true
        pcall(function() ui.storyModeDropdown:SetValue(S.storyMode) end)
        S._applying = false
    end
    RX.syncDifficultyUI()
    if ui.stageSlider then ui.stageSlider:SetValue(S.stage) end
    if ui.rollCountDropdown then
        S._applying = true
        pcall(function() ui.rollCountDropdown:SetValue(S.rollCount == 10 and "10x" or "1x") end)
        S._applying = false
    end
    if ui.minGemsSlider then ui.minGemsSlider:SetValue(S.minGems) end
end)

RX.hookBattle()
pcall(RX.applySpeed)

getgenv().__frutuosoAnimePixelDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

S.booted = true
RX.savePrefs()
pcall(RX.refreshLabels)

--// ===================== LOOPS =====================
-- Loop principal: auto story (inicia a proxima fase e acompanha as batalhas)
task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.storyTick)
        if not okC then S.loopErr = "story: " .. tostring(errC) end
        task.wait(1.0)
    end
end)

-- Loop de summon / coletas / velocidade / anti afk
task.spawn(function()
    while S.alive do
        pcall(RX.rollTick)
        pcall(RX.claimTick)
        pcall(RX.freeTick)
        pcall(RX.hatchTick)
        pcall(RX.applySpeed)
        pcall(RX.antiAfkTick)
        task.wait(0.25)
    end
end)

-- Loop de UI
task.spawn(function()
    while S.alive do
        pcall(RX.refreshLabels)
        task.wait(0.3)
    end
end)

print("[Frutuoso HUB] Anime Pixel Legends loaded (" .. tostring(game.PlaceId) .. ")")
