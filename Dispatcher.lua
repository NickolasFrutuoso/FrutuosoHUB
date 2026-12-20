--[[
    Frutuoso HUB — Dispatcher (intermediário)
    ============================================================================
    Carregado pelo Loader depois que a key é aceita. Lê o PlaceId do jogo atual:
      * jogo na tabela GAMES  → baixa e executa o script daquele jogo;
      * jogo fora da tabela   → mostra o aviso "This game isn't supported yet"
                                (mesmo tema do Loader) com o card do Discord ao
                                lado para o player indicar o jogo;
      * jogo suportado mas script fora do ar (404 etc.) → mesmo aviso na
        variação "Script temporarily unavailable".

    COMO ADICIONAR UM JOGO:
      1) Suba o script do jogo no repo (ex.: games/blade_odyssey.lua)
      2) Acrescente uma entrada em GAMES:
           [<PlaceId>] = { Name = "Nome do jogo", ScriptUrl = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/games/<arquivo>.lua" }
]]

local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

-- ============================================================================
-- DADOS DE MARCA DO FRUTUOSO (mesma tabela do Loader)
-- ============================================================================
local BRAND = {
    Title         = "FRUTUOSO",
    Logo          = "rbxassetid://98507253428744",   -- wordmark Frutuoso
    LogoSize      = UDim2.fromOffset(102, 34),
    Kind          = "Loader",
    Brand         = "Frutuoso",
    HubName       = "Frutuoso HUB",
    HubUrl        = "github.com/NickolasFrutuoso/FrutuosoHUB", -- TODO: site/domínio próprio quando existir
    DiscordInvite = "discord.gg/frutuoso",           -- TODO: convite real do Discord
    DiscordLogo   = "rbxassetid://72895946939278",   -- logo quadrada do Discord (mesma da Library)
    Copyright     = "© 2026 Frutuoso. All Rights Reserved.",
}

-- ============================================================================
-- JOGOS SUPORTADOS  (PlaceId → script do jogo)
-- ============================================================================
local GAMES = {
    [136167497667219] = { -- BLADE ODYSSEY
        Name = "Blade Odyssey",
        -- TODO: subir o script do Blade nesse caminho (games/blade_odyssey.lua) — a ligação já está pronta
        ScriptUrl = "https://raw.githubusercontent.com/NickolasFrutuoso/FrutuosoHUB/main/games/blade_odyssey.lua",
    },
}

-- ============================================================================
-- PALETA / FONTES / HELPERS (iguais ao Loader)
-- ============================================================================
local function rgb(r, g, b) return Color3.fromRGB(r, g, b) end

