-- [[ Frutuoso HUB - Operation Z-Day ]]
-- Official Operation Z-Day script (Lobby 137591092988284 / Match 83114359505103) for Frutuoso HUB.
-- Loaded by the Dispatcher after the key check. Uses the Frutuoso HUB Library.
-- Tabs: Combat (aimbot / exploits) - ESP - Match - Lobby - Player - Config
-- Headless control: ScreenGui FrutuosoZDayState > BindableFunction FrutuosoZDayControl
--   Status - Configure - Start - Stop - Fire - Unload

local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local P = Players.LocalPlayer

local MATCH_PLACE = 83114359505103
local LOBBY_PLACE = 137591092988284
local SCRIPT_URL = "https://frutuoso-keys.frutuosohub.workers.dev/dl/games/operation_zday.lua"

--// ===================== CLEANUP OF THE PREVIOUS INSTANCE =====================
local function unloadPrevious()
    local containers = { P:FindFirstChild("PlayerGui") }
    if gethui then pcall(function() table.insert(containers, gethui()) end) end
    for _, box in ipairs(containers) do
        local state = box and box:FindFirstChild("FrutuosoZDayState")
        if state then
            local c = state:FindFirstChild("FrutuosoZDayControl")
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
local Fmt = UI.Fmt

--// ===================== STATE =====================
local S = {
    alive = true,
    placeId = game.PlaceId,
    isLobby = game.PlaceId == LOBBY_PLACE,
    isMatch = game.PlaceId == MATCH_PLACE,
    autoAim = false,
    autoFire = false,
    autoReload = false,
    autoUpgrade = false,
    autoContinue = false,
    autoGym = false,
    autoFreeBoosts = false,
    holding = false,
    phase = "idle",
    message = "",
    esp = { zombies = true, loot = true, distance = 300 },
    aim = { fov = 150, smooth = 30, bone = "Head" },
    exploits = { infAmmo = true, fastReload = false, noRecoil = false, pierce = false, pierceValue = 4 },
    speed = 0,
    jump = 0,
    fullbright = false,
    fbOrig = nil,
    targets = 0,
    nearest = -1,
    applied = {},
    drawings = {},
    connections = {},
    lobbyPromptAt = 0,
    upgradeAt = 0,
    codesAt = 0,
    prefsFile = "FrutuosoZDay/prefs.json",
    upgradePick = 1,
}

local PREF_KEYS = { "autoAim", "autoFire", "autoReload", "autoUpgrade", "autoContinue", "infAmmo", "fastReload", "noRecoil", "pierce" }
local CODES = { "LITTLEGIFT", "HAPPYHOLIDAYS", "ILIKEZOMBIES", "70KEVENT" }
local BONES = { "Head", "Torso" }

local RX = {}
local ui = {}

--// ===================== PREFS =====================
RX.savePrefs = function()
    if type(writefile) ~= "function" then return end
    local data = {}
    for _, k in ipairs(PREF_KEYS) do
        if k == "infAmmo" or k == "fastReload" or k == "noRecoil" or k == "pierce" then
            data[k] = S.exploits[k] == true
        else
            data[k] = S[k] == true
        end
    end
    data.esp = S.esp
    data.aim = S.aim
    data.exploits = S.exploits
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
        if type(data[k]) == "boolean" then
            if k == "infAmmo" or k == "fastReload" or k == "noRecoil" or k == "pierce" then
                S.exploits[k] = data[k]
            else
                S[k] = data[k]
            end
        end
    end
    if type(data.esp) == "table" then
        for k, v in pairs(data.esp) do if S.esp[k] ~= nil and type(v) == type(S.esp[k]) then S.esp[k] = v end end
    end
    if type(data.aim) == "table" then
        for k, v in pairs(data.aim) do if S.aim[k] ~= nil and type(v) == type(S.aim[k]) then S.aim[k] = v end end
    end
    if type(data.exploits) == "table" then
        for k, v in pairs(data.exploits) do if S.exploits[k] ~= nil and type(v) == type(S.exploits[k]) then S.exploits[k] = v end end
    end
end

--// ===================== HELPERS =====================
RX.notify = function(text)
    S.message = tostring(text)
end

RX.remote = function(name)
    local rem = RS:FindFirstChild("Remotes")
    return rem and rem:FindFirstChild(name) or nil
end

RX.fireRemote = function(name, ...)
    local r = RX.remote(name)
    if not r then return false end
    local args = { ... }
    local ok = pcall(function()
        if r:IsA("RemoteFunction") then r:InvokeServer(table.unpack(args)) else r:FireServer(table.unpack(args)) end
    end)
    return ok
end

RX.char = function()
    local ch = P.Character
    if not ch then return nil end
    local root = ch:FindFirstChild("HumanoidRootPart")
    local hum = ch:FindFirstChildOfClass("Humanoid")
    return ch, root, hum
end

RX.promptPos = function(prompt)
    if not prompt then return nil end
    local parent = prompt.Parent
    if parent and parent:IsA("Attachment") then return parent.WorldPosition end
    if parent and parent:IsA("BasePart") then return parent.Position end
    if parent and parent.Parent and parent.Parent:IsA("BasePart") then return parent.Parent.Position end
    return nil
end

RX.tp = function(pos)
    local ch, root = RX.char()
    if root and pos then
        pcall(function() root.CFrame = CFrame.new(pos) end)
        return true
    end
    return false
end

RX.teleportToPrompt = function(prompt, offsetY)
    local pos = RX.promptPos(prompt)
    if not pos then return false end
    RX.tp(pos + Vector3.new(0, offsetY or 2.5, 0) + Vector3.new(0, 0, 3))
    return true
end

