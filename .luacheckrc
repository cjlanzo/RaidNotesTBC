std = "lua51"
max_line_length = false
exclude_files = { "src/Libs/", "src/Vendor/", ".lua/", ".release/" }

-- Ace methods often ignore self
self = false

-- WoW APIs the addon reads. Compat.lua probes for the ones that only some
-- clients have, so list every variant here.
read_globals = {
    "LibStub", "CreateFrame", "UIParent", "STANDARD_TEXT_FONT", "strsplit",
    "GetBuildInfo", "GetInstanceInfo", "RequestRaidInfo", "UnitExists", "UnitGUID", "UnitIsDead", "issecretvalue",
    "C_RaidLocks", "C_Secrets", "C_Map", "GetSubZoneText", "date",
    "C_Spell", "C_Item", "C_TooltipInfo", "C_Container", "GetInventoryItemID", "GameTooltip", "GetCursorInfo", "ClearCursor", "GetSpellBaseCooldown",
    "UnitClass", "UnitRace",
}
globals = { "UISpecialFrames" }

files["spec/"] = { std = "+busted" }
