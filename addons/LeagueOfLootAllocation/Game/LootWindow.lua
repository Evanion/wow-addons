-- The loot windows (boards "Want", "Council", "Prices", "Log", "Rolls", "Soft reserves", "Awards"): the raiders'
-- Want or Pass, the officers' council with its prices and log, and loot by rolls (Game/Rolls.lua). The states are
-- built here from Game/Loot.lua; the trees come from Core/UI/Screens/Loot*.lua.
local _, ns = ...

local Kit, Layout, LootUI, Loot = ns.Kit, ns.Layout, ns.LootUI, ns.Loot

local LootWindow = { tab = "council", logOffset = 0, standOffset = 0, reports = {} }
ns.LootWindow = LootWindow

local MAX_LOG, MAX_STAND = 12, 12

local function now()
  return GetServerTime and GetServerTime() or time()
end

local function classColor(class)
  local c = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
  return c and { c.r, c.g, c.b, 1 } or "text"
end

local function slotName(id)
  local equipLoc = C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(id))
  local name = equipLoc and _G[equipLoc]
  return type(name) == "string" and name ~= "" and name or "Item"
end

local function itemText(id)
  return ns.ItemInfo.Text(id)
end

-- ------------------------------------------------------------------------------------------------------ frames

local function makeFrame(name, w, h, handlers, portrait)
  local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
  f:SetSize(w, h)
  f:SetPoint("CENTER")
  f:SetFrameStrata("HIGH")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  Kit.Window(f, portrait)
  f:Hide()
  if UISpecialFrames then
    table.insert(UISpecialFrames, name)
  end
  local root = CreateFrame("Frame", nil, f)
  root:SetPoint("TOPLEFT", 1, -1)
  root:SetPoint("BOTTOMRIGHT", -1, 1)
  local ctx = Layout.Context(handlers, { window = f })
  return f, Layout.Renderer(root, ctx)
end

-- ------------------------------------------------------------------------------------------------------ Want

local want = {}
LootWindow.wantHandlers = want

local function clock(seconds)
  seconds = math.max(0, math.floor(seconds))
  return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- WantState(s) -> the Want window's state for a session, or nil when it has nothing the player can use
