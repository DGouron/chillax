-- Chillax : calcul de la route (phases, étapes, zones au choix, mode Ultra fast, donjons, talents).

local _, ns = ...

-- Où en est une phase par rapport à ton niveau. C'est ce qui rend la route vivante :
--   "tot"      : il te manque des niveaux, ses quêtes sont orange ou rouges ;
--   "depassee" : tu l'as dépassée, ses quêtes ne rapportent presque plus d'XP ; la route passe à la suite ;
--   "ok"       : elle est à ta mesure.
-- Le second résultat est l'écart en niveaux. En Classic, une quête donne toute son XP
-- jusqu'à 5 niveaux sous toi, puis 80 %, 60 %, 40 %…
ns.FIT = { early = 2, late = 4 }
-- Ultra fast : on quitte une zone dès que ses quêtes passent au vert, deux niveaux au-dessus de sa tranche.
ns.FAST = { early = 2, late = 2 }
function ns.PhaseFit(phase, level)
    local range = phase.range
    if type(range) ~= "table" or not level then return "ok", 0 end
    local rule = phase.rapide and ns.FAST or ns.FIT
    if level < range[1] - rule.early then return "tot", range[1] - level end
    if level > range[2] + rule.late then return "depassee", level - range[2] end
    return "ok", 0
end

-- Les quêtes d'une étape, sans celles qu'une zone choisie retire (un id de quête dans `retire`).
function ns.StepQuests(step, who, retired)
    retired = retired or ns.RetiredSteps(who or ns.Me())
    local quests = {}
    for _, questID in ipairs(step.quests or {}) do
        if not retired[questID] then table.insert(quests, questID) end
    end
    return quests
end

-- Une étape se valide quand ses quêtes sont rendues. `marge` (route Ultra fast) en tolère quelques-unes
-- laissées de côté : une quête introuvable ou trop longue ne bloque pas un hub de quinze quêtes.
-- `bonus` : quêtes lancées par un objet (butin, livre) ; elles ne se prennent pas au hub, alors elles ne
-- comptent que si tu les as prises ou rendues. Un hub qui n'a plus que des bonus en attente est fait.
-- Niveau et niveau requis de chaque quête d'une étape rapide (`niveaux`, `requis`, alignés sur `quests`).
local levelCache = setmetatable({}, { __mode = "k" })
function ns.StepLevels(step)
    local cached = levelCache[step]
    if cached then return cached end
    cached = { level = {}, required = {} }
    for index, questID in ipairs(step.quests or {}) do
        cached.level[questID] = step.niveaux and step.niveaux[index]
        cached.required[questID] = step.requis and step.requis[index]
    end
    levelCache[step] = cached
    return cached
end

-- Une quête rouge (ROUGE niveaux au-dessus de toi) ne se fait pas en solo rapide.
ns.ROUGE = 5

-- Une quête pour ton niveau réel : "grise" (niveau au seuil gris ou dessous : presque plus d'XP, et ses
-- monstres n'en donnent plus), "haute" (rouge, ou niveau requis pas atteint : une suite de quête qui
-- monte trop vite), nil si elle est à faire. Nil aussi sans niveau connu.
function ns.QuestBand(level, required, who)
    local mine = who and who.level
    if type(mine) ~= "number" or mine <= 0 then return nil end
    if level and ns.GreyLevel and level <= ns.GreyLevel(mine) then return "grise" end
    if (level and level >= mine + ns.ROUGE) or (required and required > mine) then return "haute" end
    return nil
end

local function anyStarted(quests, who)
    for _, id in pairs(quests) do
        if who.done(id) or who.inLog(id) then return true end
    end
    return false
end

-- Peux-tu encore obtenir cette quête ? Non si tu as pris ou fait celle qui l'exclut (deux versions d'une
-- même quête), ou s'il lui manque une quête d'avant que la route ne te fera plus faire (grise, ou
-- elle-même impossible). Sans Questie, on ne sait pas : oui.
local possible -- défini plus bas : les deux s'appellent l'une l'autre
function ns.QuestReachable(questID, who, seen)
    local links = ns.Questie and ns.Questie.QuestLinks and ns.Questie.QuestLinks(questID)
    if not links or not who or not (links.single or links.group or links.exclusive) then return true end
    if seen and seen[questID] then return true end -- boucle dans les données : pas de quoi condamner la quête
    seen = seen or {}
    if links.exclusive and anyStarted(links.exclusive, who) then return false end
    seen[questID] = true
    local open = true
    for _, id in pairs(links.group or {}) do open = open and possible(math.abs(id), who, seen) end
    if open and links.single then
        open = false
        for _, id in pairs(links.single) do open = open or possible(math.abs(id), who, seen) end
    end
    seen[questID] = nil
    return open
