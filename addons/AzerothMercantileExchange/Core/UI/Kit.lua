-- What AME adds to the shared look (Libs/EvanionUI/Kit.lua and Skin.lua): the accent of the market you look at, your
-- faction's colour, the fonts and bars picked in Settings, and the boards' symbols. Widgets draw with Kit, never with
-- literal colours.
--
--   Kit.SetMarket("horde" | "alliance" | "goblin"), Kit.SetFaction("horde" | "alliance")
--   Kit.OnTheme(fn)                 fn() when the accent or the look changes; returns fn
--   Kit.Faction()                   your faction's colour       Kit.Row()   the picked row: the accent, see-through
--   Kit.FontObject(font, size, bold), Kit.ApplyFonts()          one font object each, changed for all text at once
--   Kit.Glyphs(text), Kit.Bar(tex, color)
--   Kit.Floating(frame)             a panel beside the game's windows: a thin edge; Kit.DressPanels() after a new look
--   Kit.PanelTitle(frame, x, y, ruleY, left)   frame.title and frame.rule under it, as the look places them
local _, ns = ...

local T, Kit = ns.Tokens, ns.Kit

-- ----------------------------------------------------------------------------------------------- accent

local function byKey(list, key)
  for _, v in ipairs(list) do
    if v.key == key then
      return v
    end
  end
  return list[1]
end

Kit.market, Kit.faction, Kit.listeners = "horde", "horde", {}

function Kit.Row()
  local a = Kit.Accent()
  return { a[1], a[2], a[3], T.rowAlpha }
end

function Kit.Faction()
  local f = byKey(T.factions, Kit.faction).color
  return { f[1] / 255, f[2] / 255, f[3] / 255, 1 }
end

-- the accent or the look changed: open widgets redraw
function Kit.Changed()
  for fn in pairs(Kit.listeners) do
    fn()
  end
end

-- the market being viewed sets the accent
function Kit.SetMarket(key)
  key = tostring(key or "horde"):lower()
  if key == Kit.market then
    return
  end
  Kit.market = key
  Kit.SetAccent(byKey(T.markets, key).accent)
  Kit.Changed()
end

function Kit.SetFaction(key)
  Kit.faction = tostring(key or "horde"):lower() == "alliance" and "alliance" or "horde"
end

function Kit.OnTheme(fn)
  Kit.listeners[fn] = true
  return fn
end

-- ------------------------------------------------------------------------------------------------ fonts

-- their names in LibSharedMedia (so other addons can use them, and Settings lists them)
Kit.FONT_NAMES = { ui = "Inter (AME)", uiBold = "Inter SemiBold (AME)", display = "Marcellus (AME)" }

-- a LibSharedMedia pick in Settings (Fonts and bars) goes before the look's own font; Korean and Chinese clients keep
-- the game's (AME's fonts lack the glyphs)
local lookFont = Kit.FontPath
function Kit.FontPath(font, bold)
  local S = ns.SettingsScreen
  local loc = GetLocale and GetLocale() or "enUS"
  local pick = loc ~= "koKR" and loc ~= "zhCN" and loc ~= "zhTW" and S and S.FontPath
  return pick and pick(font == "display" and "heading" or "text") or lookFont(font, bold)
end

-- One font object per role, size and weight: every Kit font string uses one, so a font picked in Settings reaches
-- all text on screen at once (Kit.ApplyFonts changes the objects, the strings follow).
local fontObjects = {}

local function applyObject(o)
  o.obj:SetFont(Kit.FontPath(o.font, o.bold), o.size, "")
end

function Kit.FontObject(font, size, bold)
  if not CreateFont then
    return nil
  end
  font, size = font or "ui", size or 12
  local key = font .. "_" .. size .. (bold and "_b" or "")
  local o = fontObjects[key]
  if not o then
    o = { obj = CreateFont("AMEFont_" .. key:gsub("%W", "_")), font = font, size = size, bold = bold }
    if not o.obj then
      return nil
    end
    applyObject(o)
    fontObjects[key] = o
  end
  return o.obj
end

-- after a font pick in Settings: every Kit font string redraws in it
function Kit.ApplyFonts()
  for _, o in pairs(fontObjects) do
    applyObject(o)
  end
end

-- AME's fonts into LibSharedMedia (when it is loaded), so the Settings list and other addons have them
function Kit.RegisterFonts()
  local stub = _G.LibStub
  local media = stub and stub("LibSharedMedia-3.0", true)
  if not (media and media.Register) then
    return
  end
  for key, name in pairs(Kit.FONT_NAMES) do
    pcall(media.Register, media, "font", name, Kit.FONTS[key], media.LOCALE_BIT_western)
  end
end
Kit.RegisterFonts()

function Kit.SetFont(fs, font, size, bold)
  font, size = font or "ui", size or 12
  local obj = fs.SetFontObject and Kit.FontObject(font, size, bold)
  if obj then
    -- a font object brings its own colour and alignment: keep the string's
    local r, g, b, a
    if fs.GetTextColor then
      r, g, b, a = fs:GetTextColor()
    end
    local jh = fs.GetJustifyH and fs:GetJustifyH()
    local jv = fs.GetJustifyV and fs:GetJustifyV()
    fs:SetFontObject(obj)
    if r and fs.SetTextColor then
      fs:SetTextColor(r, g, b, a)
    end
    if jh and fs.SetJustifyH then
      fs:SetJustifyH(jh)
    end
    if jv and fs.SetJustifyV then
      fs:SetJustifyV(jv)
    end
  elseif fs.SetFont then
    fs:SetFont(Kit.FontPath(font, bold), size, "")
  end
  fs.kitFont, fs.kitSize, fs.kitBold = font, size, bold
