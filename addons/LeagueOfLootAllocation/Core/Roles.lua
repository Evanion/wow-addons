-- Who an item is for: tanks, healers, casters, melee or ranged damage, by its stats; and whether a raider's class or
-- raid spec is one of them (the Rolls tab and the roll window). Pure.
local _, ns = ...

local Roles = {}
ns.Roles = Roles

local ORDER = { "tank", "healer", "caster", "melee", "ranged" }
local NAMES = { tank = "Tank", healer = "Healer", caster = "Caster", melee = "Melee", ranged = "Ranged" }

-- WoWSims' spec -> its roles (Scales.SPECS). A hunter's melee and ranged builds are one spec
Roles.SPECS = {
  [1] = { "caster" },
  [2] = { "melee" },
  [3] = { "tank" },
  [4] = { "healer" },
  [5] = { "ranged" },
  [6] = { "caster" },
  [7] = { "healer" },
  [8] = { "tank" },
  [9] = { "melee" },
  [10] = { "caster" },
  [11] = { "melee" },
  [12] = { "caster" },
  [13] = { "melee" },
  [14] = { "healer" },
  [15] = { "caster" },
  [16] = { "melee" },
  [17] = { "tank" },
  [18] = { "healer" },
}

local WAND, THROWN, SHIELD, HELD = 5, 4, 7, 5 -- WoWSims' RangedWeaponType and WeaponType

-- by its effect alone: the roles whose scales score it nearly as high as the best does. scales: { [spec] = scale }
local function byEffect(item, scales)
  local best, top = {}, 0
  for spec, scale in pairs(scales or {}) do
    local class = ns.Scales.SPECS[spec].class
    if ns.Usable.Check(item, { class = class, level = 60 }) then
      local score = ns.Gear.ItemScore(scale, item, (ns.Gear.SLOTS[item.equipLoc] or {})[1])
      top = math.max(top, score)
      for _, role in ipairs(Roles.SPECS[spec]) do
        best[role] = math.max(best[role] or 0, score)
      end
    end
  end
  local out = {}
  for role, score in pairs(best) do
    out[role] = top > 0 and score >= top * 0.8 or nil
  end
  return out
end

-- OfItem(item, scales?) -> { [role] = true }, or nil when nothing on it says (resistance gear, a token). scales, for
-- an item whose effect is all it has: { [spec] = its loot scale }
function Roles.OfItem(item, scales)
  local s = item.stats or {}
  local function has(...)
    for _, stat in ipairs({ ... }) do
      if (s[stat] or 0) > 0 then
        return true
      end
    end
    return false
  end
  local heal, spell = s.healing or 0, s.spellDamage or 0
  local school = has("arcaneDamage", "fireDamage", "frostDamage", "holyDamage", "natureDamage", "shadowDamage")
  local physical = has("strength", "agility", "attackPower", "rangedAttackPower", "feralAttackPower", "meleeCrit")
  local out = {}
  if has("defense", "dodge", "parry", "block", "blockValue") then
    out.tank = true
  elseif item.rangedType and item.rangedType < WAND and item.rangedType ~= THROWN then
    out.ranged = true
  elseif physical then
    -- strength is for melee; agility and attack power serve a hunter too, and beside intellect they are a hunter's
    local melee = has("strength", "feralAttackPower")
    out.melee = melee or not has("intellect") or nil
    out.ranged = not melee and (not item.weaponType or has("intellect")) or nil
  elseif heal > spell * 1.5 then
    out.healer = true
  elseif spell > 0 or school or has("spellPenetration") then
    out.caster = true
    out.healer = spell > 0 and not has("hit", "spellPenetration") or nil
  elseif has("mp5") then
    out.healer = true
  elseif has("intellect", "spirit") then
    out.caster, out.healer = true, true
  elseif item.weaponType == SHIELD then
    out.tank = true
  elseif item.rangedType == WAND then
    out.caster = true
  elseif item.weaponType and item.weaponType ~= HELD then
    out.melee = true
  elseif has("crit", "hit", "haste") then
    out.caster, out.melee, out.ranged = true, true, true
  elseif item.effects then
    out = byEffect(item, scales)
  end
  return next(out) and out or nil
end

-- Text(roles) -> "Healer", "Melee or ranged DPS", "Caster DPS or healer", "Any DPS"
function Roles.Text(roles)
  local dps, rest = {}, {}
  for _, role in ipairs(ORDER) do
    if roles[role] and (role == "tank" or role == "healer") then
      rest[#rest + 1] = role
    elseif roles[role] then
      dps[#dps + 1] = role
    end
  end
  local parts = {}
  if #dps > 0 then
    parts[1] = (#dps == 3 and "any" or table.concat(dps, " or ")) .. " DPS"
  end
  for _, role in ipairs(rest) do
    parts[#parts + 1] = role
  end
  return (table.concat(parts, " or "):gsub("^%l", string.upper))
end

-- the roles of a raider's spec, else of their talent tree, else of every tree of their class; and whether that is known
local function ofRaider(class, tree, spec)
  local out, trees = {}, ns.Specs.TREES[class] or {}
  local function add(id)
    for _, role in ipairs(Roles.SPECS[id] or {}) do
      out[role] = true
    end
  end
  if class == "DRUID" and tree == 2 then -- Feral: a cat, or the bear when the raider's own LOLA says so
    add(spec or 2)
    out.tank = out.tank or not spec or nil
  elseif spec or trees[tree or 0] then
    add(spec or trees[tree])
    out.melee = out.melee or (class == "HUNTER" and tree == 3) or nil -- Survival fights in melee too
  else
    for _, id in ipairs(trees) do
      add(id)
    end
    out.tank = out.tank or class == "DRUID" or nil
  end
  return out
end

-- Of(roles?, class, tree?, spec?) -> a raider's role beside an item's: its name, and "yes" (the item is for it), "no",
-- or "maybe" (the raid spec is not known, but the class can be it); nil when the class is not known.
function Roles.Of(roles, class, tree, spec)
  local mine = ofRaider(class, tree, spec)
  local names, shared = {}, {}
  for _, role in ipairs(ORDER) do
    if mine[role] then
      names[#names + 1] = NAMES[role]
      shared[#shared + 1] = roles and roles[role] and NAMES[role] or nil
    end
  end
  if #names == 0 then
    return nil
  end
  local known = spec ~= nil or tree ~= nil or #names == 1
  if #shared > 0 then
    return table.concat(shared, "/") .. (known and "" or "?"), known and "yes" or "maybe"
  end
  return (known or #names < 3) and table.concat(names, "/") or "Other", roles and "no" or nil
end

-- CanBe(roles, class) -> whether any talent tree of the class is one of an item's roles
function Roles.CanBe(roles, class)
  for tree = 1, 3 do
    local mine = ofRaider(class, tree)
    for role in pairs(roles) do
      if mine[role] then
        return true
      end
    end
  end
  return false
end
