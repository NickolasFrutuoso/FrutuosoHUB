-- Dump da árvore de UI (mesmo formato para comparar Loader vs OUROBOROS)
return function(sgName, outPath, rootRef)
  local function hex(c)
    if typeof(c) ~= "Color3" then return "?" end
    return string.format("%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
  end
  local function fnum(n) return (string.format("%.2f", n):gsub("%.?0+$", ""):gsub("%.$", "")) end
  local function udim2(u) return fnum(u.X.Scale) .. "," .. fnum(u.X.Offset) .. "," .. fnum(u.Y.Scale) .. "," .. fnum(u.Y.Offset) end
  local sg
  local root = gethui() or game:GetService("CoreGui")
  for _, c in ipairs(root:GetChildren()) do
    if c:IsA("ScreenGui") and c.Name == sgName then sg = c end
  end
  if not sg then return "no ScreenGui " .. tostring(sgName) end
  local lines = {}
  local function walk(inst, depth)
    local parts = { string.rep("  ", depth) .. inst.ClassName .. ":" .. inst.Name }
    if inst:IsA("GuiObject") then
      if inst.Visible == false then table.insert(parts, "Visible=false") end
      local ap = inst.AbsolutePosition
      local as = inst.AbsoluteSize
      table.insert(parts, string.format("abs=(%s,%s) size=(%s,%s)", fnum(ap.X), fnum(ap.Y), fnum(as.X), fnum(as.Y)))
      table.insert(parts, "pos=[" .. udim2(inst.Position) .. "] size=[" .. udim2(inst.Size) .. "]")
      if inst.AnchorPoint.X ~= 0 or inst.AnchorPoint.Y ~= 0 then table.insert(parts, "anchor=(" .. fnum(inst.AnchorPoint.X) .. "," .. fnum(inst.AnchorPoint.Y) .. ")") end
      if inst.ZIndex ~= 1 then table.insert(parts, "z=" .. inst.ZIndex) end
      if inst.LayoutOrder ~= 0 then table.insert(parts, "lo=" .. inst.LayoutOrder) end
      if inst.BackgroundTransparency < 1 then
        table.insert(parts, "bg=#" .. hex(inst.BackgroundColor3) .. "@" .. fnum(1 - inst.BackgroundTransparency))
      end
      if inst.BorderSizePixel ~= 1 then table.insert(parts, "bsp=" .. inst.BorderSizePixel) end
      if inst.ClipsDescendants then table.insert(parts, "clips") end
      if inst.AutomaticSize ~= Enum.AutomaticSize.None then table.insert(parts, "auto=" .. inst.AutomaticSize.Name) end
    end
    if inst:IsA("CanvasGroup") then table.insert(parts, "groupT=" .. fnum(inst.GroupTransparency)) end
    if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
      if inst.Text and #inst.Text > 0 then table.insert(parts, "text=" .. string.format("%q", inst.Text)) end
      table.insert(parts, "tsize=" .. inst.TextSize)
      local ff = inst.FontFace
      local fam = ff.Family
      fam = fam:match("[^/]+$") or fam
      table.insert(parts, "font=" .. fam .. "/" .. ff.Weight.Name .. "/" .. ff.Style.Name)
      table.insert(parts, "tcolor=#" .. hex(inst.TextColor3) .. "@" .. fnum(1 - inst.TextTransparency))
      if inst.TextXAlignment ~= Enum.TextXAlignment.Center then table.insert(parts, "tx=" .. inst.TextXAlignment.Name) end
      if inst.TextYAlignment ~= Enum.TextYAlignment.Center then table.insert(parts, "ty=" .. inst.TextYAlignment.Name) end
      if inst.RichText then table.insert(parts, "rich") end
      if inst:IsA("TextBox") then
        table.insert(parts, "ph=" .. string.format("%q", inst.PlaceholderText))
        if inst.ClearTextOnFocus == false then table.insert(parts, "keepText") end
      end
    end
    if inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
      local img = inst.Image
      if img and #img > 0 then table.insert(parts, "img=" .. img) end
      table.insert(parts, "imgT=" .. fnum(inst.ImageTransparency))
      if inst.ImageColor3 ~= Color3.fromRGB(255, 255, 255) then table.insert(parts, "imgC=#" .. hex(inst.ImageColor3)) end
      if inst.ScaleType ~= Enum.ScaleType.Stretch then table.insert(parts, "scale=" .. inst.ScaleType.Name) end
      if inst.ImageRectSize.X > 0 or inst.ImageRectSize.Y > 0 then
        table.insert(parts, "rectOff=(" .. inst.ImageRectOffset.X .. "," .. inst.ImageRectOffset.Y .. ") rectSz=(" .. inst.ImageRectSize.X .. "," .. inst.ImageRectSize.Y .. ")")
      end
      if inst:IsA("ImageButton") then table.insert(parts, "autoBtn=" .. tostring(inst.AutoButtonColor)) end
    end
    for _, ch in ipairs(inst:GetChildren()) do
      local cn = ch.ClassName
      if cn == "UIStroke" then
        table.insert(parts, "STROKE#" .. hex(ch.Color) .. "@T" .. fnum(ch.Transparency) .. " th=" .. fnum(ch.Thickness) .. " " .. ch.ApplyStrokeMode.Name .. (ch.Enabled and "" or " DISABLED"))
      elseif cn == "UICorner" then
        table.insert(parts, "CORNER " .. tostring(ch.CornerRadius))
      elseif cn == "UIPadding" then
        table.insert(parts, "PAD T" .. fnum(ch.PaddingTop.Offset) .. " R" .. fnum(ch.PaddingRight.Offset) .. " B" .. fnum(ch.PaddingBottom.Offset) .. " L" .. fnum(ch.PaddingLeft.Offset))
      elseif cn == "UIListLayout" then
        local gap = ch.Padding.Offset + ch.Padding.Scale
        table.insert(parts, "LIST " .. ch.FillDirection.Name .. " gap=" .. fnum(gap) .. " h=" .. ch.HorizontalAlignment.Name .. " v=" .. ch.VerticalAlignment.Name)
      elseif cn == "UIGradient" then
        local tk, ck = {}, {}
        for _, k in ipairs(ch.Transparency.Keypoints) do table.insert(tk, fnum(k.Time) .. ":" .. fnum(k.Value)) end
        for _, k in ipairs(ch.Color.Keypoints) do table.insert(ck, fnum(k.Time) .. ":#" .. hex(k.Value)) end
        table.insert(parts, "GRAD rot=" .. fnum(ch.Rotation) .. " T[" .. table.concat(tk, ",") .. "] C[" .. table.concat(ck, ",") .. "]" .. (ch.Enabled and "" or " DISABLED"))
      elseif cn == "UIScale" then
        table.insert(parts, "UISCALE " .. fnum(ch.Scale))
      elseif cn == "UIAspectRatioConstraint" then
        table.insert(parts, "ASPECT " .. fnum(ch.AspectRatio))
      elseif cn == "UIGridLayout" then
        table.insert(parts, "GRID cell=" .. udim2(ch.CellSize) .. " pad=" .. udim2(ch.CellPadding))
      end
    end
    if inst:IsA("ScrollingFrame") then
      table.insert(parts, "canvas=" .. udim2(inst.CanvasSize) .. " scrollbar=" .. inst.ScrollBarThickness .. " autoCanvas=" .. inst.AutomaticCanvasSize.Name)
    end
    table.insert(lines, table.concat(parts, " | "))
    for _, ch in ipairs(inst:GetChildren()) do
      if ch:IsA("GuiObject") then walk(ch, depth + 1) end
    end
  end
  walk(sg, 0)
  local txt = table.concat(lines, "\n")
  local ok, werr = pcall(writefile, outPath, txt)
  return "lines=" .. #lines .. " chars=#" .. #txt .. " write=" .. tostring(ok) .. " " .. tostring(werr)
end
