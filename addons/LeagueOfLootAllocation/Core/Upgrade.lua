-- Is an item an upgrade, and for which of the character's gear: what they wear now, and each equipment set, each
-- scored with its own scale. Pure: the game layer builds the contexts.
--
-- context = { name, spec, scale, gear = { [slot] = item }, bonuses?, canDualWield?, worn = true for what is worn,
--             weapons? = what the build fights with (Usable.WeaponsFor),
--             away = { [slot] = true } for a set's items not on the character (in the bank),
--             mains = { item } one-hand main hands the player owns, to go with an off hand against a two-hander }
local _, ns = ...

local Upgrade = {}
ns.Upgrade = Upgrade

-- Evaluate(item, contexts) -> rows, sorted best change first:
-- { context, delta, pct?, slot, replaced = { [slot] = item }, setNow?, setWith?, with?, needsMain?, misfit? }
-- misfit: why the build has no use for the weapon (Usable.Misfit); its change is then 0.
-- A context whose gear already holds this item, or where it cannot go, is left out.
function Upgrade.Evaluate(item, contexts)
  local rows = {}
  for _, context in ipairs(contexts) do
    local holds = false
    for _, worn in pairs(context.gear) do
      -- the same item with another random suffix is another item
      local other = item.suffix and worn.suffix and item.suffix ~= worn.suffix
      holds = holds or worn.id == item.id and not other
    end
    local best = not holds
      and ns.Gear.Compare(context.scale, context.gear, item, context.bonuses, context.canDualWield, context.mains)
    if best then
      -- a two-hander worn now is compared with others, whatever the talents: the second weapon may be yet to come
      local main = context.gear[16]
      local twoNow = context.weapons == "pair" and main and main.equipLoc == "INVTYPE_2HWEAPON"
      local misfit = not twoNow and ns.Usable.Misfit(item, context.weapons) or nil
      local before = 0
      for slot, replaced in pairs(best.replaced) do
        before = before + ns.Gear.ItemScore(context.scale, replaced, slot)
      end
      local row = { context = context, delta = best.delta, slot = best.slot, replaced = best.replaced }
      row.with, row.needsMain = best.with, best.needsMain
      if misfit then
        row.delta, row.misfit = 0, misfit
      elseif before > 0 and not best.needsMain then
        row.pct = best.delta / before * 100
      end
      if item.setId then
        local pieces = ns.Gear.SetPieces(context.gear)[item.setId] or 0
        local removed = 0
        for _, replaced in pairs(best.replaced) do
          if replaced.setId == item.setId then
            removed = removed + 1
          end
        end
        row.setWith = pieces - removed + 1
      end
      rows[#rows + 1] = row
    end
  end
  table.sort(rows, function(a, b)
    return a.delta > b.delta
  end)
  return rows
end

local LEAST = 0.002 -- a smaller share of the whole set's score is not worth a note

-- around(item, row, gear, pieces, count, scale) -> gear with the item in and that many more pieces of its set, the
-- ones whose swap costs least; nil when there are not so many. No weapons, rings or trinkets, and within the limits.
local function around(item, row, gear, pieces, count, scale)
  local out, swaps = {}, {}
  for slot, it in pairs(gear) do
    out[slot] = it
  end
  for slot in pairs(row.replaced) do
    out[slot] = nil
  end
  out[row.slot] = item
  for _, piece in ipairs(pieces) do
    local slots = ns.Gear.SLOTS[piece.equipLoc] or {}
    local slot = slots[1]
    local now = gear[slot]
    if #slots == 1 and slot ~= row.slot and slot < 16 and not (now and now.setId == item.setId) then
      local loss = (now and ns.Gear.ItemScore(scale, now, slot) or 0) - ns.Gear.ItemScore(scale, piece, slot)
      swaps[#swaps + 1] = { slot = slot, item = piece, loss = loss }
    end
  end
  table.sort(swaps, function(a, b)
    if a.loss ~= b.loss then
      return a.loss < b.loss
    end
    return a.item.id < b.item.id
  end)
  local taken = {}
  for _, swap in ipairs(swaps) do
    if count > 0 and not taken[swap.slot] then
      local before = out[swap.slot]
      out[swap.slot] = swap.item
      if ns.Gear.WithinLimits(out) then
        taken[swap.slot], count = true, count - 1
      else
        out[swap.slot] = before
      end
    end
  end
  return count == 0 and out or nil
end

-- Needs(item, row, pieces) -> what the item needs to be worth it (board "Needs"), only where that changes the answer;
-- nil otherwise. row: one of Evaluate's; pieces: the items of its set the character can use.
--   { pieces, more, delta }: a downgrade now, an upgrade with that many pieces of its set on, the count it gains most
--     with. delta: what it then adds, against the better of the gear as it is and the gear with the other pieces but
--     not this one
--   { talent, delta }: a downgrade now, an upgrade with that talent
--   { because = pieces }: an upgrade only thanks to the bonus it completes
function Upgrade.Needs(item, row, pieces)
  local context = row.context
  local scale, gear, bonuses = context.scale, context.gear, context.bonuses
  if row.misfit or row.needsMain then
    return nil
  end
  local has = row.setWith
  if row.delta > 0.05 then
    local function value(count)
      return ns.Gear.PiecesValue(scale, item.setId, count, bonuses)
    end
    local brought = has and value(has) - value(ns.Gear.SetPieces(gear)[item.setId] or 0) or 0
    return brought > 0 and row.delta - brought <= 0.05 and { because = has } or nil
  end
  if has and bonuses and bonuses[item.setId] then
    local now, best = ns.Gear.Score(scale, gear, bonuses), nil
    for needed in pairs(bonuses[item.setId]) do
      local full = needed > has and around(item, row, gear, pieces or {}, needed - has, scale)
      if full then
        local without = {} -- the other pieces, and what the item would replace
        for slot, it in pairs(full) do
          without[slot] = it
        end
        without[row.slot] = nil
        for slot, it in pairs(row.replaced) do
          without[slot] = it
        end
        local delta = ns.Gear.Score(scale, full, bonuses) - math.max(now, ns.Gear.Score(scale, without, bonuses))
        if delta > now * LEAST and (not best or delta > best.delta) then
          best = { pieces = needed, more = needed - has, delta = delta }
        end
      end
    end
    if best then
      return best
    end
  end
  for _, talent in ipairs(ns.Talents and ns.Talents.Untaken(scale) or {}) do
    local best = ns.Gear.Compare(talent.scale, gear, item, bonuses, context.canDualWield, context.mains)
    if best and not best.needsMain and best.delta > best.before * LEAST then
      return { talent = talent.name, delta = best.delta }
    end
  end
  return nil
end

-- IsUpgrade(item, contexts) -> true when it beats what one of them holds, false when it beats none, nil when it
-- goes in none of them
function Upgrade.IsUpgrade(item, contexts)
  local rows = Upgrade.Evaluate(item, contexts)
  if #rows == 0 then
    return nil
  end
  return rows[1].delta > 0.05
end
