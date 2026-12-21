--[[
    Frutuoso HUB — UIKit
    Kit de componentes de exibição (somente leitura) para groupboxes da Library.
    Não reimplementa controles nativos (Toggle/Dropdown/Slider/Button/KeyPicker).

    Uso:
        local UIKit = loadstring(...)("UIKit.luau")()   -- ou HttpGet
        local UI = UIKit.new(Library)
        local row = UI.Row(groupbox, { Label = "Crystals", Value = "0" })

    Todas as cores vêm de Library.Scheme (registradas no Library.Registry quando
    estáticas) ou de kit.Colors (tons semânticos). Setters são idempotentes.
]]

local UIKit = {}

UIKit.Version = "1.2"

-- tons semânticos (únicas cores fixas do kit)
UIKit.Colors = {
    Gold = Color3.fromRGB(224, 180, 90),
    Success = Color3.fromRGB(126, 201, 155),
    Warning = Color3.fromRGB(224, 176, 96),
    Danger = Color3.fromRGB(224, 108, 108),
}

--// ===================== FORMATO =====================
local Fmt = {}

function Fmt.Num(n)
    n = tonumber(n) or 0
    local neg = n < 0
    if neg then n = -n end
    local out
    if n >= 1e9 then
        out = string.format("%.2fB", n / 1e9)
    elseif n >= 1e6 then
        out = string.format("%.2fM", n / 1e6)
    elseif n >= 1e3 then
        out = string.format("%.1fK", n / 1e3)
    else
        out = tostring(math.floor(n))
    end
    return neg and ("-" .. out) or out
end

function Fmt.Time(seconds)
    local sec = math.max(0, math.floor(tonumber(seconds) or 0))
    local h = math.floor(sec / 3600)
    local m = math.floor((sec % 3600) / 60)
    local s = sec % 60
    if h > 0 then
        return string.format("%dh %dm", h, m)
    end
    if m > 0 then
        return string.format("%dm %ds", m, s)
    end
    return string.format("%ds", s)
end

function Fmt.Pair(cur, max)
    if cur == nil or max == nil then
        return "—"
    end
    return tostring(cur) .. "/" .. tostring(max)
end

function Fmt.Percent(fraction)
    local f = tonumber(fraction) or 0
    f = math.clamp(f, 0, 1)
    return tostring(math.floor(f * 100 + 0.5)) .. "%"
end

UIKit.Fmt = Fmt

--// ===================== FONTES =====================
local FONT_FAMILY = "rbxasset://fonts/families/GothamSSm.json"
local FONT_BOLD = Font.new(FONT_FAMILY, Enum.FontWeight.Bold, Enum.FontStyle.Normal)
local FONT_MEDIUM = Font.new(FONT_FAMILY, Enum.FontWeight.Medium, Enum.FontStyle.Normal)

local SIZE_TITLE = 15
local SIZE_VALUE = 13
local SIZE_CAPTION = 11
local SIZE_TILE = 18
local SIZE_FOOTER = 12
local SIZE_CHIP = 12

local RADIUS_CARD = 8
local RADIUS_ROW = 4

local function str(v)
    if v == nil then
        return "—"
    end
    local s = tostring(v)
    if s == "" then
        return "—"
    end
    return s
end

