-- The check of what the raid had on before a pull: buffs, and oils or stones on weapons.
local SECRET = {}

describe("the consumables check", function()
  local saved, now, combat, timers, fire, inspectedUnits, buffs, far, prep = {}, 0, false, {}, nil, {}, {}, {}, nil

  local function set(name, value)
    saved[name] = saved[name] or { _G[name] }
    _G[name] = value
  end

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

  local function by(p, name)
    for _, r in ipairs(p.raiders) do
      if r.name == name then
        return r
      end
    end
  end

  before_each(function()
    now, combat, timers, inspectedUnits, far = 1000, false, {}, {}, {}
    buffs = { raid1 = { 17538 }, raid2 = { 17627, 25894 }, raid3 = {} }
    set("issecretvalue", function(v)
      return rawequal(v, SECRET)
    end)
    set("GetTime", function()
      return now
    end)
    set("InCombatLockdown", function()
      return combat
    end)
    set("IsInInstance", function()
      return true, "raid"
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
    set("UnitName", function(unit)
      return unit == "player" and "Nraid1" or "N" .. unit
    end)
    set("UnitClass", function()
      return "Mage", "MAGE"
    end)
    set("UnitGUID", function(unit)
      return "Player-" .. unit
    end)
    set("UnitIsUnit", function(a)
      return a == "raid1" or a == "player"
    end)
    set("UnitIsConnected", function()
      return true
    end)
    set("UnitIsVisible", function(unit)
      return not far[unit]
    end)
    set("CanInspect", function(unit)
      return not far[unit]
    end)
    set("NotifyInspect", function(unit)
      inspectedUnits[#inspectedUnits + 1] = unit
    end)
    set("C_UnitAuras", {
      GetAuraDataByIndex = function(unit, i, filter)
        assert.equal("HELPFUL", filter)
        if buffs[unit] == "refused" then
          error("not allowed")
        end
        local id = buffs[unit][i]
        return id and { spellId = id, points = { 20 } }
      end,
    })
    set("GetInventoryItemLink", function(_, slot)
      return slot == 16 and "|Hitem:19323:1900|h[Axe]|h" or nil
    end)
    set("C_TooltipInfo", {
      GetInventoryItem = function(unit)
        return {
          lines = {
            { leftText = "Axe" },
            { leftText = SECRET },
            { leftText = "Use: Sharpens (2 min)", type = 44 },
            { leftText = unit == "raid3" and "Durability 90 / 105" or "Sharpened +8 (29 min)" },
          },
        }
      end,
    })
    set("Enum", {
      WeaponSlot = { MainHand = 0, OffHand = 1 },
      TooltipDataLineType = { ItemSpellTriggerOnUse = 44, ItemSpellTriggerOnEquip = 45, ItemSpellTriggerOnProc = 46 },
    })
    set("C_Item", {
      GetWeaponEnchantInfo = function()
        return { { hasEnchant = true, enchantID = 1643, timeLeft = 1740000, enchantType = 2 } }
      end,
    })
    local ns = {
      Consumables = { food = { [25894] = { [20] = { 1 } } } },
      Recorder = {
        Hidden = function(v)
          return rawequal(v, SECRET)
        end,
        Units = function()
          return { "raid1", "raid2", "raid3" }
        end,
      },
    }
    ns.Recorder.Plain = function(v)
      return not rawequal(v, SECRET) and v or nil
    end
    ns.Recorder.Read = function(fn, ...)
      local ok, v, w = pcall(fn, ...)
      if ok then
        return ns.Recorder.Plain(v), ns.Recorder.Plain(w)
      end
    end
    assert(loadfile("Core/Prep.lua"))("FightReview", ns)
    prep = ns.Prep
  end)

  after_each(function()
    for name, v in pairs(saved) do
      _G[name] = v[1]
    end
    saved = {}
  end)

  it("reads everyone's buffs at a ready check and keeps them when the pull hides them", function()
    fire("READY_CHECK", "Nraid1", 30)
    run(20)
    buffs = { raid1 = { SECRET }, raid2 = "refused", raid3 = { SECRET } }
    local p = prep.Pull()
    assert.same({ 17627, 25894 }, by(p, "Nraid2").buffs)
    assert.equal(20, by(p, "Nraid2").ago)
    assert.same({ [25894] = 20 }, by(p, "Nraid2").strength) -- how strong a dish's buff is tells which dish it was
    assert.equal("MAGE", by(p, "Nraid2").class)
    assert.same({}, by(p, "Nraid3").buffs) -- read, and nothing on: not the same as not known
    assert.same({ read = 0, hidden = 2, refused = 1, away = 0 }, p.looks.pull)
    assert.truthy(p.why:find("not allowed", 1, true))
  end)

  it("looks again just before a pull timer ends", function()
    fire("START_PLAYER_COUNTDOWN", "Player-raid1", 10, 10, true)
    run(5)
    buffs.raid3 = { 17628 }
    run(5)
    assert.same({ 17628 }, by(prep.Pull(), "Nraid3").buffs)
  end)

  it("does not call a raider who is far away without buffs", function()
    far.raid3 = true
    local p = prep.Pull()
    assert.is_nil(by(p, "Nraid3").buffs) -- listed, but not known
    assert.equal(1, p.looks.pull.away)
  end)

  it("forgets what is too old to say anything about this pull", function()
    prep.Look("ready check")
    buffs.raid2 = "refused"
    run(700)
    assert.is_nil(by(prep.Pull(), "Nraid2").buffs)
  end)

  it("inspects the raid one at a time, never in a fight, and keeps the lines with a time", function()
    fire("PLAYER_ENTERING_WORLD")
    assert.same({ "raid2" }, inspectedUnits)
    fire("INSPECT_READY", "Player-raid2")
    combat = true
    run(10)
    assert.equal(1, #inspectedUnits)
    combat = false
    run(2)
    assert.equal("raid3", inspectedUnits[2])
    fire("INSPECT_READY", "Player-raid3")
    run(30)
    assert.equal(2, #inspectedUnits) -- both known: not again so soon
    run(20)
    assert.same({ "raid2", "raid3", "raid3" }, inspectedUnits) -- a bare weapon is looked at again sooner
    fire("READY_CHECK", "Nraid1", 30)
    local p = prep.Pull()
    assert.same({ "Sharpened +8 (29 min)" }, by(p, "Nraid2").weapons[16].lines)
    assert.same({}, by(p, "Nraid3").weapons[16].lines)
    assert.is_nil(by(p, "Nraid2").weapons[16].enchants)
    assert.same({ { 1643, 1740, 2 } }, by(p, "Nraid1").weapons[16].enchants)
    assert.truthy(prep.Status(p):find("weapons for 3, 2 of them", 1, true))
  end)

  it("ignores an inspect somebody else asked for", function()
    fire("PLAYER_ENTERING_WORLD")
    fire("INSPECT_READY", "Player-raid3")
    assert.is_nil(by(prep.Pull(), "Nraid3").weapons)
  end)
end)
