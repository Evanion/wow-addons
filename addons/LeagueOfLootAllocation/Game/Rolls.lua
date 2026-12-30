-- Loot by rolls in game (the Guide's Loot; boards "Rolls", "Soft reserves", "Awards", "Loot in chat"): the loot
-- master's toggle between the loot council and rolls, soft reserves pasted from softres.it (shared with the raid's
-- LOLA for tooltips, !sr answered in whispers, a reminder for who has not reserved), one roll at a time read from
-- /roll in chat, +1s, every award kept for the loot report, Alt-click in the bags to add an item, and what is said in
-- raid chat. Core/Loot/Rolls.lua and Core/Loot/SoftRes.lua do the sums.
--
-- LOLA_DB.loot: mode = "council" | "rolls", rolls = { roll }, plus = { [player] = n }, sr, rollTime,
--   awards = { { t, p, id, how, gp?, v?, plus?, key? (a roll's), entry? (the council's log entry), undone? } }
local _, ns = ...

local LootRolls = {}
ns.LootRolls = LootRolls

local Loot, Comm, SoftRes, Rolls = ns.Loot, ns.Comm, ns.SoftRes, ns.Rolls
local KEEP_AWARDS = 90 * 24 * 3600
local RAID_GAP = 3 * 3600 -- longer than this without a roll or an award: another raid

local LEEWAY = 1 -- a roll made as it closes reaches chat a moment later

local function now()
  return GetServerTime and GetServerTime() or time()
end

local function changed()
  if ns.LootWindow then
    ns.LootWindow.Refresh()
  end
end

local function link(id)
  local _, l = C_Item.GetItemInfo(id)
  return l or ("item:" .. id)
end

function LootRolls.DB()
  local db = Loot.DB()
  db.mode = db.mode == "rolls" and "rolls" or "council"
  db.rolls = db.rolls or {}
  db.plus = db.plus or {}
  db.awards = db.awards or {}
  db.rollTime = db.rollTime or Rolls.TIME
  db.disenchanter = type(db.disenchanter) == "string" and db.disenchanter or ""
  if db.sr and db.sr.id and db.sr.paged == nil then
    db.sr.paged = true -- a list saved before LOLA noted that
  end
  return db
end

-- PlusOn() -> whether +1s count: they order the rolls, and a main spec win adds one. Off, the totals are kept
function LootRolls.PlusOn()
  return not LootRolls.DB().plusOff
end

-- Plus() -> { [player] = n }: the +1s that count now
function LootRolls.Plus()
  return LootRolls.PlusOn() and LootRolls.DB().plus or {}
end

-- Got(roll) -> { [player] = true }: who was given a copy of the item from these rolls, and how many were
function LootRolls.Got(roll)
  local got, n, root = {}, 0, roll.of or roll.key
  for _, r in ipairs(LootRolls.DB().rolls) do
    if (r.of or r.key) == root and r.award then
      got[r.award.p], n = true, n + 1
    end
  end
  return got, n
end

-- Order(roll) -> Rolls.Order's rows, with the +1s that count now and who has a copy already
function LootRolls.Order(roll)
  return Rolls.Order(roll, LootRolls.Plus(), (LootRolls.Got(roll)))
end

-- WinOf(roll, row) -> the award a row wins
function LootRolls.WinOf(roll, row)
  local award = Rolls.AwardFor(row, Rolls.Reserved(roll, (LootRolls.Got(roll))))
  if not LootRolls.PlusOn() then
    award.plus = nil
  end
  return award
end

function LootRolls.Mode()
  return LootRolls.DB().mode
end

function LootRolls.SetMode(mode)
  LootRolls.DB().mode = mode == "rolls" and "rolls" or "council"
  changed()
end

-- ------------------------------------------------------------------------------------------------- awards

