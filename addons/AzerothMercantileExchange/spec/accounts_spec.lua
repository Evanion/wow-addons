-- Core/Accounts.lua: a guild bank's trades kept apart from your own, and the ledger's account filter.
local addon = require("spec.helpers.addon")

describe("Accounts", function()
  local ns, A, ledger
  local G = { "AME_DB", "GetServerTime", "UnitName", "GetGuildInfo" }
  local saved
  local GUILD = "Realm:Mercantile"
  local vendor

  before_each(function()
    saved = {}
    for _, k in ipairs(G) do
      saved[k] = _G[k]
    end
    ns = addon.load({
      "Core/Init.lua",
      "Core/Ledger.lua",
      "Core/Arbitrage.lua",
      "Core/Accounts.lua",
      "Core/Deposits.lua",
      "Core/Trading.lua",
    })
    -- one item: 100, a Potion a vendor pays 1s for; the location is its key
    ns.ItemCache = {
      KeyAt = function(location)
        return location
      end,
      Name = function(id)
        return id == 100 and "Potion" or nil
      end,
      Get = function()
        return { sellPrice = vendor }
      end,
    }
    vendor = 100
    ns.Quote = {
      HouseFor = function()
        return "Horde"
      end,
    }
    A = ns.Accounts
    ns.AME = ns.AME or {}
    ns.AME.MarketRealmName = function()
      return "Realm"
    end
    ns.Settings = {
      Get = function(_, key)
        return key == "guildAccounts" or (key == "listingHours" and 24)
      end,
    }
    _G.AME_DB = { holdings = {} }
    _G.GetServerTime = function()
      return 1000000
    end
    _G.UnitName = function()
      return "Tyken"
    end
    _G.GetGuildInfo = function()
      return "Mercantile"
    end
    ledger = ns.Ledger.New({})
  end)

  after_each(function()
    for _, k in ipairs(G) do
      _G[k] = saved[k]
    end
  end)

  it("is off unless the setting is ticked: no guild account, nothing tagged", function()
    ns.Settings.Get = function()
      return false
    end
    assert.is_nil(A.Guild())
    assert.is_nil(A.TagAuction(7, 100))
    local e = { kind = "buy", name = "Gromsblood", itemID = 100, qty = 5, amount = 500 }
    A.OnInvoice(e)
    assert.is_nil(e.account)
    assert.same({}, A.List(ledger))
  end)

  it("the switch: yourself until set to the guild, per character", function()
    assert.equals(GUILD, A.Guild())
    assert.is_nil(A.Active())
    A.SetActive(GUILD)
    assert.equals(GUILD, A.Active())
    A.SetActive("me")
    assert.is_nil(A.Active())
    assert.equals("Mercantile", A.Name(GUILD))
  end)

  it("a purchase belongs to who you traded for when you bought it, not when the mail came", function()
    A.SetActive(GUILD)
    A.NoteBought("Gromsblood", 40)
    A.SetActive("me")
    local e = { kind = "buy", name = "Gromsblood", itemID = 100, qty = 40, amount = 180000, char = "Tyken" }
    A.OnInvoice(e)
    assert.equals(GUILD, e.account)
    -- the guild's items are with the character, bought with gold the guild owes back
    assert.equals(40, A.Carried(GUILD, "Realm:Tyken", 100))
    assert.equals(-180000, A.Held(GUILD).gold)
    -- one not noted goes by the switch
    local mine = { kind = "buy", name = "Linen Cloth", itemID = 5, qty = 1, amount = 10, char = "Tyken" }
    A.OnInvoice(mine)
    assert.is_nil(mine.account)
  end)

  it("an auction of items taken out of the guild bank is the guild's, whatever the switch says", function()
    A.BankMove("out", 100, 20)
    assert.equals(GUILD, A.TagAuction(1, 100))
    assert.is_nil(A.TagAuction(2, 5)) -- your own item
    A.SetActive(GUILD)
    assert.equals(GUILD, A.TagAuction(3, 5)) -- posted for the guild
    assert.is_nil(A.TagAuction(2, 5)) -- set once
    A.KeepAuctions({ [1] = true })
    assert.equals(GUILD, A.AuctionAccount(1))
    assert.is_nil(A.AuctionAccount(3))
  end)

  it("a sale follows its auction: the pending sale's account", function()
    local e = { t = 5, kind = "sale", name = "Potion", itemID = 100, qty = 5, amount = 1000, cut = 50, char = "Tyken" }
    A.BankMove("out", 100, 5)
    A.OnInvoice(e, { listed = "sold:1", account = GUILD })
    assert.equals(GUILD, e.account)
    assert.equals(0, A.Carried(GUILD, "Realm:Tyken", 100))
    assert.equals(950, A.Held(GUILD).gold)
    local own = { t = 5, kind = "sale", name = "Potion", itemID = 100, qty = 1, amount = 100, cut = 5, char = "Tyken" }
    A.SetActive(GUILD)
    A.OnInvoice(own, { listed = "sold:2" }) -- an auction AME saw listed as your own
    assert.is_nil(own.account)
  end)

  it("moving a trade takes it off one account and puts it on the other", function()
    local e = { t = 5, kind = "sale", name = "Potion", itemID = 100, qty = 5, amount = 1000, cut = 50, char = "Tyken" }
    assert.is_true(A.Move(e, GUILD))
    assert.equals(950, A.Held(GUILD).gold)
    assert.is_false(A.Move(e, GUILD))
    assert.is_true(A.Move(e, "me"))
    assert.is_nil(e.account)
    assert.equals(0, A.Held(GUILD).gold)
  end)

  it("the guild bank: what left the bags went in, what came came out; gold counts too", function()
    assert.equals(2, A.BagsChanged({ [100] = 20, [5] = 3 }, { [100] = 25 }))
    local moves = A.Moves(GUILD)
    assert.equals(2, #moves)
    assert.equals(5, A.Carried(GUILD, "Realm:Tyken", 100))
    A.BankMove("out", nil, nil, 200000)
    A.BankMove("in", nil, nil, 50000)
    assert.equals(150000, A.Held(GUILD).gold)
    local t = A.Totals(GUILD, 0, ledger)
    assert.same({ gold = 50000, items = 3 }, t.into)
    assert.same({ gold = 200000, items = 5 }, t.out)
    assert.is_truthy(moves[1].id)
  end)

  it("Trading: gold the game was asked to move counts once the gold moves by as much", function()
    local T = ns.Trading
    local money = 1000
    _G.GetMoney = function()
      return money
    end
    T:ScanMoney()
    T:GuildGold("out", 500)
    money = 1500
    T:ScanMoney()
    assert.equals(500, A.Held(GUILD).gold)
    money = 1600 -- something else
    T:ScanMoney()
    assert.equals(500, A.Held(GUILD).gold)
    _G.GetMoney = nil
  end)

  describe("listing deposits", function()
    local T, D, money

    before_each(function()
      T, D, money = ns.Trading, ns.Deposits, 10000
      _G.GetMoney = function()
        return money
      end
      T.NameResolver = function()
        return function(name)
          return name == "Potion" and 100 or nil
        end
      end
      T:ScanMoney()
    end)

    after_each(function()
      _G.GetMoney, _G.C_AuctionHouse = nil, nil
    end)

    local function post(qty, copper)
      T:Posted(100, 3, qty, true)
      money = money - copper
      T:ScanMoney()
    end

    local function sold(qty, amount, deposit, t)
      local e = { t = t or 1000100, kind = "sale", name = "Potion", itemID = 100, char = "Tyken" }
      e.qty, e.amount, e.cut, e.deposit = qty, amount, amount * 0.05, deposit
      A.OnInvoice(e, { listed = "sold:1", account = A.Active() })
      return e
    end

    it("yours when posting, back in the sale's mail: the guild is owed the price after the cut", function()
      A.SetActive(GUILD)
      post(1, 300)
      assert.equals(-300, A.Held(GUILD).gold)
      sold(1, 1000, 300)
      assert.equals(950, A.Held(GUILD).gold)
      -- one AME did not see posted: its deposit was not counted when paid, and is not when it comes back
      sold(1, 1000, 300)
      assert.equals(1900, A.Held(GUILD).gold)
      assert.same({ paid = 300, back = 300, lost = 0 }, A.Totals(GUILD, 0, ledger).fees)
    end)

    it("part sold, the rest expired: the guild owes the share that was lost", function()
      A.SetActive(GUILD)
      post(10, 1000)
      sold(4, 4000, 400)
      D.Lost(100, "Potion", 6, 1000200)
      assert.equals(3800 - 600, A.Held(GUILD).gold)
      assert.same({ paid = 1000, back = 400, lost = 600 }, A.Totals(GUILD, 0, ledger).fees)
    end)

    it("several posted before the gold leaves, and gold that left for something else", function()
      _G.C_AuctionHouse = {
        CalculateCommodityDeposit = function(_, _, qty)
          return qty * 10
        end,
      }
      A.SetActive(GUILD)
      T:Posted(100, 3, 5, true)
      T:Posted(100, 3, 7, true)
      money = money - 120 -- both at once
      T:ScanMoney()
      assert.equals(-120, A.Held(GUILD).gold)
      T:Posted(100, 3, 5, true)
      money = money - 20 -- less than the deposit: not it
      T:ScanMoney()
      assert.equals(-120, A.Held(GUILD).gold)
      money = money - 5000 -- never more than the game asked
      T:ScanMoney()
      assert.equals(-170, A.Held(GUILD).gold)
    end)

    it("an item marked as the guild's while it is listed: its deposit is the guild's too", function()
      local char = "Realm:Tyken"
      post(3, 180)
      assert.equals(0, A.Held(GUILD).gold)
      _G.AME_DB.holdings[char] = { auctions = { [100] = 3 } }
      A.Assign(GUILD, { [char] = 5 }, 100, 2) -- the two in the bags
      assert.equals(0, A.Held(GUILD).gold)
      A.Assign(GUILD, { [char] = 5 }, 100, 3)
      assert.equals(-180, A.Held(GUILD).gold)
      A.Unassign(GUILD, 100)
      assert.equals(0, A.Held(GUILD).gold)
    end)

    it("auctions that failed before: worked out once from the vendor price, for the guild or to move there", function()
      _G.AME_DB.expiredMail = {
        { t = 900000, name = "Potion (24)", units = 24 },
        { t = 900002, name = "Potion (24)", units = 4 }, -- the same mail, while its items were taken
        { t = 900004, name = "Potion (24)", units = 0 },
      }
      vendor = nil -- the game does not know the item yet
      D.CatchUp()
      assert.equals(0, #D.Moves(nil, 0))
      vendor = 100
      D.CatchUp()
      D.CatchUp()
      local lost = D.Moves(nil, 0)
      assert.equals(1, #lost)
      assert.same({ "lost", 24, 1440, true }, { lost[1].kind, lost[1].qty, lost[1].amount, lost[1].est }) -- 60%
      assert.is_nil(lost[1].account) -- nothing says it was the guild's
      assert.is_true(D.Move(lost[1].deposit, GUILD))
      assert.equals(-1440, A.Held(GUILD).gold)
      assert.equals(0, #D.Moves("me", 0))
      assert.same({ paid = 1440, back = 0, lost = 1440 }, A.Totals(GUILD, 0, ledger).fees)
      D.Move(lost[1].deposit, "me")
      assert.equals(0, A.Held(GUILD).gold)
    end)

    it("a failed auction AME did not see posted is the guild's when only the guild trades the item", function()
      T.ledger = ledger
      ledger:Add({ t = 10, kind = "sale", name = "Potion", qty = 1, amount = 5, account = GUILD })
      assert.equals(GUILD, D.Whose(100, "Potion"))
      ledger:Add({ t = 11, kind = "sale", name = "Potion", qty = 1, amount = 5 })
      assert.is_nil(D.Whose(100, "Potion"))
      A.BankMove("out", 100, 1)
      assert.equals(GUILD, D.Whose(100, "Potion"))
    end)

    it("the mailbox: an expired auction's mail counts once, also while its items are taken", function()
      local left = 24
      _G.GetInboxHeaderInfo = function()
        return nil, nil, "Auction House", "Auction expired: Potion (24)", 0, 0, 30
      end
      _G.GetInboxItem = function(_, slot)
        if slot == 1 then
          return nil, nil, nil, left
        end
      end
      local heard = {}
      ns.Posting = {
        DurationHours = function()
          return 24
        end,
        OnOutcome = function(_, name, _, _, units)
          heard[#heard + 1] = name .. units
        end,
      }
      A.SetActive(GUILD)
      post(24, 1440)
      T:ExpiredMail(1, 1000000, {})
      left = 4
      T:ExpiredMail(1, 1000002, {})
      left = 0
      T:ExpiredMail(1, 1000004, {})
      _G.GetInboxHeaderInfo, _G.GetInboxItem = nil, nil
      assert.same({ "Potion24" }, heard)
      assert.equals(-1440, A.Held(GUILD).gold)
      assert.same({ paid = 1440, back = 0, lost = 1440 }, A.Totals(GUILD, 0, ledger).fees)
    end)
  end)

  it("items you already hold can be marked as the guild's, and taken back", function()
    local chars = { ["Realm:Tyken"] = 30, ["Realm:Kke"] = 5 }
    assert.same({ 35, 0 }, { A.Assignable(GUILD, chars, 100) })
    assert.equals(10, A.Assign(GUILD, chars, 100, 10))
    assert.same({ 25, 10 }, { A.Assignable(GUILD, chars, 100) })
    assert.equals(25, A.Assign(GUILD, chars, 100, 99)) -- no more than is held
    assert.equals(0, A.Held(GUILD).gold) -- no gold changes hands
    -- an auction of it is then the guild's, whatever the switch says
    assert.equals(GUILD, A.TagAuction(1, 100))
    assert.equals(35, A.Unassign(GUILD, 100))
    assert.same({ 35, 0 }, { A.Assignable(GUILD, chars, 100) })
    -- not counted as bank moves
    assert.same({ gold = 0, items = 0 }, A.Totals(GUILD, 0, ledger).out)
  end)

  it("the report: the account's totals as lines of text", function()
    ledger:Add({ t = 10, kind = "sale", name = "Potion", qty = 5, amount = 1000, cut = 50, account = GUILD })
    A.BankMove("in", nil, nil, 300)
    local text = A.Report(GUILD, "7 days", A.Totals(GUILD, 0, ledger), tostring)
    assert.is_truthy(text:find("Mercantile · 7 days", 1, true))
    assert.is_truthy(text:find("950", 1, true))
    assert.is_truthy(text:find("Into the bank", 1, true))
  end)

  describe("the ledger", function()
    before_each(function()
      ledger:Add({ t = 1, kind = "buy", name = "Potion", qty = 10, amount = 1000, account = GUILD })
      ledger:Add({ t = 2, kind = "buy", name = "Potion", qty = 10, amount = 3000 })
      ledger:Add({ t = 3, kind = "sale", name = "Potion", qty = 10, amount = 4000, cut = 200, account = GUILD })
      ledger:Add({ t = 4, kind = "sale", name = "Potion", qty = 5, amount = 2500, cut = 100 })
    end)

    it("matches a sale against its own account's purchases", function()
      assert.equals(2800, ledger:Summary(0, nil, GUILD).profit) -- 3800 - 1000
      assert.equals(900, ledger:Summary(0, nil, "me").profit) -- 2400 - 5 x 300
      assert.equals(3700, ledger:Summary(0).profit)
    end)

    it("filters the totals, the entries and the cost basis by account", function()
      assert.equals(1, ledger:Summary(0, nil, GUILD).sales)
      assert.equals(2, #ledger:Recent(0, nil, nil, "me"))
      assert.equals(4, #ledger:Recent(0))
      assert.is_nil(ledger:CostBasis(GUILD).Potion)
      assert.same({ units = 5, unit = 300 }, ledger:CostBasis("me").Potion)
      assert.same({ units = 5, unit = 300 }, ledger:CostBasis().Potion)
    end)

    it("a settled sale hands back the pending sale it took", function()
      ledger:Add({ t = 100, kind = "pending", name = "Elixir", listed = "sold:9", account = GUILD })
      local added, pending = ledger:AddInvoice({ t = 200, kind = "sale", name = "Elixir", qty = 1, amount = 5 }, {})
      assert.is_true(added)
      assert.equals(GUILD, pending.account)
    end)
  end)
end)

describe("Portfolio with accounts", function()
  local wow = require("spec.helpers.wow")
  local env, ns, P, A
  local GUILD = "Realm:Mercantile"

  before_each(function()
    env = wow.install()
    ns = addon.load({
      "Core/Init.lua",
      "Core/Settings.lua",
      "Core/ItemCache.lua",
      "Core/Ledger.lua",
      "Core/Accounts.lua",
      "Core/Deposits.lua",
      "Core/Trading.lua",
      "Core/Portfolio.lua",
      "Libs/EvanionUI/Themes.lua",
      "Core/UI/Tokens.lua",
      "Libs/EvanionUI/Kit.lua",
      "Libs/EvanionUI/Skin.lua",
      "Core/UI/Kit.lua",
      "Core/UI/Layout.lua",
      "Core/UI/Widgets.lua",
      "Core/UI/AHSelling.lua",
      "Core/PortfolioPage.lua",
    })
    -- the real Settings, as saved: the tick is read the way the game reads it
    _G.AME_DB = { settings = { guildAccounts = true }, listings = {}, holdings = {} }
    ns.AME = ns.AME or {}
    ns.AME.MarketRealmName = function()
      return "Realm"
    end
    _G.GetGuildInfo = function()
      return "Mercantile"
    end
    P, A = ns.PortfolioPage, ns.Accounts
  end)

  after_each(function()
    _G.GetGuildInfo = nil
    env:restore()
  end)

  it("the picker: Everything, Me and the guild; none while the setting is off", function()
    assert.same({ { "all", "Everything" }, { "me", "Me" }, { GUILD, "Mercantile" } }, P.Accounts())
    _G.AME_DB.settings.guildAccounts = false
    assert.is_nil(P.Accounts())
  end)

  it("the Ledger gains an Account column before Character, only with accounts", function()
    local keys = {}
    for i, c in ipairs(P.Columns("ledger", true)) do
      keys[i] = c.key
    end
    assert.same({ "when", "kind", "name", "qty", "price", "cut", "profit", "account", "char" }, keys)
    assert.equals(P.COLUMNS.ledger, P.Columns("ledger", false))
    assert.equals(P.COLUMNS.positions, P.Columns("positions", true))
  end)

  it("a guild's ledger lists its bank moves among the trades, newest first", function()
    local rows = P.LedgerRows({
      ledger = { { t = 300, kind = "sale", name = "Potion", qty = 5, amount = 1000, account = GUILD } },
      moves = {
        { t = 400, kind = "in", amount = 5000, account = GUILD, char = "Tyken" },
        { t = 200, kind = "out", itemID = 100, qty = 20, account = GUILD, char = "Tyken" },
      },
    })
    assert.same({ "m1", "l1", "m2" }, { rows[1].key, rows[2].key, rows[3].key })
    assert.equals("Gold", rows[1].name)
    assert.equals("to bank", rows[1].kind.text)
    assert.equals("from bank", rows[3].kind.text)
    assert.equals("Mercantile", rows[2].account)
  end)

  it("a lost deposit is a ledger row; a ~ before an amount worked out", function()
    ns.Deposits.Paid({ itemID = 100, name = "Potion", qty = 2 }, 500, 1000)
    ns.Deposits.Lost(100, "Potion", 2, 2000)
    local moves = ns.Deposits.Moves("me", 0)
    local row = P.LedgerRows({ moves = moves })[1]
    assert.same({ "m1", "lost", "Potion", "Me" }, { row.key, row.kind.text, row.name, row.account })
    assert.is_nil(row.price:find("~", 1, true))
    moves[1].est = true
    assert.equals("~", P.LedgerRows({ moves = moves })[1].price:sub(1, 1))
  end)

  it("a guild picked: the third card is its gold with you", function()
    local k = P.Kpis({ guild = { carried = -500, bank = 20000 } }, "7 days")[3]
    assert.equals("Guild's gold with you", k.label)
    assert.equals(-500, k.copper)
    assert.is_truthy(k.delta:find("in the bank", 1, true))
    assert.equals("Unrealized profit", P.Kpis({}, "7 days")[3].label)
  end)

  it("what an account holds: the guild's bank and what you carry for it; the rest is yours", function()
    A.BankMove("out", 100, 20)
    local banks = { [GUILD] = { tabs = { { [100] = 50, [7] = 1 } } } }
    local char = ns.Trading.CharKey()
    local function held()
      return { [100] = { qty = 30, chars = { [char] = 30 }, guilds = {} } }
    end
    local guild = P.AccountHeld(GUILD, held(), banks)
    assert.equals(70, guild[100].qty)
    assert.equals(20, guild[100].chars[char])
    assert.equals(1, guild[7].qty)
    local me = P.AccountHeld("me", held(), banks)
    assert.equals(10, me[100].qty)
    assert.is_nil(me[7])
  end)
end)