end

-- Une quête d'avant : prise ou faite, elle ou son autre version, ou encore à faire.
function possible(id, who, seen)
    if who.done(id) or who.inLog(id) then return true end
    local links = ns.Questie.QuestLinks(id)
    if not links or (links.exclusive and anyStarted(links.exclusive, who)) then return true end
    return ns.QuestBand(links.level, nil, who) ~= "grise" and ns.QuestReachable(id, who, seen)
end

-- Une quête prise t'attache-t-elle à cette zone ? Pas si elle se rend ailleurs et n'a plus rien à y faire.
local function tiesTo(phase, questID)
    local info = ns.Questie and ns.Questie.QuestInfo and ns.Safe("quête", function() return ns.Questie.QuestInfo(questID) end)
    if not info then return true end
    local complete = info.delivery or (C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID))
    if not complete or not info.finisherId or not ns.Questie.NpcPosition then return true end
    local spot = ns.Safe("position PNJ", function() return ns.Questie.NpcPosition(info.finisherId, phase.maps and phase.maps[1]) end)
    return not spot or ns.PhaseHasMap(phase, spot.map)
end

-- La zone rapide d'un hub.
local zoneCache = setmetatable({}, { __mode = "k" })
local function fastPhaseOf(step)
    if not zoneCache[step] then
        for _, phase in ipairs(ns.plan.rapide or {}) do
            for _, other in ipairs(phase.steps or {}) do zoneCache[other] = phase end
        end
    end
    return zoneCache[step]
end

-- Une quête compte pour le hub si elle est rendue ; sinon, si elle est à ton niveau et que tu l'as prise
-- ou qu'elle se prend au hub (un bonus lancé par un objet ne compte que pris). Grise ou trop haute, elle
-- ne bloque pas : la route rapide suit ton niveau réel. Impossible à obtenir, elle ne compte pas du tout
-- (pas vérifié pour une trop haute : elle attend de toute façon). Prise et à rendre hors de la zone, elle ne
-- compte plus : rien ne reste à faire ici, et le hub ne doit pas t'envoyer dans une zone hors de la route.
-- Dernier résultat : le niveau qu'attend la moins haute des quêtes trop hautes.
function ns.StepCounts(step, who, retired)
    who = who or ns.Me()
    local bonus = {}
    for _, questID in ipairs(step.bonus or {}) do bonus[questID] = true end
    local levels = ns.StepLevels(step)
    local zone = fastPhaseOf(step)
    local counted, doneCount, touched, ahead, awaited = 0, 0, false, 0, nil
    for _, questID in ipairs(ns.StepQuests(step, who, retired)) do
        local done = who.done(questID)
        local inLog = who.inLog(questID)
        local band = ns.QuestBand(levels.level[questID], levels.required[questID], who)
        if not done and not inLog and not band and not ns.QuestReachable(questID, who) then
            band = "impossible"
        end
        if inLog and not done and zone and not tiesTo(zone, questID) then band = "ailleurs" end
        if done or (not band and (inLog or not bonus[questID])) then
            counted = counted + 1
            if done then doneCount = doneCount + 1 end
        elseif band == "haute" and not inLog and not bonus[questID] then
            ahead = ahead + 1
            local at = math.max((levels.level[questID] or 0) - ns.ROUGE + 1, levels.required[questID] or 0)
            awaited = math.min(awaited or at, at)
        end
        touched = touched or done or inLog
    end
    local needed = counted - math.min(step.marge or 0, math.max(counted - 1, 0))
    -- ahead : quêtes trop hautes pour toi. Un hub qui n'a que ça attend ton niveau, il n'est pas fait.
    return counted, doneCount, needed, touched, ahead, awaited
end

-- Un hub qui n'a plus que des quêtes trop hautes : il attend ton niveau.
function ns.StepWaits(step, who, retired)
    local counted, _, _, _, ahead = ns.StepCounts(step, who, retired)
    return counted == 0 and ahead > 0
