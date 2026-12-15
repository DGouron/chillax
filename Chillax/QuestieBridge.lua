-- Pont vers Questie : sa base de quêtes enrichit le journal et liste les quêtes disponibles.
-- Tout passe par pcall : si Questie est absent, pas encore chargé ou change d'API, l'addon continue.

local _, ns = ...
local Bridge = {}
ns.Questie = Bridge

local AVAILABLE_LIMIT = 80

local function module(name)
    if type(QuestieLoader) ~= "table" or not QuestieLoader.ImportModule then return nil end
    local ok, result = pcall(QuestieLoader.ImportModule, QuestieLoader, name)
    return ok and result or nil
end

local function areaName(areaId)
    if type(areaId) ~= "number" or areaId <= 0 or not (C_Map and C_Map.GetAreaInfo) then return nil end
    local ok, name = pcall(C_Map.GetAreaInfo, areaId)
    return ok and ns.CleanZone(name) or nil
end

local function npcName(QuestieDB, npcId)
    if not npcId or not QuestieDB.QueryNPCSingle then return nil end
    local ok, name = pcall(QuestieDB.QueryNPCSingle, npcId, "name")
    return ok and ns.CleanZone(name) or nil
end

-- Couleur grise des quêtes en Classic : en dessous, une quête ne rapporte presque plus d'XP.
function ns.GreyLevel(level)
    if level <= 5 then return 0 end
    if level <= 39 then return level - math.floor(level / 10) - 5 end
    if level <= 59 then return level - math.floor(level / 5) - 1 end
    return level - 9
end

function Bridge.QuestInfo(questID)
    local QuestieDB = module("QuestieDB")
    if not QuestieDB or not QuestieDB.GetQuest then return nil end
    local ok, quest = pcall(QuestieDB.GetQuest, questID)
    if not ok or type(quest) ~= "table" then return nil end
    local finishers = quest.Finisher and quest.Finisher.NPC
    local starters = quest.Starts and quest.Starts.NPC
    local objects = quest.Starts and quest.Starts.GameObject
    local finisherId = type(finishers) == "table" and finishers[1] or nil
    return {
        name = quest.name,
        level = quest.questLevel or quest.level,
        requiredLevel = quest.requiredLevel,
        zone = areaName(quest.zoneOrSort),
        finisher = finisherId and npcName(QuestieDB, finisherId) or nil,
        finisherId = finisherId,
        starterId = type(starters) == "table" and starters[1] or nil,
        -- Pas de donneur : un objet du décor à cliquer (avis de recherche, caisse, cadavre).
        starterObjectId = type(objects) == "table" and objects[1] or nil,
        nextQuest = quest.nextQuestInChain,
    }
end

-- XP que rapporte une quête du journal à ton niveau : l'API du jeu d'abord, Questie sinon.
function Bridge.QuestXP(questID)
    if GetQuestLogRewardXP then
        local ok, xp = pcall(GetQuestLogRewardXP, questID)
        if ok and type(xp) == "number" and xp > 0 then return xp end
    end
    local QuestXP = module("QuestXP")
    if QuestXP and QuestXP.GetQuestLogRewardXP then
        local ok, xp = pcall(QuestXP.GetQuestLogRewardXP, QuestXP, questID, false)
        if ok and type(xp) == "number" and xp > 0 then return xp end
    end
    return nil
end

-- Première apparition Questie {[zone] = {{x, y}, ...}} sur une carte de Forever : la carte demandée
-- (un maître présent dans deux villes), sinon la première trouvée.
local function firstSpawn(spawns, preferredMap, ZoneDB)
    if type(spawns) ~= "table" then return nil end
    local zones = {}
    for areaId in pairs(spawns) do table.insert(zones, areaId) end
    table.sort(zones)
    local fallback
    for _, areaId in ipairs(zones) do
        local list = spawns[areaId]
        local point = type(list) == "table" and list[1]
        local okMap, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, areaId)
        if okMap and type(uiMapId) == "number" and uiMapId > 0 and type(point) == "table"
            and type(point[1]) == "number" and point[1] >= 0 then
            local found = { map = uiMapId, x = point[1], y = point[2] }
            if uiMapId == preferredMap then return found end
            fallback = fallback or found
        end
    end
    return fallback
end

local function position(query, id, preferredMap)
    local QuestieDB, ZoneDB = module("QuestieDB"), module("ZoneDB")
    if not id or not QuestieDB or not QuestieDB[query] or not ZoneDB or not ZoneDB.GetUiMapIdByAreaId then return nil end
    local ok, spawns = pcall(QuestieDB[query], id, "spawns")
    if not ok then return nil end
    return firstSpawn(spawns, preferredMap, ZoneDB)
end

-- Position d'un PNJ dans Forever.
function Bridge.NpcPosition(npcId, preferredMap)
    return position("QueryNPCSingle", npcId, preferredMap)
end

-- Position d'un objet du décor (une quête qui démarre en le cliquant).
function Bridge.ObjectPosition(objectId, preferredMap)
    return position("QueryObjectSingle", objectId, preferredMap)
end

function Bridge.ObjectName(objectId)
    local QuestieDB = module("QuestieDB")
    if not objectId or not QuestieDB or not QuestieDB.QueryObjectSingle then return nil end
    local ok, name = pcall(QuestieDB.QueryObjectSingle, objectId, "name")
    return ok and type(name) == "string" and name or nil
end

function Bridge.NpcName(npcId)
    local QuestieDB = module("QuestieDB")
    return QuestieDB and npcName(QuestieDB, npcId) or nil
end

