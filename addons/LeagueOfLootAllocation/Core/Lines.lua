-- LOLA's lines on an item's tooltip, as on the Tooltip board: written like the game's own. A heading, then one
-- statement a line in one of the game's colours: the change for each set, and what to know about that number. How it
-- came about is for Shift (opts.detail). Pure: returns { text, color, indent? } rows; the game layer adds them.
local _, ns = ...

local Lines = {}
ns.Lines = Lines

-- the game's tooltip colours, the same in every theme
Lines.COLOR = {
  yellow = "ffd100",
  green = "00ff00",
  red = "ff2020",
  gray = "808080",
  white = "ffffff",
}
Lines.INDENT = 10

local function number(n)
  return ("%.1f"):format(n)
end

local function change(row, who)
  if row.misfit then
    return ("%s: %s"):format(who, row.misfit), Lines.COLOR.gray
  elseif row.needsMain then
    return who .. ": needs a main hand", Lines.COLOR.gray
  elseif row.delta > 0.05 then
    local text = ("+%s %s"):format(number(row.delta), who)
    -- a share of next to nothing says nothing
    if row.pct and row.pct <= 100 then
      text = text .. (" (%d%%)"):format(math.floor(row.pct + 0.5))
    end
    return text, Lines.COLOR.green
  elseif row.delta < -0.05 then
    return ("-%s %s"):format(number(-row.delta), who), Lines.COLOR.red
  end
  return who .. ": no change", Lines.COLOR.gray
end

-- Build(item, rows, opts) -> lines
-- opts = { nameOf = function(item) -> name, setName = function(setId) -> name?, setSize = function(setId) -> n?,
--          needs = function(row) -> Upgrade.Needs' answer?, lost = function(row) -> Gear.Lost's answer?,
--          source = text?, detail = whether Shift is held }
function Lines.Build(item, rows, opts)
  local out = {}
  local function add(text, color, indent)
    out[#out + 1] = { text = text, color = Lines.COLOR[color] or color, indent = indent and Lines.INDENT or nil }
  end
  local function setName(setId)
    return opts.setName and opts.setName(setId)
  end

  -- what goes, and how far the set is with it
  local function detail(row)
    local slots, names = {}, {}
    for slot in pairs(row.replaced) do
      slots[#slots + 1] = slot
    end
    table.sort(slots)
    for i, slot in ipairs(slots) do
      local away = row.context.away and row.context.away[slot]
      names[i] = opts.nameOf(row.replaced[slot]) .. (away and " (in your bank)" or "")
    end
    add(#names > 0 and "Replaces " .. table.concat(names, " and ") or "Fills an empty slot", "gray", true)
    local set = row.setWith and row.setWith >= 2 and setName(item.setId)
    if set then
      local size = opts.setSize and opts.setSize(item.setId)
      add(size and ("%s (%d/%d)"):format(set, row.setWith, size) or ("%s (%d)"):format(set, row.setWith), "gray", true)
    end
  end

  -- what to know about the number: a bonus that goes, what the item needs, what it is held with
  local function notes(row)
    for _, lost in ipairs(opts.lost and not row.misfit and not row.needsMain and opts.lost(row) or {}) do
      local name = setName(lost.setId)
      if name then
        local how = not lost.unscored and "counted above"
          or math.abs(lost.value) > 0.05 and "partly counted"
          or "not counted"
        add(("Breaks %s (%d), %s"):format(name, lost.pieces, how), lost.unscored and "yellow" or "gray", true)
      end
    end
    local needs = opts.needs and opts.needs(row)
    if needs and needs.because then
      add(("Thanks to %s (%d)"):format(setName(item.setId) or "its set", needs.because), "gray", true)
    elseif needs then
      local with = needs.talent and ("the %s talent"):format(needs.talent)
        or ("%d more %s"):format(needs.more, setName(item.setId) or "of its set")
      add(("+%s with %s"):format(number(needs.delta), with), "yellow", true)
    end
    if row.with then
      add(("With %s in the main hand"):format(opts.nameOf(row.with)), "gray", true)
    end
    local main = row.replaced[16]
    if
      not row.misfit
      and row.slot == 16
      and item.equipLoc ~= "INVTYPE_2HWEAPON"
      and main
      and main.equipLoc == "INVTYPE_2HWEAPON"
    then
      add("With an empty off hand", "gray", true)
    end
  end

  add("When Equipped", "yellow")
  for _, row in ipairs(rows) do
    local context = row.context
    add(change(row, context.name ~= "" and context.name or ns.Specs.Name(context.spec)))
    if opts.detail then
      detail(row)
    end
    notes(row)
  end
  for _, effect in ipairs(item.effects or {}) do
    if not ns.Procs.Value({ weights = {} }, effect) then
      add("Its effect is not counted", "gray")
      break
    end
  end
  if opts.detail and rows[1] then
    local context = rows[1].context
    local score, effects = ns.Gear.ItemScore(context.scale, item, rows[1].slot or 0)
    add(("Score %s for %s"):format(number(score), ns.Specs.Name(context.spec)), "white")
    if effects > 0 then
      add(("%s of it from its effect, estimated"):format(number(effects)), "gray", true)
    end
    if opts.source then
      add((opts.source:gsub(" \194\183 ", ", ")), "white")
    end
  end
  return out
end
