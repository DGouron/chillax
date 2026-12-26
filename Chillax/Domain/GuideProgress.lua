-- Moteur de guidage : passer d'un hub au suivant sur la route rapide.

local _, ns = ...
local Engine = ns.GuideEngine

-- Avancement des hubs ----------------------------------------------------------------------

-- Un hub où il ne reste rien à prendre ni rien dans ton journal (niveau trop bas, quête d'avant faite
-- ailleurs, quête que Questie ne propose pas) ne doit pas figer la route. Il est passé tout seul après
-- `vide` secondes, le temps que Questie montre une éventuelle suite de quête, et seulement une fois que
-- Questie a calculé les quêtes prenables. Coché comme à la main : décochable dans l'onglet Route.
local emptyStep, emptySince

local function questGestures(found)
    local count = 0
    for _, item in ipairs(found.gestures) do if item.quest and not item.ahead and not item.ailleurs and not item.duvet then count = count + 1 end end
    return count
end

local function skipEmptyHub(found, onRetry)
    if not (found and found.phase and found.phase.rapide) then
        emptyStep = nil
        return false
    end
    -- Un hub qui n'a plus que des quêtes trop hautes pour toi attend ton niveau : on ne le passe pas. S'il
    -- compte aussi une quête à ton niveau mais pas prenable (sa quête d'avant est dans un autre hub), il est passé.
    if questGestures(found) > 0 or ns.StepWaits(found.step) then
        emptyStep = nil
        return false
    end
    local ready = ns.Questie and ns.Questie.AvailableReady and ns.Safe("Questie prêt", ns.Questie.AvailableReady)
    if not ready then return false end
    local now = GetTime and GetTime() or 0
    if emptyStep ~= found.step.id then
        emptyStep, emptySince = found.step.id, now
        C_Timer.After(ns.GUIDE.vide + 0.5, function()
            if onRetry then onRetry() end
        end)
        return false
    end
    if now - emptySince < ns.GUIDE.vide then return false end
    emptyStep = nil
    local left = 0
    for _, questID in ipairs(ns.StepQuests(found.step)) do
        if not ns.QuestDone(questID) then left = left + 1 end
    end
    print(string.format("|cffe2b657Chillax|r : hub « %s » passé, rien à y prendre pour l'instant (%d quête%s non faite%s). "
        .. "Décoche-le dans l'onglet Route pour y revenir.", found.step.label or found.step.id, left,
        left > 1 and "s" or "", left > 1 and "s" or ""))
    ns.SetManual(found.step.id, true)
    return true
end

-- La route rapide ne revient pas en arrière. Un hub passé est coché en partant (comme à la main,
-- décochable dans l'onglet Route) : en montant de niveau, une suite de quête qui était trop haute
-- redevient faisable, mais elle ne te renvoie pas au hub d'avant.
local function stepOrder()
    local order, count = {}, 0
    for _, phase in ipairs(ns.RoutePhases()) do
        if phase.rapide then
            for _, step in ipairs(phase.steps or {}) do
                count = count + 1
                order[step.id] = count
            end
        end
    end
    return order
end

-- Zones laissées avec des restes (ns.RESTES) : leurs hubs sont cochés, pour que repasser par là (le
-- bateau d'Auberdine) ne rouvre pas la zone. Un message le dit ; décocher un hub y ramène.
local function leaveBehind(found)
    local legs, states = ns.LegStates()
    local names, steps = {}, {}
    for _, phase in ipairs(legs) do
        if phase == found.phase then break end
        if states[phase].left then
            names[#names + 1] = phase.title
            for index, step in ipairs(phase.steps) do
                if not step.option and not states[phase].status.statuses[index].done then steps[#steps + 1] = step.id end
            end
        end
    end
    if #steps == 0 then return end
    print(string.format("|cffe2b657Chillax|r : %s laissé derrière, ce qu'il y reste ne vaut plus le détour. "
        .. "Décoche un de ses hubs dans l'onglet Route pour y revenir.", table.concat(names, ", ")))
    for _, id in ipairs(steps) do ns.SetManual(id, true) end
end

local function keepForward(found)
    if not (found and found.phase and found.phase.rapide) then return end
    local fast = found and ns.Store.Perso().rapide
    if not fast then return end
    leaveBehind(found)
    local previous, current = fast.hub, found.step.id
    if previous == current then return end
    fast.hub = current
    if not previous then return end
    local order = stepOrder()
    if not order[previous] or not order[current] or order[previous] > order[current] then return end
    local state = ns.ManualState(previous)
    if state then return end -- déjà coché, ou décoché exprès pour y revenir
    ns.SetManual(previous, true)
end

Engine.skipEmptyHub = skipEmptyHub
Engine.keepForward = keepForward
