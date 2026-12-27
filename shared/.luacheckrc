-- luacheck config. WoW runs Lua 5.1.
std = "lua51"
max_line_length = 120
codes = true
read_globals = { "CreateFrame", "CreateColor", "C_Texture", "GetLocale" }
globals = { "_G" }
