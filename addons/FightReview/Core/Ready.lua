-- Who had what on at a pull: flask or elixirs, food, and an oil or stone on a weapon. Pure: no frames.
--   Ready.Raid(f, list) -> { { name, class, you, drinks, food, weapon, ready, known }, ... }, those who lacked
--     something first, then those not known; nil when the fight holds no such check. list: every saved fight
--     drinks, food, weapon: { { items = { item ids }, spell?, text? }, ... }; {} = none; nil = not known
--     ready, known: of that night's pulls, how many they had all three in, and how many we know that of
--   Ready.Count(raid, what) -> had, without, notKnown
-- "None" is only said of what was read shortly before the pull: a flask can be drunk after a ready check.
local _, ns = ...

local Ready = {}
ns.Ready = Ready

local FRESH = 60 -- seconds before the pull: a buff that was missing longer ago may have come since
local FRESH_WEAPON = 90 -- weapons are read by inspecting, one raider after the other
local PERMANENT = 1 -- Enum.ItemEnchantType.Permanent
local KINDS = { "drinks", "food", "weapon" }

-- "Sharpened +8 (29 min)" -> "Sharpened +8"
local function bare(line)
  return (line:gsub("%s*%(%d+[^()]*%)%s*$", ""))
end

local function spellName(id)
  return C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
end

-- foodOf(buff, strength) -> the dishes it can be: those of that strength when the game told it, else all that give it
local function foodOf(buff, strength)
  local by = ns.Consumables.food[buff]
  if by[strength] then
    return by[strength]
  end
  local out = {}
  for _, dishes in pairs(by) do
    for _, item in ipairs(dishes) do
      out[#out + 1] = item
    end
  end
  table.sort(out)
  return out
end

-- a dish we don't know the buff of is still food: the game calls them all "Well Fed"
local function wellFed(buff)
  local name = spellName(buff)
  if name then
    for known in pairs(ns.Consumables.food) do
      if spellName(known) == name then
        return true
      end
    end
  end
  return false
end

local function buffs(r)
  if not r.buffs or #r.buffs == 0 then -- no buff at all: more likely that the game told us nothing
    return nil, nil
  end
  local drinks, food = {}, {}
  for _, buff in ipairs(r.buffs) do
    if ns.Consumables.drinks[buff] then
      drinks[#drinks + 1] = { items = ns.Consumables.drinks[buff], spell = buff }
    elseif ns.Consumables.food[buff] then
      food[#food + 1] = { items = foodOf(buff, r.strength and r.strength[buff]), spell = buff }
    elseif wellFed(buff) then
      food[#food + 1] = { items = {}, spell = buff }
    end
  end
  local late = (r.ago or 0) > FRESH
  return not (late and #drinks == 0) and drinks or nil, not (late and #food == 0) and food or nil
end

-- named() -> the name of an oil, stone, poison or scroll = the items: an oil's line is the oil's own name
local function named()
  local out = {}
  for _, items in pairs(ns.Consumables.weapon) do
    local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(items[1])
    if name then
      out[name] = items
    elseif C_Item and C_Item.RequestLoadItemDataByID then
      C_Item.RequestLoadItemDataByID(items[1]) -- not loaded yet: there the next time
    end
  end
  return out
end

-- learn(list) -> what a weapon's line says = the items it can be, also from your own weapons, where the game gives the
-- line and the enchant; and whether it has ever shown the
-- time left on somebody else's weapon: until then, seeing none there says nothing
local function learn(list)
  local texts, shown = named(), false -- an item's name, or what a stone's line says: we learn that from yours
  for _, f in ipairs(list) do
    for _, r in ipairs(f.prep and f.prep.raiders or {}) do
      for _, w in pairs(r.weapons or {}) do
        shown = shown or not r.you and #w.lines > 0
        local own
        for _, e in ipairs(w.enchants or {}) do
          if e[3] ~= PERMANENT then
            own = own == nil and e[1] or false
          end
        end
        if own and #w.lines == 1 then
          texts[bare(w.lines[1])] = ns.Consumables.weapon[own]
        end
      end
    end
  end
  return texts, shown
end

local function weapon(r, texts, shown)
  if not r.weapons then
    return nil
  end
  local out, own = {}, false
  for _, slot in ipairs({ 16, 17 }) do
    local w = r.weapons[slot]
    if w and w.enchants then
      own = true
      for _, e in ipairs(w.enchants) do
        if e[3] ~= PERMANENT then
          local text = w.lines[1] and bare(w.lines[1])
          out[#out + 1] = { items = ns.Consumables.weapon[e[1]] or {}, text = text }
        end
      end
    else
      for _, line in ipairs(w and w.lines or {}) do
        out[#out + 1] = { items = texts[bare(line)] or {}, text = bare(line) }
      end
    end
  end
  if #out == 0 and ((r.weaponsAgo or 0) > FRESH_WEAPON or not (own or shown)) then
    return nil
  end
  return out
end

-- everyone's three for one fight
local function read(f, texts, shown)
  local out = {}
  for _, r in ipairs(f.prep and f.prep.raiders or {}) do
    local p = { name = r.name, class = r.class, you = r.you }
    p.drinks, p.food = buffs(r)
    p.weapon = weapon(r, texts, shown)
    out[#out + 1] = p
  end
  return out
end

-- lacks(p) -> how many of the three they were without, how many we don't know
local function lacks(p)
  local none, unknown = 0, 0
  for _, kind in ipairs(KINDS) do
    if not p[kind] then
      unknown = unknown + 1
    elseif #p[kind] == 0 then
      none = none + 1
    end
  end
  return none, unknown
end

function Ready.Raid(f, list)
  if not f.prep then
    return nil
  end
  local texts, shown = learn(list)
  local ready, known = {}, {}
  for _, g in ipairs(list) do
    if g.prep and (g.at or ""):sub(1, 10) == (f.at or ""):sub(1, 10) then
      for _, p in ipairs(read(g, texts, shown)) do
        local none, unknown = lacks(p)
        if none > 0 or unknown == 0 then
          known[p.name] = (known[p.name] or 0) + 1
          ready[p.name] = (ready[p.name] or 0) + (none == 0 and 1 or 0)
        end
      end
    end
  end
  local out = read(f, texts, shown)
  for _, p in ipairs(out) do
    p.ready, p.known = ready[p.name] or 0, known[p.name] or 0
    p.none, p.unknown = lacks(p)
  end
  table.sort(out, function(a, b)
    if a.none ~= b.none then
      return a.none > b.none
    elseif a.unknown ~= b.unknown then
      return a.unknown > b.unknown
    end
    return a.name < b.name
  end)
  return out
end

function Ready.Count(raid, what)
  local had, without, notKnown = 0, 0, 0
  for _, p in ipairs(raid) do
    if not p[what] then
      notKnown = notKnown + 1
    elseif #p[what] == 0 then
      without = without + 1
    else
      had = had + 1
    end
  end
  return had, without, notKnown
end
