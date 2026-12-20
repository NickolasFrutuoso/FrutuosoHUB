--[[
    Frutuoso HUB — Loader / Key System
    ============================================================================
    Tela "Frutuoso | Loader": janela 880 px de largura com altura automática (header
    60 + Home + rodapé 52), centralizada, overlay 55%, BuilderSans. Sem barra de abas:
    a Home é a única tela.

    Tudo que é do jogo/cliente é lido em tempo de execução: nome e ícone do jogo
    (GetProductInfo + universeId), Place ID, usuário/avatar, executor e versão.
    Os dados fixos de marca (logo, links, Discord) ficam na tabela BRAND abaixo.

    Como funciona:
      * "Load script" (ou ENTER) valida a key em CONFIG.KeyListUrl (JSON remoto),
        baixa CONFIG.DispatcherUrl (o intermediário), executa e fecha o Loader.
        O intermediário lê o PlaceId: se o jogo estiver em GAMES ele carrega o
        script daquele jogo; se não, mostra o aviso de jogo não suportado.
      * "Get a key" copia BRAND.KeyLink para a área de transferência.
      * Lista de keys (keys.json):
            { "keys": ["FRUTU-XXXX-XXXX-XXXX-XXXX"] }
        com validade (epoch em segundos):
            { "keys": [ { "key": "FRUTU-...", "expires": 1790000000 } ] }
        também aceita array simples ou mapa { "CHAVE": true }.
      * Console: tecla F2 (log da checagem / erros).
]]

local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local UserInputService = game:GetService("UserInputService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- ============================================================================
-- DADOS DE MARCA DO FRUTUOSO (o que ainda depende de link real está com TODO)
-- ============================================================================
local BRAND = {
    Title          = "FRUTUOSO",                     -- texto de fallback do logo (só aparece se a imagem não carregar)
    Logo           = "rbxassetid://98507253428744",  -- wordmark Frutuoso (mesma usada na Library; PNG original em Downloads\Frutuoso-logo.png)
    LogoSize       = UDim2.fromOffset(102, 34),      -- proporção 3:1 (imagem 1023x341)
    Kind           = "Loader",                       -- subtítulo do header
    Brand          = "Frutuoso",                     -- nome curto (card Discord, "Buy X Premium", copyright)
    HubName        = "Frutuoso HUB",
    Version        = "v0.1",                         -- versão do script (rodapé e linha "Script version" do card da key)
    DiscordInvite  = "discord.gg/frutuoso",          -- TODO: convite real do Discord (o botão copia esse link e a contagem online/membros vem da API do Discord por ele)
    DiscordLogo    = "rbxassetid://72895946939278",  -- logo quadrada do Discord do Frutuoso HUB (a mesma usada na Library)
    KeyLink        = "https://discord.gg/frutuoso",  -- TODO: link de como conseguir a key (site/Discord) — é o que o "Get a key" copia
    GameTitle      = "[⚔️] BLADE ODYSSEY",            -- só fallback: o nome real é lido do jogo atual (GetProductInfo)
    GameIcon       = "rbxthumb://type=GameIcon&id=9996328924&w=150&h=150", -- só fallback: o ícone real é lido do jogo atual (universeId)
    PriceMonthly   = "$4",                           -- TODO: preço da aba Purchase (aba desativada por enquanto)
    PriceLifetime  = "$7",                           -- TODO
    Copyright      = "© 2026 Frutuoso. All Rights Reserved.",
}

local CONFIG = {
    -- Lista remota de keys válidas (JSON, arquivo keys.json do repositório)
    KeyListUrl              = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/keys.json",
    -- Intermediário (Dispatcher.lua): lê o PlaceId do jogo e carrega o script certo
    DispatcherUrl           = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/Dispatcher.lua",
    -- Key/preferências salvas no workspace do executor
    KeyCacheFile            = "FrutuosoLoader/key.txt",
    PrefsFile               = "FrutuosoLoader/prefs.json",
    ConsoleKey              = Enum.KeyCode.F2,
}

-- ============================================================================
-- PALETA / FONTES / HELPERS
-- ============================================================================
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local COL = {
    Window   = rgb(22, 22, 22),     -- #161616
    Black    = rgb(0, 0, 0),
    Line     = rgb(28, 28, 28),     -- #1C1C1C
    Stroke   = rgb(36, 36, 36),     -- #242424
    Card     = rgb(19, 19, 19),     -- #131313
    Pill     = rgb(27, 27, 27),     -- #1B1B1B
    Input    = rgb(15, 15, 15),     -- #0F0F0F
    Light    = rgb(236, 236, 236),  -- #ECECEC
    Muted    = rgb(140, 140, 140),  -- #8C8C8C
    Dim      = rgb(92, 92, 92),     -- #5C5C5C
    Soft     = rgb(170, 170, 170),  -- #AAAAAA
    Dark     = rgb(12, 12, 12),     -- #0C0C0C
    Invisible = rgb(27, 42, 53),    -- #1B2A35 (texto dos botões vazios, igual ao original)
    Error    = rgb(224, 108, 108),  -- cor de erro (nossa adição)
    Success  = rgb(126, 201, 155),  -- verde do tema (mesmo da bolinha Connected / Library BarColor)
}
local WHITE = Color3.new(1, 1, 1)

local FONT_BOLD = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Bold, Enum.FontStyle.Normal)
local FONT_MED  = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Medium, Enum.FontStyle.Normal)
local FONT_REG  = Font.new("rbxasset://fonts/families/BuilderSans.json", Enum.FontWeight.Regular, Enum.FontStyle.Normal)

local AUTO_XY = Enum.AutomaticSize.XY

local function new(class, props)
    local inst = Instance.new(class)
    for k, v in pairs(props or {}) do inst[k] = v end
    return inst
end

local function round(inst, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r)
    c.Parent = inst
    return c
end

local function outline(inst, color, transparency, thickness)
    local s = Instance.new("UIStroke")
    s.Color = color
    s.Transparency = transparency or 0
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = inst
    return s
end

-- raio padrão do tema (mesmo dos cards / caixas de aviso)
local RADIUS = 10

-- estilo da imagem do jogo (canto arredondado + contorno do tema), usado na Home e em qualquer card
local function styleGameImage(imageObject)
    round(imageObject, RADIUS)
    outline(imageObject, COL.Stroke, 0, 1)
    return imageObject
end

local function gradient(inst, rotation, from, to)
    local g = Instance.new("UIGradient")
    g.Rotation = rotation
    g.Color = ColorSequence.new(from, to)
    g.Parent = inst
    return g
end

local function pad(inst, top, right, bottom, left)
    local p = Instance.new("UIPadding")
    p.PaddingTop = UDim.new(0, top)
    p.PaddingRight = UDim.new(0, right)
    p.PaddingBottom = UDim.new(0, bottom)
    p.PaddingLeft = UDim.new(0, left)
    p.Parent = inst
    return p
end

local function list(inst, direction, gap, hAlign, vAlign)
    local l = Instance.new("UIListLayout")
    l.FillDirection = direction == "Horizontal" and Enum.FillDirection.Horizontal or Enum.FillDirection.Vertical
    l.Padding = UDim.new(0, gap or 0)
    l.HorizontalAlignment = Enum.HorizontalAlignment[hAlign or "Left"]
    l.VerticalAlignment = Enum.VerticalAlignment[vAlign or "Top"]
    l.SortOrder = Enum.SortOrder.LayoutOrder
    l.Parent = inst
    return l
end

local function frame(props)
    local f = Instance.new("Frame")
    f.BackgroundTransparency = 1
    f.BorderSizePixel = 0
    for k, v in pairs(props or {}) do f[k] = v end
    return f
end

local function label(props)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.BorderSizePixel = 0
    l.Text = ""
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.FontFace = FONT_REG
    l.TextColor3 = COL.Light
    l.TextSize = 13
    for k, v in pairs(props or {}) do l[k] = v end
    return l
end

local function button(props)
    local b = Instance.new("TextButton")
    b.BackgroundTransparency = 1
    b.BorderSizePixel = 0
    b.AutoButtonColor = false
    b.Text = ""
    b.TextSize = 15
    b.TextColor3 = COL.Light
    for k, v in pairs(props or {}) do b[k] = v end
    return b
end

