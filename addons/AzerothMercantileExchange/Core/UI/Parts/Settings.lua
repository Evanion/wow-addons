-- Widgets for the screens outside the main tabs' data (Settings, the Guide, the bell): the canvas's SettingsCard, a
-- scrolling column, the Guide's article and the bell's list.
--
--   settingscard { title?, rows, dense?, action?, width? }    a Settings section: a gold heading, then rows in order
--     { check = label, key, checked?, indent?, off? }          a check; dispatches action {key, value = checked}
--     { field = label, key, value?, options = { {value, label}, ... }, note? }
--                                                             a label with its dropdown on the right; picking one
--                                                             dispatches action {key, value}
--     { field = label, button = label, action, key? }         a label with a plain button (action {key})
--     { text = "..." }                                        a dim explanatory paragraph
--     { input = hint, key, value?, label?, suffix?, numeric?, width?, button?, action? }
--                                                             a text box (a label left of it when given); Enter or
--                                                             the button dispatches action {key, value = text}
--     { name, note?, status?, key?, buttons = { label | {label, action}, ... } }   a player row
--     { buttons = { { label, action, key?, off? }, ... } }    a row of buttons
--     The default action is "setting". off: faded and not clickable (a follow-on option while its switch is off).
--     Any row (and any button in a row of buttons): tip = what it does, in the game's tooltip on hover. A field:
--     bar = true draws the picked option's texture (options carry texture = path) as a strip beside the dropdown,
--     and its menu draws each option's.
--   scrollcolumn container { gap?, pad? }   children one under another at their natural heights; the mouse wheel
--                                           scrolls when they are taller than the box
--   guidearticle { key?, title, blocks, action? }     the Guide's article, on two pages that turn
--     blocks: { p = text } | { h = text } | { example = name } (Help.EXAMPLES, drawn live) |
--             { buttons = { { label, action, payload? }, ... } } | { links = { { label, key }, ... } }
--     Slash commands in paragraphs are links that put the command in the chat box; an article link dispatches
--     action {key}; item names are links.
--   noticelist   the actionlist (Composites) whose rows are clickable: rowAction gets {key = row.key}
local _, ns = ...
local L = ns.L

local Layout, Kit, W = ns.Layout, ns.Kit, ns.Widgets

local function textWidth(fs)
  return math.ceil(fs:GetStringWidth() or 0)
end

local function textHeight(fs)
  local h = fs.GetStringHeight and fs:GetStringHeight() or 0
  return math.ceil(type(h) == "number" and h or 0)
end

-- ------------------------------------------------------------------------------------------------ the dropdown menu

-- One menu for every dropdown: a list under its button, the current value lit; a click outside or Escape closes it.
local Menu = { ROW = 20, MAX = 14 }
ns.SettingsMenu = Menu

function Menu.Create()
  if Menu.frame then
    return Menu.frame
  end
  local catcher = CreateFrame("Button", nil, UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("FULLSCREEN_DIALOG")
  catcher:SetScript("OnClick", function()
    Menu.Close()
  end)
  catcher:Hide()
  local f = CreateFrame("Frame", "AMESettingsMenu", UIParent, "BackdropTemplate")
  f:SetFrameStrata("FULLSCREEN_DIALOG")
  f:SetFrameLevel((catcher:GetFrameLevel() or 1) + 5)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  Kit.Box(f, "field", "controlLine")
  f.rows, f.offset = {}, 0
  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, #(self.options or {}) - Menu.MAX)
    self.offset = math.max(0, math.min(max, self.offset - delta * 3))
    Menu.Draw()
  end)
  f:SetScript("OnHide", function()
    catcher:Hide()
    Menu.owner = nil
  end)
  f:Hide()
  table.insert(_G.UISpecialFrames or {}, "AMESettingsMenu")
  Menu.frame, Menu.catcher = f, catcher
  return f
end

