-- LOLA's three loadouts, built from a scale and the item data:
--   raid: the best of everything in the current phase
--   preRaid: no raid drops
--   lowEffort: quests, dungeon drops, vendors (Booty Bay badges among them) and crafting
-- Only items the character can use, its build fights with and not made for a role its class does not have
-- (Core/Usable.lua). A crafted item that binds on pickup
-- counts only when the character has its profession. PvP items only when asked. A set's pieces go in when their
-- bonuses make up for what they replace (opts.bonuses, Gear.Bonuses). Pure.
local _, ns = ...

local Recommend = {}
ns.Recommend = Recommend

Recommend.STAGES = { "raid", "preRaid", "lowEffort" }

local DUNGEON, RAID = 1, 2 -- WoWSims' drop difficulty

-- Source(src, stage, opts, item) -> whether this one source puts the item in the stage
local function source(src, stage, opts, item)
  local kind = src[1]
  local side = (kind == "q" or kind == "v" or kind == "r") and src[4] ~= 0 and src[4] or nil
  if side and opts.faction and side ~= opts.faction then
    return false -- the other faction's quest or vendor
  end
  if kind == "q" or kind == "v" then
    return true
  elseif kind == "d" then
    if src[4] == RAID then
      return stage == "raid"
    elseif src[4] == DUNGEON then
      return true
    end
    return stage ~= "lowEffort" -- world drops: luck, not effort
  elseif kind == "c" then
    local bop = opts.isBoP and opts.isBoP(item.id)
    return not bop or (opts.professions or {})[src[2]] == true
  elseif kind == "r" then
    return stage ~= "lowEffort"
  end
  return false -- "p": PvP, handled by the caller
end

-- Allowed(item, stage, opts) -> whether the item belongs to the stage
function Recommend.Allowed(item, stage, opts)
  if item.gone or item.phase > (opts.phase or 1) or (item.raid and stage ~= "raid") then
    return false
  end
  if opts.exists and not opts.exists(item.id) then
    return false -- in WoWSims' data, not in this game client
  end
  if #item.sources == 0 then
    return stage == "raid" -- no known source: nearly always raid loot (the last bosses, tier tokens)
  end
  for _, src in ipairs(item.sources) do
    if src[1] == "p" and not opts.pvp then
      return false -- a PvP reward, whatever else sells it
    elseif src[1] == "r" and stage == "lowEffort" then
      return false -- a reputation reward: its vendor sells it only after the grind
    end
  end
  for _, src in ipairs(item.sources) do
    if source(src, stage, opts, item) or (src[1] == "p" and opts.pvp) then
      return true
    end
  end
  return false
end

local SINGLE = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 15, 18 }
local PAIRS = { INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 } }
local MAIN = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }
local OFF = { INVTYPE_WEAPONOFFHAND = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true }

