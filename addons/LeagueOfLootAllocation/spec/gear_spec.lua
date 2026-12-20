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
  "Core/Caps.lua",
}

local function item(id, equipLoc, stats, extra)
  local out = { id = id, equipLoc = equipLoc, stats = stats or {} }
  for k, v in pairs(extra or {}) do
    out[k] = v
  end
  return out
end

describe("Gear.Compare", function()
  local ns = load(CORE)
  local scale = { name = "test", weights = { strength = 1, mainHandDps = 2, offHandDps = 1 } }

  it("weighs a ring against the weaker of the two", function()
    local gear =
      { [11] = item(1, "INVTYPE_FINGER", { strength = 10 }), [12] = item(2, "INVTYPE_FINGER", { strength = 4 }) }
    local best = ns.Gear.Compare(scale, gear, item(3, "INVTYPE_FINGER", { strength = 7 }))
    assert.equals(12, best.slot)
    assert.equals(3, best.delta)
  end)

  it("weighs a two-hander against main hand and off hand together", function()
    local gear = {
      [16] = item(1, "INVTYPE_WEAPON", { strength = 5 }, { dps = 40 }),
      [17] = item(2, "INVTYPE_SHIELD", { strength = 5 }),
    }
    -- before: 5 + 40*2 + 5 = 90; after: 20 + 50*2 = 120
    local best = ns.Gear.Compare(scale, gear, item(3, "INVTYPE_2HWEAPON", { strength = 20 }, { dps = 50 }))
    assert.equals(16, best.slot)
    assert.equals(30, best.delta)
    assert.equals(2, best.replaced[17].id)
  end)

  it("counts a main hand's speed, slow over fast, and never an off hand's", function()
    local speedy = { name = "speed", weights = { mainHandDps = 2, offHandDps = 1, weaponSpeed = 100 } }
    local function score(speed, slot)
      return (ns.Gear.ItemScore(speedy, item(1, "INVTYPE_WEAPON", {}, { dps = 50, speed = speed }), slot))
    end
    assert.equals(100, score(2.6, 16))
    assert.near(130, score(2.9, 16), 1e-9)
    assert.near(20, score(1.8, 16), 1e-9)
    assert.equals(50, score(1.8, 17))
    assert.equals(score(nil, 16), score(2.6, 16)) -- a weapon whose speed is not known
    local bows = { name = "bows", weights = { rangedDps = 3, rangedSpeed = -16, weaponSpeed = 100 } }
    local bow = item(2, "INVTYPE_RANGED", {}, { dps = 40, speed = 1.8 })
    assert.near(136, (ns.Gear.ItemScore(bows, bow, 18)), 1e-9) -- a fast bow, for a hunter who only shoots
  end)

  it("takes the two-hander off for an off-hand item and an owned main hand, or says it needs one", function()
    local gear = { [16] = item(1, "INVTYPE_2HWEAPON", { strength = 20 }, { dps = 50 }) }
    local off = item(2, "INVTYPE_HOLDABLE", { strength = 5 })
    local best = ns.Gear.Compare(scale, gear, off, nil, nil, { item(3, "INVTYPE_WEAPON", {}, { dps = 40 }) })
    assert.equals(17, best.slot)
    assert.equals(5 + 40 * 2 - 120, best.delta)
    assert.equals(1, best.replaced[16].id)
    assert.equals(3, best.with.id)
    local alone = ns.Gear.Compare(scale, gear, off)
    assert.is_true(alone.needsMain)
    assert.equals(0, alone.delta)
  end)

  it("puts a one-hander in the off hand only for a class that dual wields", function()
    local gear = {
      [16] = item(1, "INVTYPE_WEAPON", {}, { dps = 40 }),
      [17] = item(2, "INVTYPE_WEAPON", {}, { dps = 10 }),
    }
    local weapon = item(3, "INVTYPE_WEAPON", {}, { dps = 30 })
    assert.equals(16, ns.Gear.Compare(scale, gear, weapon, nil, false).slot)
    local best = ns.Gear.Compare(scale, gear, weapon, nil, true)
    assert.equals(17, best.slot)
    assert.equals(20, best.delta)
  end)

  it("keeps a unique item out of the second slot", function()
    local gear = { [13] = item(5, "INVTYPE_TRINKET", { strength = 1 }), [14] = item(6, "INVTYPE_TRINKET") }
    local best = ns.Gear.Compare(scale, gear, item(5, "INVTYPE_TRINKET", { strength = 1 }, { unique = true }))
    assert.equals(13, best.slot)
    assert.equals(0, best.delta)
  end)

  it("counts a set bonus the item completes, and one it breaks", function()
    local bonuses = { [100] = { [2] = { stats = { strength = 50 } } } }
    local gear = {
      [1] = item(1, "INVTYPE_HEAD", { strength = 5 }, { setId = 100 }),
      [3] = item(2, "INVTYPE_SHOULDER", { strength = 5 }),
    }
    local piece = item(3, "INVTYPE_SHOULDER", { strength = 4 }, { setId = 100 })
    assert.equals(-1 + 50, ns.Gear.Compare(scale, gear, piece, bonuses).delta)
    gear[3] = piece
    assert.equals(
      10 - 4 - 50,
      ns.Gear.Compare(scale, gear, item(4, "INVTYPE_SHOULDER", { strength = 10 }), bonuses).delta
    )
  end)

  it("values a tier piece by the bonus it unlocks: the 4th the 4-piece, the 5th the 5-piece, the 6th none", function()
    local bonuses = {
      [200] = {
        [2] = { stats = { strength = 10 } },
        [4] = { stats = { strength = 30 } },
        [5] = { stats = { strength = 80 } },
      },
    }
    local slots =
      { "INVTYPE_HEAD", "INVTYPE_SHOULDER", "INVTYPE_CHEST", "INVTYPE_HAND", "INVTYPE_LEGS", "INVTYPE_FEET" }
    local slotIds = { 1, 3, 5, 10, 7, 8 }
    local function wearing(n)
      local gear = {}
      for i = 1, 6 do
        gear[slotIds[i]] = item(10 + i, slots[i], { strength = 5 }, i <= n and { setId = 200 } or nil)
      end
      return gear
    end
    local function adding(n) -- the (n+1)th piece, in place of a piece that is not of the set
      return ns.Gear.Compare(scale, wearing(n), item(20 + n, slots[n + 1], { strength = 5 }, { setId = 200 }), bonuses)
    end
    assert.equals(30, adding(3).delta)
    assert.equals(80, adding(4).delta)
    assert.equals(0, adding(5).delta)
  end)

  it("counts stats against a creature type as often as the phase's bosses are it", function()
    local raids = { a = { p = 1, b = { { 6 }, { 6 }, { 6, 1 }, { 3 } } }, later = { p = 2, b = { { 8 } } } }
    local share = ns.Raids.Share(raids, 1)
    assert.near(2.5 / 4, share[6], 1e-9)
    assert.near(0.5 / 4, share[1], 1e-9)
    assert.is_nil(share[8])
    local against = ns.Raids.Against({ [6] = { [0] = 40 }, [8] = { [0] = 100 } }, share)
    assert.near(25, against.strength, 1e-9)
    local bonuses = ns.Gear.Bonuses({
      raids = raids,
      setBonuses = { [300] = { [4] = { st = { [0] = 10 }, mob = { [6] = { [0] = 8 } } } } },
    })
    assert.near(15, bonuses[300][4].stats.strength, 1e-9)
  end)

  it("counts a set's pieces by slot, whatever versions they come in", function()
    local items = {
      { set = 9, t = 5 },
      { set = 9, t = 5 },
      { set = 9, t = 7 },
      { set = 8, t = 11 },
      { set = 8, t = 11 },
    }
    assert.equals(2, ns.Gear.SetSize(9, items))
    assert.equals(2, ns.Gear.SetSize(8, items)) -- two rings
    assert.equals(0, ns.Gear.SetSize(7, items))
  end)

  it("compares set bonuses too, so the Compare tab agrees with the tooltip", function()
    local full = load({
      "Core/Stats.lua",
      "Core/Scales.lua",
      "Core/Items.lua",
      "Core/Procs.lua",
      "Core/Gear.lua",
      "Core/UI/Screens/Compare.lua",
    })
    local bonuses = { [1] = { [2] = { stats = { strength = 30 } } }, [2] = { [3] = { stats = { strength = 50 } } } }
    local worn = item(1, "INVTYPE_HAND", { strength = 10 }, { setId = 1 })
    local new = item(2, "INVTYPE_HAND", { strength = 12 }, { setId = 2 })
    local has = { [1] = 2, [2] = 2 }
    local rows = full.Compare.Rows({ weights = { strength = 1 } }, worn, new, 10, {
      pieces = function(id)
        return has[id]
      end,
      bonuses = bonuses,
    })
    local score = rows[#rows]
    assert.same({ "40.0", "62.0", "+22" }, { score.worn, score.new, score.change })
    local changes = {}
    for _, r in ipairs(rows) do
      if r.label and r.label:find(" of ") then
        changes[#changes + 1] = r.change
      end
    end
    assert.same({ "-30", "+50" }, changes)
  end)

  it("counts the damage a set bonus's effect adds, by build, else by spec", function()
    local bonuses = load(CORE).Gear.Bonuses({ -- read once: a fresh copy of the addon
      setBonuses = { [142] = { [2] = { x = true }, [3] = { dps = { ["11:combat"] = 4, ["11"] = 20 } } } },
    })
    local gear = {}
    for i, slot in ipairs({ 3, 5, 10 }) do
      gear[slot] = item(i, "INVTYPE_CHEST", {}, { setId = 142 })
    end
    local function value(specId, build)
      local s = { specId = specId, build = build, weights = { effectDamage = 3 } }
      return ns.Gear.SetValue(s, gear, bonuses)
    end
    assert.equals(12, value(11, "11:combat"))
    assert.equals(60, value(11, nil)) -- the player's own scale: no build
    assert.equals(0, value(16, "16:arms"))
    gear[10] = nil
    assert.equals(0, value(11, "11:combat"))
  end)

  it("refuses an item that has no slot", function()
    assert.is_nil(ns.Gear.Compare(scale, {}, item(1, "INVTYPE_BAG")))
  end)
end)

describe("Procs", function()
  local ns = load(CORE)
  local scale = { weights = { strength = 1 } }

  it("values an on-use effect by its length over its cooldown", function()
    assert.near(20 / 120 * 100, ns.Procs.Value(scale, { on = "use", dur = 20, cd = 120, st = { [0] = 100 } }), 1e-9)
  end)

  it("values a per-minute proc by the chance it is up", function()
    local uptime = ns.Procs.Uptime({ on = "proc", ppm = 1, dur = 12 })
    assert.near(1 - math.exp(-12 / 60), uptime, 1e-9)
  end)

  it("lets an internal cooldown longer than the effect space the procs", function()
    local uptime = ns.Procs.Uptime({ on = "proc", chance = 0.1, icd = 45, dur = 10 })
    assert.near(10 / (45 + 1 / (0.1 * ns.Procs.ROLLS_PER_SECOND)), uptime, 1e-9)
  end)

  it("counts an always-on equip bonus in full", function()
    assert.equals(14, ns.Procs.Value(scale, { on = "equip", st = { [0] = 14 } }))
  end)

  it("counts a weapon's damage on hit for those who hit with it", function()
    local Procs = ns.Procs
    local doomsaw = { on = "proc", ppm = 1, hit = 420 }
    local melee = { weights = { attackPower = 1, effectDamage = 2 } }
    local arms = { specId = 16, weights = { attackPower = 1, effectDamage = 2 } }
    local mage = { weights = { spellDamage = 1 } }
    local archer = { weights = { rangedAttackPower = 1, rangedDps = 3, effectDamage = 2 } }
    assert.near(42, Procs.Value(melee, doomsaw, 16), 1e-9) -- 420 damage, 3 a minute, 2 points each
    assert.near(21, Procs.Value(melee, doomsaw, 17), 1e-9)
    assert.near(56, Procs.Value(arms, doomsaw, 16), 1e-9)
    assert.equals(0, Procs.Value(mage, doomsaw, 16))
    assert.equals(0, Procs.Value(archer, doomsaw, 16))
    assert.near(46.2, Procs.Value(archer, doomsaw, 18), 1e-9)
    assert.equals(0, Procs.Value({ weights = {} }, doomsaw)) -- scored, so the tooltip does not say otherwise
    local frosty = { on = "proc", each = true, hit = 40 }
    assert.near(40 * 3 / 2 * 2, Procs.Value(melee, frosty, 16, 2), 1e-9) -- on every hit of a 2.0 weapon
  end)

  it("counts damage over time once, however often it comes back", function()
    local bleed = { on = "proc", ppm = 60, dot = 100, dotDur = 10 }
    local value = ns.Procs.Value({ weights = { attackPower = 1, effectDamage = 1 } }, bleed, 16)
    assert.near(10, value, 0.001)
  end)

  it("counts on-use and measured damage, and the stats beside it", function()
    local plain = { weights = { attackPower = 1 } }
    assert.near(210 / 90 * 4.5, ns.Procs.Value(plain, { on = "use", cd = 90, hit = 210 }), 1e-9)
    local card = { on = "proc", dps = { melee = 15 }, st = { [14] = 10 }, ppm = 1, dur = 60 }
    assert.near(15 * 4.5 + 10 * (1 - math.exp(-1)), ns.Procs.Value(plain, card, 13), 1e-9)
    assert.equals(0, ns.Procs.Value({ weights = { healing = 1 } }, { dps = { melee = 15 } }, 13))
  end)

  it("does not score an effect that gives no stats", function()
    assert.is_nil(ns.Procs.Value(scale, { on = "proc", chance = 0.03, icd = 2 }))
  end)
end)

describe("Items and scales from LeagueOfLootAllocation_Data", function()
  local ns = load(CORE)
  _G.LOLA_Data = nil
  local toc = assert(io.open("LeagueOfLootAllocation_Data/LeagueOfLootAllocation_Data.toc")):read("*a")
  for file in toc:gmatch("\n([%w_\\]+%.lua)") do
    assert(loadfile("LeagueOfLootAllocation_Data/" .. file:gsub("\\", "/")))()
  end
  local D = _G.LOLA_Data

  it("knows where items go", function()
    assert.equals("INVTYPE_TRINKET", ns.Items.FromData(11815, D.items[11815]).equipLoc) -- Hand of Justice
    assert.equals("INVTYPE_2HWEAPON", ns.Items.FromData(647, D.items[647]).equipLoc) -- Destiny
    assert.equals("INVTYPE_RELIC", ns.Items.FromData(23198, D.items[23198]).equipLoc) -- Idol of Brutality
  end)

  it("gives a weapon its damage per second", function()
    local destiny = ns.Items.FromData(647, D.items[647])
    assert.near((155 + 233) / 2 / 3.6, destiny.dps, 1e-9)
  end)

  it("reads WoWSims' Bear weights under LOLA's names", function()
    local bear = ns.Scales.FromData(D.scales["druid/feralbear/Bear"])
    assert.equals(3, bear.specId)
    assert.is_true(bear.weights.stamina > 1)
    assert.is_true(bear.weights.mainHandDps > 2)
  end)

  it("scores a WoWSims loadout under its spec's scale", function()
    local bear = ns.Scales.FromData(D.scales["druid/feralbear/Bear"])
    local loadout = D.loadouts["druid/feralbear/bear"]
    local gear = {}
    local SLOT = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 } -- WoWSims' ItemSlot order
    for index, spec in pairs(loadout.slots) do
      gear[SLOT[index]] = ns.Items.FromData(spec.id, D.items[spec.id])
    end
    assert.is_true(ns.Gear.Score(bear, gear) > 100)
  end)
end)

describe("Gear.Score past a cap", function()
  local ns = load(CORE)
  local scale = { name = "test", specId = 16, weights = { hit = 1 } }
  local function score(gear)
    return ns.Gear.Score(scale, gear)
  end

  it("counts hit past the cap at nothing with one weapon", function()
    local gear = { [16] = item(1, "INVTYPE_2HWEAPON", { hit = 100 }, { dps = 50 }) }
    assert.near(80, score(gear), 0.001)
  end)

  it("counts hit past the cap at a share with two weapons, up to the dual-wield cap", function()
    local gear = {
      [16] = item(1, "INVTYPE_WEAPON", { hit = 100 }, { dps = 50 }),
      [17] = item(2, "INVTYPE_WEAPON", {}, { dps = 40 }),
    }
    assert.near(80 + 20 * 0.35, score(gear), 0.001)
    gear[16].stats.hit = 400
    assert.near(80 + 190 * 0.35, score(gear), 0.001)
  end)
end)

describe("Caps", function()
  local ns = load(CORE)

  it("says what is reached and what is short, in % and rating, defense in skill", function()
    local scale = { name = "bear", specId = 3, weights = {} }
    local gear = {
      [1] = item(1, "INVTYPE_HEAD", { hit = 61, expertise = 72, defense = 132 }),
    }
    local rows = ns.Caps.Status(scale, gear)
    assert.equals(3, #rows)
    assert.same({ "hit", "expertise", "defense" }, { rows[1].stat, rows[2].stat, rows[3].stat })
    assert.equals("6.1% of 8%", rows[1].haveText)
    assert.equals("19 short", rows[1].note)
    assert.is_false(rows[1].ok)
    assert.equals("reached", rows[2].note)
    assert.equals("432 of 440", rows[3].haveText)
    assert.equals("8 short", rows[3].note)
  end)

  it("counts the enchants on the gear", function()
    local scale = { name = "bear", specId = 3, weights = {} }
    local gear = { [1] = item(1, "INVTYPE_HEAD", { defense = 100 }), [5] = item(2, "INVTYPE_CHEST", {}) }
    gear[1].link, gear[5].link = "|Hitem:1:77:0|h", "|Hitem:2:0:0|h"
    local worn = ns.Caps.Enchanted(gear)
    assert.same({ [1] = 77 }, worn)
    local DEFENSE
    for index, stat in pairs(ns.Stats.FROM_WOWSIMS) do
      DEFENSE = stat == "defense" and index or DEFENSE
    end
    local enchants = { [77] = { st = { [DEFENSE] = 16 } } }
    assert.equals("416 of 440", ns.Caps.Status(scale, gear, nil, worn, enchants)[3].haveText)
    assert.equals("400 of 440", ns.Caps.Status(scale, gear)[3].haveText)
  end)

  it("says what a total is made of: items, enchants and set bonuses", function()
    local scale = { name = "bear", specId = 3, weights = {} }
    local gear = {}
    for slot = 1, 4 do
      gear[slot] = item(slot, "INVTYPE_HEAD", { expertise = 10, defense = 20 }, { setId = 9 })
    end
    local bonuses = { [9] = { [2] = { stats = { defense = 7 } }, [4] = { stats = { expertise = 12 } } } }
    local rows = ns.Caps.Status(scale, gear, bonuses)
    assert.equals("5.2% of 6.5%", rows[2].haveText)
    assert.same({ { "Expertise" }, { "Items", "4%" }, { "Enchants", "0%" }, { "Set bonuses", "1.2%" } }, rows[2].lines)
    assert.equals("387 of 440", rows[3].haveText)
    assert.same({ "Level 60", "300" }, rows[3].lines[2])
    assert.same({ "Set bonuses", "7" }, rows[3].lines[5])
  end)

  it("says what the talents take off a cap", function()
    local scale = { name = "fury", specId = 16, weights = {}, caps = { hit = 50, expertise = 65 } }
    local rows = ns.Caps.Status(scale, { [1] = item(1, "INVTYPE_HEAD", { hit = 30 }) })
    assert.same({ "Talents and race give", "3%" }, rows[1].lines[#rows[1].lines])
    assert.equals(4, #rows[2].lines)
  end)

  it("follows a cap the talents lowered", function()
    local scale = { name = "fury", specId = 16, weights = {}, caps = { hit = 50, expertise = 65 } }
    local rows = ns.Caps.Status(scale, { [1] = item(1, "INVTYPE_HEAD", { hit = 50 }) })
    assert.equals("5% of 5%", rows[1].haveText)
    assert.is_true(rows[1].ok)
  end)

  it("has none for a healer", function()
    assert.same({}, ns.Caps.Status({ name = "resto", specId = 4, weights = {} }, {}))
  end)

  it("counts a shield tank's crushing blows from miss, dodge, parry and block", function()
    local row = ns.Caps.Crushing(440, 20, 25, 50)
    assert.near(5 + 5.6 + 95, row.have, 0.001)
    assert.is_true(row.ok)
    assert.equals("3.4% short", ns.Caps.Crushing(400, 20, 25, 45).note)
  end)
end)
