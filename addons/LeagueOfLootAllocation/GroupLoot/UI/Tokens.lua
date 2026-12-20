-- LOLA's colours and fonts: the one source for the game and for the design boards (scripts/roll_cards.py
-- carries the same values). The palette is AME's; a card's only accent is its item's quality colour.
local _, addon = ...
local ns = addon.GroupLoot

local T = {
  color = {
    bg = "#0f1014", -- tooltips
    panel = "#15171c", -- a card
    control = "#1d2027", -- buttons, the timer's track
    picked = "#2e323c", -- the button you chose: a little lighter, never the quality colour
    line = "#262930",
    controlLine = "#3a3d44",
    pickedLine = "#7d828c",
    pickedText = "#ffffff",
    frame = "#5a4a2e", -- a card's border: bronze
    text = "#e6e4df",
    soft = "#cfcdc7", -- button labels
    dim = "#9a9fa8", -- secondary text
    off = "#6b6f78", -- a disabled button's label
    offFill = "#15171c",
    offLine = "#262930",
    groove = "#1d2027", -- behind the time left
    heading = "#ffd100",
    white = "#ffffff",
    icon = "#2a2e38", -- behind an icon that has not loaded
    -- the counts
    need = "#4dd973",
    held = "#4dd9c8", -- off spec: not a quality colour, and not Need's green
    de = "#b49cff", -- disenchant: AME's colour for it
    greed = "#ffd100",
    pass = "#9a9fa8",
    none = "#e6e4df",
  },
  -- AME's signal after the price (AME's own colours)
  signal = { sell = "#ffffff", vendor = "#c8a272", disenchant = "#b49cff" },
  -- where a drop came from: the card's border, and the strip above the item (its fill and its label)
  source = {
    boss = { line = "#c9a227", fill = "#2b2412", text = "#ffd100" },
    rare = { line = "#aab0bc", fill = "#23262d", text = "#d5dae3" },
  },
  -- item quality, as the game colours names (rare and epic lightened to read on dark)
  quality = {
    [0] = "#9d9d9d",
    [1] = "#ffffff",
    [2] = "#1eff00",
    [3] = "#3d9bff",
    [4] = "#b866ff",
    [5] = "#ff8000",
  },
  font = {
    regular = "Interface\\AddOns\\LeagueOfLootAllocation\\media\\Fonts\\Inter-Medium.ttf",
    bold = "Interface\\AddOns\\LeagueOfLootAllocation\\media\\Fonts\\Inter-SemiBold.ttf",
  },
}

ns.Tokens = T

-- The themes (Settings, Look), as in Core/UI/Tokens.lua: what each changes of the above, and `gradient`, the colour at
-- the bottom of a surface by the colour at its top. Quality, the counts and the signals stay.
T.themes = {
  modern = {},
  fantasy = {
    color = {
      bg = "#14100d",
      panel = "#231a14",
      control = "#3b2d22",
      picked = "#54402c",
      line = "#4a3829",
      controlLine = "#65503b",
      pickedLine = "#d9a94f",
      pickedText = "#f2cd6b",
      frame = "#8a6643",
      text = "#f4ece0",
      soft = "#e3d8c6",
      dim = "#b0a290",
      off = "#8d8172",
      offFill = "#1a1410",
      offLine = "#44382d",
      groove = "#0d0907",
      heading = "#f2cd6b",
      icon = "#0c0907",
      pass = "#b0a290",
      none = "#f4ece0",
    },
    source = {
      boss = { line = "#d9a94f", fill = "#54401f", text = "#f2cd6b" },
      rare = { line = "#aab0bc", fill = "#43464d", text = "#e4e8ee" },
    },
    gradient = {
      ["#231a14"] = "#16100c", -- a card
      ["#3b2d22"] = "#2b2018",
      ["#54402c"] = "#3b2c1f",
      ["#54401f"] = "#33260f",
      ["#43464d"] = "#2a2c31",
    },
    font = { regular = _G.STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF" },
    rim = { "#120c08", "#4a3420" }, -- two more lines around a card, from the inside out
    slot = { "#0a0705", "#a87a4d", "#0a0705" }, -- around the icon: dark, bronze, dark
  },
}
T.themes.fantasy.font.bold = T.themes.fantasy.font.regular

local function copy(from)
  local to = {}
  for k, v in pairs(from) do
    to[k] = v
  end
  return to
end
local BASE = { color = copy(T.color), source = copy(T.source), font = copy(T.font) }

-- UseTheme(name): these colours from now on; the cards and lists there are drawn again
function ns.UseTheme(name)
  local theme = T.themes[name] or T.themes.modern
  for part, base in pairs(BASE) do
    for k, v in pairs(base) do
      T[part][k] = theme[part] and theme[part][k] or v
    end
  end
  T.gradient, T.rim, T.slot = theme.gradient, theme.rim, theme.slot
  if ns.Frame and ns.Frame.Redraw then
    ns.Frame:Redraw()
  end
  if ns.Lists then
    ns.Lists:Redraw()
  end
end

-- "#rrggbb" -> r, g, b (0..1)
function ns.RGB(hex)
  return tonumber(hex:sub(2, 3), 16) / 255, tonumber(hex:sub(4, 5), 16) / 255, tonumber(hex:sub(6, 7), 16) / 255
end

-- text wrapped in a colour code
function ns.Paint(hex, text)
  return "|cff" .. hex:sub(2) .. text .. "|r"
end