end

function ns.StepStatus(step, who, retired)
    who = who or ns.Me()
    local quests = ns.StepQuests(step, who, retired)
    local counted, doneCount, needed, touched, ahead = ns.StepCounts(step, who, retired)
    local allDone = #quests > 0 and ((counted == 0 and ahead == 0) or (counted > 0 and doneCount >= needed))
    local manual = who.manual(step.id)
    return {
        auto = allDone,
        progress = touched and not allDone,
        done = allDone or (manual ~= nil and manual.done) or false,
    }
end

-- Une étape ne vaut pas pour tout le monde : `metier` (ex. "Minage") demande ce métier, `classe` cette
-- classe, et une zone choisie peut retirer des étapes qui dépendaient des phases qu'elle remplace.
function ns.StepFor(step, who, retired)
    if not ns.ForWho(step, who) then return false end
    if (retired or ns.RetiredSteps(who))[step.id] then return false end
    if not step.metier then return true end
    return who.skill ~= nil and who.skill(step.metier) ~= nil
end

-- Les étapes facultatives (option = true : élites, donjons) ne comptent pas dans l'avancement ;
-- celles d'un métier que ce perso n'a pas sont masquées (hidden) et comptées comme faites.
function ns.PhaseStatus(phase, who)
    who = who or ns.Me()
    local doneCount, total, statuses = 0, 0, {}
    local retired = ns.RetiredSteps(who)
    for index, step in ipairs(phase.steps) do
        if not ns.StepFor(step, who, retired) then
            statuses[index] = { hidden = true, done = true }
        else
            statuses[index] = ns.StepStatus(step, who, retired)
        end
        if not step.option and not statuses[index].hidden then
            total = total + 1
            if statuses[index].done then doneCount = doneCount + 1 end
        end
    end
    return { statuses = statuses, doneCount = doneCount, total = total, allDone = doneCount == total }
end

