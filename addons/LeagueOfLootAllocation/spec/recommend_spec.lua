local load = require("spec.helpers.load")

local CORE = {
  "Core/Stats.lua",
  "Core/Raids.lua",
  "Core/Pawn.lua",
  "Core/Scales.lua",
  "Core/Items.lua",
  "Core/Procs.lua",
  "Core/Talents.lua",
  "Core/Gear.lua",
  "Core/Usable.lua",
  "Core/Recommend.lua",
  "Core/Enchants.lua",
  "Core/Loadouts.lua",
}

local function item(id, equipLoc, stats, extra)
  local out = { id = id, equipLoc = equipLoc, stats = stats or {}, reqLevel = 0, phase = 1, sources = { { "q" } } }
  for k, v in pairs(extra or {}) do
    out[k] = v
  end
  return out
end

local DRUID = { class = "DRUID", level = 60, phase = 1 }

describe("Caps and weapons", function()
  local ns = load(CORE)
  local warrior = { class = "WARRIOR", level = 60, phase = 1 }

  it("counts no hit past the cap on a weapon, a ring or a trinket", function()
    local s = { caps = { hit = 80 }, weights = { hit = 5, attackPower = 1, mainHandDps = 1, offHandDps = 1 } }
    local items = {
      item(1, "INVTYPE_CHEST", { hit = 80, attackPower = 50 }),
      item(2, "INVTYPE_WEAPONMAINHAND", {}, { weaponType = 9, dps = 50, speed = 2.6 }),
      item(3, "INVTYPE_WEAPONOFFHAND", { hit = 13 }, { weaponType = 9, dps = 50, speed = 2.6 }),
      -- 35 attack power beats 13 hit past the cap, which a dual wielder counts at half (32.5), not in full (65)
      item(4, "INVTYPE_WEAPONOFFHAND", { attackPower = 35 }, { weaponType = 9, dps = 50, speed = 2.6 }),
      item(5, "INVTYPE_FINGER", { hit = 20 }),
      item(6, "INVTYPE_FINGER", { attackPower = 60 }),
      item(7, "INVTYPE_FINGER", { attackPower = 55 }),
    }
    local gear = ns.Recommend.Build(s, items, "raid", warrior)
    assert.equals(4, gear[17].id)
    local rings = { gear[11].id, gear[12].id }
    table.sort(rings)
    assert.same({ 6, 7 }, rings)
  end)

  it("gives Fury a slower off hand, and no dagger at the same damage", function()
    local fury = ns.Scales.Default("16:fury")
    local function off(speed, kind)
      return ns.Gear.ItemScore(fury, item(1, "INVTYPE_WEAPON", {}, { weaponType = kind, dps = 50, speed = speed }), 17)
    end
    assert.near(9, off(2.6, 9) - off(1.6, 9), 1e-6)
    assert.near(29, off(2.6, 9) - off(2.6, 2), 1e-6)
  end)
end)

