-- The pieces Fight Review's window is made of, drawn with the shared look (Libs/EvanionUI/Kit.lua).
--   Parts.Button(parent, label, fn)      a flat button: b:SetLabel, b:SetOn(picked), b:SetOff(can't be pressed)
--   Parts.Tile(parent)                   a figure: t:Set(label, value, note, good)
--   Parts.Table(parent, cols, onSort?)   rows under fixed headings, scrolled with the wheel; t:Set(rows, picked)
--     cols: { { label, share of the width, "LEFT" | "RIGHT", key? }, ... }
--     row:  { cells = { text | { text, spell = id } | { text, bar = 0-1, color? } | { icons = { icon, ... } }, ... },
--       click = fn, tip = fn }
--     icon: { items = { the item, or those it can be }, spell?, text? }: its tooltip is the game's own for one item
--   Parts.Spell(id) -> its name, its icon        Parts.Class(class, text) -> text in the class's colour
--   Parts.Number(n), Parts.Clock(seconds)
local _, ns = ...

local Kit = ns.Kit
local Parts = {}
ns.Parts = Parts

local ROW, HEAD = 25, 24

function Parts.Number(n)
  if n >= 1e6 then
    return ("%.2fM"):format(n / 1e6)
  elseif n >= 1e4 then
    return ("%.1fk"):format(n / 1e3)
  end
  local s = ("%d"):format(n + 0.5)
  return #s > 3 and s:sub(1, -4) .. "," .. s:sub(-3) or s
end

function Parts.Clock(s)
  s = math.floor(s)
  return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end

local MELEE = { [0] = true, [6603] = true }
function Parts.Spell(id)
  if not id or MELEE[id] then
    return "Melee", 132349
  end
  local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
  local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
  return name or ("Spell " .. id), icon or 134400
end

function Parts.ClassColor(class)
  local c = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
  if c then
    return { c.r, c.g, c.b, 1 }
  end
  return Kit.C("text")
end

function Parts.Class(class, text)
  local c = Parts.ClassColor(class)
  return ("|cff%02x%02x%02x%s|r"):format(c[1] * 255 + 0.5, c[2] * 255 + 0.5, c[3] * 255 + 0.5, text)
end

function Parts.Button(parent, label, fn)
  local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
  b.label = Kit.Text(b, { size = 12, justify = "CENTER", color = "soft" })
  b.label:SetPoint("CENTER")
  function b:Draw()
    local lit = self.on or self.hot and not self.off
    Kit.Box(self, self.on and Kit.Accent() or "control", lit and "frameLit" or "controlLine")
    if self.on then
      local a = Kit.Accent()
      self:SetBackdropColor(a[1] * 0.55, a[2] * 0.55, a[3] * 0.55, 1)
    end
    Kit.SetColor(self.label, lit and "white" or "soft")
    self:SetAlpha(self.off and 0.45 or 1)
  end
  function b:SetLabel(text)
    self.label:SetText(text)
    self:SetSize(math.max(24, math.ceil(self.label:GetStringWidth() or 0) + 20), 24)
  end
  function b:SetOn(on)
    self.on = on
    self:Draw()
  end
  function b:SetOff(off)
    self.off = off
    self:EnableMouse(not off)
    self:Draw()
  end
  b:SetScript("OnEnter", function(self)
    self.hot = true
    self:Draw()
  end)
  b:SetScript("OnLeave", function(self)
    self.hot = false
    self:Draw()
  end)
  b:SetScript("OnClick", fn)
  b:SetLabel(label)
  b:Draw()
  return b
end

function Parts.Tile(parent)
  local t = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  Kit.Box(t, "panel", "line")
  t:SetHeight(54)
  t.label = Kit.Text(t, { size = 11, color = "dim" })
  t.label:SetPoint("TOPLEFT", 10, -8)
  t.value = Kit.Text(t, { size = 16, bold = true })
  t.value:SetPoint("BOTTOMLEFT", 10, 9)
  t.note = Kit.Text(t, { size = 11, color = "dim" })
  t.note:SetPoint("BOTTOMLEFT", t.value, "BOTTOMRIGHT", 8, 1)
  function t:Set(label, value, note, good)
    self.label:SetText(label)
    self.value:SetText(value)
    self.note:SetText(note or "")
    Kit.SetColor(self.note, good == nil and "dim" or good and "up" or "down")
  end
  return t
end

local function makeRow(t)
  local r = CreateFrame("Button", nil, t)
  r:SetHeight(ROW)
  r.bg = r:CreateTexture(nil, "BACKGROUND")
  r.bg:SetAllPoints()
  r.hl = r:CreateTexture(nil, "HIGHLIGHT")
  r.hl:SetAllPoints()
  r.hl:SetColorTexture(1, 1, 1, 0.05)
  Kit.Line(r, "BOTTOM", "lineSoft")
  r.cells = {}
  for j, col in ipairs(t.cols) do
    local c = { text = Kit.Text(r, { size = 12, color = j == 1 and "text" or "soft", justify = col[3] or "LEFT" }) }
    c.icon = r:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(16, 16)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.groove = r:CreateTexture(nil, "BORDER")
    Kit.Fill(c.groove, "groove")
    c.bar = r:CreateTexture(nil, "ARTWORK")
    r.cells[j] = c
  end
  r:SetScript("OnClick", function(self)
    if self.row and self.row.click then
      self.row.click()
    end
  end)
  r:SetScript("OnEnter", function(self)
    local tip = self.row and self.row.tip
    if tip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      tip(GameTooltip)
      GameTooltip:Show()
    end
  end)
  r:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  r:EnableMouseWheel(true)
  r:SetScript("OnMouseWheel", function(_, delta)
    t:Scroll(-delta * 3)
  end)
  return r
end

-- iconTip(tip, i) says what an icon is: the game's own tooltip when it can only be one item, else those it can be
local function iconTip(tip, i)
  local items = i.items
  if #items == 1 and tip.SetItemByID then
    return tip:SetItemByID(items[1])
  end
  tip:SetText(i.text or i.spell and (Parts.Spell(i.spell)) or "?", 1, 1, 1)
  if #items > 1 then
    tip:AddLine("One of these:", 0.6, 0.62, 0.66)
    for _, item in ipairs(items) do
      local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item)
      local art = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
      if name then
        tip:AddLine((art and ("|T%s:14|t "):format(art) or "") .. name, 1, 1, 1)
      elseif C_Item and C_Item.RequestLoadItemDataByID then
        C_Item.RequestLoadItemDataByID(item) -- the game has not loaded it yet: it is there the next time
      end
    end
  end