-- Zones au choix ------------------------------------------------------------------------
-- Une alternative (plan.alternatives) prend la place d'une ou plusieurs phases du trajet
-- (`remplace` = un id ou une liste d'ids) : même tranche de niveaux, une autre zone. Elle s'insère à la
-- place de la première phase remplacée ; les autres sortent du trajet. Utile quand un reroll repasse là
-- où le main est déjà allé (trois passages dans la Marche de l'Ouest, par exemple).
-- Le choix est gardé par perso : ChillaxDB.perso[clé].zones[premier id remplacé] = id de l'alternative.

local function alternativeById(id)
    if not id then return nil end
    for _, alt in ipairs(ns.plan.alternatives or {}) do
        if alt.id == id then return alt end
    end
end

-- Les ids des phases qu'une alternative remplace (aucune pour une phase du plan).
function ns.Replaced(phase)
    local replaced = phase and phase.remplace
    if type(replaced) == "table" then return replaced end
    return replaced and { replaced } or {}
end

-- Une phase « couvre » un id : le sien, ou celui d'une phase qu'elle remplace.
function ns.Covers(phase, id)
    if not phase or not id then return false end
    if phase.id == id then return true end
    for _, replaced in ipairs(ns.Replaced(phase)) do
        if replaced == id then return true end
    end
    return false
end

-- Le créneau d'une phase ou d'une alternative : l'id de la (première) phase d'origine.
function ns.SlotOf(id)
    local alt = alternativeById(id)
    return alt and ns.Replaced(alt)[1] or id
end

-- Les alternatives choisies par ce perso, rangées par id de phase remplacée.
local function chosenByPhase(who)
    local perso = who.key and ns.Store.PeekPerso(who.key)
    local chosen = {}
    for slot, id in pairs(perso and perso.zones or {}) do
        local alt = alternativeById(id)
        if alt and ns.Replaced(alt)[1] == slot and ns.ForWho(alt, who) then
            for _, replaced in ipairs(ns.Replaced(alt)) do chosen[replaced] = alt end
        end
    end
    return chosen
end

-- L'alternative choisie par ce perso à la place de cette phase, si elle existe encore et vaut pour lui.
function ns.ZoneChoice(phaseId, who)
    return chosenByPhase(who or ns.Me())[phaseId]
end

-- Ce que les zones choisies retirent ailleurs (`retire`) : des ids d'étape et des ids de quête, dont
-- les quêtes demandaient une phase remplacée (la suite défias aux Carmines, par exemple) et ne seraient
-- jamais disponibles.
function ns.RetiredSteps(who)
    local retired, seen = {}, {}
    for _, alt in pairs(chosenByPhase(who or ns.Me())) do
        if not seen[alt] then
            seen[alt] = true
            for _, id in ipairs(alt.retire or {}) do retired[id] = true end
        end
    end
    return retired
end

-- Les zones possibles à la place d'une phase : celle du plan d'abord, puis les alternatives qui la
-- remplacent. Une seule zone : pas de choix à proposer.
function ns.ZoneOptions(phase, who)
    who = who or ns.Me()
    local slot = ns.SlotOf(phase.id)
    local options = {}
    for _, candidate in ipairs(ns.plan.phases or {}) do
        if candidate.id == slot then table.insert(options, candidate) break end
    end
    for _, alt in ipairs(ns.plan.alternatives or {}) do
        if ns.Covers(alt, slot) and alt.id ~= slot and ns.ForWho(alt, who) then table.insert(options, alt) end
    end
    return options
end

-- Choisit la zone à la place d'une phase pour un perso (par défaut celui connecté). Un id de phase du plan
-- rend le plan. Un seul choix par phase : un choix qui touche les mêmes phases qu'un ancien le remplace.
function ns.SetZone(slot, id, key)
    local perso = ns.Store.Perso(key)
    perso.zones = perso.zones or {}
    local alt = alternativeById(id)
    if alt and not ns.Covers(alt, slot) then alt = nil end
    local touched = {}
    for _, replaced in ipairs(alt and ns.Replaced(alt) or { slot }) do touched[replaced] = true end
    for kept, otherId in pairs(perso.zones) do
        local other = alternativeById(otherId)
        local overlaps = other == nil
        for _, replaced in ipairs(ns.Replaced(other)) do
            if touched[replaced] then overlaps = true end
        end
        if overlaps then perso.zones[kept] = nil end
    end
    if alt then perso.zones[ns.Replaced(alt)[1]] = id end
    ns.Fire("STATE_CHANGED")
end

-- Ultra fast ----------------------------------------------------------------------------
-- Une seconde route faite pour monter vite (plan.rapide) : les zones qui rapportent le plus d'XP de
-- quêtes dans Forever, sans détour ni élite. Utile pour un reroll. Réglage par perso,
-- ChillaxDB.perso[clé].rapide :
--   on      : le mode est coché ;
--   cible   : le niveau où il s'arrête de lui-même (nil : jusqu'à 60) ;
--   relais  : le niveau où tu l'as décoché, pour que la route normale reprenne là ;
--   annonce : la cible déjà annoncée dans le chat.

function ns.FastSettings(who)
    who = who or ns.Me()
    local perso = who.key and ns.Store.PeekPerso(who.key)
    return perso and perso.rapide or {}
end

-- Le mode joue pour ce perso : coché, une route rapide dans le plan, et la cible pas encore atteinte.
function ns.FastActive(who)
    who = who or ns.Me()
    local settings = ns.FastSettings(who)
    if not settings.on or #(ns.plan.rapide or {}) == 0 then return false end
    return not (settings.cible and (who.level or 1) >= settings.cible)
end

-- Le niveau d'où la route normale repart après l'Ultra fast : la cible atteinte, ou le niveau où tu
-- l'as décoché. Rien tant que le mode joue, ni pour un perso qui ne l'a jamais pris.
function ns.FastHandoff(who)
    who = who or ns.Me()
    if ns.FastActive(who) then return nil end
    local settings = ns.FastSettings(who)
    if settings.on and settings.cible then return settings.cible end
    return settings.relais
end

-- Coche ou décoche l'Ultra fast pour un perso (par défaut celui connecté).
function ns.SetFast(on, key)
    local who = key and ns.Other(key) or ns.Me()
    local perso = ns.Store.Perso(key)
    local settings = perso.rapide or {}
    if on then
        settings.relais, settings.annonce = nil, nil
        -- Une cible déjà dépassée ne voudrait rien dire : le mode repart jusqu'à 60.
        if settings.cible and who and (who.level or 1) >= settings.cible then settings.cible = nil end
    elseif who then
        settings.relais = ns.FastActive(who) and who.level or ns.FastHandoff(who)
    end
    settings.on = on and true or false
    perso.rapide = settings
    ns.Fire("STATE_CHANGED")
end

-- Le niveau où l'Ultra fast s'arrête (nil ou 60 : jamais avant 60).
function ns.SetFastTarget(level, key)
    local perso = ns.Store.Perso(key)
    perso.rapide = perso.rapide or {}
    perso.rapide.cible = (level and level < 60) and level or nil
    perso.rapide.annonce = nil
    ns.Fire("STATE_CHANGED")
end

-- Toutes les phases du plan, avec les zones que ce perso a choisies : chaque alternative à la place de
-- la première phase qu'elle remplace, les autres phases remplacées retirées.
-- En Ultra fast, la route rapide prend toute la place ; les sorties à côté (quêtes de classe, donjons)
-- restent, elles ne dépendent pas du trajet.
function ns.RoutePhases(who)
    who = who or ns.Me()
    if ns.FastActive(who) then
        local phases = {}
        for _, phase in ipairs(ns.plan.rapide) do table.insert(phases, phase) end
        for _, phase in ipairs(ns.plan.phases or {}) do
            if phase.cote then table.insert(phases, phase) end
        end
        return phases
    end
    local chosen, placed, phases = chosenByPhase(who), {}, {}
    for _, phase in ipairs(ns.plan.phases or {}) do
        local alt = chosen[phase.id]
        if not alt then
            table.insert(phases, phase)
        elseif not placed[alt] then
            placed[alt] = true
            table.insert(phases, alt)
        end
    end
    return phases
end

-- Les phases du trajet pour ce perso : pas celles d'une autre classe, ni celles « à côté ».
function ns.Legs(who)
    local legs = {}
    for _, phase in ipairs(ns.RoutePhases(who)) do
        if not phase.cote and ns.ForWho(phase, who) then table.insert(legs, phase) end
    end
    return legs
end

-- Restes d'une zone (Ultra fast) : ce qu'il y reste ne vaut plus d'y retourner.
--   part   : tu es déjà dans la zone suivante, et il reste au plus cette part des quêtes ;
--   quetes : tu es ailleurs, au niveau de sortie de la zone, et il reste au plus ce nombre de quêtes,
--            sans aucune à y finir ou à y rendre ;
--   attente : il n'y a plus que des quêtes trop hautes, à ce nombre de niveaux ou plus.
ns.RESTES = { part = 0.25, quetes = 3, attente = 2 }

-- Ce qui reste d'une phase : quêtes à ta portée pas faites, total compté, attaches, niveau attendu.
-- Nil si tu as décoché un de ses hubs : tu veux y revenir.
local function leftovers(phase, status, who)
    local rest, total, tied, awaited = 0, 0, false, nil
    local retired = ns.RetiredSteps(who)
    for index, step in ipairs(phase.steps) do
        local state = status.statuses[index]
        if not state.hidden and not step.option then
            local manual = who.manual(step.id)
            if manual and not manual.done and not state.done then return nil end
            local counted, doneCount, _, _, _, at = ns.StepCounts(step, who, retired)
            total = total + counted
            if not state.done then
                rest = rest + counted - doneCount
                if at then awaited = math.min(awaited or at, at) end
                for _, questID in ipairs(ns.StepQuests(step, who, retired)) do
                    if not tied and who.inLog(questID) and tiesTo(phase, questID) then tied = true end
                end
            end
        end
    end
    return rest, total, tied, awaited
end

-- La phase en cours est-elle à laisser pour la suivante ? Seulement pour le perso connecté : la réponse
-- dépend d'où il est. En vol, on ne fait que passer.
local function leaves(phase, status, following, who)
    if not (phase.rapide and following and who.current) then return false end
    if ns.PhaseFit(following, who.level) ~= "ok" then return false end
    local rest, total, tied, awaited = leftovers(phase, status, who)
    if not rest then return false end
    if rest == 0 and awaited then return awaited - who.level >= ns.RESTES.attente end
    local here = ns.CurrentMap()
    if not here or ns.PhaseHasMap(phase, here) or (UnitOnTaxi and UnitOnTaxi("player")) then return false end
    if ns.PhaseHasMap(following, here) and rest <= total * ns.RESTES.part then return true end
    return not tied and rest <= ns.RESTES.quetes and type(phase.range) == "table" and who.level >= phase.range[2]
end

-- L'état de chaque phase du trajet pour ce perso : avancement, place par rapport au niveau, et
-- `behind` quand une phase plus loin est déjà bouclée : la route ne te renvoie jamais en arrière
-- (une étape bloquante sautée, comme dix dynamites à trouver, ne fige pas tout le trajet).
-- `relayed` : après l'Ultra fast, les phases sous le niveau de sortie sont passées, la route normale
-- reprend là où le mode t'a laissé.
-- `left` : ses restes ne valent plus le retour (ns.RESTES) ; elle compte aussi comme laissée derrière.
function ns.LegStates(who)
    who = who or ns.Me()
    local handoff = ns.FastHandoff(who)
    local legs, states, lastDone = ns.Legs(who), {}, 0
    for index, phase in ipairs(legs) do
        local fit, gap = ns.PhaseFit(phase, who.level)
        local status = ns.PhaseStatus(phase, who)
        states[phase] = { status = status, fit = fit, gap = gap }
        if status.allDone then lastDone = index end
    end
    for index, phase in ipairs(legs) do
        local state = states[phase]
        state.behind = index < lastDone and not state.status.allDone
        state.relayed = handoff ~= nil and not phase.rapide and not state.status.allDone
            and type(phase.range) == "table" and phase.range[2] < handoff
        state.skipped = state.behind or state.relayed or (state.fit == "depassee" and not state.status.allDone)
    end
    local open = {}
    for _, phase in ipairs(legs) do
        if not states[phase].skipped and not states[phase].status.allDone then open[#open + 1] = phase end
    end
    for index, phase in ipairs(open) do
        local state = states[phase]
        if not leaves(phase, state.status, open[index + 1], who) then break end
        state.left, state.behind, state.skipped = true, true, true
    end
    return legs, states
end

-- La route est linéaire : la prochaine étape est la première étape obligatoire non faite du trajet,
-- en sautant les phases que ton niveau a dépassées ou que tu as laissées derrière toi.
-- En Ultra fast, un hub qui n'a que des quêtes trop hautes cède la place aux autres hubs de sa zone.
-- Une mule n'a pas de route.
function ns.NextStep(who)
    who = who or ns.Me()
    if who.profil == "mule" then return nil end
    local legs, states = ns.LegStates(who)
    for _, phase in ipairs(legs) do
        local state = states[phase]
        if not state.skipped then
            local waiting
            for index, step in ipairs(phase.steps) do
                if not step.option and not state.status.statuses[index].done then
                    if not phase.rapide or not ns.StepWaits(step, who) then return phase, step end
                    waiting = waiting or step
                end
            end
            if waiting then return phase, waiting end
        end
    end
end

-- Donjons : le moment idéal. Une sortie en groupe (cote = "groupe") n'entre pas dans le trajet ; on dit
-- seulement quelle étape du trajet tombe au bon moment : celle qui couvre le milieu de sa tranche de
-- niveaux, de préférence sur une carte commune (les Mortemines pendant la Marche de l'Ouest).
-- Une carte commune vaut un niveau et demi d'écart. Renvoie l'étape et le niveau visé.
function ns.DungeonMoment(side, legs)
    local range = side.range
    if type(range) ~= "table" then return nil end
    local target = math.floor((range[1] + range[2]) / 2)
    local best, bestScore
    for index, leg in ipairs(legs) do
        local legRange = leg.range
        if type(legRange) == "table" then
            local distance = 0
            if target < legRange[1] then distance = legRange[1] - target end
            if target > legRange[2] then distance = target - legRange[2] end
            local shared = false
            for _, map in ipairs(side.maps or {}) do
                if ns.PhaseHasMap(leg, map) then shared = true break end
            end
            local score = distance * 10 + (shared and 0 or 15) + index * 0.01
            if not bestScore or score < bestScore then best, bestScore = leg, score end
        end
    end
    return best, target
end

-- Ordre des talents multi-classes (délègue à Domain/Talents.lua si chargé).
function ns.NextTalent()
    if ns.NextTalentFor then return ns.NextTalentFor(ns.Me()) end
    local talentClass = ns.plan.talentClasse
    if talentClass and talentClass ~= ns.Me().class then return nil end
    local level = UnitLevel("player")
    local name = ns.plan.talentOrder and ns.plan.talentOrder[tostring(level + 1)]
    return name and level + 1, name
end
