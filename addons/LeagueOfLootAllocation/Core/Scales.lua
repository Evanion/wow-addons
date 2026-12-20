-- Scales: stat weights, and an item's score under one. The defaults ship as Pawn strings, so each reads the same
-- in the code as in Pawn and in LOLA's Export. Pure.
local _, ns = ...

local Scales = {}
ns.Scales = Scales

-- WoWSims' Spec enum numbers, as LOLA Data's loadouts use them
Scales.SPECS = {
  [1] = { class = "DRUID", name = "Balance" },
  [2] = { class = "DRUID", name = "Feral (cat)" },
  [3] = { class = "DRUID", name = "Feral (bear)" },
  [4] = { class = "DRUID", name = "Restoration" },
  [5] = { class = "HUNTER", name = "Hunter" },
  [6] = { class = "MAGE", name = "Mage" },
  [7] = { class = "PALADIN", name = "Holy" },
  [8] = { class = "PALADIN", name = "Protection" },
  [9] = { class = "PALADIN", name = "Retribution" },
  [10] = { class = "PRIEST", name = "Shadow" },
  [18] = { class = "PRIEST", name = "Healer" },
  [11] = { class = "ROGUE", name = "Rogue" },
  [12] = { class = "SHAMAN", name = "Elemental" },
  [13] = { class = "SHAMAN", name = "Enhancement" },
  [14] = { class = "SHAMAN", name = "Restoration" },
  [15] = { class = "WARLOCK", name = "Warlock" },
  [16] = { class = "WARRIOR", name = "Fury and Arms" },
  [17] = { class = "WARRIOR", name = "Protection" },
}

-- The scale a spec gets by the character's talents, where its trees want different stats: spec -> talent tree (the
-- one with the most points, in the game's order) -> scale reference
Scales.BY_TREE = {
  [5] = { "preset:5:ranged", "preset:5:ranged", "preset:5:melee" }, -- and BUILDS
  [6] = { "preset:6:arcane", "preset:6:fire", "preset:6:frost" },
  [15] = { "preset:15:affliction", "preset:15:demonology", "preset:15:destruction" },
  [11] = { "preset:11:assassination", "preset:11:combat", "preset:11:subtlety" },
  [16] = { "preset:16:arms", "preset:16:fury" },
  [18] = { "preset:18:discipline", "preset:18:holy" },
}

-- The scale a tree's other builds get: spec -> talent tree -> build (Scales.Build) -> scale reference
Scales.BUILDS = {
  [5] = { [3] = { ranged = "preset:5:ranged", weave = "preset:5:weave" } },
}

Scales.PREDATORS_EDGE = 1310627 -- Survival's melee talent: the ranged build leaves it out
Scales.MORTAL_SHOTS = 19485 -- ranged crits: a Survival hunter who fights in melee and has it also shoots