local function pill(props, text, textColor)
    local p = label({
        Size = UDim2.new(0, 0, 0, 0),
        AutomaticSize = AUTO_XY,
        BackgroundTransparency = 0,
        BackgroundColor3 = COL.Pill,
        Text = text,
        TextSize = 12,
        FontFace = FONT_MED,
        TextColor3 = textColor or COL.Muted,
    })
    for k, v in pairs(props or {}) do p[k] = v end
    round(p, 6)
    outline(p, COL.Stroke, 0, 1)
    pad(p, 5, 9, 5, 9)
    return p
end

local function card(parent, opts)
    opts = opts or {}
    local c = frame({
        Size = opts.size or UDim2.new(1, 0, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 0,
        BackgroundColor3 = COL.Card,
        LayoutOrder = opts.order or 1,
    })
    round(c, 10)
    outline(c, COL.Stroke, 0, 1)
    gradient(c, 115, WHITE, rgb(199, 199, 199))
    pad(c, 16, 16, 16, 16)
    list(c, "Vertical", opts.gap or 12, "Left", "Top")
    c.Parent = parent
    return c
end

-- ============================================================================
-- UTILITÁRIOS (key, arquivos, prefs)
-- ============================================================================
local function normalizeKey(s)
    return (tostring(s or ""):gsub("%s+", "")):upper()
end

local State = {
    loading = false,
    masked = false,
    playIntro = true,
    showUsername = true,
    consoleOpen = false,
}

local function canUseFiles()
    return type(isfile) == "function" and type(readfile) == "function" and type(writefile) == "function"
end

local function loadPrefs()
    if not canUseFiles() then return end
    local ok, data = pcall(function()
        if not isfile(CONFIG.PrefsFile) then return nil end
        local t = HttpService:JSONDecode(readfile(CONFIG.PrefsFile))
        if type(t) == "table" then return t end
    end)
    if ok and type(data) == "table" then
        if data.playIntro ~= nil then State.playIntro = data.playIntro ~= false end
        if data.showUsername ~= nil then State.showUsername = data.showUsername ~= false end
    end
end

local function savePrefs()
    if not canUseFiles() then return end
    pcall(function()
        writefile(CONFIG.PrefsFile, HttpService:JSONEncode({
            playIntro = State.playIntro,
            showUsername = State.showUsername,
        }))
    end)
end

local function readSavedKey()
    if not canUseFiles() then return "" end
    local ok, data = pcall(function()
        if isfile(CONFIG.KeyCacheFile) then return readfile(CONFIG.KeyCacheFile) end
    end)
    if ok and type(data) == "string" then return normalizeKey(data) end
    return ""
end

local function saveKey(key)
    if not canUseFiles() then return end
    pcall(function() writefile(CONFIG.KeyCacheFile, key) end)
end

local function clearSavedKey()
    if not canUseFiles() then return end
    pcall(function()
        if type(delfile) == "function" and isfile(CONFIG.KeyCacheFile) then
            delfile(CONFIG.KeyCacheFile)
        end
    end)
end

loadPrefs()

-- ============================================================================
-- CICLO DE VIDA (limpeza da instância anterior / ao carregar)
-- ============================================================================
local uiParent = gethui() or game:GetService("CoreGui") or LocalPlayer:WaitForChild("PlayerGui")

local CONNECTIONS = {}
local function conn(signal, fn)
    local c = signal:Connect(fn)
    table.insert(CONNECTIONS, c)
    return c
end

local gui
local function cleanup()
    for _, c in ipairs(CONNECTIONS) do
        pcall(function() c:Disconnect() end)
    end
    table.clear(CONNECTIONS)
    if gui then
        pcall(function() gui:Destroy() end)
    end
    gui = nil
    if rawget(getgenv(), "__FrutuosoLoaderCleanup") == cleanup then
        getgenv().__FrutuosoLoaderCleanup = nil
    end
    getgenv().FrutuosoLoaderGetAPI = nil
end

local prevCleanup = rawget(getgenv(), "__FrutuosoLoaderCleanup")
if type(prevCleanup) == "function" then pcall(prevCleanup) end
for _, container in ipairs({ uiParent, game:GetService("CoreGui"), LocalPlayer:FindFirstChild("PlayerGui") }) do
    if container then
        for _, c in ipairs(container:GetChildren()) do
            if c:IsA("ScreenGui") and c.Name == "FrutuosoLoader" then c:Destroy() end
        end
    end
end
getgenv().__FrutuosoLoaderCleanup = cleanup

-- ============================================================================
-- INFORMAÇÕES DINÂMICAS
-- ============================================================================
-- Executor e versão: lidos do próprio executor em tempo de execução
-- (identifyexecutor() devolve nome e versão; getexecutorversion()/getexecutorname() são fallback)
local executorName, executorVersion = nil, nil
do
    local okId, idName, idVersion = pcall(identifyexecutor)
    if okId then
        if type(idName) == "string" and #idName > 0 then executorName = idName end
        if type(idVersion) == "string" and #idVersion > 0 then executorVersion = idVersion end
    end
    if not executorVersion and type(getexecutorversion) == "function" then
        local okV, v = pcall(getexecutorversion)
        if okV and type(v) == "string" and #v > 0 then executorVersion = v end
    end
    if not executorName and type(getexecutorname) == "function" then
        local okN, n = pcall(getexecutorname)
        if okN and type(n) == "string" and #n > 0 then executorName = n end
    end
end
if not executorName then executorName = "Unknown" end
local executorText = executorVersion and (executorName .. " " .. executorVersion) or executorName
local containerText = (gethui() and uiParent == gethui()) and "Hidden" or "PlayerGui"

-- Nome e ícone do jogo são lidos em tempo de execução: funciona em qualquer jogo.
-- Ordem: nome = MarketplaceService:GetProductInfo(PlaceId).Name (mesma fonte do Loader original);
--        ícone = rbxthumb GameIcon com o universeId da API de universos do Roblox.
local gameTitle = nil -- preenchido abaixo; fallback final é game.Name / BRAND.GameTitle
local gameIconUrl = BRAND.GameIcon -- fallback (só usado se a API do Roblox falhar)
do
    -- 1) nome do jogo (PlaceId atual)
    local okInfo, info = pcall(function()
        return game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId)
    end)
    if okInfo and type(info) == "table" and type(info.Name) == "string" and #info.Name > 0 then
        gameTitle = info.Name
    end

    -- 2) universeId → ícone oficial do jogo
    local ok, body = pcall(function()
        return game:HttpGet("https://apis.roblox.com/universes/v1/places/" .. tostring(game.PlaceId) .. "/universe")
    end)
    if ok and type(body) == "string" then
        local universeId = body:match('"universeId"%s*:%s*(%d+)')
        if universeId then
            gameIconUrl = "rbxthumb://type=GameIcon&id=" .. universeId .. "&w=150&h=150"
            -- se GetProductInfo falhou, tenta o nome pela API de jogos
            if not gameTitle then
                local okG, gbody = pcall(function()
                    return game:HttpGet("https://games.roblox.com/v1/games?universeIds=" .. universeId)
                end)
                if okG and type(gbody) == "string" then
                    local okD, decoded = pcall(function() return HttpService:JSONDecode(gbody) end)
                    local name = okD and type(decoded) == "table" and decoded.data and decoded.data[1] and decoded.data[1].name
                    if type(name) == "string" and #name > 0 then
                        gameTitle = name
                    end
                end
            end
        end
    end

    -- 3) fallbacks finais do nome
    if not gameTitle then
        if type(game.Name) == "string" and #game.Name > 0 then
            gameTitle = game.Name
        else
            gameTitle = BRAND.GameTitle
        end
    end
end

-- ============================================================================
-- CONSTRUÇÃO DA UI
-- ============================================================================
gui = new("ScreenGui", {
    Name = "FrutuosoLoader",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 1000,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    Parent = uiParent,
})

local loaderReadyAt = os.clock() + 0.8 -- ignora Enter/Return "vazado" do executor logo ao abrir

local overlay = frame({
    Name = "Overlay",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 0.45,
    BackgroundColor3 = COL.Black,
    Parent = gui,
})

