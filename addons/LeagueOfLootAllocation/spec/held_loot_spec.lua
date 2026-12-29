-- Loot from a boss or trash whose name and id the game hides from addons: it is listed all the same (Game/Loot.lua).
describe("Loot from a target the game hides", function()
  local SECRET = "secret"
  local ns, saved, onEvent, posted, target, guid, source

  local function set(name, value)
    saved[name] = saved[name] or { _G[name] }
    _G[name] = value
  end

  local function returns(...)
    local v = { ... }
    return function()
      return unpack(v)
    end
  end

  before_each(function()
    saved, posted, target, guid, source = {}, {}, SECRET, SECRET, nil
    set("LOLA_DB", {})
    set("issecretvalue", function(v)
      return v == SECRET
    end)
    set("GetServerTime", returns(1000))
    set("GetTime", returns(50))
    set("CreateFrame", function()
      return {
        SetScript = function(_, _, fn)
          onEvent = fn
        end,
        RegisterEvent = function() end,
      }
    end)
    set("IsInRaid", returns(true))
    set("IsInInstance", returns(true, "raid"))
    set("UnitName", function()
      return target
    end)
    set("UnitGUID", function()
      return guid
    end)
    set("GetLootSourceInfo", function()
      return source
    end)
    set("LootFrame", { IsShown = returns(true) })
    set("GetNumLootItems", returns(1))
    set("GetLootSlotLink", returns("|Hitem:11:0|h[Axe]|h"))
    set("GetLootSlotInfo", returns(nil, "Axe", 1, nil, 4))
    set("C_Item", { GetItemInfo = function() end, GetItemCount = returns(0) })
    ns = require("spec.helpers.load")({
      "Core/Loot/Ledger.lua",
      "Core/Loot/Prices.lua",
      "Core/Loot/Session.lua",
      "Core/Loot/SoftRes.lua",
      "Core/Loot/Rolls.lua",
    })
    ns.Comm = { On = function() end }
    ns.LootRolls = {
      Keys = returns({}),
      PostLoot = function(boss, ids)
        posted[#posted + 1] = { boss or "none", #ids }
      end,
    }
    assert(loadfile("Game/Loot.lua"))("LOLA", ns)
  end)

  after_each(function()
    for name, old in pairs(saved) do
      _G[name] = old[1]
    end
  end)

  it("is added with Alt-click, without the name", function()
    assert.is_truthy(ns.Loot.AddHeld("item:11"))
    assert.equals("?", ns.Loot.Held()[1].boss)
  end)

  it("is listed when the loot opens, and once while it opens again", function()
    source = "Creature-1"
    onEvent(nil, "LOOT_OPENED")
    onEvent(nil, "LOOT_OPENED")
    assert.same({ { "none", 1 } }, posted) -- raid chat: "Loot from the boss"
    assert.equals("?", LOLA_DB.loot.held[1].boss)
    source = "Creature-2" -- the same item from another one
    onEvent(nil, "LOOT_OPENED")
    assert.equals(2, #LOLA_DB.loot.held)
  end)

  it("is listed when the game hides where it came from too", function()
    source = SECRET
    onEvent(nil, "LOOT_OPENED")
    assert.equals(1, #LOLA_DB.loot.held)
    for key in pairs(LOLA_DB.loot.lootSeen) do
      assert.is_nil(key:find(SECRET, 1, true))
    end
  end)

  it("has the name when the game shows it", function()
    target, guid = "Anara", "Creature-3"
    onEvent(nil, "LOOT_OPENED")
    assert.same({ { "Anara", 1 } }, posted)
    assert.equals("Anara", LOLA_DB.loot.held[1].boss)
  end)
end)
