-- Trading.Pattern turns the game's own message formats (localized) into patterns for its system messages.
local addon = require("spec.helpers.addon")

describe("Trading.Pattern", function()
  local Trading
  before_each(function()
    Trading = addon.load({ "Core/Init.lua", "Core/Accounts.lua", "Core/Deposits.lua", "Core/Trading.lua" }).Trading
  end)

  it("captures the item name from the game's message", function()
    local p = Trading.Pattern("A buyer has been found for your auction of %s.", "unused")
    assert.are.equal("Linen Cloth", ("A buyer has been found for your auction of Linen Cloth."):match(p))
    assert.is_nil(("A buyer has been found for your auction of Linen Cloth"):match(p)) -- whole message only
  end)

  it("falls back when the client has no such format string", function()
    local p = Trading.Pattern(nil, "Your auction of %s has expired.")
    assert.are.equal("Silk", ("Your auction of Silk has expired."):match(p))
  end)

  it("escapes magic characters and handles other languages, numbered placeholders included", function()
    local de = Trading.Pattern("Für Eure Auktion von %s wurde ein Käufer gefunden.", "")
    assert.are.equal("Leinenstoff", ("Für Eure Auktion von Leinenstoff wurde ein Käufer gefunden."):match(de))
    local numbered = Trading.Pattern("Auction (%1$s) sold - 100%% done?", "")
    assert.are.equal("Elixir [Rare]", ("Auction (Elixir [Rare]) sold - 100% done?"):match(numbered))
    local zh = Trading.Pattern("你拍卖的%s已经找到买家。", "")
    assert.are.equal("亚麻布", ("你拍卖的亚麻布已经找到买家。"):match(zh))
  end)

  it("skips system messages the game hands over as secret values (dungeons, raids)", function()
    local secret = setmetatable({}, {
      __index = function()
        error("attempt to index a secret string value")
      end,
    })
    _G.issecretvalue = function(v)
      return v == secret
    end
    assert.has_no.errors(function()
      Trading:OnSystemMessage(secret)
    end)
    _G.issecretvalue = nil
  end)
end)

describe("Trading.BankBags", function()
  local Trading
  before_each(function()
    Trading = addon.load({ "Core/Init.lua", "Core/Accounts.lua", "Core/Deposits.lua", "Core/Trading.lua" }).Trading
  end)

  it("reads the character bank's tabs where the game has them", function()
    local tabs = { Bank = -1, ReagentBag = 5, CharacterBankTab_1 = 6, CharacterBankTab_2 = 7, CharacterBankTab_3 = 8 }
    assert.are.same({ 6, 7, 8 }, Trading.BankBags(tabs))
  end)

  it("else the bank, the reagent bank and the bank bags, never the reagent bag", function()
    local B = { Bank = -1, Reagentbank = -3, ReagentBag = 5 }
    assert.are.same({ -1, -3, 6, 7, 8, 9, 10, 11, 12 }, Trading.BankBags(B))
    assert.are.same({ -1, 5, 6, 7, 8, 9, 10, 11 }, Trading.BankBags({ Bank = -1 })) -- classic: no reagent bag
  end)
end)

describe("Trading.WonFrom", function()
  local Trading
  before_each(function()
    Trading = addon.load({ "Core/Init.lua", "Core/Accounts.lua", "Core/Deposits.lua", "Core/Trading.lua" }).Trading
  end)

  it("reads a won auction's item and count from the game's message", function()
    local name, n = Trading.WonFrom("You won an auction for Murloc Eye (x40)", "You won an auction for %s")
    assert.are.equal("Murloc Eye", name)
    assert.are.equal(40, n)
    name, n = Trading.WonFrom("You won an auction for Mirah's Song", "You won an auction for %s")
    assert.are.equal("Mirah's Song", name)
    assert.are.equal(1, n)
    assert.is_nil(Trading.WonFrom("Your auction of Silk has expired.", "You won an auction for %s"))
  end)
end)

