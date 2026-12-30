-- Soft reserves for loot by rolls (boards "Soft reserves", "Loot in chat"): read from what softres.it gives loot
-- addons, a block of base64 text holding zlib-compressed JSON, or its plain JSON or CSV. Pure: the zlib step is passed
-- in (Game/Rolls.lua: LibDeflate).
--
--   SoftRes.Read(text, inflate) -> sr, or nil and why
--     sr = { id, url, t, by = { [player] = { [itemId] = times } }, names = { [lower name] = player },
--            items = { [itemId] = { player, ... } }, hard = { [itemId] = { for, note } }, plus = { [player] = n },
--            count, players, max, pageMax, paged }   max: how many each may have; pageMax: the page's number, when it
--            says one; paged: read from a page
--   SoftRes.Who(sr, id) -> { player, ... }, by name    SoftRes.Of(sr, player) -> { { id, times } }, by id
--   SoftRes.Relink(sr, raid, classes) -> { { typed, name } } newly matched: a reserver who is not in the raid under the
--                                  name they typed gets their raider's, when only one fits (sr.typed[name] = typed)
--   SoftRes.Missing(sr, raid) -> the players in the raid with no reserve, by name
--   SoftRes.Raid(sr, raid, plus) -> { { name, plus, n } }, those without a reserve first, and the same for those who
--                                   reserved and are not in the raid, by name; n: how many they reserved
--   SoftRes.Reminder(sr, raid, locked) -> the lines for raid chat: who has no reserve, the page, and !sr
--   Reserves by whisper ("!sr" and item links), kept apart so that a new paste does not lose them:
--   SoftRes.Empty() -> sr with nothing in it           SoftRes.Linked(text) -> the item ids linked in it, each once
--   SoftRes.Most(sr) -> the most items one player has reserved, 0 when nobody has
--   SoftRes.Whisper(sr, player, ids, t): these are their reserves now (sr.whispers[player] = { ids, t, page, typed })
--   SoftRes.Carry(sr, old, t) -> changed, lost: the whispers of the list before it go on top of a new paste.
--     changed: whose reserves on the page are newer; lost: how many whispers were for another raid's page
--   SoftRes.Lines(start, parts, finish) -> chat lines of at most 255 bytes, no item link cut in two
--   SoftRes.Base64(text) -> bytes or nil               SoftRes.Json(text) -> value or nil
local _, ns = ...

local SoftRes = {}
ns.SoftRes = SoftRes

-- ------------------------------------------------------------------------------------------------- base64

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_VALUE = {}
for i = 1, #B64 do
  B64_VALUE[B64:byte(i)] = i - 1
end
B64_VALUE[("-"):byte()], B64_VALUE[("_"):byte()] = 62, 63 -- the URL-safe alphabet too

