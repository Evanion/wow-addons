-- luacheck config. WoW runs Lua 5.1.
std = "lua51"
max_line_length = 120
max_string_line_length = false
max_code_line_length = false
codes = true

exclude_files = { "Libs/**", "Generated/**", ".release/**", ".cache/**" }

ignore = {
  "212/self", -- unused self argument (method style)
  "432/self", -- shadowing self in nested script handlers
  "21./_.+", -- unused, named so on purpose
}

read_globals = {
  "strsplit", "date", "print", "CreateFrame", "C_Timer", "UIParent", "UISpecialFrames", "GameTooltip", "CreateColor",
  "GetLocale", "GetTime", "GetServerTime", "InCombatLockdown", "IsInInstance", "IsInRaid", "GetInstanceInfo",
  "GetNumGroupMembers", "GetRaidRosterInfo", "GetInventoryItemLink", "issecretvalue", "Enum", "RAID_CLASS_COLORS",
  "UnitClass", "UnitName", "UnitRace", "UnitLevel", "UnitStat", "UnitPower", "UnitPowerMax", "UnitHealthMax", "UnitAttackPower",
  "UnitRangedAttackPower", "UnitGroupRolesAssigned", "GetManaRegen", "GetCritChance", "GetRangedCritChance",
  "GetHitModifier", "GetSpellHitModifier", "GetSpellBonusHealing", "GetSpellBonusDamage", "GetSpellCritChance",
  "C_ChatInfo", "C_CVar", "C_DamageMeter", "C_DeathRecap", "C_Spell", "C_SpecializationInfo", "C_Traits",
  "C_UnitAuras", "LoggingCombat", "C_Item", "C_TooltipInfo", "CanInspect", "InspectFrame", "HandleModifiedItemClick", "NotifyInspect", "UnitGUID",
  "UnitIsConnected", "UnitIsUnit", "UnitIsVisible",
}

globals = { "SlashCmdList", "FightReviewDB", "_G" }

files["spec/**"] = { std = "+busted", globals = { "FightReviewDB" } }
