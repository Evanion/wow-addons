-- Who an item is for, and whether a raider is one of them.
local load = require("spec.helpers.load")

describe("Roles", function()
  local ns = load({
    "Core/Stats.lua",
    "Core/Scales.lua",
    "Core/Usable.lua",
    "Core/Gear.lua",
    "Core/Specs.lua",
    "Core/Roles.lua",
  })
  local Roles = ns.Roles

  local function text(stats, extra)
    local item = extra or {}
    item.stats, item.equipLoc = stats, item.equipLoc or "INVTYPE_CHEST"
    local roles = Roles.OfItem(item)
    return roles and Roles.Text(roles)
  end

  it("tells who an item is for by its stats", function()
    assert.equals("Tank", text({ defense = 5, strength = 20, stamina = 20 }))
    assert.equals("Tank", text({ block = 5, healing = 25, spellDamage = 25 })) -- a paladin's
    assert.equals("Tank", text({ armor = 2000 }, { weaponType = 7 })) -- a shield
    assert.equals("Healer", text({ healing = 33, spellDamage = 11, intellect = 17 }))
    assert.equals("Healer", text({ mp5 = 8 }))
    assert.equals("Caster DPS", text({ healing = 16, spellDamage = 16, hit = 10 }))
    assert.equals("Caster DPS", text({ shadowDamage = 15 }))
    assert.equals("Caster DPS or healer", text({ healing = 22, spellDamage = 22, intellect = 16 }))
    assert.equals("Melee DPS", text({ strength = 23, spellDamage = 13, healing = 13 }))
    assert.equals("Melee DPS", text({}, { weaponType = 1 })) -- a bare axe
    assert.equals("Melee or ranged DPS", text({ agility = 25, crit = 14 }))
    assert.equals("Ranged DPS", text({ agility = 20, intellect = 17 }))
    assert.equals("Ranged DPS", text({}, { rangedType = 1 })) -- a bow
    assert.equals("Any DPS", text({ crit = 14 }))
    assert.is_nil(text({ natureResistance = 20, stamina = 10 }))
  end)

  it("compares a raider's raid spec, or what their class can be, with it", function()
    local healer = { healer = true }
    local function of(...)
      return table.concat({ tostring((Roles.Of(...))), tostring((select(2, Roles.Of(...)))) }, " ")
    end
    assert.equals("Healer yes", of(healer, "PRIEST", 2))
    assert.equals("Caster no", of(healer, "PRIEST", 3))
    assert.equals("Healer? maybe", of(healer, "PRIEST")) -- no report
    assert.equals("Caster no", of(healer, "MAGE")) -- a mage is nothing else
    assert.equals("Tank/Melee no", of(healer, "WARRIOR"))
    assert.equals("Tank yes", of({ tank = true }, "WARRIOR", 3))
    assert.equals("Tank yes", of({ tank = true }, "DRUID", 2, 3)) -- a bear, by their own LOLA
    assert.equals("Melee no", of({ tank = true }, "DRUID", 2, 2))
    assert.equals("Tank yes", of({ tank = true }, "DRUID", 2)) -- Feral, picked by the officers: either
    assert.equals("Melee yes", of({ melee = true }, "HUNTER", 3))
    assert.equals("Healer nil", of(nil, "PRIEST", 1))
    assert.equals("nil nil", of(healer, nil))
  end)

  it("knows which classes have a spec for an item", function()
    assert.is_true(Roles.CanBe({ caster = true }, "PRIEST"))
    assert.is_true(Roles.CanBe({ tank = true }, "DRUID"))
    assert.is_true(Roles.CanBe({ melee = true }, "HUNTER"))
    assert.is_false(Roles.CanBe({ healer = true }, "MAGE"))
    assert.is_false(Roles.CanBe({ caster = true }, "PALADIN"))
  end)
end)
