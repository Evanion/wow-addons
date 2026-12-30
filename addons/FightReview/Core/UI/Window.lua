-- Fight Review's window (the boards "Main", "Wipe", "Raid", "Consumables" and "Player"): the saved fights, what
-- happened in one, the raid's numbers and what everyone had on at the pull, and one player's. /fights opens it.
local _, ns = ...

local Kit, Parts, Review, Recorder, Ready = ns.Kit, ns.Parts, ns.Review, ns.Recorder, ns.Ready
local Clock, Number, Class = Parts.Clock, Parts.Number, Parts.Class

local Window = { W = 860, H = 620 }
ns.Window = Window

local TABS = { { "fights", "Fights" }, { "happened", "What happened" }, { "raid", "Raid" }, { "player", "Player" } }
local KINDS = {
  { "DamageDone", "Damage" },
  { "HealingDone", "Healing" },
  { "DamageTaken", "Taken" },
  { "Dispels", "Dispels" },
  { "Interrupts", "Interrupts" },
  { "Consumables", "Consumables" },
}
local COUNTS = { Dispels = true, Interrupts = true }

local state = { tab = "fights", kind = "DamageDone", sort = "amount" }
Window.state = state
local frame
local pages = {}

local function result(f)
  if f.test then
    return Kit.Color("dim", "Test")
  end
  return f.won and Kit.Color("up", "Kill") or Kit.Color("down", "Wipe")
end

local function open(tab, set)
  for k, v in pairs(set or {}) do
    state[k] = v
  end
  state.tab = tab
  Window.Draw()
end

