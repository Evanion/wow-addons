-- What the window shows of a saved fight (Core/Recorder.lua says what one holds). Pure: no frames.
--   Review.Length(f)            seconds: the damage meter's fight, which its numbers and death times go by
--   Review.Pull(list, i)        which pull of that boss it was that night
--   Review.Before(list, i)      the index of the earlier fight against the same boss, or nil
--   Review.Deaths(f)            { { at, name, class, raider, hits = last hits, blow = the killing one }, ... } in order
--   Review.Hits(f)              what hit the raid, by spell: { { spell, amount, share, perSecond }, ... }
--   Review.Took(f, spell)       who that spell hit: { { name, class, raider, amount, share, killed = when }, ... }
--   Review.Players(f, kind)     { { name, class, raider, amount, perSecond, alive, died, you, share }, ... }
--   Review.Player(f, raider)    that raider: { name, class, died, DamageDone, HealingDone, DamageTaken, ... }
--   Review.Sum(f)               { damage, perSecond, taken, first = first death's time, deaths }
local _, ns = ...

local Review = {}
ns.Review = Review

local function sources(f, kind)
  local row = f.meter and f.meter[kind]
  return row and row.by or {}
end

function Review.Length(f)
  local done = f.meter and f.meter.DamageDone
  return math.max(1, done and done.seconds or f.seconds or 1)
end

local function night(f)
  return (f.at or ""):sub(1, 10)
end

function Review.Pull(list, i)
  local n, f = 0, list[i]
  for j = 1, i do
    if list[j].name == f.name and night(list[j]) == night(f) then
      n = n + 1
    end
  end
  return n
end

function Review.Before(list, i)
  for j = i - 1, 1, -1 do
    if list[j].name == list[i].name and list[j].meter and list[j].size == list[i].size then
      return j
    end
  end
end

-- the last hits come newest first; one for no more than the death itself has no amount
local function lastHits(s)
  local out = {}
  for _, e in ipairs(s.recap or {}) do
    if e.amount then
      out[#out + 1] = e
    end
  end
  table.sort(out, function(a, b)
    return (a.at or 0) > (b.at or 0)
  end)
  return out
end

function Review.Deaths(f)
  local out, length = {}, Review.Length(f)
  for i, s in ipairs(sources(f, "Deaths")) do
    if not s.creature then
      local hits = lastHits(s)
      local at = s.died
      if not at and hits[1] and hits[1].at and f.pulledAt then
        at = hits[1].at - f.pulledAt
      end
      out[#out + 1] = {
        at = at and math.max(0, math.min(length, at)) or nil,
        name = s.name or "?",
        class = s.class,
        raider = s.raider,
        hits = hits,
        blow = hits[1],
        order = i,
      }
    end
  end
  table.sort(out, function(a, b)
    local x, y = a.at or math.huge, b.at or math.huge
    if x ~= y then
      return x < y
    end
    return a.order < b.order
  end)
  return out
end

function Review.Hits(f)
  local sum, total, out = {}, 0, {}
  for _, s in ipairs(sources(f, "DamageTaken")) do
    if not s.creature then
      for _, spell in ipairs(s.spells or {}) do
        sum[spell[1]] = (sum[spell[1]] or 0) + spell[2]
        total = total + spell[2]
      end
    end
  end
  for spell, amount in pairs(sum) do
    out[#out + 1] = { spell = spell, amount = amount, share = amount / total, perSecond = amount / Review.Length(f) }
  end
  table.sort(out, function(a, b)
    return a.amount > b.amount or a.amount == b.amount and a.spell < b.spell
  end)
  return out
end

function Review.Took(f, spell)
  local killed, out, total = {}, {}, 0
  for _, d in ipairs(Review.Deaths(f)) do
    local by = d.blow and (d.blow.spell or d.blow.event == "SWING_DAMAGE" and 6603)
    if d.raider and by == spell and not killed[d.raider] then
      killed[d.raider] = d.at
    end
  end
  for _, s in ipairs(sources(f, "DamageTaken")) do
    for _, e in ipairs(not s.creature and s.spells or {}) do
      if e[1] == spell then
        out[#out + 1] =
          { name = s.name or "?", class = s.class, raider = s.raider, amount = e[2], killed = killed[s.raider] }
        total = total + e[2]
      end
    end
  end
  for _, p in ipairs(out) do
    p.share = p.amount / total
  end
  table.sort(out, function(a, b)
    return a.amount > b.amount or a.amount == b.amount and a.name < b.name
  end)
  return out
end

-- raider -> when they first died
local function died(f)
  local out = {}
  for _, d in ipairs(Review.Deaths(f)) do
    if d.raider and d.at and not out[d.raider] then
      out[d.raider] = d.at
    end
  end
  return out
end

function Review.Players(f, kind)
  local out, length, when, top = {}, Review.Length(f), died(f), 0
  for _, s in ipairs(sources(f, kind)) do
    if not s.creature and s.amount then
      top = math.max(top, s.amount)
      local at = s.raider and when[s.raider]
      out[#out + 1] = {
        name = s.name or "?",
        class = s.class,
        raider = s.raider,
        you = s.you,
        amount = s.amount,
        perSecond = s.amount / length,
        alive = s.amount / math.max(1, at or length),
        died = at,
      }
    end
  end
  for _, p in ipairs(out) do
    p.share = top > 0 and p.amount / top or 0
  end
  table.sort(out, function(a, b)
    return a.amount > b.amount or a.amount == b.amount and a.name < b.name
  end)
  return out
end

function Review.Player(f, raider)
  local out = { died = died(f)[raider] }
  for _, kind in ipairs({ "DamageDone", "HealingDone", "DamageTaken", "Interrupts", "Dispels" }) do
    for _, s in ipairs(sources(f, kind)) do
      if s.raider == raider and not s.creature then
        out[kind] = s
        out.name, out.class, out.you = s.name or out.name, s.class or out.class, s.you or out.you
      end
    end
  end
  return out.name and out or nil
end

-- the raider of that name in another fight (their number holds for one fight only)
function Review.Named(f, name)
  for _, kind in ipairs({ "DamageDone", "HealingDone", "DamageTaken" }) do
    for _, s in ipairs(sources(f, kind)) do
      if s.name == name and not s.creature then
        return s.raider
      end
    end
  end
end

function Review.Sum(f)
  local length, deaths = Review.Length(f), Review.Deaths(f)
  local out = { damage = 0, taken = 0, deaths = #deaths, first = deaths[1] and deaths[1].at }
  for _, p in ipairs(Review.Players(f, "DamageDone")) do
    out.damage = out.damage + p.amount
  end
  for _, p in ipairs(Review.Players(f, "DamageTaken")) do
    out.taken = out.taken + p.amount
  end
  out.perSecond, out.takenPerSecond = out.damage / length, out.taken / length
  return out
end
