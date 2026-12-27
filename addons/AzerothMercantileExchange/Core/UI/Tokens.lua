-- AME's own colours, over the ones the addons share (Libs/EvanionUI/Themes.lua: the surfaces, lines, text and item
-- qualities, and the looks). scripts/design-tokens.lua turns both into docs/ux/design/tokens.css for the design canvas,
-- so the boards and the game draw from the same values.
local _, ns = ...
local T = ns.Tokens

-- the markets' accents (window chrome only; data colours never follow them). Horde is the default.
T.markets = {
  { key = "horde", name = "Horde", accent = { 237, 64, 51 } },
  { key = "alliance", name = "Alliance", accent = { 64, 143, 255 } },
  { key = "goblin", name = "Goblin", accent = { 255, 186, 56 } },
}
T.accent = T.markets[1].accent
-- your own faction's colour: "Azeroth" in the title is always in it, whichever market's accent the chrome wears
-- (a Horde player looking at the goblin AH: red "Azeroth", gold accent)
T.factions = {
  { key = "horde", name = "Horde", color = { 237, 64, 51 } },
  { key = "alliance", name = "Alliance", color = { 64, 143, 255 } },
}
T.selectedShade = 0.35 -- a selected control: the accent this dark
T.rowAlpha = 0.2 -- the picked row: the accent this strong over the panel

for name, hex in pairs({
  -- meaning (data colours: no look changes them)
  good = "#4dd973", -- gains, BUY
  bad = "#ff6159", -- losses, SELL, undercut
  warn = "#ffcc33", -- HOLD, alerts
  gold = "#ffd100", -- the gold unit
  wait = "#8fa3b8",
  vendor = "#c8a272",
  disenchant = "#b49cff",
  link = "#8bb8ff",
  badge = "#e0442f", -- the unread count
  offText = "#9a9fa8", -- a button that can't be pressed
  -- parts a look draws apart
  cardTop = "#6b5a3a", -- a card's top edge
  pill = "#1d2027", -- behind a row's kind (CRAFT, BUY)
  sideHead = "#9a9fa8", -- a sidebar's captions
  sideItem = "#ffd100", -- and its entries
  pageLink = "#8bb8ff", -- on a page to read (the Guide)
  pageStrong = "#ffffff",
  -- charts
  chartMarket = "#4dd9c8",
  chartLowest = "#7fdc8a",
  chartAverage = "#ffcc33",
  chartFast = "#c78cff",
  chartSupply = "#6f7489",
}) do
  T.color[name] = hex
end

-- and in the Fantasy look
local fantasy = T.themes.fantasy
fantasy.titles = "center" -- a panel's title: in the middle, over a line that fades out
for name, hex in pairs({
  cardTop = "#4a3829",
  pill = "#00000047",
  sideHead = "#f2cd6b",
  sideItem = "#e3d8c6",
  pageLink = "#0a3870",
  pageStrong = "#4c260f",
}) do
  fantasy.color[name] = hex
end
