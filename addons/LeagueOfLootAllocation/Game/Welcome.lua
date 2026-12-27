-- The look picker's window (Core/UI/Screens/Welcome.lua): asked once, the first time LOLA's window opens, and never
-- in combat. A click on a look tries it on: LOLA draws in it, and nothing is saved until "Use". Closed without that,
-- the look is Modern. Either way it is not asked again.
--   Welcome.Ask(open) -> true when it shows instead; open() is called once a look is picked or the window closed
--   Welcome.Refresh()    draws it again, while it shows
local _, ns = ...

local Welcome, Kit, Layout = ns.Welcome, ns.Kit, ns.Layout

local state -- { look, others, share, open }, while it is asked
local frame, renderer
local previews = {} -- look -> its small window, drawn in that look whatever LOLA is drawn in

-- the look is settled: saved, and in the other addons too when asked for
local function settle(look, share)
  state = nil
  ns.Theme.trying = nil
  ns.Settings.Set("theme", look)
  if share then
    ns.Looks.SetOthers(look)
  end
end

local handlers = {}

function handlers.pick(look)
  if state and state.look ~= look then
    state.look = look
    ns.Theme.Try(look)
  end
end

function handlers.share(p)
  state.share = p.checked
end

local function done(look, share)
  local open = state.open
  settle(look, share)
  frame:Hide()
  open()
end

function handlers.use()
  done(state.look, state.share and #state.others > 0)
end

function handlers.close()
  done("modern")
end

local function preview(look, host)
  local p = previews[look]
  if not p then
    Kit.With(look, function()
      p = CreateFrame("Frame", nil, frame, "BackdropTemplate")
      p:SetFrameLevel(frame:GetFrameLevel() + 20) -- over the card it stands on, which is made again with each look
      Kit.Window(p, false, true)
      local root = CreateFrame("Frame", nil, p)
      root:SetPoint("TOPLEFT", 1, -1)
      root:SetPoint("BOTTOMRIGHT", -1, 1)
      p.renderer = Layout.Renderer(root, Layout.Context({}, { window = p }), true)
    end)
    -- nothing in it answers the mouse: a click anywhere picks the look
    p.cover = CreateFrame("Button", nil, p)
    p.cover:SetAllPoints()
    p.cover:SetFrameLevel(p:GetFrameLevel() + 90)
    p.cover:SetScript("OnClick", function()
      handlers.pick(look)
    end)
    previews[look] = p
  end
  p:ClearAllPoints()
  p:SetPoint("TOPLEFT", host, "TOPLEFT", 7, -7)
  p:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", -7, 7)
  Kit.With(look, function()
    p.renderer:Render(Welcome.Sample())
  end)
end

local function create()
  frame = CreateFrame("Frame", "LOLAWelcome", UIParent, "BackdropTemplate")
  frame:SetSize(Welcome.W, Welcome.H)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("HIGH")
  frame:SetMovable(true)
  frame:SetClampedToScreen(true)
  frame:EnableMouse(true)
  Kit.Window(frame, false)
  frame:Hide()
  if UISpecialFrames then
    table.insert(UISpecialFrames, "LOLAWelcome") -- Escape closes it
  end
  frame:SetScript("OnHide", function(self)
    if state and not self:IsShown() then -- not when the whole interface is hidden
      settle("modern")
    end
  end)
  local root = CreateFrame("Frame", nil, frame)
  root:SetPoint("TOPLEFT", 1, -1)
  root:SetPoint("BOTTOMRIGHT", -1, 1)
  renderer = Layout.Renderer(root, Layout.Context(handlers, { window = frame, preview = preview }))
end

function handlers.moved() end -- its place is not kept: it shows once

function Welcome.Refresh()
  if state and frame and frame:IsShown() then
    renderer:Render(Welcome.Tree(state))
  end
end

function Welcome.Ask(open)
  if state then
    return true
  end
  if ns.Settings.Chosen("theme") or InCombatLockdown() then
    return false
  end
  state = { look = "modern", others = ns.Looks.Others(), share = true, open = open }
  if not frame then
    create()
  end
  frame:Show()
  Welcome.Refresh()
  return true
end
