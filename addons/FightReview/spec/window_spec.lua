-- What a saved fight says (Core/Review.lua), and every page of the window drawn from it, with the game stubbed.
local function row(raider, name, class, amount, spells, more)
  local s = { raider = raider, name = name, class = class, amount = amount, spells = spells }
  for k, v in pairs(more or {}) do
    s[k] = v
  end
  return s
end

local function hit(at, amount, spell, health)
  local event = spell and "SPELL_DAMAGE" or "SWING_DAMAGE"
  return { at = at, amount = amount, spell = spell, event = event, health = health, from = "The Boss", crit = false }
end

-- a wipe after 100 seconds: the mage (2) dies at 20, the priest (1) at 50
local function fight(at, scale)
  return {
    name = "The Boss",
    at = at,
    pulledAt = 1000,
    seconds = 100,
    won = false,
    size = 10,
    place = "The Raid",
    meter = {
      DamageDone = {
        seconds = 100,
        by = {
          row(2, "Mage", "MAGE", 4000 * scale, { { 133, 3000 * scale }, { 6603, 1000 * scale } }),
          row(1, "Priest", "PRIEST", 1000 * scale, { { 585, 1000 * scale } }, { you = true }),
        },
      },
      HealingDone = { seconds = 100, by = { row(1, "Priest", "PRIEST", 9000, { { 2061, 9000 } }) } },
      DamageTaken = {
        seconds = 100,
        by = {
          row(1, "Priest", "PRIEST", 3000, { { 99, 3000 } }),
          row(2, "Mage", "MAGE", 5000, { { 99, 1000 }, { 6603, 4000 } }),
        },
      },
      Dispels = { seconds = 100, by = { row(1, "Priest", "PRIEST", 3, {}) } },
      Deaths = {
        seconds = 100,
        by = {
          row(
            1,
            "Priest",
            "PRIEST",
            0,
            nil,
            { died = 50, recap = { hit(1040, 500, 99, 2500), hit(1050, 2000, 99, 1800) } }
          ),
          row(2, "Mage", "MAGE", 0, nil, { recap = { hit(1020, 4000, nil, 3000) } }),
        },
      },
    },
  }
end

