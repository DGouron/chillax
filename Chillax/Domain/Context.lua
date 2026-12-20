-- Journal → route, et ce qu'il y a à faire là où tu es.

local _, ns = ...

local mapNames = {}
function ns.MapName(map)
    if not map then return nil end
    if mapNames[map] == nil then
        local info = C_Map and C_Map.GetMapInfo and ns.Safe("carte", function() return C_Map.GetMapInfo(map) end)
        mapNames[map] = info and info.name and ns.CleanZone(info.name) or false
    end
    return mapNames[map] or nil
end

function ns.CurrentMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local map = ns.Safe("carte actuelle", function() return C_Map.GetBestMapForUnit("player") end)
    if ns.IsSecret(map) then return nil end
    return map
end

function ns.PhaseHasMap(phase, map)
    for _, candidate in ipairs(phase and phase.maps or {}) do
        if candidate == map then return true end
    end
    return false
end

-- Une phase couvre une quête par la carte où elle se rend, sinon par le nom de zone du journal.
local function phaseCovers(phase, map, zone)
    if map then return ns.PhaseHasMap(phase, map) end
    for _, candidate in ipairs(phase.maps or {}) do
        if zone and ns.MapName(candidate) == zone then return true end
    end
    return false
end

-- Carte où une quête finie se rend (PNJ de rendu d'après Questie), de préférence `preferredMap`.
local function turnInMap(quest, preferredMap)
    if not (quest.complete and quest.finisherId and ns.Questie and ns.Questie.NpcPosition) then return nil end
    local found = ns.Safe("position PNJ", function() return ns.Questie.NpcPosition(quest.finisherId, preferredMap) end)
    return found and found.map or nil
end

-- Les quêtes du journal que la route ne cite pas, rangées sur l'étape du trajet (à partir d'ici)
-- qui passe là où elles se rendent (finies) ou se jouent (en cours). Le reste : `elsewhere`.
function ns.JournalOnRoute()
    local me = ns.Me()
    local here = ns.NextStep(me)
    local all, states = ns.LegStates(me)
    local legs, passed = {}, here == nil
    for _, phase in ipairs(all) do
        if phase == here then passed = true end
        if passed and not states[phase].skipped and not states[phase].status.allDone then
            table.insert(legs, phase)
        end
    end
    local cited = {}
    for _, phase in ipairs(ns.RoutePhases(me)) do
        for _, step in ipairs(phase.steps or {}) do
            for _, questID in ipairs(step.quests or {}) do cited[questID] = true end
        end
    end
    local result = { byPhase = {}, elsewhere = {} }
    for _, quest in ipairs(ns.Safe("journal de quêtes", ns.QuestLog, {}) or {}) do
        if not cited[quest.id] then
            local map = turnInMap(quest)
            local zone = ns.CleanZone(quest.zone)
            local target
            for _, phase in ipairs(legs) do
                if phaseCovers(phase, map, zone) then target = phase break end
            end
            local item = { quest = quest, map = map }
            if target then
                result.byPhase[target.id] = result.byPhase[target.id] or {}
                table.insert(result.byPhase[target.id], item)
            else
                table.insert(result.elsewhere, item)
            end
        end
    end
    -- Les quêtes à rendre d'abord : ce sont elles qui rapportent tout de suite.
    for _, list in pairs(result.byPhase) do
        table.sort(list, function(a, b)
            if a.quest.complete ~= b.quest.complete then return a.quest.complete end
            return (a.quest.title or "") < (b.quest.title or "")
        end)
    end
    return result
end

-- Ce qu'il y a à faire sur une carte : quêtes finies à rendre ici, formations dues ici.
function ns.ThingsHere(map)
    local things = {}
    map = map or ns.CurrentMap()
    if not map then return things end
    for _, quest in ipairs(ns.Safe("journal de quêtes", ns.QuestLog, {}) or {}) do
        if turnInMap(quest, map) == map then
            table.insert(things, { kind = "rendre", label = quest.title, who = quest.finisher, place = { npc = quest.finisherId, map = map } })
        end
    end
    -- Un métier que ce perso n'a pas appris ne mérite pas de rappel : ns.Objectifs l'écarte.
    for _, objectif in ipairs((ns.Objectifs())) do
        local items, focus = ns.RouteState(objectif)
        local item = focus and items[focus]
        if item and item.status.now then
            for _, place in ipairs(item.palier.ou or {}) do
                if ns.ResolvePlace(place) == map then
                    local who = place.nom
                    if not who and place.npc and ns.Questie and ns.Questie.NpcName then
                        who = ns.Safe("nom PNJ", function() return ns.Questie.NpcName(place.npc) end)
                    end
                    table.insert(things, { kind = "formation", label = item.palier.label, who = who, place = place })
                    break
                end
            end
        end
    end
    return things
end

-- Rappels en chat : une fois par session et par chose, coupés avec /chill rappels.
local announced = {}

function ns.RemindHere()
    if not ns.Store.DB() or ns.Store.UI().reminders == false or ns.Store.IsQuiet() then return {} end
    local lines = {}
    for _, thing in ipairs(ns.ThingsHere()) do
        local key = thing.kind .. ":" .. tostring(thing.label)
        if not announced[key] then
            announced[key] = true
            if thing.kind == "rendre" then
                table.insert(lines, string.format("rends « %s » à %s, c'est ici.", thing.label, thing.who or "son PNJ"))
            else
                table.insert(lines, string.format("formation possible ici : %s%s.", thing.label, thing.who and (" chez " .. thing.who) or ""))
            end
        end
    end
    for _, line in ipairs(lines) do print("|cffe2b657Chillax|r : " .. line) end
    return lines
end

-- La carte du joueur n'est à jour qu'un instant après le changement de zone.
ns.On("ZONE_CHANGED_NEW_AREA", function()
    C_Timer.After(2, function() ns.Safe("rappels", ns.RemindHere) end)
end)
ns.On("PLAYER_ENTERING_WORLD", function()
    C_Timer.After(8, function() ns.Safe("rappels", ns.RemindHere) end)
end)