end

local function makeIcon(r)
  local b = CreateFrame("Button", nil, r)
  b:SetSize(20, 20)
  b.art = b:CreateTexture(nil, "ARTWORK")
  b.art:SetAllPoints()
  b.art:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    iconTip(GameTooltip, self.shows)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function()
    GameTooltip:Hide()
  end)
  b:SetScript("OnClick", function(self) -- Shift-click links the item in chat; any other click is the row's
    local item = #self.shows.items == 1 and self.shows.items[1]
    local link = item and C_Item and C_Item.GetItemInfo and select(2, C_Item.GetItemInfo(item))
    if not (link and HandleModifiedItemClick and HandleModifiedItemClick(link)) and r.row and r.row.click then
      r.row.click()
    end
  end)
  return b
end

local function drawIcons(r, c, icons, left)
  c.icons = c.icons or {}
  for n, i in ipairs(icons or {}) do
    local b = c.icons[n] or makeIcon(r)
    c.icons[n], b.shows = b, i
    local item = i.items[1]
    local art = item and C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(item)
    b.art:SetTexture(art or i.spell and select(2, Parts.Spell(i.spell)) or 134400)
    b:ClearAllPoints()
    b:SetPoint("LEFT", r, "LEFT", left + (n - 1) * 24, 0)
    b:Show()
  end
  for n = #(icons or {}) + 1, #c.icons do
    c.icons[n]:Hide()
  end
end

local function drawCell(r, c, cell, x, w)
  local info = type(cell) == "table" and cell or nil
  local left = x + 8
  c.text:SetText(info and (info[1] or "") or cell or "")
  drawIcons(r, c, info and info.icons, left)
  c.icon:SetShown(info ~= nil and info.spell ~= nil)
  if info and info.spell then
    c.icon:SetTexture((select(2, Parts.Spell(info.spell))))
    c.icon:ClearAllPoints()
    c.icon:SetPoint("LEFT", r, "LEFT", left, 0)
    left = left + 22
  end
  local bar = info and info.bar
  c.groove:SetShown(bar ~= nil)
  c.bar:SetShown(bar ~= nil and bar > 0)
  if bar then
    c.groove:ClearAllPoints()
    c.groove:SetPoint("LEFT", r, "LEFT", left, 0)
    c.groove:SetSize(math.max(1, w - 16), 15)
    c.bar:ClearAllPoints()
    c.bar:SetPoint("LEFT", c.groove, "LEFT", 0, 0)
    c.bar:SetSize(math.max(1, (w - 16) * math.min(1, bar)), 15)
    local a = info.color or Kit.Accent()
    c.bar:SetColorTexture(a[1], a[2], a[3], 0.5)
  end
  c.text:SetJustifyH(bar and "RIGHT" or c.justify)
  c.text:ClearAllPoints()
  c.text:SetPoint("LEFT", r, "LEFT", left, 0)
  c.text:SetWidth(math.max(1, x + w - 8 - left - (bar and 5 or 0)))