function Menu.Draw()
  local f = Menu.frame
  local options, n = f.options or {}, math.min(#(f.options or {}), Menu.MAX)
  local width = math.max(f.minWidth or 120, f.fullWidth or 0) -- the widest in the whole list: scrolling keeps it
  for i = 1, n do
    local b = f.rows[i]
    if not b then
      b = CreateFrame("Button", nil, f)
      b:SetHeight(Menu.ROW)
      b.sel = b:CreateTexture(nil, "BACKGROUND")
      b.sel:SetAllPoints()
      b.hl = b:CreateTexture(nil, "HIGHLIGHT")
      b.hl:SetAllPoints()
      b.hl:SetColorTexture(1, 1, 1, 0.06)
      b.text = Kit.Text(b, { size = 11, color = "soft" })
      b.text:SetPoint("LEFT", 8, 0)
      -- an option with a texture (Bar texture's list): drawn as a strip on the right
      b.swatch = b:CreateTexture(nil, "ARTWORK")
      b.swatch:SetSize(56, 10)
      b.swatch:SetPoint("RIGHT", -8, 0)
      b:SetScript("OnClick", function(self)
        local pick = Menu.onPick
        local opt = self.option
        Menu.Close()
        if pick and opt then
          pick(opt.value)
        end
      end)
      f.rows[i] = b
    end
    local opt = options[i + f.offset]
    b.option = opt
    b.text:SetText(opt and opt.label or "")
    local on = opt and opt.value == f.value
    local row = Kit.Row()
    b.sel:SetColorTexture(row[1], row[2], row[3], on and row[4] or 0)
    Kit.SetColor(b.text, on and "white" or "soft")
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", 1, -1 - (i - 1) * Menu.ROW)
    b:SetPoint("RIGHT", -1, 0)
    b.swatch:SetShown(opt and opt.texture ~= nil)
    if opt and opt.texture then
      b.swatch:SetTexture(opt.texture)
      local c = Kit.C("good")
      b.swatch:SetVertexColor(c[1], c[2], c[3], 1)
    end
    b:Show()
    width = math.max(width, textWidth(b.text) + 24 + (opt and opt.texture and 70 or 0))
  end
  for i = n + 1, #f.rows do
    f.rows[i]:Hide()
  end
  f:SetSize(width, n * Menu.ROW + 2)
end

-- options: { { value, label }, ... }; onPick(value)
function Menu.Open(owner, options, value, onPick)
  local f = Menu.Create()
  if Menu.owner == owner and f:IsShown() then
    return Menu.Close() -- the button again: closed
  end
  Menu.owner, Menu.onPick = owner, onPick
  f.options, f.value, f.offset = options, value, 0
  f.minWidth = owner.GetWidth and owner:GetWidth() or 120
  -- measure every option once, the ones scrolled out of sight too, so the menu keeps one width while it scrolls
  f.measure = f.measure or Kit.Text(f, { size = 11 })
  f.measure:Hide()
  f.fullWidth = 0
  for _, o in ipairs(options) do
    f.measure:SetText(o.label or "")
    f.fullWidth = math.max(f.fullWidth, textWidth(f.measure) + 24 + (o.texture and 70 or 0))
  end
  for i, o in ipairs(options) do
    if o.value == value and i > Menu.MAX then
      f.offset = math.min(i - 1, #options - Menu.MAX)
    end
  end
  Menu.Draw()
  f:ClearAllPoints()
  f:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", 0, -2)
  Menu.catcher:Show()
  f:Show()
end

function Menu.Close()
  if Menu.frame then
    Menu.frame:Hide()
  end
end

-- the label of a value among options
local function labelOf(options, value)
  for _, o in ipairs(options or {}) do
    if o.value == value then
      return o.label
    end
  end
  return options and options[1] and options[1].label or ""
end
Menu.LabelOf = labelOf

-- ------------------------------------------------------------------------------------------------ settings card

local H = { check = 18, field = 24, input = 24, person = 26, buttons = 24 }

local function kindOf(r)
  if r.check ~= nil then
    return "check"
  elseif r.field ~= nil then
    return "field"
  elseif r.text ~= nil then
    return "text"
  elseif r.input ~= nil then
    return "input"
  elseif r.name ~= nil then
    return "person"
  elseif r.buttons ~= nil then
    return "buttons"
  end
end

local function send(card, r, extra)
  local ctx, p = card.ctx, card.props
  local action = r.action or (p and p.action) or "setting"
  local payload = { key = r.key }
  for k, v in pairs(extra or {}) do
    payload[k] = v
  end
  ctx:Dispatch(action, payload)
end

-- a dropdown button: the value's label and a small arrow (a texture: the fonts have no arrow glyph)
local function dropButton(parent)
  local b = Kit.Button(parent)
  b:SetHeight(24)
  b.arrow = b:CreateTexture(nil, "OVERLAY")
  b.arrow:SetSize(10, 10)
  b.arrow:SetPoint("RIGHT", -7, 0)
  b.arrow:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
  local c = Kit.C("dim")
  if b.arrow.SetVertexColor then
    b.arrow:SetVertexColor(c[1], c[2], c[3], 1)
  end
  b.label:ClearAllPoints()
  b.label:SetPoint("RIGHT", b.arrow, "LEFT", -5, 0)
  return b
end

-- what a setting does, in the game's tooltip while the mouse is over its row: the row's label as the title, the
-- tip under it (wrapped)
local function showTip(owner, title, tip)
  if not (tip and tip ~= "" and GameTooltip) then
    return
  end
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText(title or "", 1, 1, 1)
  GameTooltip:AddLine(tip, nil, nil, nil, true)
  GameTooltip:Show()
end

local function hideTip()
  if GameTooltip then
    GameTooltip:Hide()
  end
end

-- frame shows row.data's tip on hover (HookScript keeps a script the frame already has)
local function tipOn(frame, row, title)
  local hook = frame.HookScript and "HookScript" or "SetScript"
  frame[hook](frame, "OnEnter", function(self)
    local r = row.data
    if r then
      showTip(self, title(r), r.tip)
    end
  end)
  frame[hook](frame, "OnLeave", hideTip)
end

local function checkBox(row)
  local b = CreateFrame("Button", nil, row)
  b.box = CreateFrame("Frame", nil, b, "BackdropTemplate")
  b.box:SetSize(14, 14)
  b.box:SetPoint("LEFT", 0, 0)
  b.mark = b.box:CreateTexture(nil, "OVERLAY")
  b.mark:SetPoint("TOPLEFT", 3, -3)
  b.mark:SetPoint("BOTTOMRIGHT", -3, 3)
  b.label = Kit.Text(b, { size = 12, color = "soft" })
  b.label:SetPoint("LEFT", b.box, "RIGHT", 6, 0)
  b.label:SetPoint("RIGHT", 0, 0)
  function b:Draw()
    Kit.Box(self.box, "field", self.checked and "markLine" or "controlLine")
    Kit.Fill(self.mark, "mark")
    self.mark:SetShown(self.checked)
  end
  return b
end

local function newRow(card, kind)
  local row = CreateFrame("Frame", nil, card)
  row.kind = kind
  if kind == "check" then
    row.check = checkBox(row)
    row.check:SetAllPoints()
    row.check:SetScript("OnClick", function(self)
      local r = row.data
      if not r or r.off then
        return
      end
      self.checked = not self.checked
      self:Draw()
      send(card, r, { value = self.checked })
    end)
    tipOn(row.check, row, function(r)
      return r.check
    end)
  elseif kind == "field" or kind == "input" or kind == "person" then
    -- the whole row answers the mouse, so its label shows the tip too
    if row.EnableMouse then
      row:EnableMouse(true)
    end
    tipOn(row, row, function(r)
      return r.field or r.label or r.name
    end)
    row.label = Kit.Text(row, { size = 12, color = "soft" })
    row.label:SetPoint("LEFT", 0, 0)
    row.note = Kit.Text(row, { size = 11, color = "dim" })
    row.note:SetPoint("LEFT", row.label, "RIGHT", 6, 0)
    if kind == "field" then
      row.button = dropButton(row)
      row.button:SetPoint("RIGHT", 0, 0)
      tipOn(row.button, row, function(r)
        return r.field
      end)
      -- bar = true: the picked bar texture drawn as a strip left of the dropdown
      row.bar = CreateFrame("Frame", nil, row, "BackdropTemplate")
      row.bar:SetSize(56, 10)
      row.bar:SetPoint("RIGHT", row.button, "LEFT", -8, 0)
      Kit.Box(row.bar, "field", "controlLine")
      row.bar.fill = row.bar:CreateTexture(nil, "ARTWORK")
      row.bar.fill:SetPoint("TOPLEFT", 1, -1)
      row.bar.fill:SetPoint("BOTTOMRIGHT", -1, 1)
      row.button:SetScript("OnClick", function(self)
        local r = row.data
        if not r or r.off then
          return
        end
        if r.options then
          Menu.Open(self, r.options, r.value, function(value)
            send(card, r, { value = value })
          end)
        else
          send(card, r)
        end
      end)
    elseif kind == "input" then
      local box = CreateFrame("EditBox", nil, row, "BackdropTemplate")
      Kit.Box(box, "field", "controlLine")
      Kit.SetFont(box, "ui", 11)
      Kit.SetColor(box, "soft")
      box:SetTextInsets(7, 7, 0, 0)
      box:SetAutoFocus(false)
      box:SetHeight(24)
      box.hint = Kit.Text(box, { size = 11, color = "dim" })
      box.hint:SetPoint("LEFT", 7, 0)
      local function submit(self)
        local r = row.data
        if r and not r.button then
          send(card, r, { value = self:GetText() or "" })
        end
      end
      box:SetScript("OnEnterPressed", function(self)
        submit(self)
        self:ClearFocus()
      end)
      box:SetScript("OnEscapePressed", function(self)
        self:ClearFocus()
      end)
      box:SetScript("OnEditFocusLost", submit)
      box:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
      end)
      row.box = box
      row.suffix = Kit.Text(row, { size = 12, color = "soft" })
      row.go = Kit.Button(row)
      row.go:SetHeight(24)
      row.go:SetScript("OnClick", function()
        local r = row.data
        if r then
          send(card, r, { value = row.box:GetText() or "" })
          row.box:SetText("")
        end
      end)
    else
      row.status = Kit.Text(row, { size = 11, color = "dim", justify = "RIGHT" })
      row.rule = Kit.Line(row, "BOTTOM", "control")
      row.buttons = {}
    end
  elseif kind == "text" then
    row.text = Kit.Text(row, { size = 11, color = "dim", wrap = true })
    row.text:SetPoint("TOPLEFT", 0, 0)
    row.text:SetPoint("RIGHT", 0, 0)
    if row.text.SetJustifyV then
      row.text:SetJustifyV("TOP")
    end
  elseif kind == "buttons" then
    row.buttons = {}
  end
  return row
end

-- a row of buttons from the right (person rows) or the left (button rows)
local function drawButtons(card, row, list, fromRight, anchor)
  local prev
  for i, spec in ipairs(list or {}) do
    local b = row.buttons[i]
    if not b then
      b = Kit.Button(row)
      b:SetHeight(fromRight and 22 or 24)
      b:SetScript("OnClick", function(self)
        if self.variant ~= "disabled" and self.spec then
          local r = row.data
          send(card, { action = self.spec.action or r.action, key = self.spec.key or r.key }, { button = self.index })
        end
      end)
      if b.HookScript then
        b:HookScript("OnEnter", function(self)
          showTip(self, self.spec and (self.spec.label or self.spec[1]), self.spec and self.spec.tip)
        end)
        b:HookScript("OnLeave", hideTip)
      end
      row.buttons[i] = b
    end
    spec = type(spec) == "table" and spec or { label = tostring(spec) }
    b.spec, b.index = spec, i
    b.label:SetText(spec.label or spec[1] or "")
    b.variant = spec.off and "disabled" or spec.primary and "primary" or "normal"
    b:GetScript("OnLeave")(b)
    b:SetWidth(math.max(textWidth(b.label) + 20, 24))
    b:ClearAllPoints()
    if fromRight then
      b:SetPoint("RIGHT", prev or anchor, prev and "LEFT" or "RIGHT", prev and -4 or 0, 0)
    else
      b:SetPoint("LEFT", prev or row, prev and "RIGHT" or "LEFT", prev and 6 or 0, 0)
    end
    b:Show()
    prev = b
  end
  for i = #(list or {}) + 1, #row.buttons do
    row.buttons[i]:Hide()
  end
  return prev
end

local function drawRow(card, row, r, width)
  row.data = r
  local indent = r.indent and 20 or 0
  local h = H[row.kind] or 18
  row:SetAlpha(r.off and 0.45 or 1)
  if row.kind == "check" then
    row.check.checked = r.checked and true or false
    row.check.label:SetText(r.check)
    row.check:Draw()
  elseif row.kind == "field" then
    row.label:SetText(r.field)
    row.note:SetText(r.note or "")
    local label = r.options and labelOf(r.options, r.value) or r.button or ""
    row.button.label:SetText(label)
    row.button:SetWidth(math.max(90, textWidth(row.button.label) + 34))
    row.button.arrow:SetShown(r.options ~= nil)
    local texture
    for _, o in ipairs(r.bar and r.options or {}) do
      if o.value == r.value then
        texture = o.texture
      end
    end
    row.bar:SetShown(texture ~= nil)
    if texture then
      row.bar.fill:SetTexture(texture)
      local c = Kit.C("good")
      row.bar.fill:SetVertexColor(c[1], c[2], c[3], 1)
    end
  elseif row.kind == "input" then
    row.label:SetText(r.label or "")
    row.note:SetText("")
    local box = row.box
    if not (box.HasFocus and box:HasFocus()) then
      box:SetText(r.value ~= nil and tostring(r.value) or "")
    end
    box.hint:SetText(r.input or "")
    box.hint:SetShown((box:GetText() or "") == "")
    if box.SetNumeric then
      box:SetNumeric(r.numeric and true or false)
    end
    row.suffix:SetText(r.suffix or "")
    row.suffix:ClearAllPoints()
    row.suffix:SetPoint("RIGHT", 0, 0)
    row.go:SetShown(r.button ~= nil)
    row.go.label:SetText(r.button or "")
    row.go:SetWidth(math.max(textWidth(row.go.label) + 20, 24))
    row.go:ClearAllPoints()
    row.go:SetPoint("RIGHT", 0, 0)
    box:ClearAllPoints()
    if r.label then -- a short box on the right, like a dropdown
      box:SetWidth(r.width or 60)
      box:SetPoint("RIGHT", r.suffix and row.suffix or row, r.suffix and "LEFT" or "RIGHT", r.suffix and -4 or 0, 0)
    else
      box:SetPoint("LEFT", 0, 0)
      box:SetPoint("RIGHT", r.button and row.go or row, r.button and "LEFT" or "RIGHT", r.button and -6 or 0, 0)
    end
  elseif row.kind == "person" then
    row.label:SetText(r.name)
    row.note:SetText(r.note or "")
    local first = drawButtons(card, row, r.buttons, true, row)
    row.status:SetText(r.status or "")
    row.status:ClearAllPoints()
    row.status:SetPoint("RIGHT", first and row.buttons[1] or row, first and "LEFT" or "RIGHT", first and -6 or 0, 0)
  elseif row.kind == "text" then
    row.text:SetWidth(math.max(1, width - indent))
    row.text:SetText(r.text)
    h = math.max(14, textHeight(row.text))
  elseif row.kind == "buttons" then
    drawButtons(card, row, r.buttons, false)
  end
  return h, indent
end

local function layoutCard(f)
  local p = f.props
  if not p then
    return
  end
  local width = (f:GetWidth() or 0) > 0 and f:GetWidth() or p.width or 560
  local padX, padY, gap = 12, p.dense and 9 or 10, p.dense and 5 or 7
  local inner = width - 2 * padX
  local y = padY
  f.title:SetShown(p.title ~= nil)
  if p.title then
    f.title:SetText(p.title)
    f.title:ClearAllPoints()
    f.title:SetPoint("TOPLEFT", padX, -y)
    y = y + 16 + gap
  end
  local used = {}
  for i, r in ipairs(p.rows) do
    local kind = kindOf(r) or "text"
    f.pool[kind] = f.pool[kind] or {}
    used[kind] = (used[kind] or 0) + 1
    local row = f.pool[kind][used[kind]]
    if not row then
      row = newRow(f, kind)
      f.pool[kind][used[kind]] = row
    end
    local h, indent = drawRow(f, row, r, inner)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", padX + indent, -y)
    row:SetPoint("RIGHT", f, "RIGHT", -padX, 0)
    row:SetHeight(h)
    row:Show()
    y = y + h + (i < #p.rows and gap or 0)
  end
  for kind, rows in pairs(f.pool) do
    for i = (used[kind] or 0) + 1, #rows do
      rows[i]:Hide()
    end
  end
  f.natural = y + padY
end

Layout.Register("settingscard", {
  props = { title = "string?", rows = "table", dense = "boolean?", action = "string?", width = "number?" },
  create = function(parent, ctx)
    local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Kit.Box(f, "panel", "line")
    f.title = Kit.Text(f, { size = 13, color = "heading" })
    f.pool, f.ctx = {}, ctx
    f:SetScript("OnSizeChanged", function(self, w)
      if self.props and w and w > 0 and w ~= self.laidW then
        self.laidW = w
        layoutCard(self)
      end
    end)
    return f
  end,
  update = function(f, p, ctx)
    f.props, f.ctx = p, ctx
    layoutCard(f)
  end,
  size = function(f, p)
    return p.width or 560, f.natural or 0
  end,
})

-- ------------------------------------------------------------------------------------------------ scrolling column

local function scrollTo(f, y)
  local view = f:GetHeight() or 0
  local max = math.max(0, (f.contentH or 0) - view)
  y = math.max(0, math.min(max, y or 0))
  f.y = y
  if f.SetVerticalScroll then
    f:SetVerticalScroll(y)
  end
  f.bar:SetShown(max > 0)
  if max > 0 and view > 0 then
    local h = math.max(20, view * view / (view + max))
    f.bar:SetHeight(h)
    f.bar:ClearAllPoints()
    f.bar:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -(view - h) * y / max)
  end
end
ns.SettingsScrollTo = scrollTo

Layout.Register("scrollcolumn", {
  container = true,
  props = { gap = "number?", pad = "number?" },
  create = function(parent)
    local f = CreateFrame("ScrollFrame", nil, parent)
    f.child = CreateFrame("Frame", nil, f)
    f.child:SetSize(1, 1)
    if f.SetScrollChild then
      f:SetScrollChild(f.child)
    end
    f.bar = f:CreateTexture(nil, "OVERLAY")
    f.bar:SetColorTexture(1, 1, 1, 0.25)
    f.bar:SetWidth(4)
    f.bar:Hide()
    f.y = 0
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
      scrollTo(self, (self.y or 0) - delta * 40)
    end)
    return f
  end,
  update = function() end,
  content = function(f)
    return f.child
  end,
  arrange = function(child, kids, w, _, props)
    local pad, gap = props.pad or 0, props.gap or 10
    local y = pad
    local inner = w - 2 * pad - 8 -- room for the bar
    for i, kid in ipairs(kids) do
      local meta = kid.item.meta or {}
      local kh = Layout.Natural(kid, "h")
      Layout.Place(kid, child, pad, y, math.min(meta.w or inner, inner), kh)
      y = y + kh + (i < #kids and gap or 0)
    end
    child:SetSize(math.max(1, w - 8), math.max(1, y + pad))
    local f = child:GetParent()
    if f and f.bar then
      f.contentH = y + pad
      scrollTo(f, f.y)
    end
  end,
})

-- ------------------------------------------------------------------------------------------------ guide article

-- An article is a book (boards Guide, ThemeFantasyGuide): two pages side by side, one in a narrow window. What does
-- not fit on the left page goes on at the top of the right one, and what fits neither on the pages after: turned
-- with Previous, Next or the mouse wheel.
local TWO_PAGES = 760 -- narrower than this: one page at a time
local FOOT, FOOT_GAP = 24, 6 -- the line with the page numbers and the buttons, and the space over it

-- BookPages(rows, height) -> how many pages; each row = { h, gap (under it), keep? (never last on a page: a heading),
-- space? (over it, not at a page's top) } gets its page and y. A row moves to the next page whole.
function ns.BookPages(rows, height)
  local page, y = 1, 0
  for i, r in ipairs(rows) do
    local over = y > 0 and r.space or 0
    local need, j = over + r.h, i
    while rows[j].keep and rows[j + 1] do -- a heading needs room for what it heads
      need = need + rows[j].gap + (rows[j + 1].space or 0) + rows[j + 1].h
      j = j + 1
    end
    if y > 0 and y + need > height then
      page, y, over = page + 1, 0, 0
    end
    r.page, r.y = page, y + over
    y = r.y + r.h + r.gap
  end
  return page
end

-- the margins and text sizes: a parchment page has worn edges and a fold
local function bookSizes()
  if Kit.theme.pageTint then
    return { x = 40, top = 26, bottom = 40, fold = 72, title = 20, heading = 15, text = 13, line = 5 }
  end
  return { x = 18, top = 14, bottom = 12, fold = 36, title = 16, heading = 13, text = 12, line = 3 }
end

-- a text with its slash commands as links, dark on parchment
local function linked(text)
  local Help = ns.Help
  if not (Help and Help.LinkCommands) then
    return text
  end
  text = Help.LinkCommands(text)
  if Kit.theme.pageTint then
    text = text:gsub("|cff" .. Help.CODE_COLOR, "|cff" .. Kit.Hex("pageLink"))
  end
  return text
end

local function pageText(page, size, spacing)
  local t = Kit.Text(page, { size = size, color = "pageText", wrap = true })
  if t.SetSpacing then
    t:SetSpacing(spacing)
  end
  if t.SetJustifyV then
    t:SetJustifyV("TOP")
  end
  return t
end

-- the article's rows, each object made and measured at a page's width w
local function articleRows(f, p, w, size)
  local page, rows = f.page, {}
  local used = { p = 0, h = 0, buttons = 0, li = 0 }
  local function pooled(kind, make)
    used[kind] = used[kind] + 1
    local list = f.pools[kind]
    local obj = list[used[kind]]
    if not obj then
      obj = make()
      list[used[kind]] = obj
    end
    obj:ClearAllPoints()
    return obj
  end
  local function add(obj, h, gap, more)
    local r = more or {}
    r.obj, r.h, r.gap = obj, h, gap
    rows[#rows + 1] = r
  end
  f.title:SetText(p.title)
  f.title:SetWidth(w)
  local ruled = Kit.theme.pageTint and 12 or 0
  add(f.title, math.max(size.title, textHeight(f.title)) + ruled, 8, { keep = true })
  for i, b in ipairs(p.blocks) do
    if b.p or b.links then
      local fs = pooled("p", function()
        return pageText(page, size.text, size.line)
      end)
      local text
      if b.links then
        local parts = {}
        for j, l in ipairs(b.links) do
          parts[j] = ("|Hameguide:%s|h%s|h"):format(l.key, Kit.Color("pageLink", l.label))
        end
        text = table.concat(parts, Kit.Color("pageDim", "  ·  "))
      else
        text = linked(b.p)
      end
      fs:SetWidth(w)
      fs:SetText(text)
      add(fs, math.max(14, textHeight(fs)), 8)
    elseif b.li then
      -- a list entry: a small square in the heading colour, the text hanging in from it, a leading term set off
      local row = pooled("li", function()
        local t = pageText(page, size.text, size.line)
        t.dot = page:CreateTexture(nil, "ARTWORK")
        t.dot:SetSize(4, 4)
        t.dot:SetPoint("TOPLEFT", t, "TOPLEFT", -11, -5)
        return t
      end)
      Kit.Fill(row.dot, "pageHeading")
      local text = linked(b.li)
      row:SetWidth(w - 14)
      -- a term that is a command is its link, in the command colour
      row:SetText(b.term and (Kit.Color("pageStrong", linked(b.term)) .. "  " .. text) or text)
      -- the last entry leaves a paragraph's gap under the list
      local nextBlock = p.blocks[i + 1]
      add(
        row,
        math.max(14, textHeight(row)),
        (nextBlock and nextBlock.li) and size.line + 3 or size.line + 6,
        { x = 14 }
      )
    elseif b.h then
      local fs = pooled("h", function()
        return Kit.Text(page, { size = size.heading, color = "pageHeading", wrap = true })
      end)
      fs:SetWidth(w)
      fs:SetText(b.h)
      add(fs, math.max(size.heading, textHeight(fs)), 6, { keep = true, space = 4 })
    elseif b.buttons then
      local holder = pooled("buttons", function()
        local hf = CreateFrame("Frame", nil, page)
        hf.list = {}
        return hf
      end)
      holder:SetSize(w, 24)
      local prev
      for j, spec in ipairs(b.buttons) do
        local btn = holder.list[j]
        if not btn then
          btn = Kit.Button(holder)
          btn:SetHeight(24)
          btn:SetScript("OnClick", function(self)
            if self.spec and self.spec.action then
              f.ctx:Dispatch(self.spec.action, self.spec.payload)
            end
          end)
          holder.list[j] = btn
        end
        btn.spec = spec
        btn.label:SetText(spec.label)
        btn.variant = "normal"
        btn:GetScript("OnLeave")(btn)
        btn:SetWidth(textWidth(btn.label) + 20)
        btn:ClearAllPoints()
        btn:SetPoint("LEFT", prev or holder, prev and "RIGHT" or "LEFT", prev and 6 or 0, 0)
        btn:Show()
        prev = btn
      end
      for j = #b.buttons + 1, #holder.list do
        holder.list[j]:Hide()
      end
      add(holder, 24, 10)
    elseif b.example then
      local id = tostring(p.key) .. ":" .. i
      local e = f.examples[id]
      local make = ns.Help and ns.Help.EXAMPLES and ns.Help.EXAMPLES[b.example]
      if not e and make then
        local ok, made = pcall(make, page)
        e = ok and made or nil
        f.examples[id] = e or false
      end
      if e then
        e:ClearAllPoints()
        e:SetWidth(w)
        if e.Fit then
          e:Fit(w) -- its height at this width
        end
        local eh = e.GetHeight and e:GetHeight() or 0
        add(e, type(eh) == "number" and eh or 0, 10)
      end
    end
  end
  return rows
end

local function articleLayout(f)
  local p = f.props
  if not p then
    return
  end
  local size = bookSizes()
  local width, height = f:GetWidth() or 0, f:GetHeight() or 0
  width, height = width > 0 and width or 860, height > 0 and height or 540
  local per = width >= TWO_PAGES and 2 or 1
  local w = math.floor((width - 2 * size.x - (per - 1) * size.fold) / per)
  local page = f.page
  page:SetSize(width, height)
  if f.sheet and f.sheet.Pages then
    f.sheet.Pages(per)
  end
  for _, list in pairs(f.pools) do
    for _, obj in ipairs(list) do
      obj:Hide()
      if obj.dot then
        obj.dot:Hide()
      end
    end
  end
  for _, e in pairs(f.examples) do
    if e then
      e:Hide()
    end
  end
  local rows = articleRows(f, p, w, size)
  local total = ns.BookPages(rows, height - size.top - size.bottom - FOOT - FOOT_GAP)
  -- the pages that hold the row the reader was at, also after the window's size changed
  local at = rows[math.min(f.at or 1, #rows)]
  local left = math.floor((at.page - 1) / per) * per + 1
  f.left, f.per, f.total, f.rows = left, per, total, rows
  f.title:Hide()
  f.rule:Hide()
  for _, r in ipairs(rows) do
    local side = r.page - left
    if side >= 0 and side < per then
      r.obj:ClearAllPoints()
      r.obj:SetPoint("TOPLEFT", page, "TOPLEFT", size.x + side * (w + size.fold) + (r.x or 0), -size.top - r.y)
      r.obj:Show()
      if r.obj.dot then
        r.obj.dot:Show()
      end
      if r.obj == f.title and Kit.theme.pageTint then
        f.rule:ClearAllPoints()
        f.rule:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -8)
        f.rule:SetSize(w, 1)
        f.rule:Show()
      end
    else
      r.obj:Hide()
    end
  end
  -- the foot: Previous, each page's number, Next
  local function foot(obj, point, x)
    obj:ClearAllPoints()
    obj:SetPoint(point, page, "BOTTOMLEFT", x, size.bottom)
  end
  local last = left + per - 1 >= total
  foot(f.prev, "BOTTOMLEFT", size.x)
  foot(f.next, "BOTTOMRIGHT", width - size.x)
  for _, b in ipairs({ f.prev, f.next }) do
    -- measured and drawn with the page, as the article's own buttons are: made earlier, neither can be relied on
    b:SetFrameLevel(page:GetFrameLevel() + 5)
    b:Fit(60, 24)
    b:Look()
  end
  f.prev:SetShown(left > 1)
  f.next:SetShown(not last)
  for side = 0, 1 do
    local n, number = left + side, f.numbers[side + 1]
    local shown = side < per and n <= total
    number:SetShown(shown)
    if shown then
      foot(number, "BOTTOM", size.x + side * (w + size.fold) + w / 2)
      number:SetHeight(FOOT) -- level with the buttons
      -- the total stands on the last number shown
      number:SetText((side == per - 1 or n == total) and L["%d of %d"]:format(n, total) or tostring(n))
    end
  end
end

-- by: 1 the pages after, -1 those before
local function turnPage(f, by)
  if not f.rows then
    return
  end
  local to = f.left + by * f.per
  if to < 1 or to > f.total then
    return
  end
  for i, r in ipairs(f.rows) do
    if r.page >= to then
      f.at = i
      break
    end
  end
  articleLayout(f)
end

-- Previous and Next: buttons in the page's corners, there only when there is a page to turn to
local function turnButton(f, label, by)
  local b = Kit.Button(f.page)
  b.label:SetText(label)
  b:SetSize(60, FOOT)
  b:SetScript("OnClick", function()
    turnPage(f, by)
  end)
  return b
end

Layout.Register("guidearticle", {
  props = { key = "string?", title = "string", blocks = "table", action = "string?" },
  create = function(parent, ctx)
    local size = bookSizes()
    local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Kit.Page(holder)
    local f = CreateFrame("Frame", nil, holder)
    if holder.page then
      f:SetFrameLevel(holder.page:GetFrameLevel() + 1) -- over the parchment
    end
    f:SetPoint("TOPLEFT", 1, -1)
    f:SetPoint("BOTTOMRIGHT", -1, 1)
    f.sheet = holder.page
    f.page = CreateFrame("Frame", nil, f)
    f.page:SetPoint("TOPLEFT")
    f.page:SetSize(1, 1)
    f.at, f.ctx = 1, ctx
    f.pools = { p = {}, h = {}, buttons = {}, li = {} }
    f.examples = {}
    f.title = Kit.Text(f.page, { size = size.title, color = "pageHeading", wrap = true })
    f.rule = f.page:CreateTexture(nil, "ARTWORK")
    if Kit.theme.pageTint then
      Kit.Fill(f.rule, "pageMark")
    end
    f.prev = turnButton(f, "\226\128\185 " .. L["Previous"], -1)
    f.next = turnButton(f, L["Next"] .. " \226\128\186", 1)
    f.numbers = {}
    for i = 1, 2 do
      f.numbers[i] = Kit.Text(f.page, { size = 13, color = "pageText", justify = "CENTER" })
    end
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
      turnPage(self, delta > 0 and -1 or 1)
    end)
    f:SetScript("OnSizeChanged", function(self)
      articleLayout(self)
    end)
    -- links in the text: slash commands go to the chat box, articles open, item names are the game's links
    local page = f.page
    W.EnableLinks(page)
    page:SetScript("OnHyperlinkClick", function(_, link)
      local Help = ns.Help
      local cmd = Help and Help.LinkedCommand and Help.LinkedCommand(link)
      if cmd then
        Help.PrefillChat(cmd)
        return
      end
      local key = type(link) == "string" and link:match("^ameguide:(.+)$")
      if key and f.props then
        f.ctx:Dispatch(f.props.action or "article", { key = key })
      elseif W.LinkKey and W.LinkKey(link) then
        W.ItemLinkClicked(W.LinkKey(link))
      end
    end)
    page:HookScript("OnHyperlinkEnter", function(self, link)
      local cmd = ns.Help and ns.Help.LinkedCommand and ns.Help.LinkedCommand(link)
      if cmd and GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_CURSOR")
        GameTooltip:SetText(cmd, 1, 1, 1)
        GameTooltip:AddLine(L["Click to put it in your chat box"], nil, nil, nil, true)
        GameTooltip:Show()
      end
    end)
    page:HookScript("OnHyperlinkLeave", function()
      if GameTooltip then
        GameTooltip:Hide()
      end
    end)
    holder.scroll = f
    return holder
  end,
  update = function(holder, p, ctx)
    local f = holder.scroll
    if f.props and f.props.key ~= p.key then
      f.at = 1 -- another article opens at its first page
    end
    f.props, f.ctx = p, ctx
    articleLayout(f)
  end,
})

-- ------------------------------------------------------------------------------------------------ notice list

-- the actionlist, with each row a button: a click on a row dispatches rowAction {key = row.key}
local base = Layout.Get("actionlist")
if base then
  local props = {}
  for k, v in pairs(base.props) do
    props[k] = v
  end
  props.rowAction = "string?"
  Layout.Register("noticelist", {
    props = props,
    create = base.create,
    update = function(f, p, ctx)
      base.update(f, p, ctx)
      f.props = p
      for _, r in ipairs(f.rows) do
        if not r.noticeClick then
          r.noticeClick = true
          local function click()
            if r.data and f.props and f.props.rowAction then
              ctx:Dispatch(f.props.rowAction, { key = r.data.key })
            end
          end
          r:SetScript("OnClick", click)
          r.hover = r:CreateTexture(nil, "HIGHLIGHT")
          r.hover:SetAllPoints()
          r.hover:SetColorTexture(1, 1, 1, 0.04)
          -- the text over the row takes the mouse for its item links; a click there opens the row too
          if r.text and r.text.HookScript then
            r.text:HookScript("OnMouseUp", click)
          end
        end
      end
    end,
    size = base.size,
  })
end
