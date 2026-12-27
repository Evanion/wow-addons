-- What a theme draws with the game's own art: the edge of a window, the frame around an item's icon, a page of
-- parchment. In a theme without them (Modern) each is a flat box. The art is the client's, asked for by name; a client
-- that lacks a piece gets the plain box.
--
--   Kit.Window(frame, portrait, keep, cap)
--                                 a window's ground and edge; portrait: the addon's icon in its corner; keep: it
--                                 stays in the theme it is made in (a preview of it)
--                                 cap = { title, close, moved }: the metal's own strip stands above the window and
--                                 holds the title and a close button; close() and moved() as it is clicked, dragged
--   Kit.Cap()                     how far that strip reaches above such a window now (0 without the metal)
--   Kit.Edge(frame)               that edge, to place what stands on it, and whether it has a portrait
--   Kit.Framed()                  do windows have the metal edge, whose own strip is the title bar?
--   Kit.TitleHeight()             the title bar's height in this theme
--   Kit.Slot(frame, line)         an icon's box: frame.tex its icon, frame.size its width; line: the quality colour
--   Kit.SlotOut()                 how far a slot's frame reaches outside it
--   Kit.Page(frame)               a page to read
local ADDON, ns = ...

local Kit = ns.Kit

local ICON = "Interface\\AddOns\\" .. ADDON .. "\\media\\Icon"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask" -- the game's round mask
local LEATHER = "UI-Character-Info-Stat-StoneBG3"
local PAGES = { "spellbook-Page-Left-C60", "spellbook-Page-Right-C60" }
local PIECES = {
  "TopLeftCorner",
  "TopRightCorner",
  "BottomLeftCorner",
  "BottomRightCorner",
  "TopEdge",
  "BottomEdge",
  "LeftEdge",
  "RightEdge",
}

-- the client's art on a texture, tinted; false when the client has none of that name
local function art(tex, name, tint)
  local found = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
  if not found then
    return false
  end
  tex:SetAtlas(name)
  if tint then
    tex:SetVertexColor(tint[1], tint[2], tint[3])
  end
  return true
end

local function outset(region, to, by)
  region:SetPoint("TOPLEFT", to, "TOPLEFT", -by, by)
  region:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", by, -by)
end

-- ------------------------------------------------------------------------------------------------- windows

-- The metal edge stands around the window, so nothing inside moves: its rails cover about 5 pixels of these.
local EDGE = { left = 5, right = 5, bottom = 4 }
local CAP, STRIP_MIDDLE = 25, -12.5 -- the strip's height, and its middle from the edge's top

function Kit.Framed()
  return Kit.theme.framed == true and _G.NineSliceUtil ~= nil and _G.NineSliceUtil.GetLayout ~= nil
end

function Kit.TitleHeight()
  return Kit.Framed() and 26 or 36 -- the strip in the metal's top edge, down to its lower rail
end

function Kit.Cap()
  return Kit.Framed() and CAP or 0
end

-- the strip's title and close button; it drags the window
local function capOf(f, edge, cap)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", edge, "TOPLEFT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", edge, "TOPRIGHT", 0, -CAP)
  bar.title = Kit.Text(bar, { font = "display", size = 13, color = "heading", justify = "CENTER" })
  bar.title:SetPoint("CENTER", edge, "TOP", 0, STRIP_MIDDLE)
  bar.title:SetText(cap.title)
  bar.close = CreateFrame("Button", nil, bar, "UIPanelCloseButtonNoScripts")
  bar.close:SetSize(18, 18)
  bar.close:SetPoint("CENTER", edge, "TOPRIGHT", -16, STRIP_MIDDLE)
  bar.close:SetScript("OnClick", cap.close)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function()
    f:StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    cap.moved()
  end)
  return bar
end

