-- Moteur de guidage : ce qu'il y a à faire dans le hub en cours, geste par geste.

local _, ns = ...
local Engine = ns.GuideEngine
local ASPECT = Engine.ASPECT

-- Les gestes d'un hub -----------------------------------------------------------------------

local points = {}
local function clearPoints() points = {} end
ns.On("ZONE_CHANGED_NEW_AREA", clearPoints)

local function questInfo(questID)
    if not ns.Questie then return nil end
    return ns.Safe("quête", function() return ns.Questie.QuestInfo(questID) end)
end

local function npcSpot(npcId, prefer)
    if not npcId or not ns.Questie then return nil end
    local found = ns.Safe("position PNJ", function() return ns.Questie.NpcPosition(npcId, prefer) end)
    if not found then return nil end
    return found, ns.Safe("nom PNJ", function() return ns.Questie.NpcName(npcId) end)
end

-- Voisinage des points d'une quête, par grille : comparer chaque point à tous les autres gelait le jeu une
-- seconde sur les quêtes à mille apparitions. `crowd` compte les voisins à moins de ns.GUIDE.camp et s'arrête
-- à ns.GUIDE.voisins : au-delà, c'est un camp, le nombre exact ne sert à personne. Rend la liste allégée des
-- apparitions collées (moins d'ECART) : la flèche dit « tu y es » de plus loin que ça.
local ECART = 1.2
local function thinPoints(list)
    local camp, enough = ns.GUIDE.camp, ns.GUIDE.voisins
    local grid, spots, kept = {}, {}, {}
    local function aspectOf(map)
        local size = ns.MapYards(map)
        return size and size.w / size.h or ASPECT
    end
    for _, point in ipairs(list) do
        local px, py = point.x * aspectOf(point.map), point.y
        local column = math.floor(px / camp) * 1000 + math.floor(py / camp)
        local cells = grid[point.map] or {}
        grid[point.map] = cells
        cells[column] = cells[column] or {}
        local cell = cells[column]
        cell[#cell + 1] = point
        point.px, point.py, point.cell = px, py, column
    end
    for _, point in ipairs(list) do
        local crowd = 0
        for column = -1, 1 do
            for row = -1, 1 do
                for _, other in ipairs(crowd < enough and grid[point.map][point.cell + column * 1000 + row] or {}) do
                    if other ~= point then
                        local dx, dy = other.px - point.px, other.py - point.py
                        if dx * dx + dy * dy <= camp * camp then crowd = crowd + 1 end
                        if crowd >= enough then break end
                    end
                end
            end
        end
        point.crowd = crowd
        local spot = table.concat({ point.map, math.floor(point.px / ECART), math.floor(point.py / ECART),
            point.objective or 0, point.action or "", crowd >= enough and 1 or 0 }, ":")
        if not spots[spot] then
            spots[spot] = true
            kept[#kept + 1] = point
        end
    end
    for _, point in ipairs(list) do point.px, point.py, point.cell = nil, nil, nil end
    return kept
end

-- Où se fait ce qui reste d'une quête, sur les cartes de la zone. La clé suit l'état des objectifs :
-- un objectif rempli retire ses points sans vider tout le cache à chaque monstre tué.
-- Chaque point garde son objectif et compte ses voisins (`crowd`) : un camp plutôt qu'un monstre égaré.
local function objectivePoints(questID, maps, signature)
    local key = questID .. ":" .. (signature or "")
    if points[key] then return points[key] end
    local list = {}
    if ns.Questie and ns.Questie.ObjectivePoints then
        for _, map in ipairs(maps) do
            local found = ns.Safe("objectifs", function() return ns.Questie.ObjectivePoints(questID, map) end, {}) or {}
            for _, point in ipairs(found) do
                list[#list + 1] = { map = map, x = point.x, y = point.y, objective = point.objective, action = point.action }
            end
        end
    end
    list = thinPoints(list)
    points[key] = list
    return list
end

-- Ce qu'il reste à faire d'une quête du journal : le premier objectif pas rempli (« Loup : 3/8 »).
local function nextObjective(entry)
    for _, objective in ipairs(entry and entry.objectives or {}) do
        if not objective.done and objective.text then return objective.text end
    end
end

-- Texte de chaque objectif encore ouvert, par rang (« Truand défias tué : 0/5 »).
local function objectiveTexts(entry)
    local texts = {}
    for index, objective in ipairs(entry and entry.objectives or {}) do
        if not objective.done and objective.text then texts[index] = objective.text end
    end
    return texts
end

local function signature(entry)
    local parts = {}
    for _, objective in ipairs(entry and entry.objectives or {}) do parts[#parts + 1] = objective.done and "1" or "0" end
    return table.concat(parts)
end

-- Prête à rendre : finie, ou une simple livraison (aucun objectif, le jeu ne la dit pas finie).
local function ready(questID, entry)
    if entry.complete then return true end
    if entry.failed or #(entry.objectives or {}) > 0 then return false end
    local info = questInfo(questID)
    return info ~= nil and info.delivery == true
end

function ns.QuestReady(entry) return ready(entry.id, entry) end

local makeTurnIn, makeObjectives

-- Rendre : le PNJ qui la reprend, de préférence sur la carte où tu es.
function makeTurnIn(hub, questID, entry)
    local info = questInfo(questID) or {}
    local spot, npc = npcSpot((entry and entry.finisherId) or info.finisherId, hub.prefer)
    return {
        kind = "rendre", quest = questID, name = (entry and entry.title) or info.name or ("Quête " .. questID),
        npc = npc or (entry and entry.finisher), map = spot and spot.map, x = spot and spot.x, y = spot and spot.y,
    }
end

-- Faire : les points des objectifs qui restent. Sans point connu (escorte, exploration), le geste
-- reste dans la liste sans flèche.
function makeObjectives(hub, questID, entry)
    local info = questInfo(questID) or {}
    return {
        kind = "faire", quest = questID, state = entry and signature(entry), name = (entry and entry.title) or info.name or ("Quête " .. questID),
        note = nextObjective(entry), texts = objectiveTexts(entry),
        points = objectivePoints(questID, hub.maps, entry and signature(entry)),
        follow = function() return makeTurnIn(hub, questID, nil) end,
    }
end

-- Un objet du décor qui lance une quête (avis de recherche, caisse) : où il est, et son nom.
local function objectSpot(objectId, prefer)
    if not objectId or not ns.Questie or not ns.Questie.ObjectPosition then return nil end
    local found = ns.Safe("position objet", function() return ns.Questie.ObjectPosition(objectId, prefer) end)
    if not found then return nil end
    local name = ns.Safe("nom objet", function() return ns.Questie.ObjectName(objectId) end)
    return found, "objet : " .. (name or "à cliquer")
end

-- Prendre : le donneur d'après Questie, sinon l'objet qui la lance, sinon le lieu du hub.
local function makePickUp(hub, questID)
    local info = questInfo(questID) or {}
    local spot, npc = npcSpot(info.starterId, hub.prefer)
    if not spot then spot, npc = objectSpot(info.starterObjectId, hub.prefer) end
    if not spot then
        local ou = hub.step.ou and hub.step.ou[1]
        if ou and ou.map then spot, npc = { map = ou.map, x = ou.x, y = ou.y }, ou.nom end
    end
    return {
        kind = "prendre", quest = questID, name = info.name or ("Quête " .. questID), npc = npc,
        map = spot and spot.map, x = spot and spot.x, y = spot and spot.y,
        follow = function()
            local doing = makeObjectives(hub, questID, nil)
            if #doing.points == 0 then return makeTurnIn(hub, questID, nil) end
            return doing
        end,
    }
end

-- En arrivant : prendre le point de vol, lier sa pierre de foyer. Le maître de vol ou l'aubergiste.
local function makeStop(leg)
    local spot, npc = npcSpot(leg.pnj, leg.sur)
    return {
        kind = leg.type, name = leg.texte, npc = npc, note = leg.note, leg = leg,
        map = spot and spot.map, x = spot and spot.x, y = spot and spot.y,
    }
end

-- Une suite de quête que Questie dit prenable maintenant.
local function unlocked(questID)
    local questie = ns.Questie
    if not questie or not questie.QuestLinks or not questie.IsAvailable then return false end
    local links = ns.Safe("suite", function() return questie.QuestLinks(questID) end)
    if not links or not (links.single or links.group) then return false end
    return ns.Safe("disponible", function() return questie.IsAvailable(questID) end) == true
end

local function contains(list, value)
    for _, item in ipairs(list) do if item == value then return true end end
    return false
end

-- Quête chronométrée : le geste et ses suites (objectifs faits → rendre) gardent l'échéance.
local function markTimed(gesture, deadline)
    gesture.timed, gesture.deadline = true, deadline
    local follow = gesture.follow
    if follow then
        gesture.follow = function()
            local nextGesture = follow()
            if nextGesture then markTimed(nextGesture, deadline) end
            return nextGesture
        end
    end
    return gesture
end

-- Quête ratée (chrono écoulé, escorte morte) : l'abandonner, puis la reprendre chez son donneur.
local function makeRetake(hub, questID, entry)
    local gesture = makePickUp(hub, questID)
    gesture.kind, gesture.follow = "reprendre", nil
    gesture.name = (entry and entry.title) or gesture.name
    gesture.npc = "ratée : abandonne-la, puis reprends-la · " .. (gesture.npc or "son donneur")
    return gesture
end

-- Cible active du guidage : en Ultra fast, le prochain hub ; en route normale, la phase du Director
-- si un objectif est épinglé ou si le guidage normal adaptatif (/chill guide normal) est actif.
function ns.GuideAlways(who)
    who = who or ns.Me()
    local perso = who.key and ns.Store and ns.Store.PeekPerso and ns.Store.PeekPerso(who.key)
    return perso and perso.guideAlways == true or false
end

function ns.SetGuideAlways(on, key)
    local perso = ns.Store.Perso(key)
    perso.guideAlways = on and true or false
    ns.Fire("STATE_CHANGED")
end

function ns.GuideTarget(who)
    who = who or ns.Me()
    if ns.FastActive(who) then
        local phase, step = ns.NextStep(who)
        if phase and phase.rapide then return phase, step end
        return nil
    end
    local pinned = ns.PinnedGoal and ns.PinnedGoal(who)
    if not pinned and not ns.GuideAlways(who) then return nil end
    local rec = ns.Direct and ns.Safe("director guidage", function() return ns.Direct(who) end)
    local phase = rec and rec.primary and rec.primary.phase
    if not phase then return nil end
    local status = ns.PhaseStatus(phase, who)
    local fallback
    for index, step in ipairs(phase.steps or {}) do
        local st = status.statuses and status.statuses[index]
        if st and not st.hidden and not st.done then
            if not step.option then return phase, step end
            fallback = fallback or step
        end
    end
    if fallback then return phase, fallback end
    return nil
end

-- Le hub (Ultra fast) ou l'étape adaptative (route normale / objectif épinglé) et ses gestes possibles.
-- Les quêtes du journal prises ailleurs dans la zone comptent aussi : on ne les laisse pas en plan.
function ns.HubGestures(who)
    who = who or ns.Me()
    -- Détour demandé (sac de couchage, récompense) : il prend la place de la route jusqu'à sa fin.
    local detour = ns.DuvetHub(who) or ns.DetourHub(who)
    if detour then return detour end
    local phase, step = ns.GuideTarget(who)
    if not phase or not step then return nil end
    local here = ns.CurrentMap()
    local maps = {}
    if here and ns.PhaseHasMap(phase, here) then maps[1] = here end
    for _, map in ipairs(phase.maps or {}) do
        if not contains(maps, map) then maps[#maps + 1] = map end
    end
    local hub = { phase = phase, step = step, maps = maps, prefer = maps[1], gestures = {}, current = {} }

    local log, timed, finished = {}, {}, {}
    for _, entry in ipairs(ns.Safe("journal", ns.QuestLog, {}) or {}) do
        log[entry.id] = entry
        if entry.timeLeft and not entry.failed then timed[#timed + 1] = entry end
        if entry.finisherId and ready(entry.id, entry) then finished[#finished + 1] = entry end
    end
    -- Une quête chronométrée se fait où qu'elle soit : ses objectifs d'abord sur ta carte.
    local timedMaps = {}
    if here then timedMaps[1] = here end
    for _, map in ipairs(maps) do
        if not contains(timedMaps, map) then timedMaps[#timedMaps + 1] = map end
    end
    local timedHub = { phase = phase, step = step, maps = timedMaps, prefer = here or hub.prefer }
    local now = GetTime and GetTime() or 0

    local stepQuests = ns.StepQuests(step, who)
    local seen = {}
    local bonus = {}
    for _, questID in ipairs(step.bonus or {}) do bonus[questID] = true end
    -- Grises ou trop hautes pour ton niveau réel (ns.QuestBand) : on ne les propose pas ; prises, on ne
    -- les fait pas maintenant, on les rend seulement si elles sont finies.
    local levels, required = {}, {}
    for _, other in ipairs(phase.steps or {}) do
        local known = ns.StepLevels(other)
        for questID, level in pairs(known.level) do levels[questID] = level end
        for questID, level in pairs(known.required) do required[questID] = level end
    end
    local function offLevel(questID, entry)
        return ns.QuestBand((entry and entry.level) or levels[questID], required[questID], who) ~= nil
    end
    local function add(questID, mayPickUp)
        if seen[questID] then return end
        seen[questID] = true
        if who.done(questID) then return end
        local entry = log[questID]
        if entry and entry.failed then
            table.insert(hub.gestures, makeRetake(hub, questID, entry))
            table.insert(hub.current, { quest = questID, name = entry.title or ("Quête " .. questID), failed = true })
            return
        end
        -- Le chrono passe avant le niveau : une quête prise et chronométrée se termine.
        if entry and not entry.timeLeft and offLevel(questID, entry) and not ready(questID, entry) then return end
        if entry then
            local where = entry.timeLeft and timedHub or hub
            local complete = ready(questID, entry)
            local gesture = complete and makeTurnIn(where, questID, entry) or makeObjectives(where, questID, entry)
            -- À rendre hors de la zone et de ta carte : elle reste dans le journal, sans retenir le hub.
            gesture.ailleurs = complete and gesture.map ~= nil and gesture.map ~= here
                and not contains(maps, gesture.map) or nil
            -- Sur la route rapide, pas de détour exprès : elle se rend quand tu passes dans sa zone.
            gesture.enPassant = gesture.ailleurs and phase.rapide or nil
            local row = { quest = questID, name = gesture.name, complete = complete, note = gesture.note }
            table.insert(hub.gestures, gesture)
            if entry.timeLeft then
                markTimed(gesture, now + entry.timeLeft)
                row.deadline = gesture.deadline
                table.insert(hub.current, 1, row)
            else
                table.insert(hub.current, row)
            end
        elseif mayPickUp and not bonus[questID] and not offLevel(questID) then
            -- Questie sait si elle est prenable (niveau, quête d'avant) ; sans Questie, on la propose.
            local available = ns.Questie and ns.Questie.IsAvailable and ns.Safe("disponible", function()
                return ns.Questie.IsAvailable(questID)
            end)
            if available ~= false and ns.QuestReachable(questID, who) then
                table.insert(hub.gestures, makePickUp(hub, questID))
            end
        end
    end
    for _, questID in ipairs(stepQuests) do
        add(questID, true)
    end
    for _, other in ipairs(phase.steps or {}) do
        if other ~= step then
            for _, questID in ipairs(ns.StepQuests(other, who)) do
                if log[questID] then add(questID, false) end
            end
        end
    end
    -- Chronométrée prise hors de la route (autre zone, quête libre) : elle compte quand même.
    for _, entry in ipairs(timed) do add(entry.id, false) end
    -- Finie (ou simple livraison) et rendue ici, d'où qu'elle vienne : de l'XP au passage, et parfois une suite.
    for _, entry in ipairs(finished) do
        local spot = not seen[entry.id] and npcSpot(entry.finisherId, here or hub.prefer)
        if spot and (spot.map == here or contains(maps, spot.map)) then
            local before = #hub.gestures
            add(entry.id, false)
            if #hub.gestures > before then hub.gestures[#hub.gestures].why = ns.T("why_passage") end
        end
    end
    -- La chaîne du sac de couchage, si sa prochaine halte est ici ; pas pendant un trajet vers la zone.
    local duvet = contains(maps, here) and ns.DuvetGesture(here, who)
    if duvet and not seen[duvet.quest] then table.insert(hub.gestures, duvet) end
    -- Hub suivant : ses quêtes à prendre, seulement quand tu passes à côté (règles « à portée »). Prises
    -- en avance, elles rejoignent ce hub comme les autres quêtes du journal : pas de retour au même endroit.
    local nextStep
    for index, other in ipairs(phase.steps or {}) do
        if other == step then nextStep = phase.steps[index + 1] break end
    end
    if nextStep then
        local nextBonus = {}
        for _, questID in ipairs(nextStep.bonus or {}) do nextBonus[questID] = true end
        for _, questID in ipairs(ns.StepQuests(nextStep, who)) do
            if not seen[questID] and not log[questID] and not nextBonus[questID] then
                local before = #hub.gestures
                add(questID, true)
                local added = hub.gestures[#hub.gestures]
                if #hub.gestures > before and added.kind == "prendre" then added.ahead, added.why = true, ns.T("why_avance") end
            end
        end
    end
    -- Hubs déjà passés : une quête qu'une autre vient de débloquer, seulement quand tu es à côté du donneur.
    for _, other in ipairs(phase.rapide and phase.steps or {}) do
        if other == step then break end
        for _, questID in ipairs(ns.StepQuests(other, who)) do
            if not seen[questID] and unlocked(questID) then
                local before = #hub.gestures
                add(questID, true)
                local added = hub.gestures[#hub.gestures]
                if #hub.gestures > before then added.ahead, added.why = true, ns.T("why_suite") end
            end
        end
    end
    -- Point de vol et foyer de la zone, dans le hub où ils tombent (le premier de la phase par défaut).
    local firstStep = phase.steps and phase.steps[1]
    for _, leg in ipairs(phase.voyage or {}) do
        if (leg.type == "pv" or leg.type == "foyer") and ns.PhaseHasMap(phase, leg.sur)
            and (leg.etape or (firstStep and firstStep.id)) == step.id and not ns.LegDone(leg) then
            table.insert(hub.gestures, makeStop(leg))
        end
    end
    -- Étape sans quêtes (route normale / donjon / point de repère) : vise le premier lieu `step.ou`.
    if #stepQuests == 0 and type(step.ou) == "table" and #step.ou > 0 then
        local place = step.ou[1]
        local map, x, y = ns.ResolvePlace(place)
        if map and x and y then
            table.insert(hub.gestures, {
                kind = "prendre",
                name = step.label or phase.title,
                npc = place.nom or phase.zone,
                points = { { map = map, x = x, y = y } },
            })
        end
    end
    local _, doneCount, needed = ns.StepCounts(step, who)
    hub.done, hub.needed = doneCount, needed
    return hub
end

Engine.clearPoints = clearPoints
Engine.npcSpot = npcSpot
Engine.contains = contains
