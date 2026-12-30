-- Soft reserves by whisper (board "SoftResWhisper"): "!sr" with item links, the lock, and a new softres.it paste that
-- keeps what was whispered.
local ME, WREN, BRYN = "Me Myself", "Wren Alder", "Bryn Oake"

describe("Soft reserves by whisper", function()
  local ns, db, at, told, said, printed, later, saved, sent

  local function set(name, value)
    saved[name] = saved[name] or { _G[name] }
    _G[name] = value
  end

  local function linked(...)
    local out = {}
    for _, id in ipairs({ ... }) do
      out[#out + 1] = ("|cffa335ee|Hitem:%d::::::::60:::::::::|h[Item %d]|h|r"):format(id, id)
    end
    return table.concat(out, " ")
  end

  local function run()
    while later[1] do
      table.remove(later, 1)()
    end
  end

  -- whisper(from, text) -> the lines LOLA answers
  local function whisper(from, text)
    told = {}
    assert.is_true(ns.LootRolls.Whispered(text, from))
    run()
    return table.concat(told, "\n")
  end

  -- a softres.it export: { [player] = { ids } }
  local function page(id, by, max, hard)
    local list = {}
    for player, ids in pairs(by) do
      local items = {}
      for _, item in ipairs(ids) do
        items[#items + 1] = ('{"id":%d}'):format(item)
      end
      list[#list + 1] = ('{"name":"%s","items":[%s]}'):format(player, table.concat(items, ","))
    end
    return ('{"metadata":{"id":"%s","maxReservesPerPlayer":%d},"softreserves":[%s],"hardreserves":[%s]}'):format(
      id,
      max or 2,
      table.concat(list, ","),
      hard and ('{"id":%d}'):format(hard) or ""
    )
  end

  local function has(player, id)
    return ns.SoftRes.Has(db.sr, player, id) > 0
  end

  before_each(function()
    saved, db, at, told, said, printed, later, sent = {}, {}, 1000000, {}, {}, {}, {}, 0
    set("GetServerTime", function()
      return at
    end)
    set("GetTime", function()
      return at
    end)
    set("C_Timer", {
      After = function(_, fn)
        later[#later + 1] = fn
      end,
    })
    set("C_Item", {
      GetItemInfo = function(id)
        return "Item " .. id, linked(id)
      end,
    })
    set("IsInGroup", function()
      return true
    end)
    set("IsInRaid", function()
      return true
    end)
    set("SendChatMessage", function(text, kind, _, to)
      assert.equal("WHISPER", kind)
      assert.is_true(#text <= 255)
      assert.is_string(to)
      told[#told + 1] = text
    end)
    set("print", function(text)
      printed[#printed + 1] = text
    end)
    set("CreateFrame", function()
      return { SetScript = function() end, RegisterEvent = function() end }
    end)
    ns = require("spec.helpers.load")({ "Core/Loot/SoftRes.lua", "Core/Loot/Rolls.lua" })
    ns.Comm = {
      On = function() end,
      Send = function(kind)
        sent = sent + (kind == "S" and 1 or 0)
      end,
      Name = function(name)
        return name
      end,
    }
    ns.Loot = {
      Me = function()
        return ME
      end,
      DB = function()
        return db
      end,
      Say = function(text)
        said[#said + 1] = text
      end,
      Raid = function()
        return { ME, WREN, BRYN }, {}
      end,
    }
    assert(loadfile("Game/Rolls.lua"))("LOLA", ns)
  end)

  after_each(function()
    for name, v in pairs(saved) do
      _G[name] = v[1]
    end
  end)

  it("places, replaces and shows a raider's reserves", function()
    ns.LootRolls.OpenSR()
    assert.equal("Soft reserves are open, 2 items each. Whisper me !sr and link up to 2 items to reserve.", said[1])
    assert.equal(
      "LOLA: you reserved " .. linked(11) .. ", " .. linked(12) .. ". To change it, whisper !sr with the new items.",
      whisper(WREN, "!sr " .. linked(12, 11))
    )
    assert.is_true(has(WREN, 11) and has(WREN, 12))
    assert.equal(
      "LOLA: you reserved " .. linked(13) .. ". You can reserve 1 more: link them all in one whisper.",
      whisper(WREN, "!SR" .. linked(13, 13)) -- the same item twice counts once
    )
    assert.is_false(has(WREN, 11))
    assert.same({}, ns.SoftRes.Who(db.sr, 12))
    assert.same({ 1, 1 }, { db.sr.count, db.sr.players })
    assert.equal("LOLA: you reserved " .. linked(13) .. ".", whisper(WREN, "!sr"))
    assert.truthy(whisper(BRYN, "!sr"):find("not reserved anything. Whisper me !sr and link up to 2 items", 1, true))
  end)

  it("takes the number from the list when the page did not say it", function()
    ns.LootRolls.Import(page("a", { [WREN] = { 11 }, [BRYN] = { 12 } }, 1))
    db.sr.max, db.sr.pageMax, db.sr.paged = nil, nil, nil -- saved by an older LOLA: only what each reserved
    ns.LootRolls.OpenSR()
    assert.truthy(said[1]:find("open, 1 item each. Whisper me !sr and link the item to reserve.", 1, true))
    ns.LootRolls.ClearSR()
    ns.LootRolls.Import("ID,Attendee\n11,Wren Alder\n12,Wren Alder\n11,Bryn Oake\n")
    assert.equal(2, ns.LootRolls.SRMax())
    ns.LootRolls.SetSRMax(3) -- the one picked for this list wins
    ns.LootRolls.OpenSR()
    assert.truthy(said[2]:find("open, 3 items each", 1, true))
    ns.LootRolls.Import(page("a", { [WREN] = { 11 } }, 1))
    assert.truthy(said[3]:find("open, 1 item each", 1, true)) -- the page says another number: the raid hears it
  end)

  it("sends the raid the list once for many whispers", function()
    ns.LootRolls.OpenSR()
    ns.LootRolls.Whispered("!sr " .. linked(11), WREN)
    ns.LootRolls.Whispered("!sr " .. linked(11), BRYN)
    run()
    assert.equal(1, sent)
  end)

  it("refuses too many, hard reserved, no link and those not in the raid, and changes nothing", function()
    assert.is_true(ns.LootRolls.Import(page("a", { [WREN] = { 11 } }, 1, 19)))
    assert.truthy(whisper(WREN, "!sr " .. linked(12)):find("reserving by whisper is off: you reserved", 1, true))
    ns.LootRolls.OpenSR()
    assert.equal("LOLA: 1 item at most, you linked 2. Nothing changed.", whisper(WREN, "!sr " .. linked(12, 13)))
    assert.equal("LOLA: " .. linked(19) .. " is hard reserved. Nothing changed.", whisper(WREN, "!sr " .. linked(19)))
    assert.truthy(whisper(WREN, "!sr the staff"):find("link the items", 1, true))
    assert.truthy(whisper("Some Stranger", "!sr " .. linked(12)):find("only players in the raid", 1, true))
    assert.is_true(has(WREN, 11))
    assert.same({ 1, 1 }, { db.sr.count, db.sr.players })
  end)

  it("locks: no whisper and no paste changes anything until it is unlocked", function()
    ns.LootRolls.OpenSR()
    whisper(WREN, "!sr " .. linked(11))
    ns.LootRolls.LockSR()
    assert.equal("Soft reserves are locked. Whisper me !sr to see yours.", said[2])
    assert.equal(
      "LOLA: soft reserves are locked: you reserved " .. linked(11) .. ".",
      whisper(WREN, "!sr " .. linked(12))
    )
    assert.equal("LOLA: soft reserves are locked: you have not reserved anything.", whisper(BRYN, "!sr " .. linked(12)))
    assert.is_false((ns.LootRolls.Import(page("a", { [BRYN] = { 12 } }))))
    assert.is_nil(table.concat(ns.SoftRes.Reminder(db.sr, { BRYN }, true)):find("Reserve here", 1, true))
    ns.LootRolls.LockSR()
    whisper(WREN, "!sr " .. linked(12))
    assert.is_true(has(WREN, 12))
    ns.LootRolls.LockSR()
    at = at + 13 * 3600 -- forgotten: the next raid is not stopped by it
    assert.is_true((ns.LootRolls.Import(page("a", { [BRYN] = { 12 } }))))
    assert.is_false(has(WREN, 12)) -- nor does it get the last raid's whispers
    assert.is_nil(db.sr.open)
  end)

  it("keeps whispers when the page is read again, and takes the page where it changed after the whisper", function()
    ns.LootRolls.Import(page("a", { [WREN] = { 11 }, [BRYN] = { 11 }, [ME] = { 15 } }))
    ns.LootRolls.OpenSR()
    whisper(WREN, "!sr " .. linked(12))
    whisper(BRYN, "!sr " .. linked(12))
    ns.LootRolls.Import(page("a", { [WREN] = { 11 }, [BRYN] = { 13 }, [ME] = { 14 } }))
    assert.is_true(has(WREN, 12) and not has(WREN, 11)) -- the page is as it was: the whisper is newer
    assert.is_true(has(BRYN, 13) and not has(BRYN, 12)) -- changed there since
    assert.is_true(has(ME, 14) and not has(ME, 15))
    assert.is_true(db.sr.open)
    assert.equal(1, #printed)
    assert.truthy(printed[1]:find("Bryn Oake changed their reserves on softres.it", 1, true))
    ns.LootRolls.Import(page("a", { [WREN] = { 11 }, [BRYN] = { 13 } })) -- and once more: the same
    assert.is_true(has(WREN, 12) and has(BRYN, 13))
    assert.equal(1, #printed)
    ns.LootRolls.Import(page("a", { [BRYN] = { 13 } })) -- taken off the page: the whisper stays
    assert.is_true(has(WREN, 12))
  end)

  it("keeps whispers from before the first page, and under a name the page has misspelled", function()
    ns.LootRolls.OpenSR()
    whisper(WREN, "!sr " .. linked(12))
    ns.LootRolls.Import(page("a", { ["Wren Aldr"] = { 11 } }))
    assert.is_true(has(WREN, 12) and not has(WREN, 11))
    assert.same({ 1, 1 }, { db.sr.count, db.sr.players })
    ns.LootRolls.Import(page("a", { ["Wren Aldr"] = { 11 } }))
    assert.is_true(has(WREN, 12) and not has(WREN, 11))
  end)

  it("starts without them on another raid's page, and says so", function()
    ns.LootRolls.Import(page("a", { [WREN] = { 11 } }))
    ns.LootRolls.OpenSR()
    whisper(WREN, "!sr " .. linked(12))
    ns.LootRolls.Import(page("b", { [WREN] = { 11 } }))
    assert.is_true(has(WREN, 11) and not has(WREN, 12))
    assert.truthy(printed[1]:find("are gone: 1.", 1, true))
  end)

  it("answers in lines that cut no link in two", function()
    ns.LootRolls.SetSRMax(4)
    ns.LootRolls.OpenSR()
    local answer = whisper(WREN, "!sr " .. linked(111111, 222222, 333333, 444444))
    assert.is_true(#told > 1)
    local _, whole = answer:gsub("|c%x+|Hitem:%d+[%d:]*|h%[Item %d+%]|h|r", "")
    assert.equal(4, whole)
  end)

  it("leaves a whisper the game hides alone", function()
    ns.LootRolls.OpenSR()
    set("issecretvalue", function()
      return true
    end)
    assert.is_false(ns.LootRolls.Whispered("!sr " .. linked(11), WREN))
  end)
end)
