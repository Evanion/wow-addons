-- The Guide's article as a book (Core/UI/Parts/Settings.lua): what overflows a page goes on at the top of the next
-- one, and what fits neither page is turned to.
local wow = require("spec.helpers.wow")
local addon = require("spec.helpers.addon")

describe("Guide book", function()
  local ns

  before_each(function()
    wow.install()
    _G.AME_DB = { settings = {} }
    ns = addon.load({
      "Core/Init.lua",
      "Core/Settings.lua",
      "Core/ItemCache.lua",
      "Libs/EvanionUI/Themes.lua",
      "Core/UI/Tokens.lua",
      "Libs/EvanionUI/Kit.lua",
      "Libs/EvanionUI/Skin.lua",
      "Core/UI/Kit.lua",
      "Core/UI/Layout.lua",
      "Core/UI/Widgets.lua",
      "Core/UI/Help.lua",
      "Core/UI/DataTable.lua",
      "Core/UI/Parts/Primitives.lua",
      "Core/UI/Parts/Chrome.lua",
      "Core/UI/Parts/Composites.lua",
      "Core/UI/Parts/Settings.lua",
      "Core/Sound.lua",
      "Core/UI/App.lua",
      "Core/UI/Screens/Settings.lua",
    })
  end)

  describe("BookPages", function()
    it("goes on at the top of the next page when a row does not fit", function()
      local rows = { { h = 40, gap = 10 }, { h = 40, gap = 10 }, { h = 40, gap = 10 } }
      assert.are.equal(2, ns.Kit.BookPages(rows, 100))
      assert.are.same({ 1, 0 }, { rows[1].page, rows[1].y })
      assert.are.same({ 1, 50 }, { rows[2].page, rows[2].y })
      assert.are.same({ 2, 0 }, { rows[3].page, rows[3].y })
    end)

    it("moves a heading along with what it heads, without the space over it", function()
      local rows = { { h = 60, gap = 10 }, { h = 15, gap = 5, keep = true, space = 4 }, { h = 40, gap = 10 } }
      assert.are.equal(2, ns.Kit.BookPages(rows, 100))
      assert.are.same({ 2, 0 }, { rows[2].page, rows[2].y })
      assert.are.same({ 2, 20 }, { rows[3].page, rows[3].y })
    end)

    it("gives a row taller than a page a page of its own", function()
      local rows = { { h = 20, gap = 5 }, { h = 300, gap = 5 }, { h = 20, gap = 5 } }
      assert.are.equal(3, ns.Kit.BookPages(rows, 100))
    end)
  end)

  describe("the article", function()
    local f

    before_each(function()
      local box = ns.Kit.Box
      ns.Kit.Box = function(frame, ...)
        frame.painted = true
        return box(frame, ...)
      end
    end)

    local function show(width, key, n)
      local blocks = {}
      for i = 1, n or 60 do
        blocks[i] = { p = "Paragraph " .. i }
      end
      local w = ns.Layout.widgets.guidearticle
      local holder = w.create(UIParent, { Dispatch = function() end })
      f = holder.scroll
      f:SetSize(width, 400)
      w.update(holder, { key = key, title = "Title", blocks = blocks }, { Dispatch = function() end })
      return holder, w
    end

    it("shows two pages, and the wheel turns to the next two and back", function()
      show(860, "a")
      assert.are.same({ 1, 2 }, { f.left, f.per })
      assert.is_true(f.total > 2)
      assert.are.equal("1", f.numbers[1]:GetText())
      assert.are.same({ false, true }, { f.prev:IsShown(), f.next:IsShown() }) -- nothing to turn back to
      assert.is_true(f.next.painted) -- a button to see, not bare text on the parchment
      assert.is_true(f.next:GetWidth() >= 60 and f.next:GetWidth() < 120)
      f:GetScript("OnMouseWheel")(f, -1)
      assert.are.equal(3, f.left)
      assert.is_false(f.title:IsShown())
      f:GetScript("OnMouseWheel")(f, 1)
      assert.are.equal(1, f.left)
      f:GetScript("OnMouseWheel")(f, 1) -- nothing before the first page
      assert.are.equal(1, f.left)
    end)

    it("shows one page in a narrow window", function()
      show(500, "a")
      assert.are.equal(1, f.per)
      assert.is_false(f.numbers[2]:IsShown())
      f.next:GetScript("OnClick")(f.next)
      assert.are.equal(2, f.left)
    end)

    it("opens another article at its first page", function()
      local holder, w = show(860, "a")
      f:GetScript("OnMouseWheel")(f, -1)
      w.update(holder, { key = "b", title = "Other", blocks = { { p = "Short" } } }, {})
      assert.are.same({ 1, 1 }, { f.left, f.total })
      assert.are.equal("1 of 1", f.numbers[1]:GetText())
      assert.is_false(f.next:IsShown())
    end)

    it("draws every example in the Guide's own font", function()
      local drawn = 0
      for name, make in pairs(ns.Help.EXAMPLES) do
        local made = {}
        local text = ns.Kit.Text
        ns.Kit.Text = function(...)
          local fs = text(...)
          made[#made + 1] = fs
          return fs
        end
        local e = make(UIParent)
        ns.Kit.Text = text
        if e.Fit then
          e:Fit(355)
        end
        assert.is_true(#made > 0 or name == "signalFilter", name)
        drawn = drawn + 1
      end
      assert.is_true(drawn >= 12)
    end)
  end)
end)
