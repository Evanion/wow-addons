-- The line chart of the Damage tab (board "Damage"): straight lines over a plain number axis, an upright mark for the
-- player, and on it a dot in the colour of each line.
--
--   linechart { w, h, x = { from, to, step }, y = { from, to, step }, lines, mark? }
--     lines = { { color = token or hex, points = { { x, y }, ... }, dot? = y at the mark } }
--     mark = { x, label }: the player's upright line, its label above it, and the lines' dots on it
local _, ns = ...

local Layout, Kit = ns.Layout, ns.Kit

local LEFT, RIGHT, TOP, BOTTOM = 16, 46, 24, 22 -- room for the labels around the plot
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- the game's round mask

-- the n-th region of a kind, made when first needed; release() hides what a redraw leaves over
local function region(f, kind, make)
  local pool = f.pools[kind]
  pool.used = pool.used + 1
  local r = pool[pool.used]
  if not r then
    r = make()
    pool[pool.used] = r
  end
  r:Show()
  return r
end

local function line(f, x1, y1, x2, y2, color, thickness, kind)
  local l = region(f, kind, function()
    return f:CreateLine(nil, kind == "grid" and "BORDER" or "ARTWORK")
  end)
  l:SetThickness(thickness)
  Kit.Fill(l, color)
  l:SetStartPoint("BOTTOMLEFT", f, x1, y1)
  l:SetEndPoint("BOTTOMLEFT", f, x2, y2)
end

local function label(f, text, color, point, x, y)
  local fs = region(f, "label", function()
    return Kit.Text(f, { size = 11 })
  end)
  fs:ClearAllPoints()
  fs:SetPoint(point, f, "BOTTOMLEFT", x, y)
  Kit.SetColor(fs, color)
  fs:SetText(text)
end

local function dot(f, x, y, size, color, layer)
  local t = region(f, "dot" .. layer, function()
    local tex = f:CreateTexture(nil, "OVERLAY", nil, layer)
    local mask = f:CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
    return tex
  end)
  t:ClearAllPoints()
  t:SetSize(size, size)
  t:SetPoint("CENTER", f, "BOTTOMLEFT", x, y)
  Kit.Fill(t, color)
end

Layout.Register("linechart", {
  props = { w = "number", h = "number", x = "table", y = "table", lines = "table", mark = "table?" },
  create = function(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.pools = {}
    for _, kind in ipairs({ "grid", "line", "mark", "label", "dot1", "dot2" }) do
      f.pools[kind] = { used = 0 }
    end
    return f
  end,
  update = function(f, p)
    for _, pool in pairs(f.pools) do
      for _, r in ipairs(pool) do
        r:Hide()
      end
      pool.used = 0
    end
    local function sx(v)
      return LEFT + (v - p.x[1]) / (p.x[2] - p.x[1]) * (p.w - LEFT - RIGHT)
    end
    local function sy(v)
      return BOTTOM + (v - p.y[1]) / (p.y[2] - p.y[1]) * (p.h - TOP - BOTTOM)
    end
    for v = p.y[1], p.y[2], p.y[3] do
      line(f, LEFT, sy(v), p.w - RIGHT, sy(v), "line", 1, "grid")
      label(f, tostring(v), "dim", "LEFT", p.w - RIGHT + 6, sy(v))
    end
    for v = math.ceil(p.x[1] / p.x[3]) * p.x[3], p.x[2], p.x[3] do
      label(f, tostring(v), "dim", "BOTTOM", sx(v), 4)
    end
    local at = p.mark and sx(p.mark.x)
    if at then
      line(f, at, BOTTOM, at, p.h - TOP, "heading", 1, "mark")
      label(f, p.mark.label, "heading", "BOTTOM", math.min(math.max(at, 40), p.w - 40), p.h - TOP + 4)
    end
    for _, l in ipairs(p.lines) do
      for i = 2, #l.points do
        local a, b = l.points[i - 1], l.points[i]
        line(f, sx(a[1]), sy(a[2]), sx(b[1]), sy(b[2]), l.color, 2, "line")
      end
    end
    for _, l in ipairs(p.lines) do
      if at and l.dot then
        dot(f, at, sy(l.dot), 13, "panel", 1) -- a rim, so dots that overlap stay apart
        dot(f, at, sy(l.dot), 9, l.color, 2)
      end
    end
  end,
  size = function(_, p)
    return p.w, p.h
  end,
})
