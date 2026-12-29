-- [[ Frutuoso HUB - GOOF [HORROR] ]]
-- Official GOOF [HORROR] script (Lobby 115294138309655 · Main Game 124370608654419) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Farm (auto escape + token loop) · ESP · Tools · Player · Lobby · Config
-- Headless control: ScreenGui FrutuosoGoofState > BindableFunction FrutuosoGoofControl
--   Status · Configure · Start · Stop · Goto · Fire · Unload

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local P = Players.LocalPlayer

local MATCH_PLACE = 124370608654419
local LOBBY_PLACE = 115294138309655
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/goof_horror.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoGoofState")
        if state then
            local c = state:FindFirstChild("FrutuosoGoofControl")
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
    pcall(function()
        if type(clear_teleport_queue) == "function" then clear_teleport_queue() end
    end)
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

--// ===================== STATE =====================
local S = {
    alive = true,
    placeId = game.PlaceId,
    isMatch = game.PlaceId == MATCH_PLACE,
    isLobby = game.PlaceId == LOBBY_PLACE,
    auto = false,
    autoPlayAgain = false,
    autoSearch = true,
    autoShoot = true,
    autoQueue = false,
    autoBreath = false,
    autoTaser = false,
    autoHide = false,
    antiAfk = true,
    autoReconnect = true,
    resetNoAmmo = false,
    antiAfkCount = 0,
    reconnecting = false,
    ammoResets = 0,
    lastAmmoReset = 0,
    phase = "idle",
    message = "",
    visited = {},
    sweepList = nil,
    sweepIdx = 1,
    sweepAt = 0,
    nextShot = 0,
    nextTaser = 0,
    nextTick = 0,
    endingSeen = false,
    playedAgain = false,
    rounds = 0,
    runStart = nil,
    tokensStart = tonumber(P:GetAttribute("Tokens")) or 0,
    tokensNow = tonumber(P:GetAttribute("Tokens")) or 0,
    tokensRun = 0,
    earned = 0,
    startedAt = os.time(),
    shots = 0,
    hides = 0,
    esp = { gofan = true, players = false, drawers = false, parts = true, stations = false, hides = false, distance = 250 },
    speed = 0,
    jump = 0,
    fullbright = false,
    fbOrig = nil,
    hiding = false,
    prefsFile = "FrutuosoGoof/prefs.json",
    reloadQueued = false,
    connections = {},
    drawings = {},
    lobbyPick = "Elevator1",
    lastRoundReset = 0,
}

local PREF_KEYS = { "auto", "autoPlayAgain", "autoSearch", "autoShoot", "autoQueue", "autoBreath", "autoTaser", "autoHide", "antiAfk", "autoReconnect", "resetNoAmmo" }
local DRAWER_PARTS = { "Barrel", "Slide", "Grip", "Trigger" }
local ALL_PARTS = { "Barrel", "Slide", "Grip", "Trigger", "Bullets" }
local HIDE_ACTIONS = { "Bathtub", "Under Bed", "Wardrobe" }

local RX = {}
local ui = {}
local CFG = {
    benchFallback = Vector3.new(55.68, 6.57, -12),
    safeFallback = Vector3.new(-9.96, 7.39, -28.56),
    drawerOffsets = { Vector3.new(0, 2.6, 0), Vector3.new(0, 1.8, 2.4), Vector3.new(0, 1.8, -2.4) },
}

--// ===================== GENERAL HELPERS =====================
RX.char = function()
    local ch = P.Character
    if not ch then return nil end
    local root = ch:FindFirstChild("HumanoidRootPart")
    local hum = ch:FindFirstChildOfClass("Humanoid")
    if not root or not hum then return nil end
    return ch, root, hum
end

RX.tp = function(pos, lookAt)
    local ch, root = RX.char()
    if not root then return false end
    local ok = pcall(function()
        if lookAt then
            root.CFrame = CFrame.lookAt(pos, lookAt)
        else
            root.CFrame = CFrame.new(pos)
        end
    end)
    if ok then pcall(function() root.AssemblyLinearVelocity = Vector3.zero end) end
    return ok
end