local COL = {
    Window   = rgb(22, 22, 22),     -- #161616
    Black    = rgb(0, 0, 0),
    Line     = rgb(28, 28, 28),     -- #1C1C1C
    Stroke   = rgb(36, 36, 36),     -- #242424
    Card     = rgb(19, 19, 19),     -- #131313
    Pill     = rgb(27, 27, 27),     -- #1B1B1B
    Light    = rgb(236, 236, 236),  -- #ECECEC
    Muted    = rgb(140, 140, 140),  -- #8C8C8C
    Dim      = rgb(92, 92, 92),     -- #5C5C5C
    Soft     = rgb(170, 170, 170),  -- #AAAAAA
    Dark     = rgb(12, 12, 12),     -- #0C0C0C
    Error    = rgb(224, 108, 108),  -- #E06C6C (tom de alerta)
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

-- estilo da imagem do jogo (canto arredondado + contorno do tema)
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

local function formatCount(n)
    local s = tostring(math.floor(tonumber(n) or 0))
    local formatted = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    if formatted:sub(1, 1) == "," then formatted = formatted:sub(2) end
    return formatted
end

-- ============================================================================
-- INFORMAÇÕES DINÂMICAS DO JOGO
-- ============================================================================
local placeId = game.PlaceId

local gameTitle, gameIconUrl = nil, nil
do
    local okInfo, info = pcall(function()
        return game:GetService("MarketplaceService"):GetProductInfo(placeId)
    end)
    if okInfo and type(info) == "table" and type(info.Name) == "string" and #info.Name > 0 then
        gameTitle = info.Name
    end

    local ok, body = pcall(function()
        return game:HttpGet("https://apis.roblox.com/universes/v1/places/" .. tostring(placeId) .. "/universe")
    end)
    if ok and type(body) == "string" then
        local universeId = body:match('"universeId"%s*:%s*(%d+)')
        if universeId then
            gameIconUrl = "rbxthumb://type=GameIcon&id=" .. universeId .. "&w=150&h=150"
            if not gameTitle then
                local okG, gbody = pcall(function()
                    return game:HttpGet("https://games.roblox.com/v1/games?universeIds=" .. universeId)
                end)
                if okG and type(gbody) == "string" then
                    local okD, decoded = pcall(function() return HttpService:JSONDecode(gbody) end)
                    local name = okD and type(decoded) == "table" and decoded.data and decoded.data[1] and decoded.data[1].name
                    if type(name) == "string" and #name > 0 then gameTitle = name end
                end
            end
        end
    end

    if not gameTitle then
        gameTitle = (type(game.Name) == "string" and #game.Name > 0) and game.Name or "Unknown game"
    end
end

-- ============================================================================
-- AVISO (jogo não suportado / script indisponível) — mesmo tema do Loader
-- ============================================================================
local function showNotice(mode)
    local container = gethui() or game:GetService("CoreGui") or LocalPlayer:WaitForChild("PlayerGui")
    for _, c in ipairs(container:GetChildren()) do
        if c:IsA("ScreenGui") and c.Name == "FrutuosoNotice" then c:Destroy() end
    end

    local CONNECTIONS = {}
    local function conn(signal, fn)
        local c = signal:Connect(fn)
        table.insert(CONNECTIONS, c)
        return c
    end

    local gui = new("ScreenGui", {
        Name = "FrutuosoNotice",
        ResetOnSpawn = false,
        IgnoreGuiInset = true,
        DisplayOrder = 1000,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        Parent = container,
    })

    local cleanup
    cleanup = function()
        for _, c in ipairs(CONNECTIONS) do
            pcall(function() c:Disconnect() end)
        end
        table.clear(CONNECTIONS)
        pcall(function() gui:Destroy() end)
    end

    local overlay = frame({
        Name = "Overlay",
        Size = UDim2.fromScale(1, 1),
        BackgroundTransparency = 1,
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
        GroupTransparency = 1,
        Parent = gui,
    })
    round(win, 14)
    outline(win, COL.Stroke, 0, 1)
    local winScale = new("UIScale", { Scale = 0.965, Parent = win })

    local winBg = frame({ Name = "Background", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Window, Parent = win })
    round(winBg, 14)
    gradient(winBg, 90, WHITE, rgb(140, 140, 140))

    -- helpers de interação
    local function pressFx(btn, target)
        local scale = btn:FindFirstChildOfClass("UIScale")
        if not scale then scale = new("UIScale", { Scale = 1, Parent = btn }) end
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

    -- Cabeçalho ------------------------------------------------------------------
    local header = frame({ Name = "Header", Size = UDim2.new(1, 0, 0, 60), Parent = win })
    frame({ Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundTransparency = 0, BackgroundColor3 = COL.Line, Parent = header })

    local titleRow = frame({ Position = UDim2.new(0, 20, 0, 0), Size = UDim2.new(1, -160, 1, 0), Parent = header })
    list(titleRow, "Horizontal", 12, "Left", "Center")
    local logoImage = new("ImageLabel", {
        Name = "Logo", Size = BRAND.LogoSize, BackgroundTransparency = 1, BorderSizePixel = 0,
        Image = BRAND.Logo, ScaleType = Enum.ScaleType.Fit, LayoutOrder = 1, Parent = titleRow,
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

    -- selo "Connected" (ponto verde = conexão ativa)
    local connBadge = frame({
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -66, 0.5, 0),
        Size = UDim2.new(0, 0, 0, 22), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, Parent = header,
    })
    round(connBadge, 11)
    outline(connBadge, COL.Stroke, 0, 1)
    pad(connBadge, 4, 10, 4, 8)
    list(connBadge, "Horizontal", 6, "Left", "Center")
    local onlineDot = frame({ Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 0, BackgroundColor3 = rgb(126, 201, 155), Parent = connBadge })
    round(onlineDot, 3)
    label({ Text = "Connected", TextSize = 12, FontFace = FONT_MED, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = connBadge })

    local btnClose = button({
        Name = "CloseButton", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -22, 0.5, 0),
        Size = UDim2.fromOffset(31, 31), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, Parent = header,
    })
    round(btnClose, 6)
    local closeStroke = outline(btnClose, COL.Stroke, 0, 1)
    local closeBar1 = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 2), BackgroundTransparency = 0, BackgroundColor3 = COL.Muted, Rotation = 45, Parent = btnClose })
    local closeBar2 = frame({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 2), BackgroundTransparency = 0, BackgroundColor3 = COL.Muted, Rotation = -45, Parent = btnClose })
    conn(btnClose.MouseButton1Click, function() cleanup() end)
    pressFx(btnClose, 0.94)
    do
        local ti = TweenInfo.new(0.12, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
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

    -- Rodapé ---------------------------------------------------------------------
    local footer = frame({ Name = "Footer", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, 52), Parent = win })
    frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Line, Parent = footer })
    local footerLeft = frame({ Position = UDim2.new(0, 20, 0, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = footer })
    list(footerLeft, "Horizontal", 10, "Left", "Center")
    label({ Text = BRAND.HubName, TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = footerLeft })
    frame({ Size = UDim2.new(0, 1, 0, 12), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, LayoutOrder = 1, Parent = footerLeft })
    label({ Text = BRAND.HubUrl, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Dim, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 2, Parent = footerLeft })
    label({
        Text = "Supported games load automatically", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Dim,
        AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0),
        AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -22, 0.5, 0), Parent = footer,
    })

    -- Conteúdo (cards absolutos, iguais à referência) ---------------------------------
    local content = frame({ Name = "Content", Position = UDim2.new(0, 0, 0, 60), Size = UDim2.new(1, 0, 1, -112), Parent = win })
    pad(content, 21, 23, 22, 23)

    local unsupported = mode ~= "unavailable"
    local badgeText = unsupported and "Unsupported game" or "Script unavailable"
    local headingText = unsupported and "This game isn't supported yet" or "Script temporarily unavailable"
    local descText
    if unsupported then
        descText = "Frutuoso HUB doesn't have a script for this game yet.\nSuggest it in our Discord and we will look into building one for it."
    else
        descText = "We couldn't load the script for this game right now.\nTry again in a moment or let us know in our Discord."
    end

    -- CARD ESQUERDO: jogo + aviso + Place ID + Script status + ações
    -- Empilhado com UIListLayout vertical + AutomaticSize.Y: o card encolhe até o conteúdo
    -- (sem espaço vazio entre "Script status" e os botões).
    local leftCard = frame({
        Name = "NoticeCard", Size = UDim2.new(0, 517, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Card, Parent = content,
    })
    round(leftCard, 10)
    outline(leftCard, COL.Stroke, 0, 1)
    gradient(leftCard, 115, WHITE, rgb(199, 199, 199))
    pad(leftCard, 20, 24, 20, 24)
    list(leftCard, "Vertical", 16, "Left", "Top")

    -- 1) topo: ícone + nome + pills
    local gameRow = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = leftCard })
    list(gameRow, "Horizontal", 18, "Left", "Center")
    local iconBox = frame({ Size = UDim2.fromOffset(80, 80), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, ClipsDescendants = true, Parent = gameRow })
    round(iconBox, RADIUS)
    if gameIconUrl then
        styleGameImage(new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Image = gameIconUrl, ScaleType = Enum.ScaleType.Crop, Parent = iconBox }))
    end
    local gameInfo = frame({ Size = UDim2.new(1, -98, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = gameRow })
    list(gameInfo, "Vertical", 10, "Left", "Top")
    label({ Text = gameTitle, TextSize = 20, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = gameInfo })

    local pillsRow = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1, Parent = gameInfo })
    list(pillsRow, "Horizontal", 6, "Left", "Center")
    -- pill de status: ponto + texto na cor de alerta do Loader
    local statePill = frame({
        Size = UDim2.new(0, 0, 0, 22), AutomaticSize = Enum.AutomaticSize.X,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, Parent = pillsRow,
    })
    round(statePill, 11)
    outline(statePill, COL.Stroke, 0, 1)
    pad(statePill, 4, 10, 4, 8)
    list(statePill, "Horizontal", 6, "Left", "Center")
    local stateDot = frame({ Size = UDim2.fromOffset(6, 6), BackgroundTransparency = 0, BackgroundColor3 = COL.Error, Parent = statePill })
    round(stateDot, 3)
    label({ Text = badgeText, TextSize = 12, FontFace = FONT_MED, TextColor3 = COL.Error, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = statePill })
    pill({ LayoutOrder = 1, Parent = pillsRow }, "Roblox", COL.Soft)

    -- 2) caixa de aviso (altura automática)
    local noticeBox = frame({
        Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, LayoutOrder = 2, Parent = leftCard,
    })
    round(noticeBox, 8)
    outline(noticeBox, COL.Stroke, 0, 1)
    pad(noticeBox, 14, 18, 14, 18)
    list(noticeBox, "Vertical", 6, "Left", "Top")
    label({ Text = headingText, TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = noticeBox })
    label({ Text = descText, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 2, Parent = noticeBox })

    -- 3) detalhes: divisor + Place ID + divisor + Script status (bloco único, sem folga entre linhas)
    local detailsBlock = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = leftCard })
    list(detailsBlock, "Vertical", 0, "Left", "Top")

    frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, LayoutOrder = 1, Parent = detailsBlock })

    local placeRow = frame({ Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 2, Parent = detailsBlock })
    label({ Text = "Place ID", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Parent = placeRow })
    label({ Text = tostring(placeId), TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -74, 0.5, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = placeRow })

    local btnCopyID = button({
        Name = "CopyPlaceId", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0),
        Size = UDim2.fromOffset(64, 26), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, Parent = placeRow,
    })
    round(btnCopyID, 6)
    outline(btnCopyID, COL.Stroke, 0, 1)
    new("UIScale", { Scale = 1, Parent = btnCopyID })
    local copyIcon = frame({ AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 10, 0.5, 0), Size = UDim2.fromOffset(10, 10), Parent = btnCopyID })
    local copySquareBack = frame({ Position = UDim2.fromOffset(0, 0), Size = UDim2.fromOffset(7, 7), Parent = copyIcon })
    round(copySquareBack, 1.5)
    outline(copySquareBack, COL.Muted, 0, 1.2)
    local copySquareFront = frame({ Position = UDim2.fromOffset(3, 3), Size = UDim2.fromOffset(7, 7), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, Parent = copyIcon })
    round(copySquareFront, 1.5)
    outline(copySquareFront, COL.Muted, 0, 1.2)
    local copyText = label({ Text = "Copy", TextSize = 12, FontFace = FONT_MED, TextColor3 = COL.Muted, Position = UDim2.new(0, 25, 0, 0), Size = UDim2.new(1, -30, 1, 0), Parent = btnCopyID })
    pressFx(btnCopyID, 0.94)
    hoverBg(btnCopyID, COL.Pill, rgb(35, 35, 35), btnCopyID:FindFirstChildOfClass("UIStroke"))
    conn(btnCopyID.MouseButton1Click, function()
        pcall(function()
            if type(setclipboard) == "function" then setclipboard(tostring(placeId)) end
        end)
        print("[Frutuoso Dispatcher] Place ID copiado: " .. tostring(placeId))
        copyText.Text = "Copied!"
        task.delay(1.2, function()
            if copyText.Parent then copyText.Text = "Copy" end
        end)
    end)

    frame({ Size = UDim2.new(1, 0, 0, 1), BackgroundTransparency = 0, BackgroundColor3 = COL.Stroke, LayoutOrder = 3, Parent = detailsBlock })

    local statusRow = frame({ Size = UDim2.new(1, 0, 0, 22), LayoutOrder = 4, Parent = detailsBlock })
    label({ Text = "Script status", TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 0, 0.5, 0), Parent = statusRow })
    label({ Text = "Unavailable", TextSize = 13, FontFace = FONT_MED, TextColor3 = COL.Error, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, 0), TextXAlignment = Enum.TextXAlignment.Right, Parent = statusRow })

    -- 4) ações: logo abaixo de "Script status" (o espaçamento de 16 px vem do UIListLayout do card)
    local actionsRow = frame({ Size = UDim2.new(1, 0, 0, 42), LayoutOrder = 4, Parent = leftCard })
    list(actionsRow, "Horizontal", 8, "Left", "Top")

    local btnRequest = button({
        Text = "Request this game", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Dark,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Light,
        Size = UDim2.new(1, -124, 1, 0), Parent = actionsRow,
    })
    round(btnRequest, 8)
    gradient(btnRequest, 90, WHITE, rgb(204, 204, 204))
    new("UIScale", { Scale = 1, Parent = btnRequest })
    pressFx(btnRequest, 0.97)
    hoverBg(btnRequest, COL.Light, rgb(222, 222, 222))

    local btnCloseNotice = button({
        Text = "Close", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Light,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Pill,
        Size = UDim2.new(0, 116, 1, 0), LayoutOrder = 1, Parent = actionsRow,
    })
    round(btnCloseNotice, 8)
    outline(btnCloseNotice, COL.Stroke, 0, 1)
    new("UIScale", { Scale = 1, Parent = btnCloseNotice })
    conn(btnCloseNotice.MouseButton1Click, function() cleanup() end)
    pressFx(btnCloseNotice, 0.97)
    hoverBg(btnCloseNotice, COL.Pill, rgb(35, 35, 35), btnCloseNotice:FindFirstChildOfClass("UIStroke"))

    -- CARD DIREITO: comunidade / Discord (empilhado; altura igualada ao card esquerdo no fim)
    local rightCard = frame({
        Name = "CommunityCard", Position = UDim2.new(0, 537, 0, 0), Size = UDim2.new(0, 297, 0, 0),
        AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 0, BackgroundColor3 = COL.Card, Parent = content,
    })
    round(rightCard, 10)
    outline(rightCard, COL.Stroke, 0, 1)
    gradient(rightCard, 115, WHITE, rgb(199, 199, 199))
    pad(rightCard, 20, 24, 20, 24)
    list(rightCard, "Vertical", 16, "Left", "Top")

    local discordHeader = frame({ Size = UDim2.new(1, 0, 0, 44), LayoutOrder = 1, Parent = rightCard })
    list(discordHeader, "Horizontal", 12, "Left", "Center")
    local discordIconBox = frame({ Size = UDim2.fromOffset(44, 44), ClipsDescendants = true, Parent = discordHeader })
    round(discordIconBox, 22)
    new("ImageLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Image = BRAND.DiscordLogo, ScaleType = Enum.ScaleType.Crop, Parent = discordIconBox })
    local discordTexts = frame({ Size = UDim2.new(0, 0, 0, 0), AutomaticSize = AUTO_XY, LayoutOrder = 1, Parent = discordHeader })
    list(discordTexts, "Vertical", 2, "Left", "Top")
    label({ Text = "Frutuoso Community", TextSize = 15, FontFace = FONT_BOLD, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = discordTexts })
    label({ Text = BRAND.DiscordInvite, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), LayoutOrder = 1, Parent = discordTexts })

    label({
        Text = "Want a script for your game?\nJoin the server and tell us which game\nyou'd like Frutuoso HUB to support.",
        TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Muted,
        AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0),
        LayoutOrder = 2, Parent = rightCard,
    })

    local steps = frame({ Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 3, Parent = rightCard })
    list(steps, "Vertical", 12, "Left", "Top")
    local stepTexts = {
        "Join the Discord server",
        "Send the game name and Place ID",
        "We'll let you know when the script lands",
    }
    for i, text in ipairs(stepTexts) do
        local row = frame({ Size = UDim2.new(1, 0, 0, 20), LayoutOrder = i, Parent = steps })
        list(row, "Horizontal", 10, "Left", "Center")
        local circle = frame({ Size = UDim2.fromOffset(20, 20), BackgroundTransparency = 0, BackgroundColor3 = COL.Pill, Parent = row })
        round(circle, 10)
        outline(circle, COL.Stroke, 0, 1)
        label({ Text = tostring(i), TextSize = 11, FontFace = FONT_BOLD, TextColor3 = COL.Light, Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = circle })
        label({ Text = text, TextSize = 13, FontFace = FONT_REG, TextColor3 = COL.Light, AutomaticSize = AUTO_XY, Size = UDim2.new(0, 0, 0, 0), Parent = row })
    end

    -- espaçador invisível: empurra o botão do Discord para a base do card (alinhado ao card esquerdo)
    local rightSpacer = frame({ Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, LayoutOrder = 4, Parent = rightCard })

    local btnJoin = button({
        Text = "Join the Discord", TextSize = 15, FontFace = FONT_MED, TextColor3 = COL.Dark,
        BackgroundTransparency = 0, BackgroundColor3 = COL.Light,
        Size = UDim2.new(1, 0, 0, 42), LayoutOrder = 5, Parent = rightCard,
    })
    round(btnJoin, 8)
    gradient(btnJoin, 90, WHITE, rgb(204, 204, 204))
    new("UIScale", { Scale = 1, Parent = btnJoin })
    pressFx(btnJoin, 0.97)
    hoverBg(btnJoin, COL.Light, rgb(222, 222, 222))

    local function copyDiscord(btn, normalText)
        local url = BRAND.DiscordInvite
        if not url:match("^https?://") then url = "https://" .. url end
        pcall(function()
            if type(setclipboard) == "function" then setclipboard(url) end
        end)
        print("[Frutuoso Dispatcher] discord link copiado: " .. url)
        btn.Text = "Link copied!"
        task.delay(1.4, function()
            if btn.Parent and btn.Text == "Link copied!" then btn.Text = normalText end
        end)
    end
    conn(btnJoin.MouseButton1Click, function() copyDiscord(btnJoin, "Join the Discord") end)
    conn(btnRequest.MouseButton1Click, function() copyDiscord(btnRequest, "Request this game") end)

    -- Ajuste pós-layout: card direito com a mesma altura do esquerdo, botão do Discord na base
    -- e altura da janela adaptada ao conteúdo (header 60 + padding 21/22 + cards + footer 52).
    -- O AbsoluteSize do AutomaticSize só fecha depois dos primeiros frames (medição das fontes),
    -- por isso reaplicamos o ajuste enquanto a altura do card esquerdo mudar (~1,2 s).
    task.spawn(function()
        local appliedH = -1
        local deadline = os.clock() + 1.2
        while win.Parent and os.clock() < deadline do
            task.wait(0.04)
            local leftH = leftCard.AbsoluteSize.Y
            if leftH > 0 and leftH ~= appliedH then
                appliedH = leftH
                rightCard.AutomaticSize = Enum.AutomaticSize.None
                rightCard.Size = UDim2.new(0, 297, 0, leftH)
                win.Size = UDim2.fromOffset(880, 60 + 21 + leftH + 22 + 52)
                -- espaçador: empurra o botão do Discord para a base do card (mesma folga de 20 px)
                local target = rightCard.AbsolutePosition.Y + leftH - 20
                local newSpacer = math.max(0, rightSpacer.AbsoluteSize.Y + (target - (btnJoin.AbsolutePosition.Y + btnJoin.AbsoluteSize.Y)))
                rightSpacer.Size = UDim2.new(1, 0, 0, newSpacer)
            end
        end
    end)

    -- Intro (fade + escala, igual ao Loader)
    local ti = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
    TweenService:Create(winScale, ti, { Scale = 1 }):Play()
    TweenService:Create(win, ti, { GroupTransparency = 0 }):Play()
    TweenService:Create(overlay, ti, { BackgroundTransparency = 0.45 }):Play()

    print("[Frutuoso Dispatcher] aviso exibido (" .. tostring(mode) .. ") para o jogo " .. tostring(gameTitle) .. " (" .. tostring(placeId) .. ")")
