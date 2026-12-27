-- Profession leveling guides (M16, phase 6): the path from a skill to a target at today's prices. Pure: prices come
-- through a Crafting instance (Core/Crafting.lua) and the rest through `opts`.
--
-- For every skill point, each usable recipe has an expected cost per point: crafts needed (1 / skill-up chance) x
-- what a craft costs minus what its result gets back (by goal). The cheapest wins; consecutive points with the same
-- recipe become a step. Then each step's money is worked out in order: reagents kept from earlier steps are free,
-- big buys priced along the listings (opts.buyCost), results sold as far as the market takes them (sellRate x
-- HORIZON days), the rest to a vendor or disenchanted (opts.deValue), or kept for a later step that needs them.
--
-- Parts (bolts of cloth): a path that needs them makes them itself when that costs no more than buying them, before
-- the step that uses them, and the skill they give counts. How many it needs is only known once there is a path, so
-- the path is worked out again until the two agree. Not for the goal with the fewest crafts: that buys them.
--
-- Skill-up chance (community formula, classic): 100% below yellow; (grey - skill) / (grey - yellow) from yellow to
-- grey; 0 at grey. A bonus (Working Overtime, opts.chanceBonus) is added to it from yellow to grey.
local _, ns = ...

local Leveling = {}
ns.Leveling = Leveling

Leveling.HORIZON = 3 -- results count as sellable on the AH up to this many days of the market's sales
Leveling.RANKS = { 75, 150, 225, 300 } -- Apprentice, Journeyman, Expert, Artisan: training raises the cap
Leveling.RANK_NAMES = { "Apprentice", "Journeyman", "Expert", "Artisan" }
Leveling.GOALS = { "cheapest", "recovery", "fewest", "materials" }

-- the chance a craft at `skill` raises it (nil yellow / grey: always); bonus: added from yellow to grey (0.04)
function Leveling.Chance(skill, yellow, grey, bonus)
  if not yellow or not grey or grey <= yellow then
    return skill < (grey or math.huge) and 1 or 0
  end
  if skill < yellow then
    return 1
  elseif skill >= grey then
    return 0
  end
  return math.min(1, (grey - skill) / (grey - yellow) + (bonus or 0))
end

local function nextCap(cap)
  for _, r in ipairs(Leveling.RANKS) do
    if r > cap then
      return r
    end
  end
end

Leveling.RECIPE_DAYS = 2 -- recipe items seen on the AH within this many days can be bought for the path

