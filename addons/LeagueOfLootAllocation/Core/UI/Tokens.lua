-- LOLA's colours and fonts: the one source for the design boards (scripts/design-boards.py carries the same
-- values) and the game. The palette is Azeroth Mercantile Exchange's (flat dark content, warm chrome, gold
-- headings) with one accent of LOLA's own.
local _, ns = ...
local T = {
  accent = { 79, 180, 119 }, -- green: the title bar's strip, ticks, the active tab, a primary button's border
  primaryContrast = 7, -- a primary button's fill: the accent darkened until white text on it reaches this
  primaryHoverContrast = 5,

  color = {
    -- surfaces
    bg = "#0f1014", -- the window, behind the panels; text fields
    panel = "#15171c", -- the list, cards
    control = "#1d2027", -- buttons, tick boxes
    chromeTop = "#241e15", -- the title bar: warm, game-flavoured
    chromeBottom = "#16130e", -- and the status row
    -- lines
    line = "#262930", -- panel borders
    lineSoft = "#1e2127", -- between rows
    controlLine = "#3a3d44",
    frame = "#5a4a2e", -- the window's own frame: bronze
    frameLit = "#6b5a3a", -- the title bar's edge
    -- text
    text = "#e6e4df",
    soft = "#cfcdc7", -- button labels, notes
    dim = "#9a9fa8", -- secondary text
    heading = "#ffd100", -- headings and the title: the game's gold
    tab = "#c9b68c", -- the close button at rest: parchment
    white = "#ffffff",
    -- meaning
    accent = "#4fb477", -- "Owned", the Guide's bullets
    up = "#5fd068", -- better
    down = "#e0584a", -- worse
    -- item quality where LOLA draws the name; rare and epic are lighter than the game's, to read on dark
    q0 = "#9d9d9d",
    q1 = "#ffffff",
    q2 = "#1eff00",
    q3 = "#3d9bff",
    q4 = "#b866ff",
    q5 = "#ff8000",
    slotEmpty = "#151515", -- an empty slot
    slotLine = "#2c2c2c",
    -- parts a theme may draw apart from the surface they share in Modern
    field = "#0f1014", -- text fields
    row = "#15171c", -- a row of a list in a panel
    picked = "#1d2027", -- the picked row
    stripe = "#00000000", -- every other row of a table
    groove = "#1d2027", -- behind a bar
    tabIdle = "#9a9fa8", -- a tab that is not open
    onText = "#ffffff",
    primaryText = "#ffffff",
    off = "#1d2027", -- a button that can't be pressed
    offLine = "#3a3d44",
    offText = "#cfcdc7",
    -- a page to read (the Guide)
    page = "#15171c",
    pageLine = "#262930",
    pageHeading = "#ffd100",
    pageText = "#cfcdc7",
    pageMark = "#4fb477",
    pageDim = "#9a9fa8",
  },

  font = {
    ui = "Inter, system-ui, sans-serif", -- in game: Inter, shipped in media/Fonts
    display = "Marcellus, Georgia, serif", -- headings; in game: Marcellus, shipped in media/Fonts
  },
}

-- The themes (Settings, Look). Each is data: the colours it changes (the rest are those above), the lower end of a
-- surface's gradient, and which of the game's own art it uses, by name (nothing of it is shipped). A theme never
-- changes what a colour says: item quality, better and worse, the accent.
T.themes = {
  modern = {
    offAlpha = 0.45, -- a button that can't be pressed
  },
  fantasy = {
    offAlpha = 1,
    font = "game",
    framed = true, -- the game's metal window edge, with a portrait where the window has tabs
    tabs = "card", -- the open tab is a card, not an underline
    slots = true, -- a bronze frame around an item's icon
    tint = { 0.72, 0.6, 0.48 }, -- the metal, towards bronze
    veil = 0.8, -- how much of the leather behind a window is covered
    pageTint = { 0.92, 0.88, 0.8 },
    color = {
      bg = "#14100d",
      panel = "#261d16",
      control = "#3b2d22",
      chromeTop = "#33271e",
      chromeBottom = "#17110d",
      line = "#4a3829",
      lineSoft = "#382a1f",
      controlLine = "#65503b",
      frame = "#4a3829",
      frameLit = "#8a6643",
      text = "#f4ece0",
      soft = "#e3d8c6",
      dim = "#b0a290",
      heading = "#f2cd6b",
      tab = "#d3c5af",
      slotEmpty = "#0c0907",
      slotLine = "#3d2f23",
      field = "#0d0a08",
      row = "#00000000",
      picked = "#d9a94f2b",
      stripe = "#aa805621",
      groove = "#0d0907",
      tabIdle = "#d3c5af",
      tabOpen = "#54402c",
      tabLine = "#7d5f40",
      tabTop = "#d9a94f",
      on = "#54402c",
      onLine = "#d9a94f",
      onText = "#f2cd6b",
      primary = "#a3301f",
      primaryHover = "#b93a27",
      primaryLine = "#c2664a",
      primaryText = "#ffe9c4",
      focus = "#d9a94f",
      mark = "#f2cd6b",
      markLine = "#d9a94f",
      off = "#00000000",
      offLine = "#44382d",
      offText = "#8d8172",
      veil = "#110d0a",
      slotDark = "#0a0705",
      slotMetal = "#a87a4d",
      page = "#c9ae83",
      pageLine = "#4a3829",
      pageHeading = "#4c260f",
      pageText = "#352013",
      pageMark = "#7d4a1c",
      pageDim = "#5c4430",
    },
    gradient = { -- the colour at the bottom; the one above is at the top
      panel = "#1e1712",
      control = "#2b2018",
      on = "#3b2c1f",
      tabOpen = "#33261b",
      primary = "#761b11",
      primaryHover = "#8a2317",
      slotMetal = "#5f4229",
    },
  },
}
T.THEMES = { { "modern", "Modern" }, { "fantasy", "Fantasy" } } -- in the order Settings shows them
if type(ns) == "table" then
  ns.Tokens = T
end
return T