RX.floorY = function(pos)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Include
    local worldParts = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") and d.CanCollide then
            local name = d:GetFullName()
            if name:find("HotelHallways") or name:find("HotelLobby") or name:find("Terrain") then
                worldParts[#worldParts + 1] = d
            end
        end
        if #worldParts > 400 then break end
    end
    params.FilterDescendantsInstances = worldParts
    local hit = workspace:Raycast(pos + Vector3.new(0, 4, 0), Vector3.new(0, -80, 0), params)
    if hit then return hit.Position.Y end
    return nil
end

RX.promptFire = function(prompt)
    if not prompt then return false end
    local ok = pcall(function() fireproximityprompt(prompt) end)
    return ok
end

RX.drawerPromptPos = function(prompt)
    local p = prompt and prompt.Parent
    if p and p:IsA("BasePart") then return p.Position end
    local pp = p and p.Parent
    if pp and pp:IsA("BasePart") then return pp.Position end
    local box = pp and pp:FindFirstChild("DrawerBox")
    if box and box:IsA("BasePart") then return box.Position end
    return nil
end

RX.gofan = function()
    local m = workspace:FindFirstChild("Monster")
    if not m then return nil end
    for _, g in ipairs(m:GetChildren()) do
        if g:IsA("Model") and g.Name:sub(1, 5) == "Gofan" then
            return g
        end
    end
    return nil
end

RX.gofanAlive = function(g)
    if not g then return nil end
    if g:GetAttribute("State") == "Dead" then return nil end
    local root = g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart
    if not root then return nil end
    return root, g
end

RX.bench = function()
    local lobby = workspace:FindFirstChild("HotelLobby")
    return lobby and lobby:FindFirstChild("CraftingBench")
end

RX.benchPrompt = function()
    local bench = RX.bench()
    if not bench then return nil, nil end
    local holder = bench:FindFirstChild("PromptHolder")
    local prompt = holder and holder:FindFirstChildOfClass("ProximityPrompt")
    local pos = nil
    if holder and holder:IsA("BasePart") then
        pos = holder.Position
    else
        local part = bench:FindFirstChildWhichIsA("BasePart", true)
        pos = part and part.Position or CFG.benchFallback
    end
    return prompt, pos
end

RX.safe = function()
    local lobby = workspace:FindFirstChild("HotelLobby")
    local rec = lobby and lobby:FindFirstChild("Reception")
    return rec and rec:FindFirstChild("FrontDeskSafe")
end

RX.safePromptInfo = function()
    local safe = RX.safe()
    if not safe then return nil, nil end
    local body = safe:FindFirstChild("Body")
    local att = body and body:FindFirstChild("SafePromptAttachment")
    local prompt = att and att:FindFirstChild("SafePrompt")
    return prompt, safe
end

RX.carryingList = function()
    local out = {}
    local raw = P:GetAttribute("Carrying") or ""
    for _, name in ipairs(string.split(raw, ",")) do
        if name ~= "" then out[#out + 1] = name end
    end
    return out
end

RX.hasPart = function(name)
    local bench = RX.bench()
    if bench and bench:GetAttribute("Has_" .. name) == true then return true end
    for _, n in ipairs(RX.carryingList()) do
        if n == name then return true end
    end
    for _, m in ipairs(workspace:GetChildren()) do
        if m.Name == "GunPart_" .. name then return true end
    end
    return false
end

RX.partsCount = function()
    local n = 0
    for _, name in ipairs(ALL_PARTS) do
        if RX.hasPart(name) then n = n + 1 end
    end
    return n
end

RX.missingDrawerParts = function()
    local list = {}
    for _, name in ipairs(DRAWER_PARTS) do
        if not RX.hasPart(name) then list[#list + 1] = name end
    end
    return list
end

RX.readCode = function()
    local ws = workspace
    local found = ws:GetAttribute("SafeCode")
    if found then return tostring(found) end
    local scw = ws:FindFirstChild("SafeCodeWriting")
    if not scw then return nil end
    local digits = {}
    local gui = scw:FindFirstChild("SurfaceGui")
    if gui then
        for _, d in ipairs(gui:GetChildren()) do
            if d:IsA("TextLabel") and d.Text ~= "" then
                local t = d.Text:gsub("%s", "")
                if t ~= "" then digits[#digits + 1] = t end
            end
        end
    end
    if #digits > 0 then return table.concat(digits) end
    return nil
end

RX.tokenCount = function()
    return tonumber(P:GetAttribute("Tokens")) or 0
end

RX.notify = function(text)
    S.message = tostring(text)
end

RX.findGunPartModel = function()
    for _, m in ipairs(workspace:GetChildren()) do
        if m.Name:sub(1, 8) == "GunPart_" then
            local main = m:FindFirstChild("Main")
            local prompt = main and main:FindFirstChildOfClass("ProximityPrompt")
            if main and prompt then return m, main, prompt end
        end
    end
    return nil
end

RX.gunTool = function()
    local ch = P.Character
    local bp = P:FindFirstChild("Backpack")
    local gun = ch and ch:FindFirstChild("Gun")
    if gun then return gun end
    gun = bp and bp:FindFirstChild("Gun")
    return gun
end

RX.findTool = function(attr)
    local ch = P.Character
    local bp = P:FindFirstChild("Backpack")
    for _, box in ipairs({ ch, bp }) do
        if box then
            for _, t in ipairs(box:GetChildren()) do
                if t:IsA("Tool") and t:GetAttribute(attr) then return t end
            end
        end
    end
    return nil
end

--// ===================== PREFS (survive teleport/rejoin) =====================
RX.loadPrefs = function()
    pcall(function()
        if type(isfile) == "function" and isfile(S.prefsFile) then
            local raw = readfile(S.prefsFile)
            local data = game:GetService("HttpService"):JSONDecode(raw)
            if type(data) == "table" then
                for _, k in ipairs(PREF_KEYS) do
                    if type(data[k]) == "boolean" then S[k] = data[k] end
                end
            end
        end
    end)
end

RX.savePrefs = function()
    pcall(function()
        if type(makefolder) == "function" then pcall(makefolder, "FrutuosoGoof") end
        local data = {}
        for _, k in ipairs(PREF_KEYS) do data[k] = S[k] == true end
        if type(writefile) == "function" then
            writefile(S.prefsFile, game:GetService("HttpService"):JSONEncode(data))
        end
    end)
end

RX.anyAuto = function()
    return S.auto or S.autoPlayAgain or S.autoQueue
end

RX.ensureReloadQueue = function(force)
    if not force and not RX.anyAuto() then
        if S.reloadQueued then
            pcall(function()
                if type(clear_teleport_queue) == "function" then clear_teleport_queue() end
            end)
            S.reloadQueued = false
        end
        return
    end
    if S.reloadQueued then return end
    if type(queue_on_teleport) ~= "function" then return end
    local src = "task.wait(1)\n"
        .. "local ok, body = pcall(function() return game:HttpGet(" .. string.format("%q", SCRIPT_URL) .. " .. \"?t=\" .. os.time()) end)\n"
        .. "if ok and type(body) == \"string\" and #body > 500 and not body:find(\"^404\") then\n"
        .. "    local fn, err = loadstring(body, \"=GoofHorror\")\n"
        .. "    if fn then task.spawn(fn) else warn(\"[Frutuoso HUB] GOOF reload: \" .. tostring(err)) end\n"
        .. "end\n"
    pcall(function() queue_on_teleport(src) end)
    S.reloadQueued = true
end

--// ===================== TELEPORTS =====================
RX.tpCodeWall = function()
    local scw = workspace:FindFirstChild("SafeCodeWriting")
    if not scw then return false end
    -- The wall has an Attachment marking the reading spot in front of the writing;
    -- standing near it is what sets workspace.SafeCodeFound on the server.
    local att = scw:FindFirstChild("Attachment")
    local target = att and att.WorldPosition or (scw.Position + scw.CFrame.LookVector * 4)
    local fy = RX.floorY(target)
    local pos = Vector3.new(target.X, (fy or (target.Y - 2.5)) + 3.0, target.Z)
    RX.tp(pos, scw.Position)
    return true
end

RX.tpSafe = function()
    local prompt, safe = RX.safePromptInfo()
    if not safe then return false end
    local body = safe:FindFirstChild("Body")
    local base = body and body.Position or CFG.safeFallback
    RX.tp(base + Vector3.new(0, 0.5, 4.5), base)
    return true
end

RX.tpBench = function()
    local prompt, pos = RX.benchPrompt()
    if not pos then return false end
    RX.tp(pos + Vector3.new(0, 2.4, 3.2), pos)
    return true
end

RX.tpElevator = function()
    local ez = workspace:FindFirstChild("EscapeZone", true)
    if ez then
        RX.tp(ez.Position)
        return true
    end
    local lobby = workspace:FindFirstChild("HotelLobby")
    local els = lobby and lobby:FindFirstChild("Elevators")
    local e1 = els and els:FindFirstChild("Elevator1")
    local cabin = e1 and e1:FindFirstChild("Cabin")
    local ez2 = cabin and cabin:FindFirstChild("EscapeZone")
    if ez2 then
        RX.tp(ez2.Position)
        return true
    end
    return false
end

RX.nearestHidePrompt = function(maxDist)
    local ch, root = RX.char()
    if not root then return nil end
    local best, bestD = nil, maxDist or 120
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and tostring(d.ActionText) == "Hide" then
            local part = d.Parent and d.Parent.Parent
            if part and part:IsA("BasePart") then
                local dist = (part.Position - root.Position).Magnitude
                if dist < bestD then best = d; bestD = dist end
            end
        end
    end
    return best
end

RX.hideNow = function()
    local prompt = RX.nearestHidePrompt(120)
    if not prompt then RX.notify("no hide spot"); return false end
    local part = prompt.Parent.Parent
    RX.tp(part.Position + Vector3.new(0, 2.5, 2.5), part.Position)
    task.wait(0.35)
    RX.promptFire(prompt)
    task.wait(0.4)
    return P:GetAttribute("Hiding") == true
end

--// ===================== ACTIONS =====================
RX.openSafeNow = function()
    local prompt = RX.safePromptInfo()
    if not prompt then RX.notify("no safe"); return false end
    RX.tpSafe()
    task.wait(0.4)
    if not prompt.Enabled then RX.notify("safe prompt locked"); return false end
    RX.promptFire(prompt)
    task.wait(0.7)
    return workspace:GetAttribute("SafeOpened") == true
end

RX.depositOrCraftNow = function()
    local prompt, pos = RX.benchPrompt()
    if not prompt then RX.notify("no workbench"); return false end
    RX.tpBench()
    task.wait(0.4)
    if not prompt.Enabled then RX.notify("bench prompt off"); return false end
    local actionBefore = prompt.ActionText
    RX.promptFire(prompt)
    task.wait(0.8)
    return actionBefore
end

RX.searchDrawerNow = function()
    local ch, root = RX.char()
    if not root then return false end
    local best, bestD, bestPos = nil, 1e9, nil
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d:GetAttribute("SearchSpot") and not S.visited[d] then
            local pos = RX.drawerPromptPos(d)
            if pos then
                local dist = (pos - root.Position).Magnitude
                if dist < bestD then best = d; bestD = dist; bestPos = pos end
            end
        end
    end
    if not best then RX.notify("all drawers searched"); return false end
    local before = P:GetAttribute("Carrying") or ""
    RX.tp(bestPos + Vector3.new(0, 2.6, 0))
    task.wait(0.3)
    if best.Enabled then RX.promptFire(best) end
    task.wait(0.5)
    S.visited[best] = true
    local after = P:GetAttribute("Carrying") or ""
    if after ~= before then RX.notify("found " .. after) end
    return true
end

RX.sweepStep = function()
    local ch, root = RX.char()
    if not root then return end
    local missing = RX.missingDrawerParts()
    if #missing == 0 then S.sweepList = nil; return end
    local now = os.clock()
    if not S.sweepList or now > S.sweepAt then
        local list = {}
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d:GetAttribute("SearchSpot") and d.Enabled and not S.visited[d] then
                local pos = RX.drawerPromptPos(d)
                if pos then list[#list + 1] = { p = d, pos = pos } end
            end
        end
        table.sort(list, function(a, b) return (a.pos - root.Position).Magnitude < (b.pos - root.Position).Magnitude end)
        S.sweepList = list
        S.sweepIdx = 1
        S.sweepAt = now + 8
    end
    local processed = 0
    while S.sweepList and S.sweepIdx <= #S.sweepList and processed < 2 do
        if #RX.missingDrawerParts() == 0 then S.sweepList = nil; break end
        local it = S.sweepList[S.sweepIdx]
        S.sweepIdx = S.sweepIdx + 1
        processed = processed + 1
        if it.p.Parent and it.p.Enabled and not S.visited[it.p] then
            local before = P:GetAttribute("Carrying") or ""
            local fired = false
            for _, off in ipairs(CFG.drawerOffsets) do
                RX.tp(it.pos + off)
                task.wait(0.26)
                if it.p.Enabled then
                    RX.promptFire(it.p)
                    fired = true
                    task.wait(0.42)
                    break
                end
            end
            if fired then
                S.visited[it.p] = true
                local after = P:GetAttribute("Carrying") or ""
                if after ~= before then RX.notify("found " .. after) end
            end
        end
    end
    if S.sweepList and S.sweepIdx > #S.sweepList then S.sweepList = nil end
end

RX.takeGunParts = function()
    local m, main, prompt = RX.findGunPartModel()
    if not m then return false end
    local before = P:GetAttribute("Carrying") or ""
    RX.tp(main.Position + Vector3.new(0, 2.4, 2.2), main.Position)
    task.wait(0.3)
    RX.promptFire(prompt)
    task.wait(0.45)
    local after = P:GetAttribute("Carrying") or ""
    if after ~= before then RX.notify("picked " .. tostring(m:GetAttribute("GunPart") or "")) end
    return true
end

RX.shootGofanNow = function()
    local ch, root, hum = RX.char()
    if not root then return false end
    local g = RX.gofan()
    local gro = RX.gofanAlive(g)
    if not gro then RX.notify("Gofan not alive"); return false end
    local gun = RX.gunTool()
    if not gun then RX.notify("no gun"); return false end
    if (tonumber(gun:GetAttribute("Ammo")) or 0) <= 0 then RX.notify("no ammo"); return false end
    if gun.Parent ~= ch and hum then
        pcall(function() hum:EquipTool(gun) end)
        task.wait(0.15)
    end
    local head = g:FindFirstChild("Head") or gro
    local target = head.Position
    local gp = gro.Position
    local chosen, origin
    for r = 9, 27, 4 do
        for a = 0, 7 do
            local ang = math.rad(a * 45)
            local cand = Vector3.new(gp.X + math.cos(ang) * r, gp.Y - 1.0, gp.Z + math.sin(ang) * r)
            local o = cand + Vector3.new(0, 1.5, 0)
            local params = RaycastParams.new()
            params.FilterType = Enum.RaycastFilterType.Exclude
            params.FilterDescendantsInstances = { ch }
            local hit = workspace:Raycast(o, target - o, params)
            if not hit then
                chosen = cand
                origin = o
                break
            end
        end
        if chosen then break end
    end
    if not chosen then RX.notify("no line of sight"); return false end
    root.CFrame = CFrame.lookAt(chosen, target)
    task.wait(0.08)
    local dir = (target - origin).Unit
    pcall(function() RS.GunRemotes.Shoot:FireServer(origin, dir) end)
    S.shots = S.shots + 1
    RX.notify("shot Gofan")
    return true
end

RX.escapeNow = function()
    return RX.tpElevator()
end

RX.whistleNow = function()
    pcall(function() RS.GofanRemotes.Whistle:FireServer() end)
    RX.notify("whistle")
end

RX.drinkColaNow = function()
    local cola = RX.findTool("GofanCola")
    if not cola then RX.notify("no cola"); return false end
    local ok = pcall(function() RS.ColaRemotes.Drink:FireServer() end)
    RX.notify(ok and "drinking cola" or "cola failed")
    return ok
end

RX.aimAtGofan = function(remote)
    local ch, root, hum = RX.char()
    if not root then return false end
    local g = RX.gofan()
    local gro = RX.gofanAlive(g)
    if not gro then RX.notify("Gofan not alive"); return false end
    local head = g:FindFirstChild("Head") or gro
    local target = head.Position
    local origin = root.Position + Vector3.new(0, 1.5, 0)
    local dir = (target - origin).Unit
    local ok = pcall(function() remote:FireServer(origin, dir) end)
    return ok
end

RX.taserNow = function()
    local taser = RX.findTool("Taser")
    if not taser then RX.notify("no taser"); return false end
    local ch, root, hum = RX.char()
    if hum and taser.Parent ~= ch then pcall(function() hum:EquipTool(taser) end); task.wait(0.15) end
    local ok = RX.aimAtGofan(RS.TaserRemotes.Fire)
    RX.notify(ok and "taser fired" or "taser failed")
    return ok
end

RX.boogieNow = function()
    local bomb = RX.findTool("BoogieBomb")
    if not bomb then RX.notify("no boogie bomb"); return false end
    local ch, root, hum = RX.char()
    if hum and bomb.Parent ~= ch then pcall(function() hum:EquipTool(bomb) end); task.wait(0.15) end
    local ok = RX.aimAtGofan(RS.BoogieRemotes.Throw)
    RX.notify(ok and "boogie thrown" or "boogie failed")
    return ok
end

RX.becomeGofanNow = function()
    local ok = pcall(function() RS.GofanRemotes.BecomeGoof:FireServer() end)
    RX.notify(ok and "become Gofan requested" or "become failed")
    return ok
end

RX.leaveHideNow = function()
    pcall(function() RS.GofanRemotes.HideAction:FireServer("Leave") end)
    S.hiding = false
    RX.notify("left hide spot")
end

RX.playAgainNow = function()
    local ok = pcall(function() RS.GunRemotes.EndPlayAgain:FireServer() end)
    if ok then
        S.playedAgain = true
        RX.notify("play again")
    end
    return ok
end

RX.lobbyEnter = function(name)
    local lobby = workspace:FindFirstChild("Lobby")
    local els = lobby and lobby:FindFirstChild("Elevators")
    local e = els and els:FindFirstChild(name)
    local zone = e and e:FindFirstChild("Zone")
    if not zone then RX.notify("elevator not found"); return false end
    RX.tp(Vector3.new(zone.Position.X, zone.Position.Y - 1, zone.Position.Z))
    return true
end

RX.lobbyLeave = function()
    pcall(function()
        local rem = RS:FindFirstChild("LobbyRemotes")
        if rem and rem:FindFirstChild("LeaveElevator") then rem.LeaveElevator:FireServer() end
    end)
end

--// ===================== ROUND RESET / STATE READ =====================
RX.roundInfo = function()
    local ws = workspace
    local bench = RX.bench()
    local gofan = RX.gofan()
    local gro, gModel = RX.gofanAlive(gofan)
    local gun = RX.gunTool()
    local _, myRoot = RX.char()
    local info = {
        codeFound = ws:GetAttribute("SafeCodeFound") == true,
        safeOpened = ws:GetAttribute("SafeOpened") == true,
        gofanDefeated = ws:GetAttribute("GofanDefeated") == true,
        elevatorOpen = ws:GetAttribute("ElevatorOpen") == true,
        code = RX.readCode() or "",
        benchCount = bench and (tonumber(bench:GetAttribute("PartCount")) or 0) or 0,
        gunOut = bench and bench:GetAttribute("GunOut") == true or false,
        carrying = P:GetAttribute("Carrying") or "",
        parts = RX.partsCount(),
        gun = gun ~= nil,
        ammo = gun and (tonumber(gun:GetAttribute("Ammo")) or 0) or 0,
        gofanState = gofan and gofan:GetAttribute("State") or "none",
        gofanDist = (gro and myRoot) and math.floor((gro.Position - myRoot.Position).Magnitude) or -1,
        lives = tonumber(P:GetAttribute("Lives")) or 0,
        tokens = RX.tokenCount(),
        tokensRun = tonumber(P:GetAttribute("TokensRun")) or 0,
        hiding = P:GetAttribute("Hiding") == true,
        spectating = P:GetAttribute("Spectating") == true,
        gofanTarget = gofan and gofan:GetAttribute("ChaseTarget") or 0,
    }
    info.chasingMe = info.gofanTarget == P.UserId
    return info
end

RX.resetRound = function()
    S.visited = {}
    S.sweepList = nil
    S.sweepIdx = 1
    S.endingSeen = false
    S.playedAgain = false
    S.deathAgainFired = false
    S.nextShot = 0
    S.phase = "idle"
end

RX.checkRoundReset = function()
    if not S.isMatch then return end
    local rs = workspace:GetAttribute("RunStartedAt")
    if rs ~= nil and rs ~= S.runStart then
        S.runStart = rs
        RX.resetRound()
    end
end

--// ===================== ANTI AFK / AUTO RECONNECT / OUT OF AMMO =====================
-- Roblox kicks after 20 min without input. Players.LocalPlayer.Idled fires after ~2 min idle:
-- a VirtualUser click there resets the idle timer.
RX.hookAntiAfk = function()
    local okVU, VU = pcall(function() return game:GetService("VirtualUser") end)
    S.connections[#S.connections + 1] = P.Idled:Connect(function()
        if not S.antiAfk or not S.alive then return end
        if okVU and VU then
            pcall(function()
                VU:CaptureController()
                VU:ClickButton2(Vector2.new())
            end)
        end
        S.antiAfkCount = S.antiAfkCount + 1
    end)
end

-- Disconnected / kicked (the "Disconnected" error prompt): teleport back to the lobby with the
-- HUB queued to load again (queue_on_teleport), retrying every 8 s.
RX.rejoin = function(reason)
    if S.reconnecting or not S.autoReconnect or not S.alive then return end
    S.reconnecting = true
    S.message = "disconnected: " .. tostring(reason):sub(1, 80) .. " - reconnecting"
    pcall(RX.ensureReloadQueue, true)
    task.spawn(function()
        local TS = game:GetService("TeleportService")
        for _ = 1, 15 do
            pcall(function() TS:Teleport(LOBBY_PLACE, P) end)
            task.wait(8)
        end
        S.reconnecting = false
    end)
end

RX.hookReconnect = function()
    local GS = game:GetService("GuiService")
    S.connections[#S.connections + 1] = GS.ErrorMessageChanged:Connect(function()
        local msg = ""
        pcall(function() msg = GS:GetErrorMessage() end)
        if msg ~= "" then RX.rejoin(msg) end
    end)
    pcall(function()
        local overlay = game:GetService("CoreGui"):FindFirstChild("RobloxPromptGui")
        overlay = overlay and overlay:FindFirstChild("promptOverlay")
        if overlay then
            S.connections[#S.connections + 1] = overlay.ChildAdded:Connect(function(child)
                if child.Name == "ErrorPrompt" then RX.rejoin("error prompt") end
            end)
        end
    end)
end

-- Out of ammo with Gofan still up: reset the character so the gun drops as parts, then the
-- pipeline picks them up and crafts a full gun again. Only with 2+ lives left (never makes you
-- a spectator) and at most once every 8 s.
RX.resetForAmmo = function(info)
    if not S.resetNoAmmo then return false end
    if (info.lives or 0) < 2 or info.gofanDefeated or info.gofanState == "Dead" then return false end
    if os.clock() - S.lastAmmoReset < 8 then return true end
    local _, _, hum = RX.char()
    if not hum then return false end
    S.lastAmmoReset = os.clock()
    S.ammoResets = S.ammoResets + 1
    RX.notify("out of ammo - resetting")
    pcall(function() hum:ChangeState(Enum.HumanoidStateType.Dead) end)
    pcall(function() hum.Health = 0 end)
    return true
end

--// ===================== MAIN MATCH PIPELINE =====================
RX.autoTaserStep = function()
    if not S.autoTaser then return end
    if os.clock() < S.nextTaser then return end
    local info = RX.roundInfo()
    if info.gofanState == "Dead" or info.gofanDefeated then return end
    if not (info.chasingMe or (info.gofanDist >= 0 and info.gofanDist < 28)) then return end
    if not RX.findTool("Taser") then return end
    if RX.taserNow() then S.nextTaser = os.clock() + 2.5 end
end

RX.autoHideStep = function()
    if not S.autoHide or S.auto then return end
    local info = RX.roundInfo()
    if info.hiding then
        if info.gofanDefeated or (not info.chasingMe and (info.gofanDist < 0 or info.gofanDist > 55)) then
            RX.leaveHideNow()
        end
        return
    end
    if info.chasingMe or (info.gofanDist >= 0 and info.gofanDist < 22 and info.gofanState ~= "Dead") then
        if os.clock() - (S.lastHideTry or 0) < 3 then return end
        S.lastHideTry = os.clock()
        S.hiding = RX.hideNow()
    end
end

RX.matchTick = function()
    RX.checkRoundReset()
    local pg = P:FindFirstChild("PlayerGui")
    if not pg then return end
    local info = RX.roundInfo()

    -- Ending screen: token loop presses PLAY AGAIN
    local endingGui = pg:FindFirstChild("Ending")
    if endingGui and endingGui.Enabled then
        S.phase = "ending"
        RX.notify(S.playedAgain and "starting next round..." or "escaped")
        if not S.endingSeen then
            S.endingSeen = true
            S.rounds = S.rounds + 1
            S.tokensRun = info.tokensRun
        end
        if S.autoPlayAgain and not S.playedAgain then
            task.wait(1.0)
            RX.playAgainNow()
        end
        return
    end
    if S.endingSeen and endingGui and not endingGui.Enabled then
        S.endingSeen = false
        S.playedAgain = false
    end

    if info.spectating or info.lives <= 0 then
        S.phase = "dead"
        local lr = RS:FindFirstChild("LivesRemotes")
        if S.autoPlayAgain and lr and lr:GetAttribute("PlayAgainOpen") then
            if not S.deathAgainFired then
                S.deathAgainFired = true
                pcall(function() lr.PlayAgain:FireServer() end)
                RX.notify("out of lives - play again")
            end
        else
            S.deathAgainFired = false
            RX.notify("out of lives")
        end
        return
    end
    S.deathAgainFired = false

    RX.autoTaserStep()
    RX.autoHideStep()

    if not S.auto then
        S.phase = "idle"
        return
    end
    if info.hiding then
        RX.leaveHideNow()
        task.wait(0.2)
    end
    local ch, root, hum = RX.char()
    if not root then return end

    -- 1) Gofan down: run to the escape elevator
    if info.gofanDefeated or info.elevatorOpen then
        S.phase = "escape"
        RX.notify(RX.tpElevator() and "going to elevator" or "elevator not found")
        task.wait(0.35)
        return
    end

    -- 2) Gun in hand: shoot Gofan
    local gun = RX.gunTool()
    if gun and S.autoShoot and info.ammo <= 0 and info.gofanState ~= "Dead" then
        S.phase = "no ammo"
        if not RX.resetForAmmo(info) then RX.notify("out of ammo") end
        return
    end
    if gun and S.autoShoot then
        S.phase = "shoot"
        if os.clock() >= S.nextShot and info.gofanState ~= "Dead" then
            RX.shootGofanNow()
            S.nextShot = os.clock() + 0.75
        end
        return
    end

    -- 3) Workbench: deposit carried parts or craft the gun
    local prompt, pos = RX.benchPrompt()
    if prompt then
        local carry = info.carrying
        if prompt.ActionText == "Craft Gun" and info.benchCount >= 5 then
            S.phase = "craft"
            RX.notify("crafting gun")
            RX.depositOrCraftNow()
            return
        elseif carry ~= "" then
            S.phase = "bench"
            RX.notify("delivering parts")
            RX.depositOrCraftNow()
            return
        end
    end

    -- 4) Dropped gun part models (lost on death)
    local m, main, mprompt = RX.findGunPartModel()
    if m then
        S.phase = "pickup"
        RX.notify("picking up " .. tostring(m:GetAttribute("GunPart") or "part"))
        RX.takeGunParts()
        return
    end

    -- 5) Safe code wall
    if not info.codeFound and workspace:FindFirstChild("SafeCodeWriting") then
        S.phase = "code"
        RX.notify(RX.readCode() and ("code " .. tostring(RX.readCode())) or "reading code")
        RX.tpCodeWall()
        task.wait(0.45)
        return
    end

    -- 6) Front desk safe
    if info.codeFound and not info.safeOpened then
        S.phase = "safe"
        RX.notify("opening safe")
        RX.openSafeNow()
        return
    end

    -- 7) Search drawers for the missing parts
    local missing = RX.missingDrawerParts()
    if S.autoSearch and #missing > 0 then
        S.phase = "search"
        RX.notify("searching drawers (" .. tostring(#missing) .. " left)")
        RX.sweepStep()
        return
    end

    S.phase = "wait"
    RX.notify("nothing to do")
end

RX.lobbyTick = function()
    if not S.isLobby then return end
    if S.autoQueue then
        local lobby = workspace:FindFirstChild("Lobby")
        local els = lobby and lobby:FindFirstChild("Elevators")
        local e = els and els:FindFirstChild(S.lobbyPick)
        if not e then
            e = els and els:FindFirstChild("Elevator1")
            S.lobbyPick = "Elevator1"
        end
        local zone = e and e:FindFirstChild("Zone")
        if zone then
            local ch, root = RX.char()
            if root and (root.Position - zone.Position).Magnitude > 3 then
                RX.tp(Vector3.new(zone.Position.X, zone.Position.Y - 1, zone.Position.Z))
                RX.notify("entering " .. S.lobbyPick)
            end
        end
    end
end

RX.tick = function()
    local ok, err = pcall(function()
        if S.isMatch then RX.matchTick() elseif S.isLobby then RX.lobbyTick() end
    end)
    if not ok then
        S.message = "error: " .. tostring(err):sub(1, 120)
    end
end

--// ===================== ESP =====================
RX.clearEsp = function()
    for _, d in ipairs(S.drawings) do pcall(function() d:Remove() end) end
    S.drawings = {}
end

RX.espText = function(text, pos, color)
    if type(Drawing) ~= "table" or #S.drawings > 95 then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local ok, sp = pcall(function() return cam:WorldToViewportPoint(pos) end)
    if not ok or sp.Z <= 0 then return end
    local t = Drawing.new("Text")
    t.Text = text
    t.Size = 13
    t.Color = color
    t.Outline = true
    t.Position = Vector2.new(sp.X - 30, sp.Y - 12)
    t.Visible = true
    S.drawings[#S.drawings + 1] = t
end

RX.espTick = function()
    local cfg = S.esp
    local any = cfg.gofan or cfg.players or cfg.drawers or cfg.parts or cfg.stations or cfg.hides
    if not any then
        if #S.drawings > 0 then RX.clearEsp() end
        return
    end
    RX.clearEsp()
    if type(Drawing) ~= "table" then return end
    local ch, root = RX.char()
    if not root then return end
    local origin = root.Position
    local maxDist = tonumber(cfg.distance) or 250
    local cols = {
        gofan = Color3.fromRGB(255, 90, 80),
        player = Color3.fromRGB(120, 200, 255),
        drawer = Color3.fromRGB(215, 200, 160),
        part = Color3.fromRGB(255, 215, 90),
        station = Color3.fromRGB(140, 255, 150),
        hide = Color3.fromRGB(180, 140, 255),
    }
    if cfg.gofan then
        local monster = workspace:FindFirstChild("Monster")
        if monster then
            for _, g in ipairs(monster:GetChildren()) do
                if g:IsA("Model") and g.Name:sub(1, 5) == "Gofan" then
                    local gr = g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart
                    if gr then
                        local st = tostring(g:GetAttribute("State") or "?")
                        local dist = math.floor((gr.Position - origin).Magnitude)
                        if dist <= maxDist then
                            local target = g:GetAttribute("ChaseTarget") == P.UserId and " [YOU]" or ""
                            RX.espText("Gofan " .. st .. target .. " — " .. dist .. "m", gr.Position + Vector3.new(0, 3.6, 0), cols.gofan)
                        end
                    end
                end
            end
        end
    end
    if cfg.players then
        for _, pl in ipairs(Players:GetPlayers()) do
            if pl ~= P and pl.Character then
                local r = pl.Character:FindFirstChild("HumanoidRootPart")
                if r then
                    local dist = math.floor((r.Position - origin).Magnitude)
                    if dist <= maxDist then
                        RX.espText(pl.DisplayName .. " — " .. dist .. "m", r.Position + Vector3.new(0, 3.2, 0), cols.player)
                    end
                end
            end
        end
    end
    if cfg.drawers then
        local count = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and d:GetAttribute("SearchSpot") and not S.visited[d] then
                local boxPos = RX.drawerPromptPos(d)
                if boxPos then
                    local dist = math.floor((boxPos - origin).Magnitude)
                    if dist <= maxDist and count < 28 then
                        count = count + 1
                        RX.espText("Drawer — " .. dist .. "m", boxPos + Vector3.new(0, 1.4, 0), cols.drawer)
                    end
                end
            end
        end
    end
    if cfg.parts then
        for _, m in ipairs(workspace:GetChildren()) do
            if m.Name:sub(1, 8) == "GunPart_" then
                local main = m:FindFirstChild("Main") or m:FindFirstChildWhichIsA("BasePart", true)
                if main then
                    local dist = math.floor((main.Position - origin).Magnitude)
                    RX.espText("Part " .. tostring(m:GetAttribute("GunPart") or "") .. " — " .. dist .. "m", main.Position + Vector3.new(0, 1.8, 0), cols.part)
                end
            end
        end
    end
    if cfg.stations then
        local prompt, safe = RX.safePromptInfo()
        if safe then
            local body = safe:FindFirstChild("Body") or safe.PrimaryPart
            if body then
                local dist = math.floor((body.Position - origin).Magnitude)
                if dist <= maxDist then
                    RX.espText(workspace:GetAttribute("SafeOpened") and "Safe (open)" or "Safe — " .. dist .. "m", body.Position + Vector3.new(0, 2.2, 0), cols.station)
                end
            end
        end
        local bp, bpos = RX.benchPrompt()
        if bpos then
            local dist = math.floor((bpos - origin).Magnitude)
            if dist <= maxDist then
                local bc = RX.bench() and RX.bench():GetAttribute("PartCount") or 0
                RX.espText("Workbench " .. tostring(bc) .. "/5 — " .. dist .. "m", bpos + Vector3.new(0, 2.2, 0), cols.station)
            end
        end
        local scw = workspace:FindFirstChild("SafeCodeWriting")
        if scw then
            local dist = math.floor((scw.Position - origin).Magnitude)
            if dist <= maxDist then
                local code = RX.readCode()
                RX.espText("Code " .. tostring(code or "?") .. " — " .. dist .. "m", scw.Position + Vector3.new(0, 1, 0), cols.part)
            end
        end
        local ez = workspace:FindFirstChild("EscapeZone", true)
        if ez and workspace:GetAttribute("ElevatorOpen") then
            local dist = math.floor((ez.Position - origin).Magnitude)
            if dist <= maxDist then
                RX.espText("Escape Elevator — " .. dist .. "m", ez.Position + Vector3.new(0, 3, 0), cols.station)
            end
        end
    end
    if cfg.hides then
        local count = 0
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ProximityPrompt") and tostring(d.ActionText) == "Hide" then
                local part = d.Parent and d.Parent.Parent
                if part and part:IsA("BasePart") then
                    local dist = math.floor((part.Position - origin).Magnitude)
                    if dist <= math.min(maxDist, 120) and count < 20 then
                        count = count + 1
                        RX.espText("Hide " .. d.ObjectText .. " — " .. dist .. "m", part.Position + Vector3.new(0, 1.6, 0), cols.hide)
                    end
                end
            end
        end
    end
end

--// ===================== PLAYER UTILITIES =====================
RX.applyPlayer = function()
    local ch, root, hum = RX.char()
    if hum then
        if (tonumber(S.speed) or 0) > 0 then
            pcall(function() hum.WalkSpeed = tonumber(S.speed) end)
        end
        if (tonumber(S.jump) or 0) > 0 then
            pcall(function()
                hum.UseJumpPower = true
                hum.JumpPower = tonumber(S.jump)
            end)
        end
    end
end

RX.setFullbright = function(on)
    if on then
        if not S.fbOrig then
            S.fbOrig = {
                Brightness = Lighting.Brightness,
                Ambient = Lighting.Ambient,
                OutdoorAmbient = Lighting.OutdoorAmbient,
                ClockTime = Lighting.ClockTime,
                FogEnd = Lighting.FogEnd,
                GlobalShadows = Lighting.GlobalShadows,
            }
        end
        pcall(function()
            Lighting.Brightness = 2
            Lighting.Ambient = Color3.fromRGB(160, 160, 160)
            Lighting.OutdoorAmbient = Color3.fromRGB(160, 160, 160)
            Lighting.GlobalShadows = false
            Lighting.FogEnd = 100000
        end)
    elseif S.fbOrig then
        local o = S.fbOrig
        pcall(function()
            Lighting.Brightness = o.Brightness
            Lighting.Ambient = o.Ambient
            Lighting.OutdoorAmbient = o.OutdoorAmbient
            Lighting.ClockTime = o.ClockTime
            Lighting.FogEnd = o.FogEnd
            Lighting.GlobalShadows = o.GlobalShadows
        end)
        S.fbOrig = nil
    end
end

RX.flashlightToggle = function()
    local rem = RS:FindFirstChild("FlashlightToggle")
    if not rem then return end
    local cur = P:GetAttribute("FlashlightOn") == true
    pcall(function() rem:FireServer(not cur) end)
end

RX.shopBuy = function(kind, id)
    local rem = RS:FindFirstChild("TokenShopRemotes")
    if not rem then RX.notify("shop not available"); return false end
    local remote = rem:FindFirstChild(kind == "upgrade" and "BuyUpgrade" or "Buy") or rem:FindFirstChild("BuyUpgrade") or rem:FindFirstChild("Buy")
    if not remote then RX.notify("shop not available"); return false end
    local ok, success, msg = pcall(function() return remote:InvokeServer(id) end)
    if not ok then
        RX.notify("shop error: " .. tostring(success):sub(1, 60))
        return false
    end
    local text = type(msg) == "string" and msg ~= "" and msg or (success and ("bought " .. tostring(id)) or ("failed " .. tostring(id)))
    RX.notify("shop: " .. text)
    return success == true
end

--// ===================== WINDOW + HOME + DISCORD =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "GOOF [HORROR]",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.2")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "GOOF [HORROR]",
    Creator = "Idealistic Studios",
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

local function ddValue(dd, fallback)
    if not dd then return fallback end
    local ok, v = pcall(function()
        if type(dd.GetValue) == "function" then return dd:GetValue() end
        return dd.Value
    end)
    if ok and type(v) == "table" then
        for k in pairs(v) do return k end
        return fallback
    end
    return ok and v or fallback
end

--// ===================== MATCH TABS =====================
if S.isMatch then
    --// FARM TAB (auto escape + token loop)
    local FarmTab = Window:AddTab("Farm", "zap")
    local AutoBox = UI:ControlBox(FarmTab, "Left", "Auto Escape", "zap")
    ui.autoToggle = AutoBox:AddToggle("AutoEscape", {
        Text = "Auto Escape",
        Default = S.auto,
        Callback = function(v)
            S.auto = v == true
            RX.resetRound()
            RX.savePrefs()
            RX.ensureReloadQueue()
        end,
    })
    ui.autoAgainToggle = AutoBox:AddToggle("AutoPlayAgain", {
        Text = "Auto Play Again",
        Default = S.autoPlayAgain,
        Callback = function(v)
            S.autoPlayAgain = v == true
            RX.savePrefs()
            RX.ensureReloadQueue()
        end,
    })
    ui.autoSearchToggle = AutoBox:AddToggle("AutoSearch", {
        Text = "Auto Search",
        Default = S.autoSearch,
        Callback = function(v) S.autoSearch = v == true; RX.savePrefs() end,
    })
    ui.autoShootToggle = AutoBox:AddToggle("AutoShoot", {
        Text = "Auto Shoot",
        Default = S.autoShoot,
        Callback = function(v) S.autoShoot = v == true; RX.savePrefs() end,
    })
    ui.resetNoAmmoToggle = AutoBox:AddToggle("ResetNoAmmo", {
        Text = "Reset When Out of Ammo",
        Tooltip = "Gofan still up and no ammo: reset to drop the gun parts and craft a full gun again (only with 2+ lives)",
        Default = S.resetNoAmmo,
        Callback = function(v) S.resetNoAmmo = v == true; RX.savePrefs() end,
    })
    AutoBox:AddButton({
        Text = "Reset Search",
        Func = function()
            S.visited = {}
            S.sweepList = nil
            RX.notify("search reset")
        end,
    })

    local FarmStatus = UI:StatusBox(FarmTab, "Right", "Status", "activity")
    ui.farmTiles = UI.Tiles(FarmStatus, {
        Columns = 3,
        Items = {
            { Key = "stage", Label = "Stage", Value = "idle" },
            { Key = "parts", Label = "Parts", Value = "0/5" },
            { Key = "rounds", Label = "Rounds", Value = "0" },
        },
    })
    ui.farmDetail = UI.Row(FarmStatus, { Label = "Detail", Value = "—" })
    ui.farmCarrying = UI.Row(FarmStatus, { Label = "Carrying", Value = "—" })
    ui.farmCode = UI.Row(FarmStatus, { Label = "Code", Value = "—", Last = true })

    local RunStatus = UI:StatusBox(FarmTab, "Right", "Status · Run", "activity")
    ui.farmSafe = UI.Row(RunStatus, { Label = "Safe", Right = "Badge", Value = "closed", Tone = "Neutral" })
    ui.farmGofan = UI.Row(RunStatus, { Label = "Gofan", Right = "Badge", Value = "patrol", Tone = "Neutral" })
    ui.farmGun = UI.Row(RunStatus, { Label = "Gun", Value = "—" })
    ui.farmLives = UI.Row(RunStatus, { Label = "Lives", Value = "3" })
    ui.farmTokens = UI.Row(RunStatus, { Label = "Tokens", Value = "0" })
    ui.farmSession = UI.Row(RunStatus, { Label = "Session", Value = "0" })
    ui.farmRate = UI.Row(RunStatus, { Label = "Tokens/h", Value = "0", Last = true })

    --// ESP TAB
    local EspTab = Window:AddTab("ESP", "eye")
    local EspBox = UI:ControlBox(EspTab, "Left", "ESP", "eye")
    ui.espGofan = EspBox:AddToggle("EspGofan", {
        Text = "Gofan",
        Default = true,
        Callback = function(v) S.esp.gofan = v == true end,
    })
    ui.espPlayers = EspBox:AddToggle("EspPlayers", {
        Text = "Players",
        Default = false,
        Callback = function(v) S.esp.players = v == true end,
    })
    ui.espDrawers = EspBox:AddToggle("EspDrawers", {
        Text = "Drawers",
        Default = false,
        Callback = function(v) S.esp.drawers = v == true end,
    })
    ui.espParts = EspBox:AddToggle("EspParts", {
        Text = "Gun Parts",
        Default = true,
        Callback = function(v) S.esp.parts = v == true end,
    })
    ui.espStations = EspBox:AddToggle("EspStations", {
        Text = "Stations",
        Default = false,
        Callback = function(v) S.esp.stations = v == true end,
    })
    ui.espHides = EspBox:AddToggle("EspHides", {
        Text = "Hide Spots",
        Default = false,
        Callback = function(v) S.esp.hides = v == true end,
    })
    ui.espDist = EspBox:AddSlider("EspDistance", {
        Text = "Distance",
        Default = 250,
        Min = 50,
        Max = 600,
        Rounding = 0,
        Callback = function(v) S.esp.distance = tonumber(v) or 250 end,
    })
    local EspStatus = UI:StatusBox(EspTab, "Right", "Info", "activity")
    ui.espGofanRow = UI.Row(EspStatus, { Label = "Gofan", Right = "Badge", Value = "patrol", Tone = "Neutral" })
    ui.espDrawersRow = UI.Row(EspStatus, { Label = "Drawer parts", Value = "—" })
    ui.espPartsRow = UI.Row(EspStatus, { Label = "Parts", Value = "0/5" })
    ui.espCodeRow = UI.Row(EspStatus, { Label = "Code", Value = "—", Last = true })

    --// TOOLS TAB
    local ToolsTab = Window:AddTab("Tools", "wrench")
    local GoBox = UI:ControlBox(ToolsTab, "Left", "Teleport", "map-pin")
    local PLACES = { "Code Wall", "Front Desk Safe", "Workbench", "Escape Elevator", "Gofan", "Random Drawer" }
    ui.gotoDropdown = GoBox:AddDropdown("GoToPlace", {
        Text = "Place",
        Values = PLACES,
        Default = 1,
    })
    GoBox:AddButton({
        Text = "Teleport",
        Func = function()
            local pick = tostring(ddValue(ui.gotoDropdown, "Code Wall"))
            if pick == "Code Wall" then RX.tpCodeWall()
            elseif pick == "Front Desk Safe" then RX.tpSafe()
            elseif pick == "Workbench" then RX.tpBench()
            elseif pick == "Escape Elevator" then RX.tpElevator()
            elseif pick == "Gofan" then
                local g = RX.gofan()
                local gro = RX.gofanAlive(g) or (g and (g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart))
                if gro then RX.tp(gro.Position + Vector3.new(0, 0.5, 10)) end
            elseif pick == "Random Drawer" then RX.searchDrawerNow()
            end
        end,
    })

    local ActBox = UI:ControlBox(ToolsTab, "Left", "Actions", "wrench")
    UI.ButtonRow(ActBox, {
        { Text = "Search", Func = function() task.spawn(function() RX.searchDrawerNow() end) end },
        { Text = "Open Safe", Func = function() task.spawn(function() RX.openSafeNow() end) end },
    })
    UI.ButtonRow(ActBox, {
        { Text = "Craft", Func = function() task.spawn(function() RX.depositOrCraftNow() end) end },
        { Text = "Shoot Gofan", Func = function() task.spawn(function() RX.shootGofanNow() end) end },
    })
    UI.ButtonRow(ActBox, {
        { Text = "Whistle", Func = function() RX.whistleNow() end },
        { Text = "Drink Cola", Func = function() RX.drinkColaNow() end },
    })
    UI.ButtonRow(ActBox, {
        { Text = "Leave Hide", Func = function() RX.leaveHideNow() end },
        { Text = "Play Again", Func = function() RX.playAgainNow() end },
    })

    local GofanBox = UI:ControlBox(ToolsTab, "Left", "Gofan", "ghost")
    UI.ButtonRow(GofanBox, {
        { Text = "Taser Gofan", Func = function() task.spawn(function() RX.taserNow() end) end },
        { Text = "Boogie Gofan", Func = function() task.spawn(function() RX.boogieNow() end) end },
    })
    GofanBox:AddButton({
        Text = "Become Gofan",
        Func = function() RX.becomeGofanNow() end,
    })

    local AutoBox = UI:ControlBox(ToolsTab, "Left", "Automation", "zap")
    ui.autoBreathToggle = AutoBox:AddToggle("AutoBreath", {
        Text = "Auto Breath",
        Default = S.autoBreath,
        Callback = function(v) S.autoBreath = v == true; RX.savePrefs() end,
    })
    ui.autoTaserToggle = AutoBox:AddToggle("AutoTaser", {
        Text = "Auto Taser",
        Default = S.autoTaser,
        Callback = function(v) S.autoTaser = v == true; RX.savePrefs() end,
    })
    ui.autoHideToggle = AutoBox:AddToggle("AutoHide", {
        Text = "Auto Hide",
        Default = S.autoHide,
        Callback = function(v) S.autoHide = v == true; RX.savePrefs() end,
    })

    local ToolsStatus = UI:StatusBox(ToolsTab, "Right", "Status", "activity")
    ui.toolCarry = UI.Row(ToolsStatus, { Label = "Carrying", Value = "—" })
    ui.toolBench = UI.Row(ToolsStatus, { Label = "Workbench", Value = "0/5" })
    ui.toolGun = UI.Row(ToolsStatus, { Label = "Gun", Value = "—" })
    ui.toolCola = UI.Row(ToolsStatus, { Label = "Cola", Value = "0" })
    ui.toolTaser = UI.Row(ToolsStatus, { Label = "Taser", Right = "Badge", Value = "no", Tone = "Muted" })
    ui.toolHide = UI.Row(ToolsStatus, { Label = "Hiding", Right = "Badge", Value = "no", Tone = "Neutral" })
    ui.toolMsg = UI.Row(ToolsStatus, { Label = "Message", Value = "—", Last = true })

    --// PLAYER TAB
    local PlayerTab = Window:AddTab("Player", "user")
    local UtilBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
    ui.speedSlider = UtilBox:AddSlider("SpeedSlider", {
        Text = "Speed",
        Default = 0,
        Min = 0,
        Max = 80,
        Rounding = 0,
        Callback = function(v) S.speed = tonumber(v) or 0 end,
    })
    ui.jumpSlider = UtilBox:AddSlider("JumpSlider", {
        Text = "Jump",
        Default = 0,
        Min = 0,
        Max = 200,
        Rounding = 0,
        Callback = function(v) S.jump = tonumber(v) or 0 end,
    })
    ui.fullbrightToggle = UtilBox:AddToggle("Fullbright", {
        Text = "Fullbright",
        Default = false,
        Callback = function(v)
            S.fullbright = v == true
            RX.setFullbright(S.fullbright)
        end,
    })
    UtilBox:AddButton({
        Text = "Flashlight",
        Func = function() RX.flashlightToggle() end,
    })

    local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Info", "activity")
    ui.pHealth = UI.Row(PlayerStatus, { Label = "Health", Value = "100" })
    ui.pLives = UI.Row(PlayerStatus, { Label = "Lives", Value = "3" })
    ui.pTokens = UI.Row(PlayerStatus, { Label = "Tokens", Value = "0" })
    ui.pGofan = UI.Row(PlayerStatus, { Label = "Gofan", Right = "Badge", Value = "patrol", Tone = "Neutral" })
    ui.pMessage = UI.Row(PlayerStatus, { Label = "Message", Value = "—", Last = true })
end

--// ===================== LOBBY TAB =====================
if S.isLobby then
    local LobbyTab = Window:AddTab("Lobby", "door-open")
    local ElevBox = UI:ControlBox(LobbyTab, "Left", "Elevator", "door-open")
    local elevNames = {}
    do
        local lobby = workspace:FindFirstChild("Lobby")
        local els = lobby and lobby:FindFirstChild("Elevators")
        if els then
            for _, e in ipairs(els:GetChildren()) do
                local title = tostring(e:GetAttribute("Title") or "")
                local label = e.Name
                if title ~= "" then label = title .. " (" .. e.Name .. ")" end
                elevNames[#elevNames + 1] = { label = label, value = e.Name }
            end
        end
    end
    local elevLabels, elevValues = {}, {}
    for _, it in ipairs(elevNames) do
        elevLabels[#elevLabels + 1] = it.label
        elevValues[it.label] = it.value
    end
    if #elevLabels == 0 then elevLabels = { "Elevator1" }; elevValues["Elevator1"] = "Elevator1" end
    ui.elevDropdown = ElevBox:AddDropdown("ElevatorPick", {
        Text = "Elevator",
        Values = elevLabels,
        Default = 1,
        Callback = function(v)
            local key = ddValue(ui.elevDropdown, nil)
            if type(v) == "table" then for k in pairs(v) do key = k break end end
            if type(v) == "string" then key = v end
            local name = elevValues[tostring(key)]
            if name then S.lobbyPick = name end
        end,
    })
    ElevBox:AddButton({
        Text = "Enter",
        Func = function()
            local key = ddValue(ui.elevDropdown, "Elevator1")
            local name = elevValues[tostring(key)] or "Elevator1"
            S.lobbyPick = name
            RX.lobbyEnter(name)
        end,
    })
    ElevBox:AddButton({
        Text = "Leave",
        Func = function() RX.lobbyLeave() end,
    })
    ui.autoQueueToggle = ElevBox:AddToggle("AutoQueue", {
        Text = "Auto Queue",
        Default = S.autoQueue,
        Callback = function(v)
            S.autoQueue = v == true
            RX.savePrefs()
            RX.ensureReloadQueue()
        end,
    })

    local ShopBox = UI:ControlBox(LobbyTab, "Left", "Shop", "shopping-cart")
    UI.ButtonRow(ShopBox, {
        { Text = "Cola", Func = function() RX.shopBuy("item", "Cola") end },
        { Text = "Taser", Func = function() RX.shopBuy("item", "Taser") end },
        { Text = "Boogie", Func = function() RX.shopBuy("item", "Boogie") end },
    })
    UI.ButtonRow(ShopBox, {
        { Text = "Extra Heart", Func = function() RX.shopBuy("upgrade", "ExtraHeart") end },
        { Text = "Stamina", Func = function() RX.shopBuy("upgrade", "MoreStamina") end },
        { Text = "Sprint", Func = function() RX.shopBuy("upgrade", "FasterSprint") end },
    })

    local LobbyStatus = UI:StatusBox(LobbyTab, "Right", "Status", "activity")
    ui.lobbyElev = UI.Row(LobbyStatus, { Label = "Elevator", Value = "—" })
    ui.lobbyCount = UI.Row(LobbyStatus, { Label = "Players", Value = "0" })
    ui.lobbyTimer = UI.Row(LobbyStatus, { Label = "Countdown", Value = "—" })
    ui.lobbyTokens = UI.Row(LobbyStatus, { Label = "Tokens", Value = "0" })
    ui.lobbyMsg = UI.Row(LobbyStatus, { Label = "Message", Value = "—", Last = true })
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
ui.antiAfkToggle = MenuBox:AddToggle("AntiAfk", {
    Text = "Anti AFK",
    Default = S.antiAfk,
    Callback = function(v) S.antiAfk = v == true; RX.savePrefs() end,
})
ui.autoReconnectToggle = MenuBox:AddToggle("AutoReconnect", {
    Text = "Auto Reconnect",
    Tooltip = "If you get disconnected or kicked, rejoins the lobby and loads the HUB again",
    Default = S.autoReconnect,
    Callback = function(v) S.autoReconnect = v == true; RX.savePrefs() end,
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
        local c = rawget(getgenv(), "__FrutuosoGoofControl")
        if c then pcall(function() c:Invoke("Unload") end) else pcall(function() Library:Unload() end) end
    end,
})

local InterfaceBox = UI:ControlBox(ConfigTab, "Left", "Interface", "monitor")
local ConfigStatus = UI:StatusBox(ConfigTab, "Right", "Status", "activity")
local SizeRow = UI.Row(ConfigStatus, { Label = "Window", Value = "—", Last = true })
local function RefreshSizeLabel()
    local Frame = Window.MainFrame
    if not Frame then return end
    local Abs, Size = Frame.AbsolutePosition, Frame.AbsoluteSize
    pcall(function()
        SizeRow:SetValue(string.format(
            "%d×%d @ %d,%d",
            math.floor(Size.X / Library.DPIScale + 0.5),
            math.floor(Size.Y / Library.DPIScale + 0.5),
            math.floor(Abs.X + 0.5),
            math.floor(Abs.Y + 0.5)
        ))
    end)
end
InterfaceBox:AddButton({
    Text = "Copy size & position",
    Func = function()
        local Frame = Window.MainFrame
        if Frame and setclipboard then
            setclipboard(string.format("%d, %d", math.floor(Frame.AbsoluteSize.X), math.floor(Frame.AbsoluteSize.Y)))
        end
    end,
})
InterfaceBox:AddToggle("ToggleButton", {
    Text = "Toggle Button",
    Default = true,
    Callback = function(Value) Library:SetToggleButtonVisible(Value == true) end,
})
InterfaceBox:AddToggle("DisplayIsland", {
    Text = "Display Island",
    Default = true,
    Callback = function(Value) Library:SetIslandEnabled(Value == true) end,
})
local UserInputService = game:GetService("UserInputService")
Library._PointersDown = 0
if not Library._PointerTrackerConn then
    Library._PointerTrackerConn = UserInputService.InputBegan:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Library._PointersDown = (Library._PointersDown or 0) + 1
        end
    end)
    UserInputService.InputEnded:Connect(function(Input)
        if Input.UserInputType == Enum.UserInputType.MouseButton1 or Input.UserInputType == Enum.UserInputType.Touch then
            Library._PointersDown = math.max(0, (Library._PointersDown or 1) - 1)
            if Library._PendingUIScale ~= nil then
                local Pending = Library._PendingUIScale
                Library._PendingUIScale = nil
                Library:SetUserScale(Pending)
            end
        end
    end)
end
InterfaceBox:AddSlider("UIScale", {
    Text = "UI Scale",
    Default = 100,
    Min = 50,
    Max = 150,
    Rounding = 0,
    Suffix = "%",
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
    Callback = function(Value) Library:SetAdaptiveSize(Value == true) end,
})
InterfaceBox:AddToggle("BackgroundDim", {
    Text = "Background Dim",
    Default = false,
    Callback = function(Value) Library:SetBackgroundDim(Value == true, Library.BackgroundDimAmount) end,
})
InterfaceBox:AddSlider("DimAmount", {
    Text = "Dim Amount",
    Default = 50,
    Min = 0,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
    Callback = function(Value) Library:SetBackgroundDim(Library.BackgroundDim, Value / 100) end,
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
RX.refreshLabels = function()
    local info = RX.roundInfo()
    S.tokensNow = info.tokens
    S.earned = S.tokensNow - S.tokensStart
    if ui.farmTiles then
        local phase = S.auto and S.phase or (S.phase == "ending" and "ending" or "off")
        pcall(function() ui.farmTiles:Set("stage", tostring(phase)) end)
        pcall(function() ui.farmTiles:Set("parts", tostring(info.parts) .. "/5") end)
        pcall(function() ui.farmTiles:Set("rounds", tostring(S.rounds)) end)
    end
    if ui.farmDetail then
        local msg = S.message ~= "" and S.message or "—"
        ui.farmDetail:SetValue(msg, "Neutral")
    end
    if ui.farmCarrying then ui.farmCarrying:SetValue(info.carrying ~= "" and info.carrying or "—") end
    if ui.farmCode then ui.farmCode:SetValue(info.code ~= "" and info.code or "—") end
    if ui.farmSafe then
        ui.farmSafe:SetValue(info.safeOpened and "open" or (info.codeFound and "code found" or "closed"), info.safeOpened and "Success" or "Neutral")
    end
    if ui.farmGofan then
        local tone = info.gofanState == "Dead" and "Success" or (info.chasingMe and "Danger" or (info.gofanState == "Chase" and "Warning" or "Neutral"))
        local val = info.gofanState == "Dead" and "dead" or (string.lower(tostring(info.gofanState)) .. (info.gofanDist >= 0 and (" " .. info.gofanDist .. "m") or ""))
        ui.farmGofan:SetValue(val, tone)
    end
    if ui.farmGun then
        ui.farmGun:SetValue(info.gun and ("ammo " .. tostring(info.ammo)) or (info.gunOut and "crafted" or "—"))
    end
    if ui.farmLives then ui.farmLives:SetValue(tostring(info.lives)) end
    if ui.farmTokens then ui.farmTokens:SetValue(tostring(info.tokens)) end
    if ui.farmSession then ui.farmSession:SetValue((S.earned >= 0 and "+" or "") .. tostring(S.earned)) end
    if ui.farmRate then
        local elapsed = math.max(1, os.time() - S.startedAt)
        local rate = (S.earned > 0) and math.floor(S.earned / elapsed * 3600) or 0
        ui.farmRate:SetValue(tostring(rate))
    end
    if ui.espGofanRow then
        local tone = info.chasingMe and "Danger" or (info.gofanState == "Chase" and "Warning" or "Neutral")
        ui.espGofanRow:SetValue(tostring(info.gofanState) .. (info.gofanDist >= 0 and (" " .. info.gofanDist .. "m") or ""), tone)
    end
    if ui.espDrawersRow then ui.espDrawersRow:SetValue(tostring(#RX.missingDrawerParts()) .. " left") end
    if ui.espPartsRow then ui.espPartsRow:SetValue(tostring(info.parts) .. "/5") end
    if ui.espCodeRow then ui.espCodeRow:SetValue(info.code ~= "" and info.code or "—") end
    if ui.toolCarry then ui.toolCarry:SetValue(info.carrying ~= "" and info.carrying or "—") end
    if ui.toolBench then ui.toolBench:SetValue(tostring(info.benchCount) .. "/5") end
    if ui.toolGun then ui.toolGun:SetValue(info.gun and ("ammo " .. tostring(info.ammo)) or "—") end
    if ui.toolCola then
        local n = 0
        for _, box in ipairs({ P.Character, P:FindFirstChild("Backpack") }) do
            if box then
                for _, t in ipairs(box:GetChildren()) do
                    if t:IsA("Tool") and t:GetAttribute("GofanCola") then n = n + 1 end
                end
            end
        end
        ui.toolCola:SetValue(tostring(n))
    end
    if ui.toolTaser then
        local has = RX.findTool("Taser") ~= nil
        ui.toolTaser:SetValue(has and "yes" or "no", has and "Success" or "Muted")
    end
    if ui.toolHide then
        local h = info.hiding == true
        ui.toolHide:SetValue(h and "yes" or "no", h and "Success" or "Neutral")
    end
    if ui.toolMsg then ui.toolMsg:SetValue(S.message ~= "" and S.message or "—") end
    if ui.pHealth then
        local _, _, hum = RX.char()
        ui.pHealth:SetValue(tostring(hum and math.floor(hum.Health) or 0))
    end
    if ui.pLives then ui.pLives:SetValue(tostring(info.lives)) end
    if ui.pTokens then ui.pTokens:SetValue(tostring(info.tokens)) end
    if ui.pGofan then
        local tone = info.chasingMe and "Danger" or "Neutral"
        ui.pGofan:SetValue(tostring(info.gofanState) .. (info.chasingMe and " (you)" or ""), tone)
    end
    if ui.pMessage then ui.pMessage:SetValue(S.message ~= "" and S.message or "—") end
    if S.isLobby then
        local lobby = workspace:FindFirstChild("Lobby")
        local els = lobby and lobby:FindFirstChild("Elevators")
        local e = els and (els:FindFirstChild(S.lobbyPick) or els:FindFirstChild("Elevator1"))
        if e and ui.lobbyElev then
            local a = {}
            for k, v in pairs(e:GetAttributes()) do
                if k == "State" then a[#a + 1] = tostring(v) end
            end
            ui.lobbyElev:SetValue(tostring(e:GetAttribute("State") or "—") .. " · " .. tostring(e:GetAttribute("Count") or 0) .. "/" .. tostring(e:GetAttribute("Capacity") or 0))
            ui.lobbyCount:SetValue(tostring(e:GetAttribute("Count") or 0))
            local tl = tonumber(e:GetAttribute("TimeLeft")) or -1
            ui.lobbyTimer:SetValue(tl >= 0 and (tostring(tl) .. "s") or "—")
        end
        if ui.lobbyTokens then ui.lobbyTokens:SetValue(tostring(info.tokens)) end
        if ui.lobbyMsg then ui.lobbyMsg:SetValue(S.message ~= "" and S.message or "—") end
    end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoGoofState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoGoofControl"
control.Parent = stateGui
getgenv().__FrutuosoGoofControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    S.auto = false
    S.autoPlayAgain = false
    S.autoQueue = false
    S.autoBreath = false
    S.autoTaser = false
    S.autoHide = false
    if S.fullbright then RX.setFullbright(false) end
    RX.clearEsp()
    pcall(function() UI:Destroy() end)
    for _, conn in ipairs(S.connections) do pcall(function() conn:Disconnect() end) end
    table.clear(S.connections)
    pcall(function()
        if type(clear_teleport_queue) == "function" then clear_teleport_queue() end
    end)
    if rawget(getgenv(), "__FrutuosoGoofControl") == control then
        getgenv().__FrutuosoGoofControl = nil
    end
    if rawget(getgenv(), "__frutuosoGoofDebug") then
        getgenv().__frutuosoGoofDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    local info = RX.roundInfo()
    return {
        ok = true,
        alive = S.alive,
        placeId = S.placeId,
        isMatch = S.isMatch,
        isLobby = S.isLobby,
        auto = S.auto,
        autoPlayAgain = S.autoPlayAgain,
        autoSearch = S.autoSearch,
        autoShoot = S.autoShoot,
        autoQueue = S.autoQueue,
        autoBreath = S.autoBreath,
        autoTaser = S.autoTaser,
        autoHide = S.autoHide,
        antiAfk = S.antiAfk,
        antiAfkCount = S.antiAfkCount,
        autoReconnect = S.autoReconnect,
        resetNoAmmo = S.resetNoAmmo,
        ammoResets = S.ammoResets,
        phase = S.phase,
        message = S.message,
        rounds = S.rounds,
        earned = S.earned,
        tokens = info.tokens,
        tokensRun = info.tokensRun,
        lives = info.lives,
        spectating = info.spectating,
        code = info.code,
        codeFound = info.codeFound,
        safeOpened = info.safeOpened,
        openSafe = info.safeOpened,
        gofanDefeated = info.gofanDefeated,
        elevatorOpen = info.elevatorOpen,
        parts = info.parts,
        benchCount = info.benchCount,
        gunOut = info.gunOut,
        gun = info.gun,
        ammo = info.ammo,
        carrying = info.carrying,
        gofanState = info.gofanState,
        gofanDist = info.gofanDist,
        chasingMe = info.chasingMe,
        hiding = info.hiding,
        visited = (function() local n = 0; for _ in pairs(S.visited) do n = n + 1 end; return n end)(),
        esp = { gofan = S.esp.gofan, players = S.esp.players, drawers = S.esp.drawers, parts = S.esp.parts, stations = S.esp.stations, hides = S.esp.hides, distance = S.esp.distance },
        reloadQueued = S.reloadQueued,
    }
end

local function setToggle(field, key, value)
    S[field] = value == true
    if ui[key] then pcall(function() ui[key]:SetValue(value == true) end) end
    RX.savePrefs()
    RX.ensureReloadQueue()
end

control.OnInvoke = function(cmd, arg)
    local ok, res = pcall(function()
        if cmd == "Status" then
            return RX.statusTable()
        elseif cmd == "Start" then
            setToggle("auto", "autoToggle", true)
            RX.resetRound()
            return { ok = true, auto = S.auto }
        elseif cmd == "Stop" then
            setToggle("auto", "autoToggle", false)
            return { ok = true, auto = S.auto }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "auto" then setToggle("auto", "autoToggle", v)
                    elseif k == "autoPlayAgain" then setToggle("autoPlayAgain", "autoAgainToggle", v)
                    elseif k == "autoSearch" then S.autoSearch = v == true; pcall(function() if ui.autoSearchToggle then ui.autoSearchToggle:SetValue(v == true) end end)
                    elseif k == "autoShoot" then S.autoShoot = v == true; pcall(function() if ui.autoShootToggle then ui.autoShootToggle:SetValue(v == true) end end)
                    elseif k == "autoQueue" then setToggle("autoQueue", "autoQueueToggle", v)
                    elseif k == "autoBreath" then setToggle("autoBreath", "autoBreathToggle", v)
                    elseif k == "autoTaser" then setToggle("autoTaser", "autoTaserToggle", v)
                    elseif k == "autoHide" then setToggle("autoHide", "autoHideToggle", v)
                    elseif k == "antiAfk" then setToggle("antiAfk", "antiAfkToggle", v)
                    elseif k == "autoReconnect" then setToggle("autoReconnect", "autoReconnectToggle", v)
                    elseif k == "resetNoAmmo" then setToggle("resetNoAmmo", "resetNoAmmoToggle", v)
                    elseif k == "esp" and type(v) == "table" then
                        for kk, vv in pairs(v) do
                            if S.esp[kk] ~= nil then S.esp[kk] = vv end
                        end
                    elseif k == "lobbyPick" then S.lobbyPick = tostring(v)
                    end
                end
                RX.savePrefs()
                RX.ensureReloadQueue()
            end
            return { ok = true }
        elseif cmd == "Goto" then
            local target = tostring(arg or "")
            if target == "codewall" or target == "Code Wall" then return { ok = RX.tpCodeWall() } end
            if target == "safe" or target == "Front Desk Safe" then return { ok = RX.tpSafe() } end
            if target == "bench" or target == "Workbench" then return { ok = RX.tpBench() } end
            if target == "elevator" or target == "Escape Elevator" then return { ok = RX.tpElevator() } end
            if target == "gofan" or target == "Gofan" then
                local g = RX.gofan()
                local gro = RX.gofanAlive(g) or (g and (g:FindFirstChild("HumanoidRootPart") or g.PrimaryPart))
                if gro then return { ok = RX.tp(gro.Position + Vector3.new(0, 0.5, 10)) } end
                return { ok = false, error = "no gofan" }
            end
            if target == "drawer" or target == "Random Drawer" then return { ok = RX.searchDrawerNow() } end
            return { ok = false, error = "unknown target" }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "openSafe" then return { ok = RX.openSafeNow() } end
            if action == "deposit" or action == "craft" then return { ok = true, action = RX.depositOrCraftNow() } end
            if action == "shoot" then return { ok = RX.shootGofanNow() } end
            if action == "whistle" then RX.whistleNow(); return { ok = true } end
            if action == "cola" then return { ok = RX.drinkColaNow() } end
            if action == "taser" then return { ok = RX.taserNow() } end
            if action == "boogie" then return { ok = RX.boogieNow() } end
            if action == "becomeGofan" then return { ok = RX.becomeGofanNow() } end
            if action == "leaveHide" then RX.leaveHideNow(); return { ok = true } end
            if action == "hide" then return { ok = RX.hideNow() } end
            if action == "playAgain" then return { ok = RX.playAgainNow() } end
            if action == "searchDrawer" then return { ok = RX.searchDrawerNow() } end
            if action == "resetSearch" then S.visited = {}; S.sweepList = nil; return { ok = true } end
            if action == "refresh" then RX.refreshLabels(); return { ok = true } end
            return { ok = false, error = "unknown action" }
        elseif cmd == "Unload" then
            return { ok = unload() }
        end
        return { ok = false, error = "unknown command" }
    end)
    if ok then return res end
    return { ok = false, error = tostring(res) }
end

--// ===================== CONNECTIONS =====================
do
    local rem = RS:FindFirstChild("GofanRemotes")
    if rem and rem:FindFirstChild("BreathStart") then
        local conn = rem.BreathStart.OnClientEvent:Connect(function(_rounds, _timing)
            if not S.autoBreath then return end
            task.delay(0.35, function()
                pcall(function() rem.BreathResult:FireServer(true) end)
            end)
        end)
        S.connections[#S.connections + 1] = conn
    end
end

pcall(RX.hookAntiAfk)
pcall(RX.hookReconnect)

--// ===================== BOOT =====================
RX.loadPrefs()
RX.ensureReloadQueue()
RX.setFullbright(false)
if P:GetAttribute("Hiding") == true then S.hiding = true end

-- sync toggles with loaded prefs
do
    if ui.autoToggle then pcall(function() ui.autoToggle:SetValue(S.auto) end) end
    if ui.autoAgainToggle then pcall(function() ui.autoAgainToggle:SetValue(S.autoPlayAgain) end) end
    if ui.autoSearchToggle then pcall(function() ui.autoSearchToggle:SetValue(S.autoSearch) end) end
    if ui.autoShootToggle then pcall(function() ui.autoShootToggle:SetValue(S.autoShoot) end) end
    if ui.autoQueueToggle then pcall(function() ui.autoQueueToggle:SetValue(S.autoQueue) end) end
    if ui.autoBreathToggle then pcall(function() ui.autoBreathToggle:SetValue(S.autoBreath) end) end
    if ui.autoTaserToggle then pcall(function() ui.autoTaserToggle:SetValue(S.autoTaser) end) end
    if ui.autoHideToggle then pcall(function() ui.autoHideToggle:SetValue(S.autoHide) end) end
    if ui.antiAfkToggle then pcall(function() ui.antiAfkToggle:SetValue(S.antiAfk) end) end
    if ui.autoReconnectToggle then pcall(function() ui.autoReconnectToggle:SetValue(S.autoReconnect) end) end
    if ui.resetNoAmmoToggle then pcall(function() ui.resetNoAmmoToggle:SetValue(S.resetNoAmmo) end) end
end

getgenv().__frutuosoGoofDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

RX.refreshLabels()
pcall(RefreshSizeLabel)

task.spawn(function()
    while S.alive do
        pcall(RX.tick)
        task.wait(0.06)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.applyPlayer)
        task.wait(0.25)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.espTick)
        task.wait(0.18)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.refreshLabels)
        pcall(RefreshSizeLabel)
        task.wait(0.35)
    end
end)

print("[Frutuoso HUB] GOOF [HORROR] loaded (" .. tostring(game.PlaceId) .. ")")