-- Build(spec, tree, known, offHand) -> "ranged" | "weave" | nil (the tree's own scale, BY_TREE). known = the group's
-- talents ({ [spellID] = rank }), offHand = whether an off-hand weapon is worn. A Survival hunter without Predator's
-- Edge shoots; with it they weave when they have Mortal Shots and no second weapon, and else fight in melee.
function Scales.Build(spec, tree, known, offHand)
  if spec ~= 5 or tree ~= 3 or not known or next(known) == nil then
    return nil
  end
  if not known[Scales.PREDATORS_EDGE] then
    return "ranged"
  end
  return known[Scales.MORTAL_SHOTS] and not offHand and "weave" or nil
end

-- OtherTrees(spec, tree) -> the references of the spec's other trees' scales, without those a build of this tree uses
function Scales.OtherTrees(spec, tree)
  local mine, out = {}, {}
  local refs = Scales.BY_TREE[spec] or {}
  if tree and refs[tree] then
    mine[refs[tree]] = true
  end
  for _, ref in pairs(Scales.BUILDS[spec] and Scales.BUILDS[spec][tree] or {}) do
    mine[ref] = true
  end
  for _, ref in ipairs(refs) do
    if not mine[ref] then
      out[#out + 1] = ref
    end
  end
  return out
end

-- The scale a spec gets when its tree is not known, where it has several; others take WoWSims' first by name
Scales.PREFERRED = {
  [5] = "preset:5:ranged", -- ranged
  [11] = "preset:11:subtlety",
  [16] = "preset:16:arms",
  [18] = "preset:18:holy",
}

local function exists(ref, scales)
  local kind, rest = (ref or ""):match("^(%w+):(.+)$")
  return (kind == "preset" and Scales.DEFAULTS[rest]) or (kind == "wowsims" and scales and scales[rest])
end

-- DefaultRef(spec, tree, scales, build) -> the reference of the scale a spec gets by default: by the build
-- (Scales.Build) and the talent tree where they differ, else LOLA's, else WoWSims' (scales = LOLA_Data.scales)
function Scales.DefaultRef(spec, tree, scales, build)
  local byBuild = build and Scales.BUILDS[spec] and Scales.BUILDS[spec][tree] and Scales.BUILDS[spec][tree][build]
  if byBuild and exists(byBuild, scales) then
    return byBuild
  end
  local byTree = tree and Scales.BY_TREE[spec] and Scales.BY_TREE[spec][tree]
  if byTree and exists(byTree, scales) then
    return byTree
  end
  if Scales.DEFAULTS[spec] then
    return "preset:" .. spec
  end
  local preferred = Scales.PREFERRED[spec]
  if preferred and exists(preferred, scales) then
    return preferred
  end
  local keys = {}
  for key, row in pairs(scales or {}) do
    if row.spec == spec then
      keys[#keys + 1] = key
    end
  end
  table.sort(keys)
  return keys[1] and "wowsims:" .. keys[1] or nil
end

-- LOLA's own default weights (Pawn strings: hit, crit, haste and expertise per 1%), for specs WoWSims has none
-- for; LOLA_Data.scales has WoWSims' for the rest.
Scales.DEFAULTS = {
  -- LOLA's Feral cat scale for Forever phase 1, in attack power: 1% crit (14 rating) ~ 28, 1% hit (10) ~ 25,
  -- 1% expertise ~ 22, 1% haste ~ 12, 1 weapon DPS ~ 14 (WoWSims' AP per DPS), Agility = Strength (as guides rank
  -- them). Its caps are in Scales.CAPS.
  [2] = '( Pawn: v1: "LOLA Feral Cat": Ap=1, FeralAp=1, Strength=2.4, Agility=2.7, CritRating=30, '
    .. "HitRating=23.5, ExpertiseRating=22.5, HasteRating=8.5, ArmorPenetration=0.34, MeleeDps=9, Stamina=0.1, "
    .. "Intellect=0.2, Spirit=0.08, EffectDamage=3.5 )",
  -- Tanks: survival first, in stamina (dying and burst against a raid boss's melee), then threat; halfway from LOLA's
  -- scales before to what WoWSims measures, as sets from these die least (docs/research/tanks.md).
  -- Bear: armor, which bear form multiplies 4.6 times, is worth double what LOLA counted. WoWSims' Bear scale is the
  -- other choice.
  [3] = '( Pawn: v1: "LOLA Bear (survival)": Stamina=1, Agility=0.8, Armor=0.2, BonusArmor=0.2, '
    .. "DefenseRating=1.8, DodgeRating=0.8, ExpertiseRating=10, HitRating=4, Strength=0.24, Ap=0.1, FeralAp=0.1, "
    .. "CritRating=2.1, HasteRating=1 )",
  -- LOLA's own for the specs WoWSims has no weights for, Forever phase 1, in the spell damage; spell hit 12 per
  -- 1% (up to the cap), crit and intellect from the measured scales (docs/research/scales/)
  [6] = '( Pawn: v1: "LOLA Mage": SpellDamage=1, FireSpellDamage=0.4, FrostSpellDamage=0.4, '
    .. "ArcaneSpellDamage=0.3, SpellHitRating=12, SpellCritRating=9, SpellHasteRating=10, Intellect=0.4, "
    .. "Spirit=0.05, Mp5=0.1, Stamina=0.05, SpellPenetration=2.7, EffectDamage=1.9 )",
  -- per tree: its school's spell damage counts in full; Arcane keeps more of its mana (intellect, spirit), Fire's
  -- crits feed Ignite and Critical Mass
  ["6:arcane"] = '( Pawn: v1: "LOLA Mage (Arcane)": SpellDamage=1, ArcaneSpellDamage=1, FireSpellDamage=0.05, '
    .. "FrostSpellDamage=0.05, SpellHitRating=12, SpellCritRating=9, SpellHasteRating=10, Intellect=0.5, "
    .. "Spirit=0.2, Mp5=0.3, Stamina=0.05, SpellPenetration=2.7, EffectDamage=1.9 )",
  ["6:fire"] = '( Pawn: v1: "LOLA Mage (Fire)": SpellDamage=1, FireSpellDamage=1, FrostSpellDamage=0.05, '
    .. "ArcaneSpellDamage=0.05, SpellHitRating=15, SpellCritRating=12, SpellHasteRating=9, Intellect=0.4, "
    .. "Spirit=0.05, Mp5=0.1, Stamina=0.05, SpellPenetration=2.7, EffectDamage=1.6 )",
  ["6:frost"] = '( Pawn: v1: "LOLA Mage (Frost)": SpellDamage=1, FrostSpellDamage=1, FireSpellDamage=0.05, '
    .. "ArcaneSpellDamage=0.05, SpellHitRating=13, SpellCritRating=9.4, SpellHasteRating=9, Intellect=0.45, "
    .. "Spirit=0.2, Mp5=0.4, Stamina=0.05, SpellPenetration=2.7, EffectDamage=1.9 )",
  -- Holy paladin: from a model of the spec, kept below it as short fights want more healing; intellect and crit feed
  -- Illumination's mana back (docs/research/healing.md)
  [7] = '( Pawn: v1: "LOLA Holy Paladin": Healing=1, Intellect=1.2, SpellCritRating=16.8, SpellHasteRating=8, '
    .. "Mp5=1.6, Spirit=0.3, Stamina=0.1 )",
  -- Protection paladin, as the Bear, and block value (docs/research/fights.md); its threat is spell damage, Holy,
  -- hit and expertise
  [8] = '( Pawn: v1: "LOLA Protection Paladin": Stamina=1, Agility=0.8, Strength=0.2, Ap=0.04, Armor=0.11, '
    .. "BonusArmor=0.11, DefenseRating=2.2, DodgeRating=1.2, ParryRating=1, BlockRating=0.9, BlockValue=1, "
    .. "SpellDamage=0.3, HolySpellDamage=0.3, ExpertiseRating=9, HitRating=4, CritRating=1.4, HasteRating=1, "
    .. "Intellect=0.08 )",
  -- Restoration shaman: from a model of the spec, kept below it as the paladin's (docs/research/healing.md)
  [14] = '( Pawn: v1: "LOLA Restoration Shaman": Healing=1, Intellect=1, Mp5=1.5, SpellCritRating=9.1, '
    .. "SpellHasteRating=7, Spirit=0.3, Stamina=0.1 )",
  -- Hunter: WoWSims' weights with weapon speed, in agility. Weaving and melee hunters swing a slow weapon harder; a
  -- fast bow is a little better for those who only shoot. Their hit cap is less Surefooted's (Core/Talents.lua).
  ["5:ranged"] = '( Pawn: v1: "LOLA Hunter (Ranged)": Agility=1, Rap=0.34, HitRating=13.2, CritRating=12.18, '
    .. "HasteRating=7.1, ArmorPenetration=0.12, Intellect=0.5, Spirit=0.21, Mp5=0.66, RangedDps=3.29, "
    .. "RangedSpeed=-16, EffectDamage=1.5 )",
  ["5:melee"] = '( Pawn: v1: "LOLA Hunter (Melee)": Agility=1, Strength=0.38, Ap=0.34, Rap=0.14, HitRating=23.2, '
    .. "CritRating=15.82, HasteRating=8.3, ExpertiseRating=16, ArmorPenetration=0.15, Intellect=0.69, Mp5=0.22, "
    .. "MeleeDps=3.9, OffHandDps=1.08, RangedDps=0.23, Speed=46, RangedSpeed=5, EffectDamage=1.8 )",
  ["5:weave"] = '( Pawn: v1: "LOLA Hunter (Weave)": Agility=1, Strength=0.22, Ap=0.15, Rap=0.22, HitRating=14.3, '
    .. "CritRating=11.62, HasteRating=5.2, ExpertiseRating=6.4, ArmorPenetration=0.14, Intellect=0.44, "
    .. "Spirit=0.03, Mp5=0.1, MeleeDps=2.1, RangedDps=1.9, Speed=95, RangedSpeed=15, EffectDamage=1.25 )",
  -- Spell penetration is as simulated: a boss resists part of the spells that hit
  [15] = '( Pawn: v1: "LOLA Warlock": SpellDamage=1, ShadowSpellDamage=0.8, FireSpellDamage=0.2, '
    .. "SpellHitRating=12, SpellCritRating=7, SpellHasteRating=8, Intellect=0.4, Stamina=0.1, Spirit=0.2, "
    .. "Mp5=0.2, SpellPenetration=1.8, EffectDamage=1.4 )",
  -- per tree: Affliction is shadow, damage over time (haste does not speed the ticks), Life Tap (spirit);
  -- Destruction is mostly fire; Demonology both
  ["15:affliction"] = '( Pawn: v1: "LOLA Warlock (Affliction)": SpellDamage=1, ShadowSpellDamage=0.9, '
    .. "SpellHitRating=11, SpellCritRating=14, SpellHasteRating=7, Intellect=0.4, Spirit=0.17, Mp5=0.3, "
    .. "Stamina=0.1, SpellPenetration=1.5, EffectDamage=1.5 )",
  ["15:demonology"] = '( Pawn: v1: "LOLA Warlock (Demonology)": SpellDamage=1, ShadowSpellDamage=0.91, '
    .. "FireSpellDamage=0.09, SpellHitRating=12, SpellCritRating=12.6, SpellHasteRating=8.8, Intellect=0.35, "
    .. "Spirit=0.12, Mp5=0.33, Stamina=0.15, SpellPenetration=1.9, EffectDamage=1.2 )",
  ["15:destruction"] = '( Pawn: v1: "LOLA Warlock (Destruction)": SpellDamage=1, FireSpellDamage=0.65, '
    .. "ShadowSpellDamage=0.35, SpellHitRating=11, SpellCritRating=10.2, SpellHasteRating=7.3, Intellect=0.31, "
    .. "Spirit=0.18, Mp5=0.3, Stamina=0.1, SpellPenetration=2, EffectDamage=1.35 )",
  -- Rogues and Elemental: WoWSims' weights, corrected by simulating LOLA's own sets. Speed is the main hand's
  -- (Gear.SPEED): abilities hit for the weapon's damage, so a slow one does more at the same damage per second.
  ["11:assassination"] = '( Pawn: v1: "LOLA Rogue (Assassination)": Ap=1, Strength=1.1, Agility=2.06, '
    .. "HitRating=26, CritRating=28.3, HasteRating=10, ExpertiseRating=19.5, ArmorPenetration=0.44, "
    .. "SpellPenetration=0.65, MeleeDps=7, OffHandDps=3.05, Speed=33, Stamina=0.01, EffectDamage=3.7 )",
  ["11:combat"] = '( Pawn: v1: "LOLA Rogue (Combat)": Ap=1, Strength=1.1, Agility=1.76, HitRating=23.5, '
    .. "CritRating=17.8, HasteRating=12, ExpertiseRating=18.2, ArmorPenetration=0.41, SpellPenetration=0.19, "
    .. "MeleeDps=8, OffHandDps=3.55, Speed=140, Stamina=0.01, EffectDamage=4.5 )",
  ["11:subtlety"] = '( Pawn: v1: "LOLA Rogue (Subtlety)": Ap=1, Strength=1.1, Agility=1.93, HitRating=29.5, '
    .. "CritRating=22.8, HasteRating=8, ExpertiseRating=15, ArmorPenetration=0.24, SpellPenetration=0.16, "
    .. "MeleeDps=7.5, OffHandDps=1.57, Speed=123, Stamina=0.01, EffectDamage=3.6 )",
  [12] = '( Pawn: v1: "LOLA Elemental": SpellDamage=1, NatureSpellDamage=0.88, FireSpellDamage=0.12, '
    .. "SpellHitRating=15.5, SpellCritRating=11.1, SpellHasteRating=9.5, SpellPenetration=2, "
    .. "Intellect=0.235, Spirit=0.05, Mp5=0.15, EffectDamage=1.55 )",
  -- Enhancement, Retribution and Arms: WoWSims' weights with the main hand's speed
  [13] = '( Pawn: v1: "LOLA Enhancement": Ap=1, Strength=2.2, Agility=1.54, Intellect=2.4, Spirit=0.28, '
    .. "SpellDamage=1.38, FireSpellDamage=0.69, NatureSpellDamage=0.69, SpellPenetration=3.09, HitRating=77, "
    .. "CritRating=40.74, HasteRating=25.2, ExpertiseRating=50.2, ArmorPenetration=0.39, MeleeDps=14.44, "
    .. "Speed=130, EffectDamage=6.6 )",
  [9] = '( Pawn: v1: "LOLA Retribution": Ap=1, Strength=2.4, Agility=1.91, Intellect=1.77, SpellDamage=2.47, '
    .. "HolySpellDamage=2.06, SpellPenetration=0.84, HitRating=72.3, CritRating=42, HasteRating=27.3, "
    .. "ExpertiseRating=48.1, ArmorPenetration=0.22, Mp5=0.01, MeleeDps=14.02, Speed=250, EffectDamage=6.5 )",
  ["16:arms"] = '( Pawn: v1: "LOLA Arms": Ap=1, Strength=2.2, Agility=1.76, HitRating=50.3, CritRating=32.48, '
    .. "HasteRating=12.9, ExpertiseRating=15.7, ArmorPenetration=0.46, MeleeDps=16.71, Speed=260, EffectDamage=4.4 )",
  -- Balance: WoWSims' Pre-BiS weights, Arcane first (Starfire is most of the casting)
  [1] = '( Pawn: v1: "LOLA Balance": SpellDamage=1, ArcaneSpellDamage=0.62, NatureSpellDamage=0.38, '
    .. "SpellHitRating=11.5, SpellCritRating=10, SpellHasteRating=10, Intellect=0.23, Spirit=0.02, Mp5=0.08, SpellPenetration=1.9, EffectDamage=1.2 )",
  -- Fury with two weapons: WoWSims' Pre-BiS Fury weights, but hit at its worth below the 8% cap (WoWSims measured
  -- it past the cap, where it is worth a third)
  ["16:fury"] = '( Pawn: v1: "LOLA Fury": Ap=1, Strength=2.2, Agility=1.7, HitRating=50, CritRating=31.6, '
    .. "HasteRating=17.6, ExpertiseRating=23.5, ArmorPenetration=0.39, MeleeDps=12.6, OffHandDps=2.66, "
    .. "Speed=135, EffectDamage=3.1 )",
  -- Protection warrior: staying alive and easy to heal, as tanks asked; threat counts little; some
  -- hit, as each 1% makes 1% fewer taunts miss (docs/research/tanks.md)
  [17] = '( Pawn: v1: "LOLA Protection Warrior": Stamina=1, Strength=0.25, Agility=1.5, Ap=0.07, '
    .. "HitRating=14, CritRating=1.68, HasteRating=0.2, ExpertiseRating=18, ArmorPenetration=0.03, "
    .. "DefenseRating=2.5, BlockRating=0.05, BlockValue=1.1, DodgeRating=1.2, ParryRating=1, Armor=0.11, "
    .. "BonusArmor=0.11, MeleeDps=0.4 )",
  -- Shadow priest: WoWSims' Shadow weights, corrected by simulating LOLA's own sets; haste 0 (measured as nothing)
  [10] = '( Pawn: v1: "LOLA Shadow": SpellDamage=1, ShadowSpellDamage=1, SpellHitRating=8, '
    .. "SpellCritRating=14, SpellHasteRating=0, SpellPenetration=3.2, Intellect=0.26, Mp5=0.01, EffectDamage=1.85 )",
  -- Discipline priest: from a model of the spec and the gear of ranked priests (docs/research/healing.md); a shield
  -- takes little of the healing bonus, so what pays for more shields counts for more
  ["18:discipline"] = '( Pawn: v1: "LOLA Discipline Priest": Healing=1, Spirit=1.7, Intellect=1.2, Mp5=3.5, '
    .. "SpellCritRating=12.6, SpellHasteRating=7, Stamina=0.1 )",
  -- Holy priest: from a model of the spec, moved halfway to it from WoWSims' weights, which count no overhealing
  -- (docs/research/healing.md)
  ["18:holy"] = '( Pawn: v1: "LOLA Holy Priest": Healing=1, Spirit=1.1, Intellect=0.9, Mp5=1.8, '
    .. "SpellCritRating=8.4, SpellHasteRating=5, Stamina=0.1 )",
  -- the developer's Restoration druid scale for Forever phase 1; spirit as a model of the spec measured it, and
  -- intellect, mana per 5, crit and haste moved halfway there (docs/research/healing.md)
  [4] = '( Pawn: v1: "Resto Druid Forever P1": Healing=1, Spirit=1.2, SpellCritRating=11, SpellHasteRating=8, '
    .. "HasteRating=8, Mp5=1.8, Intellect=0.9, Stamina=0.2 )",
}

-- LOLA's own scales whose weights are WoWSims', or were measured with it: on a character with talents, as all of
-- WoWSims' are, so Core/Talents.lua adds no talent to them a second time
Scales.MEASURED = {
  [1] = true,
  [3] = true,
  ["5:melee"] = true,
  ["5:ranged"] = true,
  ["5:weave"] = true,
  [7] = true,
  [8] = true,
  [9] = true,
  [10] = true,
  ["11:assassination"] = true,
  ["11:combat"] = true,
  ["11:subtlety"] = true,
  [12] = true,
  [13] = true,
  [14] = true,
  ["15:affliction"] = true,
  ["15:demonology"] = true,
  ["15:destruction"] = true,
  ["16:arms"] = true,
  ["16:fury"] = true,
  [17] = true,
  ["18:discipline"] = true,
  ["18:holy"] = true,
}

-- Caps per spec, in rating (Forever: 10 hit or expertise rating = 1%; defense in skill points), against a raid
-- boss, before talents and race (Core/Talents.lua lowers them), past which the stat counts nothing
-- (docs/research/stat-caps.md). Melee hit: 8% (special attacks). Spell hit: 17%. Expertise: 6.5% (dodge).
-- Bear: 140 defense over the base 300 makes a boss's crits impossible. Healers have none.
local MELEE = { hit = 80, expertise = 65 }
local CASTER = { hit = 170 }
Scales.CAPS = {
  [1] = CASTER,
  [2] = MELEE,
  [3] = { hit = 80, expertise = 65, defense = 140 },
  [5] = { hit = 80 },
  [6] = CASTER,
  [8] = { hit = 80, expertise = 65, defense = 140 },
  [9] = MELEE,
  [10] = CASTER,
  [11] = MELEE,
  [12] = CASTER,
  [13] = MELEE,
  [15] = CASTER,
  [16] = MELEE,
  [17] = { hit = 80, expertise = 65, defense = 140 },
}

-- Past a cap a stat can still count a little (soft caps), as a share of its weight over this much more rating:
-- with two weapons, hit past 8% still makes white swings miss less, up to 27%, which leaves more room for crits
-- (docs/research/stat-caps.md); a tank facing the boss gains from
-- expertise past 6.5% (dodge) until parries are gone too, about 14%. Tanks: Bear, Protection paladin and warrior.
Scales.SOFT = {
  dualWield = { hit = { width = 190, share = 0.5 } },
  tank = { expertise = { width = 75, share = 0.5 } },
}
local TANKS = { [3] = true, [8] = true, [17] = true }

-- What the off hand's kind is worth to a build, in points: a second more of speed, and a dagger. Fury: Whirlwind
-- strikes with it too, for the weapon's damage, and a dagger's strike takes less attack power
-- (docs/research/off-hand.md).
Scales.OFF_HAND = {
  ["16:fury"] = { speed = 9, dagger = -29 },
}

-- Soft(scale, gear) -> { stat = { width, share } } for the scale's spec and the gear (two weapons), or {}
function Scales.Soft(scale, gear)
  local out = {}
  local off = gear and gear[17]
  if off and off.dps and not TANKS[scale.specId or 0] then
    for stat, soft in pairs(Scales.SOFT.dualWield) do
      out[stat] = soft
    end
  end
  if TANKS[scale.specId or 0] then
    for stat, soft in pairs(Scales.SOFT.tank) do
      out[stat] = soft
    end
  end
  return out
end

-- Caps(scale) -> { stat = cap } for the scale's spec, or nil
function Scales.Caps(scale)
  return scale.caps or (scale.specId and Scales.CAPS[scale.specId])
end

-- Default(key) -> a fresh scale (a copy the player may edit), or nil when LOLA has none; key = a spec, or
-- "<spec>:<tree>" (DEFAULTS)
function Scales.Default(key)
  local text = Scales.DEFAULTS[key] or Scales.DEFAULTS[tonumber(key) or false]
  if not text then
    return nil
  end
  local scale = assert(ns.Pawn.Parse(text))
  scale.specId = tonumber(tostring(key):match("^%d+"))
  scale.build = tostring(key) -- what LOLA Data's set bonuses are measured by (Gear.BonusScore)
  scale.source = "default"
  scale.measured = Scales.MEASURED[key] or Scales.MEASURED[tonumber(key) or false]
  return scale
end

-- WoWSims' PseudoStat numbers LOLA scores
local PSEUDO = { [0] = "mainHandDps", [1] = "offHandDps", [2] = "rangedDps" }

-- FromData(row) -> a scale from a LOLA_Data.scales row (WoWSims' stat weights for a spec)
function Scales.FromData(row)
  local weights = ns.Stats.FromData(row.w)
  for index, value in pairs(row.pw or {}) do
    if PSEUDO[index] then
      weights[PSEUDO[index]] = value
    end
  end
  return { name = row.name, specId = row.spec, weights = weights, source = "wowsims", measured = true }
end

local PHYSICAL = { "attackPower", "feralAttackPower", "rangedAttackPower", "mainHandDps", "rangedDps" }

-- stats for physical attacks only -> the stat they weigh as
local PHYSICAL_ONLY = { meleeCrit = "crit", meleeHaste = "haste", rangedCrit = "crit" }

-- Weight(scale, stat) -> the stat's weight. Melee crit and haste (melee and ranged attacks only) weigh as crit and
-- haste for a scale that values attack power or weapon damage, and nothing for casters and healers, unless the scale
-- weighs them itself.
-- A resistance's weight, a point, when the scale gives it none: a little, so +5 to all beats +5 to one. Armor's
-- likewise, less. The Guide says so.
Scales.RESISTANCE = 0.1
Scales.ARMOR = 0.02
local RESISTANCES = {
  arcaneResistance = true,
  fireResistance = true,
  frostResistance = true,
  natureResistance = true,
  shadowResistance = true,
}

function Scales.Weight(scale, stat)
  local w = scale.weights[stat]
  if w == nil and RESISTANCES[stat] then
    return Scales.RESISTANCE
  end
  if w == nil and (stat == "armor" or stat == "bonusArmor") then
    return scale.weights.armor or Scales.ARMOR -- an armor kit's armor is armor
  end
  local as = PHYSICAL_ONLY[stat]
  if w or not as then
    return w
  end
  if stat == "rangedCrit" then -- a scope's: for those who shoot, as a scale with ranged attack power first
    local ranged, melee = scale.weights.rangedAttackPower or 0, scale.weights.attackPower or 0
    return ranged > melee and scale.weights[as] or nil
  end
  for _, s in ipairs(PHYSICAL) do
    if (scale.weights[s] or 0) > 0 then
      return scale.weights[as]
    end
  end
  return nil
end

-- Score(scale, stats) -> the sum of each stat times its weight; stats are LOLA's names (Stats.FromData)
function Scales.Score(scale, stats)
  local total = 0
  for stat, value in pairs(stats) do
    local w = Scales.Weight(scale, stat)
    if w then
      total = total + w * value
    end
  end
  return total
end
