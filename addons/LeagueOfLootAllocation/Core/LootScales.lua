-- Loot scales (the Guide's Loot council): each default scale (by spec and talent tree, Scales.DefaultRef) times a
-- factor that makes the character's Pre-raid BiS to Raid BiS worth 1000 points, so the same step of progress scores
-- the same whatever the spec. Fixed for everyone: players cannot change them. The factors are in
-- Generated/LootScales.lua, which scripts/generate.sh writes. Pure.
local _, ns = ...

local LootScales = {}
ns.LootScales = LootScales

LootScales.VERSION = 11 -- raised with every change, and carried in every loot report

-- [Scales.DefaultRef] = { spec, factor, dps? }, filled in by Generated/LootScales.lua. dps: about what 1000 points are
-- worth in damage a second, as simulated; only for specs that deal damage
LootScales.SCALES = {}

-- the talents a raider of the spec takes that its default scale leaves out (Core/Talents.lua adds the player's own to
-- it in tooltips); the same for everyone. A Restoration druid's Bloom heals for your spirit: without it a point of
-- spirit counts half of what it is worth (docs/research/healing.md). An Arcane or Fire mage's Arcane Blast turns
-- intellect into damage (docs/research/scales/mage.md). The other default scales match the simulations as they are.
LootScales.TALENTS = {
  -- Bloom, Nature's Splendor, Living Spirit, Heart of the Wild
  ["preset:4"] = { [1328621] = 1, [1223083] = 1, [1309631] = 3, [17003] = 5 },
  ["preset:6:arcane"] = { [400574] = 1, [11232] = 5 }, -- Arcane Blast, Arcane Mind
  ["preset:6:fire"] = { [400574] = 1 },
}

-- WithTalents(scale, ref) -> the default scale with those talents counted
function LootScales.WithTalents(scale, ref)
  return ns.Talents.Apply(scale, LootScales.TALENTS[ref])
end

-- For(spec, tree, data, build) -> the loot scale for a character of that spec whose talents are mostly in that tree
-- (nil when not known), of that build (Scales.Build), a fresh copy; or nil. data = LOLA_Data (its scales)
function LootScales.For(spec, tree, data, build)
  local ref = ns.Scales.DefaultRef(spec, tree, data and data.scales, build)
  local row = ref and LootScales.SCALES[ref]
  if not row then
    return nil
  end
  local kind, rest = ref:match("^(%w+):(.+)$")
  local scale
  if kind == "preset" then
    scale = ns.Scales.Default(tonumber(rest) or rest)
  else
    local s = data and data.scales and data.scales[rest]
    scale = s and ns.Scales.FromData(s)
  end
  if not scale then
    return nil
  end
  scale = LootScales.WithTalents(scale, ref)
  local weights = {}
  for stat, w in pairs(scale.weights) do
    weights[stat] = w * row.factor
  end
  scale.weights = weights
  scale.name = scale.name .. " (loot)"
  scale.specId = spec
  scale.ref = ref
  scale.loot = LootScales.VERSION
  scale.dps = row.dps
  return scale
end

-- Damage(scale, points) -> the damage a second an upgrade of that many loot points adds, to a tenth; nil for a spec
-- that does not deal damage, or when it is no upgrade
function LootScales.Damage(scale, points)
  if not scale.dps or points <= 0 then
    return nil
  end
  return math.floor(points * scale.dps / 100 + 0.5) / 10
end