describe("Usable", function()
  local ns = load(CORE)

  it("never recommends a caster's shield to a warrior, however well its hit scores", function()
    local s = { weights = { hit = 2.5, stamina = 1, armor = 0.1 } }
    local caster = item(1, "INVTYPE_SHIELD", { hit = 10, spellDamage = 19, armor = 2645 }, { weaponType = 7 })
    local tank = item(2, "INVTYPE_SHIELD", { defense = 8, armor = 2645 }, { weaponType = 7 })
    local function best(class)
      return ns.Recommend.Build(s, { caster, tank }, "raid", { class = class, level = 60, phase = 1 })[17].id
    end
    assert.equals(2, best("WARRIOR"))
    assert.equals(1, best("PALADIN"))
    caster.classes = { 1 }
    assert.equals(1, best("WARRIOR"))
  end)

  it("tells a fighter's item with some intellect from a caster's, and keeps attack power from casters", function()
    local other = ns.Usable.OtherRole
    local belt = item(1, "INVTYPE_WAIST", { agility = 24, crit = 14, hit = 10, intellect = 13 })
    local ring = item(2, "INVTYPE_FINGER", { attackPower = 14, crit = 14, hit = 10 })
    local robe = item(3, "INVTYPE_CHEST", { intellect = 20, hit = 10 })
    assert.is_false(other(belt, "ROGUE"))
    assert.is_true(other(robe, "ROGUE"))
    assert.is_true(other(ring, "WARLOCK"))
    assert.is_false(other(ring, "WARRIOR"))
    assert.is_false(other(robe, "WARLOCK"))
    assert.is_false(other(ring, "DRUID")) -- a druid may fight or cast
  end)

  it("keeps a druid out of mail, and a level 30 hunter too", function()
    local mail = item(1, "INVTYPE_CHEST", {}, { armorType = 3 })
    assert.is_false(ns.Usable.Check(mail, { class = "DRUID", level = 60 }))
    assert.is_false(ns.Usable.Check(mail, { class = "HUNTER", level = 30 }))
    assert.is_true(ns.Usable.Check(mail, { class = "HUNTER", level = 40 }))
  end)

  it("knows which weapons a class can learn, and says which skill to train", function()
    local dagger = item(1, "INVTYPE_WEAPON", {}, { weaponType = 2 })
    local sword = item(2, "INVTYPE_WEAPON", {}, { weaponType = 9 })
    local who = {
      class = "DRUID",
      level = 60,
      knows = function(weaponType)
        return weaponType ~= 2
      end,
    }
    local ok, learn = ns.Usable.Check(dagger, who)
    assert.is_true(ok)
    assert.equals(2, learn)
    assert.is_false(ns.Usable.Check(sword, who))
  end)

  it("keeps throwing weapons from hunters, whose shots cannot use them", function()
    local thrown = item(1, "INVTYPE_THROWN", {}, { rangedType = 4 })
    local bow = item(2, "INVTYPE_RANGED", {}, { rangedType = 1 })
    assert.is_false(ns.Usable.Check(thrown, { class = "HUNTER", level = 60 }))
    assert.is_true(ns.Usable.Check(thrown, { class = "ROGUE", level = 60 }))
    assert.is_true(ns.Usable.Check(bow, { class = "HUNTER", level = 60 }))
  end)

  it("reads from the talents which weapons a build fights with", function()
    local U, edge = ns.Usable, ns.Scales.PREDATORS_EDGE
    local two, one = { weights = { offHandDps = 2 } }, { weights = {} }
    assert.equals("daggers", U.WeaponsFor(one, { [U.MUTILATE] = 1 }))
    assert.equals("pair", U.WeaponsFor(two, { [U.DUAL_WIELD_SPECIALIZATION] = 5 }))
    assert.equals("pair", U.WeaponsFor(two, { [edge] = 1 }))
    assert.is_nil(U.WeaponsFor(one, { [U.DUAL_WIELD_SPECIALIZATION] = 5 })) -- a scale for a two-hander
    assert.is_nil(U.WeaponsFor(two, {})) -- talents not known, or not there yet
  end)

  it("respects the level and class limits", function()
    assert.is_false(ns.Usable.Check(item(1, "INVTYPE_NECK", {}, { reqLevel = 61 }), DRUID))
    assert.is_false(ns.Usable.Check(item(1, "INVTYPE_NECK", {}, { classes = { 5 } }), DRUID))
    assert.is_true(ns.Usable.Check(item(1, "INVTYPE_NECK", {}, { classes = { 5, 11 } }), DRUID))
  end)
end)

