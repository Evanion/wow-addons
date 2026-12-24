-- Gear: a set of equipped items by the game's inventory slot, its score under a scale (set bonuses included), and
-- what an item would change if it went in. Pure: items come from Core/Items.lua, set bonuses from the caller.
--
-- Slots: 1 head, 2 neck, 3 shoulder, 5 chest, 6 waist, 7 legs, 8 feet, 9 wrist, 10 hands, 11-12 fingers,
-- 13-14 trinkets, 15 back, 16 main hand, 17 off hand, 18 ranged or relic (4 shirt and 19 tabard are not scored).
local _, ns = ...

local Gear = {}
ns.Gear = Gear

-- equip location -> the slots it can go in
Gear.SLOTS = {
  INVTYPE_HEAD = { 1 },
  INVTYPE_NECK = { 2 },
  INVTYPE_SHOULDER = { 3 },
  INVTYPE_CHEST = { 5 },
  INVTYPE_ROBE = { 5 },
  INVTYPE_WAIST = { 6 },
  INVTYPE_LEGS = { 7 },
  INVTYPE_FEET = { 8 },
  INVTYPE_WRIST = { 9 },
  INVTYPE_HAND = { 10 },
  INVTYPE_FINGER = { 11, 12 },
  INVTYPE_TRINKET = { 13, 14 },
  INVTYPE_CLOAK = { 15 },
  INVTYPE_WEAPON = { 16, 17 },
  INVTYPE_WEAPONMAINHAND = { 16 },
  INVTYPE_2HWEAPON = { 16 },
  INVTYPE_WEAPONOFFHAND = { 17 },
  INVTYPE_SHIELD = { 17 },
  INVTYPE_HOLDABLE = { 17 },
  INVTYPE_RANGED = { 18 },
  INVTYPE_RANGEDRIGHT = { 18 },
  INVTYPE_THROWN = { 18 },
  INVTYPE_RELIC = { 18 },
}

local DPS_STAT = { [16] = "mainHandDps", [17] = "offHandDps", [18] = "rangedDps" }

-- A main hand's and a ranged weapon's speed count from here (seconds a swing or shot): with a weight above 0, slower
-- adds and faster takes off; below 0 the other way round
Gear.SPEED = 2.6
Gear.RANGED_SPEED = 2.8

-- TypeBonus(scale, item, slot) -> what a talent adds for the weapon's type (scale.weaponTypes, Core/Talents.lua), or 0
function Gear.TypeBonus(scale, item, slot)
  if not scale.weaponTypes or not item.weaponType or (slot ~= 16 and slot ~= 17) then
    return 0
  end
  local hand = item.equipLoc == "INVTYPE_2HWEAPON" and "two" or slot == 16 and "main" or "off"
  return scale.weaponTypes[hand][item.weaponType] or 0
end

-- ItemScore(scale, item, slot) -> its stats under the scale (those against a creature type as often as the phase's
-- bosses are it), its weapon damage under the slot's weight, a main hand's or ranged weapon's speed, and the
-- estimated value of its effects (Core/Procs.lua); the effects part is also returned on its own
function Gear.ItemScore(scale, item, slot)
  local score = ns.Scales.Score(scale, item.stats)
  if item.against and ns.Raids then -- stats against a creature type, as often as the phase's bosses are it
    item.againstStats = item.againstStats or ns.Raids.Against(item.against, ns.Raids.Current())
    score = score + ns.Scales.Score(scale, item.againstStats)
  end
  local dpsWeight = item.dps and DPS_STAT[slot] and scale.weights[DPS_STAT[slot]]
  if dpsWeight then
    score = score + item.dps * dpsWeight
  end
  if item.dps and item.speed then
    if slot == 16 then
      score = score + (item.speed - Gear.SPEED) * (scale.weights.weaponSpeed or 0)
    elseif slot == 18 then
      score = score + (item.speed - Gear.RANGED_SPEED) * (scale.weights.rangedSpeed or 0)
    end
  end
  local off = slot == 17 and item.dps and item.speed and ns.Scales.OFF_HAND[scale.build or false]
  if off then
    score = score + (item.speed - Gear.SPEED) * off.speed + (item.weaponType == 2 and off.dagger or 0)
  end
  score = score + Gear.TypeBonus(scale, item, slot)
  local effects = 0
  for _, effect in ipairs(item.effects or {}) do
    effects = effects + (ns.Procs.Value(scale, effect, slot, item.speed) or 0)
  end
  return score + effects, effects
end

-- SetPieces(gear) -> { [setId] = pieces worn }
function Gear.SetPieces(gear)
  local counts = {}
  for _, item in pairs(gear) do
    if item.setId then
      counts[item.setId] = (counts[item.setId] or 0) + 1
    end
  end
  return counts
end

-- BonusScore(scale, bonus) -> a set bonus's score: its stats, and the damage a second its effect adds for the
-- scale's build (bonus.damage = { [build or spec] = damage a second }, simulated) at the scale's weight for that
function Gear.BonusScore(scale, bonus)
  local score = ns.Scales.Score(scale, bonus.stats)
  local dps = bonus.damage and (bonus.damage[scale.build or false] or bonus.damage[tostring(scale.specId)])
  return score + (dps and dps * ns.Procs.DamageWeight(scale) or 0)
