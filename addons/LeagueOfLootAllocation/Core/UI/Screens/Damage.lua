-- The Damage tab (board "Damage", G16): a line per damage build of a class, its simulated damage a second over
-- GearScore, with the gear the player wears as a dot on each build of their own class. Pure.
--
--   DamageTab.Tree(s) -> the tab's body. s = {
--     class, className, classes = options, length = "180" | "300", builds = Damage.CURVES[class],
--     me? = { gearScore, scores = { [build's name] = score } }   on the player's own class
--   }
local _, ns = ...

local DamageTab = {}
ns.DamageTab = DamageTab

-- by the build's place in the list; checked for colour blindness on the panel's colour
DamageTab.SERIES = { "#338ced", "#e76624", "#00a888", "#d28e05", "#e24d8b" }
local W, H = 520, 372 -- the chart
local PRE_RAID = 3 -- the third of the five steps of gear

local function whole(v)
  return tostring(math.floor(v + 0.5))
end

-- Rows(s) -> { { name, color, pre, raid, mine?, below?, best? } }: what each build's gear can do; mine = the
-- player's, below = their gear scores less than the first step simulated
function DamageTab.Rows(s)
  local rows, best = {}, nil
  for i, b in ipairs(s.builds) do
    local row = {
      name = b.name,
      color = DamageTab.SERIES[i],
      pre = ns.Damage.Dps(b.points[PRE_RAID], s.length),
      raid = ns.Damage.Dps(b.points[#b.points], s.length),
    }
    if s.me then
      row.mine = ns.Damage.At(b.points, s.me.scores[b.name], s.length)
      row.below = not row.mine and ns.Damage.Dps(b.points[1], s.length) or nil
      if row.mine and (not best or row.mine > best.mine) then
        best = row
      end
    end
    rows[i] = row
  end
  if best then
    best.best = true
  end
  return rows
end

local function chart(s, rows)
  local x0, x1, y0, y1 = ns.Damage.Axes(s.builds, s.length)
  local gs = s.me and s.me.gearScore
  local inside = gs and gs >= x0 and gs <= x1
  local lines = {}
  for i, b in ipairs(s.builds) do
    local points = {}
    for j, p in ipairs(b.points) do
      points[j] = { p[1], ns.Damage.Dps(p, s.length) }
    end
    lines[i] = { color = rows[i].color, points = points, dot = rows[i].mine }
  end
  local props = {
    w = W,
    h = H,
    x = { x0, x1, 100 },
    y = { y0, y1, 100 },
    lines = lines,
    mark = inside and { x = gs, label = ("You, %d"):format(gs) } or nil,
  }
  local caption = "GearScore"
  if gs and not inside then
    caption = ("GearScore \194\183 yours, %d, is %s the chart"):format(gs, gs < x0 and "below" or "above")
  end
  return {
    id = "damage.left",
    type = "box",
    props = { pad = 4 },
    meta = { w = 530 },
    children = {
      { id = "damage.chart", type = "linechart", props = props, meta = { h = H } },
      ns.Kit.Label("damage.x", caption, { h = 16 }, { size = 11, color = "dim", justify = "CENTER" }),
    },
  }
end

local function list(s, rows)
  local out = {}
  for i, r in ipairs(rows) do
    local first = { text = whole(r.pre), color = "soft" }
    if s.me then
      first = r.mine and { text = whole(r.mine), color = r.best and "heading" or "text" }
        or { text = "< " .. whole(r.below), color = "dim" }
    end
    out[i] = {
      cells = {
        { text = ns.Kit.Color(r.color, "\226\151\143 ") .. r.name, color = "text" },
        first,
        { text = whole(r.raid), color = "soft" },
      },
    }
  end
  return {
    id = "damage.list",
    type = "datatable",
    props = {
      cols = { { "Build", 0 }, { s.me and "Your gear" or "Pre-raid", 58, "RIGHT" }, { "Raid BiS", 58, "RIGHT" } },
      rows = out,
      rowH = 26,
    },
    meta = { grow = 1 },
  }
end

function DamageTab.Tree(s)
  local rows = DamageTab.Rows(s)
  local about = s.me
      and "A dot is the gear you wear under that build's scale, enchants counted. Under its line: enchants are " .. "missing, or the stats suit another build better."
    or "Pick your own class to see where the gear you wear stands."
  return {
    {
      id = "tools",
      type = "row",
      props = { gap = 8, align = "center" },
      meta = { h = 24 },
      children = {
        ns.Kit.Label(
          "damage.title",
          "Damage per second as gear improves",
          { grow = 1 },
          { bold = true, color = "heading" }
        ),
        {
          id = "damage.class",
          type = "dropdown",
          props = { label = s.className, options = s.classes, selected = s.class, action = "damageClass", w = 130 },
        },
        {
          id = "damage.length",
          type = "segmented",
          props = {
            options = { { "180", "3 minutes" }, { "300", "5 minutes" } },
            selected = s.length,
            action = "damageLength",
          },
        },
      },
    },
    {
      id = "damage.main",
      type = "row",
      props = { gap = 10 },
      meta = { h = 402 },
      children = { chart(s, rows), list(s, rows) },
    },
    ns.Kit.Label("damage.about", about, { h = 32 }, { color = "soft", wrap = true }),
    ns.Kit.Label(
      "damage.source",
      "Simulated with WoWSims Forever (wowsims.com/forever): one raid boss, full raid buffs, the best set LOLA finds "
        .. "at each step. What the gear can do, not your own damage.",
      { h = 30 },
      { size = 11, color = "dim", wrap = true }
    ),
  }
end

return DamageTab
