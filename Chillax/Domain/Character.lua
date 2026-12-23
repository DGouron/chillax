-- Chillax : clé de personnage, lecture des quêtes et métiers, cases cochées et profils « qui ».

local _, ns = ...

-- Juste après la connexion, Forever peut aussi renvoyer un royaume vide : on se rabat sur le
-- dernier royaume connu, sinon le perso aurait une seconde clé (« Gros- » à côté de « Gros-Royaume »).
local function currentRealm()
    for _, getter in ipairs({ GetNormalizedRealmName or false, GetRealmName or false }) do
        if getter then
            local ok, realm = pcall(getter)
            if ok and type(realm) == "string" and realm ~= "" then return ns.RealmKey(realm) end
        end
    end
end

function ns.CharacterKey()
    local realm = currentRealm()
    if realm then ns.Store.SetLastRealm(realm) end
    return (UnitName("player") or "?") .. "-" .. (realm or ns.Store.LastRealm() or "")
end

-- Camp du joueur ; Alliance tant que le jeu ne répond pas.
function ns.PlayerFaction()
    if type(UnitFactionGroup) == "function" then
        local ok, faction = pcall(UnitFactionGroup, "player")
        if ok and (faction == "Alliance" or faction == "Horde") then return faction end
    end
    return "Alliance"
end

-- Quêtes ----------------------------------------------------------------------

function ns.QuestDone(questID)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
        return C_QuestLog.IsQuestFlaggedCompleted(questID) and true or false
    end
    return IsQuestFlaggedCompleted and IsQuestFlaggedCompleted(questID) and true or false
end

function ns.QuestInLog(questID)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        return C_QuestLog.GetLogIndexForQuestID(questID) ~= nil
    end
    return GetQuestLogIndexByID ~= nil and (GetQuestLogIndexByID(questID) or 0) > 0
end

-- Quêtes chronométrées : secondes restantes par quête. Seul le jeu le sait (la base de Questie n'a pas
-- de chrono) : Forever donne { questID, questTimer } pour chaque chrono en cours.
function ns.QuestTimers()
    local timers = {}
    if not (C_QuestLog and C_QuestLog.GetQuestTimers) then return timers end
    local ok, list = pcall(C_QuestLog.GetQuestTimers)
    if not ok or type(list) ~= "table" then return timers end
    for _, info in ipairs(list) do
        if type(info) == "table" and info.questID and type(info.questTimer) == "number" then
            timers[info.questID] = info.questTimer
        end
    end
    return timers
end

-- Une quête du journal ratée (chrono écoulé, escorte morte) : il faut l'abandonner et la reprendre.
function ns.QuestFailed(questID)
    return C_QuestLog and C_QuestLog.IsFailed and C_QuestLog.IsFailed(questID) and true or false
end

local function questInfo(index)
    if C_QuestLog and C_QuestLog.GetInfo then
        return C_QuestLog.GetInfo(index)
    end
    local title, level, _, isHeader, _, _, _, questID = GetQuestLogTitle(index)
    return title and { title = title, level = level, isHeader = isHeader, questID = questID }
end

function ns.QuestLog()
    local quests, header = {}, nil
    local timers = ns.QuestTimers()
    local numEntries = C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetNumQuestLogEntries()
        or GetNumQuestLogEntries()
    for index = 1, numEntries do
        local info = questInfo(index)
        if info then
            if info.isHeader then
                header = info.title
            elseif info.questID and info.questID > 0 then
                local objectives = {}
                local rawObjectives = C_QuestLog and C_QuestLog.GetQuestObjectives and C_QuestLog.GetQuestObjectives(info.questID)
                for _, objective in ipairs(rawObjectives or {}) do
                    table.insert(objectives, {
                        text = objective.text,
                        done = objective.finished and true or false,
                    })
                end
                local extra = ns.Questie and ns.Questie.QuestInfo(info.questID) or {}
                table.insert(quests, {
                    id = info.questID,
                    title = info.title,
                    -- Forever renvoie 0 pour le niveau d'une quête du journal : on prend celui de Questie.
                    level = (info.level and info.level > 0) and info.level or extra.level,
                    requiredLevel = extra.requiredLevel,
                    zone = header or extra.zone,
                    finisher = extra.finisher,
                    finisherId = extra.finisherId,
                    complete = C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(info.questID) or false,
                    failed = ns.QuestFailed(info.questID),
                    timeLeft = timers[info.questID],
                    objectives = objectives,
                })
            end
        end
    end
    return quests