end

-- WithinLimits(gear) -> whether no limit category (Unique-Equipped) is over
function Gear.WithinLimits(gear)
  local n = {}
  for _, it in pairs(gear) do
    if it.limit then
      local category = it.limit[1]
      n[category] = (n[category] or 0) + 1
      if n[category] > it.limit[2] then
        return false
      end
    end
  end
  return true
end

-- PiecesValue(scale, setId, pieces, bonuses) -> the score of a set's bonuses with that many pieces on
function Gear.PiecesValue(scale, setId, pieces, bonuses)
  local total = 0
  for needed, bonus in pairs(bonuses and bonuses[setId] or {}) do
    if pieces >= needed then
      total = total + Gear.BonusScore(scale, bonus)
    end
  end
  return total
end

-- SetSize(setId, items) -> how many pieces a set has: one per slot, whatever versions a piece comes in (rings and
-- trinkets: two). items = LOLA_Data.items
function Gear.SetSize(setId, items)
  local perType, size = {}, 0
  for _, row in pairs(items or {}) do
    if row.set == setId then
      perType[row.t] = (perType[row.t] or 0) + 1
    end
  end
  for t, n in pairs(perType) do
    size = size + ((t == 11 or t == 12) and math.min(n, 2) or 1)
  end
  return size
end

-- SetValue(scale, gear, bonuses) -> the score of every set bonus the gear has on.
-- bonuses = Gear.Bonuses' answer: { [setId] = { [pieces needed] = { stats, damage? } } }.
function Gear.SetValue(scale, gear, bonuses)
  local total = 0
  for setId, pieces in pairs(Gear.SetPieces(gear)) do
    total = total + Gear.PiecesValue(scale, setId, pieces, bonuses)
  end
  return total
end