-- Apparitions Questie {[zone] = {{x, y}, ...}} gardées pour une seule carte, avec l'objectif qu'elles servent.
local function spawnsOn(spawns, map, ZoneDB, out, objective)
    if type(spawns) ~= "table" then return end
    for areaId, list in pairs(spawns) do
        local okMap, uiMapId = pcall(ZoneDB.GetUiMapIdByAreaId, ZoneDB, areaId)
        if okMap and uiMapId == map and type(list) == "table" then
            for _, point in ipairs(list) do
                if type(point) == "table" and type(point[1]) == "number" and point[1] >= 0 then
                    out[#out + 1] = { x = point[1], y = point[2], objective = objective }
                end
            end
        end
    end
end

-- Où se fait ce qui reste d'une quête sur une carte : les PNJ à tuer, les objets à cliquer, les PNJ et
-- objets qui lâchent ce qu'elle demande. Les objectifs déjà remplis ne comptent plus : Questie range
-- ObjectiveData dans l'ordre des objectifs du jeu. Chaque point dit son objectif (`objective` = rang).
function Bridge.ObjectivePoints(questID, map)
    local QuestieDB, ZoneDB = module("QuestieDB"), module("ZoneDB")
    if not map or not QuestieDB or not QuestieDB.GetQuest or not ZoneDB or not ZoneDB.GetUiMapIdByAreaId then return {} end
    local ok, quest = pcall(QuestieDB.GetQuest, questID)
    if not ok or type(quest) ~= "table" or type(quest.ObjectiveData) ~= "table" then return {} end
    local finished = {}
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        local okList, list = pcall(C_QuestLog.GetQuestObjectives, questID)
        if okList and type(list) == "table" then
            for index, objective in ipairs(list) do finished[index] = objective.finished end
        end
    end
    local points, current = {}, nil
    local function npc(id)
        if not QuestieDB.QueryNPCSingle then return end
        local okSpawns, spawns = pcall(QuestieDB.QueryNPCSingle, id, "spawns")
        if okSpawns then spawnsOn(spawns, map, ZoneDB, points, current) end
    end
    local function object(id)
        if not QuestieDB.QueryObjectSingle then return end
        local okSpawns, spawns = pcall(QuestieDB.QueryObjectSingle, id, "spawns")
        if okSpawns then spawnsOn(spawns, map, ZoneDB, points, current) end
    end
    local function each(list, fn)
        if type(list) ~= "table" then return end
        for _, id in ipairs(list) do if type(id) == "number" then fn(id) end end
    end
    for index, data in ipairs(quest.ObjectiveData) do
        if not finished[index] and type(data) == "table" then
            current = index
            if data.Type == "monster" then
                npc(data.Id)
            elseif data.Type == "object" then
                object(data.Id)
            elseif data.Type == "killcredit" then
                each(data.IdList, npc)
            elseif data.Type == "item" and QuestieDB.QueryItemSingle then
                local okNpc, drops = pcall(QuestieDB.QueryItemSingle, data.Id, "npcDrops")
                if okNpc then each(drops, npc) end
                local okObj, objects = pcall(QuestieDB.QueryItemSingle, data.Id, "objectDrops")
                if okObj then each(objects, object) end
            end
        end
    end
    return points
end

-- Le suivi de quêtes de Questie se redessine (et se remontre s'il est activé dans ses options).
function Bridge.RefreshTracker()
    local tracker = module("QuestieTracker")
    if tracker and tracker.Update then pcall(tracker.Update, tracker) end
end

-- Questie a fini de calculer les quêtes prenables (quelques secondes après la connexion).
function Bridge.AvailableReady()
    local AvailableQuests = module("AvailableQuests")
    local pool = AvailableQuests and AvailableQuests.__availableQuests
    return type(pool) == "table" and next(pool) ~= nil
end

-- Questie sait si une quête est prenable maintenant (prérequis, niveau, classe). Sans Questie : nil.
function Bridge.IsAvailable(questID)
    local AvailableQuests = module("AvailableQuests")
    local pool = AvailableQuests and AvailableQuests.__availableQuests
    if type(pool) ~= "table" then return nil end
    return pool[questID] == true
end

-- Questie garde les quêtes disponibles dans un tableau interne (questID -> true).
function Bridge.RefreshAvailable()
    local AvailableQuests = module("AvailableQuests")
    local pool = AvailableQuests and AvailableQuests.__availableQuests
    if type(pool) ~= "table" then return ns.available end

    local playerLevel = UnitLevel("player")
    local grey = ns.GreyLevel(playerLevel)
    local list = {}
    for questID in pairs(pool) do
        local info = Bridge.QuestInfo(questID)
        if info and info.name and (info.level or 0) > grey and (info.requiredLevel or 0) <= playerLevel then
            info.id = questID
            table.insert(list, info)
        end
    end
    -- On garde les plus proches de ton niveau, puis on regroupe par zone.
    table.sort(list, function(a, b)
        return math.abs((a.level or 0) - playerLevel) < math.abs((b.level or 0) - playerLevel)
    end)
    while #list > AVAILABLE_LIMIT do
        table.remove(list)
    end
    table.sort(list, function(a, b)
        if (a.zone or "~") ~= (b.zone or "~") then return (a.zone or "~") < (b.zone or "~") end
        return (a.level or 0) < (b.level or 0)
    end)
    ns.available = list
    return list
end

-- La base de Questie se compile quelques secondes après la connexion.
ns.On("PLAYER_ENTERING_WORLD", function()
    C_Timer.After(15, function()
        Bridge.RefreshAvailable()
        ns.ScheduleSnapshot()
    end)
end)

for _, event in ipairs({ "PLAYER_LEVEL_UP", "QUEST_TURNED_IN", "QUEST_ACCEPTED" }) do
    ns.On(event, function()
        C_Timer.After(3, function()
            Bridge.RefreshAvailable()
            ns.Fire("STATE_CHANGED")
        end)
    end)
end