end

-- Forever n'a plus GetNumSkillLines/GetSkillLineInfo : seulement C_SkillInfo (même constat dans QuestieCompat).
local function skills()
    local list = {}
    local seen = {}
    if C_SkillInfo and C_SkillInfo.GetNumSkillLines then
        for index = 1, C_SkillInfo.GetNumSkillLines() do
            local line = C_SkillInfo.GetSkillLineInfo(index)
            -- Forever liste chaque métier deux fois : on ne garde que la première ligne.
            if line and not line.isHeader and line.name and not seen[line.name] then
                seen[line.name] = true
                table.insert(list, {
                    name = line.name,
                    rank = line.rank or line.skillRank,
                    max = line.maxRank or line.skillMaxRank or line.max,
                })
            end
        end
    end
    return list
end
ns.Skills = skills

-- Étapes de la route ------------------------------------------------------------

-- La case la plus récente gagne : cochée en jeu ou sur la page.
-- Les cases de la page ne valent que pour le perso que la synchro a lu (le principal).
local function syncedFor(key)
    local syncName = ns.Store.SyncName()
    if syncName then return syncName == key:match("^(.-)%-") end
    local main = ns.Store.MainKey()
    return main == nil or main == key
end

function ns.ManualState(id, key)
    key = key or ns.CharacterKey()
    local perso = ns.Store.PeekPerso(key)
    local localState = perso and perso.etapes and perso.etapes[id]
    local synced = syncedFor(key) and ns.sync.etapes and ns.sync.etapes[id] or nil
    if localState and synced then
        return (localState.at or 0) >= (synced.at or 0) and localState or synced
    end
    return localState or synced
end

function ns.SetManual(id, done)
    ns.Store.Perso().etapes[id] = { done = done and true or false, at = time() }
    ns.Fire("STATE_CHANGED")
end

-- Profils ------------------------------------------------------------------------------
-- « Qui » : le perso connecté (API du jeu) ou un autre perso du compte (son dernier instantané).
-- Toute la route se calcule pour un « qui » : c'est ce qui permet de voir où en sont les rerolls.

ns.PROFILS = {
    route = "Route : la feuille de route complète",
    mule = "Mule : pas de route, juste les sacs, l'or et les métiers",
}

function ns.Me()
    local key = ns.CharacterKey()
    local perso = ns.Store.Perso(key)
    return {
        key = key,
        current = true,
        name = UnitName("player"),
        level = UnitLevel("player"),
        class = ns.Safe("classe", function() return select(2, UnitClass("player")) end),
        faction = UnitFactionGroup and ns.Safe("faction", function() return (UnitFactionGroup("player")) end) or nil,
        profil = perso.profil or "route",
        done = ns.QuestDone,
        inLog = ns.QuestInLog,
        manual = function(id) return ns.ManualState(id, key) end,
        skill = ns.Skill,
    }
end

function ns.Other(key)
    if key == ns.CharacterKey() then return ns.Me() end
    local char = ns.Store.Char(key)
    if type(char) ~= "table" then return nil end
    local done, inLog = {}, {}
    for _, questID in ipairs(char.completed or {}) do done[questID] = true end
    for _, quest in ipairs(char.quests or {}) do
        if quest.id then inLog[quest.id] = true end
    end
    local perso = ns.Store.PeekPerso(key) or {}
    local known = char.skills or {}
    return {
        key = key,
        name = char.name,
        level = char.level or 1,
        class = char.class,
        faction = char.faction,
        profil = perso.profil or "route",
        done = function(questID) return done[questID] or false end,
        inLog = function(questID) return inLog[questID] or false end,
        manual = function(id) return ns.ManualState(id, key) end,
        skill = function(name)
            for _, skill in ipairs(known) do
                if skill.name == name then return skill end
            end
        end,
    }
end

-- Une phase, un objectif ou un palier marqué `classe` (ex. "PALADIN") ne vaut que pour cette classe.
function ns.ForWho(item, who)
    if item.classe and who.class and item.classe ~= who.class then return false end
    if item.faction and who.faction and item.faction ~= who.faction then return false end
    return true
end