local win = new("CanvasGroup", {
    Name = "Window",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    Size = UDim2.fromOffset(880, 627),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    Parent = gui,
})
round(win, 14)
local winStroke = outline(win, COL.Stroke, 0, 1)
local winScale = new("UIScale", { Scale = 1, Parent = win })

local winBg = frame({
    Name = "Background",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 0,
    BackgroundColor3 = COL.Window,
    Parent = win,
})
round(winBg, 14)
gradient(winBg, 90, WHITE, rgb(140, 140, 140))

-- Cabeçalho ------------------------------------------------------------------
local header = frame({ Name = "Header", Size = UDim2.new(1, 0, 0, 60), Parent = win })
frame({ Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundTransparency = 0, BackgroundColor3 = COL.Line, Parent = header })

local titleRow = frame({ Position = UDim2.new(0, 20, 0, 0), Size = UDim2.new(1, -80, 1, 0), Parent = header })
list(titleRow, "Horizontal", 12, "Left", "Center")

-- Logo do Frutuoso (wordmark) com fallback em texto caso o asset não carregue
local logoImage = new("ImageLabel", {
    Name = "Logo",
    Size = BRAND.LogoSize,
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    Image = BRAND.Logo,
    ScaleType = Enum.ScaleType.Fit,
    LayoutOrder = 1,
    Parent = titleRow,
})
-- fallback em texto: filho do próprio logo (aparece se a imagem demorar/falhar e some quando carregar)
local logoFallback = label({ Text = BRAND.Title, TextSize = 16, FontFace = FONT_BOLD, TextColor3 = COL.Light, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Left, Visible = false, Parent = logoImage })
task.spawn(function()
    local started = os.clock()
    while logoImage.Parent do
        if logoImage.IsLoaded then
            logoFallback.Visible = false
            break
        end
        if os.clock() - started >= 0.8 then logoFallback.Visible = true end
        task.wait(os.clock() - started < 10 and 0.2 or 1)
    end
end)
frame({ Size = UDim2.new(0, 1, 0, 16), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, LayoutOrder = 2, Parent = titleRow })
label({ Text = BRAND.Kind, TextSize = 14, FontFace = FONT_REG, TextColor3 = COL.Dim, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 3, Parent = titleRow })

-- Botão de fechar (X) no canto direito do header
local btnClose = button({
    Name = "CloseButton",
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -14, 0.5, 0),
    Size = UDim2.fromOffset(31, 31),
    BackgroundTransparency = 0,
    BackgroundColor3 = COL.Pill,
    Parent = header,
})
round(btnClose, 6)
outline(btnClose, COL.Stroke, 0, 1)
local closeBar1 = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 2), BackgroundTransparency = 0, BackgroundColor3 = COL.Muted, Rotation = 45, Parent = btnClose })
local closeBar2 = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 2), BackgroundTransparency = 0, BackgroundColor3 = COL.Muted, Rotation = -45, Parent = btnClose })

-- Rodapé da janela -----------------------------------------------------------
local footer = frame({ Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 52), Parent = win })
frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Line, Parent = footer })

local footerLeft = frame({ Position = UDim2.new(0, 20, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = footer })
list(footerLeft, "Horizontal", 10, "Left", "Center")
label({ Text = BRAND.HubName, TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = footerLeft })

-- Versão no canto direito do rodapé (texto simples, sem fundo/borda/clique)
label({
    Name = "VersionLabel",
    Text = BRAND.Version,
    TextSize = 13,
    FontFace = FONT_REG,
    TextColor3 = COL.Dim,
    AutomaticSize = AUTO_XY,
    Size = UDim2.new(0, 0, 0, 0),
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(1, -20, 0.5, 0),
    TextXAlignment = Enum.TextXAlignment.Right,
    Parent = footer,
})

-- HOME --------------------------------------------------------------------------

-- Habilidades de UI (definidas antes do wiring) ------------------------------
local function pressFx(btn, target)
    local scale = btn:FindFirstChildOfClass("UIScale")
    if not scale then
        scale = new("UIScale", { Scale = 1, Parent = btn })
    end
    local down = TweenInfo.new(0.07, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local up = TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    conn(btn.MouseButton1Down, function() TweenService:Create(scale, down, { Scale = target or 0.96 }):Play() end)
    conn(btn.MouseButton1Up, function() TweenService:Create(scale, up, { Scale = 1 }):Play() end)
    conn(btn.MouseLeave, function() TweenService:Create(scale, up, { Scale = 1 }):Play() end)
end

local function hoverBg(btn, normal, hover, stroke)
    local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    conn(btn.MouseEnter, function()
        TweenService:Create(btn, ti, { BackgroundColor3 = hover }):Play()
        if stroke then TweenService:Create(stroke, ti, { Color = rgb(56, 56, 56) }):Play() end
    end)
    conn(btn.MouseLeave, function()
        TweenService:Create(btn, ti, { BackgroundColor3 = normal }):Play()
        if stroke then TweenService:Create(stroke, ti, { Color = COL.Stroke }):Play() end
    end)
end

local function hoverText(btn, normal, hover)
    local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    conn(btn.MouseEnter, function() TweenService:Create(btn, ti, { TextColor3 = hover }):Play() end)
    conn(btn.MouseLeave, function() TweenService:Create(btn, ti, { TextColor3 = normal }):Play() end)
end

-- Linha de informação (label cinza à esquerda, valor à direita, divisória fina no topo)
-- usada no card Session e no card Access key
local function infoRow(parent, order, keyText, valueText)
    local row = frame({ Size = UDim2.new(1, 0, 0, 30), LayoutOrder = order, Parent = parent })
    frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, Parent = row })
    label({ Text = keyText, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 4), Parent = row })
    local valueLabel = label({ Text = valueText, TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 4), TextXAlignment = Enum.TextXAlignment.Right, Parent = row })
    return valueLabel
end

-- HOME (única tela: sem barra de abas, começa logo abaixo do header) -----------------
local homePage = frame({
    Name = "HomePage",
    Position = UDim2.new(0, 0, 0, 60),
    Size = UDim2.new(1, 0, 0, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 1,
    Parent = win,
})
pad(homePage, 16, 16, 16, 16)
list(homePage, "Vertical", 12, "Left", "Top")

local homeRow = frame({ Name = "Columns", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = homePage })
list(homeRow, "Horizontal", 12, "Left", "Top")

local leftCol = frame({ Name = "Left", Size = UDim2.new(0.6, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = homeRow })
list(leftCol, "Vertical", 12, "Left", "Top")

local rightCol = frame({ Name = "Right", Size = UDim2.new(0.4, -6, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = homeRow })
list(rightCol, "Vertical", 12, "Left", "Top")

-- Card do jogo
local gameCard = card(leftCol, { order = 1, gap = 12 })
local gameRow = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = gameCard })
list(gameRow, "Horizontal", 16, "Left", "Center")

local gameIconBox = frame({ Size = UDim2.fromOffset(64, 64), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, ClipsDescendants = true, Parent = gameRow })
round(gameIconBox, RADIUS)
styleGameImage(new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Image = gameIconUrl, ImageTransparency = 0, ScaleType = Enum.ScaleType.Crop, Parent = gameIconBox }))

local gameInfo = frame({ Size = UDim2.new(1, -120, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = gameRow })
list(gameInfo, "Vertical", 8, "Left", "Top")
label({ Text = gameTitle, TextSize = 22, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = gameInfo })
local gamePills = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = gameInfo })
list(gamePills, "Horizontal", 6, "Left", "Top")
pill({ LayoutOrder = 1, Parent = gamePills }, BRAND.HubName, COL.Muted)

-- Card da key
local keyCard = card(leftCol, { order = 2, gap = 10 })

local keyHeader = frame({ Size = UDim2.new(1, 0, 0, 26), LayoutOrder = 1, Parent = keyCard })
label({ Text = "Access key", TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Parent = keyHeader })
local badge = label({
    Text = "Key required", TextSize = 12, FontFace = FONT_MED, TextColor3 = COL.Muted,
    AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0),
    BackgroundTransparency = 0, BackgroundColor3 = COL.Pill,
    AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
    Parent = keyHeader,
})
round(badge, 6)
outline(badge, COL.Stroke, 0, 1)
pad(badge, 5, 9, 5, 9)
local badgeScale = new("UIScale", { Scale = 1, Parent = badge })