end

-- ============================================================================
-- FLUXO
-- ============================================================================
local function fetchScript(url)
    local lastErr = "unknown"
    for i = 1, 3 do
        local ok, res = pcall(function()
            return game:HttpGet(url)
        end)
        if ok and type(res) == "string" and #res > 0 and not res:find("^404") then
            return res
        end
        lastErr = ok and "empty response / 404" or tostring(res)
        if i < 3 then task.wait(0.4 * i) end
    end
    return nil, lastErr
end

local function clearNotices()
    for _, container in ipairs({ gethui(), game:GetService("CoreGui"), LocalPlayer:FindFirstChild("PlayerGui") }) do
        if container then
            for _, c in ipairs(container:GetChildren()) do
                if c:IsA("ScreenGui") and c.Name == "FrutuosoNotice" then c:Destroy() end
            end
        end
    end
end

local function main()
    clearNotices()
    local entry = GAMES[placeId]
    if not entry then
        print("[Frutuoso Dispatcher] jogo não suportado: " .. tostring(placeId))
        showNotice("unsupported")
        return
    end

    print("[Frutuoso Dispatcher] jogo suportado: " .. tostring(entry.Name) .. " (" .. tostring(placeId) .. ") → " .. tostring(entry.ScriptUrl))
    local body, err = fetchScript(entry.ScriptUrl)
    if not body then
        print("[Frutuoso Dispatcher] falha ao baixar o script do jogo: " .. tostring(err))
        showNotice("unavailable")
        return
    end

    local chunk, compileErr = loadstring(body, "=FrutuosoGame")
    if not chunk then
        print("[Frutuoso Dispatcher] erro de compilação no script do jogo: " .. tostring(compileErr))
        showNotice("unavailable")
        return
    end

    local okRun, runErr = xpcall(chunk, debug.traceback)
    if not okRun then
        print("[Frutuoso Dispatcher] erro ao executar o script do jogo: " .. tostring(runErr))
        showNotice("unavailable")
        return
    end
    print("[Frutuoso Dispatcher] script do jogo iniciado")
end

main()
