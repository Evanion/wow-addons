-- The Damage tab: the simulated lines, where a player's gear stands on them, the chart that draws them.
local load = require("spec.helpers.load")

local function loadData()
  _G.LOLA_Data = {}
  local toc = assert(io.open("LeagueOfLootAllocation_Data/LeagueOfLootAllocation_Data.toc")):read("*a")
  for file in toc:gmatch("\n([%w_\\]+%.lua)") do
    assert(loadfile("LeagueOfLootAllocation_Data/" .. file:gsub("\\", "/")))("LeagueOfLootAllocation_Data", {})
  end
  return _G.LOLA_Data
end

local FILES = {
  "Core/Stats.lua",
  "Core/Raids.lua",
  "Core/Pawn.lua",
  "Core/Scales.lua",
  "Core/Items.lua",
  "Core/Procs.lua",
  "Core/Gear.lua",
  "Core/Usable.lua",
  "Core/Recommend.lua",
  "Core/Enchants.lua",
  "Core/Loadouts.lua",
  "Core/GearScore.lua",
  "Core/Damage.lua",
  "Generated/Damage.lua",
}
for _, file in ipairs(require("spec.helpers.ui")()) do
  FILES[#FILES + 1] = file
end

-- a frame that keeps what is drawn on it: every method answers, regions are recorded
local function fakeFrame()
  local drawn = { lines = {}, textures = {}, texts = {} }
  local function region(list)
    local r = setmetatable({}, {
      __index = function(_, method)
        if type(method) == "string" and method:match("^%u") then
          return function(self, ...)
            rawset(self, method .. "_", { ... })
          end
        end
      end,
    })
    r.Show = function(self)
      self.shown = true
    end
    r.Hide = function(self)
      self.shown = false
    end
    if list then
      list[#list + 1] = r
    end
    return r
  end
  local f = region()
  f.CreateLine = function()
    return region(drawn.lines)
  end
  f.CreateTexture = function()
    return region(drawn.textures)
  end
  f.CreateFontString = function()
    return region(drawn.texts)
  end
  f.CreateMaskTexture = function()
    return region()
  end
  return f, drawn
end

local function shown(list)
  local n = 0
  for _, r in ipairs(list) do
    n = n + (r.shown and 1 or 0)
  end
  return n
end

describe("Damage", function()
  local D = loadData()
  local ns = load(FILES)
  local Damage, Tab = ns.Damage, ns.DamageTab

  it("has five rising steps for every build of every class, each with its scale", function()
    local builds = 0
    for class, list in pairs(Damage.CURVES) do
      assert.is_true(#list <= #Tab.SERIES, class)
      for _, b in ipairs(list) do
        builds = builds + 1
        assert.equals(5, #b.points)
        for i = 2, 5 do
          for col = 1, 4 do
            -- a scale is not the simulator: damage may dip a little between two close steps, as Frost's does
            local least = col <= 2 and 1 or 0.98
            assert.is_true(b.points[i - 1][col] * least < b.points[i][col], b.name)
          end
        end
        assert.is_string(Damage.Ref(b, D.scales))
      end
    end
    assert.equals(22, builds)
    assert.equals("preset:5:weave", Damage.Ref(Damage.CURVES.HUNTER[5], D.scales))
  end)

  local POINTS = { { 500, 100, 600, 580 }, { 700, 200, 800, 760 }, { 900, 300, 900, 850 } }

  it("reads a score off the line between two steps", function()
    assert.equals(600, Damage.At(POINTS, 100, "180"))
    assert.equals(700, Damage.At(POINTS, 150, "180"))
    assert.equals(670, Damage.At(POINTS, 150, "300"))
    assert.equals(900, Damage.At(POINTS, 300, "180"))
    assert.equals(900, Damage.At(POINTS, 999, "180")) -- past the last step
    assert.is_nil(Damage.At(POINTS, 99, "180")) -- below the first: never simulated
  end)

  it("counts enchants in a set's score, on worn slots only", function()
    local scale = { weights = { healing = 1, stamina = 1 } }
    local gear = { [3] = { id = 1, equipLoc = "INVTYPE_SHOULDER", stats = { stamina = 5 } } }
    local enchants = { [9] = { t = 3, st = { [2] = 7 } } }
    local bare = Damage.Score(scale, gear, {}, enchants, {})
    assert.equals(bare + 7, Damage.Score(scale, gear, { [3] = 9 }, enchants, {}))
    assert.equals(bare, Damage.Score(scale, gear, { [5] = 9, [3] = 404 }, enchants, {}))
  end)

  local function state(me)
    local builds = { { name = "One", points = POINTS }, { name = "Two", points = POINTS } }
    return { class = "MAGE", className = "Mage", classes = {}, length = "180", builds = builds, me = me }
  end

  it("marks the build the worn gear does most for", function()
    local rows = Tab.Rows(state({ gearScore = 650, scores = { One = 150, Two = 200 } }))
    assert.equals(700, rows[1].mine)
    assert.is_nil(rows[1].best)
    assert.is_true(rows[2].best)
    assert.equals(900, rows[2].pre)
    rows = Tab.Rows(state({ gearScore = 300, scores = { One = 10, Two = 20 } }))
    assert.is_nil(rows[1].mine)
    assert.equals(600, rows[1].below)
  end)

  it("draws a valid tab for every class, length and player", function()
    for class, builds in pairs(Damage.CURVES) do
      for _, length in ipairs(Damage.LENGTHS) do
        for _, gs in ipairs({ 0, 200, 750, 1200 }) do
          local s = state()
          s.class, s.builds, s.length = class, builds, length
          if gs > 0 then
            s.me = { gearScore = gs, scores = {} }
            for _, b in ipairs(builds) do
              s.me.scores[b.name] = gs
            end
          end
          assert.same({}, ns.Layout.Validate({ id = "t", type = "column", children = Tab.Tree(s) }))
        end
      end
    end
  end)

  it("draws the lines inside the plot, and hides what the next class does not need", function()
    local f, drawn = fakeFrame()
    local real = _G.CreateFrame
    _G.CreateFrame = function()
      return f
    end
    local widget = ns.Layout.widgets.linechart
    local frame = widget.create()
    _G.CreateFrame = real
    local function props(class, me)
      local s = state(me)
      s.builds = Damage.CURVES[class]
      return Tab.Tree(s)[2].children[1].children[1].props
    end
    local hunter = props("HUNTER", {
      gearScore = 750,
      scores = {
        ["Beast Mastery"] = 600,
        ["Marksmanship"] = 600,
        ["Survival (ranged)"] = 600,
        ["Survival (melee)"] = 800,
        ["Survival (weave)"] = 1,
      },
    })
    widget.update(frame, hunter)
    local grid = (hunter.y[2] - hunter.y[1]) / 100 + 1
    assert.equals(grid + 5 * 4 + 1, shown(drawn.lines)) -- the grid, four pieces a build, the player's mark
    assert.equals(8, shown(drawn.textures)) -- four dots and their rims; weave's gear is below its line
    for _, l in ipairs(drawn.lines) do
      for _, at in ipairs({ l.SetStartPoint_, l.SetEndPoint_ }) do
        assert.is_true(at[3] >= 0 and at[3] <= hunter.w and at[4] >= 0 and at[4] <= hunter.h)
      end
    end
    local mage = props("MAGE")
    widget.update(frame, mage)
    assert.equals((mage.y[2] - mage.y[1]) / 100 + 1 + #mage.lines * 4, shown(drawn.lines))
    assert.equals(0, shown(drawn.textures))
  end)
end)