local function metal(f, portrait, cap)
  local skin = {}
  skin.edge = CreateFrame("Frame", nil, f)
  skin.edge:SetPoint("TOPLEFT", -EDGE.left, cap and CAP or 0)
  skin.edge:SetPoint("BOTTOMRIGHT", EDGE.right, -EDGE.bottom)
  -- behind everything: solid, the leather, and a veil that leaves only a hint of it
  local function ground(layer)
    local tex = f:CreateTexture(nil, "BACKGROUND", nil, layer)
    tex:SetAllPoints(skin.edge)
    return tex
  end
  skin.ground, skin.leather, skin.veil = ground(-8), ground(-7), ground(-6)
  if portrait then
    local holder = CreateFrame("Frame", nil, f) -- under the metal, whose ring lies over its rim
    holder:SetSize(60, 60)
    holder:SetPoint("TOPLEFT", skin.edge, "TOPLEFT", -4, 6)
    local icon = holder:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexture(ICON)
    local mask = holder:CreateMaskTexture()
    mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(icon)
    icon:AddMaskTexture(mask)
    skin.portrait = holder
  end
  skin.cap = cap and capOf(f, skin.edge, cap)
  return skin
end

local windows = {} -- frame -> { portrait = has one?, skin = its metal, once made, framed = drawn in it now? }

local function dress(f)
  local w = windows[f]
  local framed, portrait = Kit.Framed(), w.portrait
  w.framed = framed
  local skin = w.skin
  if not framed then
    Kit.Box(f, "bg", "frame")
  else
    if not skin then
      skin = metal(f, portrait, w.cap)
      w.skin = skin
    end
    f:SetBackdrop(nil)
    local tint = Kit.theme.tint
    Kit.Fill(skin.ground, "veil")
    skin.hasLeather = art(skin.leather, LEATHER)
    local v = Kit.C("veil")
    skin.veil:SetColorTexture(v[1], v[2], v[3], Kit.theme.veil)
    local slices = _G.NineSliceUtil
    slices.ApplyLayout(
      skin.edge,
      slices.GetLayout(portrait and "PortraitFrameTemplate" or "ButtonFrameTemplateNoPortrait")
    )
    for _, name in ipairs(PIECES) do
      if skin.edge[name] then
        skin.edge[name]:SetVertexColor(tint[1], tint[2], tint[3])
      end
    end
    -- over what the window holds; the title's text and close button lie over this again (the titlebar widget)
    local level = f:GetFrameLevel()
    skin.edge:SetFrameLevel(level + 60)
    if skin.portrait then
      skin.portrait:SetFrameLevel(level + 55)
    end
    if skin.cap then
      skin.cap:SetFrameLevel(level + 70)
    end
  end
  if skin then
    for _, part in ipairs({ "edge", "ground", "veil", "portrait", "cap" }) do
      if skin[part] then
        skin[part]:SetShown(framed)
      end
    end
    skin.leather:SetShown(framed and skin.hasLeather)
  end
end

function Kit.Window(f, portrait, keep, cap)
  windows[f] = { portrait = portrait and true or false, keep = keep, cap = cap }
  dress(f)
end

-- Edge(frame) -> the metal edge a window is drawn in, and has it a portrait?; nil without
function Kit.Edge(f)
  local w = f and windows[f]
  if w and w.framed then
    return w.skin.edge, w.portrait
  end
end

-- the windows there are, in the theme now used
function Kit.DressWindows()
  for f, w in pairs(windows) do
    if not w.keep then
      dress(f)
    end
  end
end

-- ---------------------------------------------------------------------------------------------- item slots

local THIN = { bgFile = Kit.WHITE, edgeFile = Kit.WHITE, edgeSize = 1 }
local THICK = { bgFile = Kit.WHITE, edgeFile = Kit.WHITE, edgeSize = 2 }

-- The frame around an icon is three squares behind it, each a little larger: every side is as wide as the others.
-- by the icon's width: the quality line's width, then the squares' outsets (dark, bronze, dark)
local function slotShape(size)
  if not Kit.theme.slots or size < 20 then
    return 1
  elseif size < 30 then
    return 1, 2, 1
  end
  return 2, 4, 3, 1
end

function Kit.SlotOut()
  return Kit.theme.slots and 4 or 2
end

