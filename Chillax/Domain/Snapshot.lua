-- Instantané du personnage : XP, or, quêtes, métiers et sauvegarde différée.

local _, ns = ...

local pending = false

-- Juste après la connexion, certaines API répondent une liste vide sans erreur : les quêtes
-- terminées et les métiers ne retombent jamais à zéro, donc une liste vide n'écrase pas une liste connue.
local function kept(fresh, old)
    if type(fresh) == "table" and #fresh == 0 and type(old) == "table" and #old > 0 then return old end
    return fresh
end

local function completedQuests()
    local ids = {}
    if C_QuestLog and C_QuestLog.GetAllCompletedQuestIDs then
        for _, questID in ipairs(C_QuestLog.GetAllCompletedQuestIDs()) do
            table.insert(ids, questID)
        end
    elseif GetQuestsCompleted then
        for questID in pairs(GetQuestsCompleted()) do
            table.insert(ids, questID)
        end
    end
    table.sort(ids)
    return ids
end

local function talentPoints()
    local ok, unspent = pcall(UnitCharacterPoints, "player")
    if ok then return unspent end
    return nil
end

-- XP et or vus en jouant. À la déconnexion, Forever répond 0 à UnitXPMax et GetMoney :
-- on garde alors la dernière valeur lue pendant la partie.
ns.live = {}
function ns.ReadLive()
    local Safe = ns.Safe
    local xpMax = Safe("xpMax", function() return UnitXPMax("player") end)
    if type(xpMax) == "number" and xpMax > 0 then
        ns.live.xp = Safe("xp", function() return UnitXP("player") end) or 0
        ns.live.xpMax = xpMax
        ns.live.rested = Safe("repos", function() return GetXPExhaustion() or 0 end, 0)
    end
    local money = Safe("or", GetMoney)
    if type(money) == "number" then ns.live.money = money end
    return ns.live
end

for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "UPDATE_EXHAUSTION" }) do
    ns.On(event, function() ns.Safe("xp et or", ns.ReadLive) end)
end

function ns.Snapshot(atLogout)
    pending = false
    if not ns.Store.DB() then return end
    local key = ns.CharacterKey()
    local previous = ns.Store.Char(key) or {}
    local Safe = ns.Safe
    local live = atLogout and ns.live or ns.ReadLive()
    ns.Store.SetChar(key, {
        name = UnitName("player"),
        class = Safe("classe", function() return select(2, UnitClass("player")) end),
        faction = UnitFactionGroup and Safe("faction", function() return (UnitFactionGroup("player")) end) or previous.faction,
        level = UnitLevel("player"),
        xp = live.xp or previous.xp,
        xpMax = live.xpMax or previous.xpMax,
        rested = live.rested or previous.rested or 0,
        zone = ns.Zone(),
        subzone = ns.CleanZone(Safe("sous-zone", GetSubZoneText)),
        money = live.money or previous.money,
        talentPointsUnspent = talentPoints(),
        -- En cas d'échec on garde la dernière valeur connue plutôt qu'une liste vide.
        quests = Safe("journal de quêtes", ns.QuestLog, previous.quests or {}),
        completed = kept(Safe("quêtes terminées", completedQuests, previous.completed or {}), previous.completed),
        skills = kept(Safe("métiers", ns.Skills, previous.skills or {}), previous.skills),
        available = ns.available or previous.available,
        played = ns.played or previous.played,
        updatedAt = time(),
        addonVersion = Safe("version", function() return C_AddOns.GetAddOnMetadata(ns.ADDON, "Version") end),
    })
end

-- QUEST_LOG_UPDATE tombe en rafale : on regroupe en un seul instantané.
function ns.ScheduleSnapshot()
    if pending then return end
    pending = true
    C_Timer.After(2, ns.Snapshot)
end

for _, event in ipairs({
    "PLAYER_ENTERING_WORLD", "QUEST_LOG_UPDATE", "QUEST_TURNED_IN", "PLAYER_LEVEL_UP",
    "PLAYER_XP_UPDATE", "SKILL_LINES_CHANGED", "ZONE_CHANGED_NEW_AREA",
}) do
    ns.On(event, ns.ScheduleSnapshot)
end

ns.On("PLAYER_LOGOUT", function()
    if ns.Questie then ns.Safe("quêtes disponibles", ns.Questie.RefreshAvailable) end
    ns.Safe("instantané", function() ns.Snapshot(true) end)
end)
