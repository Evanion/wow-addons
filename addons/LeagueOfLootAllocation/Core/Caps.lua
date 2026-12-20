-- Caps (boards "Caps under the model", "Caps on the character window"): where gear stands against its scale's caps,
-- talents and race in (Scales.Caps, Talents). Hit and expertise in % of the cap and rating short, defense in skill;
-- a shield tank's crushing blows from the character sheet's miss, dodge, parry and block. Pure.
local _, ns = ...

local Caps = {}
ns.Caps = Caps

Caps.ORDER = { "hit", "expertise", "defense" }
Caps.LABELS = { hit = "Hit", expertise = "Expertise", defense = "Defense" }
Caps.BASE_DEFENSE = 300 -- a level 60's defense skill
Caps.CRUSH = 102.4 -- miss, dodge, parry and block against a level 63 boss push crushing blows off the table

local function pct(n)
  local s = ("%.1f"):format(n)
  return (s:gsub("%.0$", ""))
end

-- Enchanted(gear) -> { [slot] = enchant's effect id } of items the character has, from their links
function Caps.Enchanted(gear)
  local out = {}
  for slot, it in pairs(gear) do
    local id = it.link and tonumber(it.link:match("item:%d+:(%d+)"))
    out[slot] = id ~= 0 and id or nil
  end
  return out
end

-- Lines(stat, parts, cap, base) -> the row's tooltip: what the total is made of, { { left, right? }, ... }. parts =
-- { items, enchants, sets } in rating; base = the cap before talents and race
function Caps.Lines(stat, parts, cap, base)
  local per = ns.Stats.PER_PCT[stat] or 1
  local function show(n)
    return stat == "defense" and ("%d"):format(n) or pct(n / per) .. "%"
  end
  local lines = { { Caps.LABELS[stat] } }
  if stat == "defense" then
    lines[#lines + 1] = { "Level 60", show(Caps.BASE_DEFENSE) }
  end
  lines[#lines + 1] = { "Items", show(parts.items) }
  lines[#lines + 1] = { "Enchants", show(parts.enchants) }
  lines[#lines + 1] = { "Set bonuses", show(parts.sets) }
  if base and base > cap then
    lines[#lines + 1] = { "Cap, without talents and race", show(base) }
    lines[#lines + 1] = { "Talents and race give", show(base - cap) }
  end
  return lines
end

-- Status(scale, gear, bonuses, worn, enchants) -> { { stat, label, have, cap, ok, haveText, note, lines } } in
-- Caps.ORDER (lines: the tooltip, Caps.Lines), or {} (no caps). worn = { [slot] = enchant's effect id }, enchants =
-- LOLA_Data.enchants: their stats count too.
function Caps.Status(scale, gear, bonuses, worn, enchants)
  local caps = ns.Scales.Caps(scale)
  if not caps then
    return {}
  end
  local totals = ns.Gear.Totals(caps, gear, bonuses)
  local items, unenchanted = ns.Gear.Totals(caps, gear), {}
  for stat, n in pairs(totals) do
    unenchanted[stat] = n
  end
  for slot, id in pairs(worn or {}) do
    local e = gear[slot] and enchants and enchants[id]
    local stats = e and ns.Stats.FromData(e.st) or {}
    for stat in pairs(caps) do
      totals[stat] = totals[stat] + (stats[stat] or 0)
    end
  end
  local out = {}
  for _, stat in ipairs(Caps.ORDER) do
    local cap = caps[stat]
    if cap then
      local have = totals[stat] or 0
      local ok = have >= cap
      local row = { stat = stat, label = Caps.LABELS[stat], have = have, cap = cap, ok = ok }
      if stat == "defense" then
        row.haveText = ("%d of %d"):format(Caps.BASE_DEFENSE + have, Caps.BASE_DEFENSE + cap)
        row.note = ok and "crit immune" or ("%d short"):format(math.ceil(cap - have))
      else
        local per = ns.Stats.PER_PCT[stat] or 1
        row.haveText = ("%s%% of %s%%"):format(pct(have / per), pct(cap / per))
        row.note = ok and "reached" or ("%d short"):format(math.ceil(cap - have))
      end
      local parts = { items = items[stat], enchants = have - unenchanted[stat], sets = unenchanted[stat] - items[stat] }
      row.lines = Caps.Lines(stat, parts, cap, (ns.Scales.CAPS[scale.specId or 0] or {})[stat])
      out[#out + 1] = row
    end
  end
  return out
end

-- Text(scale) -> the Scales tab's line: the scale's caps (before talents), and what counts past them
function Caps.Text(scale)
  local caps = scale and ns.Scales.Caps(scale)
  local K = ns.Kit
  local parts = {}
  for _, stat in ipairs(Caps.ORDER) do
    local cap = caps and caps[stat]
    if cap then
      local text = stat == "defense" and ("defense %d"):format(Caps.BASE_DEFENSE + cap)
        or ("%s %s%%"):format(Caps.LABELS[stat]:lower(), pct(cap / (ns.Stats.PER_PCT[stat] or 1)))
      parts[#parts + 1] = K.Color("text", text)
    end
  end
  local list = #parts > 0 and table.concat(parts, ", ") or (K.Color("text", "none") .. ", healers have none")
  return "Caps: "
    .. list
    .. ". Past a cap a stat counts nothing, except hit with two weapons (a third, to 27%) and a tank's expertise "
    .. "(half, to 14%)."
end

-- Crushing(defense, dodge, parry, block) -> the crushing-blow row for a shield tank: defense skill, the others in %
function Caps.Crushing(defense, dodge, parry, block)
  local avoid = 5 + (defense - Caps.BASE_DEFENSE) * 0.04 + dodge + parry + block
  local ok = avoid >= Caps.CRUSH
  return {
    stat = "crushing",
    label = "Crushing",
    have = avoid,
    cap = Caps.CRUSH,
    ok = ok,
    haveText = ("%.1f%% of %.1f%%"):format(avoid, Caps.CRUSH),
    lines = {
      { "Crushing" },
      { "Boss misses you", ("%.1f%%"):format(5 + (defense - Caps.BASE_DEFENSE) * 0.04) },
      { "Dodge", ("%.1f%%"):format(dodge) },
      { "Parry", ("%.1f%%"):format(parry) },
      { "Block", ("%.1f%%"):format(block) },
    },
    note = ok and "immune" or ("%.1f%% short"):format(Caps.CRUSH - avoid),
  }
end

-- Box(id, rows, title, sub) -> a layout tree: the caps, one line each, green when reached, red with what is short;
-- a row's tooltip says what its number is made of
function Caps.Box(id, rows, title, sub)
  local kids = {
    {
      id = id .. ".head",
      type = "row",
      props = { padX = 8, gap = 8, align = "center" },
      meta = { h = 22 },
      children = {
        { id = id .. ".title", type = "text", props = { text = title, bold = true, color = "heading" } },
        {
          id = id .. ".sub",
          type = "text",
          props = { text = sub or "", size = 11, color = "dim", justify = "RIGHT" },
          meta = { grow = 1 },
        },
      },
    },
  }
  for i, r in ipairs(rows) do
    local rid = id .. "." .. i
    kids[#kids + 1] = {
      id = rid,
      type = "tiprow",
      props = { padX = 8, gap = 8, align = "center", lines = r.lines },
      meta = { h = 20 },
      children = {
        { id = rid .. ".label", type = "text", props = { text = r.label, color = "soft" }, meta = { w = 72 } },
        { id = rid .. ".have", type = "text", props = { text = r.haveText, color = "text" }, meta = { w = 100 } },
        {
          id = rid .. ".note",
          type = "text",
          props = { text = r.note, color = r.ok and "up" or "down", justify = "RIGHT" },
          meta = { grow = 1 },
        },
      },
    }
  end
  return {
    id = id,
    type = "box",
    props = { fill = "panel", line = "line" },
    meta = { h = 32 + 20 * #rows },
    children = kids,
  }
end
