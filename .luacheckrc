std = "lua51"

exclude_files = {
    "Chillax/Plan.lua",
}

-- Avertissements bruités sans valeur ajoutée pour un addon WoW.
ignore = {
    "212/_.*",  -- paramètres ignorés (_ et _foo)
    "631",      -- longueur de ligne (commentaires / textes FR en jeu)
}

read_globals = {
    -- SavedVariables et données statiques générées
    "Chillax_Plan", "Chillax_Sync",
    -- API WoW / Forever principales
    "CreateFrame", "UIParent", "Minimap", "GameTooltip", "DEFAULT_CHAT_FRAME",
    "BackdropTemplateMixin", "UIErrorsFrame", "ChatFrame1",
    "UnitName", "UnitLevel", "UnitClass", "UnitFactionGroup", "UnitXP", "UnitXPMax",
    "UnitSpeed", "UnitAffectingCombat", "GetXPExhaustion", "GetMoney", "GetTime",
    "GetRealZoneText", "GetSubZoneText", "GetBindLocation", "GetRealmName",
    "GetNormalizedRealmName", "GetPlayerFacing", "IsIndoors", "IsFlying",
    "InCombatLockdown", "PlaySound", "SOUNDKIT", "RequestTimePlayed",
    "GetAddOnMetadata", "GetNumTalentTabs", "GetNumTalents", "GetTalentInfo",
    "GetCoinTextureString", "GetItemInfo", "GetItemInfoInstant", "GetItemCount",
    "GetContainerNumSlots", "GetContainerItemInfo", "GetContainerItemLink",
    "GetQuestLogRewardXP", "GetQuestLogTitle", "GetNumQuestLogEntries",
    "GetQuestLogIndexByID", "GetQuestLogQuestText", "GetNumQuestLeaderBoards",
    "GetQuestLogLeaderBoard", "GetQuestTimers", "GetQuestResetTime",
    "GetNumQuestWatches", "SetWaypoint", "SlashCmdList",
    "C_AddOns", "C_Map", "C_QuestLog", "C_SkillInfo", "C_Container", "C_Item",
    "C_Timer", "C_Spell", "C_SuperTrack", "C_ChatInfo", "UiMapPoint",
    "WorldMapFrame", "WorldMapFrame_OnHide", "ToggleWorldMap", "OpenWorldMap",
    "GameFontNormalHuge", "GameFontNormalLarge", "GameFontNormal",
    "GameFontHighlight", "GameFontHighlightSmall",
    -- Addons tiers optionnels & libs
    "Questie", "QuestieLoader", "Questie_BaseFrame", "TomTom", "LibStub",
    "Auctionator", "geterrorhandler", "bit", "time", "date", "hooksecurefunc", "wipe",
    "unpack", "tinsert", "tremove", "strtrim", "strsplit",
}

globals = {
    "ChillaxDB",
    "SLASH_CHILLAX1", "SLASH_CHILLAX2", "SLASH_CHILLAX3",
}