function LootWindow.WantState(s)
  local rows, open = {}, 0
  for n, it in ipairs(s.items) do
    if Loot.Usable(it.id) then
      local ans = it.answers[Loot.Me()]
      local cache = LootWindow.reports
      if cache[it.id] == nil then
        cache[it.id] = Loot.Report(it.id) or false
      end
      local report = cache[it.id] or nil
      local sub = { it.boss or "?", slotName(it.id) }
      sub[#sub + 1] = "replaces " .. (report and report.r and itemText(report.r) or "nothing")
      rows[#rows + 1] = {
        n = n,
        id = it.id,
        gp = it.gp,
        up = report and report.d,
        sub = table.concat(sub, " \194\183 "),
        answer = it.award and (it.award.p == Loot.Me() and "want" or "pass") or (ans and ans.a),
      }
      if not ans and not it.award then
        open = open + 1
      end
    end
  end
  if #rows == 0 then
    return nil
  end
  local zone = GetRealZoneText and GetRealZoneText() or ""
  local st = ns.Ledger.Of(Loot.Standings(), Loot.Me(), Loot.DB().prices.base)
  local left = s.closes - now()
  return {
    header = ("End of raid \194\183 %s \194\183 %d items, %d for you to answer"):format(zone, #rows, open),
    closes = left > 0 and clock(left) or nil,
    rows = rows,
    foot = ("Your priority %s (%d EP / %d GP). You pay an item's GP only if an officer gives it to you."):format(
      Kit.Color("text", ("%.2f"):format(st.pr)),
      st.ep,
      st.gp
    ),
  }
end

function LootWindow.RenderWant()
  local f = LootWindow.wantFrame
  local s = LootWindow.wantSession and Loot.Session(LootWindow.wantSession)
  if not (f and f:IsShown() and s) then
    return
  end
  local state = LootWindow.WantState(s)
  if not state then
    f:Hide()
    return
  end
  f:SetHeight(LootUI.WantHeight(#state.rows))
  LootWindow.wantRenderer:Render(LootUI.Want(state))
end

-- Offered(s): a new offer: the Want window opens when it lists something the player can use
function LootWindow.Offered(s)
  if not LootWindow.wantFrame then
    LootWindow.wantFrame, LootWindow.wantRenderer = makeFrame("LOLALootWant", LootUI.WANT_W, 300, want)
    LootWindow.wantFrame:SetPoint("CENTER", 0, 120)
    LootWindow.wantFrame:SetScript("OnUpdate", function(self, elapsed)
      self.tick = (self.tick or 0) + elapsed
      if self.tick > 1 then
        self.tick = 0
        LootWindow.RenderWant() -- the clock
      end
    end)
  end
  LootWindow.wantSession, LootWindow.reports = s.id, {}
  if LootWindow.WantState(s) then
    LootWindow.wantFrame:Show()
    LootWindow.RenderWant()
  else
    print(("|cff4fb477LOLA|r %s offers %d items; none of them is one you can use."):format(s.owner, #s.items))
  end
end

function want.close()
  LootWindow.wantFrame:Hide()
end

function want.moved() end

function want.want(n)
  Loot.Answer(LootWindow.wantSession, n, "want")
end

function want.pass(n)
  Loot.Answer(LootWindow.wantSession, n, "pass")
end

function want.wantChange(n)
  local s = Loot.Session(LootWindow.wantSession)
  if s and s.items[n] and not s.items[n].award then
    s.items[n].answers[Loot.Me()] = nil
    LootWindow.RenderWant()
  end
end

-- ------------------------------------------------------------------------------------------------------ Council

local council = {}
LootWindow.councilHandlers = council

-- ------------------------------------------------------------------------------------------------- loot by rolls

LootWindow.srOffset, LootWindow.awardOffset, LootWindow.range = 0, 0, "tonight"
LootWindow.srRaidOffset, LootWindow.plusOffset = 0, 0
LootWindow.itemView = { offset = 0 } -- the items to hand out: where the list is scrolled to (LootParts.InView)
local MAX_SR, MAX_SR_PASTE = 14, 9 -- the lists' rows; fewer under the paste box, one less with the lock's line
LootWindow.playerView = { offset = 0 } -- the picked item's players: where that table is scrolled to, and for which item
local MAX_PLAYERS = 13 -- rows over the award bar; no more without the bar, or picking a player would move the rows

-- inView(list, offset, max) -> the rows that show, offset kept inside the list
local function inView(list, offset, max)
  offset = math.max(0, math.min(offset, #list - max))
  local out = {}
  for i = offset + 1, math.min(#list, offset + max) do
    out[#out + 1] = list[i]
  end
  return out, offset
end

-- playersInView(rows) -> those that show, and what the item's line says of the rest; another item starts at the top
local function playersInView(rows)
  local view = LootWindow.playerView
  if view.key ~= LootWindow.picked then
    view.key, view.offset = LootWindow.picked, 0
  end
  local shown
  shown, view.offset = inView(rows, view.offset, MAX_PLAYERS)
  local note = #shown < #rows and ("%d-%d shown: scroll"):format(view.offset + 1, view.offset + #shown) or nil
  return shown, note
end
local RANGE_DAYS = { tonight = 0.5, week = 7 }

-- damageText(dps) -> "~7 dps", or nil when the report has none: healers, tanks, no upgrade, an older LOLA
local function damageText(dps)
  if type(dps) ~= "number" or dps <= 0 then
    return nil
  end
  return dps < 1 and "<1 dps" or ("~%d dps"):format(math.floor(dps + 0.5))
end

-- upgradeText(report) -> "+62", "-12" or a dash, and its colour
local function upgradeText(r)
  return r and (r.d > 0 and ("+" .. r.d) or tostring(r.d)) or "\226\128\148", r and r.d > 0 and "up" or "dim"
end

-- reportCells(player, report, picks) -> a raider's upgrade report as the council's and the rolls' tables show it:
-- { spec, upgrade, upgradeColor, damage?, replaces? }; picks: the officers' raid spec picks
local function reportCells(player, r, picks)
  local class = Loot.ClassOf(player)
  local spec = "\226\128\148"
  if picks[player] and picks[player].tree then
    spec = ns.Specs.TreeName(class, picks[player].tree) .. Kit.Color("dim", " \194\183 officers")
  elseif r and r.tr then
    spec = ns.Specs.TreeName(class, r.tr)
      .. (r.k and Kit.Color("dim", (" %d of %d"):format(r.k, r.of or r.k)) or Kit.Color("dim", " talents now"))
  end
  local upgrade, color = upgradeText(r)
  return { spec = spec, upgrade = upgrade, upgradeColor = color, damage = r and damageText(r.dp), replaces = r and r.r }
end

-- ----------------------------------------------------------------------------------------------------- RollFor

-- the raiders' roll popup (board "RollFor"): the loot master started a roll; the buttons roll for them. The loot
-- master's own (board "RollForOwn") stands in the same place, and goes when they roll
local rollFor = {}
LootWindow.rollForHandlers = rollFor

-- itemRoles(id) -> who the item is for (Core/Roles.lua), or nil: not loaded yet, or nothing on it says
local roles, roleScales = {}, nil
local function itemRoles(id)
  if roles[id] == nil and LOLA_Data then
    local _, link = C_Item.GetItemInfo(id)
    local item = ns.State.Item(id) or (link and ns.State.Item(id, link))
    if not item then
      return nil
    end
    if not roleScales then
      roleScales = {}
      for spec in pairs(ns.Roles.SPECS) do
        roleScales[spec] = ns.LootScales.For(spec, nil, LOLA_Data)
      end
    end
    roles[id] = ns.Roles.OfItem(item, roleScales) or false
  end
  return roles[id] or nil
end

-- raiderRole(player, id, report?, pick?) -> their role by raid spec, else by class, and whether the item is for it
local function raiderRole(player, id, report, pick)
  local tree = pick and pick.tree or report and report.tr
  local spec = pick and pick.spec or (not (pick and pick.tree) and report and report.s) or nil
  return ns.Roles.Of(itemRoles(id), Loot.ClassOf(player), tree, spec)
end

local FITS_COLOR = { yes = "up", no = "down" }

local function rollForState(r)
  local left = r.closes - now()
  local f = {
    id = r.id,
    sub = slotName(r.id)
      .. (r.boss and (" \194\183 " .. r.boss) or "")
      .. (r.gargul and (" \194\183 from " .. r.from .. ", with Gargul") or ""),
    buttons = r.buttons,
    left = clock(left),
    share = r.secs > 0 and math.max(0, left) / r.secs or 0,
    tie = r.tie,
    off = left < -1,
    rolled = r.rolled,
  }
  local item = itemRoles(r.id)
  if item then
    local rs = Loot.SpecNow()
    local _, fits = raiderRole(Loot.Me(), r.id, { s = rs.spec, tr = rs.tree })
    f.sub = Kit.Color(FITS_COLOR[fits] or "text", ns.Roles.Text(item)) .. " \194\183 " .. f.sub
  end
  -- your own upgrade, looked up once the game has loaded the item (three seconds at most)
  if not r.report and (r.tries or 0) < 12 then
    r.tries = (r.tries or 0) + 1
    r.report = Loot.Usable(r.id) and Loot.Report(r.id) or nil
  end
  if r.report then
    local up, color = upgradeText(r.report)
    local dps = damageText(r.report.dp)
    f.upgrade = ("Your upgrade: %s%s as %s"):format(
      Kit.Color(color, up),
      dps and (" \194\183 " .. Kit.Color("text", dps)) or "",
      ns.Specs.TreeName(Loot.ClassOf(Loot.Me()), r.report.tr)
    )
  end
  if r.tie then
    f.note, f.noteColor = "You tied: only you roll again.", "accent"
  elseif r.reserved then
    f.note, f.noteColor = "You reserved it: the reserves roll first.", "accent"
  elseif r.others then
    f.note = "Soft reserved: the reserves roll first; if none do, everyone."
  elseif r.bonus then
    f.note = "Your bonus roll is not known here: ask the loot master."
  else
    f.note = r.note
  end
  return f
end

function LootWindow.RenderRollFor()
  local r = LootWindow.rollFor
  if not r then
    return
  end
  if now() > r.closes + 3 then
    LootWindow.rollForFrame:Hide()
    return
  end
  local f = rollForState(r)
  LootWindow.rollForFrame:SetHeight(LootUI.RollForHeight(r.buttons, f.upgrade ~= nil))
  LootWindow.rollForRenderer:Render(LootUI.RollFor(f))
end

-- RollFor(r): a roll started (Game/Rolls.lua): r = { key, id, closes, boss, reserved, others, tie, from, own };
-- one from Gargul (Game/Gargul.lua): { id, closes, from, note, bonus, buttons = { { label, lo, hi } }, gargul = true }
function LootWindow.RollFor(r)
  if not LootWindow.rollForFrame then
    LootWindow.rollForFrame, LootWindow.rollForRenderer =
      makeFrame("LOLARollFor", LootUI.ROLLFOR_W, LootUI.ROLLFOR_H, rollFor)
    LootWindow.rollForFrame:ClearAllPoints()
    LootWindow.rollForFrame:SetPoint("CENTER", 0, 160) -- once: dragged elsewhere, it stays there
    LootWindow.rollForFrame:SetFrameStrata("DIALOG") -- above the loot window, for who hands out the loot
    LootWindow.rollForFrame:SetScript("OnUpdate", function(self, elapsed)
      self.tick = (self.tick or 0) + elapsed
      if self.tick > 0.25 then
        self.tick = 0
        LootWindow.RenderRollFor() -- the clock and its bar
      end
    end)
  end
  r.secs = math.max(1, r.closes - now())
  LootWindow.rollFor = r
  LootWindow.rollForFrame:Show()
  LootWindow.RenderRollFor()
end

-- RollForStopped(from): the Gargul roll of this loot master closed before its time
function LootWindow.RollForStopped(from)
  local r = LootWindow.rollFor
  if r and r.gargul and r.from == from and r.closes > now() then
    r.closes = now() - 2
    LootWindow.RenderRollFor()
  end
end

-- RollForEnded(key?): your own roll is closed, awarded or followed by one that is not for you: its popup goes
function LootWindow.RollForEnded(key)
  local r = LootWindow.rollFor
  if r and r.own and (not key or r.key == key) then
    LootWindow.rollForFrame:Hide()
  end
end

function rollFor.close()
  LootWindow.rollForFrame:Hide()
end

function rollFor.moved() end

local function rolled(text)
  LootWindow.rollFor.rolled = text
  if LootWindow.rollFor.own then -- the loot window shows your roll
    LootWindow.rollForFrame:Hide()
    return
  end
  LootWindow.RenderRollFor()
end

function rollFor.rollMS()
  RandomRoll(1, ns.Rolls.MS)
  rolled("You rolled for main spec.")
end

function rollFor.rollOS()
  RandomRoll(1, ns.Rolls.OS)
  rolled("You rolled for off spec.")
end

-- one of Gargul's buttons: the roll it stands for
function rollFor.rollAs(i)
  local b = LootWindow.rollFor.buttons[i]
  RandomRoll(b.lo, b.hi)
  rolled(("You rolled %s."):format(b.label))
end

function rollFor.rollPass()
  local r = LootWindow.rollFor
  if not r.gargul then -- Gargul's loot master is not told of a pass
    ns.LootRolls.SendPass(r.key, r.from)
  end
  rolled("You passed.")
end

local function nameColor(name)
  return classColor(Loot.ClassOf(name))
end

local function srNames(sr, id)
  local who = ns.SoftRes.Who(sr, id)
  return #who > 0 and table.concat(who, ", ") or nil
end

-- the Disenchanter menu: the raid's members in their class colours, the one picked first if they have left
local function deState(db)
  local picked = db.disenchanter
  local names, inRaid = {}, false
  for _, p in ipairs((Loot.Raid())) do
    names[#names + 1] = p
    inRaid = inRaid or p == picked
  end
  table.sort(names)
  local options = { { key = "", label = Kit.Color("dim", "Nobody") } }
  if picked ~= "" and not inRaid then
    options[#options + 1] = { key = picked, label = Kit.Color("dim", picked), note = "not in the raid" }
  end
  for _, p in ipairs(names) do
    options[#options + 1] = { key = p, label = Kit.Color(nameColor(p), p) }
  end
  local label = picked == "" and Kit.Color("dim", "Pick a player")
    or Kit.Color(inRaid and nameColor(picked) or "dim", picked)
  return { label = label, options = options, selected = picked }
end

local function rollsState(db)
  local LR, Rolls = ns.LootRolls, ns.Rolls
  local sr = db.sr
  local r = { time = LootWindow.rollTimeText or tostring(db.rollTime), de = deState(db), plusOn = LR.PlusOn() }
  local groups, byBoss = {}, {}
  local function group(boss)
    if not byBoss[boss] then
      byBoss[boss] = { boss = boss, items = {} }
      groups[#groups + 1] = byBoss[boss]
    end
    return byBoss[boss]
  end
  local list = {}
  for _, ro in ipairs(db.rolls) do
    if now() - ro.t < 12 * 3600 or ro.key == LootWindow.picked then -- an older one: opened from the Awards tab
      list[#list + 1] = ro
    end
  end
  table.sort(list, function(a, b)
    if a.t ~= b.t then
      return a.t < b.t
    end
    return a.key < b.key -- copies of an item, rolled for once
  end)
  local count, picked = 0, nil
  for _, ro in ipairs(list) do
    local n = 0
    for _ in pairs(ro.rolls) do
      n = n + 1
    end
    local sub
    if ro.award then
      sub = Kit.Color(
        "text",
        ro.award.p .. " \194\183 " .. Rolls.How(ro.award) .. (ro.award.traded and " \194\183 traded" or "")
      )
    elseif now() <= ro.closes then
      sub = ("Rolling \194\183 %s left \194\183 %d rolled"):format(Kit.Color("text", clock(ro.closes - now())), n)
    elseif ro.back and next(ro.back) then
      local who = {}
      for p in pairs(ro.back) do
        who[#who + 1] = p
      end
      table.sort(who)
      sub = ("Taken back from %s \194\183 %d rolled"):format(table.concat(who, ", "), n)
    else
      sub = ("Rolls closed \194\183 %d rolled"):format(n)
    end
    table.insert(
      group(ro.boss or "?").items,
      { key = ro.key, id = ro.id, sub = sub, picked = LootWindow.picked == ro.key }
    )
    count = count + 1
    if LootWindow.picked == ro.key then
      picked = ro
    end
  end
  local held, pickedHeld = Loot.Held(), nil
  for _, h in ipairs(held) do
    local who = srNames(sr, h.id)
    table.insert(group(h.boss or "?").items, {
      key = h.key,
      id = h.id,
      sub = (h.corpse and "On the boss \194\183 not rolled yet" or "Not rolled yet")
        .. (who and (" \194\183 SR: " .. who) or ""),
      picked = LootWindow.picked == h.key,
    })
    count = count + 1
    if LootWindow.picked == h.key then
      pickedHeld = h
    end
  end
  r.left = {
    title = ("To hand out \194\183 %d items"):format(count),
    groups = groups,
    view = LootWindow.itemView,
    wheel = "itemScroll",
  }
  local open = LR.Open()
  r.again = picked ~= nil -- rolled before: the one button rolls it again
  r.startOff = not (pickedHeld or (picked and not picked.award)) or open ~= nil
  r.deOff = true -- until an item is picked
  r.startTip = open and "One roll at a time: close this one first." or nil
  r.closeOff = open == nil
  if open then
    r.closes = clock(open.closes - now())
    r.closesShare = (open.closes - now()) / math.max(1, open.closes - open.t)
  end
  local id = (picked and picked.id) or (pickedHeld and pickedHeld.id)
  if not id then
    r.empty = count > 0 and "Pick an item on the left, then Roll: everyone sees it in a raid warning."
      or "No loot yet. LOLA lists the epics you loot from bosses in a raid; Alt-click any item in your bags to add it."
    return r
  end
  local itemFor = itemRoles(id)
  r.role = itemFor and ns.Roles.Text(itemFor)
  local hard = sr and sr.hard[id]
  local reservers = picked and picked.reserved or (sr and ns.SoftRes.Who(sr, id)) or {}
  local parts = { slotName(id) }
  if hard then
    parts[#parts + 1] = "hard reserved" .. (hard["for"] and (" for " .. hard["for"]) or "")
  elseif #reservers > 0 and picked and picked.open then
    parts[#parts + 1] = "soft reserved, open to everyone"
  elseif #reservers > 0 then
    parts[#parts + 1] = ("soft reserved by %d: they roll first"):format(#reservers)
  end
  r.rows = {}
  if picked then
    local order = LR.Order(picked)
    local got, given = LR.Got(picked)
    local tied = not picked.award and Rolls.Tie(order)
    local isTied = {}
    for _, p in ipairs(tied or {}) do
      isTied[p] = true
    end
    parts[#parts + 1] = ("%d rolled"):format(#order)
    local NOTE = {
      ["taken back"] = "taken back",
      ["not reserved"] = "not reserved",
      ["not in the tie"] = "not in the tie",
      passed = "",
    }
    local picks = ns.Ledger.SpecPicks(db.log.entries)
    for i, row in ipairs(order) do
      local report = picked.reports and picked.reports[row.player]
      local cells = reportCells(row.player, report, picks)
      local role, fits = raiderRole(row.player, id, report, picks[row.player])
      r.rows[i] = {
        role = role,
        fits = fits,
        -- the roll in red: main spec, by the raid spec; off spec, only when no spec of the class is for the item
        wrong = fits == "no"
          and (row.kind == "ms" or row.kind == "os" and not ns.Roles.CanBe(itemFor, Loot.ClassOf(row.player))),
        spec = cells.spec,
        upgrade = cells.upgrade,
        upgradeColor = cells.upgradeColor,
        damage = cells.damage,
        replaces = cells.replaces,
        report = report,
        checked = report and (report.kg and "kill gear" or "their LOLA") or "no report",
        checkedColor = report and report.kg and "text" or "dim",
        player = row.player,
        color = nameColor(row.player),
        sr = row.sr,
        roll = row.kind == "pass" and "Passed" or ((row.kind == "ms" and "MS " or "OS ") .. row.v),
        plus = row.plus,
        note = row.out and NOTE[row.out] or (row.again and "rolled twice") or (isTied[row.player] and "tie") or nil,
        dim = row.out ~= nil,
        picked = LootWindow.roller == row.player,
      }
      if LootWindow.roller == row.player then
        local award = LR.WinOf(picked, row)
        r.confirm = {
          id = id,
          text = (" to %s? %s"):format(
            Kit.Color(nameColor(row.player), row.player),
            Kit.Color(
              "dim",
              Rolls.How(award)
                .. (
                  award.plus and (" \194\183 +1 becomes " .. (row.plus + 1))
                  or (LR.PlusOn() and " \194\183 adds no +1" or "")
                )
            )
          ),
        }
      end
    end
    for _, row in ipairs(r.rows) do
      if got[row.player] then
        row.note = "got one"
      end
    end
    if picked.award then
      parts = { slotName(id), ("given to %s: %s"):format(picked.award.p, Rolls.How(picked.award)) }
      if given > 1 then
        parts[#parts + 1] = ("%d given from these rolls"):format(given)
      end
      local left = Loot.Copies(id)
      if left > 0 then
        parts[#parts + 1] = Kit.Color("text", ("%d more: click who gets it"):format(left))
      end
    end
    -- a tie, once the roll is over: pick one, or only the tied roll again
    if tied and not (open and open.key == picked.key) and not LootWindow.roller then
      local names = {}
      for k, p in ipairs(tied) do
        names[k] = Kit.Color(nameColor(p), p)
      end
      local top = order[1]
      r.tie = {
        text = ("%s tie at %s %d%s."):format(
          #names == 2 and (names[1] .. " and " .. names[2]) or table.concat(names, ", "),
          top.kind == "ms" and "MS" or "OS",
          top.v,
          LR.PlusOn() and (top.plus == 0 and ", with no +1s" or (", with +" .. top.plus)) or ""
        ),
      }
    end
    r.openOff = (picked.award or picked.open or #(picked.reserved or {}) == 0) and true or false
    r.openTip = "The reservers don't want it: MS and OS for everyone."
  else
    parts[#parts + 1] = "not rolled yet"
    r.none = "Roll starts it: a raid warning says how to roll."
  end
  -- the disenchanter: for what nobody wants, once its roll is over
  local de = LR.Disenchanter()
  local rolling = open and open.key == LootWindow.picked
  r.deOff = (rolling or not de) and true or false
  r.deTip = rolling and "Wait for the roll to close."
    or (not de and (db.disenchanter == "" and "Pick the disenchanter for raid loot first." or ("%s is not in the raid."):format(
      db.disenchanter
    )))
    or nil
  -- Give to: anyone in the raid, or who rolled and has left it, by hand
  r.give = { options = {} }
  local raid = { unpack((Loot.Raid())) }
  local here = {}
  for _, p in ipairs(raid) do
    here[p] = true
  end
  for p in pairs(picked and picked.rolls or {}) do
    if not here[p] then
      raid[#raid + 1] = p
    end
  end
  table.sort(raid)
  for _, p in ipairs(raid) do
    r.give.options[#r.give.options + 1] = { key = p, label = Kit.Color(nameColor(p), p) }
  end
  r.giveOff = rolling or #raid == 0
  if LootWindow.giveTo and not r.giveOff then
    r.confirm = {
      id = id,
      text = (" to %s? %s"):format(
        Kit.Color(nameColor(LootWindow.giveTo), LootWindow.giveTo),
        Kit.Color("dim", "Given by hand \194\183 adds no +1")
      ),
    }
  end
  if LootWindow.disenchant and not r.deOff then
    r.confirm = {
      id = id,
      text = (" to %s to disenchant? %s"):format(
        Kit.Color(nameColor(de), de),
        Kit.Color("dim", "Disenchant \194\183 adds no +1")
      ),
    }
  end
  if r.confirm and picked and picked.award then
    r.confirm.lead = "Give another"
  end
  if r.rows then
    r.rows, parts[#parts + 1] = playersInView(r.rows)
  end
  r.sel = { id = id, info = table.concat(parts, " \194\183 ") }
  return r
end

local function srMax()
  local sr = ns.LootRolls.SR()
  return (LootWindow.srPaste and MAX_SR_PASTE or MAX_SR) - (sr and sr.mine and 1 or 0)
end

-- the rows of a list that show, at most max: from an offset, kept inside the list
-- the raid's side: those without a reserve first, then the rest, then who reserved and is not here
local function srRaid(s, db)
  local sr = db.sr
  local names = IsInGroup() and (Loot.Raid()) or {}
  local raid, away = ns.SoftRes.Raid(sr, names, db.plus)
  local all = {}
  local function add(r, color)
    r.label = Kit.Color(color, r.name)
    local typed = sr.typed and sr.typed[r.name]
    if typed then
      r.label = r.label .. Kit.Color("dim", " (typed " .. typed .. ")")
    end
    if sr.whispers and sr.whispers[r.name] then
      r.label = r.label .. Kit.Color("dim", " (whispered)")
    end
    r.picked = r.name == LootWindow.srWho
    all[#all + 1] = r
  end
  for _, r in ipairs(raid) do
    s.missing = s.missing + (r.n == 0 and 1 or 0)
    add(r, nameColor(r.name))
  end
  if #away > 0 then
    all[#all + 1] = { section = "Reserved, not in the raid" }
    for _, r in ipairs(away) do
      add(r, "dim")
    end
  end
  s.total = #raid
  s.raid, LootWindow.srRaidOffset = inView(all, LootWindow.srRaidOffset, srMax())
end

local function srState(db)
  local sr = db.sr
  local s = { has = sr ~= nil, paste = LootWindow.srPaste, text = LootWindow.srText or "", note = LootWindow.srNote }
  if not sr or sr.mine then
    local n = 0
    for _ in pairs(sr and sr.whispers or {}) do
      n = n + 1
    end
    s.whisper = {
      open = sr and sr.open,
      locked = ns.LootRolls.Locked() and date("%H:%M", sr.locked) or nil,
      max = ns.LootRolls.SRMax(),
      page = sr and sr.paged and sr.max ~= nil,
      n = n,
    }
  end
  if not sr then
    return s
  end
  s.missing, s.from = 0, sr.from
  s.remindOff, s.pageOff = not IsInGroup(), not (sr.url and IsInGroup())
  s.reminded = sr.reminded and date("%H:%M", sr.reminded) or nil
  srRaid(s, db)
  local inRaid = {}
  for _, p in ipairs((Loot.Raid())) do
    inRaid[p:lower()] = true
  end
  local who = LootWindow.srWho
  local ids = {}
  for id in pairs(sr.items) do
    if not who or ns.SoftRes.Has(sr, who, id) > 0 then
      ids[#ids + 1] = id
    end
  end
  for id in pairs(sr.hard) do
    if not sr.items[id] and not who then
      ids[#ids + 1] = id
    end
  end
  table.sort(ids)
  local function boss(id)
    local row = LOLA_Data and LOLA_Data.items and LOLA_Data.items[id]
    return row and ns.Sources.First(row, LOLA_Data) or ""
  end
  for _, id in ipairs(ids) do
    s.bosses = s.bosses or boss(id) ~= "" -- no column for it when LOLA knows none
  end
  s.empty = who and (who .. " has not reserved anything.") or "No soft reserves yet."
  s.rows = {}
  local page
  page, LootWindow.srOffset = inView(ids, LootWindow.srOffset, srMax())
  for i, id in ipairs(page) do
    local names = {}
    local by = ns.SoftRes.Who(sr, id)
    for _, p in ipairs(by) do
      local times = sr.by[p][id]
      local label = p .. (times > 1 and (" (" .. times .. "x)") or "")
      names[#names + 1] = inRaid[p:lower()] and Kit.Color(nameColor(p), label) or Kit.Color("dim", label .. " (away)")
    end
    if sr.hard[id] then
      names[#names + 1] =
        Kit.Color("text", "hard reserved" .. (sr.hard[id]["for"] and (" for " .. sr.hard[id]["for"]) or ""))
    end
    s.rows[i] = { id = id, boss = boss(id), n = #by, who = table.concat(names, ", ") }
  end
  return s
end

local function awardsState(db)
  local a = { range = LootWindow.range, rows = {}, plus = {} }
  local days = RANGE_DAYS[LootWindow.range]
  local index = {}
  for i, aw in ipairs(db.awards) do
    index[aw] = i
  end
  local list = ns.LootRolls.Awards(days)
  local max = LootUI.AwardRows(LootWindow.report)
  local shown
  shown, LootWindow.awardOffset = inView(list, LootWindow.awardOffset, max)
  for _, aw in ipairs(shown) do
    a.rows[#a.rows + 1] = {
      n = index[aw],
      when = date(days == 0.5 and "%H:%M" or "%a %H:%M", aw.t),
      id = aw.id,
      who = Kit.Color(aw.undone and "dim" or nameColor(aw.p), aw.p),
      how = ns.Rolls.How(aw) .. (aw.plus and " \194\183 +1" or ""),
      undone = aw.undone,
    }
  end
  local listed = {}
  for who, n in pairs(db.plus) do
    if n > 0 then
      a.plus[#a.plus + 1] = { who = Kit.Color(nameColor(who), who), n = n, name = who }
      listed[who] = true
    end
  end
  for _, who in ipairs((Loot.Raid())) do -- the raid's players at +0, to give one by hand
    if not listed[who] and ns.LootRolls.Mode() == "rolls" then
      a.plus[#a.plus + 1] = { who = Kit.Color(nameColor(who), who), n = 0, name = who }
    end
  end
  table.sort(a.plus, function(x, y)
    if x.n ~= y.n then
      return x.n > y.n
    end
    return x.name < y.name
  end)
  a.plusOff, a.plusTotal = #a.plus == 0, #a.plus
  a.plus, LootWindow.plusOffset = inView(a.plus, LootWindow.plusOffset, max)
  a.plusFrom, a.plusUnused = LootWindow.plusOffset + 1, not ns.LootRolls.PlusOn()
  if LootWindow.report then
    a.export = ns.LootRolls.Report(days)
  end
  local active = 0
  for _, aw in ipairs(list) do
    active = active + (aw.undone and 0 or 1)
  end
  return a, active
end

-- RollsTabs(c, db): the Rolls, Soft reserves and Awards tabs' states and status lines
local function rollsTabs(c, db)
  local plusCount = 0
  for _, n in pairs(db.plus) do
    plusCount = plusCount + (n > 0 and 1 or 0)
  end
  local srText = db.sr and ("Soft reserves: %d by %d players"):format(db.sr.count, db.sr.players) or "No soft reserves"
  if c.tab == "rolls" then
    c.rolls = rollsState(db)
    local on = ns.LootRolls.PlusOn()
    c.statusLeft = "Order: soft reserves, MS (/roll), OS (/roll 99); "
      .. (on and "fewer +1s first, then the higher roll" or "then the higher roll")
    c.statusRight = srText .. " \194\183 " .. (on and ("+1s: %d players"):format(plusCount) or "+1s off")
  elseif c.tab == "sr" then
    c.sr = srState(db)
    c.statusLeft = db.sr and (srText .. (db.sr.paged and ", read " or ", opened ") .. date("%H:%M", db.sr.at or now()))
      or srText
    c.statusRight = db.sr and db.sr.url or ""
  end
end

local function awardsTab(c, db)
  local active
  c.awards, active = awardsState(db)
  c.statusLeft = "Right-click an award to correct it. An MS win adds a +1; a soft reserve or OS does not."
  c.statusRight = ("%d awards"):format(active)
end

function council.mode(p)
  ns.LootRolls.SetMode(p.key)
  LootWindow.tab = LootUI.TABS[ns.LootRolls.Mode()][1].id
  LootWindow.picked, LootWindow.pickedPlayer, LootWindow.roller = nil, nil, nil
  LootWindow.Refresh()
end

function council.rollTime(p)
  LootWindow.rollTimeText = p.text
  ns.LootRolls.SetTime(p.text)
end

function council.startRoll()
  if LootWindow.picked then
    ns.LootRolls.Start(LootWindow.picked)
    LootWindow.roller = nil
  end
end

function council.closeRoll()
  ns.LootRolls.CloseNow()
end

function council.pickRoller(player)
  LootWindow.roller = LootWindow.roller ~= player and player or nil
  LootWindow.disenchant, LootWindow.giveTo = nil, nil
  LootWindow.Refresh()
end

function council.disenchanter(p)
  ns.LootRolls.SetDisenchanter(p.key)
  LootWindow.Refresh()
end

function council.disenchant()
  LootWindow.disenchant, LootWindow.roller, LootWindow.giveTo, LootWindow.pickedPlayer = true, nil, nil, nil
  LootWindow.Refresh()
end

function council.giveTo(p)
  LootWindow.giveTo, LootWindow.roller, LootWindow.disenchant = p.key, nil, nil
  LootWindow.Refresh()
end

function council.openToAll()
  if LootWindow.picked then
    ns.LootRolls.OpenToAll(LootWindow.picked)
  end
end

function council.rollOffTie()
  if LootWindow.picked then
    ns.LootRolls.RollOffTie(LootWindow.picked)
  end
end

function council.plusUp(player)
  ns.LootRolls.AddPlus(player, 1)
end

function council.plusDown(player)
  ns.LootRolls.AddPlus(player, -1)
end

function council.awardRoll()
  local key, roller, disenchant, giveTo = LootWindow.picked, LootWindow.roller, LootWindow.disenchant, LootWindow.giveTo
  -- first: the award draws the window again, and the same player picked would be offered another copy
  LootWindow.roller, LootWindow.disenchant, LootWindow.giveTo = nil, nil, nil
  if key and disenchant then
    ns.LootRolls.Award(key, ns.LootRolls.Disenchanter(), "de")
  elseif key and giveTo then
    ns.LootRolls.Award(key, giveTo, "free")
  elseif key and roller then
    ns.LootRolls.Award(key, roller)
  end
end

function council.plusOn(p)
  ns.LootRolls.SetPlusOn(p.checked)
end

function council.srText(p)
  LootWindow.srText = p.text
end

function council.importSR()
  local ok, why = ns.LootRolls.Import(LootWindow.srText or "")
  LootWindow.srNote = not ok and why or nil
  if ok then
    LootWindow.srText, LootWindow.srOffset, LootWindow.srRaidOffset = "", 0, 0
    LootWindow.srPaste, LootWindow.srWho = nil, nil
  end
  LootWindow.Refresh()
end

function council.clearSR()
  ns.LootRolls.ClearSR()
  LootWindow.srText, LootWindow.srNote, LootWindow.srOffset, LootWindow.srRaidOffset = "", nil, 0, 0
  LootWindow.srPaste, LootWindow.srWho = nil, nil
  LootWindow.Refresh()
end

function council.srMax(p)
  ns.LootRolls.SetSRMax(tonumber(p.key))
end

function council.openSR()
  ns.LootRolls.OpenSR()
end

function council.lockSR()
  LootWindow.srPaste = nil
  ns.LootRolls.LockSR()
end

function council.remindSR()
  ns.LootRolls.Remind()
end

function council.pageSR()
  ns.LootRolls.PostPage()
end

-- New export: the paste box above the lists; again (Cancel) puts it away
function council.srPaste()
  LootWindow.srPaste = not LootWindow.srPaste or nil
  LootWindow.srText, LootWindow.srNote = "", nil
  LootWindow.Refresh()
end

-- a click on a player: only what they reserved; again: everything
function council.srPick(player)
  LootWindow.srWho = LootWindow.srWho ~= player and player or nil
  LootWindow.srOffset = 0
  LootWindow.Refresh()
end

function council.range(p)
  LootWindow.range, LootWindow.awardOffset = p.key, 0
  LootWindow.Refresh()
end

function council.report()
  LootWindow.report = not LootWindow.report
  LootWindow.Refresh()
end

function council.clearPlus()
  ns.LootRolls.ClearPlus()
end

-- the right-click menu of an award (board "AwardMenu"): the game's own menu, nothing chosen until a click
local HOWS = {
  { "ms", "Main spec, with its +1" },
  { "os", "Off spec" },
  { "sr", "Soft reserve" },
  { "free", "Given by hand" },
  { "de", "To disenchant" },
}

function council.awardMenu(n)
  local LR = ns.LootRolls
  local a = Loot.DB().awards[n]
  if not a or a.undone or not (MenuUtil and MenuUtil.CreateContextMenu) then
    return
  end
  local roll = a.key and LR.Roll(a.key)
  MenuUtil.CreateContextMenu(LootWindow.councilFrame, function(_, root)
    root:CreateTitle(ns.ItemInfo.Text(a.id))
    if LR.Editable(a) then
      local who = root:CreateButton("Change recipient")
      if who.SetScrollMode then
        who:SetScrollMode(400)
      end
      for _, c in ipairs(LR.Recipients(a)) do
        local label = Kit.Color(nameColor(c.p), c.p) .. (c.roll and ("  " .. Kit.Color("dim", c.roll)) or "")
        who:CreateRadio(label, function()
          return a.p == c.p
        end, function()
          LR.SetRecipient(a, c.p)
        end)
      end
      local how = root:CreateButton("Won as")
      for _, h in ipairs(HOWS) do
        how:CreateRadio(h[2], function()
          return a.how == h[1]
        end, function()
          LR.SetHow(a, h[1])
        end)
      end
      root:CreateCheckbox("Counts as a +1", function()
        return a.plus ~= nil
      end, function()
        LR.TogglePlus(a)
      end)
      root:CreateDivider()
    else
      root:CreateTitle(Kit.Color("dim", "The council's: take it back, then award it again."))
    end
    if roll and LR.Mode() == "rolls" then
      root:CreateButton("See the rolls", function()
        LootWindow.Added(a.key)
      end)
      root:CreateButton("Take back, and pick the next", function()
        LR.TakeBack(a)
        LootWindow.Added(a.key)
      end)
    else
      root:CreateButton("Take back", function()
        council.takeBack(n)
      end)
    end
  end)
end

function council.takeBack(n)
  ns.LootRolls.TakeBack(Loot.DB().awards[n])
  LootWindow.Refresh()
end

function council.itemScroll(p)
  local view = LootWindow.itemView
  view.offset = view.offset - p.delta -- kept inside the list as it is drawn
  LootWindow.Refresh()
end

function council.playerScroll(p)
  LootWindow.playerView.offset = LootWindow.playerView.offset - p.delta * 3
  LootWindow.Refresh()
end

function council.srScroll(p)
  LootWindow.srOffset = LootWindow.srOffset - p.delta * 3 -- kept inside the list as it is drawn
  LootWindow.Refresh()
end

function council.srRaidScroll(p)
  LootWindow.srRaidOffset = LootWindow.srRaidOffset - p.delta * 3
  LootWindow.Refresh()
end

function council.awardScroll(p)
  LootWindow.awardOffset = LootWindow.awardOffset - p.delta * 3
  LootWindow.Refresh()
end

function council.plusScroll(p)
  LootWindow.plusOffset = LootWindow.plusOffset - p.delta * 3
  LootWindow.Refresh()
end

local function pickedItem()
  local key = LootWindow.picked
  if not key then
    return nil
  end
  local sid, n = key:match("^(.+)#(%d+)$")
  local s = sid and Loot.Session(sid)
  return s, s and s.items[tonumber(n)], tonumber(n)
end

local function wantersRows(it)
  local db = Loot.DB()
  local standings = Loot.Standings()
  local picks = ns.Ledger.SpecPicks(db.log.entries)
  local rows = {}
  for i, w in ipairs(ns.Session.Wanters(it, standings, db.prices.base)) do
    local r = w.report
    local cells = reportCells(w.player, r, picks)
    rows[i] = {
      player = w.player,
      color = classColor(Loot.ClassOf(w.player)),
      spec = cells.spec,
      priority = Kit.Color("text", ("%.2f"):format(w.pr)) .. ("  %d / %d"):format(w.ep, w.gp),
      upgrade = cells.upgrade,
      upgradeColor = cells.upgradeColor,
      damage = cells.damage,
      replaces = cells.replaces,
      report = r,
      -- typed in chat: LOLA knows nothing of their gear; their LOLA without a report: it cannot score the item
      -- kill gear: measured against what they wore at a boss kill this week, better than what they wear now
      checked = r and (r.kg and "kill gear" or "their LOLA") or (w.via == "chat" and "typed in chat" or "not scored"),
      checkedColor = r and r.kg and "text" or ((r or w.via ~= "chat") and "dim" or "down"),
      votes = w.votes,
      voters = w.voters,
      mine = it.votes[Loot.Me()] == w.player,
      picked = LootWindow.pickedPlayer == w.player,
    }
  end
  return rows
end

local function councilState()
  local mode = ns.LootRolls.Mode()
  local valid = false
  for _, t in ipairs(LootUI.TABS[mode]) do
    valid = valid or t.id == LootWindow.tab
  end
  if not valid then
    LootWindow.tab = LootUI.TABS[mode][1].id
  end
  if mode == "rolls" or LootWindow.tab == "awards" then
    local c, rdb = { tab = LootWindow.tab, mode = mode }, ns.LootRolls.DB()
    if c.tab == "awards" then
      awardsTab(c, rdb)
    else
      rollsTabs(c, rdb)
    end
    return c
  end
  local db = Loot.DB()
  local me = Loot.Me()
  local officer = Loot.IsCouncil()
  local s = Loot.Latest()
  local c = { tab = LootWindow.tab, mode = mode, officer = officer }
  -- the left column: the latest session's items by boss, then what the player holds and has not offered
  local groups, byBoss = {}, {}
  local function group(boss)
    if not byBoss[boss] then
      byBoss[boss] = { boss = boss, items = {} }
      groups[#groups + 1] = byBoss[boss]
    end
    return byBoss[boss]
  end
  local count = 0
  if s then
    for n, it in ipairs(s.items) do
      local key = s.id .. "#" .. n
      local sub
      if it.award then
        sub = ("%d GP \194\183 %s"):format(
          it.gp,
          Kit.Color("text", it.award.p .. (it.award.traded and " \194\183 traded" or ""))
        )
        if not it.award.traded and s.owner == me then
          local left = Loot.TradeLeft(it.id)
          sub = sub .. (left and (" \194\183 trade " .. left .. " left") or "")
        end
      else
        local wanted = ns.Session.Counts(it, {})
        sub = ("%d GP \194\183 %d want it"):format(it.gp, wanted)
      end
      table.insert(group(it.boss or "?").items, { key = key, id = it.id, sub = sub, picked = LootWindow.picked == key })
      count = count + 1
    end
  end
  local held = Loot.Held()
  for i, h in ipairs(held) do
    local key = "held#" .. i
    table.insert(group("Not offered yet").items, {
      key = key,
      id = h.id,
      sub = (h.boss or "?"),
      picked = LootWindow.picked == key,
    })
    count = count + 1
  end
  c.left = {
    title = s and s.owner ~= me and ("Offered by %s \194\183 %d items"):format(s.owner, count)
      or ("To hand out \194\183 %d items"):format(count),
    groups = groups,
    view = LootWindow.itemView,
    wheel = "itemScroll",
  }
  c.canOffer = officer
  c.de = deState(db)
  c.offerOff = #held == 0
  c.offerTip = #held == 0 and "Nothing to offer: LOLA lists the epics you loot from bosses in a raid." or nil
  c.againOff = not (s and s.owner == me)
  if s and s.owner == me and s.closes > now() then
    c.closes = clock(s.closes - now())
    c.closesShare = (s.closes - now()) / math.max(1, s.closes - s.t)
  end
  local _, it = pickedItem()
  if it then
    local wants, pass, waiting = ns.Session.Counts(it, (Loot.Raid(true)))
    local voted = 0
    for _ in pairs(it.votes) do
      voted = voted + 1
    end
    c.sel = {
      id = it.id,
      info = ("%s \194\183 %d GP \194\183 %d want it, %d passed, %d have not answered \194\183 %d voted"):format(
        slotName(it.id),
        it.gp,
        wants,
        pass,
        waiting,
        voted
      ),
    }
    c.rows = wantersRows(it)
    -- the disenchanter: for what nobody wants
    local de = ns.LootRolls.Disenchanter()
    c.deOff = not officer or it.award ~= nil or not de
    c.deTip = officer
        and not de
        and (db.disenchanter == "" and "Pick the disenchanter for raid loot first." or ("%s is not in the raid."):format(
          db.disenchanter
        ))
      or nil
    if it.award and it.award.de then
      c.sel.info = ("%s \194\183 given to %s to disenchant"):format(slotName(it.id), it.award.p)
    elseif it.award then
      c.sel.info = ("%s \194\183 given to %s for %d GP"):format(slotName(it.id), it.award.p, it.award.gp)
    elseif officer and LootWindow.disenchant and de then
      c.confirm = {
        id = it.id,
        text = (" to %s to disenchant? %s"):format(Kit.Color(nameColor(de), de), Kit.Color("dim", "No GP")),
      }
    elseif officer and LootWindow.pickedPlayer then
      for _, r in ipairs(c.rows) do
        if r.player == LootWindow.pickedPlayer then
          local st = ns.Ledger.Of(Loot.Standings(), r.player, db.prices.base)
          local after = st.ep / (st.gp + it.gp)
          local list = {}
          for _, v in ipairs(r.voters) do
            list[#list + 1] = v == me and "you" or v
          end
          local voters = #list > 0 and (" \194\183 Votes: " .. table.concat(list, ", ")) or ""
          c.confirm = {
            id = it.id,
            text = (" to %s for %s? %s"):format(
              Kit.Color(r.color, r.player),
              Kit.Color("heading", it.gp .. " GP"),
              Kit.Color("dim", ("Priority %.2f \226\134\146 %.2f%s"):format(st.pr, after, voters))
            ),
          }
        end
      end
    end
    local more
    c.rows, more = playersInView(c.rows)
    if more then
      c.sel.info = c.sel.info .. " \194\183 " .. more
    end
  elseif LootWindow.picked and LootWindow.picked:match("^held#") then
    c.empty = "Not offered yet. Offer all to the raid sends every item you hold for Want or Pass, and lists "
      .. "them in raid chat for players without LOLA."
  else
    c.empty = s and "Pick an item on the left."
      or "No loot yet. In a raid, LOLA lists the epics you loot from "
        .. "bosses here; at the end, offer them to the raid."
  end
  local n2 = #db.log.entries
  c.statusLeft = "Upgrade in loot points (Raid BiS from Pre-raid BiS = 1000) \194\183 Damage is estimated from simulated "
    .. "raid fights \194\183 loot scales v"
    .. ns.LootScales.VERSION
  c.statusRight = ("EP/GP log: %d entries"):format(n2)
  if not officer then
    local rank = Loot.RankOf()
    c.statusRight = rank
        and ("Not on the loot council: your rank is %d, the council ranks 0 to %d"):format(
          rank,
          db.prices.council or ns.Prices.COUNCIL_RANK
        )
      or "Not on the loot council: not in a guild"
  end
  if c.tab == "prices" then
    c.prices = LootWindow.PricesState()
    c.statusLeft = db.prices.v > 0 and ("Prices saved by %s, %s"):format(db.prices.by, date("%Y-%m-%d", db.prices.v))
      or "Prices: LOLA's defaults"
  elseif c.tab == "log" then
    c.log = LootWindow.LogState()
    c.statusLeft = ("%d entries"):format(n2)
    c.statusRight = "Base GP " .. (db.prices.base or ns.Ledger.BASE_GP)
  end
  return c
end

-- ---------------------------------------------------------------------------------------------- Prices state

local function draft()
  if not LootWindow.draft then
    local p = Loot.DB().prices
    local d = {
      types = {},
      items = {},
      council = p.council,
      base = p.base,
      answer = p.answer,
      countdown = p.countdown,
    }
    for k, v in pairs(p.types) do
      d.types[k] = v
    end
    for k, v in pairs(p.items) do
      d.items[k] = v
    end
    LootWindow.draft = d
  end
  return LootWindow.draft
end

function LootWindow.PricesState()
  local d = draft()
  local officer = Loot.IsCouncil()
  local types = {}
  for i, t in ipairs(ns.Prices.TYPES) do
    types[i] = { key = t.key, label = t.label, value = tostring(d.types[t.key] or t.gp) }
  end
  local items = {}
  for id, gp in pairs(d.items) do
    local equipLoc = C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(id))
    local key = ns.Prices.TypeOf(equipLoc)
    items[#items + 1] = { id = id, value = tostring(gp), type = ("type %d GP"):format(d.types[key] or 0) }
  end
  table.sort(items, function(a, b)
    return a.id < b.id
  end)
  local ranks, options, label = Loot.GuildRanks(), {}, "Rank " .. (d.council or 1)
  for _, r in ipairs(ranks) do
    options[#options + 1] = { key = tostring(r.index), label = r.name .. (r.index == 0 and "" or " and above") }
    if r.index == (d.council or ns.Prices.COUNCIL_RANK) then
      label = options[#options].label
    end
  end
  return {
    types = types,
    items = items,
    add = LootWindow.priceAdd or "",
    council = { label = label, options = options },
    base = tostring(d.base or ns.Ledger.BASE_GP),
    answer = tostring(d.answer or ns.Prices.ANSWER),
    countdown = tostring(d.countdown or ns.Prices.COUNTDOWN),
    note = officer
        and "Only officers can change prices. Saving sends them to the officers online; the loot master " .. "sends them with each offer."
      or "Only officers can change prices.",
    canSave = officer and LootWindow.dirty or false,
  }
end

-- ------------------------------------------------------------------------------------------------- Log state

local function describe(e, ids)
  if e.k == "gp" then
    return ("%s, %d GP"):format(e.p, e.v), e.item
  elseif e.k == "ep" then
    return ("%d EP to %d%s"):format(e.v, #e.p, e.note and (": " .. e.note) or "")
  elseif e.k == "decay" then
    return ("Decay %d%%"):format(e.v)
  elseif e.k == "spec" then
    local class = Loot.ClassOf(e.p)
    return e.tree and ("%s's raid spec: %s"):format(e.p, ns.Specs.TreeName(class, e.tree))
      or ("%s's raid spec: from kills"):format(e.p)
  elseif e.k == "undo" then
    local ref = ids[e.ref]
    return "Undo: " .. (ref and (ref.k == "gp" and (ref.p .. "'s award") or ref.k) or "an entry")
  end
  return e.k
end

function LootWindow.LogState()
  local db = Loot.DB()
  local officer = Loot.IsCouncil()
  local standings = Loot.Standings()
  local picks = ns.Ledger.SpecPicks(db.log.entries)
  local names = {}
  for p in pairs(standings) do
    names[#names + 1] = p
  end
  table.sort(names, function(a, b)
    return standings[a].pr > standings[b].pr
  end)
  local stand = {}
  for i = LootWindow.standOffset + 1, math.min(#names, LootWindow.standOffset + MAX_STAND) do
    local p = names[i]
    local st = standings[p]
    local class = Loot.ClassOf(p)
    local options = { { key = p .. "#0", label = "From kills" } }
    for tree, name in ipairs(ns.Specs.TREE_NAMES[class or ""] or {}) do
      options[#options + 1] = { key = p .. "#" .. tree, label = name }
    end
    local pick = picks[p]
    stand[#stand + 1] = {
      player = p,
      color = classColor(class),
      ep = tostring(math.floor(st.ep + 0.5)),
      gp = tostring(math.floor(st.gp + 0.5)),
      pr = ("%.2f"):format(st.pr),
      spec = {
        label = pick and pick.tree and (ns.Specs.TreeName(class, pick.tree) .. " \194\183 officers") or "From kills",
        options = officer and options or {},
      },
    }
  end
  local undone = ns.Ledger.Undone(db.log.entries)
  local sorted = {}
  for i, e in ipairs(db.log.entries) do
    sorted[i] = e
  end
  table.sort(sorted, function(a, b)
    if a.t ~= b.t then
      return a.t > b.t
    end
    return a.id > b.id
  end)
  local entries = {}
  for i = LootWindow.logOffset + 1, math.min(#sorted, LootWindow.logOffset + MAX_LOG) do
    local e = sorted[i]
    local what, itemId = describe(e, db.log.ids)
    entries[#entries + 1] = {
      id = e.id,
      when = date("%a %H:%M", e.t),
      by = e.by,
      what = what,
      itemId = itemId,
      undone = undone[e.id] or false,
      canUndo = officer and not undone[e.id] and e.k ~= "undo",
    }
  end
  local export
  if LootWindow.export then
    local lines = { "Player,EP,GP,Priority" }
    for _, p in ipairs(names) do
      local st = standings[p]
      lines[#lines + 1] = ("%s,%d,%d,%.2f"):format(p, st.ep + 0.5, st.gp + 0.5, st.pr)
    end
    export = table.concat(lines, "\n")
  end
  return {
    ep = LootWindow.epAmount or "10",
    note = LootWindow.epNote or "",
    decay = LootWindow.decayAmount or "10",
    giveOff = not officer or not IsInGroup(),
    giveTip = not officer and "Only officers give EP."
      or (not IsInGroup() and "EP goes to the players in your raid.")
      or nil,
    standings = stand,
    entries = entries,
    export = export,
  }
end

-- ------------------------------------------------------------------------------------------------- council

function LootWindow.Refresh()
  LootWindow.RenderWant()
  local f = LootWindow.councilFrame
  if f and f:IsShown() then
    LootWindow.councilRenderer:Render(LootUI.Council(councilState()))
  end
end

-- Redraw(): all of it, after a change of theme
function LootWindow.Redraw()
  LootWindow.Refresh()
  LootWindow.RenderRollFor()
  LootWindow.RefreshTrade()
end

function LootWindow.Toggle()
  if not LootWindow.councilFrame then
    LootWindow.councilFrame, LootWindow.councilRenderer =
      makeFrame("LOLALootCouncil", LootUI.COUNCIL_W, LootUI.COUNCIL_H, council, true)
  end
  local f = LootWindow.councilFrame
  if f:IsShown() then
    f:Hide()
  else
    LootWindow.HookLinks()
    f:SetScript("OnUpdate", function(self, elapsed)
      self.tick = (self.tick or 0) + elapsed
      if self.tick > 1 then -- the time left on the loot master's offer or roll
        self.tick = 0
        local s = Loot.Latest()
        local counting = (s and s.owner == Loot.Me() and s.closes > now()) or ns.LootRolls.Open() ~= nil
        if counting or self.counting then -- and once more when it ends: the clock goes, the buttons come back
          LootWindow.Refresh()
        end
        self.counting = counting
      end
    end)
    f:Show()
    LootWindow.Refresh()
  end
end

-- ShowCouncil(): the council window open (an officer when the loot master offers items)
-- Added(key): an item Alt-clicked into the loot: the loot window opens on it, picked
function LootWindow.Added(key)
  LootWindow.picked, LootWindow.pickedPlayer, LootWindow.roller = key, nil, nil
  LootWindow.disenchant, LootWindow.giveTo = nil, nil
  LootWindow.tab = LootUI.TABS[ns.LootRolls.Mode()][1].id
  LootWindow.ShowCouncil()
  LootWindow.Refresh()
end

function LootWindow.ShowCouncil()
  if not (LootWindow.councilFrame and LootWindow.councilFrame:IsShown()) then
    LootWindow.Toggle()
  end
end

-- ------------------------------------------------------------------------------------------------------ Trade

local trade = {}

function trade.tradePut()
  Loot.TradePut()
end

-- RefreshTrade(): the strip under the game's trade window, while awarded items are left for the trade partner
function LootWindow.RefreshTrade()
  local nextIt = Loot.TradePartner() and Loot.TradeNext()
  local tf = _G.TradeFrame
  if not nextIt or not tf or not tf:IsShown() then
    if LootWindow.tradeFrame then
      LootWindow.tradeFrame:Hide()
    end
    return
  end
  if not LootWindow.tradeFrame then
    local f = CreateFrame("Frame", "LOLALootTrade", tf)
    f:SetHeight(LootUI.TRADE_H)
    f:SetPoint("TOPLEFT", tf, "BOTTOMLEFT", 0, -4)
    f:SetPoint("TOPRIGHT", tf, "BOTTOMRIGHT", 0, -4)
    LootWindow.tradeFrame, LootWindow.tradeRenderer = f, Layout.Renderer(f, Layout.Context(trade, { window = f }))
  end
  LootWindow.tradeFrame:Show()
  LootWindow.tradeRenderer:Render(LootUI.TradeStrip({ id = nextIt.id }))
end

function council.closeNow()
  Loot.CloseNow()
end

function council.close()
  LootWindow.councilFrame:Hide()
end

function council.moved() end

function council.tab(id)
  LootWindow.tab = id
  LootWindow.Refresh()
end

function council.pickItem(key)
  LootWindow.picked, LootWindow.pickedPlayer, LootWindow.roller = key, nil, nil
  LootWindow.disenchant, LootWindow.giveTo = nil, nil
  LootWindow.Refresh()
end

function council.pickPlayer(player)
  LootWindow.pickedPlayer = LootWindow.pickedPlayer ~= player and player or nil
  LootWindow.disenchant = nil
  LootWindow.Refresh()
end

function council.cancelPick()
  LootWindow.pickedPlayer, LootWindow.roller, LootWindow.disenchant, LootWindow.giveTo = nil, nil, nil, nil
  LootWindow.Refresh()
end

function council.vote(player)
  local s, _, n = pickedItem()
  if s then
    Loot.Vote(s.id, n, player)
  end
end

function council.award()
  local s, it, n = pickedItem()
  if s and it and LootWindow.disenchant then
    Loot.Disenchant(s.id, n, ns.LootRolls.Disenchanter())
  elseif s and it and LootWindow.pickedPlayer then
    Loot.Award(s.id, n, LootWindow.pickedPlayer)
  end
  LootWindow.pickedPlayer, LootWindow.disenchant = nil, nil
end

function council.offer()
  local s = Loot.Offer()
  if s then
    LootWindow.picked = s.id .. "#1"
    LootWindow.Refresh()
  end
end

function council.offerAgain()
  Loot.OfferAgain()
end

function council.addHeldText(p)
  LootWindow.addText = p.text
end

function council.addHeld(p)
  if Loot.AddHeld(p.text) then
    LootWindow.addText = ""
  end
  LootWindow.Refresh()
end

-- prices
local function number(text)
  local n = tonumber(text)
  return n and n >= 0 and math.floor(n) or nil
end

-- a changed number marks the prices changed; the first change draws the window again, so Save lights up
local function edited()
  if not LootWindow.dirty then
    LootWindow.dirty = true
    LootWindow.Refresh()
  end
end

function council.priceType(p)
  local n = number(p.text)
  if n and n ~= draft().types[p.payload] then
    draft().types[p.payload] = n
    edited()
  end
end

function council.priceItem(p)
  local n = number(p.text)
  if n and n ~= draft().items[p.payload] then
    draft().items[p.payload] = n
    edited()
  end
end

function council.priceRemove(id)
  draft().items[id] = nil
  LootWindow.dirty = true
  LootWindow.Refresh()
end

function council.priceAddText(p)
  LootWindow.priceAdd = p.text
end

function council.priceAdd()
  local id = tonumber((LootWindow.priceAdd or ""):match("item:(%d+)") or LootWindow.priceAdd)
  if id then
    local d = draft()
    local equipLoc = C_Item.GetItemInfoInstant and select(4, C_Item.GetItemInfoInstant(id))
    d.items[id] = d.items[id] or d.types[ns.Prices.TypeOf(equipLoc)] or 50
    LootWindow.priceAdd, LootWindow.dirty = "", true
  end
  LootWindow.Refresh()
end

function council.councilRank(p)
  draft().council = tonumber(p.key)
  LootWindow.dirty = true
  LootWindow.Refresh()
end

function council.baseGP(p)
  local n = number(p.text)
  if n and n > 0 and n ~= draft().base then
    draft().base = n
    edited()
  end
end

-- the time raiders have to answer, 15 s at the least; the countdown at its end, 0 for none
function council.answerTime(p)
  local n = number(p.text)
  if n and n >= 15 and n ~= draft().answer then
    draft().answer = n
    edited()
  end
end

function council.countdownTime(p)
  local n = number(p.text)
  if n and n >= 0 and n ~= draft().countdown then
    draft().countdown = n
    edited()
  end
end

function council.priceSave()
  local d = draft()
  Loot.SavePrices({
    types = d.types,
    items = d.items,
    council = d.council,
    base = d.base,
    answer = d.answer,
    countdown = d.countdown,
  })
  LootWindow.draft, LootWindow.dirty = nil, false
  LootWindow.Refresh()
end

-- log
function council.epAmount(p)
  LootWindow.epAmount = p.text
end

function council.epNote(p)
  LootWindow.epNote = p.text
end

function council.decayAmount(p)
  LootWindow.decayAmount = p.text
end

function council.giveEP()
  Loot.GiveEP(tonumber(LootWindow.epAmount or "10"), LootWindow.epNote or "")
  LootWindow.epNote = ""
  LootWindow.Refresh()
end

function council.decay()
  Loot.Decay(tonumber(LootWindow.decayAmount or "10"))
end

function council.undo(id)
  Loot.Undo(id)
end

function council.specPick(p)
  local player, tree = tostring(p.key):match("^(.+)#(%d+)$")
  if player then
    tree = tonumber(tree)
    Loot.SetSpec(player, tree ~= 0 and tree or nil)
  end
end

function council.export()
  LootWindow.export = not LootWindow.export
  LootWindow.Refresh()
end

local function scroll(field, max, delta, total)
  LootWindow[field] = math.max(0, math.min(math.max(0, total - max), LootWindow[field] - delta * 3))
  LootWindow.Refresh()
end

function council.logScroll(p)
  scroll("logOffset", MAX_LOG, p.delta, #Loot.DB().log.entries)
end

function council.standScroll(p)
  local n = 0
  for _ in pairs(Loot.Standings()) do
    n = n + 1
  end
  scroll("standOffset", MAX_STAND, p.delta, n)
end

-- Shift-click on an item while a field of the council window has the keyboard: the link goes into the field
-- (Prices: an item with its own price; Council: an item to add). Forever's chat code names the insert function
-- differently from one version to the next, and loads after LOLA: every name is hooked, when the window first
-- opens, and a link that comes through two of them goes in once.
local lastLink, lastAt
local function insert(link)
  local focus = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
  local window = LootWindow.councilFrame
  if not (focus and window and focus.Insert and type(link) == "string" and link:find("item:", 1, true)) then
    return
  end
  local f = focus
  while f and f ~= window do
    f = f:GetParent()
  end
  if f ~= window or (lastLink == link and GetTime() - (lastAt or 0) < 0.2) then
    return
  end
  lastLink, lastAt = link, GetTime()
  focus:Insert(link)
end

local hooked = {}
function LootWindow.HookLinks()
  local function hook(owner, name)
    local key = tostring(owner) .. name
    if not hooked[key] and owner and type(owner[name]) == "function" then
      hooked[key] = true
      hooksecurefunc(owner, name, function(...)
        local a, b = ...
        insert(type(a) == "string" and a or b) -- (link) or (self, link)
      end)
    end
  end
  hook(_G, "ChatEdit_InsertLink")
  hook(_G, "HandleModifiedItemClick")
  if _G.ChatFrameUtil then
    hook(_G.ChatFrameUtil, "InsertLink")
  end
end
