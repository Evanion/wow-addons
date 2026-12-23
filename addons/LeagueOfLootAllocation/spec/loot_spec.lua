-- The loot council's pure parts: the wire format, the EP/GP log, prices, chat commands, raid spec, sessions.
local load = require("spec.helpers.load")

describe("Loot", function()
  local ns = load({
    "Core/Loot/Codec.lua",
    "Core/Loot/Ledger.lua",
    "Core/Loot/Prices.lua",
    "Core/Loot/Chat.lua",
    "Core/Loot/SpecHistory.lua",
    "Core/Loot/KillGear.lua",
    "Core/Loot/Session.lua",
  })
  local Codec, Ledger, Prices, Chat, SpecHistory, Session =
    ns.Codec, ns.Ledger, ns.Prices, ns.Chat, ns.SpecHistory, ns.Session

  describe("KillGear", function()
    local KillGear = ns.KillGear
    local function it_(id, v)
      return { id = id, v = v }
    end
    local function score(item)
      return item.v
    end

    it("keeps the better of the kill's item and the worn one, slot by slot", function()
      local good, bad = it_(1, 50), it_(2, 10)
      local gear, used = KillGear.Baseline({ [5] = bad }, { { [5] = good } }, score)
      assert.are.equal(good, gear[5])
      assert.is_true(used)
      gear, used = KillGear.Baseline({ [5] = good }, { { [5] = bad } }, score)
      assert.are.equal(good, gear[5])
      assert.is_false(used)
    end)

    it("takes rings, trinkets and the two hands as pairs", function()
      local a, b = it_(1, 30), it_(2, 20)
      -- the same rings, swapped: nothing changes
      local _, used = KillGear.Baseline({ [11] = b, [12] = a }, { { [11] = a, [12] = b } }, score)
      assert.is_false(used)
      -- a two-hander at the kill against a main hand and an off hand now
      local staff, mh, oh = it_(3, 60), it_(4, 20), it_(5, 10)
      local gear = KillGear.Baseline({ [16] = mh, [17] = oh }, { { [16] = staff } }, score)
      assert.are.equal(staff, gear[16])
      assert.is_nil(gear[17])
    end)

    it("reads the kills of the last week in the spec", function()
      local kills = {
        { t = 100, spec = "Fury", gear = { [5] = "a" } },
        { t = 100, spec = "Arms", gear = { [5] = "b" } },
        { t = 100 - KillGear.WINDOW - 1, spec = "Fury", gear = { [5] = "c" } },
      }
      assert.are.same({ { [5] = "a" } }, KillGear.Links(kills, 100, "Fury"))
    end)
  end)

  describe("Codec", function()
    it("round-trips values", function()
      local v = { 1, "two", true, false, 2.5, { a = 1, [7] = "x" }, name = "Thistle:wren|", n = -3 }
      assert.are.same(v, Codec.Decode(Codec.Encode(v)))
      assert.is_nil(Codec.Decode(Codec.Encode(nil)))
      assert.are.equal("", Codec.Decode(Codec.Encode("")))
    end)

    it("encodes the same table the same way", function()
      assert.are.equal(Codec.Encode({ b = 1, a = 2, 3 }), Codec.Encode({ 3, a = 2, b = 1 }))
    end)

    it("refuses what it did not write", function()
      assert.is_nil(Codec.Decode("{s5:ab"))
      assert.is_nil(Codec.Decode("n12"))
      assert.is_nil(Codec.Decode("TT"))
    end)

    it("splits a long text into chunks and joins them in any order", function()
      local text = string.rep("abcdefghij", 100)
      local chunks = Codec.Split("7", text, 100)
      assert.is_true(#chunks > 5)
      for _, c in ipairs(chunks) do
        assert.is_true(#c <= 100)
      end
      local j = Codec.Joiner()
      local got
      for i = #chunks, 1, -1 do
        got = j:Add("Brannoc", chunks[i]) or got
      end
      assert.are.equal(text, got)
      assert.are.equal("hi", Codec.Joiner():Add("x", Codec.Split("1", "hi")[1]))
    end)
  end)

  describe("Ledger", function()
    local function log(...)
      local l = {}
      Ledger.Add(l, { ... })
      return l
    end

    it("works out EP, GP and priority, with decay and undo", function()
      local ep = Ledger.New("Off", 100, "ep", { p = { "Ann", "Bob" }, v = 100 })
      local gp = Ledger.New("Off", 200, "gp", { p = "Ann", v = 50, item = 1 })
      local wrong = Ledger.New("Off", 250, "gp", { p = "Bob", v = 60, item = 2 })
      local undo = Ledger.New("Off", 260, "undo", { ref = wrong.id })
      local decay = Ledger.New("Off", 300, "decay", { v = 10 })
      local l = log(decay, gp, ep, wrong, undo) -- any order: the log sorts by time
      local st = Ledger.Standings(l.entries)
      assert.are.equal(90, st.Ann.ep)
      assert.are.equal(45, st.Ann.spent)
      assert.are.equal(145, st.Ann.gp)
      assert.are.equal(90 / 145, st.Ann.pr)
      assert.are.equal(100, st.Bob.gp) -- the undone award is gone
      assert.are.equal(0.9, st.Bob.pr)
      assert.are.equal(0, Ledger.Of(st, "Cid").pr)
    end)

    it("keeps each entry once and refuses bad ones", function()
      local e = Ledger.New("Off", 1, "ep", { p = { "Ann" }, v = 5 })
      local l = log(e)
      assert.are.equal(0, Ledger.Add(l, { e, { id = "x", t = 1, by = "Off", k = "gp" }, { k = "nope" } }))
      assert.are.equal(1, #l.entries)
    end)

    it("summarises weeks so two officers find what they lack", function()
      local a = Ledger.New("A", 10, "ep", { p = { "Ann" }, v = 5 })
      local b = Ledger.New("B", Ledger.WEEK * 3 + 5, "ep", { p = { "Bob" }, v = 5 })
      local mine, theirs = log(a, b), log(a)
      local differ = Ledger.Differ(Ledger.Weeks(mine.entries), Ledger.Weeks(theirs.entries))
      assert.are.same({ 3 }, differ)
      local send = Ledger.InWeek(mine.entries, 3)
      assert.are.equal(1, Ledger.Add(theirs, send))
      assert.are.same({}, Ledger.Differ(Ledger.Weeks(mine.entries), Ledger.Weeks(theirs.entries)))
    end)

    it("keeps the officers' latest raid-spec pick", function()
      local l = log(
        Ledger.New("A", 1, "spec", { p = "Ann", v = 10, tree = 3 }),
        Ledger.New("A", 2, "spec", { p = "Ann", v = 9, tree = 2 }),
        Ledger.New("A", 3, "spec", { p = "Bob", v = 4, tree = 1 }),
        Ledger.New("A", 4, "spec", { p = "Bob" })
      )
      local picks = Ledger.SpecPicks(l.entries)
      assert.are.same({ spec = 9, tree = 2 }, picks.Ann)
      assert.is_nil(picks.Bob)
    end)
  end)

  describe("Prices", function()
    it("prices by type, with items of their own", function()
      local p = Prices.Default()
      p.items[278208] = 80
      assert.are.equal(100, Prices.For(p, 1, "INVTYPE_2HWEAPON"))
      assert.are.equal(50, Prices.For(p, 2, "INVTYPE_ROBE"))
      assert.are.equal(30, Prices.For(p, 3, "INVTYPE_FINGER"))
      assert.are.equal(50, Prices.For(p, 4, ""))
      local gp, own = Prices.For(p, 278208, "INVTYPE_TRINKET")
      assert.are.equal(80, gp)
      assert.is_true(own)
    end)

    it("knows which copy is newer and refuses bad ones", function()
      local a, b = Prices.Default(), Prices.Default()
      a.v, b.v = 10, 5
      assert.is_true(Prices.Newer(a, b))
      assert.is_false(Prices.Newer(b, a))
      assert.is_true(Prices.Valid(a))
      assert.is_false(Prices.Valid({ v = 1, types = { x = "a" }, items = {} }))
      assert.is_true(Prices.Valid({ v = 1, types = {}, items = {}, answer = 60, countdown = 0 }))
      assert.is_false(Prices.Valid({ v = 1, types = {}, items = {}, countdown = "10" }))
    end)
  end)

  describe("Chat", function()
    it("reads Want and Pass with numbers or without", function()
      assert.are.same({ "want", "want", "want" }, Chat.Parse("!w", 3))
      assert.are.same({ [1] = "want", [3] = "want" }, Chat.Parse("!W 1, 3", 3))
      assert.are.same({ [2] = "pass" }, Chat.Parse("!pass 2", 3))
      assert.is_nil(Chat.Parse("!w 9", 3))
      assert.is_nil(Chat.Parse("w 1", 3))
      assert.is_nil(Chat.Parse("!wipe", 3))
    end)

    it("announces each item on its own line, in lines raid chat takes", function()
      local items = {}
      for n = 1, 9 do
        items[n] = { n = n, link = "|cffa335ee|Hitem:278208::::::::60:::::|h[Seed of Eternity]|h|r", gp = 50 }
      end
      local lines = Chat.Announce(items)
      assert.are.equal(10, #lines) -- a line per item, and how to answer
      assert.is_truthy(lines[3]:find("^3: "))
      for _, l in ipairs(lines) do
        assert.is_true(#l <= 255)
      end
    end)
  end)

  describe("SpecHistory", function()
    local DAY = 24 * 3600
    it("weighs each raid the same, over four weeks", function()
      local now = 100 * DAY
      local kills = {}
      for _ = 1, 13 do -- Hyjal: 13 bosses as Shadow
        kills[#kills + 1] = { t = now - DAY, raid = 2, tree = 3, spec = 10 }
      end
      for _ = 1, 2 do -- two Onyxia kills as Holy
        kills[#kills + 1] = { t = now - 2 * DAY, raid = 1, tree = 2, spec = 9 }
      end
      kills[#kills + 1] = { t = now - 2 * DAY, raid = 1, tree = 3, spec = 10 }
      local p = SpecHistory.Primary(kills, now)
      assert.are.equal(3, p.tree) -- Shadow: all of Hyjal, a third of Onyxia
      assert.are.equal(10, p.spec)
      assert.are.equal(14, p.kills)
      assert.are.equal(16, p.of)
      kills[#kills + 1] = { t = now - 40 * DAY, raid = 3, tree = 2, spec = 9 }
      assert.are.equal(16, SpecHistory.Primary(kills, now).of) -- too old
      assert.are.equal(1, #SpecHistory.Record({ { t = 0 } }, { t = now }, now))
    end)
  end)

  describe("Session", function()
    it("takes answers, votes and awards, and lists wanters by priority", function()
      local s = Session.New("Ml", 1000, { { id = 278208, gp = 50, boss = "Anara" }, { id = 1, gp = 30 } })
      local wire = Session.FromWire(Session.Wire(s))
      assert.are.equal(s.id, wire.id)
      assert.are.equal(2, #wire.items)
      assert.is_true(Session.Answer(s, 1, "Ann", "want", { d = 64 }))
      Session.Answer(s, 1, "Bob", "want", nil, "chat")
      Session.Answer(s, 1, "Cid", "pass")
      Session.Answer(s, 1, "Ann", "want", nil, "chat") -- typed again: LOLA's report stays
      assert.are.equal(64, s.items[1].answers.Ann.report.d)
      assert.is_false(Session.Vote(s, 1, "Off", "Cid")) -- passed
      assert.is_true(Session.Vote(s, 1, "Off", "Bob"))
      Session.Vote(s, 1, "Off2", "Bob")
      local st = { Ann = { ep = 300, gp = 150, pr = 2 }, Bob = { ep = 100, gp = 100, pr = 1 } }
      local rows = Session.Wanters(s.items[1], st)
      assert.are.equal("Ann", rows[1].player)
      assert.are.equal(2, rows[2].votes)
      assert.are.same({ "Off", "Off2" }, rows[2].voters)
      local want, pass, waiting = Session.Counts(s.items[1], { "Ann", "Bob", "Cid", "Dan" })
      assert.are.same({ 2, 1, 1 }, { want, pass, waiting })
      Session.Award(s, 1, "Ann", 50, "e1")
      assert.is_false(Session.Answer(s, 1, "Dan", "want"))
      assert.is_true(Session.Open(s, 1050))
      assert.is_false(Session.Open(s, 2000))
    end)
  end)
end)

describe("LootUI", function()
  local ns = load(require("spec.helpers.ui")())
  local LootUI, Layout = ns.LootUI, ns.Layout

  it("builds composites: their props checked, their id and meta kept, walked as what they build", function()
    local item =
      { id = "x", type = "countdown", props = { label = "Rolls close in", left = "0:14" }, meta = { w = 90 } }
    local built = Layout.Expand(item)
    assert.equals("x", built.id)
    assert.equals("column", built.type)
    assert.same({ h = 24, w = 90 }, built.meta)
    assert.is_truthy(Layout.Find(item, "x.meter"))
    assert.same({}, Layout.Validate(item))
    local bad = Layout.Validate({ id = "x", type = "countdown", props = { left = 3, colour = "dim" } })
    table.sort(bad)
    assert.same({
      "(x)/1(x.row)/2(x.t): prop text is number, not string", -- and what it builds is checked too
      "(x): missing prop label",
      "(x): prop left is number, not string",
      "(x): unknown prop colour",
    }, bad)
  end)

  it("draws every table through the one datatable: cells, sections, the empty text", function()
    local t = {
      id = "t",
      type = "datatable",
      props = {
        cols = { { "Item", 0 }, { "GP", 60, "RIGHT" } },
        rows = {
          { section = "Weapons" },
          { cells = { { item = 278208 }, { field = { value = "50", change = "price" } } } },
          { cells = { { item = 278208, text = "x2" }, { parts = { "1", { button = { label = "Vote" } } } } } },
        },
      },
    }
    assert.same({}, Layout.Validate(t))
    assert.equals("field", Layout.Find(t, "t.r2.c2").type)
    assert.equals("RIGHT", Layout.Find(t, "t.h2").props.justify)
    t.props.rows = {}
    t.props.empty = "Nothing yet."
    assert.equals("Nothing yet.", Layout.Find(t, "t.none").props.text)
  end)

  it("keeps the Awards tab's lists inside the window, and says which +1s show", function()
    for _, export in ipairs({ false, "player,date" }) do
      local a = { range = "tonight", rows = {}, plus = {}, plusFrom = 3, plusTotal = 40, export = export or nil }
      local fit = LootUI.AwardRows(export)
      for i = 1, fit do
        a.plus[i] = { who = "Velise", name = "Velise", n = 0 }
      end
      local body = LootUI.AwardsBody(a)
      local used = 0
      for _, kid in ipairs(body) do
        used = used + (kid.meta.h or 0) + (kid.id == "aw.cols" and 0 or 10)
      end
      local plus = Layout.Expand(Layout.Find({ id = "root", type = "column", children = body }, "aw.plus"))
      for _, kid in ipairs(plus.children) do
        used = used + kid.meta.h
      end
      assert.is_true(used <= LootUI.ColumnHeight())
      assert.is_true(used + 28 + 2 > LootUI.ColumnHeight()) -- no row to spare
      assert.equals("plusScroll", plus.props.wheel)
      assert.equals(("+1s \194\183 3-%d of 40"):format(fit + 2), plus.children[1].children[1].props.text)
    end
  end)

  it("lists only the items that fit above the rolls' panel, and counts the rest", function()
    local function group(boss, n)
      local items = {}
      for i = 1, n do
        items[i] = { key = boss .. i, id = 278208, sub = "MS 36" }
      end
      return { boss = boss, items = items }
    end
    local de = { label = "Nobody", options = {}, selected = nil }
    local r = {
      left = { title = "To hand out", groups = { group("A", 3), group("B", 1), group("C", 2) }, view = {} },
      time = "20",
      de = de,
      closes = "0:13",
      closesShare = 0.5,
      give = { options = {} },
    }
    local function measure(kids)
      local body = { id = "root", type = "column", children = kids }
      local list = Layout.Expand(Layout.Find(body, "r.items"))
      local h, items, more = 0, 0, nil
      for i, kid in ipairs(list.children) do
        kid = Layout.Expand(kid)
        h = h + (i > 1 and 4 or 0) + kid.meta.h
        if kid.type == "lootitem" then
          items = items + 1
        elseif kid.id == "r.items.more" then
          more = kid.props.text
        end
      end
      local hand = Layout.Expand(Layout.Find(body, "r.hand")).meta.h
      return h, hand, items, more
    end
    local h, hand, items, more = measure(LootUI.RollsBody(r))
    assert.is_true(h + 6 + hand <= LootUI.ColumnHeight())
    assert.is_true(items < 6)
    assert.equals(("%d more below: scroll"):format(6 - items), more)
    r.left.groups, r.closes = { group("A", 2) }, nil -- room for all
    local _, _, two, none = measure(LootUI.RollsBody(r))
    assert.equals(2, two)
    assert.is_nil(none)
  end)

  it("scrolls the items to hand out, and to an item newly picked", function()
    local groups = {}
    for b = 1, 4 do
      groups[b] = { boss = "Boss " .. b, items = {} }
      for i = 1, 3 do
        groups[b].items[i] = { key = b .. "." .. i, id = 278208, sub = "" }
      end
    end
    local room, view = 300, { offset = 0 }
    local function draw()
      local shown, above, below = ns.LootParts.InView(groups, room, view)
      local keys, h = {}, 70 -- the title, the add slot and the "more" line
      for _, g in ipairs(shown) do
        h = h + 20
        for _, it in ipairs(g.items) do
          h = h + 44
          keys[#keys + 1] = it.key
        end
      end
      assert.is_true(h <= room)
      assert.equals(12, above + #keys + below)
      return keys, above, below, shown
    end
    local keys, above = draw()
    assert.equals("1.1", keys[1])
    assert.equals(0, above)
    view.offset = 2 -- in the middle of a boss: its heading stays above what is left of it
    local _, _, _, shown = draw()
    assert.equals("Boss 1", shown[1].boss)
    assert.equals("1.3", shown[1].items[1].key)
    view.offset = 99 -- past the end: the last page, full
    local last, _, below = draw()
    assert.equals("4.3", last[#last])
    assert.equals(0, below)
    assert.is_true(#last >= 4)
    view.offset = -5
    assert.equals("1.1", draw()[1])
    groups[4].items[2].picked = true -- picked: scrolled to
    keys = draw()
    assert.equals("4.2", keys[#keys])
    view.offset = 0 -- the wheel may leave it
    assert.equals("1.1", draw()[1])
    groups[4].items[2].picked, groups[1].items[1].picked = nil, true
    view.offset = 8
    assert.equals("1.1", draw()[1]) -- and back up to one above
    view.offset = 3
    assert.equals(0, #ns.LootParts.InView({}, room, view))
    assert.equals(0, view.offset)
  end)

  it("lays out the Want window, answered and not", function()
    local t = LootUI.Want({
      header = "End of raid",
      closes = "1:24",
      rows = {
        { n = 1, id = 278208, sub = "Anara", gp = 50 },
        { n = 2, id = 278203, sub = "x", gp = 50, answer = "want" },
      },
      foot = "Your priority 2.91",
    })
    assert.same({}, Layout.Validate(t))
    assert.is_true(LootUI.WantHeight(2) < LootUI.WantHeight(3))
  end)

  local base = {
    officer = true,
    add = "",
    left = {
      title = "In your bags",
      groups = { { boss = "Anara", items = { { key = "s#1", id = 278208, sub = "50 GP" } } } },
    },
    canOffer = true,
    statusLeft = "",
    statusRight = "",
  }

  it("lays out the council with wanters, votes and the award bar", function()
    local c = {}
    for k, v in pairs(base) do
      c[k] = v
    end
    c.tab = "council"
    c.sel = { id = 278208, info = "Trinket" }
    c.rows = {
      {
        player = "Ann",
        color = { 1, 0.5, 0, 1 },
        spec = "Restoration",
        priority = "2.91",
        upgrade = "+64",
        upgradeColor = "up",
        replaces = 1,
        report = {},
        checked = "their LOLA",
        checkedColor = "dim",
        votes = 2,
        voters = { "Off" },
        mine = true,
        picked = true,
      },
      {
        player = "Bob",
        color = "text",
        spec = "\226\128\148",
        priority = "1.00",
        upgrade = "\226\128\148",
        upgradeColor = "dim",
        checked = "no report",
        checkedColor = "down",
        votes = 0,
        voters = {},
      },
    }
    c.confirm = { id = 278208, text = " to Ann" }
    assert.same({}, Layout.Validate(LootUI.Council(c)))
    c.sel, c.empty = nil, "No loot yet."
    assert.same({}, Layout.Validate(LootUI.Council(c)))
  end)

  it("lays out the hand-out panel, the Rolls tab and the raiders' roll window", function()
    local c = {}
    for k, v in pairs(base) do
      c[k] = v
    end
    c.tab, c.closes, c.closesShare, c.empty = "council", "1:12", 0.8, "Nothing picked."
    c.de = { label = "Kaelith", options = { { key = "", label = "Nobody" } }, selected = "Kaelith" }
    assert.same({}, Layout.Validate(LootUI.Council(c)))
    c.tab, c.mode = "rolls", "rolls"
    c.rolls = {
      time = "20",
      closes = "0:14",
      closesShare = 0.7,
      de = { label = "Pick a player", options = { { key = "", label = "Nobody" } }, selected = "" },
      left = c.left,
      startOff = true,
      sel = { id = 278208, info = "Trinket" },
      rows = {
        { player = "Ann", color = "text", sr = true, roll = "MS 64", plus = 0, note = "tie" },
        { player = "Bob", color = "text", roll = "Passed", plus = 0, dim = true },
      },
      tie = { text = "Ann and Bob tie at MS 64, with no +1s." },
      give = { options = { { key = "Ann", label = "Ann" } } },
      openOff = false,
    }
    assert.same({}, Layout.Validate(LootUI.Council(c)))
    c.rolls.tie, c.rolls.confirm = nil, { id = 278208, text = " to Ann?" }
    assert.same({}, Layout.Validate(LootUI.Council(c)))
    local f =
      { id = 278208, sub = "Trinket", left = "0:14", share = 0.7, note = "You reserved it.", noteColor = "accent" }
    assert.same({}, Layout.Validate(LootUI.RollFor(f)))
    f.upgrade = "Your upgrade: +62 as Frost"
    assert.same({}, Layout.Validate(LootUI.RollFor(f)))
    assert.are.equal("rf.up", LootUI.RollFor(f).children[2].children[4].id)
    f.upgrade, f.rolled = nil, "You passed."
    assert.same({}, Layout.Validate(LootUI.RollFor(f)))
    -- Gargul's buttons and Pass, three to a row
    f.rolled, f.buttons = nil, {}
    for i, label in ipairs({ "SR", "MS", "OS", "Transmog" }) do
      f.buttons[i] = { label = label, lo = 1, hi = 101 - i }
    end
    assert.same({}, Layout.Validate(LootUI.RollFor(f)))
    local body = LootUI.RollFor(f).children[2].children
    assert.are.equal(3, #body[4].children)
    assert.are.equal("Pass", body[5].children[2].props.label)
    assert.are.equal(LootUI.ROLLFOR_H, LootUI.RollForHeight())
    assert.are.equal(LootUI.ROLLFOR_H, LootUI.RollForHeight({ 1, 2 }))
    assert.are.equal(232, LootUI.RollForHeight(f.buttons))
    assert.are.equal(216, LootUI.RollForHeight(nil, true)) -- the boards'
    assert.are.equal(258, LootUI.RollForHeight(f.buttons, true))
    f.buttons =
      { { label = "MS", lo = 1, hi = 100 }, { label = "OS", lo = 1, hi = 99 }, { label = "SR", lo = 101, hi = 200 } }
    assert.are.equal(
      "MS: /roll \194\183 OS: /roll 99 \194\183 SR: /roll 101-200",
      LootUI.RollFor(f).children[3].props.left
    )
  end)

  it("lays out prices and the log", function()
    local c = {}
    for k, v in pairs(base) do
      c[k] = v
    end
    c.tab = "prices"
    c.prices = {
      types = { { key = "trinket", label = "Trinket", value = "50" } },
      items = { { id = 278208, type = "type 50 GP", value = "80" } },
      add = "",
      council = { label = "Officer and above", options = { { key = "1", label = "Officer and above" } } },
      base = "100",
      note = "Only officers",
      canSave = false,
    }
    assert.same({}, Layout.Validate(LootUI.Council(c)))
    c.tab = "log"
    c.log = {
      ep = "10",
      note = "",
      decay = "10",
      giveOff = true,
      standings = {
        {
          player = "Ann",
          color = "text",
          ep = "10",
          gp = "100",
          pr = "0.10",
          spec = { label = "From kills", options = {} },
        },
      },
      entries = {
        {
          id = "a-1-1",
          when = "Thu 22:41",
          by = "Off",
          what = "Ann, 50 GP",
          itemId = 278208,
          undone = false,
          canUndo = true,
        },
        { id = "a-1-2", when = "Thu 22:40", by = "Off", what = "Decay 10%", undone = true, canUndo = false },
      },
    }
    assert.same({}, Layout.Validate(LootUI.Council(c)))
    c.log.export = "Player,EP,GP,Priority"
    assert.same({}, Layout.Validate(LootUI.Council(c)))
  end)

  it("draws the strip under the trade window", function()
    assert.same({}, Layout.Validate(LootUI.TradeStrip({ id = 278208 })))
  end)
end)
