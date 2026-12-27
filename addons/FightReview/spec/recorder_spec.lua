-- The recorder: what it saves of a fight, and that no hidden value gets into it.
local function load()
  local ns = {}
  assert(loadfile("Core/Recorder.lua"))("FightReview", ns)
  return ns.Recorder
end

local SECRET = setmetatable({}, {
  __lt = function()
    error("a hidden value was compared")
  end,
})

describe("the recorder", function()
  local saved = {}
  local now, combat, hide, sessions, timers, fire, said, recorder

  local function set(name, value)
    saved[name] = { _G[name] }
    _G[name] = value
  end

  -- run(seconds) lets the timers fire
  local function run(seconds)
    local till = now + seconds
    while true do
      table.sort(timers, function(a, b)
        return a[1] < b[1]
      end)
      if not timers[1] or timers[1][1] > till then
        break
      end
      local t = table.remove(timers, 1)
      now = t[1]
      t[2]()
    end
    now = till
  end

  before_each(function()
    now, combat, hide, sessions, timers, said = 100, false, false, { { sessionID = 1, name = "Old" } }, {}, {}
    set("FightReviewDB", {})
    set("SlashCmdList", {})
    set("issecretvalue", function(v)
      return rawequal(v, SECRET)
    end)
    set("print", function(t)
      said[#said + 1] = t
    end)
    set("date", os.date)
    set("GetServerTime", os.time)
    set("GetTime", function()
      return now
    end)
    set("InCombatLockdown", function()
      return combat
    end)
    set("C_Timer", {
      After = function(s, fn)
        timers[#timers + 1] = { now + s, fn }
      end,
    })
    set("CreateFrame", function()
      return {
        RegisterEvent = function() end,
        SetScript = function(self, _, fn)
          fire = function(...)
            fn(self, ...)
          end
        end,
      }
    end)
    set("UnitClass", function()
      return "Priest", "PRIEST"
    end)
    set("UnitGUID", function()
      return "Player-1-ME"
    end)
    set("UnitPowerMax", function()
      return 8000
    end)
    set("UnitPower", function()
      return hide and SECRET or 7000
    end)
    set("GetInventoryItemLink", function(_, slot)
      return slot == 1 and "|cffa335ee|Hitem:16921:2544::::::60|h[Halo]|h|r"
        or slot == 2 and "|cffa335ee|Hitem:18814:::::::60|h[Choker]|h|r"
        or nil
    end)
    set("Enum", { DamageMeterType = { DamageDone = 0, HealingDone = 2, DamageTaken = 7, Deaths = 9 } })
    set("C_DamageMeter", {
      IsDamageMeterAvailable = function()
        return true, ""
      end,
      GetAvailableCombatSessions = function()
        return sessions
      end,
      GetCombatSessionFromID = function(id)
        if combat then
          return { totalAmount = SECRET, combatSources = SECRET }
        end
        return {
          totalAmount = id * 1000,
          durationSeconds = 60,
          combatSources = {
            {
              name = "Mine",
              sourceGUID = "Player-1-ME",
              classFilename = "PRIEST",
              isLocalPlayer = true,
              totalAmount = 600,
              amountPerSecond = 10,
              specIconID = SECRET,
            },
            {
              name = "Other",
              sourceGUID = "Player-1-OTHER",
              classFilename = "MAGE",
              isLocalPlayer = false,
              totalAmount = 400,
              amountPerSecond = SECRET,
            },
          },
        }
      end,
      GetCombatSessionSourceFromID = function()
        return { combatSpells = { { spellID = 589, totalAmount = 600, creatureName = "Other" } } }
      end,
    })
    recorder = load()
  end)

  after_each(function()
    for name, v in pairs(saved) do
      _G[name] = v[1]
    end
  end)

  local function boss()
    fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
    combat = true
    run(60)
    sessions[2] = { sessionID = 2, name = "Lucifron" }
    sessions[3] = { sessionID = 3, name = "Trash" }
    fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
  end

  it("saves a boss fight once the numbers can be read", function()
    boss()
    run(10)
    assert.is_nil(FightReviewDB.fights) -- still in combat
    combat = false
    run(10)
    local f = FightReviewDB.fights[1]
    assert.equal("Lucifron", f.name)
    assert.equal(60, f.seconds)
    assert.is_true(f.won)
    assert.equal(2000, f.meter.DamageDone.total) -- the boss's session, not the old one or the trash after it
    local mine, other = f.meter.DamageDone.by[1], f.meter.DamageDone.by[2]
    assert.same({ 589, 600 }, mine.spells[1])
    assert.same({ 589, 600 }, other.spells[1]) -- everyone's spells, not only yours
    assert.equal(other.raider, f.meter.DamageTaken.by[2].raider) -- the same number in every type
    assert.are_not.equal(mine.raider, other.raider)
    assert.same({ "16921:2544", "18814:0" }, f.you.gear)
    assert.equal(7000, f.mana[1][2])
    assert.equal(1, #FightReviewDB.fights)
  end)

  it("takes the fight of the boss's length when no name matches, not the trash after it", function()
    fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
    run(60)
    fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
    sessions[1] = { sessionID = 1, name = "Old", durationSeconds = 25 }
    sessions[2] = { sessionID = 2, name = "Boss", durationSeconds = 61 }
    sessions[3] = { sessionID = 3, name = "Trash", durationSeconds = 20 }
    run(10)
    assert.equal(2, FightReviewDB.fights[1].session)
    assert.equal(3, #FightReviewDB.fights[1].sessions)
  end)

  it("takes the boss's fight by its marked name, though trash before it has the same length", function()
    fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
    run(27)
    fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
    sessions[2] = { sessionID = 2, name = "Trash", durationSeconds = 28 }
    sessions[3] = { sessionID = 3, name = "(!) Lucifron", durationSeconds = 44 }
    run(10)
    assert.equal(3, FightReviewDB.fights[1].session)
  end)

  it("counts 2 seconds more than the boss fight as the same fight, 4 as mixed with trash", function()
    for i, seconds in ipairs({ 58, 56 }) do -- the meter's fight is 60 seconds
      fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
      run(seconds)
      fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
      run(10)
      assert.equal(i == 2 or nil, FightReviewDB.fights[i].mixed)
    end
  end)

  it("marks a fight the damage meter mixed with trash, and says how it went", function()
    fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
    run(30) -- the meter's fight is 60 seconds
    fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
    run(10)
    assert.is_true(FightReviewDB.fights[1].mixed)
    assert.truthy(said[#said]:find("Lucifron, a kill after 0:30", 1, true))
  end)

  it("saves names, but no GUIDs and no hidden values", function()
    hide = true
    boss()
    combat = false
    run(10)
    local function walk(v)
      assert.is_false(rawequal(v, SECRET))
      if type(v) == "table" then
        for k, w in pairs(v) do
          walk(k)
          walk(w)
        end
      else
        assert.is_nil(tostring(v):find("Player%-"))
      end
    end
    walk(FightReviewDB)
    local f = FightReviewDB.fights[1]
    assert.same({}, f.mana)
    assert.equal("Other", f.meter.DamageDone.by[2].name)
    assert.is_true(f.manaHidden > 10)
    assert.equal("MAGE", f.meter.DamageDone.by[2].class)
  end)

  it("runs the game's combat log with the raid when asked to, and leaves yours alone", function()
    local on, place = false, "raid"
    set("IsInInstance", function()
      return place ~= "none", place
    end)
    set("LoggingCombat", function(v)
      if v ~= nil then
        on = v
      end
      return on
    end)
    fire("PLAYER_ENTERING_WORLD")
    assert.is_false(on)
    recorder.ToggleLog()
    assert.is_true(on)
    load() -- a /reload in the raid
    place = "none"
    fire("PLAYER_ENTERING_WORLD")
    assert.is_false(on)
    on, place = true, "raid" -- started by hand
    fire("PLAYER_ENTERING_WORLD")
    place = "none"
    fire("PLAYER_ENTERING_WORLD")
    assert.is_true(on)
  end)

  it("lists the raid's debuffs as they come, and counts those the game hides or refuses", function()
    local marked = {}
    set("IsInRaid", function()
      return true
    end)
    set("GetNumGroupMembers", function()
      return 3
    end)
    set("UnitName", function(unit)
      return "N" .. unit
    end)
    set("C_UnitAuras", {
      GetAuraDataByIndex = function(unit, i, filter)
        if filter ~= "HARMFUL" or i > 1 then
          return nil
        elseif unit == "raid2" then
          return { spellId = SECRET }
        elseif unit == "raid3" then
          error("not allowed")
        end
        return marked[unit] and { spellId = marked[unit] }
      end,
    })
    fire("ENCOUNTER_START", 663, "Lucifron", 9, 40)
    run(5)
    marked.raid1 = 1250387
    run(6)
    marked.raid1 = nil
    run(5)
    marked.raid1 = 1250387
    run(3)
    fire("ENCOUNTER_END", 663, "Lucifron", 9, 40, 1)
    run(10)
    local m = _G.FightReviewDB.fights[1].marks
    assert.equal(2, #m.list) -- marked twice, not once a second
    assert.same({ "Nraid1", 1250387 }, { m.list[1][2], m.list[1][3] })
    assert.is_true(m.list[1][1] >= 5 and m.list[1][1] <= 6)
    assert.equal(m.looks, m.hidden)
    assert.equal(m.looks, m.refused)
    assert.truthy(m.why:find("not allowed", 1, true))
    local looks = m.looks
    run(20)
    assert.equal(looks, m.looks) -- no more after the fight
    recorder.Status()
    assert.truthy(table.concat(said, "\n"):find("hidden by the game", 1, true))
  end)

  it("keeps the fight without numbers when they never come", function()
    boss()
    run(300)
    assert.equal("Lucifron", FightReviewDB.fights[1].name)
    assert.is_nil(FightReviewDB.fights[1].meter)
  end)

  it("saves the latest fight on request, and says when the meter is missing", function()
    recorder.Last()
    assert.equal(1000, FightReviewDB.fights[1].meter.DamageDone.total)
    _G.C_DamageMeter = nil
    recorder.Status()
    assert.truthy(table.concat(said, "\n"):find("no damage meter", 1, true))
  end)
end)