describe("Trading's mailbox and gold records", function()
  local ns, Trading, saved
  local G = {
    "AME_DB",
    "GetServerTime",
    "UnitName",
    "GetInboxNumItems",
    "GetInboxItem",
    "GetInboxHeaderInfo",
    "GetInboxInvoiceInfo",
    "GetMoney",
  }

  before_each(function()
    saved = {}
    for _, k in ipairs(G) do
      saved[k] = _G[k]
    end
    ns = addon.load({ "Core/Init.lua", "Core/Accounts.lua", "Core/Deposits.lua", "Core/Trading.lua" })
    Trading = ns.Trading
    ns.AME = ns.AME or {}
    ns.AME.MarketRealmName = function()
      return "Realm"
    end
    _G.AME_DB = { holdings = {} }
    _G.GetServerTime = function()
      return 1000000
    end
    _G.UnitName = function()
      return "Tyken"
    end
  end)

  after_each(function()
    for _, k in ipairs(G) do
      _G[k] = saved[k]
    end
  end)

  it("keeps a figure a day for 40 days", function()
    local h = { goldDays = { [10] = 5, [60] = 7 } }
    Trading.NoteGold(h, 61, 9)
    assert.are.same({ [60] = 7, [61] = 9 }, h.goldDays)
  end)

  it("keeps a figure an hour for 50 hours, beside the day's", function()
    local h = { goldHours = { [100] = 5, [140] = 7 } }
    Trading.NoteGold(h, 6, 9, 150)
    assert.are.same({ [140] = 7, [150] = 9 }, h.goldHours)
    assert.are.same({ [6] = 9 }, h.goldDays)
  end)

  it("sums what waits in the mailbox: gold, sales, items, and when the first mail with any runs out", function()
    -- mail 1: a sale (gold, no items, 2.5 days left); mail 2: 3 + 1 items, 20 days; mail 3: empty letter, 1 day
    local mails = {
      { money = 41800, days = 2.5, kind = "seller", items = {} },
      { money = 0, days = 20, items = { { 2589, 3 }, { 2592, 1 } } },
      { money = 0, days = 1, items = {} },
    }
    _G.GetInboxNumItems = function()
      return #mails
    end
    _G.GetInboxItem = function(i, a)
      local it = mails[i].items[a]
      if it then
        return "name", it[1], nil, it[2]
      end
    end
    _G.GetInboxHeaderInfo = function(i)
      return nil, nil, "x", "s", mails[i].money, 0, mails[i].days
    end
    _G.GetInboxInvoiceInfo = function(i)
      return mails[i].kind
    end
    Trading:ScanMailItems()
    local h = AME_DB.holdings["Realm:Tyken"]
    assert.are.same({ [2589] = 3, [2592] = 1 }, h.mail)
    assert.are.same({ at = 1000000, money = 41800, sales = 1, items = 4, firstOut = 1000000 + 2.5 * 86400 }, h.inbox)
  end)

  -- one auction seen at 1000 with an hour left, one with ten hours, one the game gave no time left for
  local function listing(readAt)
    return {
      auctionsAt = 1000,
      inbox = readAt and { at = readAt } or nil,
      bank = { [19260] = 1 },
      auctions = { [19260] = 1, [2840] = 7 },
      listed = { count = 3, value = 170, house = "Horde" },
      auctionList = {
        { itemID = 19260, qty = 1, total = 100, timeLeft = 3600 },
        { itemID = 2840, qty = 5, total = 50, timeLeft = 36000 },
        { itemID = 2840, qty = 2, total = 20 },
      },
    }
  end

  it("stops counting an auction that ended before the mailbox was read", function()
    local h = listing(4600)
    assert.are.equal(1, Trading.SettleEnded(h))
    assert.are.same({ [2840] = 7 }, h.auctions)
    assert.are.same({ count = 2, value = 70, house = "Horde" }, h.listed)
    assert.are.equal(2, #h.auctionList)
    assert.are.equal(1, h.bank[19260])
    assert.are.equal(0, Trading.SettleEnded(h))
  end)

  it("keeps an ended auction until the mailbox was read after it", function()
    for _, at in ipairs({ false, 4599 }) do
      local h = listing(at or nil)
      local before = h.auctions
      assert.are.equal(0, Trading.SettleEnded(h))
      assert.are.equal(before, h.auctions)
    end
  end)

  it("takes 48 hours as the end where the game gives no time left", function()
    local h = listing(1000 + 48 * 3600)
    assert.are.equal(3, Trading.SettleEnded(h))
    assert.are.same({}, h.auctions)
    assert.are.same({ count = 0, value = 0, house = "Horde" }, h.listed)
  end)

  it("settles ended auctions as the mailbox is read", function()
    _G.GetInboxNumItems = function()
      return 0
    end
    _G.GetInboxItem = function() end
    AME_DB.holdings["Realm:Tyken"] = listing()
    Trading:ScanMailItems()
    assert.are.same({}, AME_DB.holdings["Realm:Tyken"].auctions)
  end)
end)
