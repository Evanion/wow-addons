-- The themes: what a change of theme changes, and every tab drawn in each of them on a stand-in for the game's frames.
local uiFiles = require("spec.helpers.ui")

-- a frame, texture or font string that takes any of the game's calls (names with a capital) and has no field it was
-- not given, and remembers where it was put
local function object(parent)
  local o = { points = {}, shown = true, scripts = {}, parent = parent, level = parent and parent.level or 0 }
  local methods = {}
  function methods:SetPoint(...)
    self.points[#self.points + 1] = { ... }
  end
  function methods:ClearAllPoints()
    self.points = {}
  end
  function methods:SetAllPoints(to)
    self.points = { { "ALL", to } }
  end
  function methods:SetSize(w, h)
    self.w, self.h = w, h
  end
  function methods:GetWidth()
    return self.w or 400
  end
  function methods:GetHeight()
    return self.h or 300
  end
  function methods:GetStringWidth()
    return #tostring(self.text or "") * 6
  end
  -- 6 px a letter, lines of 16 in the width it was given
  function methods:GetStringHeight()
    return 16 * math.ceil(#tostring(self.text or "") * 6 / (self.w or 1000))
  end
  function methods:SetWidth(w)
    self.w = w
  end
  function methods:SetText(t)
    self.text = t
  end
  function methods:GetText()
    return self.text or ""
  end
  function methods:SetTextColor(r, g, b)
    self.color = { r, g, b }
  end
  function methods:SetFont(file)
    self.font = file
  end
  function methods:Show()
    self.shown = true
  end
  function methods:Hide()
    self.shown = false
  end
  function methods:SetShown(on)
    self.shown = on and true or false
  end
  function methods:IsShown()
    return self.shown
  end
  function methods:IsVisible()
    return self.shown
  end
  function methods:SetScript(name, fn)
    self.scripts[name] = fn
  end
  function methods:SetFrameLevel(level)
    self.level = level
  end
  function methods:GetFrameLevel()
    return self.level
  end
  function methods:GetParent()
    return self.parent
  end
  function methods:SetBackdrop(b)
    self.backdrop = b
    self.Center = b and self.Center or b and object(self) or nil
  end
  local function child(self)
    return object(self)
  end
  for _, name in ipairs({ "CreateTexture", "CreateFontString", "CreateMaskTexture", "CreateLine" }) do
    methods[name] = child
  end
  return setmetatable(o, {
    __index = function(_, key)
      return methods[key]
        or type(key) == "string" and key:find("^%u%l+%u") and not key:find("Corner$") and not key:find("Edge$") and function() end
        or nil
    end,
  })
end

local KEPT = {}
local function stub(name, value)
  KEPT[#KEPT + 1] = { name, _G[name] }
  _G[name] = value
end

describe("the themes", function()
  local ns
  before_each(function()
    KEPT = {}
    stub("CreateFrame", function(_, _, parent)
      return object(parent)
    end)
    stub("CreateColor", function(...)
      return { ... }
    end)
    stub("C_Texture", {
      GetAtlasInfo = function()
        return { width = 10, height = 10 }
      end,
    })
    stub("C_Item", {
      GetItemInfo = function() end,
      GetItemIconByID = function()
        return 1
      end,
    })
    stub("GetInventorySlotInfo", function()
      return 1, "empty"
    end)
    stub("STANDARD_TEXT_FONT", "game font")
    local applied
    stub("NineSliceUtil", {
      GetLayout = function(name)
        return name
      end,
      ApplyLayout = function(frame, layout)
        applied = layout
        frame.TopEdge = object(frame)
      end,
      Applied = function()
        return applied
      end,
    })
    stub("LOLA_DB", {})
    ns = {}
    for _, file in ipairs({ "Core/Scales.lua", "Core/Caps.lua", "Core/Settings.lua" }) do
      assert(loadfile(file))("LOLA", ns)
    end
    for _, file in ipairs(uiFiles()) do
      assert(loadfile(file))("LOLA", ns)
    end
  end)
  after_each(function()
    for i = #KEPT, 1, -1 do
      _G[KEPT[i][1]] = KEPT[i][2]
    end
  end)

  it("changes only colours Modern has or Kit derives, and never what says quality, better or worse", function()
    local T = ns.Tokens
    local modern = {}
    for k, v in pairs(T.color) do
      modern[k] = v
    end
    ns.Kit.Use("fantasy")
    for _, same in ipairs({ "q0", "q1", "q2", "q3", "q4", "q5", "up", "down", "accent", "white" }) do
      assert.equals(modern[same], T.color[same])
    end
    assert.are_not.equals(modern.panel, T.color.panel)
    ns.Kit.Use("modern")
    assert.same(modern, T.color)
    ns.Kit.Use("a theme that is gone")
    assert.same(modern, T.color)
  end)

  it("keeps the choice as its name, and Modern until one is made", function()
    assert.equals("modern", ns.Settings.Get("theme"))
    ns.Settings.Set("theme", "fantasy")
    assert.equals("fantasy", ns.Settings.Get("theme"))
    assert.equals("fantasy", _G.LOLA_DB.settings.theme)
    local tree = ns.SettingsTab.Tree(ns.Settings.Get)
    local look = ns.Layout.Find({ type = "column", id = "all", children = tree }, "set.theme")
    assert.equals("fantasy", look.props.selected)
    assert.equals(2, #look.props.options)
  end)

  local function slotTree()
    local slots = {}
    for _, n in ipairs(ns.Bis.SCORED) do
      slots[n] = { id = 100 + n, source = "Dire Maul", owned = n % 2 == 0 }
    end
    slots[17] = {}
    return {
      id = "body",
      type = "column",
      children = ns.Bis.Tree({
        sets = {},
        setLabel = "Resto",
        loadouts = {},
        loadoutLabel = "Raid",
        mode = "loadout",
        slots = slots,
        choices = {},
        picked = 1,
        title = "Head",
        subtitle = "",
      }),
    }
  end
  local function window(body, portrait)
    local f = object()
    f:SetSize(840, 640)
    ns.Kit.Window(f, portrait)
    local r = ns.Layout.Renderer(object(f), ns.Layout.Context({}, { window = f }))
    r:Render({
      id = "window",
      type = "column",
      children = {
        { id = "title", type = "titlebar", props = { title = "LOLA", action = "close" } },
        {
          id = "tabs",
          type = "tabs",
          props = {
            tabs = { { id = "a", label = "Best in slot" }, { id = "b", label = "Guide" } },
            active = "a",
            action = "tab",
          },
        },
        body,
        { id = "status", type = "statusbar", props = { left = "" } },
      },
    })
    return f, r
  end

  for _, theme in ipairs({ "modern", "fantasy" }) do
    it("draws the gear, the Guide and Settings in " .. theme, function()
      ns.Kit.Use(theme)
      for _, body in ipairs({
        slotTree(),
        { id = "guide", type = "column", children = ns.Guide.Tree() },
        { id = "settings", type = "column", children = ns.SettingsTab.Tree(ns.Settings.Get) },
      }) do
        assert.is_table(select(2, window(body, true)).top)
      end
    end)
  end

  for _, theme in ipairs({ "modern", "fantasy" }) do
    it("opens the Guide at its contents and turns its pages in " .. theme, function()
      ns.Kit.Use(theme)
      local w = ns.Layout.Get("guidebook")
      local holder = w.create(object())
      local f = holder.book
      f:SetSize(820, 530)
      w.update(holder, ns.Guide.Tree()[1].props)
      assert.equals(1, f.left)
      assert.is_true(f.total > 4)
      assert.equals(#ns.Guide.SECTIONS, #f.links)
      assert.is_true(f.links[1]:IsShown())
      assert.is_true(f.rows[1].fs:IsShown()) -- the first section faces the contents
      assert.is_true(f.next:IsShown() and f.next.backdrop ~= nil)
      assert.is_false(f.prev:IsShown())
      assert.is_false(f.contents:IsShown())
      local last = f.links[#f.links]
      assert.is_true(last.page > 3 and last.page <= f.total)
      f.scripts.OnMouseWheel(f, 1) -- nothing before the first page
      assert.equals(1, f.left)
      f.scripts.OnMouseWheel(f, -1)
      assert.equals(3, f.left)
      assert.is_false(f.links[1]:IsShown())
      f.contents.scripts.OnClick(f.contents)
      assert.equals(1, f.left)
      last.scripts.OnClick(last)
      assert.is_true(f.left == last.page or f.left + 1 == last.page)
      assert.is_true(f.left % 2 == 1)
      w.update(holder, ns.Guide.Tree()[1].props) -- a redraw of the window keeps the page
      assert.is_true(f.left > 1)
      while f.next:IsShown() do
        f.next.scripts.OnClick(f.next)
      end
      assert.is_true(f.left + 1 >= f.total)
      local size, seen = ns.Kit.BookSizes(), 0
      for _, r in ipairs(f.rows) do
        seen = seen + (r.fs:IsShown() and 1 or 0)
        assert.is_true(r.y + r.h <= 530 - size.top - size.bottom - 30 or r.y == 0) -- clear of the buttons
      end
      assert.is_true(seen > 0)
    end)
  end

  it("puts the close button in the middle of the metal's title strip, clear of its right rail", function()
    ns.Kit.Use("fantasy")
    local f, r = window(slotTree(), true)
    assert.equals("PortraitFrameTemplate", _G.NineSliceUtil.Applied())
    local edge, portrait = ns.Kit.Edge(f)
    assert.is_true(portrait)
    local title = r:Frame("title")
    local point, to, corner, x, y = unpack(title.close.points[1])
    assert.same({ "CENTER", edge, "TOPRIGHT" }, { point, to, corner })
    local half = title.close.w / 2
    assert.is_true(y + half <= -3 and y - half >= -22, "inside the strip, 3 to 22 under the top")
    assert.is_true(x + half <= -7, "left of the rail")
    assert.is_true(title:GetFrameLevel() > edge:GetFrameLevel())
    assert.is_true(r:Frame("tabs").buttons[1].points[1][2] >= 60) -- beside the portrait
    ns.Kit.Use("fantasy")
    window(slotTree(), false)
    assert.equals("ButtonFrameTemplateNoPortrait", _G.NineSliceUtil.Applied())
  end)

  it("frames a gear slot evenly, on whole pixels", function()
    ns.Kit.Use("fantasy")
    local _, r = window(slotTree(), true)
    local big = r:Frame("slot.5").big
    assert.equals(3, #big.squares)
    for _, square in ipairs(big.squares) do
      local a, b = square.points[1], square.points[2]
      assert.same({ -a[5], a[5] }, { a[4], -b[5] })
      assert.equals(a[5], b[4])
    end
    for _, id in ipairs({ "slot.5", "slot.10", "slot.18" }) do
      local at = r:Frame(id).big.points[1]
      assert.equals(0, at[3] % 1)
      assert.equals(0, at[2])
    end
    assert.equals("TOPRIGHT", r:Frame("slot.18").big.points[1][1])
  end)

  it("uses the game's font in Fantasy, and draws again after a change", function()
    local f, r = window(slotTree(), true)
    local before = r:Frame("title")
    assert.is_truthy(before.title.font:find("Marcellus"))
    assert.is_nil(ns.Kit.Edge(f))
    ns.Kit.Use("fantasy")
    ns.Layout.Reset()
    ns.Kit.DressWindows()
    assert.is_false(before:IsShown())
    r:Render(r.tree)
    assert.are_not.equals(before, r:Frame("title"))
    assert.equals("game font", r:Frame("title").title.font)
    ns.Kit.Use("modern")
    ns.Kit.DressWindows()
    assert.is_nil(ns.Kit.Edge(f))
  end)

  it("draws plain boxes where the client has no metal frame", function()
    _G.NineSliceUtil = nil
    ns.Kit.Use("fantasy")
    local f, r = window(slotTree(), true)
    assert.is_nil(ns.Kit.Edge(f))
    assert.equals(36, ns.Kit.TitleHeight())
    assert.is_table(r:Frame("title").stripe)
  end)

  describe("the look picker", function()
    local opened, fight, shared
    local function count()
      opened = opened + 1
    end
    before_each(function()
      opened, fight = 0, false
      shared = _G.EvanionLooks
      _G.EvanionLooks = nil
      stub("InCombatLockdown", function()
        return fight
      end)
      stub("UISpecialFrames", {})
      stub("UIParent", object())
      local function none() end
      ns.Window = { Refresh = none }
      ns.LootWindow = { Redraw = none }
      ns.CharCaps = { Refresh = none }
      assert(loadfile("Game/Theme.lua"))("LOLA", ns)
      assert(loadfile("Game/Welcome.lua"))("LOLA", ns)
      ns.Settings.OnChange(function()
        ns.Theme.Change()
      end)
      ns.Looks.Offer("LOLA", function() end)
    end)
    after_each(function()
      _G.EvanionLooks = shared
    end)

    -- the picker's own frame and its handlers, as the title bar and the cards reach them
    local function picker()
      local made
      local real = ns.Layout.Context
      ns.Layout.Context = function(handlers, fields)
        local ctx = real(handlers, fields)
        if handlers.pick then
          made = ctx
        end
        return ctx
      end
      assert.is_true(ns.Welcome.Ask(count))
      ns.Layout.Context = real
      return made
    end

    it("tries a look on without saving it, saves it on Use, and is not shown again", function()
      local ctx = picker()
      assert.is_true(ctx.window:IsShown())
      ctx:Dispatch("pick", "fantasy")
      assert.equals("fantasy", ns.Kit.name)
      assert.is_false(ns.Settings.Chosen("theme"))
      assert.is_truthy(ns.Kit.Edge(ctx.window))
      assert.equals(0, opened)
      ctx:Dispatch("use")
      assert.equals("fantasy", ns.Settings.Get("theme"))
      assert.equals(1, opened)
      assert.is_false(ctx.window:IsShown())
      assert.is_false(ns.Welcome.Ask(count))
    end)

    it("keeps Modern when it is closed, and does not ask again", function()
      local ctx = picker()
      ctx:Dispatch("pick", "fantasy")
      ctx:Dispatch("close")
      assert.equals("modern", ns.Kit.name)
      assert.is_true(ns.Settings.Chosen("theme"))
      assert.equals(1, opened)
    end)

    it("takes Escape as closing, but not the interface being hidden", function()
      local ctx = picker()
      ctx:Dispatch("pick", "fantasy")
      ctx.window.scripts.OnHide(ctx.window) -- Alt-Z: hidden with everything, itself still shown
      assert.is_false(ns.Settings.Chosen("theme"))
      ctx.window:Hide()
      ctx.window.scripts.OnHide(ctx.window)
      assert.equals("modern", ns.Settings.Get("theme"))
      assert.is_true(ns.Settings.Chosen("theme"))
      assert.equals(0, opened)
    end)

    it("is not shown in combat, nor to who has picked a look in Settings", function()
      fight = true
      assert.is_false(ns.Welcome.Ask(count))
      fight = false
      ns.Settings.Set("theme", "modern")
      assert.is_false(ns.Welcome.Ask(count))
    end)

    it("draws each preview in its own look, and leaves it so when LOLA's look changes", function()
      local fonts = {}
      local real = ns.Layout.Renderer
      ns.Layout.Renderer = function(root, ctx, keep)
        local r = real(root, ctx, keep)
        if keep then
          fonts[#fonts + 1] = r
        end
        return r
      end
      local ctx = picker()
      ns.Layout.Renderer = real
      ctx:Dispatch("pick", "fantasy")
      ctx:Dispatch("pick", "modern")
      assert.equals(2, #fonts)
      assert.is_truthy(fonts[1]:Frame("s.title").title.font:find("Marcellus"))
      assert.equals("game font", fonts[2]:Frame("s.title").title.font)
      assert.equals("modern", ns.Kit.name)
    end)

    it("offers the look to the other addons that can change theirs, and names them", function()
      local got = {}
      for _, name in ipairs({ "ROSE", "AME", "NORA" }) do
        _G.EvanionLooks[name] = function(look)
          got[name] = look
        end
      end
      assert.same({ "AME", "NORA", "ROSE" }, ns.Looks.Others())
      local tree = ns.Welcome.Tree({ look = "fantasy", others = ns.Looks.Others(), share = true })
      assert.same({}, ns.Layout.Validate(tree))
      assert.same({}, ns.Layout.Validate(ns.Welcome.Sample()))
      assert.equals("Use it in AME, NORA and ROSE too", ns.Layout.Find(tree, "wl.share").props.label)
      assert.equals("Use Fantasy", ns.Layout.Find(tree, "wl.use").props.label)
      assert.is_nil(ns.Layout.Find(ns.Welcome.Tree({ look = "modern", others = {} }), "wl.share"))
      local ctx = picker()
      ctx:Dispatch("pick", "fantasy")
      ctx:Dispatch("share", { checked = false })
      ctx:Dispatch("share", { checked = true })
      ctx:Dispatch("use")
      assert.same({ AME = "fantasy", NORA = "fantasy", ROSE = "fantasy" }, got)
    end)
  end)
end)
