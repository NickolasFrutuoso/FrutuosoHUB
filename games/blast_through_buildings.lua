-- [[ Frutuoso HUB - BLAST Through Buildings! ]]
-- Official BLAST Through Buildings! script (place 127287932283027, Houston Games).
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm - Pets (groups/evolve/equip/index) - Balls - World - Rewards - Player - Config
-- Headless control: ScreenGui FrutuosoBlastState > BindableFunction FrutuosoBlastControl
--   Status - Configure - Start - Stop - Fire - Unload
--
-- Verified live (placeVersion 596):
--   * LocalPlayer attributes: Cash, ScoopSize (cannon power), Powder, Ball,
--     Balls (JSON list), Pets (JSON list), EquippedPets, PetMult, World,
--     WorldUnlocked, ShotActive, FurthestShot, DailyDay, DailyLast, DailyUnlocked,
--     FirstScoopsEligible, FirstScoopsReadyAt, ForgeLevel (on the plot), Station.
--   * Plot: workspace.GrassDistrict.Plots[PlotIndex] with parts:
--       CannonAnchor (ProximityPrompt "Fire")
--       ForgeSpot (label "Train": standing sets Station="Forge", ScoopSize grows)
--       ScoopSpot (label "Scoop": standing sets Station="Scoop", Powder grows)
--       CannonWorkshop.CraftPad (ProximityPrompt "ApplyCannonScrap")
--     Plot attrs: ForgeLevel, CannonWorkshopProgress ("Silver:0.32"), Powder, OwnerUserId.
--   * Fire: fireproximityprompt(plot.CannonAnchor.Fire) -> ShotActive true (~5.6 s) -> Cash.
--     The Fire prompt is enabled within 9 studs of the anchor, so both pads work.
--     Firing exits the station (Station cleared, training stops).
--   * Shot remote (RS.CannonballPower.Shot:FireServer(action, ...)):
--       "UpgradeForge", level          cost Shop.ForgePrices[level + 1]
--       "HatchEgg", eggId, 1           then "FinishHatch", eggId (needs the egg stand:
--            Workspace.GrassDistrict.Hub<N>.Eggs.<EggId>.EggAnchor; else
--            "Move closer to the egg")
--       "ClaimDaily", dayIndex (1..7), "ClaimFirstSessionScoops",
--       "RedeemCode", code, "TravelWorld", worldId, "AutoHatchEgg", eggId
--   * Balls: the "Ball" ProximityPrompt at Hub.Balls.<BallId>.BallAnchor
--     (ActionText Buy/Equip/Equipped; buying auto-equips).
--   * FreeGiftRequest (RemoteFunction): {action = "Check"} ->
--     {success, member, claimed}; {action = "Claim", favoriteConfirmed = true}.
--   * Never touch AdminControl / AdminBroadcast.

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local P = Players.LocalPlayer

local PLACE_ID = 127287932283027
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/blast_through_buildings.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoBlastState")
        if state then
            local c = state:FindFirstChild("FrutuosoBlastControl")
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
-- Worker /dl first (KV + edge cache), then GitHub raw, then local readfile.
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
    "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Library.lua",
}
local librarySource, libFetchErr = fetchRemoteSource(LIB_URLS, 700000)
if not librarySource and typeof(readfile) == "function" then
    local okRead, localSource = pcall(function()
        return readfile("FrutuosoHUB/Library.lua")
    end)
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
        local okRead, localSource = pcall(function()
            return readfile("FrutuosoHUB/UIKit.luau")
        end)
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
    autoFire = true,
    autoPad = true,
    padMode = "Train",
    stationSeconds = 4,
    autoForge = true,
    autoCraft = false,
    scrapGoal = 0,
    cashReserve = 0,
    -- Pets
    autoHatch = false,
    eggId = "Forest",
    autoEquip = true,
    autoEvolve = true,
    autoIndex = true,
    -- Balls
    autoBall = false,
    -- Rewards
    autoDaily = true,
    autoGift = true,
    autoFirst = true,
    code = "",
    -- World
    worldId = 1,
    -- Misc
    antiAfk = true,
    -- status
    phase = "idle",
    message = "",
    stage = "idle",
    shots = 0,
    crafts = 0,
    hatches = 0,
    cashAt = 0,
    cashPrev = 0,
    earned = 0,
    cashPerHour = 0,
    forgeNote = "",
    gift = "—",
    hatchNote = "",
    ballNote = "",
    goalNote = "",
    -- jobs
    holdAt = 0,
    padTpAt = 0,
    shotAt = 0,
    shotSeen = false,
    craftAt = 0,
    craftStart = 0,
    forgeAt = 0,
    dailyAt = 0,
    giftAt = 0,
    firstAt = 0,
    hatchStage = nil,
    hatchAt = 0,
    petsAt = 0,
    evolveAt = 0,
    indexAt = 0,
    equipAt = 0,
    petsRaw = "",
    petGroups = {},
    canEvolve = 0,
    indexFound = 0,
    indexClaimed = 0,
    indexTotal = 139,
    ballStage = nil,
    ballAt = 0,
    goalOn = false,
    goalAt = 0,
    goalTpAt = 0,
    goalFireAt = 0,
    goalDone = 0,
    hookSerial = nil,
    hookGrantedAt = 0,
    hookReject = nil,
    sentFinish = false,
    ballTarget = nil,
    ballMode = nil,
    -- internals
    _applying = false,
    M = {},
    loopErr = nil,
    prefsFile = "FrutuosoBlast/prefs.json",
}