end

function Parts.Table(parent, cols, onSort)
  local t = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  Kit.Box(t, "panel", "line")
  t.cols, t.rows, t.lines, t.offset, t.heads = cols, {}, {}, 0, {}
  for j, col in ipairs(cols) do
    local h = CreateFrame("Button", nil, t)
    h:SetHeight(HEAD)
    h.text = Kit.Text(h, { size = 11, color = "dim", justify = col[3] or "LEFT" })
    h.text:SetPoint("LEFT", 8, 0)
    h.text:SetPoint("RIGHT", -8, 0)
    h.text:SetText(col[1])
    h:EnableMouse(onSort ~= nil and col[4] ~= nil)
    h:SetScript("OnClick", function()
      onSort(col[4])
    end)
    t.heads[j] = h
  end
  t.empty = Kit.Text(t, { size = 12, color = "dim" })
  t.empty:SetPoint("TOPLEFT", 8, -HEAD - 8)
  t.thumb = t:CreateTexture(nil, "OVERLAY")
  Kit.Fill(t.thumb, "controlLine")
  t.thumb:SetWidth(5)
  t:EnableMouseWheel(true)
  t:SetScript("OnMouseWheel", function(self, delta)
    self:Scroll(-delta * 3)
  end)

  function t:Fits()
    return math.max(1, math.floor(((self:GetHeight() or 0) - HEAD - 2) / ROW))
  end
  function t:Scroll(by)
    local last = math.max(0, #self.rows - self:Fits())
    self.offset = math.max(0, math.min(last, self.offset + by))
    self:Draw()
  end
  function t:Draw()
    local fits, wide = self:Fits(), math.max(1, (self:GetWidth() or 0) - 9)
    local at = {}
    local x = 1
    for j, col in ipairs(self.cols) do
      at[j] = { x, wide * col[2] / 100 }
      self.heads[j]:ClearAllPoints()
      self.heads[j]:SetPoint("TOPLEFT", x, -1)
      self.heads[j]:SetWidth(at[j][2])
      x = x + at[j][2]
    end
    for i = 1, math.max(fits, #self.lines) do
      local row = i <= fits and self.rows[i + self.offset] or nil
      local r = self.lines[i]
      if row and not r then
        r = makeRow(self)
        r:SetPoint("TOPLEFT", 1, -HEAD - (i - 1) * ROW)
        r:SetPoint("RIGHT", self, "RIGHT", -8, 0)
        for j, c in ipairs(r.cells) do
          c.justify = self.cols[j][3] or "LEFT"
        end
        self.lines[i] = r
      end
      if r then
        r:SetShown(row ~= nil)
        r.row = row
        if row then
          Kit.Fill(r.bg, row.picked and "picked" or "row")
          for j, c in ipairs(r.cells) do
            drawCell(r, c, row.cells[j], at[j][1] - 1, at[j][2])
          end
        end
      end
    end
    local more = #self.rows > fits
    self.thumb:SetShown(more)
    if more then
      local room = (self:GetHeight() or 0) - HEAD - 2
      local h = math.max(16, room * fits / #self.rows)
      self.thumb:SetHeight(h)
      self.thumb:ClearAllPoints()
      self.thumb:SetPoint("TOPRIGHT", -2, -HEAD - (room - h) * self.offset / (#self.rows - fits))
    end
  end
  -- another list starts at its top; the same one (key) stays where it was scrolled to
  function t:Set(rows, key, none)
    if key ~= self.key then
      self.offset, self.key = 0, key
    end
    self.rows = rows
    self.empty:SetText(#rows == 0 and (none or "Nothing here.") or "")
    self:Scroll(0)
  end
  t:SetScript("OnSizeChanged", function(self)
    self:Scroll(0)
  end)
  return t
end
