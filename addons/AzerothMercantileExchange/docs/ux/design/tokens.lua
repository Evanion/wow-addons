-- The colours and fonts live in the shared look (shared/EvanionUI/Themes.lua) and in AME's Core/UI/Tokens.lua, which
-- the addon loads; this file puts them together for the design canvas's script (scripts/design-tokens.lua).
local ns = {}
for _, path in ipairs({ "../../shared/EvanionUI/Themes.lua", "Core/UI/Tokens.lua" }) do
  assert(loadfile(path))("AzerothMercantileExchange", ns)
end
return ns.Tokens
