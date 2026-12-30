-- The materials tracker (board CraftTracker): out in the world, what the craft queue still needs, counted as you
-- loot. Track materials on the queue opens it; from then on it follows the queue (gone while nothing is queued, back
-- with the next craft) until Stop tracking. Drag it anywhere; it hides in combat.
-- The count is all you can use (bags, bank, mailbox, your other characters; the guild bank if it counts as yours),
-- as the queue's plan counts it. A part the queue makes itself is left out: what it is made from is in the list.
--
--   CraftTracker.Build(plan, env) -> { crafts, rows, done, ready, need } (pure)
--       env.recipe(id) -> recipe   env.have(item) -> units you can use   env.name(id) -> a recipe's name (an enchant)
--       crafts { { item | label, count, who, ready } }   rows { { item, have, need, where, ready } }, missing first
--   CraftTracker.Tree(state) -> layout tree     CraftTracker.Height(state)
--   CraftTracker.On(), .Start(), .Stop(), .Toggle()
local _, ns = ...
local L = ns.L

local Layout, Kit = ns.Layout, ns.Kit

local T = { W = 290, MAX_CRAFTS = 5, MAX_ROWS = 12 }
ns.CraftTracker = T

-- ------------------------------------------------------------------------------------------------ pure

local function charName(key)
  return key and (key:gsub("^[^:]*:", "")) or nil
end

-- where what you have is, when not all of it is in this character's bags
local WHERE = {
  bank = function(n)
    return L["%d in the bank"]:format(n)
  end,
  mail = function(n)
    return L["%d in the mailbox"]:format(n)
  end,
  alt = function(n, char)
    return L["%d on %s"]:format(n, char or "?")
  end,
  guild = function(n)
    return L["%d in the guild bank"]:format(n)
  end,
}

local function material(m, env, i)
  local at, away, made, places, vendor, where = 0, 0, 0, 0, false, nil
  for _, src in ipairs(m.sources) do
    if src.kind == "made" then
      made = made + src.qty
    elseif src.kind == "carried" then
      at = at + src.qty
    elseif WHERE[src.kind] then
      away, places = away + src.qty, places + 1
      where = WHERE[src.kind](src.qty, src.char)
    elseif src.kind == "vendor" then
      vendor = true
    end
  end
  local need = m.need - made
  if need <= 0 then
    return nil
  end
  local have = at + away
  local ready = have >= need
  if ready then
    have = math.max(have, env.have and env.have(m.item) or 0)
  end
  if places > 1 then
    where = L["%d not in your bags"]:format(away)
  elseif places == 0 then
    where = vendor and L["vendor"] or nil
  end
  return { item = m.item, have = have, need = need, where = where, ready = ready, order = i }
end