local PREF_KEYS = {
    "autoFire", "autoPad", "padMode", "stationSeconds", "autoForge", "autoCraft",
    "scrapGoal", "cashReserve", "autoHatch", "eggId", "autoEquip", "autoEvolve", "autoIndex",
    "autoBall", "autoDaily", "autoGift", "autoFirst", "code", "worldId", "antiAfk",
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

--// ===================== FORMATTING =====================
local SUFFIX = {
    "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
    "UDc", "DDc", "TDc", "QaDc", "QiDc",
}

RX.fmt = function(n)
    n = tonumber(n) or 0
    if n ~= n then return "0" end
    local neg = n < 0
    if neg then n = -n end
    if n < 1000 then
        return (neg and "-" or "") .. tostring(math.floor(n))
    end
    local i = 0
    while n >= 1000 and i < #SUFFIX - 1 do
        n = n / 1000
        i = i + 1
    end
    local out = string.format("%.2f%s", n, SUFFIX[i + 1])
    return neg and ("-" .. out) or out
end

RX.notify = function(text)
    S.message = tostring(text)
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

RX.char = function()
    local ch = P.Character
    if not ch then return nil end
    local hrp = ch:FindFirstChild("HumanoidRootPart")
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not (hrp and hum) then return nil end
    return ch, hrp, hum
end

RX.tp = function(pos)
    local _, hrp = RX.char()
    if not (hrp and pos) then return false end
    return pcall(function()
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
        hrp.AssemblyLinearVelocity = Vector3.zero
    end)
end

RX.prompt = function(part)
    if not part then return nil end
    if part:IsA("ProximityPrompt") then return part end
    local direct = part:FindFirstChildOfClass("ProximityPrompt")
    if direct then return direct end
    for _, d in ipairs(part:GetDescendants()) do
        if d:IsA("ProximityPrompt") then return d end
    end
    return nil
end

RX.pkg = function()
    return RS:FindFirstChild("CannonballPower")
end

RX.shop = function()
    if S.M.shop then return S.M.shop end
    local pkg = RX.pkg()
    local mod = pkg and pkg:FindFirstChild("Shop")
    if not mod then return nil end
    local ok, res = pcall(require, mod)
    if ok and type(res) == "table" then S.M.shop = res end
    return S.M.shop
end

RX.shotRemote = function()
    if S.M.shot then return S.M.shot end
    local pkg = RX.pkg()
    local r = pkg and pkg:FindFirstChild("Shot")
    if r then S.M.shot = r end
    return S.M.shot
end

RX.fire = function(...)
    local r = RX.shotRemote()
    if not r then return false end
    local args = table.pack(...)
    local ok = pcall(function()
        r:FireServer(table.unpack(args, 1, args.n))
    end)
    return ok
end

-- CannonCraft attribute: {"applied":2,"balance":98,"skin":"Gold","cost":100,"world":1}
-- balance = scrap waiting to be applied, applied/cost = progress on the skin.
RX.craftInfo = function()
    local info = RX.decode(P:GetAttribute("CannonCraft"), nil)
    if type(info) ~= "table" then
        return { balance = 0, applied = 0, cost = 0, skin = "", world = 1 }
    end
    return {
        balance = tonumber(info.balance) or 0,
        applied = tonumber(info.applied) or 0,
        cost = tonumber(info.cost) or 0,
        skin = tostring(info.skin or ""),
        world = tonumber(info.world) or 1,
        requiredWorld = tonumber(info.requiredWorld) or 0,
    }
end

-- Shot replies: HatchPreview(eggId, results, serial), HatchGranted(eggId, serial),
-- HatchRejected(eggId, reason). FinishHatch takes the serial, and the server
-- still grants 3.9 s (Rules.HatchAnimationSeconds) after HatchEgg.
RX.hookEvents = function()
    if S.M.hook then return end
    local r = RX.shotRemote()
    if not r then return end
    S.M.hook = r.OnClientEvent:Connect(function(kind, a, b, c)
        if kind == "HatchPreview" then
            S.hookSerial = tonumber(c) or (type(b) == "number" and b) or nil
        elseif kind == "HatchGranted" then
            S.hookGrantedAt = os.clock()
        elseif kind == "HatchRejected" then
            S.hookReject = tostring(b or "rejected")
        end
    end)
end

-- every world has its own strip of 6 plots (world 1: 1..6, world 2: 7..12, ...)
RX.plot = function()
    local root = workspace:FindFirstChild("GrassDistrict")
    local plots = root and root:FindFirstChild("Plots")
    if not plots then return nil end
    local idx = tonumber(P:GetAttribute("PlotIndex")) or 1
    local world = RX.worldNow()
    local slot = (world - 1) * 6 + idx
    local plot = plots:FindFirstChild(tostring(slot))
    if plot then return plot end
    return plots:FindFirstChild(tostring(idx))
end

RX.hub = function(world)
    local root = workspace:FindFirstChild("GrassDistrict")
    if not root then return nil end
    local w = tonumber(world) or 1
    if w <= 1 then return root:FindFirstChild("Hub") end
    return root:FindFirstChild("Hub" .. tostring(w))
end

RX.cash = function()
    return tonumber(P:GetAttribute("Cash")) or 0
end

RX.scoop = function()
    return tonumber(P:GetAttribute("ScoopSize")) or 1
end

RX.powder = function()
    return tonumber(P:GetAttribute("Powder")) or 0
end

RX.worldNow = function()
    return tonumber(P:GetAttribute("World")) or 1
end

RX.worldUnlocked = function()
    return tonumber(P:GetAttribute("WorldUnlocked")) or 1
end

RX.rules = function()
    if S.M.rules then return S.M.rules end
    local pkg = RX.pkg()
    local mod = pkg and pkg:FindFirstChild("Rules")
    if not mod then return nil end
    local ok, res = pcall(require, mod)
    if ok and type(res) == "table" then S.M.rules = res end
    return S.M.rules
end

RX.worldDef = function(world)
    local r = RX.rules()
    local list = r and r.Worlds
    if type(list) ~= "table" then return nil end
    return list[tonumber(world) or 1] or list[1]
end

RX.worldLabel = function(world)
    local i = tonumber(world) or 1
    local d = RX.worldDef(i)
    local text = d and (d.subtitle or d.name) or nil
    if text then return tostring(i) .. " · " .. tostring(text) end
    return tostring(i) .. " · World " .. tostring(i)
end

RX.forgeMax = function(world)
    local shop = RX.shop()
    local w = tonumber(world) or RX.worldNow()
    local cap = shop and tonumber(shop["World" .. tostring(w) .. "ForgeMax"])
    return cap or 75
end

RX.gainScale = function(world)
    local shop = RX.shop()
    local w = tonumber(world) or RX.worldNow()
    if w <= 1 then return 1 end
    return tonumber(shop and shop["World" .. tostring(w) .. "GainScale"]) or 1
end

-- TravelWorld is refused until the previous world is completed; the world
-- attribute changes only after the transition, so rate-limit the request.
RX.travelTo = function(world)
    local now = os.clock()
    if now - (S.travelAt or 0) < 6 then return false end
    S.travelAt = now
    RX.fire("TravelWorld", tonumber(world) or 1)
    RX.notify("travel world " .. tostring(world))
    return true
end

RX.ensureWorld = function(world, label)
    local now = RX.worldNow()
    if now == world then return true end
    if world > RX.worldUnlocked() then return false, "world " .. tostring(world) .. " locked" end
    RX.travelTo(world)
    return false, "travel to world " .. tostring(world) .. " (" .. tostring(label or "?") .. ")"
end

RX.ownedBalls = function()
    local out = {}
    for _, id in ipairs(RX.decode(P:GetAttribute("Balls"), {})) do
        out[tostring(id)] = true
    end
    return out
end

RX.petList = function()
    return RX.decode(P:GetAttribute("Pets"), {})
end

RX.equippedPets = function()
    return RX.decode(P:GetAttribute("EquippedPets"), {})
end

--// ===================== SHOP CATALOGS =====================
RX.eggsList = function()
    if S.M.eggs then return S.M.eggs end
    local shop = RX.shop()
    local out = {}
    if not shop or type(shop.Eggs) ~= "table" then return out end
    for key, e in pairs(shop.Eggs) do
        if type(e) == "table" and e.id and tonumber(e.price) then
            local w = tonumber(e.world) or 1
            if w >= 1 and w <= 5 then
                out[#out + 1] = {
                    id = tostring(e.id),
                    name = tostring(e.name or e.id),
                    price = tonumber(e.price),
                    world = w,
                    order = tonumber(key) or 99,
                }
            end
        end
    end
    table.sort(out, function(a, b) return a.order < b.order end)
    S.M.eggs = out
    return out
end

RX.eggDef = function(id)
    for _, e in ipairs(RX.eggsList()) do
        if e.id == id then return e end
    end
    return nil
end

RX.eggAnchor = function(egg)
    if not egg then return nil end
    local hub = RX.hub(egg.world)
    local box = hub and hub:FindFirstChild("Eggs")
    local model = box and box:FindFirstChild(egg.id)
    return model and model:FindFirstChild("EggAnchor")
end

RX.ballsList = function()
    if S.M.balls then return S.M.balls end
    local shop = RX.shop()
    local out = {}
    if not shop or type(shop.Balls) ~= "table" then return out end
    for key, b in pairs(shop.Balls) do
        if type(b) == "table" and b.id then
            out[#out + 1] = {
                id = tostring(b.id),
                name = tostring(b.name or b.id),
                price = tonumber(b.price) or 0,
                mult = tonumber(b.mult) or 1,
                tier = tonumber(b.tier) or 0,
                world = tonumber(b.world) or 1,
                order = tonumber(key) or 99,
            }
        end
    end
    table.sort(out, function(a, b) return a.order < b.order end)
    S.M.balls = out
    return out
end

RX.ballDef = function(id)
    for _, b in ipairs(RX.ballsList()) do
        if b.id == id then return b end
    end
    return nil
end

RX.ballAnchor = function(ball)
    if not ball then return nil end
    local hub = RX.hub(ball.world)
    local box = hub and hub:FindFirstChild("Balls")
    local model = box and box:FindFirstChild(ball.id)
    return model and model:FindFirstChild("BallAnchor")
end

RX.forgeNext = function(level)
    local shop = RX.shop()
    local prices = shop and shop.ForgePrices
    if type(prices) ~= "table" then return nil end
    return tonumber(prices[(tonumber(level) or 0) + 1])
end

--// ===================== FARM (FIRE + PAD) =====================
RX.setStage = function(stage)
    S.stage = stage
    if stage ~= "craft" then S.craftStart = 0 end
end

RX.farmTick = function()
    if S.goalOn then
        S.phase = "scrap goal"
        return
    end
    if not S.autoFire and not S.autoPad then
        S.phase = "idle"
        RX.setStage("idle")
        return
    end
    local plot = RX.plot()
    if not plot then
        S.phase = "no plot"
        return
    end
    local anchor = plot:FindFirstChild("CannonAnchor")
    local prompt = anchor and anchor:FindFirstChild("Fire")
    local padName = "ForgeSpot"
    local wantStation = "Forge"
    if S.padMode == "Scoop" then
        padName = "ScoopSpot"
        wantStation = "Scoop"
    end
    local pad = plot:FindFirstChild(padName)
    local now = os.clock()
    if S.stage == "idle" then
        RX.setStage(S.autoPad and "enterPad" or "fire")
    end

    if S.stage == "enterPad" then
        if P:GetAttribute("Station") == wantStation then
            RX.setStage("hold")
            S.holdAt = now
            S.phase = "gaining"
            return
        end
        local _, hrp = RX.char()
        if not (hrp and pad) then return end
        S.phase = "to pad"
        local d = (hrp.Position - pad.Position).Magnitude
        if d > 3 or now - S.padTpAt > 1.2 then
            S.padTpAt = now
            RX.tp(pad.Position)
        end
        return
    end

    if S.stage == "hold" then
        if P:GetAttribute("Station") ~= wantStation then
            RX.setStage("enterPad")
            return
        end
        local elapsed = now - S.holdAt
        if elapsed < S.stationSeconds then
            S.phase = "gaining " .. tostring(math.floor(S.stationSeconds - elapsed) + 1) .. "s"
            return
        end
        if S.autoFire then
            RX.setStage("fire")
        else
            local _, _, hum = RX.char()
            if hum then pcall(function() hum.Jump = true end) end
            S.padTpAt = 0
            RX.setStage("enterPad")
        end
        return
    end

    if S.stage == "fire" then
        if P:GetAttribute("ShotActive") == true then
            S.shotAt = now
            S.shotSeen = true
            RX.setStage("waitShot")
            return
        end
        if not (prompt and anchor) then
            S.phase = "no cannon"
            return
        end
        local _, hrp = RX.char()
        if not hrp then return end
        local dist = (hrp.Position - anchor.Position).Magnitude
        if dist > 8 and not S.autoPad then
            local spot = (pad or anchor).Position
            if now - S.padTpAt > 0.8 then
                S.padTpAt = now
                RX.tp(spot)
            end
            S.phase = "to cannon"
            return
        end
        fireproximityprompt(prompt)
        S.shots = S.shots + 1
        S.shotAt = now
        S.shotSeen = false
        S.phase = "shot fired"
        RX.setStage("waitShot")
        return
    end

    if S.stage == "waitShot" then
        local active = P:GetAttribute("ShotActive") == true
        if active then
            S.shotSeen = true
            S.phase = "ball flying"
            return
        end
        if S.shotSeen or (now - S.shotAt > 1.0) then
            -- landing grace so a late ShotActive can still show up
            if not S.shotSeen and now - S.shotAt < 1.0 then return end
            S.shotSeen = false
            if S.autoCraft then
                RX.setStage("craft")
                S.craftStart = now
                S.phase = "crafting"
            elseif S.autoPad then
                RX.setStage("enterPad")
                S.padTpAt = 0
            else
                RX.setStage("fire")
            end
            return
        end
        if now - S.shotAt > 15 then
            RX.setStage(S.autoPad and "enterPad" or "fire")
        end
        return
    end

    if S.stage == "craft" then
        local ws = plot:FindFirstChild("CannonWorkshop")
        local padPart = ws and ws:FindFirstChild("CraftPad")
        local pr = RX.prompt(padPart)
        local _, hrp = RX.char()
        if not (pr and hrp and padPart) then
            RX.setStage(S.autoPad and "enterPad" or "fire")
            return
        end
        local d = (hrp.Position - padPart.Position).Magnitude
        if d > 6 then
            S.phase = "to craft pad"
            RX.tp(padPart.Position)
            return
        end
        if pr.Enabled and now - S.craftAt > 0.8 then
            S.craftAt = now
            fireproximityprompt(pr)
            S.crafts = S.crafts + 1
            RX.notify("scrap applied")
        end
        if now - S.craftStart > 2.4 then
            S.padTpAt = 0
            RX.setStage(S.autoPad and "enterPad" or "fire")
        end
        return
    end

    RX.setStage("idle")
end

--// ===================== SCRAP GOAL =====================
-- Meta de scrap: quando o balance passa da meta, para o que estiver rodando,
-- vai ao CraftPad, aplica tudo e volta pro que estava fazendo.
RX.goalTick = function()
    local craft = RX.craftInfo()
    local goal = tonumber(S.scrapGoal) or 0
    local now = os.clock()
    if S.goalOn then
        if craft.balance <= 0 or now - S.goalAt > 30 then
            S.goalOn = false
            S.goalDone = S.goalDone + 1
            S.goalAt = 0
            S.goalNote = "applied " .. tostring(craft.applied) .. "/" .. tostring(craft.cost)
            RX.notify("scrap applied (" .. tostring(S.goalDone) .. ")")
            return
        end
        local plot = RX.plot()
        local ws = plot and plot:FindFirstChild("CannonWorkshop")
        local pad = ws and ws:FindFirstChild("CraftPad")
        local pr = RX.prompt(pad)
        local _, hrp = RX.char()
        if not (pad and pr and hrp) then
            S.goalOn = false
            return
        end
        if (hrp.Position - pad.Position).Magnitude > 6 then
            S.goalNote = "to craft pad"
            if now - S.goalTpAt > 0.6 then
                S.goalTpAt = now
                RX.tp(pad.Position)
            end
            return
        end
        S.goalNote = "applying scrap " .. tostring(craft.balance)
        if pr.Enabled and now - S.goalFireAt > 0.4 then
            S.goalFireAt = now
            fireproximityprompt(pr)
            S.crafts = S.crafts + 1
        end
        return
    end
    if goal <= 0 then
        S.goalNote = "off"
        return
    end
    if craft.balance >= goal then
        S.goalOn = true
        S.goalAt = now
        S.goalTpAt = 0
        S.goalFireAt = 0
        S.goalNote = "applying " .. tostring(craft.balance)
        RX.notify("scrap goal " .. tostring(craft.balance) .. " -> apply all")
    else
        S.goalNote = tostring(craft.balance) .. "/" .. tostring(goal)
    end
end

--// ===================== AUTO FORGE =====================
RX.forgeTick = function()
    if not S.autoForge then
        S.forgeNote = "off"
        return
    end
    local plot = RX.plot()
    if not plot then return end
    local level = tonumber(plot:GetAttribute("ForgeLevel")) or 0
    local cap = RX.forgeMax()
    if level >= cap then
        S.forgeNote = "world cap " .. tostring(cap)
        return
    end
    local price = RX.forgeNext(level)
    if not price then
        S.forgeNote = "max level"
        return
    end
    if RX.cash() - S.cashReserve < price then
        S.forgeNote = "need " .. RX.fmt(price)
        return
    end
    if os.clock() - S.forgeAt < 1.5 then return end
    S.forgeAt = os.clock()
    RX.fire("UpgradeForge", level)
    S.forgeNote = "upgrading " .. tostring(level + 1)
end

--// ===================== PETS (HATCH) =====================
RX.farmActive = function()
    return S.autoFire or S.autoPad
end

RX.hatchTick = function()
    if not S.autoHatch then
        S.hatchStage = nil
        return
    end
    if S.goalOn then
        S.hatchNote = "scrap goal"
        return
    end
    if RX.farmActive() then
        S.hatchNote = "farm running"
        return
    end
    local egg = RX.eggDef(S.eggId)
    if not egg then
        S.hatchNote = "pick an egg"
        return
    end
    if RX.cash() - S.cashReserve < egg.price then
        S.hatchNote = "need " .. RX.fmt(egg.price)
        S.hatchStage = nil
        return
    end
    local okWorld, worldNote = RX.ensureWorld(egg.world, egg.name)
    if not okWorld then
        S.hatchNote = worldNote
        S.hatchStage = nil
        return
    end
    local anchor = RX.eggAnchor(egg)
    if not anchor then
        S.hatchNote = "egg stand missing"
        return
    end
    RX.hookEvents()
    local now = os.clock()
    local stage = S.hatchStage
    if stage == nil then
        S.hatchStage = "go"
        S.hatchNote = "to egg"
        stage = "go"
    end
    -- stay by the egg stand: only walk back when far from it
    if stage == "go" then
        local _, hrp = RX.char()
        if not hrp then return end
        if (hrp.Position - anchor.Position).Magnitude > 8 then
            S.hatchNote = "moving to egg"
            if now - S.hatchAt > 0.5 then
                S.hatchAt = now
                RX.tp(anchor.Position)
            end
            return
        end
        if now - S.hatchAt < 0.2 then return end
        S.hookSerial = nil
        S.hookGrantedAt = 0
        S.hookReject = nil
        S.sentFinish = false
        RX.fire("HatchEgg", egg.id, 1)
        S.hatchAt = now
        S.hatchStage = "wait"
        S.hatchNote = "hatching"
        return
    end
    -- wait: FinishHatch as soon as the preview lands (skips the animation),
    -- the grant itself still arrives 3.9 s after HatchEgg.
    if stage == "wait" then
        if S.hookSerial and not S.sentFinish then
            S.sentFinish = true
            RX.fire("FinishHatch", S.hookSerial)
        end
        if S.hookGrantedAt > 0 and S.hookGrantedAt >= S.hatchAt then
            S.hatchRejects = 0
            S.hatches = S.hatches + 1
            S.petsAt = 0
            S.hookGrantedAt = 0
            S.hookSerial = nil
            S.sentFinish = false
            S.hatchStage = "go"
            S.hatchAt = os.clock() - 1
            RX.notify("hatched " .. egg.name)
            return
        end
        if S.hookReject and now - S.hatchAt < 1.5 then
            S.hatchRejects = (S.hatchRejects or 0) + 1
            S.hatchNote = tostring(S.hookReject)
            S.hookReject = nil
            S.hatchStage = "go"
            S.hatchAt = now
            if S.hatchRejects >= 3 then
                S.hatchRejects = 0
                RX.tp(anchor.Position)
            end
            return
        end
        if now - S.hatchAt > 6 then
            S.hatchStage = "go"
            S.hatchNote = "hatch timeout"
            S.sentFinish = false
            S.hatchAt = now
        end
        return
    end
end

--// ===================== PET GROUPS / EVOLVE / INDEX =====================
-- Pets attribute holds entries like "Bunny" or "Penguin:1" (":N" = evolution stage).
-- 5 copies of the same entry evolve into the next stage (Enchanted / Ascended /
-- Transcended). "EvolveAllPets" merges every ready group, "EquipBest" equips the
-- strongest pets, "ClaimIndex" pays every found pet that was not claimed yet.
RX.petGroups = function()
    local shop = RX.shop()
    local list = RX.petList()
    local groups, order = {}, {}
    for _, key in ipairs(list) do
        local entry = tostring(key)
        local g = groups[entry]
        if not g then
            local def = shop and shop.Pets[entry] or nil
            local stage, base = 0, entry
            local suffix = string.match(entry, ":(%d+)$")
            if suffix then
                stage = tonumber(suffix) or 0
                base = string.sub(entry, 1, -(#suffix + 2))
            end
            g = {
                key = entry,
                base = base,
                stage = stage,
                count = 0,
                name = def and tostring(def.name) or entry,
                bonus = def and tonumber(def.bonus) or 0,
                noEvolve = def ~= nil and def.noEvolve == true,
            }
            groups[entry] = g
            order[#order + 1] = entry
        end
        g.count = g.count + 1
    end
    table.sort(order, function(a, b)
        local ga, gb = groups[a], groups[b]
        if ga.count ~= gb.count then return ga.count > gb.count end
        if ga.bonus ~= gb.bonus then return ga.bonus > gb.bonus end
        return a < b
    end)
    local out = {}
    for i, key in ipairs(order) do out[i] = groups[key] end
    return out
end

RX.canEvolveGroup = function(g)
    return g.count >= 5 and g.stage < 3 and not g.noEvolve
end

RX.petsTick = function()
    local now = os.clock()
    if now - S.petsAt < 1.5 then return end
    S.petsAt = now
    local raw = tostring(P:GetAttribute("Pets") or "")
    local groups = RX.petGroups()
    S.petGroups = groups
    local ready = 0
    for _, g in ipairs(groups) do
        if RX.canEvolveGroup(g) then ready = ready + 1 end
    end
    S.canEvolve = ready
    local indexTotal = 139
    local shop = RX.shop()
    if shop and type(shop.Index) == "table" then
        indexTotal = #shop.Index
    end
    S.indexTotal = indexTotal
    local foundRaw = P:GetAttribute("IndexFound")
    local claimedRaw = P:GetAttribute("IndexClaimed")
    S.indexFound = #RX.decode(foundRaw, {})
    S.indexClaimed = #RX.decode(claimedRaw, {})
    if S.autoEvolve and ready > 0 and now - S.evolveAt > 3 then
        S.evolveAt = now
        RX.fire("EvolveAllPets")
        RX.notify("evolving " .. tostring(ready) .. " group(s)")
    end
    local pending = S.indexFound - S.indexClaimed
    if S.autoIndex and pending > 0 and now - S.indexAt > 4 then
        S.indexAt = now
        RX.fire("ClaimIndex")
        RX.notify("claiming " .. tostring(pending) .. " index")
    end
    if S.autoEquip and raw ~= S.petsRaw then
        S.petsRaw = raw
        if now - S.equipAt > 2 then
            S.equipAt = now
            RX.fire("EquipBest")
        end
    end
end

--// ===================== BALLS =====================
RX.ballTick = function()
    if not S.autoBall then
        S.ballStage = nil
        return
    end
    if RX.farmActive() then
        S.ballNote = "farm running"
        return
    end
    if S.goalOn then
        S.ballNote = "scrap goal"
        return
    end
    local owned = RX.ownedBalls()
    local current = tostring(P:GetAttribute("Ball") or "")
    local unlocked = RX.worldUnlocked()
    local cash = RX.cash() - S.cashReserve
    local curDef, bestOwned, bestBuy
    for _, b in ipairs(RX.ballsList()) do
        if b.id == current then curDef = b end
        if b.world <= unlocked then
            if owned[b.id] then
                if not bestOwned or b.mult > bestOwned.mult then
                    bestOwned = b
                end
            elseif b.price <= cash then
                if not bestBuy or b.mult > bestBuy.mult then
                    bestBuy = b
                end
            end
        end
    end
    if bestOwned and (not curDef or bestOwned.mult > curDef.mult) then
        S.ballTarget = bestOwned
        S.ballMode = "equip"
    else
        S.ballTarget = bestBuy
        S.ballMode = bestBuy and "buy" or nil
    end
    if not S.ballTarget then
        S.ballNote = "nothing affordable"
        S.ballStage = nil
        return
    end
    local target = S.ballTarget
    local anchor = RX.ballAnchor(target)
    if not anchor then
        S.ballNote = "stand missing"
        return
    end
    local pr = RX.prompt(anchor)
    if not pr then
        S.ballNote = "no prompt"
        return
    end
    local okWorld, worldNote = RX.ensureWorld(target.world, target.name)
    if not okWorld then
        S.ballNote = worldNote
        S.ballStage = nil
        S.ballAt = 0
        return
    end
    local now = os.clock()
    local stage = S.ballStage
    if stage == nil or stage == "go" then
        local _, hrp = RX.char()
        if not hrp then return end
        if (hrp.Position - anchor.Position).Magnitude > 6 then
            if stage == nil or now - S.ballAt > 0.8 then
                RX.tp(anchor.Position)
                S.ballAt = now
            end
            S.ballStage = "go"
            S.ballNote = "to " .. target.name
            return
        end
        if now - S.ballAt < 0.5 then return end
        S.ballAt = now
        if pr.ActionText == "Buy" then
            if S.ballMode == "buy" and RX.cash() - S.cashReserve >= target.price then
                fireproximityprompt(pr)
                S.ballNote = "buying " .. target.name
                S.message = "bought ball " .. target.name
            else
                S.ballNote = "not enough cash"
                S.autoBall = false
            end
        elseif pr.ActionText == "Equip" then
            fireproximityprompt(pr)
            S.ballNote = "equipping " .. target.name
            S.message = "equipped ball " .. target.name
        else
            S.ballNote = tostring(pr.ActionText)
        end
        S.ballAt = now
        return
    end
end

--// ===================== REWARDS =====================
RX.giftCheck = function()
    local pkg = RX.pkg()
    local rf = pkg and pkg:FindFirstChild("FreeGiftRequest")
    if not rf then
        S.gift = "no remote"
        return
    end
    local ok, res = pcall(function()
        return rf:InvokeServer({ action = "Check" })
    end)
    if not ok or type(res) ~= "table" then
        S.gift = "check failed"
        return
    end
    if res.claimed then
        S.gift = "claimed"
        return
    end
    if not res.member then
        S.gift = "join group"
        return
    end
    -- the claim is only accepted within 8 studs of the Hub display
    local hub = RX.hub(1)
    local display = hub and hub:FindFirstChild("FreeGiftDisplay")
    local pos = nil
    if display then
        local okp, pv = pcall(function() return display:GetPivot().Position end)
        if okp then pos = pv end
    end
    local _, hrp = RX.char()
    if pos and hrp and (hrp.Position - pos).Magnitude > 6 then
        RX.tp(pos)
        task.wait(0.6)
    end
    local ok2, res2 = pcall(function()
        return rf:InvokeServer({ action = "Claim", favoriteConfirmed = true })
    end)
    if ok2 and type(res2) == "table" then
        if res2.success then
            S.gift = "claimed ok"
            RX.notify("free gift claimed")
        else
            S.gift = tostring(res2.message or "claim failed")
        end
    else
        S.gift = "claim failed"
    end
end

RX.rewardsTick = function()
    local now = os.time()
    if S.autoDaily and now - S.dailyAt > 5 then
        S.dailyAt = now
        local last = tonumber(P:GetAttribute("DailyLast")) or 0
        local day = tonumber(P:GetAttribute("DailyDay")) or 0
        if last == 0 or (now - last) >= 86395 then
            local idx = (day % 7) + 1
            RX.fire("ClaimDaily", idx)
            RX.notify("daily " .. tostring(idx))
        end
    end
    if S.autoFirst and now - S.firstAt > 10 then
        S.firstAt = now
        local elig = P:GetAttribute("FirstScoopsEligible")
        local readyAt = tonumber(P:GetAttribute("FirstScoopsReadyAt")) or 0
        if elig == true and now >= readyAt then
            RX.fire("ClaimFirstSessionScoops")
            RX.notify("first session scoops")
        end
    end
    if S.autoGift and now - S.giftAt > 25 then
        S.giftAt = now
        task.spawn(function() pcall(RX.giftCheck) end)
    end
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

--// ===================== LABELS =====================
RX.refreshLabels = function()
    local cash = RX.cash()
    local now = os.clock()
    if S.cashAt == 0 then
        S.cashAt = now
        S.cashPrev = cash
    end
    local dt = now - S.cashAt
    if dt >= 1 then
        local delta = cash - S.cashPrev
        if delta > 0 then S.earned = S.earned + delta end
        S.cashPrev = cash
        if now - (S.rateAt or 0) > 3 then
            S.rateAt = now
            local elapsed = math.max(1, now - (S.sessionAt or now))
            S.cashPerHour = S.earned / elapsed * 3600
        end
    end

    -- FARM
    if ui.fTiles then
        pcall(function() ui.fTiles:Set("cash", RX.fmt(cash)) end)
        pcall(function() ui.fTiles:Set("scoop", RX.fmt(RX.scoop())) end)
        pcall(function() ui.fTiles:Set("powder", RX.fmt(RX.powder())) end)
    end
    if ui.fPhase then
        local tone = "Neutral"
        if S.stage == "hold" then tone = "Success"
        elseif S.stage == "waitShot" or S.stage == "fire" then tone = "Warning"
        elseif S.stage == "craft" then tone = "Gold" end
        if S.stage == "idle" then tone = "Muted" end
        ui.fPhase:SetValue(tostring(S.phase or "idle"), tone)
    end
    local plot = RX.plot()
    local forgeLevel = plot and tonumber(plot:GetAttribute("ForgeLevel")) or 0
    local craftProg = plot and tostring(plot:GetAttribute("CannonWorkshopProgress") or "—") or "—"
    if ui.fShots then ui.fShots:SetValue(tostring(S.shots)) end
    if ui.fRate then ui.fRate:SetValue(RX.fmt(S.cashPerHour) .. "/h") end
    if ui.fForge then
        local nextPrice = RX.forgeNext(forgeLevel)
        ui.fForge:SetValue("Lv " .. tostring(forgeLevel) .. " · " .. (nextPrice and RX.fmt(nextPrice) or "max"))
    end
    if ui.fStation then
        ui.fStation:SetValue(tostring(P:GetAttribute("Station") or "—"))
    end
    if ui.fCraft then ui.fCraft:SetValue(craftProg) end
    if ui.fScrap or ui.fScrapGoal then
        local craft = RX.craftInfo()
        if ui.fScrap then
            local skin = craft.skin ~= "" and craft.skin or "—"
            ui.fScrap:SetValue(tostring(craft.balance) .. " · " .. skin
                .. " " .. tostring(craft.applied) .. "/" .. tostring(craft.cost))
        end
        if ui.fScrapGoal then
            local goal = tonumber(S.scrapGoal) or 0
            local text = goal > 0 and tostring(goal) or "off"
            if S.goalOn then text = text .. " · applying" end
            if S.goalNote ~= "" and S.goalNote ~= "off" then text = text .. " · " .. S.goalNote end
            ui.fScrapGoal:SetValue(text)
        end
    end
    if ui.fForgeNote then ui.fForgeNote:SetValue(S.forgeNote ~= "" and S.forgeNote or "—") end
    if ui.fMessage then ui.fMessage:SetValue(S.message ~= "" and S.message or "—") end
    if ui.fShotRow then
        local shot = P:GetAttribute("ShotActive") == true
        ui.fShotRow:SetValue(shot and "flying" or "ready", shot and "Warning" or "Success")
    end

    -- PETS
    local pets = RX.petList()
    local equipped = RX.equippedPets()
    local egg = RX.eggDef(S.eggId)
    local groups = S.petGroups
    if #groups == 0 then groups = RX.petGroups() end
    local eqSet = {}
    for _, k in ipairs(equipped) do eqSet[tostring(k)] = true end
    if ui.pTiles then
        pcall(function() ui.pTiles:Set("pets", tostring(#pets)) end)
        pcall(function() ui.pTiles:Set("equipped", tostring(#equipped)) end)
        pcall(function() ui.pTiles:Set("mult", tostring(P:GetAttribute("PetMult") or 0) .. "x") end)
    end
    if ui.pEggRow then
        ui.pEggRow:SetValue(egg and (egg.name .. " · " .. RX.fmt(egg.price)) or "—")
    end
    if ui.pHatchRow then ui.pHatchRow:SetValue(tostring(S.hatches)) end
    if ui.pIndexRow then
        local pending = math.max(0, S.indexFound - S.indexClaimed)
        ui.pIndexRow:SetValue(tostring(S.indexFound) .. "/" .. tostring(S.indexTotal)
            .. " · " .. tostring(pending) .. " open")
    end
    if ui.pEvolveRow then
        ui.pEvolveRow:SetValue(tostring(S.canEvolve) .. " group(s)")
    end
    if ui.pNote then ui.pNote:SetValue(S.hatchNote ~= "" and S.hatchNote or "—") end
    if ui.pList then
        local items = {}
        for i = 1, math.min(#groups, 10) do
            local g = groups[i]
            local tag = nil
            if eqSet[g.key] then
                tag = "[equip]"
            elseif RX.canEvolveGroup(g) then
                tag = "[evolve]"
            end
            items[i] = {
                Name = g.name,
                Value = "x" .. tostring(g.count) .. " · +" .. RX.fmt(g.bonus),
                Dim = g.count < 5 and g.stage == 0 and not eqSet[g.key],
                Tag = tag,
                Tone = eqSet[g.key] and "Gold" or (RX.canEvolveGroup(g) and "Success" or nil),
            }
        end
        ui.pList:SetItems(items)
    end

    -- BALLS
    local balls = RX.ballsList()
    local owned = RX.ownedBalls()
    local curBall = tostring(P:GetAttribute("Ball") or "—")
    local curDef = RX.ballDef(curBall)
    local bestOwned
    for _, b in ipairs(balls) do
        if owned[b.id] and (not bestOwned or b.mult > bestOwned.mult) then
            bestOwned = b
        end
    end
    local nextBuy
    for _, b in ipairs(balls) do
        if not owned[b.id] and b.world <= RX.worldUnlocked() then
            if not nextBuy or b.mult > nextBuy.mult then nextBuy = b end
        end
    end
    local ownedCount = 0
    for _ in pairs(owned) do ownedCount = ownedCount + 1 end
    if ui.bTiles then
        pcall(function() ui.bTiles:Set("owned", tostring(ownedCount)) end)
        pcall(function() ui.bTiles:Set("tier", curDef and tostring(curDef.tier) or "0") end)
        pcall(function() ui.bTiles:Set("mult", curDef and (tostring(curDef.mult) .. "x") or "—") end)
    end
    if ui.bCur then ui.bCur:SetValue(curDef and curDef.name or curBall) end
    if ui.bBest then ui.bBest:SetValue(bestOwned and bestOwned.name or "—") end
    if ui.bNext then
        ui.bNext:SetValue(nextBuy and (nextBuy.name .. " · " .. RX.fmt(nextBuy.price)) or "—")
    end
    if ui.bNote then ui.bNote:SetValue(S.ballNote ~= "" and S.ballNote or "—") end
    if ui.bList then
        local items = {}
        local n = 0
        for _, b in ipairs(balls) do
            if b.world <= RX.worldUnlocked() and (owned[b.id] or n < 6) then
                n = n + 1
                if n > 8 then break end
                items[#items + 1] = {
                    Name = b.name,
                    Value = owned[b.id] and "owned" or RX.fmt(b.price),
                    Dim = owned[b.id],
                    Tag = b.id == curBall and "[equip]" or nil,
                }
            end
        end
        ui.bList:SetItems(items)
    end

    -- WORLD
    if ui.wTiles then
        pcall(function() ui.wTiles:Set("world", tostring(RX.worldNow())) end)
        pcall(function() ui.wTiles:Set("unlocked", tostring(RX.worldUnlocked())) end)
        pcall(function() ui.wTiles:Set("furthest", tostring(P:GetAttribute("FurthestShot") or 0)) end)
    end
    if ui.wNote then
        local w = RX.worldNow()
        local def = RX.worldDef(w)
        if def then
            ui.wNote:SetValue(tostring(def.name or ("World " .. tostring(w)))
                .. " · " .. tostring(def.subtitle or "—"))
        else
            ui.wNote:SetValue("World " .. tostring(w))
        end
    end
    if ui.wCap then
        ui.wCap:SetValue("Lv " .. tostring(RX.forgeMax()) .. " · x" .. RX.fmt(RX.gainScale()))
    end
    if ui.wDone then
        local done = {}
        for i = 1, 5 do
            if P:GetAttribute("World" .. tostring(i) .. "Completed") == true then
                done[#done + 1] = "W" .. tostring(i)
            end
        end
        ui.wDone:SetValue(#done > 0 and table.concat(done, " ") or "none")
    end
    if ui.wHatchWorld then
        local egg = RX.eggDef(S.eggId)
        local w = RX.worldNow()
        if egg then
            local tag = egg.world == w and "here" or ("W" .. tostring(egg.world))
            ui.wHatchWorld:SetValue(egg.name .. " · " .. tag)
        else
            ui.wHatchWorld:SetValue("—")
        end
    end

    -- REWARDS
    local dailyLast = tonumber(P:GetAttribute("DailyLast")) or 0
    local dailyDay = tonumber(P:GetAttribute("DailyDay")) or 0
    local nowUnix = os.time()
    if ui.rDaily then
        local nextAt = dailyLast + 86400
        local left = dailyLast == 0 and 0 or math.max(0, nextAt - nowUnix)
        ui.rDaily:SetValue("day " .. tostring(dailyDay % 7 + (dailyLast == 0 and 0 or 1)) .. " · " .. (left <= 0 and "ready" or UI.Fmt.Time(left)))
    end
    if ui.rGift then ui.rGift:SetValue(S.gift) end
    if ui.rFirst then
        local readyAt = tonumber(P:GetAttribute("FirstScoopsReadyAt")) or 0
        local elig = P:GetAttribute("FirstScoopsEligible") == true
        if not elig then
            ui.rFirst:SetValue("claimed")
        elseif nowUnix >= readyAt then
            ui.rFirst:SetValue("ready")
        else
            ui.rFirst:SetValue(UI.Fmt.Time(readyAt - nowUnix))
        end
    end
    if ui.rMessage then ui.rMessage:SetValue(S.message ~= "" and S.message or "—") end
    if ui.rBoost then
        local untilCash = tonumber(P:GetAttribute("CashBoostUntil")) or 0
        local left = untilCash > 0 and math.max(0, untilCash - nowUnix) or 0
        ui.rBoost:SetValue(left > 0 and ("2x cash · " .. UI.Fmt.Time(left)) or "—")
    end

    -- PLAYER
    if ui.plTiles then
        pcall(function() ui.plTiles:Set("cash", RX.fmt(cash)) end)
        pcall(function() ui.plTiles:Set("scoop", RX.fmt(RX.scoop())) end)
        pcall(function() ui.plTiles:Set("shots", tostring(S.shots)) end)
        pcall(function() ui.plTiles:Set("rate", RX.fmt(S.cashPerHour)) end)
    end
    if ui.plMsg then ui.plMsg:SetValue(S.message ~= "" and S.message or "—") end
end

--// ===================== WINDOW =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "BLAST THROUGH BUILDINGS",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v1.3")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "BLAST Through Buildings!",
    Creator = "Houston Games",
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
local FarmBox = UI:ControlBox(FarmTab, "Left", "Auto Farm", "zap")
ui.autoFireToggle = FarmBox:AddToggle("AutoFire", {
    Text = "Auto Fire",
    Default = S.autoFire,
    Callback = function(v)
        if S._applying then return end
        S.autoFire = v == true
        RX.savePrefs()
    end,
})
ui.autoPadToggle = FarmBox:AddToggle("AutoPad", {
    Text = "Auto Pad",
    Default = S.autoPad,
    Callback = function(v)
        if S._applying then return end
        S.autoPad = v == true
        RX.savePrefs()
    end,
})
ui.padDropdown = FarmBox:AddDropdown("Pad", {
    Text = "Pad",
    Default = 1,
    Values = { "Train", "Scoop" },
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local val = v
        if type(val) == "table" then val = next(val) end
        if type(val) == "number" then
            val = ({ "Train", "Scoop" })[val]
        end
        if val == "Train" or val == "Scoop" then S.padMode = val end
        S.padTpAt = 0
        RX.savePrefs()
    end,
})
ui.stationSlider = FarmBox:AddSlider("StationSeconds", {
    Text = "Hold Time",
    Default = S.stationSeconds,
    Min = 1,
    Max = 15,
    Rounding = 0,
    Callback = function(v)
        S.stationSeconds = math.clamp(tonumber(v) or 4, 1, 15)
        RX.savePrefs()
    end,
})
ui.autoForgeToggle = FarmBox:AddToggle("AutoForge", {
    Text = "Auto Upgrade Forge",
    Default = S.autoForge,
    Callback = function(v)
        if S._applying then return end
        S.autoForge = v == true
        RX.savePrefs()
    end,
})
ui.autoCraftToggle = FarmBox:AddToggle("AutoCraft", {
    Text = "Auto Apply Scrap",
    Default = S.autoCraft,
    Callback = function(v)
        if S._applying then return end
        S.autoCraft = v == true
        RX.savePrefs()
    end,
})
ui.scrapGoalSlider = FarmBox:AddSlider("ScrapGoal", {
    Text = "Scrap Goal (0 = off)",
    Default = S.scrapGoal,
    Min = 0,
    Max = 500,
    Rounding = 0,
    Callback = function(v)
        if S._applying then return end
        S.scrapGoal = math.clamp(tonumber(v) or 0, 0, 500)
        RX.savePrefs()
    end,
})
ui.reserveSlider = FarmBox:AddSlider("CashReserve", {
    Text = "Keep Cash (B)",
    Default = S.cashReserve / 1e9,
    Min = 0,
    Max = 5000,
    Rounding = 1,
    Callback = function(v)
        local billions = tonumber(v) or 0
        S.cashReserve = billions * 1e9
        RX.savePrefs()
    end,
})
UI.ButtonRow(FarmBox, {
    { Text = "Start", Func = function()
        S.autoFire = true
        S.autoPad = true
        RX.applyUI()
        RX.notify("farm started")
    end },
    { Text = "Stop", Func = function()
        S.autoFire = false
        S.autoPad = false
        RX.applyUI()
        RX.notify("farm stopped")
    end },
})

local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
ui.fTiles = UI.Tiles(FarmStatus, {
    Columns = 3,
    Items = {
        { Key = "cash", Label = "Cash", Value = "0" },
        { Key = "scoop", Label = "Scoop", Value = "0" },
        { Key = "powder", Label = "Powder", Value = "0" },
    },
})
ui.fPhase = UI.Row(FarmStatus, { Label = "Phase", Right = "Badge", Value = "idle", Tone = "Neutral" })
ui.fStation = UI.Row(FarmStatus, { Label = "Station", Value = "—" })
ui.fShotRow = UI.Row(FarmStatus, { Label = "Cannon", Value = "ready" })
ui.fForge = UI.Row(FarmStatus, { Label = "Forge", Value = "Lv 0" })
ui.fCraft = UI.Row(FarmStatus, { Label = "Craft Scrap", Value = "—" })
ui.fScrap = UI.Row(FarmStatus, { Label = "Scrap", Value = "—" })
ui.fScrapGoal = UI.Row(FarmStatus, { Label = "Scrap Goal", Value = "off" })
ui.fForgeNote = UI.Row(FarmStatus, { Label = "Forge Note", Value = "—" })
ui.fShots = UI.Row(FarmStatus, { Label = "Shots", Value = "0" })
ui.fRate = UI.Row(FarmStatus, { Label = "Cash Rate", Value = "0/h" })
ui.fMessage = UI.Row(FarmStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PETS TAB =====================
local PetsTab = Window:AddTab("Pets", "paw-print")
local PetsBox = UI:ControlBox(PetsTab, "Left", "Pets", "paw-print")
local eggNames = {}
for _, e in ipairs(RX.eggsList()) do
    eggNames[#eggNames + 1] = "W" .. tostring(e.world) .. " " .. e.name .. " · " .. RX.fmt(e.price)
end
if #eggNames == 0 then eggNames = { "Forest" } end
ui.eggDropdown = PetsBox:AddDropdown("Egg", {
    Text = "Egg",
    Default = 1,
    Values = eggNames,
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local label = type(v) == "string" and v or (type(v) == "table" and next(v)) or nil
        if not label then return end
        for i, e in ipairs(RX.eggsList()) do
            if eggNames[i] == label then
                S.eggId = e.id
                break
            end
        end
        RX.savePrefs()
    end,
})
ui.autoHatchToggle = PetsBox:AddToggle("AutoHatch", {
    Text = "Auto Hatch",
    Default = S.autoHatch,
    Callback = function(v)
        if S._applying then return end
        S.autoHatch = v == true
        S.hatchStage = nil
        RX.savePrefs()
    end,
})
ui.autoEquipToggle = PetsBox:AddToggle("AutoEquipPets", {
    Text = "Auto Equip Best",
    Default = S.autoEquip,
    Callback = function(v)
        if S._applying then return end
        S.autoEquip = v == true
        RX.savePrefs()
    end,
})
ui.autoEvolveToggle = PetsBox:AddToggle("AutoEvolve", {
    Text = "Auto Evolve",
    Default = S.autoEvolve,
    Callback = function(v)
        if S._applying then return end
        S.autoEvolve = v == true
        RX.savePrefs()
    end,
})
ui.autoIndexToggle = PetsBox:AddToggle("AutoIndex", {
    Text = "Auto Claim Index",
    Default = S.autoIndex,
    Callback = function(v)
        if S._applying then return end
        S.autoIndex = v == true
        RX.savePrefs()
    end,
})
UI.ButtonRow(PetsBox, {
    { Text = "Hatch", Func = function()
        local egg = RX.eggDef(S.eggId)
        if not egg then RX.notify("pick an egg") return end
        RX.fire("HatchEgg", egg.id, 1)
        RX.notify("hatch " .. egg.name)
    end },
    { Text = "Refresh", Func = function()
        S.M.eggs = nil
        RX.notify("eggs refreshed")
    end },
})
UI.ButtonRow(PetsBox, {
    { Text = "Equip Best", Func = function()
        RX.fire("EquipBest")
        RX.notify("equip best pets")
    end },
    { Text = "Evolve All", Func = function()
        if S.canEvolve <= 0 then RX.notify("no group with 5 copies") return end
        RX.fire("EvolveAllPets")
        RX.notify("evolve all")
    end },
})
UI.ButtonRow(PetsBox, {
    { Text = "Claim Index", Func = function()
        RX.fire("ClaimIndex")
        RX.notify("claim index")
    end },
    { Text = "Refresh Pets", Func = function()
        S.petsAt = 0
        RX.notify("pets refreshed")
    end },
})

local PetsStatus = UI:StatusBox(PetsTab, "Right", "Status", "activity")
ui.pTiles = UI.Tiles(PetsStatus, {
    Columns = 3,
    Items = {
        { Key = "pets", Label = "Pets", Value = "0" },
        { Key = "equipped", Label = "Equipped", Value = "0" },
        { Key = "mult", Label = "Pet Mult", Value = "0x" },
    },
})
ui.pEggRow = UI.Row(PetsStatus, { Label = "Egg", Value = "—" })
ui.pHatchRow = UI.Row(PetsStatus, { Label = "Hatched", Value = "0" })
ui.pIndexRow = UI.Row(PetsStatus, { Label = "Pet Index", Value = "0/139" })
ui.pEvolveRow = UI.Row(PetsStatus, { Label = "Evolve Ready", Value = "0" })
ui.pNote = UI.Row(PetsStatus, { Label = "Note", Value = "—" })
ui.pListCap = UI.Caption(PetsStatus, "Groups")
ui.pList = UI.ValueList(PetsStatus, { Empty = "No pets" })

--// ===================== BALLS TAB =====================
local BallsTab = Window:AddTab("Balls", "circle-dot")
local BallsBox = UI:ControlBox(BallsTab, "Left", "Balls", "circle-dot")
ui.autoBallToggle = BallsBox:AddToggle("AutoBall", {
    Text = "Auto Buy Ball",
    Default = S.autoBall,
    Callback = function(v)
        if S._applying then return end
        S.autoBall = v == true
        S.ballStage = nil
        RX.savePrefs()
    end,
})
UI.ButtonRow(BallsBox, {
    { Text = "Buy Best", Func = function()
        S.autoBall = true
        S.ballStage = nil
        RX.applyUI()
        RX.notify("buying best ball")
    end },
    { Text = "Refresh", Func = function()
        S.M.balls = nil
        RX.notify("balls refreshed")
    end },
})

local BallsStatus = UI:StatusBox(BallsTab, "Right", "Status", "activity")
ui.bTiles = UI.Tiles(BallsStatus, {
    Columns = 3,
    Items = {
        { Key = "owned", Label = "Owned", Value = "0" },
        { Key = "tier", Label = "Tier", Value = "0" },
        { Key = "mult", Label = "Mult", Value = "—" },
    },
})
ui.bCur = UI.Row(BallsStatus, { Label = "Equipped", Value = "—" })
ui.bBest = UI.Row(BallsStatus, { Label = "Best Owned", Value = "—" })
ui.bNext = UI.Row(BallsStatus, { Label = "Next Ball", Value = "—" })
ui.bNote = UI.Row(BallsStatus, { Label = "Note", Value = "—" })
ui.bListCap = UI.Caption(BallsStatus, "Balls")
ui.bList = UI.ValueList(BallsStatus, { Empty = "No balls" })

--// ===================== WORLD TAB =====================
local WorldTab = Window:AddTab("World", "globe")
local WorldBox = UI:ControlBox(WorldTab, "Left", "Worlds", "globe")
ui.worldDropdown = WorldBox:AddDropdown("WorldId", {
    Text = "World",
    Default = 1,
    Values = { RX.worldLabel(1), RX.worldLabel(2), RX.worldLabel(3), RX.worldLabel(4), RX.worldLabel(5) },
    Multi = false,
    Callback = function(v)
        if S._applying then return end
        local label = type(v) == "string" and v or (type(v) == "table" and next(v)) or nil
        if not label then return end
        local n = tonumber(label:match("^(%d+)"))
        if n then S.worldId = n end
        RX.savePrefs()
    end,
})
UI.ButtonRow(WorldBox, {
    { Text = "Travel", Func = function()
        local w = tonumber(S.worldId) or 1
        if w > RX.worldUnlocked() then
            RX.notify("world " .. tostring(w) .. " locked")
            return
        end
        RX.fire("TravelWorld", w)
        RX.notify("travel world " .. tostring(w))
    end },
    { Text = "Refresh", Func = function() RX.notify("worlds refreshed") end },
})

local WorldStatus = UI:StatusBox(WorldTab, "Right", "Status", "activity")
ui.wTiles = UI.Tiles(WorldStatus, {
    Columns = 3,
    Items = {
        { Key = "world", Label = "World", Value = "1" },
        { Key = "unlocked", Label = "Unlocked", Value = "1" },
        { Key = "furthest", Label = "Best Shot", Value = "0" },
    },
})
ui.wNote = UI.Row(WorldStatus, { Label = "World", Value = "—" })
ui.wCap = UI.Row(WorldStatus, { Label = "Forge Cap", Value = "—" })
ui.wDone = UI.Row(WorldStatus, { Label = "Completed", Value = "—" })
ui.wHatchWorld = UI.Row(WorldStatus, { Label = "Egg World", Value = "—", Last = true })

--// ===================== REWARDS TAB =====================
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
ui.autoFirstToggle = RewardsBox:AddToggle("AutoFirst", {
    Text = "Auto First Scoops",
    Default = S.autoFirst,
    Callback = function(v)
        if S._applying then return end
        S.autoFirst = v == true
        RX.savePrefs()
    end,
})
ui.autoGiftToggle = RewardsBox:AddToggle("AutoGift", {
    Text = "Auto Free Gift",
    Default = S.autoGift,
    Callback = function(v)
        if S._applying then return end
        S.autoGift = v == true
        RX.savePrefs()
    end,
})
ui.codeInput = RewardsBox:AddInput("Code", {
    Text = "Code",
    Default = S.code,
    Placeholder = "code",
    ClearTextOnFocus = false,
    AllowEmpty = true,
    Callback = function(text)
        S.code = tostring(text or "")
        RX.savePrefs()
    end,
})
UI.ButtonRow(RewardsBox, {
    { Text = "Redeem", Func = function()
        local code = tostring(S.code or ""):gsub("%s+", "")
        if code == "" then RX.notify("type a code") return end
        RX.fire("RedeemCode", string.sub(code, 1, 50))
        RX.notify("code sent")
    end },
    { Text = "Check Gift", Func = function()
        task.spawn(function() pcall(RX.giftCheck) end)
    end },
})

local RewardsStatus = UI:StatusBox(RewardsTab, "Right", "Status", "activity")
ui.rDaily = UI.Row(RewardsStatus, { Label = "Daily", Value = "—" })
ui.rFirst = UI.Row(RewardsStatus, { Label = "First Scoops", Value = "—" })
ui.rGift = UI.Row(RewardsStatus, { Label = "Free Gift", Value = "—" })
ui.rBoost = UI.Row(RewardsStatus, { Label = "Cash Boost", Value = "—" })
ui.rMessage = UI.Row(RewardsStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== PLAYER TAB =====================
local PlayerTab = Window:AddTab("Player", "user")
local PlayerBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
ui.antiAfkToggle = PlayerBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v)
        if S._applying then return end
        S.antiAfk = v == true
        RX.savePrefs()
    end,
})
UI.ButtonRow(PlayerBox, {
    { Text = "To Pad", Func = function()
        local plot = RX.plot()
        if not plot then RX.notify("no plot") return end
        local pad = plot:FindFirstChild(S.padMode == "Scoop" and "ScoopSpot" or "ForgeSpot")
        if pad then RX.tp(pad.Position) RX.notify("to pad") end
    end },
    { Text = "To Cannon", Func = function()
        local plot = RX.plot()
        local anchor = plot and plot:FindFirstChild("CannonAnchor")
        if anchor then RX.tp(anchor.Position) RX.notify("to cannon") end
    end },
})
UI.ButtonRow(PlayerBox, {
    { Text = "Rejoin", Func = function()
        if queue_on_teleport then
            pcall(queue_on_teleport, "loadstring(game:HttpGet('" .. SCRIPT_URL .. "'))()")
        end
        pcall(function() game:GetService("TeleportService"):Teleport(game.PlaceId) end)
    end },
    { Text = "Save", Func = function()
        RX.savePrefs()
        RX.notify("prefs saved")
    end },
})

local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Status", "activity")
ui.plTiles = UI.Tiles(PlayerStatus, {
    Columns = 2,
    Items = {
        { Key = "cash", Label = "Cash", Value = "0" },
        { Key = "scoop", Label = "Scoop", Value = "0" },
        { Key = "shots", Label = "Shots", Value = "0" },
        { Key = "rate", Label = "Cash/h", Value = "0" },
    },
})
ui.plMsg = UI.Row(PlayerStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== CONFIG TAB =====================
local ConfigTab = Window:AddTab("Config", "settings")
local ConfigBox = UI:ControlBox(ConfigTab, "Left", "Config", "settings")
UI.ButtonRow(ConfigBox, {
    { Text = "Save", Func = function() RX.savePrefs() RX.notify("prefs saved") end },
    { Text = "Reload UI", Func = function()
        task.spawn(function()
            local src = nil
            local ok = pcall(function()
                src = readfile("FrutuosoHUB/games/blast_through_buildings.lua")
            end)
            if ok and type(src) == "string" and #src > 1000 then
                local fn = loadstring(src, "=FrutuosoBlast")
                if fn then pcall(fn) end
            end
        end)
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Unload", Func = function()
        local st = P.PlayerGui:FindFirstChild("FrutuosoBlastState")
        local c = st and st:FindFirstChild("FrutuosoBlastControl")
        if c then pcall(function() c:Invoke("Unload") end) end
    end },
    { Text = "Copy Game URL", Func = function()
        if type(setclipboard) == "function" then
            pcall(setclipboard, "https://www.roblox.com/games/" .. tostring(PLACE_ID))
        end
        RX.notify("url copied")
    end },
})
UI.ButtonRow(ConfigBox, {
    { Text = "Copy Script URL", Func = function()
        if type(setclipboard) == "function" then pcall(setclipboard, SCRIPT_URL) end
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
        if ui.autoFireToggle then ui.autoFireToggle:SetValue(S.autoFire) end
        if ui.autoPadToggle then ui.autoPadToggle:SetValue(S.autoPad) end
        if ui.autoForgeToggle then ui.autoForgeToggle:SetValue(S.autoForge) end
        if ui.autoCraftToggle then ui.autoCraftToggle:SetValue(S.autoCraft) end
        if ui.autoHatchToggle then ui.autoHatchToggle:SetValue(S.autoHatch) end
        if ui.autoEquipToggle then ui.autoEquipToggle:SetValue(S.autoEquip) end
        if ui.autoEvolveToggle then ui.autoEvolveToggle:SetValue(S.autoEvolve) end
        if ui.autoIndexToggle then ui.autoIndexToggle:SetValue(S.autoIndex) end
        if ui.autoBallToggle then ui.autoBallToggle:SetValue(S.autoBall) end
        if ui.autoDailyToggle then ui.autoDailyToggle:SetValue(S.autoDaily) end
        if ui.autoFirstToggle then ui.autoFirstToggle:SetValue(S.autoFirst) end
        if ui.autoGiftToggle then ui.autoGiftToggle:SetValue(S.autoGift) end
        if ui.antiAfkToggle then ui.antiAfkToggle:SetValue(S.antiAfk) end
        if ui.scrapGoalSlider then ui.scrapGoalSlider:SetValue(S.scrapGoal) end
    end)
    S._applying = false
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoBlastState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoBlastControl"
control.Parent = stateGui
getgenv().__FrutuosoBlastControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    pcall(function() RX.stopMove() end)
    pcall(function() UI:Destroy() end)
    if rawget(getgenv(), "__FrutuosoBlastControl") == control then
        getgenv().__FrutuosoBlastControl = nil
    end
    if rawget(getgenv(), "__frutuosoBlastDebug") then
        getgenv().__frutuosoBlastDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.stopMove = function()
    local _, hrp, hum = RX.char()
    if hum and hrp then pcall(function() hum:MoveTo(hrp.Position) end) end
end

RX.statusTable = function()
    local plot = RX.plot()
    return {
        ok = true,
        alive = S.alive,
        autoFire = S.autoFire,
        autoPad = S.autoPad,
        padMode = S.padMode,
        stationSeconds = S.stationSeconds,
        autoForge = S.autoForge,
        autoCraft = S.autoCraft,
        scrapGoal = S.scrapGoal,
        scrapBalance = RX.craftInfo().balance,
        goalOn = S.goalOn,
        goalDone = S.goalDone,
        goalNote = S.goalNote,
        cashReserve = S.cashReserve,
        autoHatch = S.autoHatch,
        eggId = S.eggId,
        autoEquip = S.autoEquip,
        autoEvolve = S.autoEvolve,
        autoIndex = S.autoIndex,
        canEvolve = S.canEvolve,
        indexFound = S.indexFound,
        indexClaimed = S.indexClaimed,
        indexTotal = S.indexTotal,
        autoBall = S.autoBall,
        autoDaily = S.autoDaily,
        autoGift = S.autoGift,
        autoFirst = S.autoFirst,
        worldId = S.worldId,
        antiAfk = S.antiAfk,
        phase = S.phase,
        stage = S.stage,
        message = S.message,
        shots = S.shots,
        crafts = S.crafts,
        hatches = S.hatches,
        cash = RX.cash(),
        scoop = RX.scoop(),
        powder = RX.powder(),
        world = RX.worldNow(),
        worldUnlocked = RX.worldUnlocked(),
        ball = tostring(P:GetAttribute("Ball") or ""),
        station = tostring(P:GetAttribute("Station") or ""),
        shotActive = P:GetAttribute("ShotActive") == true,
        forgeLevel = plot and tonumber(plot:GetAttribute("ForgeLevel")) or 0,
        craftProgress = plot and tostring(plot:GetAttribute("CannonWorkshopProgress") or "") or "",
        pets = #RX.petList(),
        equippedPets = #RX.equippedPets(),
        petMult = tonumber(P:GetAttribute("PetMult")) or 0,
        cashPerHour = S.cashPerHour,
        forgeNote = S.forgeNote,
        gift = S.gift,
        hatchNote = S.hatchNote,
        ballNote = S.ballNote,
        loopErr = S.loopErr,
        prefsFile = S.prefsFile,
    }
end

control.OnInvoke = function(cmd, arg)
    local ok, res = pcall(function()
        if cmd == "Status" then
            return RX.statusTable()
        elseif cmd == "Start" then
            S.autoFire = true
            S.autoPad = true
            RX.applyUI()
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Stop" then
            S.autoFire = false
            S.autoPad = false
            S.autoHatch = false
            S.autoBall = false
            RX.applyUI()
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoFire" then S.autoFire = v == true
                    elseif k == "autoPad" then S.autoPad = v == true
                    elseif k == "padMode" then
                        S.padMode = tostring(v) == "Scoop" and "Scoop" or "Train"
                        S.padTpAt = 0
                    elseif k == "stationSeconds" then
                        S.stationSeconds = math.clamp(tonumber(v) or 4, 1, 15)
                    elseif k == "autoForge" then S.autoForge = v == true
                    elseif k == "autoCraft" then S.autoCraft = v == true
                    elseif k == "scrapGoal" then
                        S.scrapGoal = math.clamp(tonumber(v) or 0, 0, 500)
                    elseif k == "cashReserve" then
                        S.cashReserve = math.max(0, tonumber(v) or 0)
                    elseif k == "autoHatch" then
                        S.autoHatch = v == true
                        S.hatchStage = nil
                    elseif k == "eggId" then S.eggId = tostring(v)
                    elseif k == "autoEquip" then
                        S.autoEquip = v == true
                        S.petsRaw = ""
                    elseif k == "autoEvolve" then S.autoEvolve = v == true
                    elseif k == "autoIndex" then S.autoIndex = v == true
                    elseif k == "autoBall" then
                        S.autoBall = v == true
                        S.ballStage = nil
                    elseif k == "autoDaily" then S.autoDaily = v == true
                    elseif k == "autoGift" then S.autoGift = v == true
                    elseif k == "autoFirst" then S.autoFirst = v == true
                    elseif k == "worldId" then S.worldId = math.clamp(tonumber(v) or 1, 1, 5)
                    elseif k == "antiAfk" then S.antiAfk = v == true
                    elseif k == "code" then
                        S.code = tostring(v)
                        if ui.codeInput then
                            pcall(function() ui.codeInput:SetValue(S.code) end)
                        end
                    end
                end
            end
            RX.applyUI()
            RX.savePrefs()
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "shoot" then
                local plot = RX.plot()
                local prompt = plot and plot:FindFirstChild("CannonAnchor")
                local pr = prompt and prompt:FindFirstChild("Fire")
                if not pr then return { ok = false, error = "no cannon" } end
                fireproximityprompt(pr)
                return { ok = true }
            end
            if action == "hatch" then
                local egg = RX.eggDef(type(arg) == "table" and arg.eggId or S.eggId)
                if not egg then return { ok = false, error = "no egg" } end
                RX.fire("HatchEgg", egg.id, 1)
                return { ok = true, egg = egg.id }
            end
            if action == "equipbest" then
                RX.fire("EquipBest")
                return { ok = true }
            end
            if action == "evolveall" then
                RX.fire("EvolveAllPets")
                return { ok = true, ready = S.canEvolve }
            end
            if action == "claimindex" then
                RX.fire("ClaimIndex")
                return { ok = true, pending = math.max(0, S.indexFound - S.indexClaimed) }
            end
            if action == "upgrade" then
                local plot = RX.plot()
                local level = plot and tonumber(plot:GetAttribute("ForgeLevel")) or 0
                RX.fire("UpgradeForge", level)
                return { ok = true, level = level, price = RX.forgeNext(level) }
            end
            if action == "claimdaily" then
                local day = tonumber(P:GetAttribute("DailyDay")) or 0
                local idx = (day % 7) + 1
                RX.fire("ClaimDaily", idx)
                return { ok = true, index = idx }
            end
            if action == "travel" then
                local w = tonumber(type(arg) == "table" and arg.world or S.worldId) or 1
                if w > RX.worldUnlocked() then
                    return { ok = false, error = "world locked", unlocked = RX.worldUnlocked() }
                end
                RX.fire("TravelWorld", w)
                return { ok = true, world = w }
            end
            if action == "redeem" then
                local code = tostring(type(arg) == "table" and arg.code or S.code or "")
                code = string.gsub(code, "%s+", "")
                if code == "" then return { ok = false, error = "empty code" } end
                RX.fire("RedeemCode", string.sub(code, 1, 50))
                return { ok = true, code = code }
            end
            if action == "gift" then
                RX.giftCheck()
                return { ok = true, gift = S.gift }
            end
            if action == "refresh" then
                S.M.eggs = nil
                S.M.balls = nil
                return { ok = true }
            end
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
RX.applyUI()
pcall(function()
    if ui.padDropdown then ui.padDropdown:SetValue(S.padMode) end
    if ui.stationSlider then ui.stationSlider:SetValue(S.stationSeconds) end
    if ui.reserveSlider then ui.reserveSlider:SetValue(S.cashReserve / 1e9) end
    if ui.codeInput then ui.codeInput:SetValue(S.code) end
    if ui.worldDropdown then
        local wi = math.clamp(tonumber(S.worldId) or 1, 1, 5)
        ui.worldDropdown:SetValue(RX.worldLabel(wi))
    end
    if ui.eggDropdown then
        for i, e in ipairs(RX.eggsList()) do
            if e.id == S.eggId then
                ui.eggDropdown:SetValue(eggNames[i])
                break
            end
        end
    end
end)
RX.antiAfkInit()
pcall(RX.hookEvents)
S.sessionAt = os.clock()
getgenv().__frutuosoBlastDebug = { RX = RX, S = S, ui = ui }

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
        local okC, errC = pcall(RX.farmTick)
        if not okC then S.loopErr = "farm: " .. tostring(errC) end
        task.wait(0.15)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.hatchTick)
        if not okC then S.loopErr = "hatch: " .. tostring(errC) end
        task.wait(0.2)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.petsTick)
        if not okC then S.loopErr = "pets: " .. tostring(errC) end
        task.wait(0.4)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.ballTick)
        if not okC then S.loopErr = "ball: " .. tostring(errC) end
        task.wait(0.3)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.goalTick)
        if not okC then S.loopErr = "goal: " .. tostring(errC) end
        task.wait(0.2)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.forgeTick)
        if not okC then S.loopErr = "forge: " .. tostring(errC) end
        task.wait(0.5)
    end
end)

task.spawn(function()
    while S.alive do
        local okC, errC = pcall(RX.rewardsTick)
        if not okC then S.loopErr = "rewards: " .. tostring(errC) end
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

print("[Frutuoso HUB] BLAST Through Buildings loaded (" .. tostring(game.PlaceId) .. ")")