RX.findPrompt = function(keyword, actionContains)
    local lobby = workspace:FindFirstChild("Lobby")
    local root = lobby or workspace
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("ProximityPrompt") then
            local nameOk = keyword == nil or d.Name == keyword or d:GetFullName():find(keyword, 1, true) ~= nil
            local actOk = actionContains == nil or tostring(d.ActionText):lower():find(actionContains:lower(), 1, true) ~= nil
            if nameOk and actOk then return d end
        end
    end
    return nil
end

--// ===================== ZOMBIES / ESP =====================
RX.zombies = function()
    local list = {}
    local zf = workspace:FindFirstChild("ZY_Zombies")
    if not zf then return list end
    for _, m in ipairs(zf:GetChildren()) do
        if m:IsA("Model") then
            local hum = m:FindFirstChildOfClass("Humanoid")
            local head = m:FindFirstChild("Head") or m:FindFirstChild("ZombieHead")
            local torso = m:FindFirstChild("Torso") or m:FindFirstChild("UpperTorso") or m:FindFirstChild("HumanoidRootPart")
            if hum and hum.Health > 0 and (head or torso) then
                list[#list + 1] = {
                    model = m,
                    hum = hum,
                    head = head,
                    torso = torso,
                    name = m.Name,
                }
            end
        end
    end
    return list
end

RX.clearEsp = function()
    for _, d in ipairs(S.drawings) do pcall(function() d:Remove() end) end
    table.clear(S.drawings)
end

