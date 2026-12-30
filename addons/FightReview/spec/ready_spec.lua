-- Who had a flask or elixirs, food and an oil or stone on at a pull (Core/Ready.lua), with the real list of items.
describe("who was ready at the pull", function()
  local Ready, names, spells
  local MONGOOSE, SUPREME, INTELLECT = 17538, 17628, 1248421

  before_each(function()
    names, spells = { [20750] = "Wizard Oil", [20746] = "Lesser Wizard Oil" }, {}
    _G.C_Item = {
      GetItemNameByID = function(id)
        return names[id]
      end,
      RequestLoadItemDataByID = function() end,
    }
    _G.C_Spell = {
      GetSpellName = function(id)
        return spells[id]
      end,
    }
    local ns = {}
    assert(loadfile("Generated/Consumables.lua"))("FightReview", ns)
    assert(loadfile("Core/Ready.lua"))("FightReview", ns)
    Ready = ns.Ready
  end)
  after_each(function()
    _G.C_Item, _G.C_Spell = nil, nil
  end)

  local function weapons(...)
    return { [16] = { item = 19323, lines = { ... } } }
  end

  local function fight(at, ...)
    return { at = at, prep = { check = { kind = "ready check", ago = 20 }, raiders = { ... } } }
  end

  local function of(f, name, list)
    for i, p in ipairs(Ready.Raid(f, list or { f })) do
      if p.name == name then
        return p, i
      end
    end
  end

  it("names the item, and for food the dishes of that strength", function()
    local f = fight(
      "2026-12-29 20:00",
      { name = "A", buffs = { 1, SUPREME, INTELLECT }, strength = { [INTELLECT] = 15 }, ago = 0 },
      { name = "B", buffs = { MONGOOSE, INTELLECT }, ago = 0 }
    )
    local a = of(f, "A")
    assert.same({ 13512 }, a.drinks[1].items)
    assert.same({ 18254, 250076 }, a.food[1].items)
    assert.is_true(#of(f, "B").food[1].items > 2) -- the game did not tell how strong
  end)

  it("takes a dish it doesn't know for food by the name of its buff", function()
    spells[INTELLECT], spells[99] = "Well Fed", "Well Fed"
    local f = fight("2026-12-29 20:00", { name = "A", buffs = { 99 }, ago = 0 })
    assert.same({ { items = {}, spell = 99 } }, of(f, "A").food)
  end)

  it("says none only of buffs that were read", function()
    local f = fight(
      "2026-12-29 20:00",
      { name = "Now", buffs = { 1 }, ago = 5 },
      { name = "Empty", buffs = {}, ago = 0 },
      { name = "Far" }
    )
    assert.same({}, of(f, "Now").drinks)
    assert.is_nil(of(f, "Empty").drinks)
    assert.is_nil(of(f, "Far").drinks)
  end)

  it("says no oil or stone of others only once the game has shown somebody's", function()
    local before = fight("2026-12-22 20:00", { name = "A", weapons = weapons(), weaponsAgo = 10 })
    assert.is_nil(of(before, "A").weapon)
    local later = fight(
      "2026-12-29 20:00",
      { name = "A", weapons = weapons(), weaponsAgo = 10 },
      { name = "B", weapons = weapons("Wizard Oil (29 min)"), weaponsAgo = 200 },
      { name = "C", weapons = weapons(), weaponsAgo = 200 }
    )
    assert.same({}, of(later, "A").weapon)
    assert.same({ 20750 }, of(later, "B").weapon[1].items)
    assert.is_nil(of(later, "C").weapon) -- read too long ago to say
  end)

  it("knows your own weapon, and learns from it what a stone's line says", function()
    local mine = weapons("Sharpened +8 (29 min)")
    mine[16].enchants = { { 1900, 0, 1 }, { 1643, 1740, 2 } } -- Crusader is no consumable
    local bare = weapons()
    bare[16].enchants = {}
    local f = fight(
      "2026-12-29 20:00",
      { name = "Me", you = true, weapons = mine, weaponsAgo = 0 },
      { name = "B", weapons = weapons("Sharpened +8 (3 min)"), weaponsAgo = 0 },
      { name = "C", weapons = weapons("Windfury 4 (3 min)"), weaponsAgo = 0 }
    )
    assert.same({ { items = { 12404 }, text = "Sharpened +8" } }, of(f, "Me").weapon)
    assert.same({ 12404 }, of(f, "B").weapon[1].items)
    assert.same({ { items = {}, text = "Windfury 4" } }, of(f, "C").weapon) -- unknown, but something is on it
    local alone = fight("2026-12-29 20:00", { name = "Me", you = true, weapons = bare, weaponsAgo = 0 })
    assert.same({}, of(alone, "Me").weapon)
  end)

  it("puts those who lacked something first and counts the night's pulls it knows", function()
    local oil = weapons("Wizard Oil (29 min)")
    local all = { name = "All", buffs = { MONGOOSE, INTELLECT }, ago = 0, weapons = oil, weaponsAgo = 0 }
    local none = { name = "None", buffs = { 1 }, ago = 0 }
    local list = {
      fight("2026-12-28 20:00", all),
      fight("2026-12-29 20:00", all, none),
      fight("2026-12-29 20:10", { name = "All" }, none), -- not known: does not count against them
      fight("2026-12-29 20:20", all, { name = "Far" }, none),
      { at = "2026-12-29 20:30" }, -- saved without the check
    }
    local raid = Ready.Raid(list[4], list)
    assert.same({ "None", "Far", "All" }, { raid[1].name, raid[2].name, raid[3].name })
    assert.same({ 0, 3 }, { raid[1].ready, raid[1].known })
    assert.same({ 0, 0 }, { raid[2].ready, raid[2].known })
    assert.same({ 2, 2 }, { raid[3].ready, raid[3].known })
    assert.same({ 1, 1, 1 }, { Ready.Count(raid, "drinks") })
    assert.is_nil(Ready.Raid(list[5], list))
    list[3].prep.check, list[2].prep.check = nil, nil -- no ready check or pull timer in the minute before
    assert.is_nil(Ready.Raid(list[2], list))
    assert.same({ 1, 1 }, { of(list[4], "All", list).ready, of(list[4], "All", list).known })
  end)
end)