-- the fight looked at: the one picked, else the newest; its index too
local function current()
  local list = Recorder.Fights()
  for i, f in ipairs(list) do
    if f == state.fight then
      return f, i, list
    end
  end
  state.fight = list[#list]
  return state.fight, #list, list
end

local function pick(f)
  state.fight, state.death, state.spell, state.player = f, nil, nil, nil
end

local function delta(now, was, moreIsGood)
  if not was then
    return ""
  end
  local d = now - was
  if math.abs(d) < 0.02 * math.max(was, 1) then
    return Kit.Color("dim", "same")
  end
  return Kit.Color((d > 0) == moreIsGood and "up" or "down", (d > 0 and "+" or "-") .. Number(math.abs(d)))
end

local function spellTip(id)
  return id
    and id ~= 0
    and id ~= 6603
    and function(tip)
      if tip.SetSpellByID then
        tip:SetSpellByID(id)
      end
    end
end

local function heading(parent, text)
  local h = Kit.Text(parent, { size = 12, bold = true, color = "heading" })
  h:SetText(text)
  h.note = Kit.Text(parent, { size = 11, color = "dim" })
  h.note:SetPoint("LEFT", h, "RIGHT", 8, 0)
  return h
end

-- ------------------------------------------------------------------------------------------------ the fight's line

-- older, newer, which fight, how it went; over the three pages of one fight
local function strip(page)
  local s = CreateFrame("Frame", nil, page)
  s:SetPoint("TOPLEFT")
  s:SetPoint("TOPRIGHT")
  s:SetHeight(26)
  local function step(by)
    return function()
      local _, i, list = current()
      if list[i + by] then
        local name = state.player and state.playerName
        pick(list[i + by])
        state.player = name and Review.Named(state.fight, name)
        Window.Draw()
      end
    end
  end
  s.older = Parts.Button(s, "<", step(-1))
  s.older:SetPoint("LEFT")
  s.newer = Parts.Button(s, ">", step(1))
  s.newer:SetPoint("LEFT", s.older, "RIGHT", 6, 0)
  s.name = Kit.Text(s, { size = 12 })
  s.name:SetPoint("LEFT", s.newer, "RIGHT", 10, 0)
  s.right = Kit.Text(s, { size = 11, color = "dim", justify = "RIGHT" })
  s.right:SetPoint("RIGHT")
  function s:Set(f, i, list)
    self.older:SetOff(i <= 1)
    self.newer:SetOff(i >= #list)
    self.name:SetText(
      Kit.Color("heading", ("%s · pull %d"):format(f.name, Review.Pull(list, i)))
        .. "   "
        .. result(f)
        .. "   "
        .. Clock(f.seconds or 0)
        .. "   "
        .. Kit.Color("dim", f.at or "")
        .. (f.mixed and "   " .. Kit.Color("heading", "trash mixed in") or "")
    )
  end
  return s
end

-- ------------------------------------------------------------------------------------------------ fights

function pages.fights(page)
  page.table = Parts.Table(page, {
    { "Boss", 27 },
    { "Pull", 7, "RIGHT" },
    { "Result", 9 },
    { "Length", 9, "RIGHT" },
    { "Deaths", 9, "RIGHT" },
    { "First death", 11, "RIGHT" },
    { "Raid damage /s", 28 },
  })
  page.table:SetAllPoints()
  return function()
    local list, sums, top = Recorder.Fights(), {}, 1
    for i, f in ipairs(list) do
      sums[i] = Review.Sum(f)
      top = math.max(top, sums[i].perSecond)
    end
    local rows, night = {}, nil
    for i = #list, 1, -1 do
      local f, sum = list[i], sums[i]
      local day = (f.at or ""):sub(1, 10) .. (f.place and "  ·  " .. f.place or "")
      if day ~= night then
        night = day
        rows[#rows + 1] = { cells = { Kit.Color("heading", day) } }
      end
      rows[#rows + 1] = {
        cells = {
          f.name .. (f.mixed and "  " .. Kit.Color("heading", "trash mixed in") or ""),
          tostring(Review.Pull(list, i)),
          result(f),
          Clock(f.seconds or 0),
          f.meter and tostring(sum.deaths) or "-",
          sum.first and Clock(sum.first) or "-",
          f.meter and { Number(sum.perSecond), bar = sum.perSecond / top } or Kit.Color("dim", "no numbers"),
        },
        picked = f == state.fight,
        click = function()
          pick(f)
          open("happened")
        end,
      }
    end
    page.table:Set(rows, "fights", "No fights yet. Every boss you fight in a raid or dungeon is saved here.")
    return "Click a fight to open it", ("%d of %d fights saved, on this PC only"):format(#list, Recorder.KEEP)
  end
end

-- ------------------------------------------------------------------------------------------------ what happened

function pages.happened(page)
  page.strip = strip(page)
  page.tiles = {}
  local tileW = (Window.W - 22 - 3 * 8) / 4
  for i = 1, 4 do
    page.tiles[i] = Parts.Tile(page)
    page.tiles[i]:SetWidth(tileW)
    page.tiles[i]:SetPoint("TOPLEFT", (i - 1) * (tileW + 8), -36)
  end
  local line = CreateFrame("Frame", nil, page, "BackdropTemplate")
  Kit.Box(line, "panel", "line")
  line:SetPoint("TOPLEFT", 0, -100)
  line:SetPoint("TOPRIGHT", 0, -100)
  line:SetHeight(22)
  line.marks, line.ticks = {}, {}
  local half = (Window.W - 22 - 12) / 2
  page.deathsHead = heading(page, "Deaths in order")
  page.deathsHead:SetPoint("TOPLEFT", 0, -150)
  page.deaths = Parts.Table(page, { { "Time", 12 }, { "Who", 34 }, { "Killed by", 37 }, { "Hit for", 17, "RIGHT" } })
  page.deaths:SetPoint("TOPLEFT", 0, -168)
  page.deaths:SetPoint("BOTTOMLEFT")
  page.deaths:SetWidth(half)
  page.hitsHead = heading(page, "What hit the raid")
  page.hitsHead:SetPoint("TOPLEFT", half + 12, -150)
  page.hits = Parts.Table(page, {
    { "Spell", 32 },
    { "Amount", 17, "RIGHT" },
    { "Share", 14, "RIGHT" },
    { "Per second", 21, "RIGHT" },
    { "Change", 16, "RIGHT" },
  })
  page.hits:SetPoint("TOPLEFT", half + 12, -168)
  page.hits:SetPoint("TOPRIGHT", 0, -168)
  page.hits:SetHeight(152)
  page.lastHead = heading(page, "Last hits")
  page.lastHead:SetPoint("TOPLEFT", half + 12, -330)
  page.last = Parts.Table(page, {
    { "Before", 14 },
    { "Hit", 29 },
    { "From", 24 },
    { "Amount", 17, "RIGHT" },
    { "Health", 16, "RIGHT" },
  })
  page.last:SetPoint("TOPLEFT", half + 12, -348)
  page.last:SetPoint("BOTTOMRIGHT")
  -- in its place while a spell is picked: who it hit
  page.took = Parts.Table(page, {
    { "Who", 38 },
    { "Amount", 20, "RIGHT" },
    { "Share", 16, "RIGHT" },
    { "Killed them", 26, "RIGHT" },
  })
  page.took:SetPoint("TOPLEFT", half + 12, -348)
  page.took:SetPoint("BOTTOMRIGHT")

  local function timeline(deaths, length)
    local w = Window.W - 24
    for i, d in ipairs(deaths) do
      local m = line.marks[i] or line:CreateTexture(nil, "ARTWORK")
      line.marks[i] = m
      m:SetShown(d.at ~= nil)
      m:SetSize(2, 20)
      m:ClearAllPoints()
      m:SetPoint("LEFT", 1 + (d.at or 0) / length * (w - 2), 0)
      local c = Parts.ClassColor(d.class)
      m:SetColorTexture(c[1], c[2], c[3], 1)
    end
    for i = #deaths + 1, #line.marks do
      line.marks[i]:Hide()
    end
    local every = length > 480 and 120 or length > 100 and 60 or 15
    local n = 0
    for s = 0, length - every / 3, every do
      n = n + 1
      local t = line.ticks[n] or Kit.Text(page, { size = 11, color = "dim" })
      line.ticks[n] = t
      t:SetText(Clock(s))
      t:ClearAllPoints()
      t:SetPoint("TOPLEFT", line, "BOTTOMLEFT", s / length * w, -4)
      t:Show()
    end
    for i = n + 1, #line.ticks do
      line.ticks[i]:Hide()
    end
  end

  return function(f, i, list)
    page.strip:Set(f, i, list)
    local beforeAt = Review.Before(list, i)
    local before = beforeAt and list[beforeAt]
    page.strip.right:SetText(
      before
          and ("Compared with %s, pull %d · %s %s"):format(
            before.at:sub(1, 10) == f.at:sub(1, 10) and "this night" or before.at:sub(1, 10),
            Review.Pull(list, beforeAt),
            before.won and "Kill" or "Wipe",
            Clock(before.seconds or 0)
          )
        or "No earlier pull to compare with"
    )
    local now, was = Review.Sum(f), before and Review.Sum(before)
    local function tile(n, label, value, old, good, show)
      page.tiles[n]:Set(label, value and show(value) or "-", old and "was " .. show(old) or "", value and old and good)
    end
    tile(1, "First death", now.first, was and was.first, was and (now.first or 0) > (was.first or 0), Clock)
    tile(2, "Raid damage", now.damage, was and was.damage, was and now.damage >= was.damage, Number)
    tile(3, "Raid damage /s", now.perSecond, was and was.perSecond, was and now.perSecond >= was.perSecond, Number)
    tile(
      4,
      "Damage taken /s",
      now.takenPerSecond,
      was and was.takenPerSecond,
      was and now.takenPerSecond <= was.takenPerSecond,
      Number
    )

    local deaths, length = Review.Deaths(f), Review.Length(f)
    timeline(deaths, length)
    local picked = math.min(state.death or 1, #deaths)
    local rows = {}
    for n, d in ipairs(deaths) do
      local blow = d.blow
      local by = "Unknown"
      if blow then
        by = blow.spell and Parts.Spell(blow.spell) or blow.event == "SWING_DAMAGE" and "Melee" or "The environment"
      end
      rows[n] = {
        cells = {
          d.at and Clock(d.at) or "-",
          Class(d.class, d.name),
          blow and { by, spell = blow.spell or blow.event == "SWING_DAMAGE" and 0 or nil } or Kit.Color("dim", by),
          blow and Number(blow.amount) or "-",
        },
        picked = n == picked and not state.spell,
        click = function()
          state.spell = nil
          open("happened", { death = n })
        end,
      }
    end
    page.deathsHead.note:SetText(#deaths > 0 and ("%d, marked on the line above"):format(#deaths) or "")
    page.deaths:Set(rows, f, f.meter and "Nobody died." or "The game's damage meter gave no numbers for this fight.")

    local old = {}
    for _, h in ipairs(before and Review.Hits(before) or {}) do
      old[h.spell] = h.perSecond
    end
    rows = {}
    for n, h in ipairs(Review.Hits(f)) do
      rows[n] = {
        cells = {
          { (Parts.Spell(h.spell)), spell = h.spell },
          Number(h.amount),
          ("%d%%"):format(h.share * 100 + 0.5),
          Number(h.perSecond),
          before and delta(h.perSecond, old[h.spell] or 0, false) or "",
        },
        tip = spellTip(h.spell),
        picked = h.spell == state.spell,
        click = function()
          open("happened", { spell = h.spell })
        end,
      }
    end
    page.hitsHead.note:SetText("click one for who it hit")
    page.hits:Set(rows, f, "No damage taken.")

    page.last:SetShown(state.spell == nil)
    page.took:SetShown(state.spell ~= nil)
    if state.spell then
      rows = {}
      for n, p in ipairs(Review.Took(f, state.spell)) do
        rows[n] = {
          cells = {
            Class(p.class, p.name),
            Number(p.amount),
            ("%d%%"):format(p.share * 100 + 0.5),
            p.killed and Kit.Color("down", Clock(p.killed)) or "-",
          },
          click = function()
            open("player", { player = p.raider, playerName = p.name })
          end,
        }
      end
      page.lastHead:SetText("Who it hit")
      page.lastHead.note:SetText(("%s  ·  %d players"):format((Parts.Spell(state.spell)), #rows))
      page.took:Set(rows, f.at .. state.spell, "")
      return "Click a death for its last hits, a player to open them",
        "Killed them: when it was the last hit before a death"
    end
    page.lastHead:SetText("Last hits")
    local d = deaths[picked]
    rows = {}
    for n, e in ipairs(d and d.hits or {}) do
      rows[n] = {
        cells = {
          ("%.1f s"):format((d.blow.at or 0) - (e.at or 0)),
          {
            e.spell and (Parts.Spell(e.spell)) or e.event == "SWING_DAMAGE" and "Melee" or "Environment",
            spell = e.spell or e.event == "SWING_DAMAGE" and 0 or nil,
          },
          e.from or "",
          Number(e.amount) .. (e.crit and "*" or ""),
          e.health and Number(e.health) or "-",
        },
        tip = spellTip(e.spell),
      }
    end
    page.lastHead.note:SetText(d and Class(d.class, d.name) .. "   health before each hit, * a critical hit" or "")
    page.last:Set(rows, d, d and "The game kept no hits for this death." or "")
    return "Click a death for its last hits, a spell for who it hit",
      "The game keeps the last 10 hits before a death, not the heals"
  end
end

-- ------------------------------------------------------------------------------------------------ raid

local HAD = { { "drinks", "Flask or elixirs" }, { "food", "Food" }, { "weapon", "Weapon oil or stone" } }

-- the Raid tab's Consumables: what everyone had on at the pull
local function consumables(page)
  local c = CreateFrame("Frame", nil, page)
  page.consumables = c
  c:SetPoint("TOPLEFT", 0, -36)
  c:SetPoint("BOTTOMRIGHT")
  c.tiles = {}
  local tileW = (Window.W - 22 - 2 * 8) / 3
  for i = 1, #HAD do
    c.tiles[i] = Parts.Tile(c)
    c.tiles[i]:SetWidth(tileW)
    c.tiles[i]:SetPoint("TOPLEFT", (i - 1) * (tileW + 8), 0)
  end
  c.head = heading(c, "At the pull")
  c.head:SetPoint("TOPLEFT", 0, -64)
  c.head.note:SetText("those who lacked something first")
  c.table = Parts.Table(c, {
    { "Who", 24 },
    { "Flask or elixirs", 24 },
    { "Food", 17 },
    { "Weapon", 17 },
    { "Ready tonight", 18, "RIGHT" },
  })
  c.table:SetPoint("TOPLEFT", 0, -82)
  c.table:SetPoint("BOTTOMRIGHT")
  local function cell(had)
    if not had then
      return Kit.Color("dim", "Not known")
    end
    return #had == 0 and Kit.Color("down", "None") or { icons = had }
  end
  return function(f, list)
    local raid = Ready.Raid(f, list)
    for n, h in ipairs(HAD) do
      local had, without, unknown = Ready.Count(raid or {}, h[1])
      local note, good = {}, nil
      if without > 0 then
        good = false
      end
      note[#note + 1] = without > 0 and without .. " without" or nil
      note[#note + 1] = unknown > 0 and unknown .. " not known" or nil
      c.tiles[n]:Set(h[2], raid and ("%d of %d"):format(had, #raid) or "-", table.concat(note, ", "), good)
    end
    local rows = {}
    for n, p in ipairs(raid or {}) do
      local raider = Review.Named(f, p.name)
      rows[n] = {
        cells = {
          Class(p.class, p.name) .. (p.you and Kit.Color("dim", "  you") or ""),
          cell(p.drinks),
          cell(p.food),
          cell(p.weapon),
          p.known > 0 and ("%d of %d"):format(p.ready, p.known) or Kit.Color("dim", "Not known"),
        },
        picked = p.you,
        click = raider and function()
          open("player", { player = raider, playerName = p.name })
        end,
      }
    end
    c.table:Set(rows, f, "Not checked in this fight.")
    return "Ready tonight: pulls with all three, of those known", "Not known: out of range, or hidden by the game"
  end
end

function pages.raid(page)
  page.strip = strip(page)
  page.kinds = {}
  for i = #KINDS, 1, -1 do -- one bar at the right end of the fight's line
    local k = KINDS[i]
    local b = Parts.Button(page.strip, k[2], function()
      open("raid", { kind = k[1] })
    end)
    if i == #KINDS then
      b:SetPoint("RIGHT")
    else
      b:SetPoint("RIGHT", page.kinds[i + 1], "LEFT", 1, 0)
    end
    page.kinds[i] = b
  end
  page.strip.name:SetPoint("RIGHT", page.kinds[1], "LEFT", -10, 0) -- a long name gives way to it
  page.table = Parts.Table(page, {
    { "Who", 24, nil, "name" },
    { "Whole fight", 34, nil, "amount" },
    { "While alive /s", 15, "RIGHT", "alive" },
    { "Amount", 14, "RIGHT", "amount" },
    { "Died", 13, "RIGHT", "died" },
  }, function(key)
    open("raid", { sort = key })
  end)
  page.table:SetPoint("TOPLEFT", 0, -36)
  page.table:SetPoint("BOTTOMRIGHT")
  local drawConsumables = consumables(page)
  return function(f, i, list)
    page.strip:Set(f, i, list)
    for n, k in ipairs(KINDS) do
      page.kinds[n]:SetOn(k[1] == state.kind)
    end
    page.table:SetShown(state.kind ~= "Consumables")
    page.consumables:SetShown(state.kind == "Consumables")
    if state.kind == "Consumables" then
      return drawConsumables(f, list)
    end
    local counts = COUNTS[state.kind]
    local players = Review.Players(f, state.kind)
    if state.sort ~= "amount" then
      local key = state.sort
      table.sort(players, function(a, b)
        if a[key] == b[key] then
          return a.amount > b.amount
        elseif key == "alive" then
          return a.alive > b.alive
        end
        return (a[key] or math.huge) < (b[key] or math.huge)
      end)
    end
    local rows = {}
    for n, p in ipairs(players) do
      rows[n] = {
        cells = {
          Class(p.class, p.name) .. (p.you and Kit.Color("dim", "  you") or ""),
          {
            counts and Number(p.amount) or Number(p.perSecond) .. " /s",
            bar = p.share,
            color = Parts.ClassColor(p.class),
          },
          counts and "" or Number(p.alive),
          Number(p.amount),
          p.died and Clock(p.died) or "-",
        },
        picked = p.you,
        click = function()
          open("player", { player = p.raider, playerName = p.name })
        end,
      }
    end
    page.table:Set(rows, state.kind, f.meter and "None in this fight." or "The damage meter gave no numbers.")
    return "Click a column to sort, a player to open them", "While alive: up to their death, for each second they lived"
  end
end

-- ------------------------------------------------------------------------------------------------ player

local function spellTable(page, title, x, y, w, h)
  local head = heading(page, title)
  head:SetPoint("TOPLEFT", x, y)
  local t =
    Parts.Table(page, { { "Spell", 40 }, { "Share", 26 }, { "Amount", 17, "RIGHT" }, { "Per second", 17, "RIGHT" } })
  t:SetPoint("TOPLEFT", x, y - 18)
  t:SetSize(w, h)
  function t:Fill(source, seconds, none)
    local rows, total = {}, 0
    for _, s in ipairs(source and source.spells or {}) do
      total = total + s[2]
    end
    for n, s in ipairs(source and source.spells or {}) do
      rows[n] = {
        cells = {
          { (Parts.Spell(s[1])), spell = s[1] },
          { ("%d%%"):format(s[2] / total * 100 + 0.5), bar = s[2] / source.spells[1][2] },
          Number(s[2]),
          Number(s[2] / seconds),
        },
        tip = spellTip(s[1]),
      }
    end
    head.note:SetText(source and Number(source.amount or 0) or "")
    self:Set(rows, source, none)
  end
  return t
end

function pages.player(page)
  page.strip = strip(page)
  page.name = Kit.Text(page, { size = 16, bold = true })
  page.name:SetPoint("TOPLEFT", 0, -40)
  page.note = Kit.Text(page, { size = 11, color = "dim" })
  page.note:SetPoint("BOTTOMLEFT", page.name, "BOTTOMRIGHT", 10, 1)
  local half = (Window.W - 22 - 12) / 2
  page.damage = spellTable(page, "Damage by spell", 0, -68, half, 202)
  page.healing = spellTable(page, "Healing by spell", half + 12, -68, half, 202)
  page.taken = spellTable(page, "What hit them", 0, -300, half, 185)
  local head = heading(page, "Their pulls on this boss")
  head:SetPoint("TOPLEFT", half + 12, -300)
  page.pulls = Parts.Table(
    page,
    { { "Pull", 30 }, { "Result", 14 }, { "Damage /s alive", 28, "RIGHT" }, { "Healing /s alive", 28, "RIGHT" } }
  )
  page.pulls:SetPoint("TOPLEFT", half + 12, -318)
  page.pulls:SetSize(half, 185)
  return function(f, i, list)
    page.strip:Set(f, i, list)
    if not state.player then -- you, until someone is picked
      for _, p in ipairs(Review.Players(f, "DamageDone")) do
        if p.you then
          state.player, state.playerName = p.raider, p.name
        end
      end
    end
    local p = state.player and Review.Player(f, state.player)
    page.name:SetText(p and Class(p.class, p.name) or Kit.Color("dim", "Not in this fight"))
    local lived = p and p.died or Review.Length(f)
    page.note:SetText(p and (p.died and "died at " .. Clock(p.died) or "alive to the end") or "")
    lived = math.max(1, lived)
    page.damage:Fill(p and p.DamageDone, lived, "No damage.")
    page.healing:Fill(p and p.HealingDone, lived, "No healing.")
    page.taken:Fill(p and p.DamageTaken, lived, "Nothing.")
    local rows = {}
    for j = #list, 1, -1 do
      local g = list[j]
      local raider = p and g.name == f.name and Review.Named(g, p.name)
      local q = raider and Review.Player(g, raider)
      if q then
        local alive = math.max(1, q.died or Review.Length(g))
        rows[#rows + 1] = {
          cells = {
            ("%s · %d"):format(g.at:sub(6, 10), Review.Pull(list, j)),
            result(g),
            Number((q.DamageDone and q.DamageDone.amount or 0) / alive),
            Number((q.HealingDone and q.HealingDone.amount or 0) / alive),
          },
          picked = g == f,
          click = function()
            pick(g)
            open("player", { player = raider })
          end,
        }
      end
    end
    page.pulls:Set(rows, p and p.name .. f.name, "")
    return "Per second: while alive. Pick another player on the Raid tab",
      "Totals only: the game gives no casts or uptime"
  end
end

-- ------------------------------------------------------------------------------------------------ the window

local function create()
  local f = CreateFrame("Frame", "FightReviewWindow", UIParent, "BackdropTemplate")
  Kit.Window(f, false)
  f:SetSize(Window.W, Window.H)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:Hide()
  table.insert(UISpecialFrames, "FightReviewWindow") -- Escape closes it

  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(36)
  Kit.Chrome(bar)
  Kit.Line(bar, "BOTTOM", "frameLit")
  Kit.Line(bar, "LEFT", Kit.Accent(), 4)
  local title = Kit.Text(bar, { font = "display", size = 15, color = "heading" })
  title:SetPoint("LEFT", 14, 0)
  title:SetText("Fight Review")
  local close = Parts.Button(bar, "x", function()
    f:Hide()
  end)
  close:SetPoint("RIGHT", -6, 0)

  f.tabs = {}
  local x = 11
  for _, t in ipairs(TABS) do
    local b = CreateFrame("Button", nil, f)
    b.text = Kit.Text(b, { size = 12, justify = "CENTER" })
    b.text:SetPoint("CENTER")
    b.text:SetText(t[2])
    b:SetSize(math.ceil(b.text:GetStringWidth() or 40) + 20, 28)
    b:SetPoint("TOPLEFT", x, -37)
    b.line = Kit.Line(b, "BOTTOM", Kit.Accent(), 2)
    b:SetScript("OnClick", function()
      open(t[1])
    end)
    x = x + b:GetWidth() + 2
    f.tabs[t[1]] = b
  end
  local status = CreateFrame("Frame", nil, f)
  status:SetPoint("BOTTOMLEFT", 1, 1)
  status:SetPoint("BOTTOMRIGHT", -1, 1)
  status:SetHeight(26)
  Kit.Chrome(status)
  Kit.Line(status, "TOP", "frame")
  f.left = Kit.Text(status, { size = 11, color = "dim" })
  f.left:SetPoint("LEFT", 12, 0)
  f.right = Kit.Text(status, { size = 11, color = "dim", justify = "RIGHT" })
  f.right:SetPoint("RIGHT", -12, 0)

  f.pages, f.draw = {}, {}
  for _, t in ipairs(TABS) do
    local page = CreateFrame("Frame", nil, f)
    page:SetPoint("TOPLEFT", 11, -75)
    page:SetPoint("BOTTOMRIGHT", -11, 37)
    f.pages[t[1]] = page
    f.draw[t[1]] = pages[t[1]](page)
  end
  return f
end

function Window.Draw()
  if not (frame and frame:IsShown()) then
    return
  end
  local f, i, list = current()
  if not f then
    state.tab = "fights"
  end
  for key, page in pairs(frame.pages) do
    page:SetShown(key == state.tab)
    local b = frame.tabs[key]
    b.line:SetShown(key == state.tab)
    Kit.SetColor(b.text, key == state.tab and "heading" or f and "tabIdle" or "controlLine")
    b:EnableMouse(f ~= nil)
  end
  local left, right = frame.draw[state.tab](f, i, list)
  local problem = Recorder.Problem()
  frame.left:SetText(problem and Kit.Color("down", "Fights can't be saved: " .. problem) or left)
  frame.right:SetText(problem and "" or right)
end

function Window.Toggle()
  frame = frame or create()
  Window.frame = frame
  frame:SetShown(not frame:IsShown())
  Window.Draw()
end

Recorder.OnSave = function()
  Window.Draw()
end

-- ------------------------------------------------------------------------------------------------ commands

--   /fights         the window            /fights last    saves the latest fight of any kind: a test without a raid
--   /fights status  can fights be saved?  /fights log     the game's combat log on or off with the raid
--   /fights clear   forgets every fight
_G.SLASH_FIGHTREVIEW1 = "/fights"
_G.SLASH_FIGHTREVIEW2 = "/fightreview"
SlashCmdList.FIGHTREVIEW = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "last" then
    Recorder.Last()
  elseif cmd == "status" then
    Recorder.Status()
  elseif cmd == "log" then
    Recorder.ToggleLog()
  elseif cmd == "clear" then
    Recorder.Clear()
    Recorder.Say("every saved fight is gone.")
    Window.Draw()
  else
    Window.Toggle()
  end
end

function _G.FightReview_OnAddonCompartmentClick()
  Window.Toggle()
end