describe("Recommend", function()
  local ns = load(CORE)
  local scale = { name = "test", weights = { intellect = 1 } }

  it("builds a loadout from the weapons the build fights with", function()
    local s = { name = "melee", weights = { strength = 1 } }
    local sword = item(1, "INVTYPE_WEAPON", { strength = 30 }, { weaponType = 9 })
    local dagger = item(2, "INVTYPE_WEAPON", { strength = 10 }, { weaponType = 2 })
    local other = item(3, "INVTYPE_WEAPON", { strength = 8 }, { weaponType = 2 })
    local rogue = { class = "ROGUE", level = 60, phase = 1 }
    assert.equals(1, ns.Recommend.Build(s, { sword, dagger, other }, "raid", rogue)[16].id)
    rogue.weapons = "daggers"
    local gear = ns.Recommend.Build(s, { sword, dagger, other }, "raid", rogue)
    assert.same({ 2, 3 }, { gear[16].id, gear[17].id })

    local axe = item(4, "INVTYPE_2HWEAPON", { strength = 90 }, { weaponType = 1 })
    local warrior = { class = "WARRIOR", level = 60, phase = 1 }
    assert.equals(4, ns.Recommend.Build(s, { sword, dagger, axe }, "raid", warrior)[16].id)
    warrior.weapons = "pair"
    gear = ns.Recommend.Build(s, { sword, dagger, axe }, "raid", warrior)
    assert.same({ 1, 2 }, { gear[16].id, gear[17].id })
  end)

  it("puts raid drops only in raid BiS, world drops and reputation not in low effort", function()
    local raid = item(1, "INVTYPE_NECK", { intellect = 30 }, { sources = { { "d", 1, 409, 2 } } })
    local world = item(2, "INVTYPE_NECK", { intellect = 20 }, { sources = { { "d", 1, 33 } } })
    local rep = item(3, "INVTYPE_NECK", { intellect = 15 }, { sources = { { "r", 529, 7 } } })
    local quest = item(4, "INVTYPE_NECK", { intellect = 10 })
    local items = { raid, world, rep, quest }
    assert.equals(1, ns.Recommend.Build(scale, items, "raid", DRUID)[2].id)
    assert.equals(2, ns.Recommend.Build(scale, items, "preRaid", DRUID)[2].id)
    assert.equals(4, ns.Recommend.Build(scale, items, "lowEffort", DRUID)[2].id)
  end)

  it("keeps a reputation reward out of low effort, even when a vendor sells it", function()
    local rep = item(1, "INVTYPE_NECK", { intellect = 30 }, { sources = { { "v", 1, 1 }, { "r", 730, 7 } } })
    local quest = item(2, "INVTYPE_NECK", { intellect = 10 })
    assert.equals(2, ns.Recommend.Build(scale, { rep, quest }, "lowEffort", DRUID)[2].id)
    assert.equals(1, ns.Recommend.Build(scale, { rep, quest }, "preRaid", DRUID)[2].id)
  end)

  it("leaves out an item the game client does not have", function()
    local missing = item(1, "INVTYPE_NECK", { intellect = 30 })
    local known = item(2, "INVTYPE_NECK", { intellect = 10 })
    local opts = {
      class = "DRUID",
      level = 60,
      exists = function(id)
        return id ~= 1
      end,
    }
    assert.equals(2, ns.Recommend.Build(scale, { missing, known }, "raid", opts)[2].id)
  end)

  it("counts an item with no known source as raid loot", function()
    local unknown = item(1, "INVTYPE_NECK", { intellect = 30 }, { sources = {} })
    local quest = item(2, "INVTYPE_NECK", { intellect = 10 })
    assert.equals(1, ns.Recommend.Build(scale, { unknown, quest }, "raid", DRUID)[2].id)
    assert.equals(2, ns.Recommend.Build(scale, { unknown, quest }, "preRaid", DRUID)[2].id)
  end)

  it("keeps a raid boss's quest reward in raid BiS only", function()
    local head = item(1, "INVTYPE_NECK", { intellect = 30 }, { raid = true })
    local quest = item(2, "INVTYPE_NECK", { intellect = 10 })
    assert.equals(2, ns.Recommend.Build(scale, { head, quest }, "preRaid", DRUID)[2].id)
    assert.equals(1, ns.Recommend.Build(scale, { head, quest }, "raid", DRUID)[2].id)
  end)

  it("leaves out bind-on-pickup crafts from professions the character lacks", function()
    local craft = item(1, "INVTYPE_HEAD", { intellect = 30 }, { sources = { { "c", 11, 123 } } })
    local quest = item(2, "INVTYPE_HEAD", { intellect = 10 })
    local opts = {
      class = "DRUID",
      level = 60,
      isBoP = function(id)
        return id == 1
      end,
    }
    assert.equals(2, ns.Recommend.Build(scale, { craft, quest }, "lowEffort", opts)[1].id)
    opts.professions = { [11] = true }
    assert.equals(1, ns.Recommend.Build(scale, { craft, quest }, "lowEffort", opts)[1].id)
    opts.isBoP = function()
      return false
    end
    opts.professions = nil
    assert.equals(1, ns.Recommend.Build(scale, { craft, quest }, "lowEffort", opts)[1].id)
  end)

  it("leaves out PvP rewards and later phases", function()
    local pvp = item(1, "INVTYPE_NECK", { intellect = 30 }, { sources = { { "p" }, { "v", 1, 1 } } })
    local later = item(2, "INVTYPE_NECK", { intellect = 20 }, { phase = 2 })
    local quest = item(3, "INVTYPE_NECK", { intellect = 10 })
    assert.equals(3, ns.Recommend.Build(scale, { pvp, later, quest }, "raid", DRUID)[2].id)
  end)

  it("takes the two best different rings", function()
    local items = {
      item(1, "INVTYPE_FINGER", { intellect = 5 }),
      item(2, "INVTYPE_FINGER", { intellect = 9 }),
      item(3, "INVTYPE_FINGER", { intellect = 7 }),
    }
    local gear = ns.Recommend.Build(scale, items, "raid", DRUID)
    assert.equals(2, gear[11].id)
    assert.equals(3, gear[12].id)
  end)

  it("weighs a staff against a main hand and off hand pair", function()
    local staff = item(1, "INVTYPE_2HWEAPON", { intellect = 25 }, { weaponType = 8 })
    local mace = item(2, "INVTYPE_WEAPON", { intellect = 15 }, { weaponType = 4 })
    local tome = item(3, "INVTYPE_HOLDABLE", { intellect = 12 }, { weaponType = 5 })
    local gear, total = ns.Recommend.Build(scale, { staff, mace, tome }, "raid", DRUID)
    assert.equals(2, gear[16].id)
    assert.equals(3, gear[17].id)
    assert.equals(27, total)
    staff.stats.intellect = 30
    gear = ns.Recommend.Build(scale, { staff, mace, tome }, "raid", DRUID)
    assert.equals(1, gear[16].id)
    assert.is_nil(gear[17])
  end)
end)