-- The recipes a path can use for a character's profession (Core/Recipes.lua; the shipped data has the skill colours):
-- ones it knows, ones a recipe item listed lately teaches (its price added) and trainer ones (level estimated).
-- p: the character's recorded profession { skill, learned }; items: the market index's items (index.items), day:
-- the index's day. -> the `recipes` Leveling.Plan takes
function Leveling.Candidates(profession, p, items, day)
  local learned = p.learned or {}
  local grey = {} -- known recipes that give no skill any more: only the ones that make a part are kept
  local ids = ns.CraftingData:ProfessionRecipes(profession)
  table.sort(ids)
  local out = {}
  for _, id in ipairs(ids) do
    local recipe = ns.Recipes.Get(id)
    if recipe and recipe.grey and recipe.grey > (p.skill or 0) and #recipe.reagents > 0 then
      local c = { recipe = recipe, yellow = recipe.yellow, grey = recipe.grey, known = learned[id] or false }
      local how = not c.known and ns.Recipes.Learnable(id)
      if c.known then
        out[#out + 1] = c
      elseif how.via == "item" then
        -- a recipe item: the cheapest one listed lately
        local best
        for _, t in ipairs(how.items) do
          local s = items[t.item]
          local recent = s and (not day or not s.day or day - s.day <= Leveling.RECIPE_DAYS)
          if recent and s.min and (s.qty or 0) > 0 and (not best or s.min < best.price) then
            best = { item = t.item, price = s.min, rank = t.rank }
          end
        end
        if best then
          c.itemPrice, c.learnAt, c.recipeItem = best.price, best.rank, best.item
          out[#out + 1] = c
        end
      else
        c.learnAt, c.estimated = how.learnAt, true
        out[#out + 1] = c
      end
    elseif recipe and recipe.grey and learned[id] and recipe.product and #recipe.reagents > 0 then
      grey[recipe.product] = { recipe = recipe, yellow = recipe.yellow, grey = recipe.grey, known = true }
    end
  end
  local i = 1
  while i <= #out do -- grows as it goes: a part can be made of parts
    for _, r in ipairs(out[i].recipe.reagents) do
      if grey[r[1]] then
        out[#out + 1], grey[r[1]] = grey[r[1]], nil
      end
    end
    i = i + 1
  end
  return out
end

-- opts:
--   craft       Crafting instance (reagent costs, what results sell for)
--   recipes     { { recipe = {id, product, made, reagents}, yellow, grey, learnAt, known, itemPrice, estimated }, ... }
--   from, to    skill now and the target; cap = the current maximum (training needed beyond it)
--   goal        "cheapest" (gold spent) | "recovery" (net of results) | "fewest" (crafts) | "materials" (held first)
--   held        { [itemID] = qty } materials you hold (used first, valued at what selling them would net)
--   deValue     fn(itemID) -> what disenchanting one is worth (nil: can't / no enchanter)
--   buyCost     fn(itemID, units) -> what buying that many costs along the listings (nil: market price each)
--   chanceBonus added to the skill-up chance from yellow to grey (Working Overtime), optional
-- -> { steps = { { from, to, entry, crafts, cost, back, net, chance = {start, finish}, results = { sell, vendor,
--      de, keep }, learn = price or nil, train = rank name (a train step) }, ... }, cost, back, net, crafts,
--      complete (reached the target), stuck (skill where no recipe was usable) }
-- A step that only makes parts, its skill grey already, has from == to.

-- one go at the path. parts: { [itemID] = units } the path needs of what its own recipes make (nil: not known yet);
-- memo: costs kept between the goes. -> plan, the parts it turned out to need
local function work(opts, parts, memo)
  local craft, goal = opts.craft, opts.goal or "recovery"
  local held = {}
  for id, n in pairs(opts.held or {}) do
    held[id] = n
  end
  local heldSet = goal == "materials" and {} or nil
  local function refreshHeld()
    if heldSet then
      for id in pairs(heldSet) do
        if (held[id] or 0) <= 0 then
          heldSet[id], memo.cost = nil, {}
        end
      end
      for id, n in pairs(held) do
        if n > 0 and not heldSet[id] then
          heldSet[id], memo.cost = true, {}
        end
      end
    end
  end
  refreshHeld()
  local function craftCost(c)
    local cost = memo.cost[c]
    if cost == nil then
      cost = craft:CraftCost(c.recipe, 0, nil, heldSet) or false
      memo.cost[c] = cost
    end
    return cost
  end
  -- the parts still to make, and whether making one costs no more than buying it
  local left = {}
  for id, n in pairs(parts or {}) do
    left[id] = n
  end
  local function worthMaking(c)
    local id = c.recipe.product
    local v = memo.make[c]
    if v == nil then
      local cost, each = craft:CraftCost(c.recipe), craft:InputCost(id)
      v = cost and each and cost / craft:Made(c.recipe) <= each + 1e-6 or false
      memo.make[c] = v
    end
    return v
  end
  local function partCost(id)
    memo.each[id] = memo.each[id] or craft:InputCost(id) or 0
    return memo.each[id]
  end
  local sold, bought = {}, {} -- results allocated to the AH so far; recipe items paid for
  local function unitValue(product)
    local cap = (craft:SalesPerDay(product) or 0) * Leveling.HORIZON
    local net = craft:NetSale(product)
    local other =
      math.max(craft.env.vendorSell and craft.env.vendorSell(product) or 0, opts.deValue and opts.deValue(product) or 0)
    if net and (sold[product] or 0) < cap then
      return math.max(net, other)
    end
    return other
  end

  -- 1. pick a recipe per point
  local points = {}
  local cap = opts.cap or opts.to
  local s = opts.from
  local stuck
  while s < opts.to do
    if s >= cap then
      local n = nextCap(cap)
      if not n then
        break
      end
      points[#points + 1] = { train = n, at = s }
      cap = n
    end
    local best, bestScore
    for _, c in ipairs(opts.recipes) do
      -- a recipe on a cooldown (transmutes) can't carry a path: one craft a day or two
      local usable = not (c.recipe.cooldown and c.recipe.cooldown > 0) and (c.known or (c.learnAt or 1) <= s)
      local p = usable and Leveling.Chance(s, c.yellow, c.grey, opts.chanceBonus) or 0
      if p > 0 then
        local cost = craftCost(c)
        if cost then
          local product, made = c.recipe.product, craft:Made(c.recipe)
          local e = 1 / p
          -- what the path needs of it saves buying one; the rest sells
          local wanted = product and math.min(1, (left[product] or 0) / (e * made)) or 0
          local saves = wanted > 0 and wanted * made * partCost(product) or 0
          local back = product and wanted < 1 and (1 - wanted) * made * unitValue(product) or 0
          local learn = 0
          if c.itemPrice and not c.known and not bought[c] then
            local span = math.max(5, math.floor((c.yellow + c.grey) / 2) - math.max(s, c.learnAt or 1))
            learn = c.itemPrice / span
          end
          local score
          if goal == "cheapest" then
            score = e * (cost - saves) + learn
          elseif goal == "fewest" then
            score = e * 1e9 + e * (cost - back) + learn
          else
            score = e * (cost - back - saves) + learn
          end
          -- a part the path makes anyway: its skill comes with it, so it goes first
          if wanted >= 1 and worthMaking(c) then
            score = score - 1e9
          end
          if not bestScore or score < bestScore then
            best, bestScore = { c = c, e = e, p = p }, score
          end
        end
      end
    end
    if not best then
      stuck = s
      break
    end
    local c = best.c
    if c.itemPrice and not c.known then
      bought[c] = true
    end
    if c.recipe.product then
      local units = best.e * craft:Made(c.recipe)
      local own = math.min(units, left[c.recipe.product] or 0)
      left[c.recipe.product] = (left[c.recipe.product] or 0) - own
      sold[c.recipe.product] = (sold[c.recipe.product] or 0) + units - own
    end
    if heldSet then
      for _, r in ipairs(c.recipe.reagents) do
        if held[r[1]] then
          held[r[1]] = math.max(0, held[r[1]] - best.e * r[2])
        end
      end
      refreshHeld()
    end
    points[#points + 1] = { c = c, e = best.e, p = best.p, at = s }
    s = s + 1
  end

  -- 2. merge points into steps
  local steps = {}
  for _, pt in ipairs(points) do
    local last = steps[#steps]
    if pt.train then
      steps[#steps + 1] = { from = pt.at, to = pt.at, train = Leveling.RANK_NAMES[#Leveling.RANKS] }
      for i, r in ipairs(Leveling.RANKS) do
        if r == pt.train then
          steps[#steps].train = Leveling.RANK_NAMES[i]
        end
      end
    elseif last and last.entry == pt.c then
      last.to, last.e = pt.at + 1, last.e + pt.e
      last.chance[2] = pt.p
    else
      steps[#steps + 1] = { from = pt.at, to = pt.at + 1, entry = pt.c, e = pt.e, chance = { pt.p, pt.p } }
    end
  end

  for _, st in ipairs(steps) do
    if st.entry then
      st.crafts = math.ceil(st.e - 1e-9)
    end
  end

  -- the parts these steps use, by the recipe here that makes them; what the steps so far don't make is added to the
  -- step before that makes some, or as a step of its own
  local makers = {}
  for _, c in ipairs(goal ~= "fewest" and opts.recipes or {}) do
    local id = c.recipe.product
    local now = c.known or (c.learnAt or 1) <= opts.from and not c.itemPrice
    if id and now and not (c.recipe.cooldown and c.recipe.cooldown > 0) and (not makers[id] or c.known) then
      makers[id] = c
    end
  end
  local needs = {}
  local i, added = #steps, 0
  while i >= 1 do -- from the end: a part's own parts are used before it
    local st = steps[i]
    for _, r in ipairs(st.entry and st.entry.recipe.reagents or {}) do
      local id, units = r[1], st.crafts * r[2]
      local c = makers[id]
      if c and c ~= st.entry then
        needs[id] = (needs[id] or 0) + units
        if parts and added < 20 and worthMaking(c) then
          local at
          for k = 1, i - 1 do
            if steps[k].entry == c then
              at = k
              break
            end
          end
          if not at then
            at = i
            table.insert(steps, at, { from = st.from, to = st.from, entry = c, e = 0, crafts = 0 })
            i, added = i + 1, added + 1
          end
          steps[at].uses = (steps[at].uses or 0) + units
        end
      end
    end
    -- everything after this step is done: what it makes covers what they use of it
    i = i - 1
    local before = steps[i]
    if before and before.uses then
      local own = goal == "materials" and opts.held and opts.held[before.entry.recipe.product] or 0
      before.crafts = math.max(before.crafts, math.ceil((before.uses - own) / craft:Made(before.entry.recipe) - 1e-9))
    end
  end

  -- 3. each step's money, in order
  local need = {} -- [item] = units later steps still need (for keeping results)
  for _, st in ipairs(steps) do
    if st.entry then
      for _, r in ipairs(st.entry.recipe.reagents) do
        need[r[1]] = (need[r[1]] or 0) + st.crafts * r[2]
      end
    end
  end
  held = {}
  for id, n in pairs(opts.held or {}) do
    held[id] = n
  end
  local kept, soldAH, charged = {}, {}, {}
  local out = { steps = steps, cost = 0, back = 0, crafts = 0, stuck = stuck }
  for _, st in ipairs(steps) do
    if st.entry then
      local c, recipe = st.entry, st.entry.recipe
      local cost = 0
      for _, r in ipairs(recipe.reagents) do
        local units = st.crafts * r[2]
        need[r[1]] = (need[r[1]] or 0) - units
        local fromKept = math.min(units, kept[r[1]] or 0) -- made by an earlier step: already paid for
        kept[r[1]] = (kept[r[1]] or 0) - fromKept
        units = units - fromKept
        if goal == "materials" and (held[r[1]] or 0) > 0 then
          local use = math.min(units, held[r[1]])
          held[r[1]] = held[r[1]] - use
          cost = cost + use * (craft:NetSale(r[1]) or 0)
          units = units - use
        end
        if units > 0 then
          local each, source = craft:InputCost(r[1])
          local total = source == "buy" and opts.buyCost and opts.buyCost(r[1], units) or nil
          cost = cost + (total or (each or 0) * units)
        end
      end
      if c.itemPrice and not c.known and not charged[c] then
        charged[c] = true
        st.learn = c.itemPrice
        cost = cost + c.itemPrice
      end
      local results = { sell = 0, vendor = 0, de = 0, keep = 0 }
      local back = 0
      local product = recipe.product
      if product then
        local units = math.floor(st.crafts * craft:Made(recipe))
        local keep = math.max(0, math.min(units, need[product] or 0))
        results.keep = keep
        kept[product] = (kept[product] or 0) + keep
        units = units - keep
        local room = math.max(0, (craft:SalesPerDay(product) or 0) * Leveling.HORIZON - (soldAH[product] or 0))
        local net = craft:NetSale(product)
        local vendor = craft.env.vendorSell and craft.env.vendorSell(product) or 0
        local de = opts.deValue and opts.deValue(product) or 0
        local sell = (net and net > math.max(vendor, de)) and math.min(units, math.floor(room)) or 0
        results.sell = sell
        soldAH[product] = (soldAH[product] or 0) + sell
        back = back + sell * (net or 0)
        units = units - sell
        if units > 0 then
          if de > vendor then
            results.de, back = units, back + units * de
          else
            results.vendor, back = units, back + units * vendor
          end
        end
      end
      st.cost, st.back, st.net, st.results = cost, back, back - cost, results
      out.cost, out.back, out.crafts = out.cost + cost, out.back + back, out.crafts + st.crafts
    end
  end
  out.net = out.back - out.cost
  out.complete = not stuck and s >= opts.to
  return out, needs
end

Leveling.GOES = 8 -- times a path is worked out again with the parts the last one needed

function Leveling.Plan(opts)
  local memo = { cost = {}, make = {}, each = {} }
  local first, needs = work(opts, nil, memo)
  if not next(needs) then
    return first
  end
  local out, parts = nil, needs
  for _ = 1, Leveling.GOES do
    out, needs = work(opts, parts, memo)
    local settled, nextParts = true, {}
    for id, n in pairs(needs) do
      local had = parts[id] or 0
      settled = settled and math.abs(n - had) <= math.max(2, 0.03 * n)
      nextParts[id] = (n + had) / 2 -- halfway: fewer parts leave more to the other recipes, which need more parts
    end
    if settled then
      break
    end
    parts = nextParts
  end
  return out
end

-- A plan's crafts as craft queue items, in the plan's order: { { recipe = id, count = crafts }, ... }. A recipe two
-- steps use is queued once, with both steps' crafts (the queue merges by recipe).
function Leveling.QueueList(plan)
  local out, byRecipe = {}, {}
  for _, st in ipairs(plan and plan.steps or {}) do
    local id = st.entry and st.entry.recipe and st.entry.recipe.id
    if id and (st.crafts or 0) > 0 then
      local q = byRecipe[id]
      if q then
        q.count = q.count + st.crafts
      else
        q = { recipe = id, count = st.crafts }
        byRecipe[id] = q
        out[#out + 1] = q
      end
    end
  end
  return out
end
