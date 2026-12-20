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

UIKit.Version = "1.0"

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
    return tostring(v)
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
        return create("Frame", {
            BackgroundTransparency = theme and 0.2 or 0,
            BorderSizePixel = 0,
            Position = position,
            Size = UDim2.new(1, 0, 0, 1),
            Parent = parent,
        }, { BackgroundColor3 = "OutlineColor" })
    end

    -- instância que precisa sair do Registry ao destruir
    local function track(comp, inst)
        comp._nodes[#comp._nodes + 1] = inst
        return inst
    end

    local function safe(comp)
        return not comp.Destroyed and comp.Frame ~= nil and comp.Frame.Parent ~= nil
    end

    local function registerComponent(comp)
        comp._nodes = comp._nodes or {}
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

    --// ===================== 1. ROW =====================
    -- Linha "Rótulo ........ Valor" com divisor fino embaixo.
    function kit.Row(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 28),
            Parent = groupbox.Container,
        }))
        comp.Frame = frame

        local nameLabel = track(comp, label(frame, str(opts.Label), SIZE_VALUE, {
            ThemeColor = "MutedColor",
            Size = UDim2.new(0.55, 0, 1, 0),
            XAlign = Enum.TextXAlignment.Left,
        }))
        local valueLabel = track(comp, label(frame, str(opts.Value), SIZE_VALUE, {
            FontFace = FONT_MEDIUM,
            ThemeColor = "FontColor",
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, 0, 0.5, 0),
            Size = UDim2.new(0.44, 0, 1, 0),
            XAlign = Enum.TextXAlignment.Right,
        }))
        local line = track(comp, divider(frame, UDim2.new(0, 0, 1, -1), true))
        line.Visible = not opts.Last

        local lastTone = nil
        local function applyTone(tone)
            local c = toneColor(tone, "Neutral")
            if c ~= lastTone then
                lastTone = c
                direct(valueLabel, "TextColor3", c)
            end
        end
        if opts.Tone ~= nil then
            applyTone(opts.Tone)
        end

        function comp:SetValue(text, tone)
            if not safe(comp) then
                return
            end
            local t = str(text)
            if valueLabel.Text ~= t then
                valueLabel.Text = t
            end
            if tone ~= nil then
                applyTone(tone)
            end
        end
        function comp:SetLabel(text)
            if not safe(comp) then
                return
            end
            local t = str(text)
            if nameLabel.Text ~= t then
                nameLabel.Text = t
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
        comp.Frame = frame

        return registerComponent(comp)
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
        return registerComponent(comp)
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
        comp.Frame = frame
        create("UICorner", { CornerRadius = UDim.new(0, RADIUS_CARD), Parent = frame })
        create("UIStroke", { Thickness = 1, Parent = frame }, { Color = "OutlineColor" })

        local titleLabel = track(comp, label(frame, str(opts.Title), SIZE_TITLE, {
            FontFace = FONT_BOLD,
            ThemeColor = "FontColor",
            Position = UDim2.fromOffset(10, 8),
            Size = UDim2.new(1, -108, 0, 18),
            XAlign = Enum.TextXAlignment.Left,
        }))
        local rightLabel = track(comp, label(frame, str(opts.Right), SIZE_FOOTER, {
            ThemeColor = "MutedColor",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -10, 9, 0),
            Size = UDim2.new(0, 80, 0, 16),
            AutomaticSize = Enum.AutomaticSize.X,
            XAlign = Enum.TextXAlignment.Right,
        }))
        local trackBar = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Position = UDim2.fromOffset(10, 32),
            Size = UDim2.new(1, -20, 0, 6),
            Parent = frame,
        }, { BackgroundColor3 = "MainColor" }))
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = trackBar })
        local fill = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            BorderSizePixel = 0,
            Size = UDim2.new(0, 0, 1, 0),
            Parent = trackBar,
        }, { BackgroundColor3 = "AccentColor" }))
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
        return registerComponent(comp)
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
            local name = track(comp, label(rowFrame, "", SIZE_VALUE, {
                ThemeColor = "MutedColor",
                Size = UDim2.new(0.62, 0, 1, 0),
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
        return registerComponent(comp)
    end

    --// ===================== 5. CHIPS =====================
    -- Pílulas compactas que quebram linha (UIListLayout com Wraps).
    function kit.Chips(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = groupbox.Container,
        }))
        comp.Frame = frame
        create("UIListLayout", {
            FillDirection = Enum.FillDirection.Horizontal,
            HorizontalAlignment = Enum.HorizontalAlignment.Left,
            VerticalAlignment = Enum.VerticalAlignment.Center,
            Wraps = true,
            SortOrder = Enum.SortOrder.LayoutOrder,
            Padding = UDim.new(0, 6),
            Parent = frame,
        })

        poolList(groupbox, comp, opts, function(i)
            local chip = track(comp, create("Frame", {
                BackgroundTransparency = 0,
                AutomaticSize = Enum.AutomaticSize.X,
                Size = UDim2.new(0, 0, 0, 22),
                LayoutOrder = i,
                Parent = frame,
            }, { BackgroundColor3 = "ControlColor" }))
            create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = chip })
            create("UIStroke", { Thickness = 1, Parent = chip }, { Color = "OutlineColor" })
            create("UIPadding", {
                PaddingLeft = UDim.new(0, 8),
                PaddingRight = UDim.new(0, 8),
                PaddingTop = UDim.new(0, 0),
                PaddingBottom = UDim.new(0, 0),
                Parent = chip,
            })
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 5),
                Parent = chip,
            })
            local text = track(comp, label(chip, "", SIZE_CHIP, {
                ThemeColor = "MutedColor",
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                LayoutOrder = 1,
                Truncate = false,
            }))
            local value = track(comp, label(chip, "", SIZE_CHIP, {
                FontFace = FONT_MEDIUM,
                ThemeColor = "FontColor",
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                LayoutOrder = 2,
                Truncate = false,
            }))
            value.Visible = false
            return { frame = chip, text = text, value = value, tone = nil, textCache = nil, valueCache = nil, hasValue = false }
        end)

        function comp:SetItems(items)
            if not safe(comp) then
                return
            end
            items = type(items) == "table" and items or {}
            local n = #items
            for i = 1, n do
                local item = items[i] or {}
                local chip = comp._ensure(i)
                local textText = str(item.Text)
                if chip.textCache ~= textText then
                    chip.textCache = textText
                    chip.text.Text = textText
                end
                local hasValue = item.Value ~= nil and tostring(item.Value) ~= ""
                if chip.hasValue ~= hasValue then
                    chip.hasValue = hasValue
                    chip.value.Visible = hasValue
                end
                if hasValue then
                    local valText = str(item.Value)
                    if chip.valueCache ~= valText then
                        chip.valueCache = valText
                        chip.value.Text = valText
                    end
                    local c = toneColor(item.Tone, "Gold")
                    if chip.tone ~= c then
                        chip.tone = c
                        direct(chip.value, "TextColor3", c)
                    end
                end
                if not chip.frame.Visible then
                    chip.frame.Visible = true
                end
            end
            comp._finish(n)
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp)
    end

    --// ===================== 6. BADGE =====================
    function kit.Badge(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 0,
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.new(0, 0, 0, 22),
            Parent = groupbox.Container,
        }, { BackgroundColor3 = "ControlColor" }))
        comp.Frame = frame
        create("UICorner", { CornerRadius = UDim.new(1, 0), Parent = frame })
        local stroke = track(comp, create("UIStroke", { Thickness = 1, Parent = frame }, { Color = "OutlineColor" }))
        create("UIPadding", {
            PaddingLeft = UDim.new(0, 9),
            PaddingRight = UDim.new(0, 9),
            Parent = frame,
        })
        local text = track(comp, label(frame, str(opts.Text), SIZE_CHIP, {
            FontFace = FONT_MEDIUM,
            ThemeColor = "FontColor",
            Size = UDim2.new(0, 0, 1, 0),
            AutomaticSize = Enum.AutomaticSize.X,
            Truncate = false,
        }))

        local lastTone = nil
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
        applyTone(opts.Tone)

        function comp:Set(value, tone)
            if not (comp.Frame and not comp.Destroyed) then
                return
            end
            local t = str(value)
            if text.Text ~= t then
                text.Text = t
            end
            if tone ~= nil then
                applyTone(tone)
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
        return registerComponent(comp)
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
        comp.Frame = frame
        track(comp, divider(frame, UDim2.new(0, 0, 0, 0), true))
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
        return registerComponent(comp)
    end

    --// ===================== 8. FOOTER =====================
    -- Linha com divisor acima, itens {Icon, Text} de 12 px.
    function kit.Footer(groupbox, opts)
        opts = opts or {}
        local comp = { _nodes = {} }
        makeBaseDestroy(comp)

        local frame = track(comp, create("Frame", {
            BackgroundTransparency = 1,
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, 0, 0, 0),
            Parent = groupbox.Container,
        }))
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
            Padding = UDim.new(0, 6),
            Parent = holder,
        })

        local entries = {}
        for i, item in ipairs(opts.Items or {}) do
            local itemFrame = track(comp, create("Frame", {
                BackgroundTransparency = 1,
                AutomaticSize = Enum.AutomaticSize.X,
                Size = UDim2.new(0, 0, 0, 16),
                LayoutOrder = i,
                Parent = holder,
            }))
            create("UIListLayout", {
                FillDirection = Enum.FillDirection.Horizontal,
                VerticalAlignment = Enum.VerticalAlignment.Center,
                SortOrder = Enum.SortOrder.LayoutOrder,
                Padding = UDim.new(0, 4),
                Parent = itemFrame,
            })
            local iconGui = icon(itemFrame, item.Icon, 14, "MutedColor", 1)
            if iconGui then
                track(comp, iconGui)
            end
            local textLabel = track(comp, label(itemFrame, str(item.Text), SIZE_FOOTER, {
                ThemeColor = "MutedColor",
                Size = UDim2.new(0, 0, 1, 0),
                AutomaticSize = Enum.AutomaticSize.X,
                LayoutOrder = 2,
                Truncate = false,
            }))
            entries[i] = { label = textLabel, cache = str(item.Text), frame = itemFrame }
        end

        function comp:Set(index, newText)
            if not safe(comp) then
                return
            end
            local entry = entries[index]
            if not entry then
                return
            end
            local t = str(newText)
            if entry.cache ~= t then
                entry.cache = t
                entry.label.Text = t
            end
        end
        function comp:Destroy()
            comp:_baseDestroy()
        end
        return registerComponent(comp)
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
        return registerComponent(comp)
    end

    --// ===================== KIT =====================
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

return UIKit