label({
    Text = "Paste the complete key exactly as issued. It is checked when the script loads.",
    TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted,
    AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 2, Parent = keyCard,
})

local inputBox = frame({ Name = "KeyInput", Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 0, BackgroundColor3 = COL.Input, LayoutOrder = 3, Parent = keyCard })
round(inputBox, 8)
outline(inputBox, COL.Stroke, 0, 1)

local inputCatcher = button({ Size = UDim2.fromScale(1, 1), TextSize = 8, TextColor3 = COL.Invisible, Parent = inputBox })

local textBox = new("TextBox", {
    Position = UDim2.new(0, 14, 0, 0),
    Size = UDim2.new(1, -144, 1, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ClearTextOnFocus = false,
    Text = "",
    PlaceholderText = "Paste your key",
    PlaceholderColor3 = COL.Dim,
    TextSize = 15,
    FontFace = FONT_REG,
    TextColor3 = COL.Light,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextYAlignment = Enum.TextYAlignment.Center,
    Parent = inputBox,
})
local maskLabel = label({
    Size = UDim2.fromScale(1, 1),
    ClipsDescendants = true,
    Text = "",
    TextSize = 15,
    FontFace = FONT_REG,
    TextColor3 = COL.Light,
    Visible = false,
    Parent = textBox,
})

local btnHide = button({ Text = "Hide", TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Muted, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Size = UDim2.fromOffset(56, 30), Parent = inputBox })
new("UIScale", { Scale = 1, Parent = btnHide })
local btnDelete = button({ Text = "Delete", TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Soft, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -64, 0.5, 0), Size = UDim2.fromOffset(56, 30), Parent = inputBox })
new("UIScale", { Scale = 1, Parent = btnDelete })

local keyButtons = frame({ Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 4, Parent = keyCard })
list(keyButtons, "Horizontal", 8, "Left", "Top")

local btnLoad = button({
    Text = "Load script", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Dark,
    BackgroundTransparency = 0, BackgroundColor3 = COL.Light,
    Size = UDim2.new(1, -148, 1, 0), Parent = keyButtons,
})
round(btnLoad, 8)
gradient(btnLoad, 90, WHITE, rgb(204, 204, 204))
new("UIScale", { Scale = 1, Parent = btnLoad })

local progressTrack = frame({
    Visible = false, AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -6),
    Size = UDim2.new(1, -28, 0, 2), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke,
    ClipsDescendants = true, Parent = btnLoad,
})
round(progressTrack, 1)
local progressFill = frame({ Position = UDim2.new(-0.35, 0, 0, 0), Size = UDim2.new(0.35, 0, 1, 0), BackgroundTransparency = 0, BackgroundColor3 = COL.Light, Parent = progressTrack })
round(progressFill, 1)

local btnGetKey = button({
    Text = "Get a key", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Light,
    BackgroundTransparency = 0, BackgroundColor3 = COL.Card,
    Size = UDim2.new(0, 140, 1, 0), LayoutOrder = 1, Parent = keyButtons,
})
round(btnGetKey, 8)
outline(btnGetKey, COL.Stroke, 0, 1)
new("UIScale", { Scale = 1, Parent = btnGetKey })

local statusLabel = label({
    Text = "Key link copied. Open it in your browser.",
    TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Light,
    AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), LayoutOrder = 5, Parent = keyCard,
})

-- Linhas de informação no estilo do card Session (label cinza à esquerda, valor à direita)
local keyStatusValue = infoRow(keyCard, 6, "Key status", "Not checked")
keyStatusValue.TextColor3 = COL.Muted

local function setKeyStatus(text, color)
    keyStatusValue.Text = text
    keyStatusValue.TextColor3 = color or COL.Muted
end

-- "Script version" usa a mesma variável de versão do rodapé (BRAND.Version)
infoRow(keyCard, 7, "Script version", BRAND.Version)

-- Espaçador invisível: só recebe altura se ainda sobrar diferença para a coluna da direita.
local keySpacer = frame({ Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, LayoutOrder = 8, Parent = keyCard })

-- Hint do ENTER no fim do card, separado do conteúdo por uma divisória fina (estilo do card Session)
frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, LayoutOrder = 9, Parent = keyCard })

local shortcutRow = frame({ Size = UDim2.new(1, 0, 0, 24), LayoutOrder = 10, Parent = keyCard })
list(shortcutRow, "Horizontal", 8, "Left", "Center")
local enterPill = label({ Text = "ENTER", TextSize = 11, FontFace = FONT_BOLD, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, LayoutOrder = 2, Parent = shortcutRow })
round(enterPill, 6)
outline(enterPill, COL.Stroke, 0, 1)
pad(enterPill, 4, 9, 4, 9)
label({ Text = "Load script", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Dim, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 3, Parent = shortcutRow })

-- Card do Discord
local discordCard = card(rightCol, { order = 1, gap = 14 })
local discordHeader = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = discordCard })
list(discordHeader, "Horizontal", 12, "Left", "Center")
local discordIconBox = frame({ Size = UDim2.fromOffset(44, 44), ClipsDescendants = true, Parent = discordHeader })
round(discordIconBox, 22)
new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Image = BRAND.DiscordLogo, ScaleType = Enum.ScaleType.Crop, Parent = discordIconBox })
local discordTexts = frame({ Size = UDim2.new(0, 0, 0, 0), AutomaticSize = AUTO_XY, LayoutOrder = 1, Parent = discordHeader })
list(discordTexts, "Vertical", 2, "Left", "Top")
label({ Text = BRAND.Brand, TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = discordTexts })
label({ Text = BRAND.DiscordInvite, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = discordTexts })

-- Linha online/membros: vem ao vivo da API pública de convites do Discord
-- (fica oculta até a resposta chegar; se o convite for inválido/sem internet, continua oculta)
local discordStats = frame({ Size = UDim2.new(1, 0, 0, 16), LayoutOrder = 1, Visible = false, Parent = discordCard })
list(discordStats, "Horizontal", 8, "Left", "Center")
local onlineDot = frame({ Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 0, BackgroundColor3 = COL.Light, Parent = discordStats })
round(onlineDot, 3)
local discordOnlineLabel = label({ Text = "", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = discordStats })
frame({ Size = UDim2.new(0, 1, 0, 12), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, LayoutOrder = 2, Parent = discordStats })
local discordMembersLabel = label({ Text = "", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 3, Parent = discordStats })

do
    local function formatCount(n)
        local s = tostring(math.floor(tonumber(n) or 0))
        local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
        if formatted:sub(1, 1) == "," then formatted = formatted:sub(2) end
        return formatted
    end
    local inviteCode = BRAND.DiscordInvite:match("discord%.gg/([%w%-_]+)") or BRAND.DiscordInvite:match("discord%.com/invite/([%w%-_]+)") or BRAND.DiscordInvite:match("^([%w%-_]+)$")
    if inviteCode then
        task.spawn(function()
            local ok, body = pcall(function()
                return game:HttpGet("https://discord.com/api/v10/invites/" .. inviteCode .. "?with_counts=true")
            end)
            if not ok or type(body) ~= "string" then return end
            local okD, data = pcall(function() return HttpService:JSONDecode(body) end)
            if not okD or type(data) ~= "table" or type(data.code) ~= "string" then return end
            local online = tonumber(data.approximate_presence_count)
            local members = tonumber(data.approximate_member_count)
            if online then discordOnlineLabel.Text = formatCount(online) .. " online" end
            if members then discordMembersLabel.Text = formatCount(members) .. " members" end
            discordStats.Visible = (online ~= nil) or (members ~= nil)
        end)
    end
end

local btnJoin = button({
    Text = "Join the Discord", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Dark,
    BackgroundTransparency = 0, BackgroundColor3 = COL.Light,
    Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 3, Parent = discordCard,
})

-- Espaçador invisível antes do botão: quando o card da key é mais alto, ele cresce para o
-- "Join the Discord" ficar ancorado na base do card, alinhando as duas colunas.
local discordSpacer = frame({ Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, LayoutOrder = 2, Parent = discordCard })
round(btnJoin, 8)
gradient(btnJoin, 90, WHITE, rgb(204, 204, 204))
new("UIScale", { Scale = 1, Parent = btnJoin })

-- Card da sessão
local sessionCard = card(rightCol, { order = 2, gap = 12 })
label({ Text = "Session", TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = sessionCard })

