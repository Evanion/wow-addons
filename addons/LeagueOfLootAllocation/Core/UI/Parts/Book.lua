-- guidebook  { title, sections = { { title, { point, ... } }, ... } }     the Guide as a book (boards "Guide",
--            "GuideCards"): two facing pages. The first is the contents, each section a link with its page number.
--            What does not fit on a page goes on at the top of the next one; Previous, Next and the mouse wheel turn
--            two pages at a time, and Contents goes back to the first. A point that starts with "- " belongs to the
--            one over it: set in, with a dim square.
local _, ns = ...

local Layout, Kit = ns.Layout, ns.Kit

local FOOT, FOOT_GAP = 24, 6 -- the line with the page numbers and the buttons, and the space over it
local INDENT, SUB = 14, 14 -- a point's text from its square's left, and a sub-point from the page's

local function textHeight(fs, least)
  local h = fs:GetStringHeight()
  return math.max(least, math.ceil(type(h) == "number" and h or 0))
end

local function pageText(f, size, color, spacing)
  local fs = Kit.Text(f, { size = size, color = color, wrap = true })
  fs:SetJustifyV("TOP")
  if spacing then
    fs:SetSpacing(spacing)
  end
  return fs
end

-- the sections as rows at a page's width, made once for each width (the text of the Guide does not change)
local function measure(f, w, size)
  if f.measured == w then
    return
  end
  f.measured = w
  local made = f.rows == nil
  f.rows = f.rows or {}
  local n = 0
  local function row(text, at, more)
    n = n + 1
    local r = f.rows[n]
    if made then
      r = more
      r.fs = more.keep and pageText(f, size.heading, "pageHeading") or pageText(f, size.text, "pageText", size.line)
      r.fs:SetText(text)
      if not more.keep then
        r.dot = f:CreateTexture(nil, "ARTWORK")
        r.dot:SetSize(4, 4)
        r.dot:SetPoint("TOPLEFT", r.fs, "TOPLEFT", -INDENT, -5)
        Kit.Fill(r.dot, at > INDENT and "pageDim" or "pageHeading")
      end
      f.rows[n] = r
    end
    r.x = at
    r.fs:SetWidth(w - at)
    r.h = textHeight(r.fs, more.keep and size.heading or size.text)
  end
  for i, section in ipairs(f.props.sections) do
    row(section[1], 0, { keep = true, space = 6, gap = 6, section = i })
    for _, point in ipairs(section[2]) do
      local sub = point:match("^%- (.*)")
      row(sub or point, INDENT + (sub and SUB or 0), { gap = size.line + 3 })
    end
  end
end

local function hide(f)
  for _, r in ipairs(f.rows) do
    r.fs:Hide()
    if r.dot then
      r.dot:Hide()
    end
  end
  for _, link in ipairs(f.links) do
    link:Hide()
  end
  f.title:Hide()
  f.rule:Hide()
end