-- a frame, texture or text: keeps its size, text and scripts, and takes any other call
local made
local function object()
  local o = { scripts = {}, shown = true, w = 300, h = 400 }
  local m = {
    SetScript = function(self, name, fn)
      self.scripts[name] = fn
    end,
    SetText = function(self, t)
      assert(type(t) == "string" or type(t) == "number", "a text is missing")
      self.said = t
    end,
    GetStringWidth = function(self)
      return #(self.said or "") * 6
    end,
    SetSize = function(self, w, h)
      self.w, self.h = w, h
    end,
    SetWidth = function(self, w)
      assert(w >= 0)
      self.w = w
    end,
    SetHeight = function(self, h)
      self.h = h
    end,
    GetWidth = function(self)
      return self.w
    end,
    GetHeight = function(self)
      return self.h
    end,
    SetShown = function(self, on)
      assert(type(on) == "boolean", "SetShown wants true or false")
      self.shown = on
    end,
    Show = function(self)
      self.shown = true
    end,
    Hide = function(self)
      self.shown = false
    end,
    IsShown = function(self)
      return self.shown
    end,
    GetFrameLevel = function()
      return 1
    end,
  }
  for _, name in ipairs({ "CreateTexture", "CreateFontString" }) do
    m[name] = function()
      return object()
    end
  end
  made[#made + 1] = o
  return setmetatable(o, {
    __index = function(_, key)
      return m[key] or type(key) == "string" and key:find("^%u%l+%u") and function() end or nil
    end,
  })
end

describe("Fight Review", function()
  local ns, kept

  local function stub(name, value)
    kept[#kept + 1] = { name, _G[name] }
    _G[name] = value
  end

  before_each(function()
    kept, made = {}, {}
    stub("CreateFrame", object)
    stub("GameTooltip", object())
    stub("UIParent", object())
    stub("UISpecialFrames", {})
    stub("SlashCmdList", {})
    stub("Enum", { DamageMeterType = {} })
    stub("C_DamageMeter", {
      GetAvailableCombatSessions = function() end,
      IsDamageMeterAvailable = function()
        return true
      end,
    })
    stub("FightReviewDB", { fights = { fight("2026-12-20 20:00", 1), fight("2026-12-27 20:00", 2) } })
    ns = {}
    for line in io.lines("FightReview.toc") do
      if line:find("%.lua") then
        local path = line:gsub("\\", "/"):gsub("%s+$", "")
        assert(loadfile(path))("FightReview", ns)
      end
    end
  end)
  after_each(function()
    for i = #kept, 1, -1 do
      _G[kept[i][1]] = kept[i][2]
    end
  end)

  it("puts the deaths in order, with the blow that killed", function()
    local d = ns.Review.Deaths(FightReviewDB.fights[1])
    assert.same({ "Mage", "Priest" }, { d[1].name, d[2].name })
    assert.equal(20, d[1].at) -- from its last hit: the meter gave no time
    assert.equal(4000, d[1].blow.amount)
    assert.equal(2000, d[2].blow.amount) -- the latest hit, in whatever order the game gives them
  end)

  it("sums what hit the raid, and gives each player's numbers for the whole fight and while alive", function()
    local R, f = ns.Review, FightReviewDB.fights[1]
    local hits = R.Hits(f)
    assert.same({ 99, 4000, 0.5 }, { hits[1].spell, hits[1].amount, hits[1].share })
    local mage = R.Players(f, "DamageDone")[1]
    assert.same({ "Mage", 40, 200, 1 }, { mage.name, mage.perSecond, mage.alive, mage.share })
    assert.equal(1, R.Before(FightReviewDB.fights, 2))
    assert.equal(1, R.Pull(FightReviewDB.fights, 2))
  end)

  it("says who a spell hit, how much, and whom it killed", function()
    local R, f = ns.Review, FightReviewDB.fights[1]
    local took = R.Took(f, 99)
    assert.same({ "Priest", 3000, 0.75, 50 }, { took[1].name, took[1].amount, took[1].share, took[1].killed })
    assert.is_nil(took[2].killed)
    assert.equal(20, R.Took(f, 6603)[1].killed) -- a melee swing has no spell in the death's hits
  end)

  local function shows(text)
    for _, o in ipairs(made) do
      if o.said and tostring(o.said):find(text, 1, true) then
        return true
      end
    end
  end

  it("draws every page, and a click on a fight, a death and a player opens them", function()
    SlashCmdList.FIGHTREVIEW("")
    local W = ns.Window
    assert.is_true(shows("2 of 60 fights saved"))
    local rows = W.frame.pages.fights.table.rows
    assert.equal(4, #rows) -- two nights, a fight in each
    rows[2].click()
    assert.equal("happened", W.state.tab)
    assert.is_true(shows("Compared with 2026-12-20"))
    W.frame.pages.happened.deaths.rows[2].click()
    assert.equal(2, #W.frame.pages.happened.last.rows)
    local page = W.frame.pages.happened
    page.hits.rows[1].click()
    assert.equal(2, #page.took.rows)
    assert.is_true(page.took.shown and not page.last.shown)
    page.deaths.rows[1].click()
    assert.is_true(page.last.shown and not page.took.shown)
    for _, kind in ipairs({ "HealingDone", "DamageTaken", "Interrupts", "Dispels", "Consumables", "DamageDone" }) do
      W.state.tab, W.state.kind = "raid", kind
      W.Draw()
    end
    for _, sort in ipairs({ "name", "alive", "died", "amount" }) do
      W.state.sort = sort
      W.Draw()
    end
    W.frame.pages.raid.table.rows[1].click()
    assert.equal("player", W.state.tab)
    assert.equal("Mage", W.state.playerName)
    assert.equal(2, #W.frame.pages.player.pulls.rows)
    W.frame.pages.player.strip.older.scripts.OnClick()
    assert.equal(FightReviewDB.fights[1], W.state.fight)
  end)

  it("shows what everyone had on at the pull as icons, and says when a fight was not checked", function()
    FightReviewDB.fights[2].prep = {
      check = { kind = "ready check", ago = 0 },
      raiders = {
        { name = "Priest", class = "PRIEST", you = true, buffs = { 17628, 17538, 1248421 }, ago = 0 },
        { name = "Mage", class = "MAGE", buffs = { 1 }, ago = 0 },
      },
    }
    SlashCmdList.FIGHTREVIEW("")
    local W = ns.Window
    W.state.tab, W.state.kind = "raid", "Consumables"
    W.Draw()
    local page = W.frame.pages.raid
    assert.is_true(page.consumables.shown and not page.table.shown)
    local rows = page.consumables.table.rows
    assert.equal("Mage", rows[1].cells[1]:match("Mage"))
    assert.truthy(rows[1].cells[2]:find("None", 1, true))
    assert.equal(2, #rows[2].cells[2].icons)
    assert.is_true(shows("1 of 2"))
    assert.is_true(shows("1 without"))
    local icons = page.consumables.table.lines[2].cells[2].icons
    assert.same({ 13512 }, icons[1].shows.items)
    icons[1].scripts.OnEnter(icons[1])
    icons[1].scripts.OnClick(icons[1]) -- not Shift: opens the raider, as the row does
    assert.same({ "player", "Priest" }, { W.state.tab, W.state.playerName })
    W.state.tab, W.state.fight = "raid", FightReviewDB.fights[1]
    W.Draw()
    assert.is_true(shows("Not checked in this fight."))
    assert.is_false(page.consumables.table.lines[2].shown) -- no row left over from the fight before
  end)

  it("opens with no fights, and with one the meter gave no numbers for", function()
    _G.FightReviewDB = {}
    SlashCmdList.FIGHTREVIEW("")
    assert.is_true(shows("No fights yet"))
    _G.FightReviewDB.fights = { { name = "The Boss", at = "2026-12-27 21:00", seconds = 12, won = false } }
    for _, tab in ipairs({ "fights", "happened", "raid", "player" }) do
      ns.Window.state.tab = tab
      ns.Window.Draw()
    end
  end)
end)
