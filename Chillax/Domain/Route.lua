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

-- Une quête compte pour le hub si elle est rendue ; sinon, si elle est à ton niveau et que tu l'as prise
-- ou qu'elle se prend au hub (un bonus lancé par un objet ne compte que pris). Grise ou trop haute, elle
-- ne bloque pas : la route rapide suit ton niveau réel.
function ns.StepCounts(step, who, retired)
    who = who or ns.Me()
    local bonus = {}
    for _, questID in ipairs(step.bonus or {}) do bonus[questID] = true end
    local levels = ns.StepLevels(step)
    local counted, doneCount, touched, ahead = 0, 0, false, 0
    for _, questID in ipairs(ns.StepQuests(step, who, retired)) do
        local done = who.done(questID)
        local inLog = who.inLog(questID)
        local band = ns.QuestBand(levels.level[questID], levels.required[questID], who)
        if done or (not band and (inLog or not bonus[questID])) then
            counted = counted + 1
            if done then doneCount = doneCount + 1 end
        elseif band == "haute" and not inLog and not bonus[questID] then
            ahead = ahead + 1
        end
        touched = touched or done or inLog
    end
    local needed = counted - math.min(step.marge or 0, math.max(counted - 1, 0))
    -- ahead : quêtes trop hautes pour toi. Un hub qui n'a que ça attend ton niveau, il n'est pas fait.
    return counted, doneCount, needed, touched, ahead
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

-- L'état de chaque phase du trajet pour ce perso : avancement, place par rapport au niveau, et
-- `behind` quand une phase plus loin est déjà bouclée : la route ne te renvoie jamais en arrière
-- (une étape bloquante sautée, comme dix dynamites à trouver, ne fige pas tout le trajet).
-- `relayed` : après l'Ultra fast, les phases sous le niveau de sortie sont passées, la route normale
-- reprend là où le mode t'a laissé.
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
    return legs, states
end

-- La route est linéaire : la prochaine étape est la première étape obligatoire non faite du trajet,
-- en sautant les phases que ton niveau a dépassées ou que tu as laissées derrière toi.
-- Une mule n'a pas de route.
function ns.NextStep(who)
    who = who or ns.Me()
    if who.profil == "mule" then return nil end
    local legs, states = ns.LegStates(who)
    for _, phase in ipairs(legs) do
        local state = states[phase]
        if not state.skipped then
            for index, step in ipairs(phase.steps) do
                if not step.option and not state.status.statuses[index].done then
                    return phase, step
                end
            end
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