describe("Recommend, on LeagueOfLootAllocation_Data", function()
  local ns = load(CORE)
  _G.LOLA_Data = nil
  local toc = assert(io.open("LeagueOfLootAllocation_Data/LeagueOfLootAllocation_Data.toc")):read("*a")
  for file in toc:gmatch("\n([%w_\\]+%.lua)") do
    assert(loadfile("LeagueOfLootAllocation_Data/" .. file:gsub("\\", "/")))()
  end
  local items = {}
  for id, row in pairs(_G.LOLA_Data.items) do
    items[#items + 1] = ns.Items.FromData(id, row)
  end
  local resto = ns.Scales.Default(4)
  local opts = { class = "DRUID", level = 60, phase = 2 }

  it("fills every slot of a Restoration druid, in cloth or leather, for each stage", function()
    for _, stage in ipairs(ns.Recommend.STAGES) do
      local gear = ns.Recommend.Build(resto, items, stage, opts)
      for _, slot in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 18 }) do
        assert.is_table(gear[slot], stage .. " slot " .. slot)
        assert.is_true((gear[slot].armorType or 0) <= 2, stage .. " slot " .. slot)
      end
    end
  end)

  it("ranks the stages: raid BiS above pre-raid above low effort", function()
    local _, raid = ns.Recommend.Build(resto, items, "raid", opts)
    local _, pre = ns.Recommend.Build(resto, items, "preRaid", opts)
    local _, low = ns.Recommend.Build(resto, items, "lowEffort", opts)
    assert.is_true(raid > pre and pre >= low, ("%g %g %g"):format(raid, pre, low))
  end)
end)