local profileRow = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = sessionCard })
list(profileRow, "Horizontal", 12, "Left", "Center")
local avatarBox = frame({ Size = UDim2.fromOffset(40, 40), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, ClipsDescendants = true, Parent = profileRow })
round(avatarBox, 20)
new("ImageLabel", {
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0,
    Image = "rbxthumb://type=AvatarHeadShot&id=" .. tostring(LocalPlayer.UserId) .. "&w=150&h=150",
    Parent = avatarBox,
})
local profileTexts = frame({ Size = UDim2.new(0, 0, 0, 0), AutomaticSize = AUTO_XY, LayoutOrder = 1, Parent = profileRow })
list(profileTexts, "Vertical", 2, "Left", "Top")
local nameLabel = label({ Text = LocalPlayer.DisplayName, TextSize = 14, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = profileTexts })
local handleLabel = label({ Text = "@" .. LocalPlayer.Name, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = profileTexts })

infoRow(sessionCard, 2, "Executor", executorText)
infoRow(sessionCard, 3, "Container", containerText)
infoRow(sessionCard, 4, "Place ID", tostring(game.PlaceId))

-- PURCHASE -----------------------------------------------------------------------
local purchasePage = new("ScrollingFrame", {
    Name = "PurchasePage",
    Visible = false,
    Position = UDim2.new(0, 0, 0, 106),
    Size = UDim2.new(1, 0, 1, -158),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ScrollBarThickness = 3,
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Parent = win,
})
pad(purchasePage, 16, 16, 16, 16)
list(purchasePage, "Vertical", 12, "Left", "Top")

local purchaseTitleWrap = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = purchasePage })
list(purchaseTitleWrap, "Vertical", 6, "Left", "Top")
label({ Text = "Buy " .. BRAND.Brand .. " Premium", TextSize = 22, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = purchaseTitleWrap })

local priceRowFrame = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = purchasePage })
list(priceRowFrame, "Horizontal", 12, "Left", "Top")

local function priceCard(order, title, price, sub, buttonText)
    local c = card(priceRowFrame, { order = order, gap = 12, size = UDim2.new(0.5, -6, 0, 0) })
    label({ Text = title, TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = c })
    local priceRow = frame({ Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 2, Parent = c })
    list(priceRow, "Horizontal", 8, "Left", "Center")
    label({ Text = price, TextSize = 34, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = priceRow })
    label({ Text = sub, TextSize = 14, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = priceRow })
    local b = button({
        Text = buttonText, TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Dark,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Light,
        Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 3, Parent = c,
    })
    round(b, 8)
    gradient(b, 90, WHITE, rgb(204, 204, 204))
    new("UIScale", { Scale = 1, Parent = b })
    return c, b
end
local monthlyCard, btnBuyMonthly = priceCard(1, "Monthly", BRAND.PriceMonthly, "/ month", "Buy Monthly")
local lifetimeCard, btnBuyLifetime = priceCard(2, "Lifetime", BRAND.PriceLifetime, "one-time, keep it forever", "Buy Lifetime")

local payCard = card(purchasePage, { order = 3, gap = 12 })
label({ Text = "Payment Methods", TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = payCard })
local payRow = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 2, Parent = payCard })
list(payRow, "Horizontal", 6, "Left", "Top")
for i, name in ipairs({ "Stripe", "PayPal", "Bitcoin", "Litecoin" }) do
    pill({ LayoutOrder = i, Parent = payRow }, name, COL.Light)
end
label({ Text = "More methods coming soon.", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Dim, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 3, Parent = payCard })

local btnTicket = button({
    Text = "Open a Ticket", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Light,
    BackgroundTransparency = 0, BackgroundColor3 = COL.Pill,
    Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 4, Parent = purchasePage,
})
round(btnTicket, 8)
outline(btnTicket, COL.Stroke, 0, 1)
new("UIScale", { Scale = 1, Parent = btnTicket })

local purchaseNote = label({
    Text = "", TextSize = 12, FontFace = FONT_REG, TextColor3 = COL.Muted,
    AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0), Visible = false,
    LayoutOrder = 9, Parent = purchasePage,
})
label({ Text = BRAND.Copyright, TextSize = 12, FontFace = FONT_REG, TextColor3 = COL.Dim, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 10, Parent = purchasePage })

-- CONSOLE -------------------------------------------------------------------------
local console = new("CanvasGroup", {
    Name = "Console",
    Visible = false,
    AnchorPoint = Vector2.new(1, 0.5),
    Position = UDim2.new(0.5, -472, 0.5, 0),
    Size = UDim2.fromOffset(300, 300),
    ZIndex = 2,
    BackgroundTransparency = 0,
    BackgroundColor3 = COL.Window,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    GroupTransparency = 1,
    Parent = gui,
})
round(console, 12)
local consoleStroke = outline(console, COL.Stroke, 1, 1)
new("UIScale", { Scale = 1, Parent = console })

local consoleHeader = frame({ Size = UDim2.new(1, 0, 0, 44), Parent = console })
frame({ Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundTransparency = 0, BackgroundColor3 = COL.Line, Parent = consoleHeader })

local consoleTitleRow = frame({ Position = UDim2.new(0, 16, 0, 0), Size = UDim2.new(1, -150, 1, 0), Parent = consoleHeader })
list(consoleTitleRow, "Horizontal", 8, "Left", "Center")
label({ Text = "Console", TextSize = 14, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = consoleTitleRow })
local consoleCount = label({ Text = "0", TextSize = 12, FontFace = FONT_REG, TextColor3 = COL.Dim, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 2, Parent = consoleTitleRow })

local btnConsoleClear = button({ Text = "Clear", TextSize = 12, FontFace = FONT_MED, TextColor3 = COL.Muted, BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(56, 26), Parent = consoleHeader })
round(btnConsoleClear, 6)
outline(btnConsoleClear, COL.Stroke, 0, 1)
new("UIScale", { Scale = 1, Parent = btnConsoleClear })
local btnConsoleCopy = button({ Text = "Copy", TextSize = 12, FontFace = FONT_MED, TextColor3 = COL.Muted, BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -72, 0.5, 0), Size = UDim2.fromOffset(56, 26), Parent = consoleHeader })
round(btnConsoleCopy, 6)
outline(btnConsoleCopy, COL.Stroke, 0, 1)
new("UIScale", { Scale = 1, Parent = btnConsoleCopy })

local consoleList = new("ScrollingFrame", {
    Position = UDim2.new(0, 0, 0, 44),
    Size = UDim2.new(1, 0, 1, -44),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ClipsDescendants = true,
    ScrollBarThickness = 3,
    CanvasSize = UDim2.fromOffset(0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Parent = console,
})
pad(consoleList, 10, 14, 10, 14)
list(consoleList, "Vertical", 8, "Left", "Top")

-- POPUP DE CONFIRMAÇÃO (fechar o loader) -------------------------------------------
local confirmBackdrop = button({
    Name = "ConfirmBackdrop",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    BackgroundColor3 = COL.Black,
    Visible = false,
    ZIndex = 3,
    Parent = gui,
})

local confirmPopup = frame({
    Name = "ConfirmPopup",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    Size = UDim2.fromOffset(360, 0),
    AutomaticSize = Enum.AutomaticSize.Y,
    BackgroundTransparency = 0,
    BackgroundColor3 = COL.Window,
    Visible = false,
    ZIndex = 4,
    Parent = gui,
})
round(confirmPopup, 14)
outline(confirmPopup, COL.Stroke, 0, 1)
gradient(confirmPopup, 90, WHITE, rgb(140, 140, 140))
pad(confirmPopup, 20, 20, 20, 20)
list(confirmPopup, "Vertical", 8, "Left", "Top")
local confirmScale = new("UIScale", { Scale = 1, Parent = confirmPopup })

label({ Text = "Close loader?", TextSize = 16, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = confirmPopup })
label({
    Text = "Are you sure you want to close the loader?\nYou will need to run the script again to reopen it.",
    TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted,
    AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0),
    LayoutOrder = 2, Parent = confirmPopup,
})

local confirmButtons = frame({ Size = UDim2.new(1, 0, 0, 40), LayoutOrder = 3, Parent = confirmPopup })
list(confirmButtons, "Horizontal", 8, "Left", "Top")

