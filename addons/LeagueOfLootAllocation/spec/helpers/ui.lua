-- The UI's files, as LeagueOfLootAllocation.toc lists them, in its order (Core/UI and the shared look): the specs
-- load the screens the way the game does, so moving or adding a UI file needs no change here.
return function()
  local files = {}
  for line in io.lines("LeagueOfLootAllocation.toc") do
    local file = line:gsub("\r", ""):gsub("\\", "/")
    if file:match("^Core/UI/") or file:match("^Libs/EvanionUI/") then
      files[#files + 1] = file
    end
  end
  return files
end