function Kit.Slot(f, line)
  local thick, out, bronze, inner = slotShape(f.size or 16)
  f:SetBackdrop(thick == 2 and THICK or THIN)
  local fill, edge = Kit.C("slotEmpty"), Kit.C(line or "slotLine")
  f:SetBackdropColor(fill[1], fill[2], fill[3], 1)
  f:SetBackdropBorderColor(edge[1], edge[2], edge[3], 1)
  f.tex:ClearAllPoints()
  f.tex:SetPoint("TOPLEFT", thick, -thick)
  f.tex:SetPoint("BOTTOMRIGHT", -thick, thick)
  f.squares = f.squares or {}
  for i, spec in ipairs({ { out, "slotDark" }, { bronze, "slotMetal" }, { inner, "slotDark" } }) do
    local tex = f.squares[i]
    if spec[1] then
      if not tex then
        tex = f:CreateTexture(nil, "BACKGROUND", nil, -9 + i)
        f.squares[i] = tex
      end
      tex:ClearAllPoints()
      outset(tex, f, spec[1])
      local bottom = Kit.theme.gradient and Kit.theme.gradient[spec[2]]
      if bottom and CreateColor then
        local a, b = Kit.C(spec[2]), Kit.C(bottom)
        tex:SetTexture(Kit.WHITE)
        tex:SetGradient("VERTICAL", CreateColor(b[1], b[2], b[3], 1), CreateColor(a[1], a[2], a[3], 1))
      else
        Kit.Fill(tex, spec[2])
      end
    end
    if tex then
      tex:SetShown(spec[1] ~= nil)
    end
  end
end

-- -------------------------------------------------------------------------------------------------- a page

-- Parchment over two facing pages; f.page.Pages(n) shows them both (2, as it starts) or one alone (1).
-- The top twelfth of the art is the spell book's own dark bar: cut off.
function Kit.Page(f)
  Kit.Box(f, "page", "pageLine")
  if not Kit.theme.pageTint or f.page then
    return
  end
  local holder = CreateFrame("Frame", nil, f)
  holder:SetPoint("TOPLEFT", 1, -1)
  holder:SetPoint("BOTTOMRIGHT", -1, 1)
  holder:SetClipsChildren(true)
  f.page = holder
  local sheets = {}
  for i, name in ipairs(PAGES) do
    local tex = holder:CreateTexture(nil, "BACKGROUND")
    tex:SetShown(art(tex, name, Kit.theme.pageTint))
    tex:SetPoint(i == 1 and "BOTTOMLEFT" or "BOTTOMRIGHT")
    sheets[i] = tex
  end
  local pages = 2
  local function size(_, w, h)
    for _, tex in ipairs(sheets) do
      tex:SetSize(math.max(1, w / pages), math.max(1, h * 12 / 11))
    end
  end
  function holder.Pages(n)
    if n ~= pages then
      pages = n
      sheets[2]:SetAlpha(n == 2 and 1 or 0)
      size(nil, holder:GetWidth() or 1, holder:GetHeight() or 1)
    end
  end
  holder:SetScript("OnSizeChanged", size)
  size(nil, holder:GetWidth() or 1, holder:GetHeight() or 1)
end

-- -------------------------------------------------------------------------------------------------- a book

-- Kit.BookPages(rows, height) -> how many pages; each row = { h, gap (under it), keep? (never last on a page: a
-- heading),
-- space? (over it, not at a page's top) } gets its page and y. A row moves to the next page whole.
function Kit.BookPages(rows, height)
  local page, y = 1, 0
  for i, r in ipairs(rows) do
    local over = y > 0 and r.space or 0
    local need, j = over + r.h, i
    while rows[j].keep and rows[j + 1] do -- a heading needs room for what it heads
      need = need + rows[j].gap + (rows[j + 1].space or 0) + rows[j + 1].h
      j = j + 1
    end
    if y > 0 and y + need > height then
      page, y, over = page + 1, 0, 0
    end
    r.page, r.y = page, y + over
    y = r.y + r.h + r.gap
  end
  return page
end

-- a book's margins and text sizes: a parchment page has worn edges and a fold
function Kit.BookSizes()
  if Kit.theme.pageTint then
    return { x = 40, top = 26, bottom = 40, fold = 72, title = 20, heading = 15, text = 13, line = 5 }
  end
  return { x = 18, top = 14, bottom = 12, fold = 36, title = 16, heading = 13, text = 12, line = 3 }
end
