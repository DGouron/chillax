-- Chillax : détecteur de quêtes orphelines (inspiré de addon.orphans dans RXP QuestLog.lua).
-- Repère les quêtes de ton journal qui ne figurent plus sur la suite de ta route,
-- en protégeant toujours les quêtes prêtes à rendre, chronométrées, de classe ou de livres.

local _, ns = ...

local function addQuestIds(set, source)
    if type(source) ~= "table" then return end
    for _, q in ipairs(source) do
        local id = type(q) == "number" and q or (type(q) == "table" and q.id)
        if type(id) == "number" then set[id] = true end
    end
end

-- Construit l'ensemble des quêtes encore utiles pour ce perso.
function ns.ProtectedQuests(who)
    who = who or (ns.Me and ns.Me()) or {}
    local keep = {}
    local plan = ns.plan or {}

    -- Phases restantes de la route normale + hubs Ultra fast non terminés
    for _, leg in ipairs(ns.Legs and ns.Legs(who) or {}) do
        local status = ns.PhaseStatus and ns.PhaseStatus(leg, who)
        if not (status and status.allDone) then
            for _, step in ipairs(leg.steps or {}) do
                addQuestIds(keep, step.quetes)
            end
        end
    end
    for _, phase in ipairs(plan.rapide or {}) do
        if ns.ForWho and ns.ForWho(phase, who) then
            local status = ns.PhaseStatus and ns.PhaseStatus(phase, who)
            if not (status and status.allDone) then
                for _, step in ipairs(phase.steps or {}) do
                    addQuestIds(keep, step.quetes)
                end
            end
        end
    end

    -- Quêtes de livres de bibliothèque
    for _, book in ipairs(plan.livres or {}) do
        if type(book.quete) == "number" then keep[book.quete] = true end
    end

    -- Quêtes chronométrées en cours
    if ns.QuestTimers then
        for qid in pairs(ns.QuestTimers()) do
            keep[qid] = true
        end
    end

    return keep
end

-- Renvoie les quêtes du journal qui ne sont plus utiles sur la route restante.
function ns.OrphanQuests(who)
    who = who or (ns.Me and ns.Me()) or {}
    local log = ns.Safe("journal", ns.QuestLog, {}) or {}
    local keep = ns.ProtectedQuests(who)
    local orphans = {}
    for _, entry in ipairs(log) do
        local qid = entry.id
        -- Ne jamais signaler une quête déjà prête à rendre ou encore sur la route.
        if type(qid) == "number" and not entry.complete and not keep[qid] then
            table.insert(orphans, {
                id = qid,
                title = entry.title or ("Quête " .. qid),
                level = entry.level,
                zone = entry.zone,
            })
        end
    end
    table.sort(orphans, function(a, b)
        local la, lb = a.level or 99, b.level or 99
        if la ~= lb then return la < lb end
        return (a.title or "") < (b.title or "")
    end)
    return orphans
end

-- Abandonne une quête orpheline en toute sécurité (bloqué en combat).
function ns.AbandonOrphan(questID)
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if type(questID) ~= "number" then return false, "invalid" end
    if C_QuestLog and C_QuestLog.SetSelectedQuest and C_QuestLog.SetAbandonQuest and C_QuestLog.AbandonQuest then
        local ok = pcall(function()
            C_QuestLog.SetSelectedQuest(questID)
            C_QuestLog.SetAbandonQuest()
            C_QuestLog.AbandonQuest()
        end)
        return ok
    end
    if GetQuestLogIndexByID and SelectQuestLogEntry and SetAbandonQuest and AbandonQuest then
        local index = GetQuestLogIndexByID(questID)
        if index and index > 0 then
            local ok = pcall(function()
                SelectQuestLogEntry(index)
                SetAbandonQuest()
                AbandonQuest()
            end)
            return ok
        end
    end
    return false, "api"
end