RX.espText = function(text, pos, color)
    if type(Drawing) ~= "table" or #S.drawings > 180 then return end
    local cam = workspace.CurrentCamera
    if not cam then return end
    local ok, sp = pcall(function() return cam:WorldToViewportPoint(pos) end)
    if not ok or sp.Z <= 0 then return end
    local t = Drawing.new("Text")
    t.Text = text
    t.Size = 13
    t.Color = color
    t.Outline = true
    t.Center = true
    t.Position = Vector2.new(sp.X, sp.Y)
    t.Visible = true
    S.drawings[#S.drawings + 1] = t
end

RX.espTick = function()
    RX.clearEsp()
    if type(Drawing) ~= "table" then return end
    local ch, root = RX.char()
    if not root then return end
    local origin = root.Position
    local maxDist = tonumber(S.esp.distance) or 300
    local cfg = S.esp
    if cfg.zombies then
        local list = RX.zombies()
        local visible = 0
        for _, z in ipairs(list) do
            local anchor = z.head or z.torso
            local pos = anchor.Position
            local dist = (pos - origin).Magnitude
            if dist <= maxDist and visible < 70 then
                visible = visible + 1
                local hp = math.floor(z.hum.Health)
                local maxHp = math.floor(z.hum.MaxHealth)
                local col = Color3.fromRGB(255, 90, 90)
                if z.name == "Brute" or z.name == "Juggernaut" then col = Color3.fromRGB(255, 160, 60) end
                if z.name == "Runner" or z.name == "Swarmer" or z.name == "Leaper" then col = Color3.fromRGB(255, 220, 120) end
                RX.espText(string.format("%s  %d/%d  %dm", z.name, hp, maxHp, math.floor(dist)), pos + Vector3.new(0, 2.2, 0), col)
            end
        end
        S.targets = visible
    end
    if cfg.loot then
        local n = 0
        for _, folderName in ipairs({ "ZY_Loot", "ZY_Supply", "ZY_Presents" }) do
            local folder = workspace:FindFirstChild(folderName)
            if folder then
                for _, item in ipairs(folder:GetChildren()) do
                    if n < 24 then
                        local part = item:IsA("BasePart") and item or item:FindFirstChildWhichIsA("BasePart", true)
                        if part then
                            local dist = (part.Position - origin).Magnitude
                            if dist <= maxDist then
                                n = n + 1
                                local col = folderName == "ZY_Presents" and Color3.fromRGB(140, 255, 170) or Color3.fromRGB(120, 200, 255)
                                RX.espText(string.format("%s %dm", item.Name, math.floor(dist)), part.Position + Vector3.new(0, 2, 0), col)
                            end
                        end
                    end
                end
            end
        end
    end
end

--// ===================== AIMBOT / TRIGGERBOT =====================
RX.findTarget = function()
    local cam = workspace.CurrentCamera
    local ch, root = RX.char()
    if not cam or not root then return nil end
    local vp = cam.ViewportSize
    local center = Vector2.new(vp.X * 0.5, vp.Y * 0.5)
    local fov = tonumber(S.aim.fov) or 150
    local bone = S.aim.bone
    local best, bestScore
    for _, z in ipairs(RX.zombies()) do
        local anchor = (bone == "Torso" and z.torso) or z.head or z.torso
        if anchor then
            local ok, sp = pcall(function() return cam:WorldToViewportPoint(anchor.Position) end)
            if ok and sp.Z > 0 then
                local dx = sp.X - center.X
                local dy = sp.Y - center.Y
                local distPx = math.sqrt(dx * dx + dy * dy)
                if distPx <= fov then
                    local score = distPx
                    if not bestScore or score < bestScore then
                        best = { zombie = z, anchor = anchor, sp = sp, dx = dx, dy = dy, distPx = distPx }
                        bestScore = score
                    end
                end
            end
        end
    end
    return best
end

RX.releaseMouse = function()
    if S.holding then
        S.holding = false
        pcall(function() mouse1release() end)
    end
end

RX.combatTick = function()
    if not S.isMatch then
        RX.releaseMouse()
        return
    end
    local target = RX.findTarget()
    if target then
        S.nearest = math.floor((target.sp.Z))
        if S.autoAim then
            local smooth = math.clamp((tonumber(S.aim.smooth) or 30) / 100, 0.02, 1)
            local mx = target.dx * smooth
            local my = target.dy * smooth
            if math.abs(mx) > 0.5 or math.abs(my) > 0.5 then
                pcall(function() mousemoverel(mx, my) end)
            end
        end
        if S.autoFire and target.distPx < math.max(18, (tonumber(S.aim.fov) or 150) * 0.18) then
            if not S.holding then
                S.holding = true
                pcall(function() mouse1press() end)
            end
        else
            RX.releaseMouse()
        end
        S.phase = "target"
    else
        S.nearest = -1
        RX.releaseMouse()
        S.phase = "idle"
    end
end

--// ===================== EXPLOITS (client-trusted attributes) =====================
RX.clearAttr = function(name)
    pcall(function() P:SetAttribute(name, nil) end)
    S.applied[name] = nil
end

RX.setAttr = function(name, value)
    pcall(function() P:SetAttribute(name, value) end)
    S.applied[name] = true
end

RX.applyExploits = function()
    local ex = S.exploits
    -- Infinita: o cliente para de decrementar o pente (NoAmmo)
    if ex.infAmmo then
        if not S.applied.NoAmmo then RX.setAttr("NoAmmo", true) end
    elseif S.applied.NoAmmo then
        RX.clearAttr("NoAmmo")
    end
    -- Recarga instantanea (ReloadMul/QuickReload)
    if ex.fastReload then
        RX.setAttr("ReloadMul", 0.05)
        RX.setAttr("QuickReload", 0.05)
    elseif S.applied.ReloadMul then
        RX.clearAttr("ReloadMul")
        RX.clearAttr("QuickReload")
    end
    -- Sem recuo
    if ex.noRecoil then
        RX.setAttr("RecoilMul", 0)
    elseif S.applied.RecoilMul then
        RX.clearAttr("RecoilMul")
    end
    -- Pierce (balas atravessam zumbis)
    if ex.pierce then
        RX.setAttr("Pierce", tonumber(ex.pierceValue) or 4)
    elseif S.applied.Pierce then
        RX.clearAttr("Pierce")
    end
end

RX.clearAllExploits = function()
    RX.clearAttr("NoAmmo")
    RX.clearAttr("ReloadMul")
    RX.clearAttr("QuickReload")
    RX.clearAttr("RecoilMul")
    RX.clearAttr("Pierce")
end

--// ===================== MATCH AUTOMATION =====================
RX.autoReloadTick = function()
    if not S.autoReload or not S.isMatch then return end
    if S.holding then return end
    if os.clock() - (S.lastReloadAt or 0) < 0.45 then return end
    S.lastReloadAt = os.clock()
    RX.fireRemote("Reload")
end

RX.autoUpgradeTick = function()
    if not S.autoUpgrade then return end
    local gui = P.PlayerGui:FindFirstChild("ZY_Upgrades")
    if not gui or not gui.Enabled then return end
    if os.clock() - S.upgradeAt < 0.7 then return end
    S.upgradeAt = os.clock()
    local buttons = {}
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("TextButton") and d.Visible and d.AbsoluteSize.X > 70 and d.AbsoluteSize.Y > 30 then
            local p = d
            local vis = true
            while p and p ~= gui do
                if p:IsA("GuiObject") and p.Visible == false then vis = false break end
                p = p.Parent
            end
            if vis then buttons[#buttons + 1] = d end
        end
    end
    table.sort(buttons, function(a, b) return a.AbsolutePosition.X < b.AbsolutePosition.X end)
    local pick = buttons[math.clamp(tonumber(S.upgradePick) or 1, 1, math.max(#buttons, 1))]
    if pick then
        local ap, as = pick.AbsolutePosition, pick.AbsoluteSize
        S.upgradeClick = { x = ap.X + as.X * 0.5, y = ap.Y + as.Y * 0.5, at = os.clock() }
        if os.clock() - (S.lastUpgradeClick or 0) > 0.8 then
            S.lastUpgradeClick = os.clock()
            pcall(function()
                mousemoveabs(S.upgradeClick.x, S.upgradeClick.y)
                task.wait(0.05)
                mouse1click()
            end)
            RX.notify("upgrade pick " .. tostring(S.upgradePick))
        end
    end
end

RX.autoContinueTick = function()
    if not S.autoContinue then return end
    local rewards = P.PlayerGui:FindFirstChild("ZY_Rewards")
    if rewards and rewards.Enabled and os.clock() - (S.lastContinue or 0) > 1.2 then
        S.lastContinue = os.clock()
        RX.fireRemote("Continue")
    end
end

--// ===================== LOBBY ACTIONS =====================
RX.lobbyAction = function(action)
    if action == "playSolo" then
        RX.fireRemote("Play", "Solo", nil, 1)
        RX.notify("starting solo mission")
    elseif action == "playQueue" then
        RX.fireRemote("Play", "Queue", nil, 1)
        RX.notify("queued")
    elseif action == "goNow" then
        RX.fireRemote("Play", "GoNow")
        RX.notify("go now")
    elseif action == "cancel" then
        RX.fireRemote("Play", "Cancel")
        RX.notify("queue cancelled")
    elseif action == "leave" then
        RX.fireRemote("Leave")
        RX.notify("leaving match")
    elseif action == "codes" then
        local sent = 0
        for _, code in ipairs(CODES) do
            if RX.fireRemote("Codes", code) then sent = sent + 1 end
            task.wait(0.35)
        end
        RX.notify("codes sent: " .. sent)
    elseif action == "gym" then
        local prompt = RX.findPrompt("TrainPrompt", "TRAIN")
        if prompt then
            RX.teleportToPrompt(prompt)
            task.wait(0.35)
            pcall(function() fireproximityprompt(prompt) end)
            RX.notify("training")
        else
            RX.notify("gym not found")
        end
    elseif action == "freeboosts" then
        local prompt = RX.findPrompt("ZY_FreeBoostsPrompt", "FREE BOOSTS")
        if prompt then
            RX.teleportToPrompt(prompt)
            task.wait(0.35)
            pcall(function() fireproximityprompt(prompt) end)
            RX.notify("free boosts")
        else
            RX.notify("coach not found")
        end
    end
end

RX.lobbyTeleport = function(which)
    local prompt
    if which == "missions" then prompt = RX.findPrompt(nil, "View missions")
    elseif which == "quartermaster" then prompt = RX.findPrompt(nil, "Supply crates")
    elseif which == "gunsmith" then prompt = RX.findPrompt(nil, "Weapon store")
    elseif which == "skilltree" then prompt = RX.findPrompt("TreePrompt", nil)
    elseif which == "gym" then prompt = RX.findPrompt("TrainPrompt", "TRAIN")
    elseif which == "heavy" then prompt = RX.findPrompt("TrainPrompt", "UNLOCK")
    elseif which == "coach" then prompt = RX.findPrompt("ZY_FreeBoostsPrompt", nil)
    end
    if prompt then
        RX.teleportToPrompt(prompt)
        RX.notify("tp " .. which)
        return true
    end
    RX.notify(which .. " not found")
    return false
end

RX.lobbyTick = function()
    if not S.isLobby then return end
    if os.clock() - S.lobbyPromptAt < 0.5 then return end
    S.lobbyPromptAt = os.clock()
    if S.autoGym then
        local prompt = RX.findPrompt("TrainPrompt", "TRAIN")
        if prompt then
            RX.teleportToPrompt(prompt)
            pcall(function() fireproximityprompt(prompt) end)
            S.phase = "gym"
        end
    elseif S.autoFreeBoosts then
        local prompt = RX.findPrompt("ZY_FreeBoostsPrompt", nil)
        if prompt then
            RX.teleportToPrompt(prompt)
            pcall(function() fireproximityprompt(prompt) end)
            S.phase = "boosts"
        end
    end
end

--// ===================== PLAYER UTILITIES =====================
RX.applyPlayer = function()
    local ch, root, hum = RX.char()
    if hum then
        if (tonumber(S.speed) or 0) > 0 then pcall(function() hum.WalkSpeed = tonumber(S.speed) end) end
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

--// ===================== WINDOW + HOME + DISCORD =====================
local Window = Library:CreateWindow({
    Logo = "rbxassetid://98507253428744",
    LogoSize = UDim2.fromOffset(126, 42),
    Title = "Frutuoso",
    Footer = "OPERATION Z-DAY",
    Size = UDim2.fromOffset(960, 570),
    Center = true,
    AutoShow = true,
    Resizable = true,
    ToggleKeybind = Enum.KeyCode.RightControl,
})
Window:SetVersion("v0.1")

Window:AddHomeTab({
    Username = P.DisplayName,
    GameName = "Operation Z-Day",
    Creator = "jCaffie",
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

--// ===================== COMBAT TAB =====================
local CombatTab = Window:AddTab("Combat", "crosshair")
local AimBox = UI:ControlBox(CombatTab, "Left", "Aimbot", "crosshair")
ui.autoAimToggle = AimBox:AddToggle("AutoAim", {
    Text = "Aim Assist",
    Default = S.autoAim,
    Callback = function(v) S.autoAim = v == true; RX.savePrefs() end,
})
ui.autoFireToggle = AimBox:AddToggle("AutoFire", {
    Text = "Auto Fire",
    Default = S.autoFire,
    Callback = function(v) S.autoFire = v == true; RX.savePrefs() end,
})
ui.aimFovSlider = AimBox:AddSlider("AimFov", {
    Text = "FOV",
    Default = 150,
    Min = 40,
    Max = 420,
    Rounding = 0,
    Callback = function(v) S.aim.fov = tonumber(v) or 150; RX.savePrefs() end,
})
ui.aimSmoothSlider = AimBox:AddSlider("AimSmooth", {
    Text = "Smooth",
    Default = 30,
    Min = 5,
    Max = 100,
    Rounding = 0,
    Suffix = "%",
    Callback = function(v) S.aim.smooth = tonumber(v) or 30; RX.savePrefs() end,
})
ui.aimBoneDropdown = AimBox:AddDropdown("AimBone", {
    Text = "Bone",
    Values = BONES,
    Default = 1,
    Callback = function(v)
        local pick = v
        if type(pick) == "table" then for k in pairs(pick) do pick = k break end end
        if pick == "Head" or pick == "Torso" then S.aim.bone = pick; RX.savePrefs() end
    end,
})

local ExploitBox = UI:ControlBox(CombatTab, "Left", "Exploits", "zap")
ui.infAmmoToggle = ExploitBox:AddToggle("InfAmmo", {
    Text = "Infinite Ammo",
    Default = S.exploits.infAmmo,
    Callback = function(v) S.exploits.infAmmo = v == true; RX.savePrefs() end,
})
ui.fastReloadToggle = ExploitBox:AddToggle("FastReload", {
    Text = "Instant Reload",
    Default = S.exploits.fastReload,
    Callback = function(v) S.exploits.fastReload = v == true; RX.savePrefs() end,
})
ui.noRecoilToggle = ExploitBox:AddToggle("NoRecoil", {
    Text = "No Recoil",
    Default = S.exploits.noRecoil,
    Callback = function(v) S.exploits.noRecoil = v == true; RX.savePrefs() end,
})
ui.pierceToggle = ExploitBox:AddToggle("Pierce", {
    Text = "Pierce",
    Default = S.exploits.pierce,
    Callback = function(v) S.exploits.pierce = v == true; RX.savePrefs() end,
})
ui.pierceSlider = ExploitBox:AddSlider("PierceValue", {
    Text = "Pierce Amount",
    Default = 4,
    Min = 1,
    Max = 20,
    Rounding = 0,
    Callback = function(v) S.exploits.pierceValue = tonumber(v) or 4; RX.savePrefs() end,
})

local CombatStatus = UI:StatusBox(CombatTab, "Right", "Status", "activity")
ui.cTiles = UI.Tiles(CombatStatus, {
    Columns = 3,
    Items = {
        { Key = "targets", Label = "Zombies", Value = "0" },
        { Key = "nearest", Label = "Nearest", Value = "—" },
        { Key = "phase", Label = "Phase", Value = "idle" },
    },
})
ui.cTarget = UI.Row(CombatStatus, { Label = "Holding fire", Right = "Badge", Value = "no", Tone = "Neutral" })
ui.cKills = UI.Row(CombatStatus, { Label = "Kills", Value = "0" })
ui.cDamage = UI.Row(CombatStatus, { Label = "Damage", Value = "0" })
ui.cXp = UI.Row(CombatStatus, { Label = "XP", Value = "0" })
ui.cCredits = UI.Row(CombatStatus, { Label = "Credits", Value = "0" })
ui.cMessage = UI.Row(CombatStatus, { Label = "Message", Value = "—", Last = true })

--// ===================== ESP TAB =====================
local EspTab = Window:AddTab("ESP", "eye")
local EspBox = UI:ControlBox(EspTab, "Left", "ESP", "eye")
ui.espZombiesToggle = EspBox:AddToggle("EspZombies", {
    Text = "Zombies",
    Default = true,
    Callback = function(v) S.esp.zombies = v == true; RX.savePrefs() end,
})
ui.espLootToggle = EspBox:AddToggle("EspLoot", {
    Text = "Loot",
    Default = true,
    Callback = function(v) S.esp.loot = v == true; RX.savePrefs() end,
})
ui.espDistanceSlider = EspBox:AddSlider("EspDistance", {
    Text = "Distance",
    Default = 300,
    Min = 50,
    Max = 800,
    Rounding = 0,
    Callback = function(v) S.esp.distance = tonumber(v) or 300; RX.savePrefs() end,
})
local EspStatus = UI:StatusBox(EspTab, "Right", "Info", "activity")
ui.espZombiesRow = UI.Row(EspStatus, { Label = "Visible zombies", Value = "0" })
ui.espNearestRow = UI.Row(EspStatus, { Label = "Nearest", Value = "—" })
ui.espLootRow = UI.Row(EspStatus, { Label = "Loot", Value = "0", Last = true })

--// ===================== MATCH TAB =====================
if S.isMatch then
    local MatchTab = Window:AddTab("Match", "shield")
    local AutoBox = UI:ControlBox(MatchTab, "Left", "Automation", "shield")
    ui.autoReloadToggle = AutoBox:AddToggle("AutoReload", {
        Text = "Auto Reload",
        Default = S.autoReload,
        Callback = function(v) S.autoReload = v == true; RX.savePrefs() end,
    })
    ui.autoUpgradeToggle = AutoBox:AddToggle("AutoUpgrade", {
        Text = "Auto Pick Upgrade",
        Default = S.autoUpgrade,
        Callback = function(v) S.autoUpgrade = v == true; RX.savePrefs() end,
    })
    ui.autoContinueToggle = AutoBox:AddToggle("AutoContinue", {
        Text = "Auto Continue",
        Default = S.autoContinue,
        Callback = function(v) S.autoContinue = v == true; RX.savePrefs() end,
    })
    UI.ButtonRow(AutoBox, {
        { Text = "Reload Now", Func = function() RX.fireRemote("Reload"); RX.notify("reload") end },
        { Text = "Leave", Func = function() RX.fireRemote("Leave"); RX.notify("leaving") end },
    })

    local MatchStatus = UI:StatusBox(MatchTab, "Right", "Run", "activity")
    ui.mRun = UI.Tiles(MatchStatus, {
        Columns = 3,
        Items = {
            { Key = "kills", Label = "Kills", Value = "0" },
            { Key = "xp", Label = "XP", Value = "0" },
            { Key = "credits", Label = "Credits", Value = "0" },
        },
    })
    ui.mLevel = UI.Row(MatchStatus, { Label = "Level", Value = "1" })
    ui.mClass = UI.Row(MatchStatus, { Label = "Class", Value = "—" })
    ui.mWeapon = UI.Row(MatchStatus, { Label = "Weapon", Value = "—" })
    ui.mMessage = UI.Row(MatchStatus, { Label = "Message", Value = "—", Last = true })
end

--// ===================== LOBBY TAB =====================
if S.isLobby then
    local LobbyTab = Window:AddTab("Lobby", "door-open")
    local PlayBox = UI:ControlBox(LobbyTab, "Left", "Play", "door-open")
    UI.ButtonRow(PlayBox, {
        { Text = "Solo", Func = function() RX.lobbyAction("playSolo") end },
        { Text = "Queue", Func = function() RX.lobbyAction("playQueue") end },
    })
    UI.ButtonRow(PlayBox, {
        { Text = "Go Now", Func = function() RX.lobbyAction("goNow") end },
        { Text = "Cancel", Func = function() RX.lobbyAction("cancel") end },
    })

    local StationBox = UI:ControlBox(LobbyTab, "Left", "Stations", "map-pin")
    UI.ButtonRow(StationBox, {
        { Text = "Missions", Func = function() RX.lobbyTeleport("missions") end },
        { Text = "Quartermaster", Func = function() RX.lobbyTeleport("quartermaster") end },
    })
    UI.ButtonRow(StationBox, {
        { Text = "Gunsmith", Func = function() RX.lobbyTeleport("gunsmith") end },
        { Text = "Skill Tree", Func = function() RX.lobbyTeleport("skilltree") end },
    })
    UI.ButtonRow(StationBox, {
        { Text = "Gym", Func = function() RX.lobbyTeleport("gym") end },
        { Text = "Heavy", Func = function() RX.lobbyTeleport("heavy") end },
    })
    UI.ButtonRow(StationBox, {
        { Text = "Coach", Func = function() RX.lobbyTeleport("coach") end },
        { Text = "Range", Func = function() RX.lobbyTeleport("range") end },
    })

    local LobbyAutoBox = UI:ControlBox(LobbyTab, "Left", "Automation", "zap")
    ui.autoGymToggle = LobbyAutoBox:AddToggle("AutoGym", {
        Text = "Auto Gym",
        Default = S.autoGym,
        Callback = function(v) S.autoGym = v == true; RX.savePrefs() end,
    })
    ui.autoBoostsToggle = LobbyAutoBox:AddToggle("AutoBoosts", {
        Text = "Auto Free Boosts",
        Default = S.autoFreeBoosts,
        Callback = function(v) S.autoFreeBoosts = v == true; RX.savePrefs() end,
    })
    UI.ButtonRow(LobbyAutoBox, {
        { Text = "Redeem Codes", Func = function() task.spawn(function() RX.lobbyAction("codes") end) end },
        { Text = "Free Boosts", Func = function() task.spawn(function() RX.lobbyAction("freeboosts") end) end },
    })

    local LobbyStatus = UI:StatusBox(LobbyTab, "Right", "Profile", "activity")
    ui.loTiles = UI.Tiles(LobbyStatus, {
        Columns = 3,
        Items = {
            { Key = "level", Label = "Level", Value = "1" },
            { Key = "credits", Label = "Credits", Value = "0" },
            { Key = "bells", Label = "Bells", Value = "0" },
        },
    })
    ui.loClass = UI.Row(LobbyStatus, { Label = "Class", Value = "—" })
    ui.loXp = UI.Row(LobbyStatus, { Label = "XP", Value = "0" })
    ui.loStrength = UI.Row(LobbyStatus, { Label = "Strength", Value = "0" })
    ui.loCrates = UI.Row(LobbyStatus, { Label = "Crates", Value = "—" })
    ui.loMessage = UI.Row(LobbyStatus, { Label = "Message", Value = "—", Last = true })
end

--// ===================== PLAYER TAB =====================
local PlayerTab = Window:AddTab("Player", "user")
local UtilBox = UI:ControlBox(PlayerTab, "Left", "Character", "user")
ui.speedSlider = UtilBox:AddSlider("SpeedSlider", {
    Text = "Speed",
    Default = 0,
    Min = 0,
    Max = 120,
    Rounding = 0,
    Callback = function(v) S.speed = tonumber(v) or 0 end,
})
ui.jumpSlider = UtilBox:AddSlider("JumpSlider", {
    Text = "Jump",
    Default = 0,
    Min = 0,
    Max = 240,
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
local PlayerStatus = UI:StatusBox(PlayerTab, "Right", "Info", "activity")
ui.pHealth = UI.Row(PlayerStatus, { Label = "Health", Value = "100" })
ui.pPos = UI.Row(PlayerStatus, { Label = "Position", Value = "—", Last = true })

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
        local c = rawget(getgenv(), "__FrutuosoZDayControl")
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

local ThemingBox = UI:ControlBox(ConfigTab, "Left", "Theming", "paintbrush")
local function BindThemeColor(LabelText, SchemeKey, PickerIdx)
    local Row = ThemingBox:AddLabel(LabelText)
    Row:AddColorPicker(PickerIdx, {
        Default = Library.Scheme[SchemeKey],
        Title = LabelText,
        Callback = function(Color)
            Library.Scheme[SchemeKey] = Color
            local SchemeOption = Library.Options[SchemeKey]
            if SchemeOption and SchemeOption ~= Library.Options[PickerIdx] and SchemeOption.SetValueRGB then
                SchemeOption:SetValueRGB(Color)
            end
            Library:UpdateColorsUsingRegistry()
        end,
    })
end
BindThemeColor("Accent", "AccentColor", "AccentPicker")
BindThemeColor("Backgrounds", "BackgroundColor", "BackgroundPicker")
BindThemeColor("Main Backgrounds", "MainColor", "MainPicker")
BindThemeColor("Outline", "OutlineColor", "OutlinePicker")
BindThemeColor("Text Color", "FontColor", "FontPicker")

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
    local kills = tonumber(P:GetAttribute("Kills")) or 0
    local dmg = tonumber(P:GetAttribute("StatDamage")) or 0
    local xp = tonumber(P:GetAttribute("Xp")) or 0
    local xpNeed = tonumber(P:GetAttribute("XpNeed")) or 0
    local credits = tonumber(P:GetAttribute("RunCredits")) or 0
    local level = tonumber(P:GetAttribute("Level")) or 1
    local bells = tonumber(P:GetAttribute("Bells")) or 0
    local strength = tonumber(P:GetAttribute("Strength")) or 0
    local class = tostring(P:GetAttribute("Class") or "—")
    local arsenal = P:GetAttribute("Arsenal")
    if type(arsenal) == "table" then
        local first = next(arsenal)
        arsenal = first and tostring(first) or "—"
    elseif type(arsenal) ~= "string" or arsenal == "" then
        arsenal = "—"
    end
    if ui.cTiles then
        pcall(function() ui.cTiles:Set("targets", tostring(S.targets)) end)
        pcall(function() ui.cTiles:Set("nearest", S.nearest >= 0 and (tostring(S.nearest) .. "m") or "—") end)
        pcall(function() ui.cTiles:Set("phase", tostring(S.phase)) end)
    end
    if ui.cTarget then ui.cTarget:SetValue(S.holding and "yes" or "no", S.holding and "Success" or "Neutral") end
    if ui.cKills then ui.cKills:SetValue(tostring(kills)) end
    if ui.cDamage then ui.cDamage:SetValue(tostring(dmg)) end
    if ui.cXp then ui.cXp:SetValue(tostring(xp) .. "/" .. tostring(xpNeed)) end
    if ui.cCredits then ui.cCredits:SetValue(tostring(credits)) end
    if ui.cMessage then ui.cMessage:SetValue(S.message ~= "" and S.message or "—") end
    if ui.espZombiesRow then
        ui.espZombiesRow:SetValue(tostring(S.targets))
        ui.espNearestRow:SetValue(S.nearest >= 0 and (tostring(S.nearest) .. "m") or "—")
        local lootCount = 0
        for _, folderName in ipairs({ "ZY_Loot", "ZY_Supply", "ZY_Presents" }) do
            local folder = workspace:FindFirstChild(folderName)
            if folder then lootCount = lootCount + #folder:GetChildren() end
        end
        ui.espLootRow:SetValue(tostring(lootCount))
    end
    if ui.mRun then
        pcall(function() ui.mRun:Set("kills", tostring(kills)) end)
        pcall(function() ui.mRun:Set("xp", tostring(xp)) end)
        pcall(function() ui.mRun:Set("credits", tostring(credits)) end)
        ui.mLevel:SetValue(tostring(level))
        ui.mClass:SetValue(class)
        ui.mWeapon:SetValue(arsenal)
        ui.mMessage:SetValue(S.message ~= "" and S.message or "—")
    end
    if ui.loTiles then
        pcall(function() ui.loTiles:Set("level", tostring(level)) end)
        pcall(function() ui.loTiles:Set("credits", tostring(credits)) end)
        pcall(function() ui.loTiles:Set("bells", tostring(bells)) end)
        ui.loClass:SetValue(class)
        ui.loXp:SetValue(tostring(xp) .. "/" .. tostring(xpNeed))
        ui.loStrength:SetValue(tostring(strength))
        local crates = P:GetAttribute("Crates")
        if type(crates) == "table" then
            local parts = {}
            for k, v in pairs(crates) do parts[#parts + 1] = tostring(k) .. "=" .. tostring(v) end
            crates = table.concat(parts, " ")
        end
        ui.loCrates:SetValue(tostring(crates or "—"))
        ui.loMessage:SetValue(S.message ~= "" and S.message or "—")
    end
    if ui.pHealth then
        local _, _, hum = RX.char()
        ui.pHealth:SetValue(tostring(hum and math.floor(hum.Health) or 0))
        local _, root = RX.char()
        ui.pPos:SetValue(root and string.format("%d,%d,%d", math.floor(root.Position.X), math.floor(root.Position.Y), math.floor(root.Position.Z)) or "—")
    end
end

--// ===================== HEADLESS CONTROL =====================
local stateGui = Instance.new("ScreenGui")
stateGui.Name = "FrutuosoZDayState"
stateGui.ResetOnSpawn = false
stateGui.IgnoreGuiInset = true
stateGui.DisplayOrder = 999
stateGui.Parent = P:WaitForChild("PlayerGui")

local control = Instance.new("BindableFunction")
control.Name = "FrutuosoZDayControl"
control.Parent = stateGui
getgenv().__FrutuosoZDayControl = control

local function unload()
    if not S.alive then return true end
    S.alive = false
    S.autoAim = false
    S.autoFire = false
    S.autoReload = false
    S.autoUpgrade = false
    S.autoContinue = false
    S.autoGym = false
    S.autoFreeBoosts = false
    RX.releaseMouse()
    RX.clearAllExploits()
    if S.fullbright then RX.setFullbright(false) end
    RX.clearEsp()
    pcall(function() UI:Destroy() end)
    for _, conn in ipairs(S.connections) do pcall(function() conn:Disconnect() end) end
    table.clear(S.connections)
    if rawget(getgenv(), "__FrutuosoZDayControl") == control then
        getgenv().__FrutuosoZDayControl = nil
    end
    if rawget(getgenv(), "__frutuosoZDayDebug") then
        getgenv().__frutuosoZDayDebug = nil
    end
    if stateGui then pcall(function() stateGui:Destroy() end) end
    pcall(function() Library:Unload() end)
    return true
end

RX.statusTable = function()
    return {
        ok = true,
        alive = S.alive,
        placeId = S.placeId,
        isLobby = S.isLobby,
        isMatch = S.isMatch,
        autoAim = S.autoAim,
        autoFire = S.autoFire,
        holding = S.holding,
        autoReload = S.autoReload,
        autoUpgrade = S.autoUpgrade,
        autoContinue = S.autoContinue,
        autoGym = S.autoGym,
        autoFreeBoosts = S.autoFreeBoosts,
        phase = S.phase,
        message = S.message,
        targets = S.targets,
        nearest = S.nearest,
        esp = { zombies = S.esp.zombies, loot = S.esp.loot, distance = S.esp.distance },
        aim = { fov = S.aim.fov, smooth = S.aim.smooth, bone = S.aim.bone },
        exploits = { infAmmo = S.exploits.infAmmo, fastReload = S.exploits.fastReload, noRecoil = S.exploits.noRecoil, pierce = S.exploits.pierce, pierceValue = S.exploits.pierceValue },
        applied = S.applied,
        kills = tonumber(P:GetAttribute("Kills")) or 0,
        damage = tonumber(P:GetAttribute("StatDamage")) or 0,
        xp = tonumber(P:GetAttribute("Xp")) or 0,
        level = tonumber(P:GetAttribute("Level")) or 1,
        credits = tonumber(P:GetAttribute("RunCredits")) or 0,
        bells = tonumber(P:GetAttribute("Bells")) or 0,
        class = P:GetAttribute("Class"),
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
            setToggle("autoAim", "autoAimToggle", true)
            setToggle("autoFire", "autoFireToggle", true)
            S.exploits.infAmmo = true
            setToggle("autoReload", "autoReloadToggle", true)
            S.phase = "started"
            return { ok = true }
        elseif cmd == "Stop" then
            setToggle("autoAim", "autoAimToggle", false)
            setToggle("autoFire", "autoFireToggle", false)
            RX.releaseMouse()
            S.phase = "idle"
            return { ok = true }
        elseif cmd == "Configure" then
            if type(arg) == "table" then
                for k, v in pairs(arg) do
                    if k == "autoAim" then setToggle("autoAim", "autoAimToggle", v)
                    elseif k == "autoFire" then setToggle("autoFire", "autoFireToggle", v)
                    elseif k == "autoReload" then setToggle("autoReload", "autoReloadToggle", v)
                    elseif k == "autoUpgrade" then S.autoUpgrade = v == true; pcall(function() if ui.autoUpgradeToggle then ui.autoUpgradeToggle:SetValue(v == true) end end); RX.savePrefs()
                    elseif k == "autoContinue" then S.autoContinue = v == true; pcall(function() if ui.autoContinueToggle then ui.autoContinueToggle:SetValue(v == true) end end); RX.savePrefs()
                    elseif k == "autoGym" then S.autoGym = v == true; pcall(function() if ui.autoGymToggle then ui.autoGymToggle:SetValue(v == true) end end); RX.savePrefs()
                    elseif k == "autoFreeBoosts" then S.autoFreeBoosts = v == true; pcall(function() if ui.autoBoostsToggle then ui.autoBoostsToggle:SetValue(v == true) end end); RX.savePrefs()
                    elseif k == "esp" and type(v) == "table" then
                        for kk, vv in pairs(v) do if S.esp[kk] ~= nil and type(vv) == type(S.esp[kk]) then S.esp[kk] = vv end end
                        RX.savePrefs()
                    elseif k == "aim" and type(v) == "table" then
                        for kk, vv in pairs(v) do if S.aim[kk] ~= nil and type(vv) == type(S.aim[kk]) then S.aim[kk] = vv end end
                        RX.savePrefs()
                    elseif k == "exploits" and type(v) == "table" then
                        for kk, vv in pairs(v) do if S.exploits[kk] ~= nil and type(vv) == type(S.exploits[kk]) then S.exploits[kk] = vv end end
                        RX.savePrefs()
                    elseif k == "upgradePick" then S.upgradePick = tonumber(v) or 1
                    end
                end
            end
            return { ok = true }
        elseif cmd == "Fire" then
            local action = tostring(arg or "")
            if action == "reload" then RX.fireRemote("Reload"); return { ok = true } end
            if action == "playSolo" then RX.lobbyAction("playSolo"); return { ok = true } end
            if action == "playQueue" then RX.lobbyAction("playQueue"); return { ok = true } end
            if action == "goNow" then RX.lobbyAction("goNow"); return { ok = true } end
            if action == "cancel" then RX.lobbyAction("cancel"); return { ok = true } end
            if action == "leave" then RX.lobbyAction("leave"); return { ok = true } end
            if action == "codes" then RX.lobbyAction("codes"); return { ok = true } end
            if action == "gym" then RX.lobbyAction("gym"); return { ok = true } end
            if action == "freeboosts" then RX.lobbyAction("freeboosts"); return { ok = true } end
            if action == "clearExploits" then RX.clearAllExploits(); return { ok = true } end
            if action:sub(1, 2) == "tp" then
                return { ok = RX.lobbyTeleport(action:sub(3)) }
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
if S.isMatch then
    pcall(function() ui.infAmmoToggle:SetValue(S.exploits.infAmmo) end)
    pcall(function() ui.fastReloadToggle:SetValue(S.exploits.fastReload) end)
    pcall(function() ui.noRecoilToggle:SetValue(S.exploits.noRecoil) end)
    pcall(function() ui.pierceToggle:SetValue(S.exploits.pierce) end)
    pcall(function() ui.autoAimToggle:SetValue(S.autoAim) end)
    pcall(function() ui.autoFireToggle:SetValue(S.autoFire) end)
    pcall(function() ui.autoReloadToggle:SetValue(S.autoReload) end)
    pcall(function() ui.autoUpgradeToggle:SetValue(S.autoUpgrade) end)
    pcall(function() ui.autoContinueToggle:SetValue(S.autoContinue) end)
elseif S.isLobby then
    pcall(function() ui.autoGymToggle:SetValue(S.autoGym) end)
    pcall(function() ui.autoBoostsToggle:SetValue(S.autoFreeBoosts) end)
end

getgenv().__frutuosoZDayDebug = { RX = RX, S = S, ui = ui }

if Library.Tabs.Home then Library.Tabs.Home:SetSelected(true) end
Library.ToggleKeybind = Library.Options.MenuKeybind
Library:SetAdaptiveSize(true)
Library:SetToggleButtonVisible(true)
Library:SetIslandEnabled(true)

RX.refreshLabels()
pcall(RefreshSizeLabel)

task.spawn(function()
    while S.alive do
        pcall(RX.applyExploits)
        pcall(RX.autoReloadTick)
        pcall(RX.autoContinueTick)
        task.wait(0.25)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.applyPlayer)
        task.wait(0.3)
    end
end)

task.spawn(function()
    while S.alive do
        if S.isMatch then pcall(RX.combatTick) end
        task.wait(0.03)
    end
end)

task.spawn(function()
    while S.alive do
        pcall(RX.espTick)
        task.wait(0.14)
    end
end)

task.spawn(function()
    while S.alive do
        if S.isMatch then
            pcall(RX.autoUpgradeTick)
        else
            pcall(RX.lobbyTick)
        end
        pcall(RX.refreshLabels)
        pcall(RefreshSizeLabel)
        task.wait(0.25)
    end
end)

print("[Frutuoso HUB] Operation Z-Day loaded (" .. tostring(game.PlaceId) .. ")")
