-- Talents and racials that change what a stat is worth (board "Scales", the Guide's Scores): each changes the scale
-- of the talent group or character that has it. Numbers are Forever's, from its talent calculator's data and the
-- game's spell tooltips. The scale's own weights stay as they are; Apply returns a copy. Pure.
local _, ns = ...

local Talents = {}
ns.Talents = Talents

Talents.BLOOM = 1328621 -- a Rejuvenation or Regrowth that runs out heals for 100% of your spirit
Talents.SPLENDOR = 1223083 -- Nature's Splendor: Rejuvenation 3 s longer, Regrowth 6 s

-- the HoTs a raiding resto druid keeps rolling, each running out: { kept, seconds, seconds with Nature's Splendor }
Talents.HOTS = {
  { kept = 4, dur = 12, splendor = 3 }, -- Rejuvenation
  { kept = 1, dur = 21, splendor = 6 }, -- Regrowth
}

-- spellID -> { name, ranks, effects }. An effect's pct is per rank (or a list, one per rank):
--   { mult = stat, pct }                  a bonus to the stat's total: the stat is worth pct% more
--   { convert = stat, to = { stats }, pct }  a point of the stat adds pct% of a point of the first "to" stat the
--                                         scale weighs
--   { cap = "hit", pct }                  gear needs pct% less hit
--   { weapon = kind, main, off }          a bonus that depends on the weapon's type: the damage a second it adds at
--                                         full rank, by kind of hand, then WoWSims' WeaponType
--   spec = { ids } on an effect: only for those specs (Core/Scales.lua SPECS)
local AP = { "attackPower", "rangedAttackPower" }
Talents.LIST = {
  -- Druid
  [17003] = {
    name = "Heart of the Wild",
    ranks = 5,
    effects = {
      { mult = "intellect", pct = 2 },
      { mult = "stamina", pct = 4, spec = { 3 } }, -- in bear form
      { mult = "strength", pct = 2, spec = { 2 } }, -- in cat form
    },
  },
  [1309631] = { name = "Living Spirit", ranks = 3, effects = { { mult = "spirit", pct = 5 } } },
  [1223242] = {
    name = "Natural Instinct",
    ranks = 2,
    effects = { { convert = "intellect", to = { "healing" }, pct = 12.5 } },
  },
  [16819] = { name = "Nature's Reach", ranks = 2, effects = { { cap = "hit", pct = 2 } } },
  -- Hunter
  [1223984] = { name = "Careful Aim", ranks = 5, effects = { { convert = "intellect", to = AP, pct = 20 } } },
  [19290] = { name = "Surefooted", ranks = 3, effects = { { cap = "hit", pct = 1 } } },
  [19168] = { name = "Lightning Reflexes", ranks = 5, effects = { { mult = "agility", pct = 3 } } },
  -- Mage
  [11232] = { name = "Arcane Mind", ranks = 5, effects = { { mult = "intellect", pct = 2 } } },
  -- Arcane Blast: 12% of intellect as spell damage a stack, up to 4; counted at 3 on average
  [400574] = {
    name = "Arcane Blast",
    ranks = 1,
    effects = { { convert = "intellect", to = { "spellDamage", "arcaneDamage" }, pct = 36 } },
  },
  [29438] = { name = "Precision", ranks = 3, effects = { { cap = "hit", pct = 2 } } },
  -- Paladin
  [20262] = { name = "Divine Strength", ranks = 5, effects = { { mult = "strength", pct = 2 } } },
  [20257] = { name = "Divine Intellect", ranks = 5, effects = { { mult = "intellect", pct = 2 } } },
  [1311084] = {
    name = "Champion of the Light",
    ranks = 5,
    effects = { { convert = "intellect", to = { "spellDamage", "holyDamage" }, pct = 12 } },
  },
  [20143] = {
    name = "Toughness",
    ranks = 5,
    effects = { { mult = "armor", pct = 2 }, { mult = "bonusArmor", pct = 2 } },
  },
  [20189] = { name = "Precision", ranks = 3, effects = { { cap = "hit", pct = 1 } } },
  -- Priest
  [18551] = { name = "Mental Strength", ranks = 5, effects = { { mult = "intellect", pct = 2 } } },
  [14901] = {
    name = "Spiritual Guidance",
    ranks = 5,
    effects = {
      { convert = "spirit", to = { "healing" }, pct = 5 },
      { convert = "spirit", to = { "spellDamage", "shadowDamage" }, pct = 1.6 },
    },
  },
  [15260] = { name = "Shadow Focus", ranks = 5, effects = { { cap = "hit", pct = 1 } } },
  -- Rogue
  [13705] = { name = "Precision", ranks = 3, effects = { { cap = "hit", pct = 1 } } },
  -- Shaman
  [17485] = { name = "Ancestral Knowledge", ranks = 5, effects = { { mult = "intellect", pct = 2 } } },
  [16252] = { name = "Toughness", ranks = 5, effects = { { mult = "stamina", pct = 2 } } },
  [415140] = {
    name = "Mental Dexterity",
    ranks = 3,
    effects = { { convert = "intellect", to = AP, pct = { 33, 66, 100 } } },
  },
  [30812] = {
    name = "Mental Quickness",
    ranks = 2,
    effects = {
      { convert = "intellect", to = { "healing" }, pct = 15 },
      { convert = "intellect", to = { "spellDamage" }, pct = 15 },
    },
  },
  [16179] = { name = "Tidal Focus", ranks = 5, effects = { { cap = "hit", pct = 1 } } },
  -- Warrior. Swords strike again (5% of hits), axes and polearms crit 5% more often, maces and staves ignore 15% of
  -- armor. From WoWSims Forever: the talent on and off with 11 two-handers in three sets of gear, each within 7
  -- damage a second of these, and five pairs of one-handers. No scale has it: it goes with the weapon, not a stat.
  [1290261] = {
    name = "Weaponmaster",
    ranks = 5,
    effects = {
      {
        weapon = {
          two = { [1] = 44, [4] = 18, [6] = 44, [8] = 18, [9] = 71 },
          main = { [1] = 17, [4] = 14, [9] = 35 },
          off = { [1] = 2, [4] = 7, [9] = 14 },
        },
        spec = { 16 },
      },
    },
  },
  -- Warlock
  [18697] = { name = "Demonic Embrace", ranks = 5, effects = { { mult = "stamina", pct = 3 } } },
  [18174] = { name = "Suppression", ranks = 5, effects = { { cap = "hit", pct = 1 } } },
}

-- race (UnitRace's second return) -> { name, effects }, read as a talent of one rank. Flat crit and haste change
-- no stat's worth; damage against a creature type comes with the raid's bosses.
Talents.RACES = {
  Human = { name = "The Human Spirit", effects = { { mult = "spirit", pct = 10 } } },
  Dwarf = { name = "Artisan's Precision", effects = { { cap = "hit", pct = 1 } } },
  Tauren = { name = "Endurance", effects = { { mult = "stamina", pct = 5 } } }, -- 5% health, all of it stamina's
}

-- BloomRate(known) -> Blooms a second: each HoT kept rolling runs out once a duration
function Talents.BloomRate(known)
  local rate = 0
  for _, h in ipairs(Talents.HOTS) do
    rate = rate + h.kept / (h.dur + (known[Talents.SPLENDOR] and h.splendor or 0))
  end
  return rate
end

local function value(effect, rank)
  if type(effect.pct) == "table" then
    return (effect.pct[math.min(rank, #effect.pct)] or 0) / 100
  end
  return effect.pct * rank / 100
end

local function applies(effect, spec)
  if not effect.spec then
    return true
  end
  for _, s in ipairs(effect.spec) do
    if s == spec then
      return true
    end
  end
  return false
end

-- sources(known, race) -> { { name, rank, effects } }: the talents known ({ [spellID] = rank, or true for all
-- ranks }) that change a stat's worth, by name, then the race's
local function sources(known, race)
  local out = {}
  for id, rank in pairs(known or {}) do
    local t = Talents.LIST[id]
    if t and rank then
      out[#out + 1] = { name = t.name, rank = rank == true and t.ranks or math.min(rank, t.ranks), effects = t.effects }
    end
  end
  table.sort(out, function(a, b)
    return a.name < b.name
  end)
  local r = race and Talents.RACES[race]
  if r then
    out[#out + 1] = { name = r.name, rank = 1, effects = r.effects, race = true }
  end
  return out
end

-- Adds(scale, known, race) -> { { kind = "add" | "mult" | "cap" | "weapon", stat, add, why } }. Additions (Bloom, a
-- stat that adds another) come first, on the scale's own weights; then the bonuses to a stat's total, which multiply
-- what the stat is then worth, additions included; then caps and weapon types. A measured scale (scale.measured:
-- WoWSims' weights, from a character with talents) has the talents' additions and bonuses in it already: only the
-- race's, caps and weapon types apply. A "weapon" entry's add is in points: { two, main, off }, by WeaponType.
function Talents.Adds(scale, known, race)
  local w, spec, out = scale.weights or {}, scale.specId, {}
  local now = {}
  for k, v in pairs(w) do
    now[k] = v
  end
  local function add(entry)
    out[#out + 1] = entry
    if entry.kind == "add" then
      now[entry.stat] = (now[entry.stat] or 0) + entry.add
    end
  end
  if not scale.measured and known and known[Talents.BLOOM] and (w.healing or 0) > 0 then
    -- a Bloom heals for your spirit: a point of spirit is that many HPS, worth what that much healing power is
    add({
      kind = "add",
      stat = "spirit",
      add = Talents.BloomRate(known) / ns.Procs.HPS_PER_HEALING * w.healing,
      why = known[Talents.SPLENDOR] and "Bloom, with Nature's Splendor's longer HoTs" or "Bloom",
    })
  end
  local list = sources(known, race)
  for _, src in ipairs(list) do
    for _, e in ipairs(src.effects) do
      if e.convert and applies(e, spec) and (src.race or not scale.measured) then
        for _, to in ipairs(e.to) do
          if (w[to] or 0) > 0 then
            add({ kind = "add", stat = e.convert, add = value(e, src.rank) * w[to], why = src.name })
            break
          end
        end
      end
    end
  end
  local caps = ns.Scales.Caps(scale) or {}
  for _, src in ipairs(list) do
    for _, e in ipairs(src.effects) do
      if e.mult and applies(e, spec) and (now[e.mult] or 0) > 0 and (src.race or not scale.measured) then
        add({ kind = "mult", stat = e.mult, add = value(e, src.rank), why = src.name })
      elseif e.cap and applies(e, spec) and caps[e.cap] then
        add({ kind = "cap", stat = e.cap, add = value(e, src.rank), why = src.name })
      elseif e.weapon and applies(e, spec) then
        local perDps = ns.Procs.DamageWeight(scale) * src.rank / 5
        if perDps > 0 then
          local points = {}
          for hand, types in pairs(e.weapon) do
            points[hand] = {}
            for kind, dps in pairs(types) do
              points[hand][kind] = dps * perDps
            end
          end
          add({ kind = "weapon", add = points, why = src.name })
        end
      end
    end
  end
  return out
end

-- Apply(scale, known, race) -> the scale with its talents and race applied (a copy), or the scale itself when
-- nothing changes. A cap (rating, 10 a percent) drops by each talent's hit.
function Talents.Apply(scale, known, race)
  local adds = scale and Talents.Adds(scale, known, race) or {}
  if #adds == 0 then
    return scale
  end
  local copy = {}
  for k, v in pairs(scale) do
    copy[k] = v
  end
  copy.weights = {}
  for k, v in pairs(scale.weights) do
    copy.weights[k] = v
  end
  for _, a in ipairs(adds) do
    if a.kind == "add" then
      copy.weights[a.stat] = (copy.weights[a.stat] or 0) + a.add
    elseif a.kind == "mult" then
      copy.weights[a.stat] = copy.weights[a.stat] * (1 + a.add)
    elseif a.kind == "weapon" then
      copy.weaponTypes = a.add -- Gear.ItemScore
    else
      local caps = {}
      for k, v in pairs(copy.caps or ns.Scales.Caps(scale)) do
        caps[k] = v
      end
      caps[a.stat] = math.max(0, caps[a.stat] - a.add * 1000)
      copy.caps = caps
    end
  end
  copy.talents = adds
  return copy
end

-- Untaken(scale) -> { { name, scale } }: the talents worth points by weapon type (Weaponmaster) that the scale's build
-- could take and has no points in, each with the scale as it would be with all of them
function Talents.Untaken(scale)
  local out = {}
  for id, talent in pairs(scale.weaponTypes and {} or Talents.LIST) do
    for _, e in ipairs(talent.effects) do
      if e.weapon and applies(e, scale.specId) then
        local with = Talents.Apply(scale, { [id] = talent.ranks })
        out[#out + 1] = with.weaponTypes and { name = talent.name, scale = with } or nil
      end
    end
  end
  return out
end

-- Text(adds, who, label, mark, measured) -> "Your Secondary talents and race: Spirit +0.76 (Bloom, …), …" or nil;
-- label(stat) names a stat, mark(text) colours each change (optional), measured = scale.measured
function Talents.Text(adds, who, label, mark, measured)
  if not adds or #adds == 0 then
    return measured and "The weights above already count talents, as WoWSims measured them." or nil
  end
  local parts = {}
  for _, a in ipairs(adds) do
    local change
    if a.kind == "add" then
      change = ("%s +%.2f"):format(label(a.stat), a.add)
    elseif a.kind == "mult" then
      change = ("%s +%d%%"):format(label(a.stat), math.floor(a.add * 100 + 0.5))
    elseif a.kind == "weapon" then
      local two = a.add.two
      change = ("two-handed swords +%.0f, axes and polearms +%.0f, maces and staves +%.0f"):format(
        two[9],
        two[1],
        two[4]
      )
    else
      change = ("%s cap \226\136\146%g%%"):format(label(a.stat), math.floor(a.add * 1000 + 0.5) / 10)
    end
    parts[#parts + 1] = (mark and mark(change) or change) .. " (" .. a.why .. ")"
  end
  return ("Your %s talents and race: %s. %s"):format(
    who,
    table.concat(parts, ", "),
    measured and "The weights above already count your other talents, as WoWSims measured them."
      or "The weights above are without them."
  )
end