describe("Set bonuses in loadouts", function()
  local ns = load(CORE)
  local scale = { name = "test", weights = { intellect = 1, healing = 1 } }

  it("reads the stat part of WoWSims' set bonuses", function()
    local bonuses =
      ns.Gear.Bonuses({ setBonuses = { [81] = { [3] = { st = { [4] = 23, [5] = 23 } }, [4] = { x = true } } } })
    assert.same({ stats = { healing = 23, spellDamage = 23 } }, bonuses[81][3])
    assert.is_nil(bonuses[81][4]) -- a bonus with no stats counts nothing
  end)

  it("wears two set pieces when their bonus beats what they replace, not when it does not", function()
    local head = item(1, "INVTYPE_HEAD", { intellect = 20 })
    local legs = item(2, "INVTYPE_LEGS", { intellect = 20 })
    local setHead = item(3, "INVTYPE_HEAD", { intellect = 15 }, { setId = 9 })
    local setLegs = item(4, "INVTYPE_LEGS", { intellect = 15 }, { setId = 9 })
    local items = { head, legs, setHead, setLegs }
    local opts = { class = "DRUID", level = 60, phase = 1, bonuses = { [9] = { [2] = { stats = { healing = 15 } } } } }
    local gear, total = ns.Recommend.Build(scale, items, "raid", opts)
    assert.equals(3, gear[1].id)
    assert.equals(4, gear[7].id)
    assert.equals(45, total)
    opts.bonuses = { [9] = { [2] = { stats = { healing = 5 } } } }
    gear = ns.Recommend.Build(scale, items, "raid", opts)
    assert.equals(1, gear[1].id)
    assert.equals(2, gear[7].id)
  end)
end)

describe("Caps", function()
  local ns = load(CORE)

  it("counts hit only up to the spec's cap", function()
    local scale = { name = "bear", specId = 3, weights = { hit = 2, stamina = 1 } }
    local head = item(1, "INVTYPE_HEAD", { hit = 50, stamina = 10 })
    local legs = item(2, "INVTYPE_LEGS", { hit = 50 })
    assert.equals(110, ns.Gear.Score(scale, { [1] = head })) -- 50 hit, under the cap of 80
    assert.equals(170, ns.Gear.Score(scale, { [1] = head, [7] = legs })) -- 100 hit, 80 of it counted
    local hitter = item(3, "INVTYPE_LEGS", { hit = 30 })
    local tough = item(4, "INVTYPE_LEGS", { stamina = 40 })
    local boots = item(5, "INVTYPE_FEET", { stamina = 40 })
    local gear = { [1] = head, [7] = legs }
    assert.equals(0, ns.Gear.Compare(scale, gear, hitter).delta) -- 30 hit for 50, all of it past the cap
    assert.equals(-20, ns.Gear.Compare(scale, gear, tough).delta) -- 40 stamina for 50 hit, 20 of it past the cap
    assert.equals(40, ns.Gear.Compare(scale, gear, boots).delta)
  end)

  it("leaves a healer's scale uncapped", function()
    local scale = { name = "resto", specId = 4, weights = { hit = 1 } }
    assert.equals(300, ns.Gear.Score(scale, { [1] = item(1, "INVTYPE_HEAD", { hit = 300 }) }))
  end)
end)

describe("Loadouts under caps", function()
  local ns = load(CORE)

  it("takes a slot's second best when the best only adds hit past the cap", function()
    local scale = { name = "bear", specId = 3, weights = { hit = 2, stamina = 1 } }
    local items = {
      item(1, "INVTYPE_HEAD", { hit = 80 }),
      item(2, "INVTYPE_LEGS", { hit = 60 }), -- 120 on its own, but past the cap with the head
      item(3, "INVTYPE_LEGS", { stamina = 100 }),
    }
    local gear, total = ns.Recommend.Build(scale, items, "raid", { class = "DRUID", level = 60, phase = 1 })
    assert.equals(3, gear[7].id)
    assert.equals(260, total)
  end)
end)

describe("Unique-Equipped and factions", function()
  local ns = load(CORE)
  local scale = { weights = { healing = 1 } }
  local HORDE = { class = "DRUID", level = 60, phase = 1, faction = 2 }

  it("wears no more of a limit category than it allows", function()
    local items = {
      item(1, "INVTYPE_FINGER", { healing = 30 }, { limit = { 710, 1 } }),
      item(2, "INVTYPE_FINGER", { healing = 29 }, { limit = { 710, 1 } }),
      item(3, "INVTYPE_FINGER", { healing = 10 }),
    }
    local gear = ns.Recommend.Build(scale, items, "raid", HORDE)
    assert.same({ 1, 3 }, { gear[11].id, gear[12].id })
  end)

  it("leaves out the other faction's items and vendors", function()
    local items = {
      item(1, "INVTYPE_HEAD", { healing = 30 }, { faction = 1 }),
      item(2, "INVTYPE_HEAD", { healing = 20 }, { sources = { { "v", 5, 0, 1 } } }),
      item(3, "INVTYPE_HEAD", { healing = 10 }, { sources = { { "v", 5, 0, 1 }, { "v", 6, 0, 2 } } }),
    }
    local gear = ns.Recommend.Build(scale, items, "raid", HORDE)
    assert.equals(3, gear[1].id)
  end)
end)