local btnCancel = button({
    Text = "Cancel", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Light,
    BackgroundTransparency = 0, BackgroundColor3 = COL.Card,
    Size = UDim2.new(0.5, -4, 1, 0), Parent = confirmButtons,
})
round(btnCancel, 8)
outline(btnCancel, COL.Stroke, 0, 1)
new("UIScale", { Scale = 1, Parent = btnCancel })

local btnConfirmClose = button({
    Text = "Close", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Dark,
    BackgroundTransparency = 0, BackgroundColor3 = COL.Light,
    Size = UDim2.new(0.5, -4, 1, 0), LayoutOrder = 1, Parent = confirmButtons,
})
round(btnConfirmClose, 8)
gradient(btnConfirmClose, 90, WHITE, rgb(204, 204, 204))
new("UIScale", { Scale = 1, Parent = btnConfirmClose })

local confirmOpen = false
local function openConfirm()
    if confirmOpen then return end
    confirmOpen = true
    confirmBackdrop.Visible = true
    confirmBackdrop.BackgroundTransparency = 1
    confirmPopup.Visible = true
    confirmScale.Scale = 0.96
    local ti = TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(confirmBackdrop, ti, { BackgroundTransparency = 0.5 }):Play()
    TweenService:Create(confirmScale, ti, { Scale = 1 }):Play()
end

local function closeConfirm()
    if not confirmOpen then return end
    confirmOpen = false
    local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(confirmBackdrop, ti, { BackgroundTransparency = 1 }):Play()
    TweenService:Create(confirmScale, ti, { Scale = 0.96 }):Play()
    task.delay(0.14, function()
        if not confirmOpen then
            confirmPopup.Visible = false
            confirmBackdrop.Visible = false
        end
    end)
end

-- ============================================================================
-- COMPORTAMENTOS
-- ============================================================================
local logLines = {}