local function top(list, n)
  table.sort(list, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return a.item.id < b.item.id
  end)
  local out = {}
  for _, entry in ipairs(list) do
    if #out == n then
      break
    end
    local dup = false
    for _, kept in ipairs(out) do
      dup = dup or kept.item.id == entry.item.id
    end
    if not dup then
      out[#out + 1] = entry
    end
  end
  return out
end

-- Candidates(scale, items, stage, opts) -> what the stage allows, scored and grouped by where it goes:
-- { slots = { [slot] = { entry } }, pairs = { [equipLoc] = { entry } }, mains, offs, twos, learn = { [item] = type } }
-- entry = { item, score }. opts: { class, level, phase, professions = { [WoWSims profession] = true },
-- isBoP = function(id), knows = function(weaponType, twoHanded), pvp, bonuses = Gear.Bonuses' answer,
-- weapons = Usable.WeaponsFor's answer }.
function Recommend.Candidates(scale, items, stage, opts)
  local who = { class = opts.class, faction = opts.faction, level = opts.level, knows = opts.knows }
  local c = { slots = {}, pairs = {}, mains = {}, offs = {}, twos = {}, learn = {} }
  local dual = ns.Usable.CanDualWield(opts.class, opts.level)
  for _, item in ipairs(items) do
    local ok, learn = ns.Usable.Check(item, who)
    local fits = not ns.Usable.Misfit(item, opts.weapons) and not ns.Usable.OtherRole(item, opts.class)
    if ok and fits and Recommend.Allowed(item, stage, opts) then
      c.learn[item] = learn
      local loc = item.equipLoc
      local slots = ns.Gear.SLOTS[loc]
      if PAIRS[loc] then
        c.pairs[loc] = c.pairs[loc] or {}
        table.insert(c.pairs[loc], { item = item, score = ns.Gear.ItemScore(scale, item, PAIRS[loc][1]) })
      elseif loc == "INVTYPE_2HWEAPON" then
        c.twos[#c.twos + 1] = { item = item, score = ns.Gear.ItemScore(scale, item, 16) }
      elseif MAIN[loc] or OFF[loc] then
        if MAIN[loc] then
          c.mains[#c.mains + 1] = { item = item, score = ns.Gear.ItemScore(scale, item, 16) }
        end
        if OFF[loc] or (loc == "INVTYPE_WEAPON" and dual) then
          c.offs[#c.offs + 1] = { item = item, score = ns.Gear.ItemScore(scale, item, 17) }
        end
      elseif slots then
        local slot = slots[1]
        c.slots[slot] = c.slots[slot] or {}
        table.insert(c.slots[slot], { item = item, score = ns.Gear.ItemScore(scale, item, slot) })
      end
    end
  end
  return c
end

local LOC_OF = { [11] = "INVTYPE_FINGER", [12] = "INVTYPE_FINGER", [13] = "INVTYPE_TRINKET", [14] = "INVTYPE_TRINKET" }

-- Choices(c, slot, n, around?) -> the n best for a slot, best first:
-- { items = { item, ... }, score, learn = { type, ... } }.
-- The weapon slots (16, 17) rank what fills both hands: each two-hander against main hand + off hand pairs.
-- around = { gear, scale, bonuses }: each score also counts what the choice does to that gear's set bonuses, so a
-- tier piece in a loadout with the rest of its set ranks with its share of the bonus.
function Recommend.Choices(c, slot, n, around)
  n = n or 30
  local out = {}
  -- what the choice does to the set bonuses of the gear around it: a tier piece keeps (or brings) its bonus
  local function setChange(items)
    if not (around and around.bonuses) then
      return 0
    end
    local gear = {}
    for s, it in pairs(around.gear) do
      gear[s] = it
    end
    local slots = (slot == 16 or slot == 17) and { 16, 17 } or { slot }
    for _, s in ipairs(slots) do
      gear[s] = nil
    end
    local without = ns.Gear.SetValue(around.scale, gear, around.bonuses)
    for i, it in ipairs(items) do
      gear[slots[i]] = it
    end
    return ns.Gear.SetValue(around.scale, gear, around.bonuses) - without
  end
  local function add(score, ...)
    local row = { items = { ... }, learn = {} }
    row.score = score + setChange(row.items)
    for _, item in ipairs(row.items) do
      row.learn[#row.learn + 1] = c.learn[item]
    end
    out[#out + 1] = row
  end
  if slot == 16 or slot == 17 then
    for _, e in ipairs(top(c.twos, n)) do
      add(e.score, e.item)
    end
    local mains, offs = top(c.mains, n), top(c.offs, n + 1)
    for _, m in ipairs(mains) do
      for _, o in ipairs(offs) do
        if o.item.id ~= m.item.id then
          add(m.score + o.score, m.item, o.item)
        end
      end
      if #offs == 0 then
        add(m.score, m.item)
      end
    end
  else
    for _, e in ipairs(top(c.pairs[LOC_OF[slot]] or c.slots[slot] or {}, n)) do
      add(e.score, e.item)
    end
  end
  table.sort(out, function(a, b)
    if a.score ~= b.score then
      return a.score > b.score
    end
    return a.items[1].id < b.items[1].id
  end)
  for i = #out, n + 1, -1 do
    out[i] = nil
  end
  return out
end

-- Build(scale, items, stage, opts) -> gear, score, learn
-- gear: { [slot] = item }; learn: { [slot] = weapon type to train } for weapons the character has not trained yet.
-- c: Candidates' answer, when the caller has it already.
function Recommend.Build(scale, items, stage, opts, c)
  c = c or Recommend.Candidates(scale, items, stage, opts)
  local bySlot, pairsOf, mains, offs, twos, learnOf = c.slots, c.pairs, c.mains, c.offs, c.twos, c.learn

  local gear, total = {}, 0
  local function put(slot, entry)
    gear[slot] = entry.item
    total = total + entry.score
  end
  for _, slot in ipairs(SINGLE) do
    local best = top(bySlot[slot] or {}, 1)[1]
    if best then
      put(slot, best)
    end
  end
  for loc, slots in pairs(PAIRS) do
    for i, entry in ipairs(top(pairsOf[loc] or {}, 2)) do
      put(slots[i], entry)
    end
  end

  -- both hands: the best two-hander against the best main hand + off hand pair (two different items)
  local two = top(twos, 1)[1]
  local main = top(mains, 1)[1]
  local off
  for _, entry in ipairs(top(offs, 2)) do
    if not off and (not main or entry.item.id ~= main.item.id) then
      off = entry
    end
  end
  local pairScore = (main and main.score or 0) + (off and off.score or 0)
  if two and (two.score >= pairScore or not main) then
    put(16, two)
  else
    if main then
      put(16, main)
    end
    if off then
      put(17, off)
    end
  end

  gear = Recommend.Limits(scale, gear, c)
  if opts.bonuses or ns.Scales.Caps(scale) then
    gear = Recommend.Improve(scale, gear, c, opts.bonuses)
  end
  total = ns.Gear.Score(scale, gear, opts.bonuses)

  local learn = {}
  for slot, item in pairs(gear) do
    learn[slot] = learnOf[item]
  end
  return gear, total, learn
end

local function limited(item, category)
  return item.limit ~= nil and item.limit[1] == category
end

-- Limits(scale, gear, c) -> gear within each limit category (Unique-Equipped: one Watchers' signet, two crafted
-- tier 1 pieces): while one is over, the piece whose swap costs least goes, for its slot's best piece outside the
-- category that is not worn already
function Recommend.Limits(scale, gear, c)
  local function count(category)
    local n = 0
    for _, it in pairs(gear) do
      n = n + (limited(it, category) and 1 or 0)
    end
    return n
  end
  local function choices(slot)
    if slot == 11 or slot == 12 then
      return c.pairs.INVTYPE_FINGER
    elseif slot == 13 or slot == 14 then
      return c.pairs.INVTYPE_TRINKET
    elseif slot == 16 then
      return c.mains
    elseif slot == 17 then
      return c.offs
    end
    return c.slots[slot]
  end
  local function worn(id, but)
    for slot, it in pairs(gear) do
      if slot ~= but and it.id == id then
        return true
      end
    end
    return false
  end
  for _ = 1, 20 do
    local over
    for _, it in pairs(gear) do
      if it.limit and count(it.limit[1]) > it.limit[2] then
        over = it.limit[1]
      end
    end
    if not over then
      break
    end
    local swap, loss
    for slot, it in pairs(gear) do
      if limited(it, over) then
        local now = ns.Gear.ItemScore(scale, it, slot)
        local here, cost = nil, now -- nothing better to put there: the slot stays empty
        for _, e in ipairs(choices(slot) or {}) do
          local ok = not limited(e.item, over) and not worn(e.item.id, slot)
          ok = ok and not (e.item.limit and count(e.item.limit[1]) >= e.item.limit[2])
          local c2 = now - ns.Gear.ItemScore(scale, e.item, slot)
          if ok and c2 < cost then
            here, cost = e.item, c2
          end
        end
        if not loss or cost < loss then
          swap, loss = { slot = slot, item = here }, cost
        end
      end
    end
    gear[swap.slot] = swap.item
  end
  return gear
end

local function copy(gear)
  local out = {}
  for slot, item in pairs(gear) do
    out[slot] = item
  end
  return out
end

-- setSwaps(setId, gear, pieces, score) -> the set's best pieces for the armour slots without one, cheapest swap
-- first: { { slot, item, loss } }
local function setSwaps(setId, gear, pieces, score)
  local swaps = {}
  for slot, entry in pairs(pieces[setId]) do
    local now = gear[slot]
    if not now or now.setId ~= setId then
      swaps[#swaps + 1] = { slot = slot, item = entry.item, loss = (now and score(now, slot) or 0) - entry.score }
    end
  end
  table.sort(swaps, function(a, b)
    if a.loss ~= b.loss then
      return a.loss < b.loss
    end
    return a.slot < b.slot
  end)
  return swaps
end

local OTHERS = { 11, 12, 13, 14, 16, 17 } -- the slots two items share a list for, and their other half
local TWIN = { [11] = 12, [12] = 11, [13] = 14, [14] = 13, [16] = 17, [17] = 16 }
local PAIR_DEPTH = 6 -- of each slot's best items, how many are tried two slots at a time

-- Improve(scale, gear, c, bonuses) -> gear with better pieces while there are any, as the whole set scores (c:
-- Candidates' answer):
-- a set's pieces in, as many as pay for what they replace; a set out, for each slot's best piece without it; one
-- piece for another of its slot's best (a stat past its cap counts nothing, so the second best may win); and two
-- pieces at once. Again from the start after a round that found something, since one set may make room for another.
-- Never past a limit category.
function Recommend.Improve(scale, gear, c, bonuses)
  local bySlot = c.slots
  local best = ns.Gear.Score(scale, gear, bonuses)
  local least = math.abs(best) * 1e-4 -- a smaller gain is none: a share, so the answer is the same in any unit
  local scores = {}
  local function score(item, slot)
    scores[item] = scores[item] or ns.Gear.ItemScore(scale, item, slot)
    return scores[item]
  end

  local firsts, pieces, ids = {}, {}, {} -- each slot's best items; each set's best piece per slot; the set ids
  for _, slot in ipairs(SINGLE) do
    firsts[slot] = top(bySlot[slot] or {}, 8)
    for _, entry in ipairs(bonuses and bySlot[slot] or {}) do
      local setId = entry.item.setId
      if setId and bonuses[setId] then
        if not pieces[setId] then
          pieces[setId], ids[#ids + 1] = {}, setId
        end
        local now = pieces[setId][slot]
        if not now or entry.score > now.score then
          pieces[setId][slot] = entry
        end
      end
    end
  end
  table.sort(ids) -- the same answer every time
  local others = {}
  for _, slot in ipairs(OTHERS) do
    local list = slot == 16 and c.mains or slot == 17 and c.offs or c.pairs[LOC_OF[slot]]
    others[slot] = top(list or {}, 12)
  end

  -- whether an item's worth depends on the rest of the gear
  local function special(item)
    return item ~= nil and (item.limit ~= nil or item.setId ~= nil and pieces[item.setId] ~= nil)
  end

  local found
  local function keep(try)
    if ns.Gear.WithinLimits(try) then
      local total = ns.Gear.Score(scale, try, bonuses)
      if total > best + least then
        best, gear, found = total, copy(try), true
      end
    end
  end

  for _ = 1, 8 do
    found = false
    for _, setId in ipairs(ids) do
      local try = copy(gear)
      for _, swap in ipairs(setSwaps(setId, gear, pieces, score)) do
        local before = try[swap.slot]
        try[swap.slot] = swap.item
        if ns.Gear.WithinLimits(try) then
          keep(try)
        else
          try[swap.slot] = before
        end
      end
    end
    for _, setId in ipairs(ids) do
      local try, worn = copy(gear), false
      for _, slot in ipairs(SINGLE) do
        if try[slot] and try[slot].setId == setId then
          worn, try[slot] = true, nil
          for _, entry in ipairs(firsts[slot]) do
            try[slot] = entry.item
            if entry.item.setId ~= setId and ns.Gear.WithinLimits(try) then
              break
            end
            try[slot] = nil
          end
        end
      end
      if worn then
        keep(try)
      end
    end
    for _, slot in ipairs(SINGLE) do
      for _, entry in ipairs(firsts[slot]) do
        if entry.item ~= gear[slot] then
          local try = copy(gear)
          try[slot] = entry.item
          keep(try)
        end
      end
    end
    -- rings, trinkets and a weapon in either hand: a stat past its cap counts nothing on them either
    for _, slot in ipairs(OTHERS) do
      if gear[slot] and gear[slot].equipLoc ~= "INVTYPE_2HWEAPON" then
        for _, entry in ipairs(others[slot]) do
          local twin = gear[TWIN[slot]]
          if entry.item ~= gear[slot] and not (twin and twin.id == entry.item.id) then
            local try = copy(gear)
            try[slot] = entry.item
            keep(try)
          end
        end
      end
    end
    -- two at once, when nothing alone helps: one set piece for another, or which slot a limited item goes in
    for i = 1, found and 0 or #SINGLE do
      for j = i + 1, #SINGLE do
        local a, b = SINGLE[i], SINGLE[j]
        local leaving = special(gear[a]) or special(gear[b])
        local try = copy(gear)
        for x = 1, math.min(PAIR_DEPTH, #firsts[a]) do
          for y = 1, math.min(PAIR_DEPTH, #firsts[b]) do
            local one, two = firsts[a][x].item, firsts[b][y].item
            if leaving or special(one) or special(two) then
              try[a], try[b] = one, two
              keep(try)
            end
          end
        end
      end
    end
    if not found then
      break
    end
  end
  return gear
end
