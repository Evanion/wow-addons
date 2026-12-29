-- Procs and on-use effects valued as the stats they give times how long they are up: an estimate, always shown
-- apart from the item's own stats. A proc that heals (effect.heal, the healing one proc does) counts as the +healing
-- that would heal as much per second, one that does damage as the damage a second it adds. Others are not scored. Pure.
local _, ns = ...

local Procs = {}
ns.Procs = Procs

-- How often a chance-on-hit effect gets a roll, per second, when the item says nothing more: one swing every
-- two seconds. The Guide says so.
Procs.ROLLS_PER_SECOND = 0.5

-- Uptime(effect) -> the share of time the effect is up (0..1), or nil when it cannot be told
function Procs.Uptime(effect)
  if effect.on == "equip" then
    return 1 -- always on
  end
  local duration = effect.dur
  if not duration or duration <= 0 then
    return nil
  end
  if effect.on == "use" then
    local cooldown = effect.cd or 0
    if cooldown <= 0 then
      return nil
    end
    return math.min(1, duration / math.max(cooldown, duration))
  end
  if effect.on ~= "proc" then
    return nil
  end
  local rate -- procs per second
  if effect.ppm then
    rate = effect.ppm / 60
  elseif effect.chance then
    rate = effect.chance * Procs.ROLLS_PER_SECOND
  else
    return nil
  end
  local icd = effect.icd or 0
  if icd >= duration then
    -- never overlaps: one proc per (cooldown + wait for the next proc)
    return duration / (icd + 1 / rate)
  end
  -- procs while up refresh it: the chance it procced within the last `duration` seconds
  return 1 - math.exp(-rate * duration)
end

-- How much healing per second one point of +healing gives a healer casting all fight (Healing Touch 1.0 over a
-- 3.5 s cast, Rejuvenation 0.8 over a 1.5 s global cooldown, a mix): the rate a healing proc is turned into
-- +healing by. The Guide says so.
Procs.HPS_PER_HEALING = 0.4

-- HealValue(scale, effect) -> a healing proc's score: its healing per second as +healing, times the healing weight
function Procs.HealValue(scale, effect)
  local rate = effect.ppm and effect.ppm / 60 or (effect.chance or 0) * Procs.ROLLS_PER_SECOND
  if rate <= 0 then
    return nil
  end
  local every = (effect.icd or 0) + 1 / rate -- seconds between procs
  local hps = effect.heal / every
  return hps / Procs.HPS_PER_HEALING * (scale.weights.healing or 0)
end

-- How often a weapon's chance on hit comes, against its listed rate, which counts plain swings only: abilities roll
-- it too, and it can crit. Simulated with WoWSims for 21 builds; by spec where a main hand differs: cats swing their
-- paws, hunters weave, Arms strikes the most.
Procs.HITS = { [16] = 3, [17] = 1.5, [18] = 3.3 }
Procs.MAIN_HAND = { [2] = 1.4, [5] = 2.2, [16] = 4 }

-- A weapon enchant's proc gives this share of what the hits above say, which were measured with weapons' own procs.
-- Simulated with Crusader and Fiery Weapon in 9 melee builds (docs/research/enchants.md).
Procs.ENCHANT = 0.8

-- What 1 damage a second from an effect is worth, in points of spell damage, attack power or ranged attack power, for
-- a scale without its own effectDamage weight. Simulated the same way.
Procs.WORTH = { spellDamage = 1.6, attackPower = 4.5, rangedAttackPower = 4.4 }

-- DamageWeight(scale) -> the score of 1 damage a second
function Procs.DamageWeight(scale)
  if scale.weights.effectDamage then
    return scale.weights.effectDamage
  end
  local best = 0
  for stat, points in pairs(Procs.WORTH) do
    best = math.max(best, points * (scale.weights[stat] or 0))
  end
  return best
end

-- How the scale's character fights: "melee", "ranged" or "caster"
local function style(weights)
  if (weights.attackPower or 0) > 0 then
    return "melee"
  end
  return (weights.rangedAttackPower or 0) > 0 and "ranged" or "caster"
end

-- hitsWith(scale, slot) -> how often a weapon's chance on hit comes for the scale's character, against its listed
-- rate: 0 for those who do not hit with it
local function hitsWith(scale, slot)
  local how = style(scale.weights)
  if how == "caster" or slot ~= 18 and how == "ranged" or slot == 18 and (scale.weights.rangedDps or 0) <= 0 then
    return 0
  end
  return slot == 16 and Procs.MAIN_HAND[scale.specId] or slot and Procs.HITS[slot] or 0
end

-- EnchantValue(scale, effect, slot) -> the score of what a weapon enchant does when the weapon hits: damage, or stats
-- for a time
function Procs.EnchantValue(scale, effect, slot)
  local rate = hitsWith(scale, slot) * Procs.ENCHANT * effect.ppm / 60 -- times a second
  if effect.hit then
    return effect.hit * rate * Procs.DamageWeight(scale)
  end
  return (1 - math.exp(-rate * effect.dur)) * ns.Scales.Score(scale, ns.Stats.FromData(effect.st))
end

-- Damage(scale, effect, slot, speed) -> the damage a second an effect adds for the scale's character, or nil when it
-- does none. A weapon's chance on hit needs the slot it is in: nothing for those who do not hit with it.
function Procs.Damage(scale, effect, slot, speed)
  if effect.dps then
    return effect.dps[style(scale.weights)] or 0
  end
  if not effect.hit and not effect.dot then
    return nil
  end
  local rate -- times a second
  if effect.on == "use" then
    if (effect.cd or 0) <= 0 then
      return nil
    end
    rate = 1 / effect.cd
  else
    local hits = hitsWith(scale, slot)
    if effect.each then
      rate = speed and speed > 0 and hits / speed or 0
    else
      rate = hits * (effect.ppm or 0) / 60
    end
  end
  local dps = (effect.hit or 0) * rate
  if effect.dot and effect.dotDur then -- a new one replaces the last: never more than one at a time
    dps = dps + effect.dot / effect.dotDur * (1 - math.exp(-rate * effect.dotDur))
  end
  return dps
end

-- Value(scale, effect, slot, speed) -> the estimated score, or nil when the effect is not scored. The slot and the
-- weapon's speed are for damage only.
function Procs.Value(scale, effect, slot, speed)
  local damage = Procs.Damage(scale, effect, slot, speed)
  if damage then
    local value = damage * Procs.DamageWeight(scale)
    local uptime = effect.st and Procs.Uptime(effect)
    return value + (uptime and uptime * ns.Scales.Score(scale, ns.Stats.FromData(effect.st)) or 0)
  end
  if effect.heal and effect.on == "proc" then
    return Procs.HealValue(scale, effect)
  end
  if not effect.st then
    return nil
  end
  local uptime = Procs.Uptime(effect)
  if not uptime then
    return nil
  end
  return uptime * ns.Scales.Score(scale, ns.Stats.FromData(effect.st))
end