function SoftRes.Base64(text)
  if type(text) ~= "string" then
    return nil
  end
  text = text:gsub("%s", ""):gsub("=+$", "")
  if text == "" or #text % 4 == 1 then
    return nil
  end
  local out, bits, nbits = {}, 0, 0
  for i = 1, #text do
    local v = B64_VALUE[text:byte(i)]
    if not v then
      return nil
    end
    bits, nbits = bits * 64 + v, nbits + 6
    if nbits >= 8 then
      nbits = nbits - 8
      local byte = math.floor(bits / 2 ^ nbits)
      out[#out + 1] = string.char(byte)
      bits = bits - byte * 2 ^ nbits
    end
  end
  return table.concat(out)
end

-- ------------------------------------------------------------------------------------------------- JSON

local function utf8(code)
  if code < 0x80 then
    return string.char(code)
  elseif code < 0x800 then
    return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
  elseif code < 0x10000 then
    return string.char(0xE0 + math.floor(code / 0x1000), 0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
  end
  return string.char(
    0xF0 + math.floor(code / 0x40000),
    0x80 + math.floor(code / 0x1000) % 0x40,
    0x80 + math.floor(code / 0x40) % 0x40,
    0x80 + code % 0x40
  )
end

local ESCAPES = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }

-- Json(text) -> the value (null is nil, so a key whose value is null is left out), or nil when it is not JSON
function SoftRes.Json(text)
  if type(text) ~= "string" then
    return nil
  end
  local pos = 1
  local value
  local function skip()
    pos = text:find("[^ \t\r\n]", pos) or #text + 1
  end
  local function str()
    local out = {}
    pos = pos + 1
    while true do
      local c = text:sub(pos, pos)
      if c == "" then
        error("string")
      elseif c == '"' then
        pos = pos + 1
        return table.concat(out)
      elseif c == "\\" then
        local e = text:sub(pos + 1, pos + 1)
        if e == "u" then
          local code = tonumber(text:sub(pos + 2, pos + 5), 16) or error("escape")
          pos = pos + 6
          if code >= 0xD800 and code < 0xDC00 and text:sub(pos, pos + 1) == "\\u" then
            local low = tonumber(text:sub(pos + 2, pos + 5), 16) or 0
            code, pos = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00), pos + 6
          end
          out[#out + 1] = utf8(code)
        else
          out[#out + 1] = ESCAPES[e] or error("escape")
          pos = pos + 2
        end
      else
        local stop = text:find('["\\]', pos) or #text + 1
        out[#out + 1] = text:sub(pos, stop - 1)
        pos = stop
      end
    end
  end
  function value()
    skip()
    local c = text:sub(pos, pos)
    if c == "{" then
      local t = {}
      pos = pos + 1
      skip()
      if text:sub(pos, pos) == "}" then
        pos = pos + 1
        return t
      end
      while true do
        skip()
        if text:sub(pos, pos) ~= '"' then
          error("key")
        end
        local k = str()
        skip()
        if text:sub(pos, pos) ~= ":" then
          error(":")
        end
        pos = pos + 1
        t[k] = value()
        skip()
        local sep = text:sub(pos, pos)
        pos = pos + 1
        if sep == "}" then
          return t
        elseif sep ~= "," then
          error(",")
        end
      end
    elseif c == "[" then
      local t, n = {}, 0
      pos = pos + 1
      skip()
      if text:sub(pos, pos) == "]" then
        pos = pos + 1
        return t
      end
      while true do
        n = n + 1
        t[n] = value()
        skip()
        local sep = text:sub(pos, pos)
        pos = pos + 1
        if sep == "]" then
          return t
        elseif sep ~= "," then
          error(",")
        end
      end
    elseif c == '"' then
      return str()
    elseif text:sub(pos, pos + 3) == "true" then
      pos = pos + 4
      return true
    elseif text:sub(pos, pos + 4) == "false" then
      pos = pos + 5
      return false
    elseif text:sub(pos, pos + 3) == "null" then
      pos = pos + 4
      return nil
    end
    local num = text:match("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
    if not num or num == "" or num == "-" then
      error("value")
    end
    pos = pos + #num
    return tonumber(num) or error("number")
  end
  local ok, v = pcall(value)
  if not ok then
    return nil
  end
  skip()
  return pos > #text and v or nil
end

-- ------------------------------------------------------------------------------------------------- reading

local function new()
  return { by = {}, names = {}, class = {}, items = {}, hard = {}, plus = {}, count = 0, players = 0 }
end

local function add(sr, player, id, times)
  player = type(player) == "string" and strtrim and strtrim(player) or player
  if type(player) ~= "string" or player == "" or not id or id <= 0 then
    return false
  end
  local key = player:lower()
  player = sr.names[key] or player
  if not sr.by[player] then
    sr.by[player], sr.names[key] = {}, player
    sr.players = sr.players + 1
  end
  local mine = sr.by[player]
  if not mine[id] then
    sr.items[id] = sr.items[id] or {}
    table.insert(sr.items[id], player)
  end
  mine[id] = (mine[id] or 0) + (times or 1)
  sr.count = sr.count + (times or 1)
  return true
end

local function fromData(data)
  if type(data) ~= "table" or type(data.softreserves) ~= "table" then
    return nil, "no soft reserves in it"
  end
  local sr = new()
  local meta = type(data.metadata) == "table" and data.metadata or {}
  sr.id = meta.id and tostring(meta.id) or nil
  sr.url = type(meta.url) == "string" and meta.url or (sr.id and ("https://softres.it/raid/" .. sr.id)) or nil
  sr.t = tonumber(meta.updated_at or meta.updatedAt)
  local max = tonumber(meta.maxReservesPerPlayer)
  sr.pageMax = max and max > 0 and math.floor(max) or nil
  sr.max = sr.pageMax
  for _, e in ipairs(data.softreserves) do
    if type(e) == "table" and type(e.name) == "string" then
      for _, it in ipairs(type(e.items) == "table" and e.items or {}) do
        add(sr, e.name, tonumber(type(it) == "table" and it.id or it))
      end
      local real = sr.names[e.name:lower()]
      if real and type(e.class) == "string" and e.class ~= "" then
        sr.class[real] = e.class:upper():gsub("[^A-Z]", "")
      end
      local plus = tonumber(e.plusOnes)
      if plus and plus > 0 and sr.by[sr.names[e.name:lower()] or ""] then
        sr.plus[sr.names[e.name:lower()]] = math.floor(plus)
      end
    end
  end
  for _, e in ipairs(type(data.hardreserves) == "table" and data.hardreserves or {}) do
    local id = type(e) == "table" and tonumber(e.id)
    if id and id > 0 then
      sr.hard[id] = { ["for"] = e["for"] and tostring(e["for"]) or nil, note = e.note and tostring(e.note) or nil }
    end
  end
  return sr
end

local function split(line)
  local out = {}
  for _, field in (line .. ","):gmatch('%s*("?)(.-)%1%s*,') do
    out[#out + 1] = field
  end
  return out
end

-- a CSV with a header naming its columns: the item's id ("ID", "ItemId") and the player ("Attendee", "Name")
local function fromCsv(text)
  local lines = {}
  for line in text:gmatch("[^\r\n]+") do
    lines[#lines + 1] = line
  end
  local head = lines[1] and split(lines[1]) or {}
  local idCol, nameCol
  for i, h in ipairs(head) do
    h = h:lower():gsub("[%s_]", "")
    if h == "id" or h == "itemid" then
      idCol = idCol or i
    elseif h == "attendee" or h == "name" or h == "player" or h == "character" then
      nameCol = nameCol or i
    end
  end
  if not (idCol and nameCol) then
    return nil, "not a soft reserve export"
  end
  local sr = new()
  sr.skipped = 0
  for i = 2, #lines do
    local f = split(lines[i])
    if not add(sr, f[nameCol], tonumber(f[idCol] or "")) then
      sr.skipped = sr.skipped + 1
    end
  end
  return sr
end

function SoftRes.Read(text, inflate)
  if type(text) ~= "string" then
    return nil, "nothing pasted"
  end
  text = text:gsub("^%s+", ""):gsub("%s+$", "")
  if text == "" then
    return nil, "nothing pasted"
  end
  local sr, why
  if text:sub(1, 1) == "{" then
    sr, why = fromData(SoftRes.Json(text))
  elseif text:find(",", 1, true) and text:find("\n", 1, true) then
    sr, why = fromCsv(text)
  else
    local bytes = SoftRes.Base64(text)
    local json = bytes and inflate and inflate(bytes)
    if not json then
      return nil, "LOLA cannot read it: paste all of softres.it's Gargul export, as it is"
    end
    sr, why = fromData(SoftRes.Json(json))
  end
  if not sr then
    return nil, why
  end
  if sr.count == 0 then
    return nil, "no one has reserved anything in it"
  end
  sr.paged = true
  return sr
end

-- FromBy(by, id, url, hard) -> the soft reserves another player's LOLA shared ({ [player] = { [itemId] = times } })
function SoftRes.FromBy(by, id, url, hard)
  local sr = new()
  sr.id, sr.url = id, url
  for player, items in pairs(type(by) == "table" and by or {}) do
    for itemId, times in pairs(type(items) == "table" and items or {}) do
      add(sr, player, tonumber(itemId), tonumber(times) or 1)
    end
  end
  for itemId, h in pairs(type(hard) == "table" and hard or {}) do
    if tonumber(itemId) and type(h) == "table" then
      sr.hard[tonumber(itemId)] = h
    end
  end
  return sr
end

-- ------------------------------------------------------------------------------------------------- asking

function SoftRes.Who(sr, id)
  local out = {}
  for _, p in ipairs(sr and sr.items[id] or {}) do
    out[#out + 1] = p
  end
  table.sort(out)
  return out
end

-- Has(sr, player, id) -> how many times the player reserved the item (0: not)
function SoftRes.Has(sr, player, id)
  local real = sr and player and sr.names[player:lower()]
  return real and sr.by[real][id] or 0
end

function SoftRes.Of(sr, player)
  local real = sr and player and sr.names[player:lower()]
  local out = {}
  for id, times in pairs(real and sr.by[real] or {}) do
    out[#out + 1] = { id = id, times = times }
  end
  table.sort(out, function(a, b)
    return a.id < b.id
  end)
  return out
end

-- ------------------------------------------------------------------------------------------- by whisper

local WHISPER_TIME = 12 * 3600 -- an older whisper was for another raid

function SoftRes.Empty()
  return new()
end

function SoftRes.Most(sr)
  local most = 0
  for _, items in pairs(sr.by) do
    local n = 0
    for _, times in pairs(items) do
      n = n + times
    end
    most = math.max(most, n)
  end
  return most
end

function SoftRes.Linked(text)
  local out, seen = {}, {}
  for id in text:gmatch("|Hitem:(%d+)") do
    id = tonumber(id)
    if not seen[id] then
      seen[id] = true
      out[#out + 1] = id
    end
  end
  return out
end

-- a player's reserves become these
local function put(sr, player, ids)
  local real = sr.names[player:lower()]
  if real then
    for id, times in pairs(sr.by[real]) do
      sr.count = sr.count - times
      local who = sr.items[id]
      for i = #who, 1, -1 do
        if who[i] == real then
          table.remove(who, i)
        end
      end
      if #who == 0 then
        sr.items[id] = nil
      end
    end
    sr.by[real], sr.names[player:lower()] = nil, nil
    sr.players = sr.players - 1
  end
  for _, id in ipairs(ids) do
    add(sr, real or player, id)
  end
end

-- what a list says a player reserved, as one text to compare; "" for nothing
local function said(sr, player)
  local out = {}
  for _, r in ipairs(SoftRes.Of(sr, player)) do
    out[#out + 1] = r.id .. "x" .. r.times
  end
  return table.concat(out, ",")
end

function SoftRes.Whisper(sr, player, ids, t)
  sr.whispers = sr.whispers or {}
  local before = sr.whispers[player]
  local page -- what softres.it said when they whispered; nil when no page was read yet
  if before then
    page = before.page
  elseif sr.paged then
    page = said(sr, player)
  end
  sr.whispers[player] = { ids = ids, t = t, page = page, typed = sr.typed and sr.typed[player] }
  put(sr, player, ids)
end

function SoftRes.Carry(sr, old, t)
  local changed, lost = {}, 0
  local other = old and old.id and sr.id and old.id ~= sr.id
  for player, w in pairs(old and old.whispers or {}) do
    if t - w.t < WHISPER_TIME then
      local on = sr.names[player:lower()] or (w.typed and sr.names[w.typed:lower()]) or player
      local page = said(sr, on)
      if other then
        lost = lost + 1
      elseif w.page and page ~= "" and page ~= w.page then
        -- they changed it on the page after the whisper
        local whispered = new()
        put(whispered, player, w.ids)
        if page ~= said(whispered, player) then
          changed[#changed + 1] = player
        end
      else
        sr.whispers = sr.whispers or {}
        sr.whispers[player] = { ids = w.ids, t = w.t, page = page, typed = w.typed }
        put(sr, on, w.ids)
      end
    end
  end
  table.sort(changed)
  return changed, lost
end

function SoftRes.Lines(start, parts, finish)
  local lines, line = {}, start
  for i, part in ipairs(parts) do
    part = part .. (i < #parts and "," or ".")
    if #line + 1 + #part > 255 then
      lines[#lines + 1] = line
      line = part
    else
      line = line .. " " .. part
    end
  end
  if finish and #line + 1 + #finish > 255 then
    lines[#lines + 1] = line
    line = finish
  elseif finish then
    line = line .. " " .. finish
  end
  lines[#lines + 1] = line
  return lines
end

-- ------------------------------------------------------------------------------------- names typed wrong

local function rename(sr, from, to)
  sr.by[to], sr.by[from] = sr.by[from], nil
  sr.names[from:lower()], sr.names[to:lower()] = nil, to
  for _, kept in ipairs({ sr.class, sr.plus }) do
    kept[to], kept[from] = kept[from], nil
  end
  for id in pairs(sr.by[to]) do
    for i, p in ipairs(sr.items[id]) do
      if p == from then
        sr.items[id][i] = to
      end
    end
  end
end

-- a name's words, small letters, without the realm; any accented letter is one unknown letter
local function words(name)
  local out = {}
  for w in name:lower():gsub("%-.*$", ""):gsub("[\194-\244][\128-\191]+", "?"):gmatch("%S+") do
    out[#out + 1] = w
  end
  return out
end

-- how many letters differ: one wrong, missing or extra, or two swapped, counts 1
local function letters(a, b)
  local rows = { [0] = {} }
  for j = 0, #b do
    rows[0][j] = j
  end
  for i = 1, #a do
    rows[i] = { [0] = i }
    for j = 1, #b do
      local same = a:byte(i) == b:byte(j)
      local n = math.min(rows[i - 1][j] + 1, rows[i][j - 1] + 1, rows[i - 1][j - 1] + (same and 0 or 1))
      if i > 1 and j > 1 and a:byte(i) == b:byte(j - 1) and a:byte(i - 1) == b:byte(j) then
        n = math.min(n, rows[i - 2][j - 2] + 1)
      end
      rows[i][j] = n
    end
  end
  return rows[#a][#b]
end

local function close(a, b)
  local size = math.min(#a, #b)
  return letters(a, b) <= (size <= 3 and 0 or size <= 7 and 1 or 2)
end

-- each word close to the raider's; the first name alone will do, and a name written as one word
local function fits(typed, real)
  local a, b = words(typed), words(real)
  if #a == 0 or #b == 0 then
    return false
  elseif #a == #b then
    for i = 1, #a do
      if not close(a[i], b[i]) then
        return false
      end
    end
    return true
  end
  return table.concat(a) == table.concat(b) or (#a == 1 and close(a[1], b[1]))
end

function SoftRes.Relink(sr, raid, classes)
  local before, here = sr.typed or {}, {}
  for name, typed in pairs(before) do
    if sr.by[name] and not sr.by[typed] then
      rename(sr, name, typed)
    end
  end
  sr.typed = {}
  for _, p in ipairs(raid) do
    here[p:lower()] = true
  end
  local match, taken = {}, {}
  for typed in pairs(sr.by) do
    if not here[typed:lower()] then
      local found, n = nil, 0
      for _, p in ipairs(raid) do
        local class, its = classes and classes[p], sr.class[typed]
        if not sr.names[p:lower()] and not (class and its and class ~= its) and fits(typed, p) then
          found, n = p, n + 1
        end
      end
      if n == 1 then
        match[typed] = found
        taken[found] = (taken[found] or 0) + 1
      end
    end
  end
  local found = {}
  for typed, name in pairs(match) do
    if taken[name] == 1 then
      rename(sr, typed, name)
      sr.typed[name] = typed
      if before[name] ~= typed then
        found[#found + 1] = { typed = typed, name = name }
      end
    end
  end
  table.sort(found, function(a, b)
    return a.name < b.name
  end)
  return found
end

function SoftRes.Missing(sr, raid)
  local out = {}
  for _, p in ipairs(raid or {}) do
    if not (sr and sr.names[p:lower()]) then
      out[#out + 1] = p
    end
  end
  table.sort(out)
  return out
end

-- Raid(sr, raid, plus) -> the raid, those without a reserve first, and those who reserved and are not in it
function SoftRes.Raid(sr, raid, plus)
  local list, away, inRaid = {}, {}, {}
  local function row(p)
    local n = 0
    for _, r in ipairs(SoftRes.Of(sr, p)) do
      n = n + r.times
    end
    return { name = p, plus = plus and plus[p] or 0, n = n }
  end
  for _, p in ipairs(raid or {}) do
    inRaid[p:lower()] = true
    list[#list + 1] = row(p)
  end
  for p in pairs(sr.by) do
    if not inRaid[p:lower()] then
      away[#away + 1] = row(p)
    end
  end
  table.sort(list, function(a, b)
    if (a.n == 0) ~= (b.n == 0) then
      return a.n == 0
    end
    return a.name < b.name
  end)
  table.sort(away, function(a, b)
    return a.name < b.name
  end)
  return list, away
end

-- HowTo(sr) -> how to reserve by whisper, for raid chat
function SoftRes.HowTo(sr)
  return ("Whisper me !sr and link %s to reserve."):format(
    sr.max == 1 and "the item" or ("up to %d items"):format(sr.max)
  )
end

-- Reminder(sr, raid, locked) -> { line, ... }: a heading, the names in short rows (at most four), the page alone on its
-- line, and !sr when the one who says it answers it; locked: nobody can reserve any more, so no page. First names; the
-- whole name where two in the raid share the first.
function SoftRes.Reminder(sr, raid, locked)
  local missing = SoftRes.Missing(sr, raid)
  if #missing == 0 then
    return { "Everyone in the raid has soft reserved.", sr.url and ("The list: " .. sr.url) or nil }
  end
  local shared = {}
  for _, p in ipairs(raid) do
    local first = p:match("^%S+") or p
    shared[first] = (shared[first] or 0) + 1
  end
  local lines = { ("No soft reserve yet, %d of %d:"):format(#missing, #raid) }
  local perRow = math.max(5, math.ceil(#missing / 4))
  for i = 1, #missing, perRow do
    local row = {}
    for k = i, math.min(i + perRow - 1, #missing) do
      local first = missing[k]:match("^%S+") or missing[k]
      row[#row + 1] = shared[first] > 1 and missing[k] or first
    end
    lines[#lines + 1] = table.concat(row, ", ")
  end
  if sr.url and not locked then
    lines[#lines + 1] = "Reserve here: " .. sr.url
  end
  if sr.mine and sr.open and not locked then
    lines[#lines + 1] = SoftRes.HowTo(sr)
  elseif sr.mine then
    lines[#lines + 1] = "Whisper me !sr to see what you reserved."
  end
  return lines
end