-- Totals(caps, gear, bonuses) -> { stat = total } of the stats named (caps' keys) over the gear and its set bonuses
function Gear.Totals(caps, gear, bonuses)
  local totals = {}
  for stat in pairs(caps) do
    totals[stat] = 0
  end
  local function add(stats)
    for stat in pairs(caps) do
      totals[stat] = totals[stat] + (stats[stat] or 0)
    end
  end
  for _, item in pairs(gear) do
    add(item.stats or {})
  end
  for setId, pieces in pairs(Gear.SetPieces(gear)) do
    for needed, bonus in pairs(bonuses and bonuses[setId] or {}) do
      if pieces >= needed then
        add(bonus.stats)
      end
    end
  end
  return totals
end

-- Over(scale, gear, bonuses) -> { stat = amount past the cap } for the scale's capped stats (Scales.Caps)
function Gear.Over(scale, gear, bonuses)
  local caps = ns.Scales.Caps(scale)
  if not caps then
    return {}
  end
  local totals = Gear.Totals(caps, gear, bonuses)
  local over = {}
  for stat, cap in pairs(caps) do
    if totals[stat] > cap then
      over[stat] = totals[stat] - cap
    end
  end
  return over
end

-- Score(scale, gear, bonuses) -> every item's score plus the set bonuses on, less what is past a cap
function Gear.Score(scale, gear, bonuses)
  local total = 0
  for slot, item in pairs(gear) do
    total = total + Gear.ItemScore(scale, item, slot)
  end
  local soft = ns.Scales.Soft(scale, gear)
  for stat, amount in pairs(Gear.Over(scale, gear, bonuses)) do
    local w = scale.weights[stat] or 0
    local s = soft[stat]
    local kept = s and math.min(amount, s.width) * s.share or 0 -- past the cap, still worth a share (Scales.SOFT)
    total = total - (amount - kept) * w
  end
  return total + Gear.SetValue(scale, gear, bonuses)
end

local function with(gear, changes)
  local copy = {}
  for slot, item in pairs(gear) do
    copy[slot] = item
  end
  for slot, item in pairs(changes) do
    copy[slot] = item or nil
  end
  return copy
end

local function wornElsewhere(gear, item, slot)
  for other, worn in pairs(gear) do
    if other ~= slot and worn.id == item.id then
      return true
    end
  end
  return false
end

-- The ways the item can go in: { slot, changes = { [slot] = item or false } }
local function options(gear, item, canDualWield)
  local out = {}
  local main = gear[16]
  for _, slot in ipairs(Gear.SLOTS[item.equipLoc] or {}) do
    local changes = { [slot] = item }
    local ok = true
    if item.equipLoc == "INVTYPE_2HWEAPON" then
      changes[17] = false -- a two-hander empties the off hand
    elseif slot == 17 then
      if item.equipLoc == "INVTYPE_WEAPON" and not canDualWield then
        ok = false
      elseif main and main.equipLoc == "INVTYPE_2HWEAPON" then
        changes[16] = false -- an off-hand item takes the two-hander off: a main hand goes with it (Compare)
      end
    end
    if item.unique and wornElsewhere(gear, item, slot) then
      ok = false -- a unique item already in the other ring or trinket slot
    end
    if ok then
      out[#out + 1] = { slot = slot, changes = changes }
    end
  end
  return out
end

local MAIN_HAND = { INVTYPE_WEAPON = true, INVTYPE_WEAPONMAINHAND = true }

-- Compare(scale, gear, item, bonuses, canDualWield, mains?) -> best, or nil when the item cannot go in.
-- best = { slot, delta, before, after, replaced = { [slot] = item }, with?, needsMain? }: the slot where it scores
-- best, against the weaker ring or trinket, a two-hander against main hand and off hand together. An off hand
-- against a two-hander goes with the best one-hand main hand of mains (what the player owns): best.with; with none
-- to pair it with, best.needsMain and no change.
function Gear.Compare(scale, gear, item, bonuses, canDualWield, mains)
  local before = Gear.Score(scale, gear, bonuses)
  local best, lonely
  for _, option in ipairs(options(gear, item, canDualWield)) do
    local tries = { { changes = option.changes } }
    if option.changes[16] == false then
      tries = {}
      for _, main in ipairs(mains or {}) do
        if MAIN_HAND[main.equipLoc] and main.id ~= item.id then
          local changes = with(option.changes, { [16] = main })
          tries[#tries + 1] = { changes = changes, with = main }
        end
      end
      if #tries == 0 then
        lonely = lonely or { slot = option.slot, replaced = { [16] = gear[16] } }
      end
    end
    for _, try in ipairs(tries) do
      local after = Gear.Score(scale, with(gear, try.changes), bonuses)
      if not best or after - before > best.delta then
        local replaced = {}
        for slot in pairs(try.changes) do
          replaced[slot] = gear[slot]
        end
        best = {
          slot = option.slot,
          delta = after - before,
          before = before,
          after = after,
          replaced = replaced,
          with = try.with,
        }
      end
    end
  end
  if not best and lonely then
    return {
      slot = lonely.slot,
      delta = 0,
      before = before,
      after = before,
      replaced = lonely.replaced,
      needsMain = true,
    }
  end
  return best
end

-- Lost(context, item, row, rows) -> the set bonuses that go when the item goes in as Compare says (row.replaced,
-- row.with): { { setId, pieces, value, unscored? } }, by set and pieces. value: what the bonus adds to the gear worn
-- (caps counted), which the row's change already has in it; unscored: it also does what LOLA puts no number on.
-- rows = LOLA_Data.setBonuses
function Gear.Lost(context, item, row, rows)
  local scale, gear, bonuses = context.scale, context.gear, context.bonuses
  local after = {}
  for slot, worn in pairs(gear) do
    after[slot] = row.replaced[slot] == nil and worn or nil
  end
  after[row.slot] = item
  if row.with then
    after[16] = row.with
  end
  local left, out = Gear.SetPieces(after), {}
  for setId, had in pairs(Gear.SetPieces(gear)) do
    for pieces, data in pairs(rows and rows[setId] or {}) do
      if had >= pieces and (left[setId] or 0) < pieces then
        local scored, value = bonuses and bonuses[setId] and bonuses[setId][pieces], 0
        if scored then
          local others, rest = {}, {}
          for id, of in pairs(bonuses) do
            others[id] = of
          end
          for n, bonus in pairs(bonuses[setId]) do
            rest[n] = n ~= pieces and bonus or nil
          end
          others[setId] = rest
          value = Gear.Score(scale, gear, bonuses) - Gear.Score(scale, gear, others)
        end
        local damage = data.dps and (data.dps[scale.build or false] or data.dps[tostring(scale.specId)])
        local lost = { setId = setId, pieces = pieces, value = value, unscored = data.x and not damage or nil }
        if lost.unscored or math.abs(value) > 0.05 then
          out[#out + 1] = lost
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.setId ~= b.setId then
      return a.setId < b.setId
    end
    return a.pieces < b.pieces
  end)
  return out
end

-- Bonuses(data) -> { [setId] = { [pieces] = { stats, damage? } } } from LOLA_Data.setBonuses, read once. stats: the
-- stat part of WoWSims' set bonus spells in LOLA's stat names (against a creature type, as often as the phase's bosses
-- are it). damage: what the rest of the bonus adds, by build (BonusScore); without it, the rest counts nothing.
local bonusCache
function Gear.Bonuses(data)
  if not bonusCache then
    bonusCache = {}
    for setId, rows in pairs(data and data.setBonuses or {}) do
      for pieces, row in pairs(rows) do
        if row.st or row.dps then
          local stats = ns.Stats.FromData(row.st or {})
          if row.mob and ns.Raids then
            for stat, v in pairs(ns.Raids.Against(row.mob, ns.Raids.Share(data.raids, ns.Raids.PHASE))) do
              stats[stat] = (stats[stat] or 0) + v
            end
          end
          bonusCache[setId] = bonusCache[setId] or {}
          bonusCache[setId][pieces] = { stats = stats, damage = row.dps }
        end
      end
    end
  end
  return bonusCache
end