end

-- The game's fonts lack the boards' small symbols (▾ ▲ ▼ ▸ ★ ● ▮ → ≤ ✕): each becomes an inline texture the game
-- has (AME's own triangles in media/Signals, the chat frame's arrow) or a character the fonts do have. Every
-- Kit.Text font string passes its text through this, so screens write the boards' symbols as they are.
local MEDIA = "Interface\\AddOns\\AzerothMercantileExchange\\media\\Signals\\"
local function tri(name, r, g, b)
  return ("|T%s%s:8:8:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(MEDIA, name, r, g, b)
end
Kit.GLYPHS = {
  ["▾"] = tri("Down", 200, 200, 200), -- a menu opens here
  ["▴"] = tri("Up", 200, 200, 200),
  ["▼"] = tri("Down", 255, 209, 0),
  ["▲"] = tri("Up", 255, 209, 0),
  ["▸"] = "|TInterface\\ChatFrame\\ChatFrameExpandArrow:10:10:0:0|t",
  ["→"] = "|TInterface\\ChatFrame\\ChatFrameExpandArrow:10:10:0:0|t",
  ["●"] = "|TInterface\\Buttons\\WHITE8x8:6:6:0:0:8:8:0:8:0:8:255:209:0|t",
  ["▮"] = "|TInterface\\Buttons\\WHITE8x8:5:9:0:0:8:8:0:8:0:8:200:200:200|t",
  ["≤"] = "<=",
  ["✕"] = "×",
}
function Kit.Glyphs(text)
  if type(text) ~= "string" or not text:find("[\226]") then
    return text
  end
  return (
    text:gsub("[\226][\128-\191][\128-\191]", function(c)
      if c == "★" then
        return ns.Widgets and ns.Widgets.StarInline and ns.Widgets.StarInline(12) or nil -- the favourite star
      end
      return Kit.GLYPHS[c]
    end)
  )
end

local function glyphSetText(fs, text)
  return fs.kitSetText(fs, Kit.Glyphs(text))
end

local plainText = Kit.Text
function Kit.Text(parent, opts)
  local fs = plainText(parent, opts)
  if fs.SetText and not rawget(fs, "kitSetText") then
    fs.kitSetText = fs.SetText
    fs.SetText = glyphSetText
  end
  return fs
end

-- a bar's fill: the bar texture picked in Settings (Fonts and bars), else flat, tinted the colour
function Kit.BarPath()
  local S = ns.SettingsScreen
  return S and S.BarTexture and S.BarTexture() or Kit.WHITE
end

function Kit.Bar(tex, color)
  tex:SetTexture(Kit.BarPath())
  local c = type(color) == "table" and color or Kit.C(color)
  tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
end

-- ------------------------------------------------------------------------------------------------ panels

local floating = {}
function Kit.Floating(f)
  floating[f] = true
  Kit.Box(f, "bg", "frame")
end

function Kit.DressPanels()
  for f in pairs(floating) do
    Kit.Box(f, "bg", "frame")
  end
end

-- a line of two halves that fades out at both ends
local function fade(left, right)
  local c = Kit.C("slotMetal")
  local full, none = CreateColor(c[1], c[2], c[3], 1), CreateColor(c[1], c[2], c[3], 0)
  for _, half in ipairs({ { left, none, full }, { right, full, none } }) do
    half[1]:SetTexture(Kit.WHITE)
    half[1]:SetGradient("HORIZONTAL", half[2], half[3])
  end
end

function Kit.PanelTitle(f, x, y, ruleY, left)
  local center = Kit.theme.titles == "center" and not left and CreateColor ~= nil
  f.title:ClearAllPoints()
  f.title:SetPoint(center and "TOP" or "TOPLEFT", center and 0 or x, y)
  f.rule:ClearAllPoints()
  if center then
    f.ruleRight = f.ruleRight or Kit.Line(f, "TOP", "line")
    f.ruleRight:ClearAllPoints()
    f.rule:SetPoint("TOPLEFT", 24, ruleY)
    f.rule:SetPoint("TOPRIGHT", f, "TOP", 0, ruleY)
    f.ruleRight:SetPoint("TOPLEFT", f, "TOP", 0, ruleY)
    f.ruleRight:SetPoint("TOPRIGHT", -24, ruleY)
    fade(f.rule, f.ruleRight)
  else
    f.rule:SetPoint("TOPLEFT", 0, ruleY)
    f.rule:SetPoint("TOPRIGHT", 0, ruleY)
    Kit.Fill(f.rule, "line")
    if f.ruleRight then -- it faded out before: a gradient of one colour
      local white = CreateColor(1, 1, 1, 1)
      f.rule:SetGradient("HORIZONTAL", white, white)
    end
  end
  if f.ruleRight then
    f.ruleRight:SetShown(center and f.rule:IsShown())
  end
end