--// ===================== KIT =====================
function UIKit.new(Library)
    assert(
        type(Library) == "table" and type(Library.Scheme) == "table" and type(Library.Registry) == "table",
        "FrutuosoUIKit: Library inválida (passe a instância de getgenv().FrutuosoGetLibrary())"
    )

    local S = Library.Scheme
    local TweenService = game:GetService("TweenService")

    local kit = {}
    kit.Fmt = Fmt
    kit.Colors = {
        Gold = UIKit.Colors.Gold,
        Success = UIKit.Colors.Success,
        Warning = UIKit.Colors.Warning,
        Danger = UIKit.Colors.Danger,
        Neutral = S.FontColor,
        Muted = S.MutedColor,
    }
    kit._components = {}

    --// ---------- helpers ----------
    local function toneColor(tone, default)
        if typeof(tone) == "Color3" then
            return tone
        end
        if tone == nil then
            tone = default
        end
        if tone == nil then
            return nil
        end
        if tone == "Neutral" then
            return S.FontColor
        end
        if tone == "Muted" then
            return S.MutedColor
        end
        return kit.Colors[tone] or S.FontColor
    end

    -- registra a propriedade no Library.Registry (segue troca de tema em runtime)
    local function themed(inst, props)
        local reg = {}
        for prop, key in pairs(props) do
            reg[prop] = key
            local value
            if type(key) == "string" then
                value = S[key]
            elseif type(key) == "function" then
                local ok, res = pcall(key)
                if ok then
                    value = res
                end
            end
            if value ~= nil then
                inst[prop] = value
            end
        end
        if next(reg) ~= nil then
            Library:AddToRegistry(inst, reg)
        end
    end

    -- cor pontual (tom semântico): sai do Registry para o tema não sobrescrever
    local function direct(inst, prop, value)
        local reg = Library.Registry[inst]
        if reg and reg[prop] ~= nil then
            reg[prop] = nil
            if next(reg) == nil then
                Library.Registry[inst] = nil
            end
        end
        if inst[prop] ~= value then
            inst[prop] = value
        end
    end

    local function create(className, props, themeProps, parent)
        local inst = Instance.new(className)
        if themeProps then
            themed(inst, themeProps)
        end
        if props then
            for key, value in pairs(props) do
                if key ~= "Parent" then
                    inst[key] = value
                end
            end
        end
        local p = parent or (props and props.Parent)
        if p then
            inst.Parent = p
        end
        return inst
    end

    local function label(parent, text, size, opts)
        opts = opts or {}
        local props = {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            FontFace = opts.FontFace or FONT_MEDIUM,
            Position = opts.Position,
            AnchorPoint = opts.AnchorPoint,
            Size = opts.Size or UDim2.fromScale(1, 1),
            AutomaticSize = opts.AutomaticSize,
            Text = text,
            TextSize = size,
            TextXAlignment = opts.XAlign or Enum.TextXAlignment.Left,
            TextYAlignment = opts.YAlign or Enum.TextYAlignment.Center,
            TextTruncate = opts.Truncate ~= false and Enum.TextTruncate.AtEnd or Enum.TextTruncate.None,
            TextWrapped = opts.Wrapped == true,
            RichText = false,
            LayoutOrder = opts.LayoutOrder or 0,
            Parent = parent,
        }
        local theme = {}
        if opts.ThemeColor then
            theme.TextColor3 = opts.ThemeColor
        else
            theme.TextColor3 = "FontColor"
        end
        if opts.Transparency then
            theme.TextTransparency = opts.Transparency
        end
        return create("TextLabel", props, theme)
    end

    local function divider(parent, position, theme)
        local line = create("Frame", {
            BackgroundTransparency = theme and 0.2 or 0,
            BorderSizePixel = 0,
            Position = position,
            Size = UDim2.new(1, 0, 0, 1),
            Parent = parent,
        }, { BackgroundColor3 = "OutlineColor" })
        line:SetAttribute("_UIKitDecor", true)
        return line
    end

    -- conexões que precisam ser desligadas no Destroy
    local function connect(comp, conn)
        comp._conns = comp._conns or {}
        comp._conns[#comp._conns + 1] = conn
        return conn
    end

    -- instância que precisa sair do Registry ao destruir
    local function track(comp, inst)
        comp._nodes[#comp._nodes + 1] = inst
        return inst
    end

    local function safe(comp)
        return not comp.Destroyed and comp.Frame ~= nil and comp.Frame.Parent ~= nil
    end

    local function registerComponent(comp, kind, groupbox)
        comp._nodes = comp._nodes or {}
        comp._conns = comp._conns or {}
        comp._kind = kind or "Component"
        comp._groupbox = groupbox
        comp.Destroyed = false
        kit._components[#kit._components + 1] = comp
        return comp
    end

    local function makeBaseDestroy(comp)
        function comp:_baseDestroy()
            if comp.BaseDestroyed then
                return
            end
            comp.BaseDestroyed = true
            comp.Destroyed = true
            if comp._tween then
                pcall(function()
                    comp._tween:Cancel()
                end)
                comp._tween = nil
            end
            for _, conn in ipairs(comp._conns or {}) do
                pcall(function()
                    conn:Disconnect()
                end)
            end
            if comp._conns then
                table.clear(comp._conns)
            end
            for _, inst in ipairs(comp._nodes) do
                pcall(function()
                    Library:RemoveFromRegistry(inst)
                end)
            end
            table.clear(comp._nodes)
            if comp.Frame then
                pcall(function()
                    comp.Frame:Destroy()
                end)
                comp.Frame = nil
            end
        end
    end

    local function boxResize(groupbox)
        if groupbox and not groupbox.Destroyed and type(groupbox.Resize) == "function" then
            pcall(groupbox.Resize, groupbox)
        end
    end

    local function icon(parent, iconName, size, colorKey, layoutOrder)
        if type(iconName) ~= "string" or iconName == "" then
            return nil
        end
        local iconObj = nil
        if Library.GetCustomIcon then
            local ok, res = pcall(Library.GetCustomIcon, Library, iconName)
            if ok then
                iconObj = res
            end
        end
        if not iconObj then
            return nil
        end
        local ok, gui = pcall(function()
            return Library:CreateIcon(iconObj, {
                Size = UDim2.fromOffset(size, size),
                LayoutOrder = layoutOrder or 0,
                ImageColor3 = colorKey or "MutedColor",
                Parent = parent,
            })
        end)
        if ok and gui then
            return gui
        end
        return nil
    end

    --// ===================== MEDIÇÃO DE TEXTO / CHIPS =====================
    local CHIP_H = 22
    local CHIP_PAD = 8
    local CHIP_GAP = 5

    local function estimateTextWidth(text, size)
        return math.ceil(#tostring(text or "") * size * 0.58)
    end

    local function textWidth(text, fontFace, size)
        local strText = tostring(text or "")
        if strText == "" then
            return 0
        end
        if type(Library.GetTextBounds) == "function" then
            local ok, x = pcall(Library.GetTextBounds, Library, strText, fontFace or FONT_MEDIUM, size, 100000)
            if ok and type(x) == "number" then
                return math.ceil(x)
            end
        end
        return estimateTextWidth(strText, size)
    end

    local function containerWidth(groupbox)
        local cw = groupbox and groupbox.Container and groupbox.Container.AbsoluteSize.X or 0
        return cw
    end

    -- mede um chip (texto + valor opcional) e encolhe/trunca se não couber em maxWidth
    local function planChip(item, maxWidth)
        item = type(item) == "table" and item or {}
        local text = str(item.Text)
        local hasValue = item.Value ~= nil and tostring(item.Value) ~= ""
        local value = hasValue and str(item.Value) or ""
        local tw = textWidth(text, FONT_MEDIUM, SIZE_CHIP)
        local vw = hasValue and textWidth(value, FONT_MEDIUM, SIZE_CHIP) or 0
        local avail = math.max(math.floor(maxWidth or 100000), 24)
        local pad = CHIP_PAD * 2
        local full = pad + tw + (hasValue and (CHIP_GAP + vw) or 0)
        if full > avail then
            local inner = math.max(avail - pad, 8)
            if hasValue then
                local vmax = math.min(vw, math.floor(inner * 0.45))
                local tmax = math.max(inner - vmax - CHIP_GAP, 8)
                vw = math.min(vw, vmax)
                tw = math.min(tw, tmax)
            else
                tw = math.min(tw, inner)
            end
            full = pad + tw + (hasValue and (CHIP_GAP + vw) or 0)
        end
        return {
            text = text,
            value = value,
            hasValue = hasValue,
            textW = math.max(tw, 0),
            valueW = math.max(vw, 0),
            width = math.ceil(math.min(full, avail)),
            tone = item.Tone,
        }
    end

    local function buildChip(comp, parent, index)
        local chip = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            Size = UDim2.new(0, 0, 0, CHIP_H),
            LayoutOrder = index,
            Parent = parent,
        }, { BackgroundColor3 = "ControlColor" }))
        chip:SetAttribute("_UIKit", "Chip")
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = chip })
        create("UIStroke", { Thickness = 1, Parent = chip }, { Color = "OutlineColor" })
        local text = track(comp, label(chip, "", SIZE_CHIP, {
            ThemeColor = "MutedColor",
            Position = UDim2.fromOffset(CHIP_PAD, 0),
            Size = UDim2.new(0, 0, 1, 0),
            XAlign = Enum.TextXAlignment.Left,
        }))
        local value = track(comp, label(chip, "", SIZE_CHIP, {
            FontFace = FONT_MEDIUM,
            ThemeColor = "FontColor",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -CHIP_PAD, 0, 0),
            Size = UDim2.new(0, 0, 1, 0),
            XAlign = Enum.TextXAlignment.Right,
        }))
        value.Visible = false
        return {
            frame = chip,
            text = text,
            value = value,
            tone = nil,
            textCache = nil,
            valueCache = nil,
            hasValue = false,
            width = -1,
            tw = -1,
            vw = -1,
        }
    end

    local function applyChip(entry, plan)
        local frame = entry.frame
        if entry.width ~= plan.width then
            entry.width = plan.width
            frame.Size = UDim2.new(0, plan.width, 0, CHIP_H)
        end
        if entry.textCache ~= plan.text then
            entry.textCache = plan.text
            entry.text.Text = plan.text
        end
        if entry.tw ~= plan.textW then
            entry.tw = plan.textW
            entry.text.Size = UDim2.new(0, plan.textW, 1, 0)
        end
        if entry.hasValue ~= plan.hasValue then
            entry.hasValue = plan.hasValue
            entry.value.Visible = plan.hasValue
        end
        if plan.hasValue then
            if entry.valueCache ~= plan.value then
                entry.valueCache = plan.value
                entry.value.Text = plan.value
            end
            if entry.vw ~= plan.valueW then
                entry.vw = plan.valueW
                entry.value.Size = UDim2.new(0, plan.valueW, 1, 0)
            end
            local c = toneColor(plan.tone, "Gold")
            if entry.tone ~= c then
                entry.tone = c
                direct(entry.value, "TextColor3", c)
            end
        end
        if not frame.Visible then
            frame.Visible = true
        end
    end

    --// ===================== 1. ROW =====================
    -- Linha "Rótulo ........ Valor" com divisor fino embaixo, altura 28.
    -- Right = "Text" (padrão) | "Chips" (chips à direita; quebram linha dentro da área direita)
    --                       | "Badge" (badge à direita)
    function kit.Row(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {}, _conns = {}, _groupbox = groupbox }
        makeBaseDestroy(comp)

        local mode = "Text"
        if opts.Right == "Chips" or opts.Right == "Badge" then
            mode = opts.Right
        end
        local ROW_H = 28

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, ROW_H),
            Parent = groupbox.Container,
        }))
        frame:SetAttribute("_UIKit", "Row")
        comp.Frame = frame

        local nameLabel = track(comp, label(frame, str(opts.Label), SIZE_VALUE, {
            ThemeColor = "MutedColor",
            Size = (mode == "Text") and UDim2.new(0.55, 0, 1, 0) or UDim2.new(0.38, 0, 0, 22),
            Position = (mode == "Text") and UDim2.new(0, 0, 0, 0) or UDim2.fromOffset(0, 3),
            XAlign = Enum.TextXAlignment.Left,
        }))
        local line = track(comp, divider(frame, UDim2.new(0, 0, 1, -1), true))
        line.Visible = not opts.Last

        local valueLabel, rightBox, rightLayout, badgeFrame, badgeText, badgeStroke
        local lastTone = nil
        local badgeToneState = nil
        local lastBadgeText = nil

        local function applyTone(tone)
            if not valueLabel then
                return
            end
            local c = toneColor(tone, "Neutral")
            if c ~= lastTone then
                lastTone = c
                direct(valueLabel, "TextColor3", c)
            end
        end

        local function applyBadgeTone(tone)
            if not badgeFrame then
                return
            end
            local key = tone
            if key == nil then
                key = "Neutral"
            end
            if badgeToneState == key then
                return
            end
            badgeToneState = key
            local isName = typeof(key) == "string" and (key == "Neutral" or key == "Muted")
            if isName then
                direct(badgeText, "TextColor3", key == "Muted" and S.MutedColor or S.FontColor)
                direct(badgeStroke, "Color", S.OutlineColor)
                badgeStroke.Transparency = 0
            elseif typeof(key) == "Color3" then
                direct(badgeText, "TextColor3", key)
                direct(badgeStroke, "Color", key)
                badgeStroke.Transparency = 0.45
            else
                direct(badgeText, "TextColor3", S.FontColor)
                direct(badgeStroke, "Color", S.OutlineColor)
                badgeStroke.Transparency = 0
            end
        end

        if mode == "Text" then
            valueLabel = track(comp, label(frame, str(opts.Value), SIZE_VALUE, {
                FontFace = FONT_MEDIUM,
                ThemeColor = "FontColor",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.new(0.44, 0, 1, 0),
                XAlign = Enum.TextXAlignment.Right,
            }))
            if opts.Tone ~= nil then
                applyTone(opts.Tone)
            end
        elseif mode == "Chips" then
            rightBox = track(comp, create("Frame", {
                BackgroundTransparency = 1,
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, 0, 0, 3),
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.new(0.6, 0, 0, CHIP_H),
                Parent = frame,
            }))
            rightBox:SetAttribute("_UIKit", "RowChips")
            rightLayout = create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                VerticalAlignment = Enum.VerticalAlignment.Top,
                Wraps = true,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 4),
                Parent = rightBox,
            })
        else
            badgeFrame = track(comp, create("Frame", {
                BackgroundTransparency = 0,
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.new(0, 0, 0, CHIP_H),
                Parent = frame,
            }, { BackgroundColor3 = "ControlColor" }))
            badgeFrame:SetAttribute("_UIKit", "RowBadge")
            create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = badgeFrame })
            badgeStroke = track(comp, create("UIStroke", { Thickness = 1, Parent = badgeFrame }, { Color = "OutlineColor" }))
            badgeText = track(comp, label(badgeFrame, "", SIZE_CHIP, {
                FontFace = FONT_MEDIUM,
                ThemeColor = "FontColor",
                Position = UDim2.fromOffset(9, 0),
                Size = UDim2.new(1, -18, 1, 0),
                XAlign = Enum.TextXAlignment.Center,
            }))
        end

        --// ----- chips da Row (pool + quebra dentro da área direita) -----
        local chips = {}
        local chipCount = 0
        local lastChips = nil
        local layoutQueued = false
        local lastBoxW = -1

        local function applyChipsWidths()
            if not safe(comp) or not rightBox then
                return
            end
            local items = lastChips or {}
            local maxW = rightBox.AbsoluteSize.X
            if maxW <= 1 then
                local cw = containerWidth(groupbox)
                maxW = (cw > 1) and math.floor(cw * 0.6) or 120
                if maxW < 24 then
                    maxW = 24
                end
            end
            for i = 1, #items do
                if not chips[i] then
                    chips[i] = buildChip(comp, rightBox, i)
                end
                applyChip(chips[i], planChip(items[i], maxW))
            end
            for i = #items + 1, chipCount do
                local entry = chips[i]
                if entry and entry.frame.Visible then
                    entry.frame.Visible = false
                end
            end
            chipCount = #items
        end

        local function refreshRowHeight()
            if not safe(comp) or not rightBox then
                return
            end
            local contentH = rightLayout and rightLayout.AbsoluteContentSize.Y or CHIP_H
            if contentH <= 0 then
                contentH = CHIP_H
            end
            local h = ROW_H
            if contentH > CHIP_H + 0.5 then
                h = math.ceil(contentH) + 6
            end
            if math.abs(frame.Size.Y.Offset - h) > 0.5 then
                frame.Size = UDim2.new(1, 0, 0, h)
                boxResize(groupbox)
            end
        end

        local function scheduleChipsLayout()
            if layoutQueued then
                return
            end
            layoutQueued = true
            task.defer(function()
                layoutQueued = false
                if safe(comp) then
                    applyChipsWidths()
                    task.defer(refreshRowHeight)
                end
            end)
        end

        local function layoutBadge(textValue, tone)
            if not badgeFrame then
                return
            end
            local s = str(textValue)
            if badgeText.Text ~= s then
                badgeText.Text = s
            end
            local fw = frame.AbsoluteSize.X
            if fw <= 1 then
                fw = (groupbox.Container and groupbox.Container.AbsoluteSize.X) or 300
            end
            local maxW = math.max(40, math.floor(fw * 0.6))
            local w = math.ceil(math.min(18 + textWidth(s, FONT_MEDIUM, SIZE_CHIP), maxW))
            if badgeFrame.Size.X.Offset ~= w then
                badgeFrame.Size = UDim2.new(0, w, 0, CHIP_H)
            end
            if tone ~= nil then
                applyBadgeTone(tone)
            end
        end

        if mode == "Chips" then
            connect(comp, rightBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                if not safe(comp) then
                    return
                end
                local w = rightBox.AbsoluteSize.X
                if math.abs(w - lastBoxW) > 0.5 then
                    lastBoxW = w
                    scheduleChipsLayout()
                else
                    refreshRowHeight()
                end
            end))
        elseif mode == "Badge" then
            connect(comp, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                if not safe(comp) then
                    return
                end
                lastBadgeText = lastBadgeText or str(opts.Value)
                local fw = frame.AbsoluteSize.X
                local maxW = math.max(40, math.floor(fw * 0.6))
                local w = math.ceil(math.min(18 + textWidth(lastBadgeText, FONT_MEDIUM, SIZE_CHIP), maxW))
                if badgeFrame.Size.X.Offset ~= w then
                    badgeFrame.Size = UDim2.new(0, w, 0, CHIP_H)
                end
            end))
        end

        function comp:SetValue(text, tone)
            if not safe(comp) then
                return
            end
            if mode == "Text" then
                local s = str(text)
                if valueLabel.Text ~= s then
                    valueLabel.Text = s
                end
                if tone ~= nil then
                    applyTone(tone)
                end
            elseif mode == "Badge" then
                lastBadgeText = str(text)
                layoutBadge(text, tone)
            end
        end
        function comp:SetChips(items)
            if not safe(comp) or not rightBox then
                return
            end
            lastChips = type(items) == "table" and items or {}
            applyChipsWidths()
            task.defer(refreshRowHeight)
        end
        function comp:SetBadge(text, tone)
            if not safe(comp) or not badgeFrame then
                return
            end
            lastBadgeText = str(text)
            layoutBadge(text, tone)
        end
        function comp:SetLabel(text)
            if not safe(comp) then
                return
            end
            local s = str(text)
            if nameLabel.Text ~= s then
                nameLabel.Text = s
            end
        end
        function comp:SetVisible(visible)
            if not (comp.Frame and not comp.Destroyed) then
                return
            end
            visible = visible ~= false
            if comp.Frame.Visible ~= visible then
                comp.Frame.Visible = visible
                boxResize(groupbox)
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end

        if mode == "Chips" and type(opts.Chips) == "table" then
            lastChips = opts.Chips
            applyChipsWidths()
            task.defer(refreshRowHeight)
        elseif mode == "Badge" then
            if opts.Tone ~= nil then
                applyBadgeTone(opts.Tone)
            end
            layoutBadge(opts.Value, nil)
        end

        return registerComponent(comp, "Row", groupbox)
    end

    --// ===================== 2. TILES =====================
    -- Grade de mini-cards (Columns 1..4). Items = {{Key, Label, Value}}.
    function kit.Tiles(groupbox, opts)
        opts = opts or {}
        local columns = math.clamp(tonumber(opts.Columns) or 2, 1, 4)
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = groupbox.Container,
        }))
        frame:SetAttribute("_UIKit", "Tiles")
        comp.Frame = frame
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6),
            Parent = frame,
        })

        local cells = {} -- [key] = {value=label, caption=label, tone=Color3?}
        local items = opts.Items or {}
        local rowFrame = nil
        for i, item in ipairs(items) do
            local col = (i - 1) % columns
            if col == 0 then
                rowFrame = track(comp, create("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(1, 0, 0, 50),
                    LayoutOrder = math.floor((i - 1) / columns),
                    Parent = frame,
                }))
                create("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal,
                    HorizontalFlex = Enum.UIFlexAlignment.Fill,
                    SortOrder = Enum.SortOrder.LayoutOrder,
                    Padding = UDim.new(0, 6),
                    Parent = rowFrame,
                })
            end
            local card = track(comp, create("Frame", {
                BackgroundTransparency = 0,
                Size = UDim2.new(1 / columns, -(columns - 1) * 6 / columns, 1, 0),
                LayoutOrder = col,
                Parent = rowFrame,
            }, { BackgroundColor3 = "ControlColor" }))
            create("UICorner", { CornerRadius = UDim.new(0, RADIUS_CARD), Parent = card })
            create("UIStroke", { Thickness = 1, Parent = card }, { Color = "OutlineColor" })
            local cap = track(comp, label(card, str(item.Label), SIZE_CAPTION, {
                ThemeColor = "MutedColor",
                Position = UDim2.fromOffset(10, 8),
                Size = UDim2.new(1, -20, 0, 13),
                XAlign = Enum.TextXAlignment.Left,
            }))
            local val = track(comp, label(card, str(item.Value), SIZE_TILE, {
                FontFace = FONT_BOLD,
                ThemeColor = "FontColor",
                Position = UDim2.fromOffset(10, 21),
                Size = UDim2.new(1, -20, 0, 22),
                XAlign = Enum.TextXAlignment.Left,
            }))
            if item.Key ~= nil then
                cells[item.Key] = { value = val, caption = cap, tone = nil }
            end
            if item.Tone ~= nil and item.Key ~= nil then
                local c = toneColor(item.Tone, "Neutral")
                if c then
                    cells[item.Key].tone = c
                    direct(val, "TextColor3", c)
                end
            end
        end

        function comp:Set(key, value, tone)
            if not safe(comp) then
                return
            end
            local cell = cells[key]
            if not cell then
                return
            end
            local t = str(value)
            if cell.value.Text ~= t then
                cell.value.Text = t
            end
            if tone ~= nil then
                local c = toneColor(tone, "Neutral")
                if c and c ~= cell.tone then
                    cell.tone = c
                    direct(cell.value, "TextColor3", c)
                end
            end
        end
        function comp:SetLabel(key, text)
            if not safe(comp) then
                return
            end
            local cell = cells[key]
            if not cell then
                return
            end
            local t = str(text)
            if cell.caption.Text ~= t then
                cell.caption.Text = t
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "Tiles", groupbox)
    end

    --// ===================== 3. PROGRESSCARD =====================
    -- Card com título, contador à direita e barra fina animada.
    function kit.ProgressCard(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            Size = UDim2.new(1, 0, 0, 52),
            Parent = groupbox.Container,
        }, { BackgroundColor3 = "ControlColor" }))
        frame:SetAttribute("_UIKit", "ProgressCard")
        comp.Frame = frame
        create("UICorner", { CornerRadius = UDim.new(0, RADIUS_CARD), Parent = frame })
        create("UIStroke", { Thickness = 1, Parent = frame }, { Color = "OutlineColor" })

        local titleLabel = track(comp, label(frame, str(opts.Title), SIZE_TITLE, {
            FontFace = FONT_BOLD,
            ThemeColor = "FontColor",
            Position = UDim2.fromOffset(10, 8),
            Size = UDim2.new(1, -112, 0, 18),
            XAlign = Enum.TextXAlignment.Left,
        }))
        local rightLabel = track(comp, label(frame, str(opts.Right), SIZE_FOOTER, {
            ThemeColor = "MutedColor",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -10, 0, 9),
            Size = UDim2.new(0, 84, 0, 16),
            XAlign = Enum.TextXAlignment.Right,
        }))
        local trackBar = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(10, 32),
            Size = UDim2.new(1, -20, 0, 6),
            Parent = frame,
        }, { BackgroundColor3 = "MainColor" }))
        trackBar:SetAttribute("_UIKitDecor", true)
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = trackBar })
        local fill = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Size = UDim2.new(0, 0, 1, 0),
            Parent = trackBar,
        }, { BackgroundColor3 = "AccentColor" }))
        fill:SetAttribute("_UIKitDecor", true)
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = fill })

        local lastRatio = 0
        local function applyRatio(ratio, animate)
            ratio = math.clamp(tonumber(ratio) or 0, 0, 1)
            if ratio == lastRatio and comp._tween == nil then
                return
            end
            lastRatio = ratio
            local target = UDim2.new(ratio, 0, 1, 0)
            if animate and Library.TweenInfo then
                if comp._tween then
                    pcall(function()
                        comp._tween:Cancel()
                    end)
                end
                local tween = TweenService:Create(fill, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = target })
                comp._tween = tween
                tween:Play()
            else
                fill.Size = target
            end
        end

        local initialRatio = 0
        if opts.Progress then
            initialRatio = tonumber(opts.Progress) or 0
            if initialRatio > 1 then
                initialRatio = initialRatio / 100
            end
        end
        applyRatio(initialRatio, false)

        function comp:Set(title, current, max, rightText)
            if not safe(comp) then
                return
            end
            if title ~= nil then
                local t = str(title)
                if titleLabel.Text ~= t then
                    titleLabel.Text = t
                end
            end
            local hasMax = max ~= nil and tonumber(max) ~= nil and tonumber(max) > 0
            local right
            if rightText ~= nil then
                right = str(rightText)
            elseif hasMax and current ~= nil then
                right = Fmt.Pair(current, max)
            else
                right = "—"
            end
            if rightLabel.Text ~= right then
                rightLabel.Text = right
            end
            local ratio = 0
            if hasMax and current ~= nil then
                ratio = (tonumber(current) or 0) / (tonumber(max) or 1)
            end
            applyRatio(ratio, true)
        end
        function comp:SetVisible(visible)
            if not (comp.Frame and not comp.Destroyed) then
                return
            end
            visible = visible ~= false
            if comp.Frame.Visible ~= visible then
                comp.Frame.Visible = visible
                boxResize(groupbox)
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "ProgressCard", groupbox)
    end

    --// ===================== LISTAS COM POOL =====================
    local function poolList(groupbox, comp, opts, buildRow)
        -- buildRow(index) -> { frame, ... } (frame é filho do frame da lista)
        local rows = {}
        local count = 0
        local lastCount = 0
        local emptyLabel = nil

        function comp._ensure(i)
            local row = rows[i]
            if not row then
                row = buildRow(i)
                rows[i] = row
            end
            return row
        end

        function comp._setEmpty(show)
            if show then
                if not emptyLabel then
                    emptyLabel = track(comp, label(comp.Frame, str(opts.Empty or "—"), SIZE_CAPTION, {
                        ThemeColor = "MutedColor",
                        Size = UDim2.new(1, 0, 0, 18),
                        XAlign = Enum.TextXAlignment.Left,
                    }))
                end
                emptyLabel.Visible = true
            elseif emptyLabel then
                emptyLabel.Visible = false
            end
        end

        function comp._finish(newCount)
            for i = newCount + 1, count do
                local row = rows[i]
                if row and row.frame.Visible then
                    row.frame.Visible = false
                end
            end
            count = newCount
            comp._setEmpty(newCount == 0)
            if newCount ~= lastCount then
                lastCount = newCount
                boxResize(groupbox)
            end
        end
    end

    --// ===================== 4. VALUELIST =====================
    -- Lista variável "Nome ..... Valor" com pool de linhas.
    function kit.ValueList(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = groupbox.Container,
        }))
        frame:SetAttribute("_UIKit", "ValueList")
        comp.Frame = frame
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Vertical,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 0),
            Parent = frame,
        })

        poolList(groupbox, comp, opts, function(i)
            local rowFrame = track(comp, create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 24),
                LayoutOrder = i,
                Parent = frame,
            }))
            rowFrame:SetAttribute("_UIKit", "ListRow")
            local name = track(comp, label(rowFrame, "", SIZE_VALUE, {
                ThemeColor = "MutedColor",
                Size = UDim2.new(0.6, 0, 1, 0),
                XAlign = Enum.TextXAlignment.Left,
            }))
            local value = track(comp, label(rowFrame, "", SIZE_VALUE, {
                FontFace = FONT_MEDIUM,
                ThemeColor = "FontColor",
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.new(1, 0, 0.5, 0),
                Size = UDim2.new(0.38, 0, 1, 0),
                XAlign = Enum.TextXAlignment.Right,
            }))
            local line = track(comp, divider(rowFrame, UDim2.new(0, 0, 1, 0), true))
            return { frame = rowFrame, name = name, value = value, line = line, tone = nil, dim = false, text = nil, valText = nil }
        end)

        function comp:SetItems(items)
            if not safe(comp) then
                return
            end
            items = type(items) == "table" and items or {}
            local n = #items
            for i = 1, n do
                local item = items[i] or {}
                local row = comp._ensure(i)
                local nameText = str(item.Name)
                if item.Tag ~= nil and tostring(item.Tag) ~= "" then
                    nameText = nameText .. "  " .. tostring(item.Tag)
                end
                if row.text ~= nameText then
                    row.text = nameText
                    row.name.Text = nameText
                end
                local valText = str(item.Value)
                if row.valText ~= valText then
                    row.valText = valText
                    row.value.Text = valText
                end
                local c = toneColor(item.Tone, "Gold")
                if row.tone ~= c then
                    row.tone = c
                    direct(row.value, "TextColor3", c)
                end
                local dim = item.Dim == true
                if row.dim ~= dim then
                    row.dim = dim
                    local t = dim and 0.5 or 0
                    row.name.TextTransparency = t
                    row.value.TextTransparency = dim and 0.35 or 0
                    row.line.BackgroundTransparency = dim and 0.6 or 0.2
                end
                local showLine = i < n
                if row.line.Visible ~= showLine then
                    row.line.Visible = showLine
                end
                if not row.frame.Visible then
                    row.frame.Visible = true
                end
            end
            comp._finish(n)
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "ValueList", groupbox)
    end

    --// ===================== 5. CHIPS =====================
    -- Pílulas compactas que quebram linha; largura medida (nunca vaza do groupbox).
    function kit.Chips(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {}, _conns = {}, _groupbox = groupbox }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = groupbox.Container,
        }))
        frame:SetAttribute("_UIKit", "Chips")
        comp.Frame = frame
        -- layout manual por linhas (evita bug do UIListLayout Wraps+AutomaticSize que
        -- desalinhava o chip da ultima linha em -10 px e deixava a altura oscilar)
        local entries = {}
        local count = 0
        local lastItems = {}
        local emptyLabel = nil
        local lastW = -1
        local lastH = -1
        local EMPTY_H = 18
        frame.AutomaticSize = Enum.AutomaticSize.None

        local function render()
            if not safe(comp) then
                return
            end
            local maxW = frame.AbsoluteSize.X
            if maxW <= 1 then
                maxW = math.max(40, containerWidth(groupbox))
            end
            local items = lastItems
            local n = #items
            local x, y = 0, 0
            local totalH = 0
            for i = 1, n do
                if not entries[i] then
                    entries[i] = buildChip(comp, frame, i)
                end
                local plan = planChip(items[i], maxW)
                local w = math.max(1, plan.width)
                if x > 0 and (x + w) > maxW + 0.5 then
                    x = 0
                    y = y + CHIP_H + CHIP_GAP
                end
                local f = entries[i].frame
                if not f.Visible then
                    f.Visible = true
                end
                applyChip(entries[i], plan)
                f.Position = UDim2.fromOffset(x, y)
                x = x + w + CHIP_GAP
                totalH = y + CHIP_H
            end
            for i = n + 1, count do
                local entry = entries[i]
                if entry and entry.frame.Visible then
                    entry.frame.Visible = false
                end
            end
            count = n
            local newH = n > 0 and totalH or EMPTY_H
            if lastH ~= newH then
                lastH = newH
                frame.Size = UDim2.new(1, 0, 0, newH)
                boxResize(groupbox)
            end
            if n == 0 then
                if not emptyLabel then
                    emptyLabel = track(comp, label(frame, str(opts.Empty or "—"), SIZE_CAPTION, {
                        ThemeColor = "MutedColor",
                        Size = UDim2.new(1, 0, 0, EMPTY_H),
                        Position = UDim2.fromOffset(0, 0),
                        XAlign = Enum.TextXAlignment.Left,
                    }))
                end
                emptyLabel.Visible = true
            elseif emptyLabel then
                emptyLabel.Visible = false
            end
        end

        function comp:SetItems(items)
            if not safe(comp) then
                return
            end
            lastItems = type(items) == "table" and items or {}
            render()
        end

        connect(comp, frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            if not safe(comp) then
                return
            end
            local w = frame.AbsoluteSize.X
            if math.abs(w - lastW) > 0.5 then
                lastW = w
                render()
            end
        end))

        if type(opts.Items) == "table" then
            comp:SetItems(opts.Items)
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "Chips", groupbox)
    end

    --// ===================== 6. BADGE =====================
    -- Pílula única de estado; largura medida e limitada à largura do groupbox.
    function kit.Badge(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {}, _conns = {}, _groupbox = groupbox }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            Size = UDim2.new(0, 0, 0, CHIP_H),
            Parent = groupbox.Container,
        }, { BackgroundColor3 = "ControlColor" }))
        frame:SetAttribute("_UIKit", "Badge")
        comp.Frame = frame
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = frame })
        local stroke = track(comp, create("UIStroke", { Thickness = 1, Parent = frame }, { Color = "OutlineColor" }))
        local text = track(comp, label(frame, "", SIZE_CHIP, {
            FontFace = FONT_MEDIUM,
            ThemeColor = "FontColor",
            Position = UDim2.fromOffset(9, 0),
            Size = UDim2.new(1, -18, 1, 0),
            XAlign = Enum.TextXAlignment.Center,
        }))

        local lastTone = nil
        local lastText = nil
        local lastParentW = -1

        local function applyTone(tone)
            local key = tone
            if key == nil then
                key = "Neutral"
            end
            if lastTone == key then
                return
            end
            lastTone = key
            local isName = typeof(key) == "string" and (key == "Neutral" or key == "Muted")
            if isName then
                direct(text, "TextColor3", key == "Muted" and S.MutedColor or S.FontColor)
                direct(stroke, "Color", S.OutlineColor)
                stroke.Transparency = 0
            elseif typeof(key) == "Color3" then
                direct(text, "TextColor3", key)
                direct(stroke, "Color", key)
                stroke.Transparency = 0.45
            else
                direct(text, "TextColor3", S.FontColor)
                direct(stroke, "Color", S.OutlineColor)
                stroke.Transparency = 0
            end
        end

        local function render(t)
            if not safe(comp) then
                return
            end
            local s = str(t)
            if lastText ~= s then
                lastText = s
                text.Text = s
            end
            local parentW = frame.Parent and frame.Parent.AbsoluteSize.X or 0
            if parentW <= 1 then
                parentW = containerWidth(groupbox)
            end
            local maxW = math.max(40, parentW)
            local w = math.ceil(math.min(18 + textWidth(s, FONT_MEDIUM, SIZE_CHIP), maxW))
            if frame.Size.X.Offset ~= w then
                frame.Size = UDim2.new(0, w, 0, CHIP_H)
            end
        end

        applyTone(opts.Tone)
        render(opts.Text)

        local hostBox = groupbox.Container
        if hostBox then
            connect(comp, hostBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
                if not safe(comp) then
                    return
                end
                local parentW = hostBox.AbsoluteSize.X
                if parentW > 1 and math.abs(parentW - lastParentW) > 0.5 then
                    lastParentW = parentW
                    render(lastText)
                end
            end))
        end

        function comp:Set(value, tone)
            if not (comp.Frame and not comp.Destroyed) then
                return
            end
            if tone ~= nil then
                applyTone(tone)
            end
            render(value)
        end
        function comp:SetVisible(visible)
            if not (comp.Frame and not comp.Destroyed) then
                return
            end
            visible = visible ~= false
            if comp.Frame.Visible ~= visible then
                comp.Frame.Visible = visible
                boxResize(groupbox)
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "Badge", groupbox)
    end

    --// ===================== 7. CAPTION =====================
    function kit.Caption(groupbox, text)
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24),
            Parent = groupbox.Container,
        }))
        frame:SetAttribute("_UIKit", "Caption")
        comp.Frame = frame
        -- sem divisor no topo: evita barra dupla quando o Caption segue uma Row
        -- (a Row ja desenha o divisor dela) e barra acima do primeiro Caption
        local textLabel = track(comp, label(frame, str(text), SIZE_CAPTION, {
            ThemeColor = "MutedColor",
            Position = UDim2.fromOffset(0, 8),
            Size = UDim2.new(1, 0, 0, 14),
            XAlign = Enum.TextXAlignment.Left,
        }))

        function comp:Set(newText)
            if not safe(comp) then
                return
            end
            local t = str(newText)
            if textLabel.Text ~= t then
                textLabel.Text = t
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "Caption", groupbox)
    end

    --// ===================== 8. FOOTER =====================
    -- Linha com divisor acima, itens {Icon, Text} de 12 px; larguras medidas (truncam se faltar espaço).
    function kit.Footer(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {}, _conns = {}, _groupbox = groupbox }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = groupbox.Container,
        }))
        frame:SetAttribute("_UIKit", "Footer")
        comp.Frame = frame
        track(comp, divider(frame, UDim2.new(0, 0, 0, 0), true))
        local holder = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 7),
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 16),
            Parent = frame,
        }))
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Wraps = true,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 10),
            Parent = holder,
        })

        local ICON = 14
        local ICON_GAP = 4
        local entries = {}
        local lastHolderW = -1

        local function renderItem(entry)
            local s = str(entry.textValue)
            if entry.textLabel.Text ~= s then
                entry.textLabel.Text = s
            end
            local ownerW = holder.AbsoluteSize.X
            if ownerW <= 1 then
                ownerW = containerWidth(groupbox)
            end
            -- desconta o padding do UIListLayout (10) para a linha quebrada não vazar
            local maxW = math.max((ownerW > 1 and math.floor(ownerW) or 200) - 10, 40)
            local iconW = entry.iconGui and (ICON + ICON_GAP) or 0
            local tw = textWidth(s, FONT_MEDIUM, SIZE_FOOTER)
            if iconW + tw > maxW then
                tw = math.max(maxW - iconW, 8)
            end
            local total = math.min(iconW + tw, maxW)
            if math.abs(entry.frame.Size.X.Offset - total) > 0.5 then
                entry.frame.Size = UDim2.new(0, math.ceil(total), 0, 16)
            end
            if math.abs(entry.textLabel.Size.X.Offset - tw) > 0.5 then
                entry.textLabel.Size = UDim2.new(0, math.ceil(tw), 1, 0)
            end
        end

        for i, item in ipairs(opts.Items or {}) do
            item = type(item) == "table" and item or {}
            local itemFrame = track(comp, create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(0, 0, 0, 16),
                LayoutOrder = i,
                Parent = holder,
            }))
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, ICON_GAP),
                Parent = itemFrame,
            })
            local iconGui = icon(itemFrame, item.Icon, ICON, "MutedColor", 1)
            if iconGui then
                track(comp, iconGui)
            end
            local textLabel = track(comp, label(itemFrame, "", SIZE_FOOTER, {
                ThemeColor = "MutedColor",
                Size = UDim2.new(0, 0, 1, 0),
                LayoutOrder = 2,
            }))
            entries[i] = {
                frame = itemFrame,
                textLabel = textLabel,
                iconGui = iconGui,
                textValue = item.Text,
            }
            renderItem(entries[i])
        end

        connect(comp, holder:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
            if not safe(comp) then
                return
            end
            local w = holder.AbsoluteSize.X
            if math.abs(w - lastHolderW) > 0.5 then
                lastHolderW = w
                for i = 1, #entries do
                    renderItem(entries[i])
                end
            end
        end))

        function comp:Set(index, newText)
            if not safe(comp) then
                return
            end
            local entry = entries[index]
            if not entry then
                return
            end
            if entry.textValue ~= newText then
                entry.textValue = newText
                renderItem(entry)
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp, "Footer", groupbox)
    end

    --// ===================== 9. BUTTONROW =====================
    -- Botões irmãos de larguras iguais (usa sub-botões nativos da Library).
    function kit.ButtonRow(groupbox, buttons)
        buttons = type(buttons) == "table" and buttons or {}
        local comp = { _nodes = {} }
        local main = nil
        local frames = {}

        if type(groupbox.AddButton) == "function" then
            local first = buttons[1] or {}
            main = groupbox:AddButton({
                Text = str(first.Text),
                Func = type(first.Func) == "function" and first.Func or function() end,
                Icon = first.Icon,
            })
            -- botão nativo da Library: o Audit não entra nos internos dele
            if main and main.Base then
                pcall(function()
                    main.Base:SetAttribute("_UIKitNative", true)
                end)
            end
            for i = 2, #buttons do
                local b = buttons[i] or {}
                if main and type(main.AddButton) == "function" then
                    main:AddButton({
                        Text = str(b.Text),
                        Func = type(b.Func) == "function" and b.Func or function() end,
                        Icon = b.Icon,
                    })
                end
            end
        else
            -- fallback: TextButtons próprios no mesmo estilo
            local frame = track(comp, create("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 25),
                Parent = groupbox.Container,
            }))
            comp.Frame = frame
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                HorizontalFlex = Enum.UIFlexAlignment.Fill,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 6),
                Parent = frame,
            })
            for i, b in ipairs(buttons) do
                local btn = create("TextButton", {
                    AutoButtonColor = false,
                    BorderSizePixel = 0,
                    BackgroundTransparency = 0,
                    LayoutOrder = i,
                    FontFace = FONT_MEDIUM,
                    Size = UDim2.new(1 / math.max(#buttons, 1), 0, 1, 0),
                    Text = str(b.Text),
                    TextSize = 13,
                    Parent = frame,
                }, { BackgroundColor3 = "MainColor", TextColor3 = "FontColor" })
                create("UICorner", { CornerRadius = UDim.new(0, RADIUS_ROW), Parent = btn })
                create("UIStroke", { Thickness = 1, Parent = btn }, { Color = "OutlineColor" })
                btn.MouseButton1Click:Connect(function()
                    if type(b.Func) == "function" then
                        pcall(b.Func)
                    end
                end)
            end
        end

        makeBaseDestroy(comp)
        comp.Frame = comp.Frame or (main and main.Base)

        function comp:Destroy()
            if comp.BaseDestroyed then
                return
            end
            if main then
                pcall(function()
                    main:Destroy()
                end)
            end
            comp:_baseDestroy()
        end
        return registerComponent(comp, "ButtonRow", groupbox)
    end

    --// ===================== GROUPBOX PADRÃO (Controles x Status) =====================
    -- Regra de ouro:
    --   UI:ControlBox(tab, side, title, icon) -> groupbox de CONTROLES (só nativos + ButtonRow)
    --   UI:StatusBox(tab, side, title, icon)  -> groupbox de STATUS (só componentes do kit, leitura)
    -- side: "Left" | "Right" (padrão: Controls = Left, Status = Right)
    -- title padrão: "Controls" / "Status"; icon padrão: "sliders-horizontal" / "activity"
    -- O Container recebe o atributo _uiRole ("Controls" | "Status") para auditoria/varredura.
    local function addRoleBox(tab, side, title, icon, role)
        assert(
            type(tab) == "table"
                and (type(tab.AddLeftGroupbox) == "function" or type(tab.AddRightGroupbox) == "function"),
            "FrutuosoUIKit: tab inválida (passe a Tab retornada por Window:AddTab)"
        )
        local s = tostring(side or (role == "Status" and "Right" or "Left")):lower()
        local isLeft = (s == "left" or s == "1")
        local defaultTitle = role == "Status" and "Status" or "Controls"
        local defaultIcon = role == "Status" and "activity" or "sliders-horizontal"
        local name = (title ~= nil and tostring(title) ~= "") and tostring(title) or defaultTitle
        local ico = (icon ~= nil and tostring(icon) ~= "") and tostring(icon) or defaultIcon
        local box
        if isLeft then
            box = tab:AddLeftGroupbox(name, ico)
        else
            box = tab:AddRightGroupbox(name, ico)
        end
        if box then
            box._uiRole = role
            if box.Container then
                pcall(function()
                    box.Container:SetAttribute("_uiRole", role)
                end)
            end
            if box.Holder then
                pcall(function()
                    box.Holder:SetAttribute("_uiRole", role)
                end)
            end
        end
        return box
    end

    function kit:StatusBox(tab, side, title, icon)
        return addRoleBox(tab, side, title, icon, "Status")
    end

    function kit:ControlBox(tab, side, title, icon)
        return addRoleBox(tab, side, title, icon, "Controls")
    end

    --// ===================== KIT =====================
    -- audita só as árvores criadas pelo kit
    local function chainVisible(inst)
        local node = inst
        local steps = 0
        while node and node:IsA("GuiObject") and steps < 32 do
            if node.Visible == false then
                return false
            end
            node = node.Parent
            steps += 1
        end
        local gui = inst:FindFirstAncestorWhichIsA("LayerCollector")
        if gui and gui.Enabled == false then
            return false
        end
        return true
    end

    function kit:Audit()
        local found = {}
        for _, comp in ipairs(self._components) do
            -- aba escondida não conta: geometria de aba invisível fica desatualizada
            if comp and not comp.Destroyed and comp.Frame and comp.Frame.Parent ~= nil and chainVisible(comp.Frame) then
                local label = comp._kind or "Component"
                local issues = UIKit.Audit(comp.Frame)
                for _, issue in ipairs(issues) do
                    issue.path = label .. " :: " .. issue.path
                    found[#found + 1] = issue
                end
                local gb = comp._groupbox
                if gb and gb.Container then
                    local fw = comp.Frame.AbsoluteSize.X
                    local cw = gb.Container.AbsoluteSize.X
                    if cw > 0.5 and fw > cw + 2 then
                        found[#found + 1] = {
                            instance = comp.Frame,
                            path = label .. " :: Frame",
                            name = comp.Frame.Name,
                            class = comp.Frame.ClassName,
                            reason = string.format("componente (%.0f) mais largo que o groupbox (%.0f)", fw, cw),
                        }
                    end
                end
            end
        end
        table.sort(found, function(a, b)
            return a.path < b.path
        end)
        return found
    end

    function kit:Destroy()
        for i = #self._components, 1, -1 do
            local comp = self._components[i]
            if comp and comp.Destroy then
                pcall(comp.Destroy, comp)
            end
        end
        table.clear(self._components)
    end

    -- Integra com o Unload da Library (roda antes de destruir as abas)
    if type(Library.OnUnload) == "function" then
        Library:OnUnload(function()
            pcall(function()
                kit:Destroy()
            end)
        end)
    end

    return kit
end

--// ===================== AUDIT (automático de layout) =====================
-- UIKit.Audit(root) percorre os descendentes de root e devolve uma lista de
-- { instance, path, name, class, reason }. Não altera nada.
local function instancePath(root, inst)
    local parts = {}
    local node = inst
    local guard = 0
    while node and node ~= root and guard < 64 do
        table.insert(parts, 1, node.Name)
        node = node.Parent
        guard += 1
    end
    return table.concat(parts, "/")
end

function UIKit.Audit(root)
    local issues = {}
    if typeof(root) ~= "Instance" then
        return issues
    end
    local function add(inst, reason)
        issues[#issues + 1] = {
            instance = inst,
            path = instancePath(root, inst),
            name = inst.Name,
            class = inst.ClassName,
            reason = reason,
        }
    end

    local desc = root:GetDescendants()
    local siblings = {}

    local function inNativeSubtree(inst)
        local node = inst
        local steps = 0
        while node and steps < 32 do
            if node:GetAttribute("_UIKitNative") == true then
                return true
            end
            if node == root then
                break
            end
            node = node.Parent
            steps += 1
        end
        return false
    end

    -- visível de verdade (aba escondida ou ancestral com Visible=false não conta)
    local function shown(inst)
        local node = inst
        local steps = 0
        while node and node ~= root and steps < 32 do
            if node.Visible == false then
                return false
            end
            node = node.Parent
            steps += 1
        end
        return inst.Visible ~= false
    end

    for _, inst in ipairs(desc) do
        if inst:IsA("GuiObject") and not inNativeSubtree(inst) then
            local visible = shown(inst)
            local pos, size = inst.AbsolutePosition, inst.AbsoluteSize
            local parent = inst.Parent

            -- 1. Frame visível com tamanho zero/negativo
            if visible and inst:IsA("Frame") and inst:GetAttribute("_UIKitDecor") ~= true and (size.X <= 0.5 or size.Y <= 0.5) then
                add(inst, string.format("Frame visivel com tamanho zero/negativo (%.1fx%.1f)", size.X, size.Y))
            end

            -- 2. Texto maior que a caixa sem TextTruncate
            if inst:IsA("TextLabel") and visible and inst.Text ~= "" and inst.TextTransparency < 0.99 then
                local tb = inst.TextBounds
                if (tb.X > size.X + 1 or tb.Y > size.Y + 1) and inst.TextTruncate == Enum.TextTruncate.None and not inst.TextWrapped then
                    add(inst, string.format("texto maior que a caixa (%.0fx%.0f > %.0fx%.0f) sem TextTruncate", tb.X, tb.Y, size.X, size.Y))
                end
            end

            -- 3. Filho fora dos limites do pai (ScrollingFrame rola de propósito, é pulado)
            if visible and parent and parent:IsA("GuiObject") and not parent:IsA("ScrollingFrame") then
                local pp, ps = parent.AbsolutePosition, parent.AbsoluteSize
                if ps.X > 0.5 and ps.Y > 0.5 then
                    local tol = 1.5
                    if pos.X < pp.X - tol or pos.Y < pp.Y - tol or pos.X + size.X > pp.X + ps.X + tol or pos.Y + size.Y > pp.Y + ps.Y + tol then
                        add(inst, string.format(
                            "fora dos limites do pai '%s' (%.0f,%.0f %.0fx%.0f vs %.0f,%.0f %.0fx%.0f)",
                            parent.Name, pos.X, pos.Y, size.X, size.Y, pp.X, pp.Y, ps.X, ps.Y
                        ))
                    end
                end
            end

            -- candidatos a checagem entre irmãos (ignora divisores/fundos decorativos e coisas minúsculas)
            if visible and size.X > 2 and size.Y > 2 and inst:GetAttribute("_UIKitDecor") ~= true and parent then
                if not siblings[parent] then
                    siblings[parent] = {}
                end
                table.insert(siblings[parent], inst)
            end
        end
    end

    -- 4. Irmãos visíveis sobrepostos + 5. linhas da mesma lista com alturas diferentes
    for parent, kids in pairs(siblings) do
        if #kids > 1 then
            for i = 1, #kids - 1 do
                local a = kids[i]
                local ap, as = a.AbsolutePosition, a.AbsoluteSize
                local ax1, ay1, ax2, ay2 = ap.X, ap.Y, ap.X + as.X, ap.Y + as.Y
                for j = i + 1, #kids do
                    local b = kids[j]
                    local bp, bs = b.AbsolutePosition, b.AbsoluteSize
                    local bx1, by1, bx2, by2 = bp.X, bp.Y, bp.X + bs.X, bp.Y + bs.Y
                    local ox = math.min(ax2, bx2) - math.max(ax1, bx1)
                    local oy = math.min(ay2, by2) - math.max(ay1, by1)
                    if ox > 2 and oy > 2 then
                        add(b, string.format("sobreposto a '%s' (%s) em %.0fx%.0f px", a.Name, a.ClassName, ox, oy))
                    end
                end
            end
        end

        local rows, heights, heightList = 0, {}, {}
        for _, kid in ipairs(kids) do
            if kid:GetAttribute("_UIKit") == "ListRow" then
                rows += 1
                local h = math.floor(kid.AbsoluteSize.Y + 0.5)
                if not heights[h] then
                    heights[h] = true
                    table.insert(heightList, h)
                end
            end
        end
        if rows > 1 and #heightList > 1 then
            add(parent, string.format("linhas da mesma lista com alturas diferentes: %s", table.concat(heightList, ", ")))
        end
    end

    -- 6. Conteúdo maior que o groupbox sem resize nem scroll
    for _, inst in ipairs(desc) do
        if inst:IsA("ScrollingFrame") and inst.Visible and inst.AbsoluteSize.Y > 0.5 then
            local layout = inst:FindFirstChildOfClass("UIListLayout")
            if layout then
                local contentH = layout.AbsoluteContentSize.Y
                local canvasH = inst.CanvasSize.Y.Offset
                if contentH > inst.AbsoluteSize.Y + 2 and not inst.ScrollingEnabled and canvasH < contentH - 2 then
                    add(inst, string.format("conteudo (%.0f) maior que o groupbox (%.0f) sem resize/scroll", contentH, inst.AbsoluteSize.Y))
                end
            end
        end
    end

    return issues
end

return UIKit