local function log(message)
    local line = "[" .. os.date("%H:%M:%S") .. "] " .. tostring(message)
    table.insert(logLines, line)
    local lbl = label({
        Text = line, TextSize = 12, FontFace = FONT_REG, TextColor3 = COL.Muted,
        AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.new(1, 0, 0, 0),
        TextWrapped = true, LayoutOrder = #logLines, Parent = consoleList,
    })
    if #logLines > 100 then
        local first = table.remove(logLines, 1)
        for _, child in ipairs(consoleList:GetChildren()) do
            if child:IsA("TextLabel") and child.Text == first then
                child:Destroy()
                break
            end
        end
    end
    consoleCount.Text = tostring(#logLines)
    task.defer(function()
        pcall(function() consoleList.CanvasPosition = Vector2.new(0, 1000000) end)
    end)
end

local function setStatus(text, color)
    statusLabel.Text = text
    statusLabel.TextColor3 = color or COL.Light
end

local function setBadge(text, activeColor)
    -- só troca texto/cor (sem "pulso" de escala: o selo não pode encolher ao clicar em Delete/Load script)
    if badge.Text ~= text then
        badge.Text = text
    end
    badge.TextColor3 = activeColor or COL.Muted
    badgeScale.Scale = 1
end

local function refreshMask()
    local text = textBox.Text or ""
    maskLabel.Text = string.rep("•", #text)
    maskLabel.Visible = State.masked and #text > 0
    textBox.TextTransparency = State.masked and 1 or 0
    btnHide.Text = State.masked and "Show" or "Hide"
end

local function applyUsername()
    if State.showUsername then
        nameLabel.Text = LocalPlayer.DisplayName
        handleLabel.Text = "@" .. LocalPlayer.Name
    else
        nameLabel.Text = "Hidden"
        handleLabel.Text = "@hidden"
    end
end

local loadingAnim -- tween da barrinha indeterminada
local function startLoadingAnim()
    progressFill.Position = UDim2.new(-0.35, 0, 0, 0)
    progressFill.Size = UDim2.new(0.35, 0, 1, 0)
    progressTrack.Visible = true
    if loadingAnim then loadingAnim:Cancel() end
    loadingAnim = TweenService:Create(
        progressFill,
        TweenInfo.new(1.15, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut, -1),
        { Position = UDim2.new(1, 0, 0, 0) }
    )
    loadingAnim:Play()
end

local function stopLoadingAnim()
    if loadingAnim then loadingAnim:Cancel() loadingAnim = nil end
    progressTrack.Visible = false
    progressFill.Position = UDim2.new(-0.35, 0, 0, 0)
    progressFill.Size = UDim2.new(0.35, 0, 1, 0)
end

local function copyToClipboard(text)
    local ok = pcall(function()
        if type(setclipboard) == "function" then setclipboard(text) end
    end)
    return ok
end

local function copyDiscordInvite()
    local url = BRAND.DiscordInvite
    if not url:match("^https?://") then url = "https://" .. url end
    copyToClipboard(url)
    setStatus("Discord link copied. Open it in your browser.", COL.Light)
    log("discord link copied: " .. url)
end

local purchaseNoteToken = 0
local function showPurchaseNote(text)
    purchaseNoteToken = purchaseNoteToken + 1
    local token = purchaseNoteToken
    purchaseNote.Text = text
    purchaseNote.Visible = true
    task.delay(3, function()
        if purchaseNoteToken == token then purchaseNote.Visible = false end
    end)
end

local function setConsole(open)
    State.consoleOpen = open
    if open then
        console.Visible = true
        TweenService:Create(console, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
        TweenService:Create(consoleStroke, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Transparency = 0 }):Play()
        task.defer(function()
            pcall(function() consoleList.CanvasPosition = Vector2.new(0, 1000000) end)
        end)
    else
        TweenService:Create(console, TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 1 }):Play()
        TweenService:Create(consoleStroke, TweenInfo.new(0.15, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Transparency = 1 }):Play()
        task.delay(0.16, function()
            if not State.consoleOpen then console.Visible = false end
        end)
    end
end

-- INTRO DE CARREGAMENTO (mostrada depois que a key é aceita) -------------------------
local intro, introSpin, introFill, introFillTween, introStatus

local INTRO_W, INTRO_H = 320, 184

local function destroyIntro()
    if introSpin then
        pcall(function() introSpin:Cancel() end)
        introSpin = nil
    end
    if introFillTween then
        pcall(function() introFillTween:Cancel() end)
        introFillTween = nil
    end
    if intro then
        pcall(function() intro:Destroy() end)
        intro = nil
    end
    introFill, introStatus = nil, nil
end

-- monta a intro (card escuro arredondado no centro: anel girando + logo "F" + barra + status)
local function introOpen()
    destroyIntro()
    intro = new("CanvasGroup", {
        Name = "LoadIntro",
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        Size = UDim2.fromOffset(INTRO_W, INTRO_H),
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        GroupTransparency = 1,
        ZIndex = 5,
        Parent = gui,
    })

    local bg = frame({ Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Window, ZIndex = 5, Parent = intro })
    round(bg, 14)
    gradient(bg, 90, WHITE, rgb(140, 140, 140))
    outline(bg, COL.Stroke, 0, 1)

    -- anel fino girando ao redor da logo (arco = UIGradient no UIStroke com transparência nas pontas)
    local ring = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 26), Size = UDim2.fromOffset(84, 84), BackgroundTransparency = 1, ZIndex = 5, Parent = intro })
    round(ring, 42)
    local ringStroke = outline(ring, COL.Light, 0, 2)
    local ringGradient = new("UIGradient", {
        Color = ColorSequence.new(COL.Light),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 1),
            NumberSequenceKeypoint.new(0.5, 0),
            NumberSequenceKeypoint.new(1, 1),
        }),
        Rotation = 0,
        Parent = ringStroke,
    })

    -- logo "F" (a mesma imagem do card do Discord), dentro de um círculo
    local logoBox = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 42), Size = UDim2.fromOffset(52, 52), ClipsDescendants = true, ZIndex = 5, Parent = intro })
    round(logoBox, 26)
    new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Image = BRAND.DiscordLogo, ScaleType = Enum.ScaleType.Crop, ZIndex = 5, Parent = logoBox })

    -- barra de progresso (200x6): fundo escuro + preenchimento na cor de destaque (COL.Light)
    local track = frame({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 126), Size = UDim2.fromOffset(200, 6), BackgroundTransparency = 0, BackgroundColor3 = COL.Input, ClipsDescendants = true, ZIndex = 5, Parent = intro })
    round(track, 3)
    outline(track, COL.Stroke, 0, 1)
    introFill = frame({ Size = UDim2.new(0, 0, 1, 0), BackgroundTransparency = 0, BackgroundColor3 = COL.Light, ZIndex = 5, Parent = track })
    round(introFill, 3)

    introStatus = label({ Text = "Checking key...", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, Size = UDim2.new(1, -40, 0, 16), Position = UDim2.new(0, 20, 0, 144), TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 5, Parent = intro })

    -- giro contínuo do arco (tween em loop no Rotation do gradiente; cancelado em destroyIntro)
    introSpin = TweenService:Create(ringGradient, TweenInfo.new(0.9, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, -1), { Rotation = 360 })
    introSpin:Play()

    -- interface principal some (fade out) e a intro aparece (fade in)
    TweenService:Create(win, TweenInfo.new(0.16, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 1 }):Play()
    intro.Visible = true
    TweenService:Create(intro, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
end

local function introSetStage(text, progress)
    if not intro or not intro.Parent then return end
    if text and introStatus then introStatus.Text = text end
    if progress and introFill then
        if introFillTween then introFillTween:Cancel() end
        if progress <= 0 then
            introFill.Size = UDim2.new(0, 0, 1, 0)
        else
            introFillTween = TweenService:Create(introFill, TweenInfo.new(0.3, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), { Size = UDim2.new(math.clamp(progress, 0, 1), 0, 1, 0) })
            introFillTween:Play()
        end
    end
end

local function introClose()
    if not intro or not intro.Parent then
        destroyIntro()
        return
    end
    local body = intro
    TweenService:Create(body, TweenInfo.new(0.22, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 1 }):Play()
    task.delay(0.24, function()
        if intro == body then destroyIntro() end
    end)
end

local function restoreMainWindow()
    if not win or not win.Parent then return end
    TweenService:Create(win, TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { GroupTransparency = 0 }):Play()
end

-- Checagem remota de keys ---------------------------------------------------------
local function parseKeyList(body)
    local data = HttpService:JSONDecode(body)
    local set = {}

    local function addEntry(key, entry)
        if type(key) ~= "string" then return end
        local nk = normalizeKey(key)
        if nk == "" then return end
        if type(entry) == "table" then
            local exp = tonumber(entry.expires or entry.expiry or entry.exp)
            if exp and exp > 0 and exp <= os.time() then return end
            set[nk] = true
        elseif entry == true then
            set[nk] = true
        elseif type(entry) == "number" then
            if entry == 0 or entry > os.time() then set[nk] = true end
        end
    end

    if type(data) == "table" then
        local list = data.keys
        if type(list) == "table" then
            for k, v in pairs(list) do
                if type(k) == "number" then
                    if type(v) == "string" then
                        local nk = normalizeKey(v)
                        if nk ~= "" then set[nk] = true end
                    elseif type(v) == "table" then
                        addEntry(v.key or v.Key, v)
                    end
                else
                    addEntry(k, v)
                end
            end
        else
            for k, v in pairs(data) do
                if type(k) == "number" and type(v) == "string" then
                    local nk = normalizeKey(v)
                    if nk ~= "" then set[nk] = true end
                elseif type(k) == "string" then
                    addEntry(k, v)
                end
            end
        end
    end
    return set
end

local function httpGetRetry(url, tries)
    local lastErr = "unknown"
    for i = 1, tries or 1 do
        local ok, res = pcall(function() return game:HttpGet(url) end)
        if ok and type(res) == "string" and #res > 0 and not res:find("^404") then
            return true, res
        end
        lastErr = ok and "empty response" or tostring(res)
        if i < (tries or 1) then task.wait(0.4 * i) end
    end
    return false, lastErr
end

local function shortText(s, limit)
    s = tostring(s):gsub("%s+", " ")
    if #s > (limit or 70) then s = s:sub(1, limit or 70) .. "…" end
    return s
end

local function startLoad()
    if State.loading then return end
    local key = normalizeKey(textBox.Text)
    if key == "" then
        setStatus("Paste your key first.", COL.Error)
        setBadge("Key required", COL.Muted)
        return
    end
    State.loading = true
    setBadge("Checking…", COL.Muted)
    setStatus("Checking key…", COL.Light)
    startLoadingAnim()
    log("checking key " .. string.format("%.4s…", key))

    task.spawn(function()
        -- 1) lista remota de keys
        local okList, keySet = pcall(function()
            local ok, body = httpGetRetry(CONFIG.KeyListUrl .. "?t=" .. tostring(os.time()), 2)
            if not ok then error("key list request failed: " .. tostring(body), 0) end
            return parseKeyList(body)
        end)
        if not okList then
            State.loading = false
            stopLoadingAnim()
            log("key check failed: " .. tostring(keySet))
            setBadge("Key required", COL.Muted)
            setKeyStatus("Not checked", COL.Muted)
            setStatus("Could not reach the key server. Try again.", COL.Error)
            return
        end
        if not keySet[key] then
            State.loading = false
            stopLoadingAnim()
            log("key rejected")
            setBadge("Invalid key", COL.Error)
            setKeyStatus("Invalid", COL.Error)
            setStatus("Invalid key. Check the key and try again.", COL.Error)
            return
        end

        -- 2) key ok → intro de carregamento (a janela principal some) → baixa e executa o script do jogo
        log("key accepted")
        setBadge("Key valid", COL.Light)
        setKeyStatus("Valid", COL.Success)
        setStatus("Key accepted. Loading script…", COL.Light)
        saveKey(key)
        stopLoadingAnim()

        -- intro: a interface principal faz fade out e a intro aparece no centro
        introOpen()
        introSetStage("Checking key...", 0.18)
        task.wait(0.32)
        introSetStage("Verifying game...", 0.36)
        task.wait(0.32)

        introSetStage("Fetching script...", 0.55)
        local okLib, body = httpGetRetry(CONFIG.DispatcherUrl .. "?t=" .. tostring(os.time()), 3)
        if not okLib then
            State.loading = false
            log("dispatcher download failed: " .. tostring(body))
            introClose()
            restoreMainWindow()
            setBadge("Invalid key", COL.Error)
            setStatus("Load failed. Try again.", COL.Error)
            return
        end

        introSetStage("Loading script...", 0.82)
        task.wait(0.25)
        local chunk, compileErr = loadstring(body, "=FrutuosoDispatcher")
        if not chunk then
            State.loading = false
            log("compile error: " .. shortText(compileErr, 120))
            introClose()
            restoreMainWindow()
            setStatus("Load failed. Try again.", COL.Error)
            return
        end

        -- executa o script do jogo (Dispatcher → script do PlaceId) com a intro ainda na tela
        local okRun, runErr = xpcall(chunk, debug.traceback)
        if not okRun then
            State.loading = false
            log("runtime error: " .. shortText(runErr, 140))
            introClose()
            restoreMainWindow()
            setStatus("Script error: " .. shortText(runErr, 60), COL.Error)
            return
        end

        -- conclui a intro (Done → fade out → destroy) e fecha o loader
        introSetStage("Done", 1)
        task.wait(0.35)
        introClose()
        task.wait(0.24)
        destroyIntro()

        log("dispatcher loaded")
        setStatus("Loaded.", COL.Light)
        State.loading = false
        task.wait(0.05)
        cleanup()
    end)
end

-- ============================================================================
-- WIRING
-- ============================================================================
-- (barra de abas removida: a Home é a única tela do loader)

conn(inputCatcher.MouseButton1Click, function()
    textBox:CaptureFocus()
end)

conn(textBox:GetPropertyChangedSignal("Text"), function()
    State.key = normalizeKey(textBox.Text)
    refreshMask()
    if not State.loading then
        setBadge("Key required", COL.Muted)
        setKeyStatus("Not checked", COL.Muted)
    end
end)

conn(textBox.FocusLost, function(enterPressed)
    if enterPressed then startLoad() end
end)

conn(btnHide.MouseButton1Click, function()
    State.masked = not State.masked
    refreshMask()
end)
hoverText(btnHide, COL.Muted, COL.Light)
pressFx(btnHide, 0.94)