function T.Build(plan, env)
  local out = { crafts = {}, rows = {}, done = 0, need = 0 }
  local short = {} -- [item] = true: some of it is still missing
  for i, m in ipairs(plan.materials) do
    local r = material(m, env, i)
    if r then
      out.rows[#out.rows + 1] = r
      out.done = out.done + (r.ready and 1 or 0)
      out.need = out.need + r.need
      short[r.item] = not r.ready or nil
    end
  end
  table.sort(out.rows, function(a, b)
    if a.ready ~= b.ready then
      return b.ready
    end
    return a.order < b.order
  end)
  -- a craft is ready once nothing it is made from is missing, through the parts the queue makes
  local makes = {}
  for _, s in ipairs(plan.steps) do
    if s.part and s.item then
      makes[s.item] = s.recipe
    end
  end
  local function complete(recipeID, depth)
    local r = env.recipe(recipeID)
    for _, g in ipairs(r and r.reagents or {}) do
      if short[g[1]] or (makes[g[1]] and depth > 0 and not complete(makes[g[1]], depth - 1)) then
        return false
      end
    end
    return true
  end
  for _, s in ipairs(plan.steps) do
    if not s.part then
      out.crafts[#out.crafts + 1] = {
        item = s.item,
        label = not s.item and (env.name and env.name(s.recipe) or tostring(s.recipe)) or nil,
        count = math.ceil(s.made or s.count),
        who = not s.mine and charName(s.crafter) or nil,
        ready = complete(s.recipe, ns.CraftQueue.MAX_DEPTH),
      }
    end
  end
  out.ready = out.done == #out.rows
  return out
end

local function shown(list, most)
  return #list > most and most - 1 or #list -- the last line says how many more there are
end

function T.Height(state)
  local crafts, rows = math.min(#state.crafts, T.MAX_CRAFTS), math.min(#state.rows, T.MAX_ROWS)
  -- padding 18, title 20, rule 7, buttons 24; a gap of 4 after everything but the last
  return 18 + 20 + 7 + 24 + (crafts + rows) * 18 + (crafts + rows + 2) * 4
end

local function line(id, props)
  return { id = id, type = "keyvalue", props = props, meta = { h = 18 } }
end

function T.Tree(state)
  local kids = {
    {
      id = "mats.title",
      type = "frametitle",
      props = {
        title = L["Materials"],
        note = state.ready and L["all ready"] or L["%d of %d ready"]:format(state.done, #state.rows),
      },
      meta = { h = 20 },
    },
  }
  local n = shown(state.crafts, T.MAX_CRAFTS)
  for i = 1, n do
    local c = state.crafts[i]
    local text = c.who and L["make %d on %s"]:format(c.count, c.who) or L["make %d"]:format(c.count)
    kids[#kids + 1] = line("mats.craft" .. i, {
      item = c.item,
      label = c.label,
      text = c.ready and L["ready to craft"] or text,
      tone = c.ready and "good" or "dim",
    })
  end
  if n < #state.crafts then
    kids[#kids + 1] = line("mats.moreCrafts", { label = L["and %d more"]:format(#state.crafts - n) })
  end
  kids[#kids + 1] = { id = "mats.rule", type = "divider", meta = { h = 7 } }
  n = shown(state.rows, T.MAX_ROWS)
  for i = 1, n do
    local r = state.rows[i]
    local count = r.have .. " / " .. r.need
    kids[#kids + 1] = line("mats.row" .. i, {
      item = r.item,
      text = (r.where and (Kit.Color("dim", r.where) .. "  ") or "") .. (r.ready and Kit.Color("good", count) or count),
    })
  end
  if n < #state.rows then
    kids[#kids + 1] = line("mats.moreRows", { label = L["and %d more"]:format(#state.rows - n) })
  end
  kids[#kids + 1] = {
    id = "mats.buttons",
    type = "row",
    props = { gap = 6 },
    meta = { h = 24 },
    children = {
      { id = "mats.open", type = "button", props = { label = L["Open the queue"], action = "openQueue" } },
      { id = "mats.stop", type = "button", props = { label = L["Stop tracking"], action = "stop" } },
    },
  }
  return { id = "mats", type = "column", props = { gap = 4, pad = 9 }, children = kids }
end

-- One line in chat when the last material is in, once for what is queued: crafting it takes materials and crafts off
-- in two steps, which must not say it again. More queued since (need went up) is a new list.
--   said { need, done } (kept between calls) -> true when it's time to say it
function T.Announce(said, state)
  if #state.rows == 0 then
    said.need, said.done = nil, nil
    return false
  end
  if said.need == nil then
    said.need, said.done = state.need, state.ready -- the first look (a login): nothing just happened
    return false
  end
  if state.need > said.need then
    said.done = false
  end
  said.need = said.done and math.max(said.need, state.need) or state.need
  if state.ready and not said.done then
    said.done = true
    return true
  end
  return false
end

-- ------------------------------------------------------------------------------------------------ in game

local function saved()
  AME_DB.craftTracker = AME_DB.craftTracker or {}
  return AME_DB.craftTracker
end

function T.State()
  local PB = ns.ProfessionBar
  if not (PB and PB.Plan and AME_DB and AME_DB.craftQueue and #(AME_DB.craftQueue.items or {}) > 0) then
    return nil
  end
  return T.Build(PB.Plan(), {
    recipe = ns.Recipes.Get,
    have = function(id)
      local h = ns.Holdings.Usable(ns.Trading.Held(id))
      return h.bags + h.bank + h.mail + h.guildBank
    end,
    name = ns.Crafters and ns.Crafters.RecipeName,
  })
end

function T.On()
  return AME_DB ~= nil and saved().shown == true
end

local handlers = {
  close = function()
    T.Stop()
  end,
  stop = function()
    T.Stop()
  end,
  openQueue = function()
    ns.CraftingPage.State().filter = "queued"
    ns.App:Go("crafting", { filter = "queued", selected = false })
  end,
}

function T.Create()
  if T.frame then
    return T.frame
  end
  local f = CreateFrame("Frame", "AMECraftTracker", UIParent, "BackdropTemplate")
  Kit.Floating(f)
  f:SetSize(T.W, 200)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  local function place()
    local pos = saved()
    f:ClearAllPoints()
    if pos.x then
      f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.x, pos.y) -- held by its top: a longer list grows down
    else
      f:SetPoint("TOPRIGHT", UIParent, "RIGHT", -240, -60)
    end
  end
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local pos = saved()
    pos.x, pos.y = self:GetLeft(), self:GetTop()
    place()
  end)
  place()
  f:Hide()
  T.renderer = Layout.Renderer(f, Layout.Context(handlers, { sources = {} }))
  T.frame = f
  return f
end

local said = {}

function T.Render()
  if not T.On() then
    return
  end
  local state = T.State()
  if not state or #state.rows == 0 then
    T.Announce(said, { rows = {} })
    if T.frame then
      T.frame:Hide()
    end
    return
  end
  if T.Announce(said, state) then
    ns.AME.Say(L["you have everything the craft queue needs"])
  end
  local f = T.Create()
  if InCombatLockdown and InCombatLockdown() then
    f:Hide()
    return
  end
  f:SetHeight(T.Height(state))
  f:Show()
  T.renderer:Render(T.Tree(state))
end

-- loot, purchases and queue changes come in bursts: drawn once they settle
function T.Redraw()
  if T.pending or not T.On() then
    return
  end
  T.pending = true
  local function go()
    T.pending = false
    T.Render()
  end
  if C_Timer and C_Timer.After then
    C_Timer.After(0.2, go)
  else
    go()
  end
end

-- the queue's own buttons say Track materials or Stop tracking
local function toggled()
  if ns.CraftingSidecar and ns.CraftingSidecar.Redraw then
    ns.CraftingSidecar:Redraw()
  end
  if ns.App and ns.App.frame and ns.App.frame:IsShown() then
    ns.App:Redraw()
  end
end

function T.Start()
  saved().shown = true
  said = {}
  T.Render()
  toggled()
end

function T.Stop()
  saved().shown = false
  if T.frame then
    T.frame:Hide()
  end
  toggled()
end

function T.Toggle()
  if T.On() then
    T.Stop()
    return
  end
  if not T.State() then
    ns.AME.Say(L["nothing is queued to craft yet: queue a recipe under Crafting first"])
    return
  end
  T.Start()
end

ns.Events.On("QueueChanged", T.Redraw)
ns.Events.On("RecipesChanged", T.Redraw)

if CreateFrame then
  local events = CreateFrame("Frame")
  for _, e in ipairs({
    "PLAYER_ENTERING_WORLD",
    "BAG_UPDATE_DELAYED",
    "BANKFRAME_CLOSED",
    "MAIL_CLOSED",
    "PLAYER_REGEN_DISABLED",
    "PLAYER_REGEN_ENABLED",
  }) do
    pcall(events.RegisterEvent, events, e)
  end
  events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
      if T.frame then
        T.frame:Hide()
      end
    else
      T.Redraw()
    end
  end)
end