-- Record(award): an award for the loot report (Awards tab); the council's awards come from Game/Loot.lua
function LootRolls.Record(a)
  local db = LootRolls.DB()
  a.t = a.t or now()
  local kept = {}
  for _, old in ipairs(db.awards) do
    if now() - old.t < KEEP_AWARDS then
      kept[#kept + 1] = old
    end
  end
  kept[#kept + 1] = a
  db.awards = kept
end

-- Undone(entry): a council award taken back in the log
-- Undone(entry, say?): a council award taken back in the log (said in raid chat by the officer who took it back)
function LootRolls.Undone(entry, say)
  for _, a in ipairs(LootRolls.DB().awards) do
    if a.entry == entry and not a.undone then
      a.undone = true
      if say then
        Loot.Tell(("Taken back: %s from %s."):format(link(a.id), a.p))
      end
    end
  end
end

-- Awards(days?) -> the awards of the last days (nil: all), newest first
function LootRolls.Awards(days)
  local out = {}
  for _, a in ipairs(LootRolls.DB().awards) do
    if not days or now() - a.t < days * 24 * 3600 then
      out[#out + 1] = a
    end
  end
  table.sort(out, function(x, y)
    return x.t > y.t
  end)
  return out
end

-- Report(days?) -> the loot report: the awards not taken back, oldest first, as CSV
function LootRolls.Report(days)
  local list = {}
  for _, a in ipairs(LootRolls.Awards(days)) do
    if not a.undone then
      table.insert(list, 1, a)
    end
  end
  local sr = LootRolls.DB().sr
  return Rolls.Csv(list, {
    date = function(t)
      return date("%Y/%m/%d", t), date("%H:%M:%S", t)
    end,
    item = function(id)
      local _, itemLink, _, _, _, _, subType, _, equipLoc = C_Item.GetItemInfo(id)
      return itemLink, subType, equipLoc
    end,
    class = function(p)
      return Loot.ClassOf(p) or (sr and sr.class and sr.class[p])
    end,
  })
end

function LootRolls.ClearPlus()
  local db = LootRolls.DB()
  wipe(db.plus)
  db.plusCleared = now() -- the wins before it no longer count (countPlus)
  changed()
end

-- ------------------------------------------------------------------------------------------------- soft reserves

local function inflate(bytes)
  local LibDeflate = LibStub and LibStub("LibDeflate", true)
  if LibDeflate then
    return LibDeflate:DecompressZlib(bytes)
  end
end

-- a reserver whose name was typed wrong on softres.it gets their raider's; the loot master is told once
local function relink()
  local db = LootRolls.DB()
  local sr = db.sr
  if not (sr and IsInGroup()) then
    return
  end
  sr.told = sr.told or {}
  for _, m in ipairs(SoftRes.Relink(sr, Loot.Raid())) do
    db.plus[m.name], db.plus[m.typed] = db.plus[m.name] or db.plus[m.typed], nil
    if sr.mine and not sr.told[m.typed] then
      sr.told[m.typed] = true
      print(('|cff4fb477LOLA|r: the soft reserves of "%s" are %s\'s.'):format(m.typed, m.name))
    end
  end
end

local lastShared = 0
local function share()
  local sr = LootRolls.DB().sr
  if sr and sr.mine and IsInGroup() then
    lastShared = GetTime()
    Comm.Send(
      "S",
      { id = sr.id, url = sr.url, by = sr.by, hard = sr.hard, class = sr.class },
      IsInRaid() and "RAID" or "PARTY"
    )
  end
end

local LOCK_TIME = 12 * 3600 -- a lock forgotten after the raid does not stop the next one

-- Locked() -> whether the soft reserves are locked: no whisper and no new paste changes them
function LootRolls.Locked()
  local sr = LootRolls.DB().sr
  return sr ~= nil and sr.locked ~= nil and now() - sr.locked < LOCK_TIME
end

local function sayOpen(sr)
  local items = sr.max == 1 and "item" or "items"
  Loot.Say(("Soft reserves are open, %d %s each. %s"):format(sr.max, items, SoftRes.HowTo(sr)))
end

-- Import(text) -> ok, note: soft reserves pasted on the Soft reserves tab replace the old; what raiders whispered stays
function LootRolls.Import(text)
  if LootRolls.Locked() then
    return false, "the soft reserves are locked"
  end
  local sr, why = SoftRes.Read(text, inflate)
  if not sr then
    return false, why
  end
  sr.mine, sr.at = true, now()
  local db = LootRolls.DB()
  local old = db.sr and db.sr.mine and db.sr or nil
  db.sr = sr
  relink()
  local changedThere, lost = SoftRes.Carry(sr, old, sr.at)
  for _, p in ipairs(changedThere) do
    print(
      ("|cff4fb477LOLA|r: %s changed their reserves on softres.it after whispering you: the page counts now."):format(p)
    )
  end
  if lost > 0 then
    print(
      ("|cff4fb477LOLA|r: this is another raid's page. Whispered reserves for the one before are gone: %d."):format(
        lost
      )
    )
  elseif old and old.open and sr.at - (old.at or 0) < LOCK_TIME then
    sr.open, sr.max = true, sr.max or old.max
    if sr.max ~= old.max then
      sayOpen(sr) -- the raid was told another number
    end
  end
  for player, n in pairs(sr.plus) do -- +1s softres.it keeps: the larger counts
    db.plus[player] = math.max(db.plus[player] or 0, n)
  end
  share()
  changed()
  return true
end

function LootRolls.ClearSR()
  LootRolls.DB().sr = nil
  changed()
end

function LootRolls.SR()
  return LootRolls.DB().sr
end

Comm.On("S", function(v, sender)
  if sender == Loot.Me() or type(v) ~= "table" or type(v.by) ~= "table" then
    return
  end
  local db = LootRolls.DB()
  if db.sr and db.sr.mine and now() - (db.sr.at or 0) < 12 * 3600 then
    return -- the loot master's own list stands
  end
  db.sr = SoftRes.FromBy(v.by, v.id, v.url, v.hard)
  db.sr.class = type(v.class) == "table" and v.class or {}
  db.sr.from, db.sr.at = sender, now()
  relink()
  changed()
end)

local TIP_TIME = 12 * 3600

-- TipLine(id) -> "Reserved by A, B" for an item's tooltip: in a group, or while the list is from today's raid
function LootRolls.TipLine(id)
  local sr = LootRolls.DB().sr
  if not (sr and id and (IsInGroup() or now() - (sr.at or 0) < TIP_TIME)) then
    return nil
  end
  local hard = sr.hard[id]
  if hard then
    return "Hard reserved" .. (hard["for"] and hard["for"] ~= "" and (" for " .. hard["for"]) or "")
  end
  local who = SoftRes.Who(sr, id)
  if #who == 0 then
    return nil
  end
  local names = {}
  for i, p in ipairs(who) do
    -- the raid's class first; softres.it's as the reserver typed it otherwise
    local class = Loot.ClassOf(p) or (sr.class and sr.class[p])
    local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
    names[i] = c and ("|c%s%s|r"):format(c.colorStr or "ffffffff", p) or p
  end
  return "Reserved by " .. table.concat(names, ", ")
end

-- by whisper --------------------------------------------------------------------------------------------------------

-- SRMax() -> how many items each may reserve: softres.it's number, else the one picked for this list, else the most
-- anyone on the list has (a CSV, or a list saved without the number); without a list, the one picked last
function LootRolls.SRMax()
  local db = LootRolls.DB()
  local sr = db.sr
  if sr and (sr.max or sr.picked) then
    return sr.max or sr.picked
  end
  local most = sr and SoftRes.Most(sr) or 0
  return most > 0 and most or db.srMax or 2
end

function LootRolls.SetSRMax(n)
  local db = LootRolls.DB()
  if db.sr then
    db.sr.picked = n
  else
    db.srMax = n
  end
  changed()
end

-- OpenSR(): raiders may reserve by whisper; without a list yet, an empty one starts
function LootRolls.OpenSR()
  local db = LootRolls.DB()
  local max = LootRolls.SRMax()
  if not db.sr then
    db.sr = SoftRes.Empty()
    db.sr.mine, db.sr.at = true, now()
  end
  local sr = db.sr
  if not sr.mine then
    return
  end
  sr.open, sr.max, sr.locked = true, max, nil
  sayOpen(sr)
  changed()
end

-- LockSR(): the raid starts, nothing changes any more; again: unlocked
function LootRolls.LockSR()
  local sr = LootRolls.DB().sr
  if not (sr and sr.mine) then
    return
  end
  sr.locked = not LootRolls.Locked() and now() or nil
  Loot.Say(
    sr.locked and "Soft reserves are locked. Whisper me !sr to see yours."
      or ("Soft reserves are unlocked." .. (sr.open and (" " .. SoftRes.HowTo(sr)) or ""))
  )
  changed()
end

local sharing = false
local function shareSoon() -- a raid whispers at once: the list goes out once for all of them
  if not sharing then
    sharing = true
    C_Timer.After(3, function()
      sharing = false
      share()
    end)
  end
end

local function reply(to, lines)
  for i, line in ipairs(lines) do
    C_Timer.After((i - 1) * 0.2, function() -- in order
      pcall(SendChatMessage, line, "WHISPER", nil, to)
    end)
  end
end

-- the lines that say what a player reserved, after `start`
local function theirs(sr, player, start, finish)
  local list = {}
  for _, r in ipairs(SoftRes.Of(sr, player)) do
    list[#list + 1] = link(r.id) .. (r.times > 1 and (" (" .. r.times .. "x)") or "")
  end
  if #list > 0 then
    return SoftRes.Lines("LOLA: " .. start .. "you reserved", list, finish)
  end
  local how = ""
  if not LootRolls.Locked() then
    how = sr.open and (" " .. SoftRes.HowTo(sr)) or sr.url and (" Reserve at " .. sr.url .. ".") or ""
  end
  return { "LOLA: " .. start .. "you have not reserved anything." .. how }
end

-- place(sr, player, text) -> the lines that answer "!sr" with something after it
local function place(sr, player, text)
  if LootRolls.Locked() then
    return theirs(sr, player, "soft reserves are locked: ")
  elseif not sr.open then
    return theirs(sr, player, "reserving by whisper is off: ")
  end
  local here = false
  for _, p in ipairs((Loot.Raid())) do
    here = here or p == player
  end
  local ids, max = SoftRes.Linked(text), sr.max
  if not here then
    return { "LOLA: only players in the raid can reserve." }
  elseif #ids == 0 then
    return { "LOLA: link the items after !sr (Shift-click them). Nothing changed." }
  elseif #ids > max then
    return { ("LOLA: %d %s at most, you linked %d. Nothing changed."):format(max, max == 1 and "item" or "items", #ids) }
  end
  for _, id in ipairs(ids) do
    if sr.hard[id] then
      return { ("LOLA: %s is hard reserved. Nothing changed."):format(link(id)) }
    end
  end
  SoftRes.Whisper(sr, player, ids, now())
  shareSoon()
  changed()
  local more = max - #ids
  local finish = more > 0 and ("You can reserve %d more: link them all in one whisper."):format(more)
    or "To change it, whisper !sr with the new items."
  return theirs(sr, player, "", finish)
end

local WHISPER = { ["!sr"] = true, ["!softres"] = true, ["!softreserve"] = true }
local PLUS = { ["!+1"] = true, ["!plusone"] = true, ["!po"] = true }

-- Whispered(text, sender) -> whether it was !sr: alone, the player is told what they reserved; with item links, those
-- are their reserves now
function LootRolls.Whispered(text, sender)
  if issecretvalue and (issecretvalue(text) or issecretvalue(sender)) then
    return false -- the game hides whispers in some fights
  end
  local word = type(text) == "string" and text:lower():match("^%s*(![%w+]+)")
  if word and PLUS[word] and LootRolls.Mode() == "rolls" and LootRolls.CanAdd() then
    local n = LootRolls.DB().plus[Comm.Name(sender)] or 0
    local answer = LootRolls.PlusOn() and ("LOLA: you have +%d."):format(n) or "LOLA: +1s are not used now."
    pcall(SendChatMessage, answer, "WHISPER", nil, sender)
    return true
  end
  local sr = LootRolls.DB().sr
  if not (word and WHISPER[word] and sr and sr.mine) then
    return false
  end
  local player = Comm.Name(sender)
  local after = text:match("^%s*![%w+]+(.*)$")
  reply(sender, after:find("%S") and place(sr, player, after) or theirs(sr, player, ""))
  return true
end

-- Remind(): who in the raid has not reserved, the page, and !sr, in raid chat, a message for each line
function LootRolls.Remind()
  local sr = LootRolls.DB().sr
  if not sr then
    return
  end
  for i, line in ipairs(SoftRes.Reminder(sr, (Loot.Raid()), LootRolls.Locked())) do
    C_Timer.After((i - 1) * 0.2, function()
      Loot.Say(line)
    end)
  end
  sr.reminded = now()
  changed()
end

-- PostPage(): the page to reserve on, in raid chat
function LootRolls.PostPage()
  local sr = LootRolls.DB().sr
  if sr and sr.url then
    Loot.Say("Reserve here: " .. sr.url)
  end
end

-- ------------------------------------------------------------------------------------------------- rolls

function LootRolls.Roll(key)
  for _, r in ipairs(LootRolls.DB().rolls) do
    if r.key == key then
      return r
    end
  end
end

-- Open(leeway?) -> the roll players are rolling for, if any; leeway: seconds past its close that still count
function LootRolls.Open(leeway)
  local best
  for _, r in ipairs(LootRolls.DB().rolls) do
    if not r.award and now() <= r.closes + (leeway or 0) and (not best or r.t > best.t) then
      best = r
    end
  end
  return best
end

-- Keys() -> { [held key] = true } the held items that have a roll (Loot.Held leaves them out)
function LootRolls.Keys()
  local out = {}
  for _, r in ipairs(LootRolls.DB().rolls) do
    out[r.key] = true
  end
  return out
end

local function reserversInRaid(id)
  relink()
  local sr = LootRolls.DB().sr
  local raid = {}
  for _, p in ipairs((Loot.Raid())) do
    raid[p:lower()] = true
  end
  local out = {}
  for _, p in ipairs(SoftRes.Who(sr, id)) do
    if raid[p:lower()] then
      out[#out + 1] = p
    end
  end
  return out
end

local counting = {} -- roll key -> its latest countdown: Roll again can end in the same second as the one before
local function countdown(r)
  local closes, secs, this = r.closes, math.min(5, LootRolls.DB().rollTime), {}
  counting[r.key] = this
  local function running()
    return counting[r.key] == this and r.closes == closes and not r.award
  end
  C_Timer.After(math.max(0, closes - now() - secs), function()
    if running() then
      Loot.Say(("Rolls for %s close in %d seconds."):format(link(r.id), secs))
      ns.Countdown.Start(secs, running)
    end
  end)
  C_Timer.After(math.max(0, closes - now()), function()
    if running() then
      local top = LootRolls.Order(r)[1]
      local who = top and not top.out and (" Highest: %s, %s."):format(top.player, Rolls.How(LootRolls.WinOf(r, top)))
        or " Nobody rolled."
      Loot.Say(("Rolls for %s are closed.%s"):format(link(r.id), who))
      changed()
    end
  end)
end

-- showRoll(v, from): the roll popup for a roll as it is sent (board "RollFor"); from yourself: your own roll, when you
-- hand out the loot (board "RollForOwn"), and then only for an item you can use -> whether it opened
local function showRoll(v, from)
  local me = Loot.Me()
  local own = from == me
  if not (ns.LootWindow and ns.LootWindow.RollFor) or (own and not Loot.Usable(tonumber(v.id))) then
    return false
  end
  if type(v.o) == "table" then
    local mine = false
    for _, p in ipairs(v.o) do
      mine = mine or p == me
    end
    if not mine then
      return false
    end
  end
  local reserves = type(v.r) == "table" and v.r or {}
  local reserved = false
  for _, p in ipairs(reserves) do
    reserved = reserved or p == me
  end
  ns.LootWindow.RollFor({
    key = v.k,
    id = tonumber(v.id),
    closes = now() + (tonumber(v.s) or 0),
    boss = v.b,
    reserved = reserved,
    others = #reserves > 0 and not reserved,
    tie = type(v.o) == "table",
    from = from,
    own = own,
  })
  return true
end

-- ownRoll(v): your own popup for the roll you started; a roll that is not for you ends the one before it
local function ownRoll(v)
  if not showRoll(v, Loot.Me()) then
    ns.LootWindow.RollForEnded()
  end
end

-- withReport(id, fn): the player's upgrade on an item they can use, once the game has loaded the item: fn(report), or
-- never when LOLA cannot score it
local function withReport(id, fn, tries)
  local report = id and Loot.Usable(id) and Loot.Report(id)
  if report then
    fn(report)
  elseif id and (tries or 0) < 3 then
    C_Timer.After(1, function()
      withReport(id, fn, (tries or 0) + 1)
    end)
  end
end

local function wire(r)
  local reserved = not r.open and r.reserved or nil -- open to everyone: the reserves no longer come first
  return { k = r.key, id = r.id, s = r.closes - now(), b = r.boss, r = reserved, o = r.only }
end

-- the raiders' LOLA shows the roll popup (board "RollFor"); only: the tied, in a roll-off
-- g: Gargul's window opens for those who run it (Game/Gargul.lua)
local function shareRoll(r)
  local g = ns.GargulBridge.Ready() or nil
  local v = wire(r)
  v.g = g
  Comm.Send("R", v, "RAID")
  withReport(r.id, function(report)
    Rolls.Report(r, Loot.Me(), report)
    changed()
  end)
  ownRoll(v) -- also with Gargul on here: LOLA does not open Gargul's window then, so there is only this one
  if g then
    ns.GargulBridge.Start(r)
  end
end

local function announce(r)
  local secs = r.closes - r.t
  local how = ("/roll for MS, /roll 99 for OS. %d seconds."):format(secs)
  local text
  if r.only then
    text = ("Tie for %s: %s: only you roll again, /roll. %d seconds."):format(
      link(r.id),
      table.concat(r.only, ", "),
      secs
    )
  elseif #r.reserved > 0 and not r.open then
    text = ("Roll for %s: soft reserved by %s: they roll first; if none of them do, everyone. %s"):format(
      link(r.id),
      table.concat(r.reserved, ", "),
      how
    )
  else
    text = ("Roll for %s: %s"):format(link(r.id), how)
  end
  Loot.Say(text, true)
  shareRoll(r)
end

Comm.On("R", function(v, sender)
  if sender == Loot.Me() or type(v) ~= "table" or not v.id then
    return
  end
  -- the loot master sees each roller's upgrade, however they roll: the popup, Gargul's window or /roll
  withReport(tonumber(v.id), function(report)
    Comm.Send("U", { k = v.k, r = report }, "WHISPER", sender)
  end)
  if v.g and ns.GargulBridge.Loaded() then
    return -- they run Gargul too, and its window is open: one is enough
  end
  showRoll(v, sender)
end)

Comm.On("U", function(v, sender)
  local r = type(v) == "table" and LootRolls.Roll(v.k)
  if not r then
    return
  end
  for _, p in ipairs((Loot.Raid())) do
    if p == sender then
      Rolls.Report(r, sender, v.r)
      changed()
      return
    end
  end
end)

local function passed(key, player)
  local r = LootRolls.Roll(key)
  if r and not r.award and LootRolls.Open(LEEWAY) == r then
    Rolls.Pass(r, player)
    changed()
  end
end

-- SendPass(key, to): the popup's Pass, told to the loot master; your own roll takes it at once
function LootRolls.SendPass(key, to)
  if to == Loot.Me() then
    passed(key, to)
  else
    Comm.Send("X", { k = key }, "WHISPER", to)
  end
end

Comm.On("X", function(v, sender)
  if type(v) == "table" then
    passed(v.k, sender)
  end
end)

-- a raid's first roll with +1s off, left so from an earlier one: the loot master is told once
local function remindPlus(t)
  local db = LootRolls.DB()
  if LootRolls.PlusOn() then
    return
  end
  for _, list in ipairs({ db.rolls, db.awards }) do
    for _, x in ipairs(list) do
      if t - x.t <= RAID_GAP then
        return
      end
    end
  end
  print("|cff4fb477LOLA|r: +1s are off. Turn on Use +1s, under the items on the Rolls tab, if this raid uses them.")
end

-- Start(key): a roll for a held item (key: Loot.Held's), or the same item again (its rolls start over)
function LootRolls.Start(key)
  local db = LootRolls.DB()
  local r = LootRolls.Roll(key)
  local t = now()
  if r and r.award then
    return
  end
  remindPlus(t)
  if r then
    if LootRolls.Open() == r then
      ns.Countdown.Stop() -- rolled again while the last one counted down
    end
    r.rolls, r.t, r.closes = {}, t, t + db.rollTime
    r.only, r.tieKind, r.first = nil, nil, nil
    r.reserved = reserversInRaid(r.id)
  else
    local held
    for _, h in ipairs(Loot.Held()) do
      if h.key == key then
        held = h
      end
    end
    if not held then
      return
    end
    r = Rolls.New(key, held.id, t, t + db.rollTime, reserversInRaid(held.id), held.boss)
    db.rolls[#db.rolls + 1] = r
  end
  announce(r)
  countdown(r)
  changed()
  return r
end

-- OpenToAll(key): a soft reserved item to MS and OS for everyone (the reservers do not want it)
function LootRolls.OpenToAll(key)
  local r = LootRolls.Roll(key)
  if not r or r.award or r.open then
    return
  end
  r.open = true
  Loot.Say(("%s is open to everyone now: /roll for MS, /roll 99 for OS."):format(link(r.id)))
  if LootRolls.Open() == r and not r.rolls[Loot.Me()] then
    ownRoll(wire(r))
  end
  changed()
end

-- RollOffTie(key): only the players tied at the top roll again
function LootRolls.RollOffTie(key)
  local db = LootRolls.DB()
  local r = LootRolls.Roll(key)
  if not r or r.award or LootRolls.Open() then
    return
  end
  local order = LootRolls.Order(r)
  local tied = Rolls.Tie(order)
  if not tied then
    return
  end
  local t = now()
  Rolls.RollOff(r, tied, order[1].kind, t, t + db.rollTime)
  announce(r)
  countdown(r)
  changed()
end

-- AddPlus(player, delta): a +1 changed by hand on the Awards tab
function LootRolls.AddPlus(player, delta)
  local plus = LootRolls.DB().plus
  plus[player] = math.max(0, (plus[player] or 0) + delta)
  if plus[player] == 0 then
    plus[player] = nil
  end
  changed()
end

-- PostLoot(boss, ids): the loot of a boss in raid chat, with who reserved each item (Settings, Loot)
function LootRolls.PostLoot(boss, ids)
  if LootRolls.Mode() ~= "rolls" or not ns.Settings.Get("lootPost") or not LootRolls.CanAdd() then
    return
  end
  local sr = LootRolls.DB().sr
  local parts = {}
  for _, id in ipairs(ids) do
    local who = SoftRes.Who(sr, id)
    parts[#parts + 1] = link(id) .. (#who > 0 and (" (SR " .. table.concat(who, ", ") .. ")") or "")
  end
  local line = ("Loot from %s: "):format(boss or "the boss")
  for i, part in ipairs(parts) do
    local add = (i > 1 and ", " or "") .. part
    if #line + #add > 240 then
      Loot.Say(line .. ",")
      line, add = "", part
    end
    line = line .. add
  end
  Loot.Say(line .. ".")
end

function LootRolls.CloseNow()
  local r = LootRolls.Open()
  if r then
    r.closes = now() - 1
    ns.GargulBridge.Stop()
    ns.LootWindow.RollForEnded(r.key)
    ns.Countdown.Stop()
    local top = LootRolls.Order(r)[1]
    Loot.Say(
      ("Rolls for %s are closed.%s"):format(
        link(r.id),
        top and not top.out and (" Highest: %s."):format(top.player) or " Nobody rolled."
      )
    )
    changed()
  end
end

function LootRolls.SetTime(secs)
  secs = tonumber(secs)
  if secs and secs >= 5 and secs <= 120 then
    LootRolls.DB().rollTime = math.floor(secs)
  end
end

local pattern
local function onSystem(text)
  if issecretvalue and issecretvalue(text) then
    return
  end
  pattern = pattern or Rolls.Pattern(_G.RANDOM_ROLL_RESULT)
  local player, v, lo, hi = Rolls.Parse(text, pattern)
  local r = player and LootRolls.Open(LEEWAY)
  if r then
    player = Comm.Name(player)
    for _, p in ipairs((Loot.Raid())) do -- the name as the raid gives it (a roll may give the first name only)
      if p == player or p:match("^(%S+)") == player then
        player = p
        break
      end
    end
    Rolls.Add(r, player, v, lo, hi, now())
    changed()
  end
end

-- Award(key, player): the item of a roll to a player; their roll decides how (a reserve, MS, OS), else it is given
-- SetDisenchanter(text): who gets the items nobody wants, to disenchant (the Disenchanter field)
function LootRolls.SetDisenchanter(text)
  LootRolls.DB().disenchanter = type(text) == "string" and text or ""
end

-- Disenchanter() -> the raid member named in the Disenchanter field, if they are in the raid
function LootRolls.Disenchanter()
  return Rolls.Disenchanter(LootRolls.DB().disenchanter, (Loot.Raid()))
end

-- a held item's roll, made without announcing it when it was never rolled for (given to the disenchanter)
local function rollFor(key)
  local r = LootRolls.Roll(key)
  if r then
    return r
  end
  for _, h in ipairs(Loot.Held()) do
    if h.key == key then
      local t = now()
      r = Rolls.New(key, h.id, t, t, {}, h.boss)
      table.insert(LootRolls.DB().rolls, r)
      return r
    end
  end
end

-- another copy of an item rolled for: one listed and not rolled for, if there is one, is what is given
local function another(r)
  local key
  for _, h in ipairs(Loot.Held()) do
    key = key or (h.id == r.id and h.key) or nil
  end
  local n = 2
  while not key do
    local try = (r.of or r.key) .. "+" .. n
    key, n = not LootRolls.Roll(try) and try or nil, n + 1
  end
  local new = Rolls.Another(r, key)
  new.closes = math.min(new.closes, now())
  table.insert(LootRolls.DB().rolls, new)
  return new
end

-- Award(key, player, how?): a roll's item to a player, its roll deciding how; how: "de" to the disenchanter,
-- "free" given by hand (Give to), the item rolled for or not. A roll that has its award: another copy of the item,
-- by the same rolls, with an award of its own
function LootRolls.Award(key, player, kind)
  local db = LootRolls.DB()
  local disenchant = kind == "de"
  local r = kind and rollFor(key) or LootRolls.Roll(key)
  if not r or not player then
    return
  end
  if r.award then
    r = another(r)
    key = r.key
  end
  local award = { p = player, how = kind or "free" }
  for _, row in ipairs(kind and {} or LootRolls.Order(r)) do
    if row.player == player then
      award = LootRolls.WinOf(r, row)
    end
  end
  local record = { t = now(), p = player, id = r.id, how = award.how, v = award.v, plus = award.plus, key = key }
  record.owed = award.how == "ms" and not award.plus or nil -- +1s are off: counted if they are turned on in this raid
  ns.GargulBridge.Award(record, r, LootRolls.Plus()) -- with the +1s they rolled with
  if award.plus then
    db.plus[player] = (db.plus[player] or 0) + 1
  end
  if LootRolls.Open() == r then
    ns.GargulBridge.Stop() -- awarded before its time was up
    ns.Countdown.Stop()
  end
  ns.LootWindow.RollForEnded(key)
  r.award = award
  r.closes = math.min(r.closes, now())
  LootRolls.Record(record)
  local how = Rolls.How(award)
  Loot.Tell(
    ("%s goes to %s: %s%s."):format(link(r.id), player, how, award.plus and (", now +" .. db.plus[player]) or "")
  )
  Loot.HandOver(
    player,
    disenchant and ("LOLA: %s is yours to disenchant."):format(link(r.id))
      or ("LOLA: %s is yours (%s)."):format(link(r.id), how),
    true,
    r.id
  )
  changed()
end

-- countPlus(a, player, delta): a +1 an award gave or gives, on the player's total; none for an award from before the
-- +1s were cleared
local function countPlus(a, player, delta)
  local db = LootRolls.DB()
  if a.t > (db.plusCleared or 0) then
    local n = math.max(0, (db.plus[player] or 0) + delta)
    db.plus[player] = n > 0 and n or nil
  end
end

-- the roll whose item the award gave, while it is still theirs
local function rollOf(a)
  local r = a.key and LootRolls.Roll(a.key)
  return r and r.award and r.award.p == a.p and r or nil
end

-- the main spec wins of this raid made while +1s were off (award.owed) get their +1 -> who, in the order they won
local function countOwed()
  local db = LootRolls.DB()
  local last, who = now(), {}
  for i = #db.awards, 1, -1 do
    local a = db.awards[i]
    if last - a.t > RAID_GAP or a.t <= (db.plusCleared or 0) then
      break
    end
    last = a.t
    if a.owed and not a.undone then
      a.owed, a.plus = nil, 1
      countPlus(a, a.p, 1)
      local r = rollOf(a)
      if r then
        r.award.plus = 1
      end
      table.insert(who, 1, a.p)
    end
  end
  return who
end

function LootRolls.SetPlusOn(on)
  LootRolls.DB().plusOff = not on or nil
  local who = on and countOwed() or {}
  if #who > 0 then
    print(
      "|cff4fb477LOLA|r: +1s are on. Main spec wins from earlier in this raid count too: " .. table.concat(who, ", ")
    )
  end
  changed()
end

-- Editable(award) -> whether an award can be corrected here: one from the rolls. The council's stands in its log
function LootRolls.Editable(a)
  return a ~= nil and not a.undone and not a.entry and not a.sid
end

-- edit(a, p, how, v, plus): the award as it should have been, in the report, the +1s and its roll
local function edit(a, p, how, v, plus)
  local r = rollOf(a)
  if a.plus then
    countPlus(a, a.p, -1)
  end
  if plus then
    countPlus(a, p, 1)
  end
  local moved = p ~= a.p
  local told = moved or how ~= a.how -- the +1 alone is not in Gargul's history
  local traded = r and r.award.traded and not moved or nil
  if moved then
    for _, g in ipairs(LootRolls.DB().give or {}) do -- still on the boss, for the wrong player
      if g.id == a.id and g.p == a.p then
        g.p = p
        break
      end
    end
  end
  a.p, a.how, a.v, a.plus = p, how, v, plus
  a.owed = how == "ms" and not LootRolls.PlusOn() and not plus or nil
  if r then
    r.award = { p = p, how = how, v = v, plus = plus, traded = traded }
  end
  if told then
    ns.GargulBridge.Edited(a, r)
  end
end

local function corrected(a)
  Loot.Tell(("Corrected: %s goes to %s: %s%s."):format(link(a.id), a.p, Rolls.How(a), a.plus and ", +1" or ""))
  changed()
end

-- SetRecipient(award, player): the item went to someone else. To disenchant stays that; else their roll decides how
function LootRolls.SetRecipient(a, player)
  if not LootRolls.Editable(a) or not player or player == a.p then
    return
  end
  local new = { how = a.how == "de" and "de" or "free" }
  local r = a.key and LootRolls.Roll(a.key)
  if r and new.how ~= "de" then
    for _, row in ipairs(LootRolls.Order(r)) do
      if row.player == player then
        new = LootRolls.WinOf(r, row)
      end
    end
  end
  edit(a, player, new.how, new.v, new.plus)
  corrected(a)
end

-- SetHow(award, how): "ms" (with its +1) | "os" | "sr" | "free" | "de"
function LootRolls.SetHow(a, how)
  if LootRolls.Editable(a) and a.how ~= how then
    edit(a, a.p, how, a.v, how == "ms" and LootRolls.PlusOn() and 1 or nil)
    corrected(a)
  end
end

-- TogglePlus(award): whether this award counts as a +1
function LootRolls.TogglePlus(a)
  if LootRolls.Editable(a) then
    edit(a, a.p, a.how, a.v, not a.plus and 1 or nil)
    a.owed = nil -- set by hand: it stays so
    changed()
  end
end

-- Recipients(award) -> { { p, roll? } } who could have it: those who rolled, in order, then the raid and the
-- players of the awards and +1s around it (the raid may be over)
function LootRolls.Recipients(a)
  local db, out, seen = LootRolls.DB(), {}, {}
  local r = a.key and LootRolls.Roll(a.key)
  for _, row in ipairs(r and LootRolls.Order(r) or {}) do
    seen[row.player] = true
    out[#out + 1] = {
      p = row.player,
      roll = row.kind == "pass" and "passed" or ((row.kind == "ms" and "MS " or "OS ") .. row.v),
    }
  end
  local rest = {}
  local function add(p)
    if p and not seen[p] then
      seen[p] = true
      rest[#rest + 1] = p
    end
  end
  for _, p in ipairs((Loot.Raid())) do
    add(p)
  end
  for _, other in ipairs(db.awards) do
    if math.abs(other.t - a.t) < 12 * 3600 then
      add(other.p)
    end
  end
  for p in pairs(db.plus) do
    add(p)
  end
  table.sort(rest)
  for _, p in ipairs(rest) do
    out[#out + 1] = { p = p }
  end
  return out
end

-- Returned(player, id, said): a player traded a won item back: it is no longer theirs, and the loot window opens on
-- its rolls, for the loot master to pick who gets it. said: the trade itself was said in chat. -> whether it was one
function LootRolls.Returned(player, id, said)
  for _, a in ipairs(LootRolls.Awards(1)) do
    if a.p == player and a.id == id and LootRolls.Editable(a) and rollOf(a) then
      LootRolls.TakeBack(a, said)
      print(("|cff4fb477LOLA|r %s is back from %s: pick who gets it on the Rolls tab."):format(link(id), player))
      if LootRolls.Mode() == "rolls" and not InCombatLockdown() then
        ns.LootWindow.Added(a.key)
      end
      return true
    end
  end
  return false
end

-- TakeBack(award, quiet?): an award from the Awards tab; a roll's item can be rolled for or given again
function LootRolls.TakeBack(a, quiet)
  if not a or a.undone then
    return
  end
  if a.entry then
    Loot.Undo(a.entry) -- the council's: the log takes it back (and says so, LootRolls.Undone)
    return
  end
  if a.sid then
    Loot.TakeBackDE(a) -- the council's, to disenchant: offered again
    return
  end
  a.undone = true
  ns.GargulBridge.Undone(a)
  if a.plus then
    countPlus(a, a.p, -1)
  end
  local r = rollOf(a)
  if r then
    -- the rolls stay: the one taken back drops to the bottom, so the next in line can be given it
    r.award = nil
    r.back = r.back or {}
    r.back[a.p] = true
  end
  if not quiet then
    Loot.Tell(("Taken back: %s from %s."):format(link(a.id), a.p))
  end
  changed()
end

-- Traded(it): an awarded item that went in a trade (Game/Loot.lua): said in chat, when Game/Trades.lua did not
function LootRolls.Traded(it)
  Loot.Tell(("Traded %s to %s."):format(link(it.id), it.award.p))
end

-- ------------------------------------------------------------------------------------------------- Alt-click

-- CanAdd() -> whether the player hands out loot: leads the raid, assists, is the loot master or on the council
function LootRolls.CanAdd()
  if not IsInGroup() then
    return false
  end
  if UnitIsGroupLeader("player") or UnitIsGroupAssistant("player") or Loot.IsCouncil() then
    return true
  end
  local ok, method, partyID = pcall(function()
    if C_PartyInfo and C_PartyInfo.GetLootMethod then
      return C_PartyInfo.GetLootMethod()
    end
    return GetLootMethod and GetLootMethod()
  end)
  return ok and (method == "master" or method == 2) and partyID == 0
end

local lastAlt, lastAltAt
local function onModifiedClick(itemLink)
  if not (IsAltKeyDown() and not IsShiftKeyDown() and not IsControlKeyDown()) then
    return
  end
  if type(itemLink) ~= "string" or not itemLink:find("item:", 1, true) then
    return
  end
  if not ns.Settings.Get("lootAltClick") or not LootRolls.CanAdd() then
    return
  end
  if lastAlt == itemLink and GetTime() - (lastAltAt or 0) < 0.3 then
    return
  end
  lastAlt, lastAltAt = itemLink, GetTime()
  local key = Loot.AddHeld(itemLink)
  if key and ns.LootWindow and ns.LootWindow.Added then
    ns.LootWindow.Added(key) -- the loot window opens with it picked
  end
end

-- ------------------------------------------------------------------------------------------------- events

local frame = CreateFrame("Frame")
local rosterAt, relinking = 0, false
frame:SetScript("OnEvent", function(_, event, ...)
  if event == "CHAT_MSG_SYSTEM" then
    onSystem(...)
  elseif event == "GROUP_ROSTER_UPDATE" then
    if not relinking then
      relinking = true
      C_Timer.After(2, function()
        relinking = false
        relink()
        changed()
      end)
    end
    -- someone joined: the soft reserves again, at most once in 20 seconds
    if GetTime() - rosterAt > 20 and GetTime() - lastShared > 20 then
      rosterAt = GetTime()
      C_Timer.After(5, share)
    end
  end
end)

function LootRolls.Install()
  LootRolls.DB()
  frame:RegisterEvent("CHAT_MSG_SYSTEM")
  frame:RegisterEvent("GROUP_ROSTER_UPDATE")
  if type(_G.HandleModifiedItemClick) == "function" then
    hooksecurefunc("HandleModifiedItemClick", onModifiedClick)
  end
end