conn(btnDelete.MouseButton1Click, function()
    textBox.Text = ""
    State.key = ""
    clearSavedKey()
    refreshMask()
    setBadge("Key required", COL.Muted)
    setKeyStatus("Not checked", COL.Muted)
    setStatus("Key removed.", COL.Muted)
end)
hoverText(btnDelete, COL.Soft, COL.Light)
pressFx(btnDelete, 0.94)

conn(btnGetKey.MouseButton1Click, function()
    copyToClipboard(BRAND.KeyLink)
    setStatus("Key link copied. Open it in your browser.", COL.Light)
    log("key link copied: " .. BRAND.KeyLink)
end)
hoverBg(btnGetKey, COL.Card, rgb(27, 27, 27), btnGetKey:FindFirstChildOfClass("UIStroke"))
pressFx(btnGetKey, 0.97)

conn(btnLoad.MouseButton1Click, startLoad)
hoverBg(btnLoad, COL.Light, rgb(222, 222, 222))
pressFx(btnLoad, 0.97)

conn(btnJoin.MouseButton1Click, copyDiscordInvite)
hoverBg(btnJoin, COL.Light, rgb(222, 222, 222))
pressFx(btnJoin, 0.97)

conn(btnBuyMonthly.MouseButton1Click, function()
    showPurchaseNote("Checkout is not available in this build yet.")
end)
hoverBg(btnBuyMonthly, COL.Light, rgb(222, 222, 222))
pressFx(btnBuyMonthly, 0.97)

conn(btnBuyLifetime.MouseButton1Click, function()
    showPurchaseNote("Checkout is not available in this build yet.")
end)
hoverBg(btnBuyLifetime, COL.Light, rgb(222, 222, 222))
pressFx(btnBuyLifetime, 0.97)

conn(btnTicket.MouseButton1Click, function()
    copyDiscordInvite()
    showPurchaseNote("Discord link copied. Open it in your browser.")
end)
hoverBg(btnTicket, COL.Pill, rgb(35, 35, 35), btnTicket:FindFirstChildOfClass("UIStroke"))
pressFx(btnTicket, 0.97)

conn(btnConsoleCopy.MouseButton1Click, function()
    copyToClipboard(table.concat(logLines, "\n"))
    btnConsoleCopy.Text = "Copied"
    task.delay(1.2, function() btnConsoleCopy.Text = "Copy" end)
end)
hoverBg(btnConsoleCopy, COL.Pill, rgb(35, 35, 35), btnConsoleCopy:FindFirstChildOfClass("UIStroke"))
pressFx(btnConsoleCopy, 0.94)

conn(btnConsoleClear.MouseButton1Click, function()
    for _, child in ipairs(consoleList:GetChildren()) do
        if child:IsA("TextLabel") then child:Destroy() end
    end
    table.clear(logLines)
    consoleCount.Text = "0"
end)
hoverBg(btnConsoleClear, COL.Pill, rgb(35, 35, 35), btnConsoleClear:FindFirstChildOfClass("UIStroke"))
pressFx(btnConsoleClear, 0.94)

-- Fechar (X) + popup de confirmação
conn(btnClose.MouseButton1Click, openConfirm)
pressFx(btnClose, 0.94)
do
    local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    local closeStroke = btnClose:FindFirstChildOfClass("UIStroke")
    conn(btnClose.MouseEnter, function()
        TweenService:Create(btnClose, ti, { BackgroundColor3 = rgb(35, 35, 35) }):Play()
        TweenService:Create(closeStroke, ti, { Color = rgb(56, 56, 56) }):Play()
        TweenService:Create(closeBar1, ti, { BackgroundColor3 = COL.Light }):Play()
        TweenService:Create(closeBar2, ti, { BackgroundColor3 = COL.Light }):Play()
    end)
    conn(btnClose.MouseLeave, function()
        TweenService:Create(btnClose, ti, { BackgroundColor3 = COL.Pill }):Play()
        TweenService:Create(closeStroke, ti, { Color = COL.Stroke }):Play()
        TweenService:Create(closeBar1, ti, { BackgroundColor3 = COL.Muted }):Play()
        TweenService:Create(closeBar2, ti, { BackgroundColor3 = COL.Muted }):Play()
    end)
end
conn(confirmBackdrop.MouseButton1Click, closeConfirm)
conn(btnCancel.MouseButton1Click, closeConfirm)
hoverBg(btnCancel, COL.Card, COL.Pill, btnCancel:FindFirstChildOfClass("UIStroke"))
pressFx(btnCancel, 0.97)
conn(btnConfirmClose.MouseButton1Click, function()
    confirmOpen = false
    cleanup()
end)
hoverBg(btnConfirmClose, COL.Light, rgb(222, 222, 222))
pressFx(btnConfirmClose, 0.97)

conn(UserInputService.InputBegan, function(input, gameProcessed)
    if not gui or not gui.Parent then return end
    if input.KeyCode == CONFIG.ConsoleKey then
        setConsole(not State.consoleOpen)
    elseif input.KeyCode == Enum.KeyCode.Escape and confirmOpen then
        closeConfirm()
    elseif input.KeyCode == Enum.KeyCode.Return or input.KeyCode == Enum.KeyCode.KeypadEnter then
        -- ignora o Enter/Return que o executor pode mandar ao jogo no instante em que o loader é executado
        if os.clock() >= loaderReadyAt and UserInputService:GetFocusedTextBox() == nil then
            startLoad()
        end
    end
end)

-- ============================================================================
-- INICIALIZAÇÃO
-- ============================================================================
local savedKey = readSavedKey()
if savedKey ~= "" then
    textBox.Text = savedKey
    State.key = savedKey
end
refreshMask()
applyUsername()

-- Ajuste de layout: iguala a base das duas colunas (o espaçador do card da key ou o
-- padding inferior do card Session, conforme qual coluna for mais alta) e faz a janela
-- terminar logo abaixo do conteúdo, com o rodapé colado nele. O AbsoluteSize só fecha
-- depois dos primeiros frames (medição das fontes), então reaplicamos (~1,5 s).
task.spawn(function()
    local appliedH = -1
    local deadline = os.clock() + 1.5
    while win.Parent and os.clock() < deadline do
        task.wait(0.04)
        local keyPad = keySpacer.AbsoluteSize.Y
        -- o espaçador do card do Discord sempre ocupa um gap extra de 14 no UIListLayout (gap do card)
        local discPad = discordSpacer.AbsoluteSize.Y + 14
        local leftNatural = leftCol.AbsoluteSize.Y - keyPad
        local rightNatural = rightCol.AbsoluteSize.Y - discPad
        local target = math.max(leftNatural, rightNatural)
        if target > 1 then
            local wantKey = math.max(0, target - leftNatural)
            local wantRight = math.max(0, target - rightNatural)
            if math.abs(keyPad - wantKey) > 0.5 then
                keySpacer.Size = UDim2.new(1, 0, 0, wantKey)
            end
            -- o que sobrar do lado direito vai para o espaçador do card do Discord (botão na base)
            local wantDisc = math.max(0, wantRight - 14)
            if math.abs(discordSpacer.AbsoluteSize.Y - wantDisc) > 0.5 then
                discordSpacer.Size = UDim2.new(1, 0, 0, wantDisc)
            end
        end
        local homeH = homePage.AbsoluteSize.Y
        if homeH > 0 and homeH ~= appliedH then
            appliedH = homeH
            win.Size = UDim2.fromOffset(880, 60 + homeH + 52)
        end
    end
end)

-- Intro (Play Intro)
if State.playIntro then
    winScale.Scale = 0.965
    win.GroupTransparency = 1
    overlay.BackgroundTransparency = 1
    local ti = TweenInfo.new(0.34, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(winScale, ti, { Scale = 1 }):Play()
    TweenService:Create(win, ti, { GroupTransparency = 0 }):Play()
    TweenService:Create(overlay, ti, { BackgroundTransparency = 0.45 }):Play()
end

log("loader ready · " .. executorText)

-- API para teste/controle externo (getter, nunca uma table com Unload no genv)
getgenv().FrutuosoLoaderGetAPI = function()
    return {
        SetConsole = setConsole,
        StartLoad = startLoad,
    }
end
