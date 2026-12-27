-- The look picker (boards "ThemeWelcomeModern", "ThemeWelcomeFantasy", page Themes on AME's canvas): shown once, the
-- first time LOLA's window opens. Each look is a small window drawn in it. Game/Welcome.lua shows it. Pure.
--   Welcome.Tree(state) -> the window's tree; state = { look, others = { names }, share }
--   Welcome.Sample()    -> the tree of the small window
--
--   lookcard { look, name, note, picked?, action }   one look to pick; ctx.preview(look, host) puts its small window
--            in host; action gets the look
local _, ns = ...

local Layout, Kit = ns.Layout, ns.Kit

local Welcome = { W = 740, H = 508 }
ns.Welcome = Welcome

Welcome.NOTES = {
  modern = "Flat and dark, with small clear text.",
  fantasy = "Metal, leather and parchment, in the game's own font.",
}

local NONE = { 0, 0, 0, 0 }

-- Wildheart Cowl, Hide of the Wild, Briarwood Reed: { id, what a tooltip would say }
local ITEMS = { { 16720, "+12.4" }, { 18510, "+8.1" }, { 12930, "+3.6" } }

Layout.Register("lookcard", {
  props = { look = "string", name = "string", note = "string", picked = "boolean?", action = "string" },
  create = function(parent, ctx)
    local f = CreateFrame("Button", nil, parent, "BackdropTemplate")
    f.second = CreateFrame("Frame", nil, f, "BackdropTemplate") -- the picked card's line is two pixels wide
    f.second:SetPoint("TOPLEFT", 1, -1)
    f.second:SetPoint("BOTTOMRIGHT", -1, 1)
    f.host = CreateFrame("Frame", nil, f)
    f.host:SetPoint("TOPLEFT", 12, -12)
    f.host:SetPoint("BOTTOMRIGHT", -12, 58)
    f.dot = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.dot:SetSize(14, 14)
    f.dot:SetPoint("BOTTOMLEFT", 12, 34)
    f.mark = f.dot:CreateTexture(nil, "OVERLAY")
    f.mark:SetPoint("TOPLEFT", 3, -3)
    f.mark:SetPoint("BOTTOMRIGHT", -3, 3)
    f.name = Kit.Text(f, { size = 14 })
    f.name:SetPoint("LEFT", f.dot, "RIGHT", 8, 0)
    f.note = Kit.Text(f, { size = 12, color = "dim" })
    f.note:SetPoint("BOTTOMLEFT", 12, 12)
    f.note:SetPoint("BOTTOMRIGHT", -12, 12)
    f:SetScript("OnClick", function(self)
      ctx:Dispatch(self.props.action, self.props.look)
    end)
    return f
  end,
  update = function(f, p, ctx)
    f.props = p
    local line = p.picked and "onLine" or "line"
    Kit.Box(f, "panel", line)
    Kit.Box(f.second, NONE, line)
    f.second:SetShown(p.picked == true)
    Kit.Box(f.dot, "bg", p.picked and "onLine" or "controlLine")
    Kit.Fill(f.mark, "onLine")
    f.mark:SetShown(p.picked == true)
    f.name:SetText(p.name)
    f.note:SetText(p.note)
    if ctx.preview then
      ctx.preview(p.look, f.host)
    end
  end,
})

function Welcome.Sample()
  local rows = {}
  for i, it in ipairs(ITEMS) do
    rows[i] = {
      id = "s.row" .. i,
      type = "listrow",
      props = { gap = 8, padX = 10, align = "center", line = i < #ITEMS and "bottom" or nil, stripe = i % 2 == 0 },
      meta = { h = 32 },
      children = {
        { id = "s.item" .. i, type = "itemlink", props = { id = it[1] }, meta = { grow = 1, h = 18 } },
        Kit.Label("s.up" .. i, it[2], { w = 44, h = 18 }, { color = "up", justify = "RIGHT" }),
      },
    }
  end
  return {
    id = "s",
    type = "column",
    children = {
      { id = "s.title", type = "titlebar", props = { title = "LOLA", action = "none" } },
      {
        id = "s.tabs",
        type = "tabs",
        props = {
          tabs = {
            { id = "a", label = "Best in slot" },
            { id = "b", label = "Compare" },
            { id = "c", label = "Guide" },
          },
          active = "a",
          action = "none",
        },
        meta = { h = 28 },
      },
      {
        id = "s.body",
        type = "column",
        props = { pad = 8, gap = 8 },
        meta = { grow = 1 },
        children = {
          {
            id = "s.list",
            type = "box",
            props = { fill = "panel", line = "line" },
            meta = { grow = 1 },
            children = rows,
          },
          {
            id = "s.foot",
            type = "row",
            props = { gap = 8, align = "center" },
            meta = { h = 24 },
            children = {
              Kit.Label("s.count", "3 upgrades", { grow = 1, h = 18 }, { color = "dim" }),
              {
                id = "s.button",
                type = "button",
                props = { label = "Show loadout", variant = "primary" },
                meta = { h = 24 },
              },
            },
          },
        },
      },
    },
  }
end

-- "AME, NORA and ROSE"
local function list(names)
  if #names < 2 then
    return names[1]
  end
  return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

function Welcome.Tree(state)
  local cards, picked = {}, "Modern"
  for i, look in ipairs(ns.Tokens.THEMES) do
    local key, label = look[1], look[2]
    local on = key == state.look
    picked = on and label or picked
    cards[i] = {
      id = "wl.look." .. key,
      type = "lookcard",
      props = { look = key, name = label, note = Welcome.NOTES[key] or "", picked = on, action = "pick" },
      meta = { grow = 1 },
    }
  end
  local foot = {
    { id = "wl.gap", type = "row", meta = { grow = 1 } },
    { id = "wl.use", type = "button", props = { label = "Use " .. picked, variant = "primary", action = "use" } },
  }
  foot[2].meta = { w = 130, h = 28 }
  if #state.others > 0 then
    table.insert(foot, 1, {
      id = "wl.share",
      type = "check",
      props = { label = ("Use it in %s too"):format(list(state.others)), checked = state.share, action = "share" },
      meta = { h = 16 },
    })
  end
  return {
    id = "wl",
    type = "column",
    children = {
      { id = "wl.title", type = "titlebar", props = { title = "Welcome to LOLA", action = "close" } },
      {
        id = "wl.body",
        type = "column",
        props = { pad = 16, gap = 14 },
        meta = { grow = 1 },
        children = {
          {
            id = "wl.head",
            type = "column",
            props = { gap = 2 },
            meta = { h = 44 },
            children = {
              Kit.Label("wl.h", "Pick a look", { h = 24 }, { font = "display", size = 18, color = "heading" }),
              Kit.Label(
                "wl.sub",
                "Click one to try it on this window. You can change it later in Settings, under Look.",
                { h = 18 },
                { color = "soft" }
              ),
            },
          },
          { id = "wl.looks", type = "row", props = { gap = 14 }, meta = { grow = 1 }, children = cards },
          { id = "wl.foot", type = "row", props = { gap = 8, align = "center" }, meta = { h = 28 }, children = foot },
        },
      },
    },
  }
end
