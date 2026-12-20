-- Chillax : logique métier Fin de jeu (#2) — T0.5 Soulforge & 11 accès/clés Forever.

local _, ns = ...

local function matchesWho(chain, who)
    if chain.faction and who.faction and chain.faction ~= who.faction then return false end
    if chain.classe and who.class and chain.classe ~= who.class then return false end
    return true
end

-- Chaînes applicables au personnage (filtrées par faction et classe).
function ns.EndgameChains(who)
    who = who or (ns.Me and ns.Me()) or {}
    local out = {}
    for _, chain in ipairs(ns.ENDGAME_CHAINS or {}) do
        if matchesWho(chain, who) then
            table.insert(out, chain)
        end
    end
    return out
end

-- Statut d'une étape : auto (toutes les quêtes faites, ou objet en sac), sinon case manuelle.
function ns.EndgameStepStatus(step, who)
    who = who or (ns.Me and ns.Me()) or {}
    local id = "eg-" .. step.id
    local auto = false
    local inLog = false
    if step.quetes and #step.quetes > 0 then
        local allDone = true
        for _, qid in ipairs(step.quetes) do
            local done = ns.QuestDone and ns.QuestDone(qid, who)
            if not done then
                allDone = false
                if ns.QuestInLog and ns.QuestInLog(qid, who) then inLog = true end
            end
        end
        if allDone then auto = true end
    elseif step.items and #step.items > 0 then
        local allOwned = true
        for _, item in ipairs(step.items) do
            local have = ns.BagCount and ns.BagCount(item.id) or 0
            local bank = ns.BankCount and ns.BankCount(item.id) or 0
            if have + bank < (item.qte or 1) then
                allOwned = false
                break
            end
        end
        if allOwned then auto = true end
    end
    local manual = ns.ManualState and ns.ManualState(id)
    local done = auto or (manual ~= nil and manual.done) or false
    return { id = id, auto = auto, done = done, inLog = inLog }
end

-- Résumé de progression d'une chaîne : { done, total, allDone, steps = { { step, status } } }.
function ns.EndgameChainStatus(chain, who)
    local done, total = 0, 0
    local list = {}
    for _, step in ipairs(chain.steps or {}) do
        local st = ns.EndgameStepStatus(step, who)
        total = total + 1
        if st.done then done = done + 1 end
        table.insert(list, { step = step, status = st })
    end
    return { done = done, total = total, allDone = total > 0 and done == total, steps = list }
end