describe("The search for the best set", function()
  local ns = load(CORE)
  local scale = { weights = { healing = 1 } }
  local function build(items, bonuses)
    local opts = { class = "DRUID", level = 60, phase = 1, bonuses = bonuses }
    local gear, score = ns.Recommend.Build(scale, items, "lowEffort", opts)
    local ids = {}
    for slot, it in pairs(gear) do
      ids[slot] = it.id
    end
    return ids, score
  end

  it("comes back to a set when a later one has changed the gear", function()
    local items = {
      -- set 1 goes in first; set 2 pays more, without it
      item(1, "INVTYPE_HEAD", { healing = 10 }, { setId = 1 }),
      item(2, "INVTYPE_CHEST", { healing = 10 }, { setId = 1 }),
      item(3, "INVTYPE_CHEST", { healing = 12 }, { setId = 2 }),
      item(4, "INVTYPE_LEGS", { healing = 10 }, { setId = 2 }),
      item(5, "INVTYPE_HEAD", { healing = 15 }),
      item(6, "INVTYPE_CHEST", { healing = 16 }),
      item(7, "INVTYPE_LEGS", { healing = 11 }),
    }
    local bonuses = { [1] = { [2] = { stats = { healing = 13 } } }, [2] = { [2] = { stats = { healing = 14 } } } }
    local gear, score = build(items, bonuses)
    assert.same({ [1] = 5, [5] = 3, [7] = 4 }, gear)
    assert.equals(51, score)
  end)

  it("moves a limited item to another slot to keep a set's bonus", function()
    local items = {
      item(1, "INVTYPE_HEAD", { healing = 20 }, { limit = { 7, 1 } }),
      item(2, "INVTYPE_CHEST", { healing = 21 }, { limit = { 7, 1 } }),
      item(3, "INVTYPE_HEAD", { healing = 5 }, { setId = 1 }),
      item(4, "INVTYPE_CHEST", { healing = 10 }, { setId = 1 }),
      item(5, "INVTYPE_LEGS", { healing = 10 }, { setId = 1 }),
    }
    local gear, score = build(items, { [1] = { [2] = { stats = { healing = 8 } } } })
    assert.same({ [1] = 1, [5] = 4, [7] = 5 }, gear) -- 20 + 10 + 10 + 8, not 5 + 21 + 10 + 8
    assert.equals(48, score)
  end)
end)

describe("Choices with set bonuses", function()
  local ns = load(CORE)

  it("ranks a set piece with its share of the bonus the loadout around it would lose", function()
    local scale = { weights = { healing = 1 } }
    local tierHead = item(1, "INVTYPE_HEAD", { healing = 70 }, { setId = 9 })
    local crown = item(2, "INVTYPE_HEAD", { healing = 100 })
    local tierChest = item(3, "INVTYPE_CHEST", { healing = 70 }, { setId = 9 })
    local bonuses = { [9] = { [2] = { stats = { healing = 65 } } } }
    local c = ns.Recommend.Candidates(scale, { tierHead, crown, tierChest }, "raid", DRUID)
    local around = { gear = { [1] = tierHead, [5] = tierChest }, scale = scale, bonuses = bonuses }
    local choices = ns.Recommend.Choices(c, 1, 10, around)
    assert.same({ 1, 2 }, { choices[1].items[1].id, choices[2].items[1].id })
    assert.same({ 135, 100 }, { choices[1].score, choices[2].score })
    choices = ns.Recommend.Choices(c, 1, 10) -- no gear around it: the item alone
    assert.equals(2, choices[1].items[1].id)
  end)
end)