-- the contents, on the first page
local function contents(f, w, height, size, first)
  f.title:SetWidth(w)
  f.title:SetPoint("TOPLEFT", f, "TOPLEFT", size.x, -size.top)
  f.title:Show()
  local y = size.title + 12
  if Kit.theme.pageTint then
    f.rule:SetPoint("TOPLEFT", f, "TOPLEFT", size.x, -size.top - size.title - 8)
    f.rule:SetSize(w, 1)
    f.rule:Show()
    y = y + 6
  end
  local step = math.min(23, math.floor((height - y) / #f.links))
  for i, link in ipairs(f.links) do
    link:SetPoint("TOPLEFT", f, "TOPLEFT", size.x, -size.top - y - (i - 1) * step)
    link:SetSize(w, step)
    link.page = first[i]
    link.number:SetText(tostring(first[i]))
    link:Show()
  end
end

local function draw(f)
  if not f.props then
    return
  end
  local size = Kit.BookSizes()
  local width, height = f:GetWidth() or 0, f:GetHeight() or 0
  if width < 200 or height < 200 then
    return -- not laid out yet
  end
  local w = math.floor((width - 2 * size.x - size.fold) / 2)
  local room = height - size.top - size.bottom - FOOT - FOOT_GAP
  measure(f, w, size)
  f.total = 1 + Kit.BookPages(f.rows, room)
  local left = math.min(f.left or 1, f.total)
  left = left - (left + 1) % 2 -- the left page is an odd one
  f.left = left
  hide(f)
  local first = {}
  for _, r in ipairs(f.rows) do
    local page = r.page + 1 -- after the contents
    if r.section then
      first[r.section] = page
    end
    if page == left or page == left + 1 then
      r.fs:SetPoint("TOPLEFT", f, "TOPLEFT", size.x + (page - left) * (w + size.fold) + r.x, -size.top - r.y)
      r.fs:Show()
      if r.dot then
        r.dot:Show()
      end
    end
  end
  if left == 1 then
    contents(f, w, room, size, first)
  end
  -- the foot
  for side = 0, 1 do
    local n, number = left + side, f.numbers[side + 1]
    number:SetPoint("BOTTOM", f, "BOTTOMLEFT", size.x + side * (w + size.fold) + w / 2, size.bottom)
    number:SetHeight(FOOT) -- level with the buttons
    number:SetText((side == 1 or n == f.total) and ("%d of %d"):format(n, f.total) or tostring(n))
    number:SetShown(n <= f.total)
  end
  f.prev:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", size.x, size.bottom)
  f.contents:SetPoint("LEFT", f.prev, "RIGHT", 6, 0)
  f.next:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -size.x, size.bottom)
  for _, b in ipairs({ f.prev, f.contents, f.next }) do
    f.button.update(b, b.props) -- measured and painted with the page
    b:SetSize(f.button.size(b, b.props))
  end
  f.prev:SetShown(left > 1)
  f.contents:SetShown(left > 1)
  f.next:SetShown(left + 1 < f.total)
end

-- the page to show; past either end nothing turns
local function open(f, page)
  if f.total and page >= 1 and page <= f.total then
    f.left = page
    draw(f)
  end
end

local function link(f, title)
  local b = CreateFrame("Button", nil, f)
  local size = Kit.BookSizes().text
  b.label = Kit.Text(b, { size = size, color = "pageLink" })
  b.label:SetPoint("LEFT")
  b.label:SetText(title)
  b.number = Kit.Text(b, { size = size, color = "pageDim", justify = "RIGHT" })
  b.number:SetPoint("RIGHT")
  b:SetScript("OnClick", function(self)
    open(f, self.page)
  end)
  b:SetScript("OnEnter", function(self)
    Kit.SetColor(self.label, "pageHeading")
  end)
  b:SetScript("OnLeave", function(self)
    Kit.SetColor(self.label, "pageLink")
  end)
  return b
end

Layout.Register("guidebook", {
  props = { title = "string", sections = "table" },
  create = function(parent)
    local holder = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    Kit.Page(holder)
    local f = CreateFrame("Frame", nil, holder)
    f:SetPoint("TOPLEFT", 1, -1)
    f:SetPoint("BOTTOMRIGHT", -1, 1)
    if holder.page then
      f:SetFrameLevel(holder.page:GetFrameLevel() + 1) -- over the parchment
    end
    holder.book = f
    local size = Kit.BookSizes()
    f.title = pageText(f, size.title, "pageHeading")
    f.rule = f:CreateTexture(nil, "ARTWORK")
    Kit.Fill(f.rule, "pageMark")
    f.links, f.numbers = {}, {}
    for i = 1, 2 do
      f.numbers[i] = Kit.Text(f, { size = size.text, color = "pageText", justify = "CENTER" })
    end
    f.button = Layout.Get("button")
    local function button(label, to)
      local b = f.button.create(f)
      b.props = { label = label }
      b:SetFrameLevel(f:GetFrameLevel() + 5)
      b:SetScript("OnClick", function()
        open(f, to())
      end)
      return b
    end
    f.prev = button("\226\128\185 Previous", function()
      return f.left - 2
    end)
    f.next = button("Next \226\128\186", function()
      return f.left + 2
    end)
    f.contents = button("Contents", function()
      return 1
    end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(self, delta)
      open(self, (self.left or 1) + (delta > 0 and -2 or 2))
    end)
    f:SetScript("OnSizeChanged", draw)
    return holder
  end,
  update = function(holder, p)
    local f = holder.book
    f.props = p
    f.title:SetText(p.title)
    for i, section in ipairs(p.sections) do
      f.links[i] = f.links[i] or link(f, section[1])
    end
    draw(f)
  end,
})
