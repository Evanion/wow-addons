-- Finished trades said in raid chat: the lines, and the game's events in the order it sends them.
local load = require("spec.helpers.load")

local LEGS = "|cffa335ee|Hitem:22721::::::::60|h[Moonwoven Leggings]|h|r"
local BAND = "|cffa335ee|Hitem:22722::::::::60|h[Band of Sulfuras]|h|r"

local function side(money, ...)
  local s = { money = money, items = {} }
  for i, link in ipairs({ ... }) do
    s.items[i] = { link = link, n = 1, quality = 4 }
  end
  return s
end

describe("A trade's lines", function()
  local Trades = load({ "Core/Loot/Trades.lua" }).Trades
  local function line(mine, theirs)
    local lines = Trades.Lines("Velise", mine, theirs)
    assert.equals(1, #lines)
    return lines[1]
  end

  it("says who gave what, and for how much", function()
    assert.equals("I gave " .. LEGS .. " to Velise.", line(side(0, LEGS), side(0)))
    assert.equals("Velise gave me " .. LEGS .. ".", line(side(0), side(0, LEGS)))
    assert.equals("I traded " .. LEGS .. " to Velise for 500g.", line(side(0, LEGS), side(5000000)))
    assert.equals("Velise traded me " .. LEGS .. " for 12g 50s.", line(side(125000), side(0, LEGS)))
    assert.equals("Velise gave me 3s 1c.", line(side(0), side(301)))
    assert.equals("I traded " .. LEGS .. " to Velise for " .. BAND .. ".", line(side(0, LEGS), side(0, BAND)))
    local stack = { money = 0, items = { { link = LEGS, n = 5 } } }
    assert.equals("I gave " .. LEGS .. " x5 to Velise.", line(stack, side(0)))
  end)

  it("never cuts a link: a long trade takes more lines", function()
    local lines = Trades.Lines("Velise", side(0, LEGS, BAND, LEGS, BAND, LEGS, BAND), side(5000000))
    local links = 0
    for _, l in ipairs(lines) do
      assert.is_true(#l <= 255)
      links = links + select(2, l:gsub("|h|r", ""))
    end
    assert.equals(6, links)
    assert.equals("Velise gave me 500g.", lines[#lines])
  end)

  it("leaves water and an empty trade unsaid", function()
    local water = { money = 0, items = { { link = LEGS, n = 20, quality = 1 } } }
    assert.is_false(Trades.Worth(water, side(0)))
    assert.is_true(Trades.Worth(water, side(1)))
    assert.is_true(Trades.Worth(side(0), side(0, LEGS)))
  end)
end)

describe("Trades in the game", function()
  local saved, NAMES =
    {}, {
      "CreateFrame",
      "IsInRaid",
      "ERR_TRADE_COMPLETE",
      "GetTradePlayerItemInfo",
      "GetTradePlayerItemLink",
      "GetTradeTargetItemInfo",
      "GetTradeTargetItemLink",
      "GetPlayerTradeMoney",
      "GetTargetTradeMoney",
    }
  local ns, fire, said, mine, gold, leads, raid, theirs, back

  before_each(function()
    for _, n in ipairs(NAMES) do
      saved[n] = _G[n]
    end
    said, mine, gold, leads, raid = {}, { LEGS }, 5000000, true, true
    theirs, back = {}, {}
    _G.CreateFrame = function()
      return {
        RegisterEvent = function() end,
        SetScript = function(_, _, fn)
          fire = function(...)
            fn(nil, ...)
          end
        end,
      }
    end
    _G.IsInRaid = function()
      return raid
    end
    _G.ERR_TRADE_COMPLETE = "Trade complete."
    _G.GetTradePlayerItemInfo = function(i)
      if mine[i] then
        return "Moonwoven Leggings", 1, 1, 4
      end
    end
    _G.GetTradePlayerItemLink = function(i)
      return mine[i]
    end
    _G.GetTradeTargetItemInfo = function(i)
      if theirs[i] then
        return "Moonwoven Leggings", 1, 1, 4
      end
    end
    _G.GetTradeTargetItemLink = function(i)
      return theirs[i]
    end
    _G.GetPlayerTradeMoney = function()
      return 0
    end
    _G.GetTargetTradeMoney = function()
      return gold
    end
    ns = load({ "Core/Loot/Trades.lua" })
    ns.Comm = {
      UnitFull = function()
        return "Velise"
      end,
    }
    ns.LootRolls = {
      CanAdd = function()
        return leads
      end,
      Returned = function(...)
        back[#back + 1] = { ... }
      end,
    }
    ns.Loot = {
      Tell = function(text)
        said[#said + 1] = text
      end,
    }
    assert(loadfile("Game/Trades.lua"))("LOLA", ns)
  end)

  after_each(function()
    for _, n in ipairs(NAMES) do
      _G[n] = saved[n]
    end
  end)

  local function trade()
    fire("TRADE_SHOW")
    fire("TRADE_ACCEPT_UPDATE", 1, 0)
    mine, gold = {}, 0 -- the window empties before the game says it is done
    fire("TRADE_ACCEPT_UPDATE", 0, 0)
    fire("UI_INFO_MESSAGE", 1, "Trade complete.")
  end

  it("says a finished trade once, and knows what it named", function()
    trade()
    fire("UI_INFO_MESSAGE", 1, "Trade complete.")
    assert.same({ "I traded " .. LEGS .. " to Velise for 500g." }, said)
    assert.is_true(ns.TradeLog.Told(22721, "Velise"))
    assert.is_false(ns.TradeLog.Told(22721, "Orwyn"))
    assert.is_false(ns.TradeLog.Told(22722, "Velise"))
  end)

  it("passes on an item given back", function()
    mine, gold, theirs = {}, 0, { LEGS }
    fire("TRADE_SHOW")
    fire("TRADE_ACCEPT_UPDATE", 0, 1)
    fire("UI_INFO_MESSAGE", 1, "Trade complete.")
    assert.same({ "Velise gave me " .. LEGS .. "." }, said)
    assert.same({ { "Velise", 22721, true } }, back)
  end)

  it("says nothing of a cancelled trade, or the next one's leftovers", function()
    fire("TRADE_SHOW")
    fire("TRADE_ACCEPT_UPDATE", 1, 0)
    fire("UI_INFO_MESSAGE", 1, "Trade cancelled.")
    fire("TRADE_SHOW")
    fire("UI_INFO_MESSAGE", 1, "Trade complete.")
    assert.same({}, said)
  end)

  it("stays quiet outside a raid, and for those who hand out no loot", function()
    leads = false
    trade()
    leads, raid, mine = true, false, { LEGS }
    trade()
    assert.same({}, said)
    assert.is_false(ns.TradeLog.Told(22721, "Velise")) -- an awarded item is still said as before
  end)
end)

describe("awards waiting for a trade", function()
  local Trades = load({ "Core/Loot/Trades.lua" }).Trades
  local NOW = 1000000

  local function item(id, player, ago)
    return { it = { id = id, award = player and { p = player } }, t = NOW - ago }
  end

  it("are the player's own, from the last hours", function()
    local fresh = item(18422, "Velise", 600)
    local list = { item(277172, "Velise", 2 * 86400), item(18422, "Orwyn", 600), item(17064, nil, 600), fresh }
    assert.same({ fresh.it }, Trades.Owed(list, "Velise", NOW))
  end)

  it("end when the item came from the boss's loot, one copy at a time", function()
    local a, b = item(18422, "Velise", 600), item(18422, "Velise", 500)
    Trades.Given({ a, b }, 18422, "Orwyn", NOW)
    assert.equals(2, #Trades.Owed({ a, b }, "Velise", NOW))
    Trades.Given({ a, b }, 18422, "Velise", NOW)
    assert.same({ b.it }, Trades.Owed({ a, b }, "Velise", NOW))
  end)
end)