describe("Healing procs", function()
  local ns = load(CORE)

  it("count as the healing bonus that heals as much per second", function()
    -- 720 healing at most every 10 s, one roll in 2 s after: 60 a second, at 0.4 a second per point: 150
    local wisp = { on = "proc", chance = 1, icd = 10, heal = 720 }
    assert.near(150, ns.Procs.Value({ weights = { healing = 1 } }, wisp), 1e-9)
    assert.equals(0, ns.Procs.Value({ weights = { attackPower = 1 } }, wisp))
  end)
end)

describe("Enchants", function()
  local ns = load(CORE)
  local scale = { weights = { healing = 1, spirit = 1.4 } }
  local who = { class = "DRUID", professions = {} }
  local enchants = {
    [1] = { t = 6, st = { [4] = 24 } }, -- bracer, healing
    [2] = { t = 6, st = { [13] = 20 } }, -- bracer, spirit: 28 under the scale
    [3] = { t = 13, et = 1, st = { [4] = 81 } }, -- two-hand only
    [4] = { t = 13, et = 2, st = { [13] = 9 } }, -- shield only
    [5] = { t = 13, st = { [4] = 55 } }, -- any weapon
    [6] = { t = 6, cls = { 1 }, st = { [4] = 99 } }, -- warriors only
    [7] = { t = 10 }, -- no stats: speed
    [8] = { t = 6, p = 2, st = { [4] = 99 } }, -- phase 2
  }

  it("picks the best that fits the item and the class", function()
    assert.equals(2, ns.Enchants.Best(scale, enchants, { equipLoc = "INVTYPE_WRIST" }, 9, who))
    assert.equals(3, ns.Enchants.Best(scale, enchants, { equipLoc = "INVTYPE_2HWEAPON" }, 16, who))
    assert.equals(5, ns.Enchants.Best(scale, enchants, { equipLoc = "INVTYPE_WEAPON" }, 16, who))
    assert.equals(4, ns.Enchants.Best(scale, enchants, { equipLoc = "INVTYPE_SHIELD" }, 17, who))
    assert.is_nil(ns.Enchants.Best(scale, enchants, { equipLoc = "INVTYPE_FEET" }, 8, who))
  end)

  it("give each slot its own enchant when several share an effect", function()
    local row = { t = 10, n = "Boots", spell = 1, st = { [1] = 5 }, alt = { { t = 2, n = "Necklace", spell = 2 } } }
    assert.equals("Boots", ns.Enchants.For(row, { equipLoc = "INVTYPE_FEET" }).n)
    local neck = ns.Enchants.For(row, { equipLoc = "INVTYPE_NECK" })
    assert.same({ "Necklace", 2, 5 }, { neck.n, neck.spell, neck.st[1] })
    assert.is_nil(ns.Enchants.For(row, { equipLoc = "INVTYPE_HEAD" }))
    assert.equals(
      9,
      ns.Enchants.Best({ weights = { agility = 1 } }, { [9] = row }, { equipLoc = "INVTYPE_NECK" }, 2, who)
    )
  end)

  it("count melee haste for attacks only, and a scope's crit for shots", function()
    local melee = { weights = { attackPower = 1, haste = 2, crit = 2 } }
    local hunter = { weights = { attackPower = 0.2, rangedAttackPower = 1, haste = 2, crit = 2 } }
    local healer = { weights = { healing = 1, haste = 2, crit = 2 } }
    local rapidity, scope = { meleeHaste = 10 }, { rangedCrit = 28 }
    assert.same({ 20, 20, 0 }, {
      ns.Scales.Score(melee, rapidity),
      ns.Scales.Score(hunter, rapidity),
      ns.Scales.Score(healer, rapidity),
    })
    assert.same({ 0, 56, 0 }, {
      ns.Scales.Score(melee, scope),
      ns.Scales.Score(hunter, scope),
      ns.Scales.Score(healer, scope),
    })
  end)

  it("are listed for a slot, best first", function()
    local list = ns.Enchants.List(scale, enchants, { equipLoc = "INVTYPE_WRIST" }, 9, who)
    assert.same({ 2, 1 }, { list[1].id, list[2].id })
  end)

  it("count resistances a little when the scale does not weigh them: +5 to all beats +5 to one", function()
    local cloak = { equipLoc = "INVTYPE_CLOAK" }
    local resists = {
      [1] = { t = 4, st = { [33] = 5 } },
      [2] = { t = 4, st = { [32] = 5, [33] = 5, [34] = 5, [35] = 5, [36] = 5 } },
    }
    local list = ns.Enchants.List(scale, resists, cloak, 15, who)
    assert.equals(2, list[1].id)
    assert.near(2.5, list[1].score, 1e-9)
    assert.near(0.5, list[2].score, 1e-9)
    assert.equals("+5 All resistances", ns.Enchants.Text(resists[2], tostring))
    assert.equals("+5 fireResistance", ns.Enchants.Text(resists[1], tostring))
  end)

  it("count a proc that doubles your spirit as that spirit, for the time it is up", function()
    local insight = { [1] = { t = 13, pct = { stat = 13, pct = 100, chance = 0.35, icd = 45, dur = 10 } } }
    local mace = { equipLoc = "INVTYPE_WEAPON" }
    local list = ns.Enchants.List(scale, insight, mace, 16, { class = "DRUID", base = { spirit = 300 } })
    local uptime = 10 / (45 + 1 / (0.35 * 0.5))
    assert.near(uptime * 300 * 1.4, list[1].score, 1e-9)
    assert.equals(0, ns.Enchants.List(scale, insight, mace, 16, who)[1].score) -- no spirit known: not scored
  end)

  it("count Crusader's strength for the time it is up, by hand and by how often the spec hits", function()
    local crusader = { [1] = { t = 13, fx = { { on = "proc", ppm = 1, dur = 15, st = { [0] = 100 } } } } }
    local sword = { equipLoc = "INVTYPE_WEAPON" }
    local function value(slot, specId, weights)
      local s = { specId = specId, weights = weights or { attackPower = 1, strength = 2 } }
      return ns.Enchants.List(s, crusader, sword, slot, who)[1].score
    end
    assert.near(200 * (1 - math.exp(-3 * 0.8 * 15 / 60)), value(16), 1e-9)
    assert.near(200 * (1 - math.exp(-1.5 * 0.8 * 15 / 60)), value(17), 1e-9)
    assert.near(200 * (1 - math.exp(-4 * 0.8 * 15 / 60)), value(16, 16), 1e-9) -- Arms strikes more
    assert.equals(0, value(16, nil, { spellDamage = 1, strength = 1 })) -- a caster does not hit with it
  end)

  it("count Fiery Weapon as the damage it does", function()
    local fiery = { [1] = { t = 13, fx = { { on = "proc", ppm = 6, hit = 40 } } } }
    local s = { weights = { attackPower = 1, effectDamage = 5 } }
    local list = ns.Enchants.List(s, fiery, { equipLoc = "INVTYPE_WEAPON" }, 16, who)
    assert.near(40 * 3 * 0.8 * 6 / 60 * 5, list[1].score, 1e-9)
  end)

  it("count armor a little when the scale does not weigh it", function()
    local armor = { [1] = { t = 4, st = { [28] = 70 } } }
    assert.near(1.4, ns.Enchants.List(scale, armor, { equipLoc = "INVTYPE_CLOAK" }, 15, who)[1].score, 1e-9)
    local tank = { weights = { armor = 0.5 } }
    assert.near(35, ns.Enchants.List(tank, armor, { equipLoc = "INVTYPE_CLOAK" }, 15, who)[1].score, 1e-9)
  end)

  it("go into LOLA's loadouts", function()
    local items = { ns.Items.FromData(10, { t = 6, q = 3, l = 60, st = { [4] = 20 } }) }
    local loadout = ns.Loadouts.Preset(scale, items, "raid", { class = "DRUID", level = 60, enchants = enchants })
    assert.same({ id = 10, e = 2 }, loadout.slots[9])
  end)
end)

describe("Items not to be had", function()
  local ns = load(CORE)

  it("are never recommended", function()
    local gone = ns.Items.FromData(1, { t = 1, q = 2, l = 50, gone = true, src = {} })
    assert.is_false(ns.Recommend.Allowed(gone, "raid", {}))
  end)
end)
