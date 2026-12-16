-- Chillax : état partagé, instantané du personnage et cases cochées.
-- Le fichier SavedVariables n'est écrit sur disque qu'à la déconnexion ou après /reload.

local ADDON, ns = ...
local frame = CreateFrame("Frame")
ns.handlers = {}
ns.listeners = {}

function ns.On(event, handler)
    if not ns.handlers[event] then
        ns.handlers[event] = {}
        frame:RegisterEvent(event)
    end
    table.insert(ns.handlers[event], handler)
end

frame:SetScript("OnEvent", function(_, event, ...)
    for _, handler in ipairs(ns.handlers[event]) do
        handler(...)
    end
end)

-- Signaux internes entre modules (rafraîchir l'interface, etc.).
function ns.Listen(name, handler)
    ns.listeners[name] = ns.listeners[name] or {}
    table.insert(ns.listeners[name], handler)
end

function ns.Fire(name)
    for _, handler in ipairs(ns.listeners[name] or {}) do
        handler()
    end
end

-- Royaume sans espaces : GetNormalizedRealmName peut manquer au tout début du chargement,
-- et GetRealmName garde les espaces. Les deux donnaient deux clés pour le même perso.
local function realmKey(realm)
    return ((realm or "?"):gsub("%s", ""))
end

-- Juste après la connexion, Forever peut aussi renvoyer un royaume vide : on se rabat sur le
-- dernier royaume connu, sinon le perso aurait une seconde clé (« Gros- » à côté de « Gros-Royaume »).
local function currentRealm()
    for _, getter in ipairs({ GetNormalizedRealmName or false, GetRealmName or false }) do
        if getter then
            local ok, realm = pcall(getter)
            if ok and type(realm) == "string" and realm ~= "" then return realmKey(realm) end
        end
    end
end

function ns.CharacterKey()
    local realm = currentRealm()
    if realm and ns.db then ns.db.realm = realm end
    return (UnitName("player") or "?") .. "-" .. (realm or (ns.db and ns.db.realm) or "")
end

-- Forever renvoie les zones en deux langues : « Bois de la Pénombre (Duskwood) ». On garde le français.
function ns.CleanZone(zone)
    if type(zone) ~= "string" then return zone end
    return (zone:gsub("%s*%b()%s*$", ""))
end

function ns.Zone()
    return ns.CleanZone(ns.Safe("zone", GetRealZoneText))
end

-- Forever change parfois l'API (ex. C_SkillInfo). Chaque morceau de l'instantané est protégé :
-- une fonction absente ne vide plus tout, et l'erreur reste lisible via /chill debug.
function ns.Safe(label, fn, fallback)
    local ok, result = pcall(fn)
    if ok then return result end
    if ns.db then
        ns.db.errors = ns.db.errors or {}
        local list = ns.db.errors
        if #list >= 10 then table.remove(list, 1) end
        table.insert(list, { label = label, message = tostring(result), at = time() })
    end
    return fallback
end

-- Plan et cases cochées sur la page, générés par la synchro (Plan.lua).
ns.plan = Chillax_Plan or { phases = {}, decouvertes = {}, talentOrder = {} }
ns.sync = Chillax_Sync or { etapes = {} }

-- Base persistante. La v1 rangeait un instantané par personnage à la racine : on le déplace.
local function initDB()
    ChillaxDB = ChillaxDB or {}
    local db = ChillaxDB
    db.chars = db.chars or {}
    for key, value in pairs(db) do
        if type(value) == "table" and value.quests and value.completed then
            db.chars[key] = value
            db[key] = nil
        end
    end
    -- Fusionne les doublons de la v2 (royaume avec et sans espaces) : on garde le plus récent.
    for _, store in ipairs({ db.chars, db.journal or {} }) do
        local keys = {}
        for key in pairs(store) do table.insert(keys, key) end
        for _, key in ipairs(keys) do
            local value = store[key]
            local name, realm = key:match("^(.-)%-(.*)$")
            local clean = name and (name .. "-" .. realmKey(realm))
            if clean and clean ~= key then
                local other = store[clean]
                if not other or ((value.updatedAt or #value) > (other.updatedAt or #other)) then store[clean] = value end
                store[key] = nil
            end
        end
    end
    db.revealed = db.revealed or {}
    db.journal = db.journal or {}
    db.perso = db.perso or {}
    db.minimap = db.minimap or { angle = 200 }
    db.ui = db.ui or { tab = "route" }
    ns.MergeBlankRealms(db)
    ns.MigratePerso(db)
    ns.db = db
end

local function count(list) return type(list) == "table" and #list or 0 end

-- Deux fiches du même perso : la plus récente gagne, sans perdre ce qu'elle aurait lu vide.
local function newerChar(a, b)
    local newer, older = a, b
    if (b.updatedAt or 0) > (a.updatedAt or 0) then newer, older = b, a end
    for _, field in ipairs({ "completed", "skills" }) do
        if count(newer[field]) == 0 and count(older[field]) > 0 then newer[field] = older[field] end
    end
    return newer
end

local function mergePerso(a, b)
    local merged = { etapes = {}, richest = math.max(a.richest or 0, b.richest or 0) }
    for _, source in ipairs({ a, b }) do
        for id, state in pairs(source.etapes or {}) do
            local known = merged.etapes[id]
            if not known or (state.at or 0) > (known.at or 0) then merged.etapes[id] = state end
        end
        for key, value in pairs(source) do
            if key ~= "etapes" and key ~= "richest" and merged[key] == nil then merged[key] = value end
        end
    end
    return merged
end

local function longer(a, b) return count(a) >= count(b) and a or b end

-- Les clés sans royaume (« Gros- », « Gros-? ») rejoignent la clé complète du même perso.
-- Le royaume de repli se déduit des fiches déjà écrites avec un royaume.
function ns.MergeBlankRealms(db)
    if not db.realm then
        for key in pairs(db.chars) do
            local realm = key:match("^.-%-(.+)$")
            if realm and realm ~= "?" then db.realm = realm break end
        end
    end
    db.journal, db.perso = db.journal or {}, db.perso or {}
    local stores = { { db.chars, newerChar }, { db.journal, longer }, { db.perso, mergePerso } }
    for _, pair in ipairs(stores) do
        local store, merge = pair[1], pair[2]
        local byName = {}
        for key in pairs(store) do
            local name, realm = key:match("^(.-)%-(.*)$")
            if name then
                byName[name] = byName[name] or { full = {}, blank = {} }
                table.insert((realm == "" or realm == "?") and byName[name].blank or byName[name].full, key)
            end
        end
        for name, keys in pairs(byName) do
            local full
            if #keys.full == 1 then
                full = keys.full[1]
            elseif #keys.full == 0 and db.realm then
                full = name .. "-" .. db.realm
            end
            if full then
                for _, blank in ipairs(keys.blank) do
                    store[full] = store[full] and merge(store[blank], store[full]) or store[blank]
                    store[blank] = nil
                end
            end
        end
    end
end

-- Avant les profils, cases cochées et or le plus haut étaient communs au compte : ils
-- reviennent au perso principal (celui qui a le plus de quêtes terminées).
function ns.MigratePerso(db)
    if db.etapes == nil and db.richest == nil then return end
    local main, best = nil, -1
    for key, char in pairs(db.chars) do
        if count(char.completed) > best then main, best = key, count(char.completed) end
    end
    if main then
        db.perso[main] = mergePerso(db.perso[main] or {}, { etapes = db.etapes or {}, richest = db.richest })
        db.main = db.main or main
    end
    db.etapes, db.richest = nil, nil
end

-- Ce qui appartient à un perso et survit aux instantanés : cases cochées, or le plus haut, profil.
function ns.Perso(key)
    key = key or ns.CharacterKey()
    local perso = ns.db.perso[key]
    if not perso then
        perso = { etapes = {} }
        ns.db.perso[key] = perso
    end
    perso.etapes = perso.etapes or {}
    return perso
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

local function talentPoints()
    local ok, unspent = pcall(UnitCharacterPoints, "player")
    if ok then return unspent end
    return nil
end

-- Étapes de la route ------------------------------------------------------------

-- La case la plus récente gagne : cochée en jeu ou sur la page.
-- Les cases de la page ne valent que pour le perso que la synchro a lu (le principal).
local function syncedFor(key)
    if ns.sync.name then return ns.sync.name == key:match("^(.-)%-") end
    return ns.db.main == nil or ns.db.main == key
end

function ns.ManualState(id, key)
    key = key or ns.CharacterKey()
    local perso = ns.db.perso[key]
    local localState = perso and perso.etapes and perso.etapes[id]
    local synced = syncedFor(key) and ns.sync.etapes and ns.sync.etapes[id] or nil
    if localState and synced then
        return (localState.at or 0) >= (synced.at or 0) and localState or synced
    end
    return localState or synced
end

function ns.SetManual(id, done)
    ns.Perso().etapes[id] = { done = done and true or false, at = time() }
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
    local perso = ns.Perso(key)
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
    local char = ns.db.chars[key]
    if type(char) ~= "table" then return nil end
    local done, inLog = {}, {}
    for _, questID in ipairs(char.completed or {}) do done[questID] = true end
    for _, quest in ipairs(char.quests or {}) do
        if quest.id then inLog[quest.id] = true end
    end
    local perso = ns.db.perso[key] or {}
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
    local perso = who.key and ns.db.perso[who.key]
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
    local perso = ns.Perso(key)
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
    local perso = who.key and ns.db.perso[who.key]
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
    local perso = ns.Perso(key)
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
    local perso = ns.Perso(key)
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

-- L'ordre des talents du plan est écrit pour une classe (talentClasse).
function ns.NextTalent()
    local talentClass = ns.plan.talentClasse
    if talentClass and talentClass ~= ns.Me().class then return nil end
    local level = UnitLevel("player")
    local name = ns.plan.talentOrder and ns.plan.talentOrder[tostring(level + 1)]
    return name and level + 1, name
end

-- Les objectifs de ce perso : ceux de sa classe, et un métier seulement s'il l'a appris.
-- Le second résultat liste les métiers du plan qu'il n'a pas (pour le dire, sans les détailler).
function ns.Objectifs()
    local me = ns.Me()
    local shown, notLearned = {}, {}
    for _, objectif in ipairs(ns.plan.objectifs or {}) do
        if ns.ForWho(objectif, me) then
            if objectif.skill and not ns.Skill(objectif.skill) then
                table.insert(notLearned, objectif)
            else
                table.insert(shown, objectif)
            end
        end
    end
    return shown, notLearned
end

-- Cap sur 60 : métiers, monture, or ----------------------------------------------------

function ns.Skill(name)
    if not name then return nil end
    local wanted = name:lower()
    for _, skill in ipairs(ns.Safe("métiers", ns.Skills, {})) do
        if skill.name == name or (skill.name and skill.name:lower():find(wanted, 1, true)) then
            return skill
        end
    end
end

-- Un palier se valide seul quand le métier atteint `rang`, quand le plafond appris atteint `max`
-- (palier de formation acheté) ou quand le perso atteint `niveau`. Sinon il se coche à la main.
-- `level` et `gold` sont des prérequis : ils disent seulement si le palier est à portée.
function ns.PalierStatus(objectif, palier)
    local id = "obj-" .. palier.id
    local level = UnitLevel("player")
    local skill = objectif.skill and ns.Skill(objectif.skill)
    local auto = false
    if skill then
        if palier.rang and (skill.rank or 0) >= palier.rang then auto = true end
        if palier.max and (skill.max or 0) >= palier.max then auto = true end
    end
    if palier.niveau and level >= palier.niveau then auto = true end
    local rank, cap = skill and skill.rank or 0, skill and skill.max or 0
    if skill and palier.a and rank >= palier.a then auto = true end
    local manual = ns.ManualState(id)
    local money = ns.Safe("or", GetMoney, 0) or 0
    -- Jalon d'or : validé par ce qu'on a en poche, et seulement si on l'a déjà eu une fois (on peut dépenser ensuite).
    if palier.po then
        local perso = ns.Perso()
        perso.richest = math.max(perso.richest or 0, money)
        if perso.richest >= palier.po * 10000 then auto = true end
    end
    local ready = (not palier.level or level >= palier.level) and (not palier.gold or money >= palier.gold * 10000)
        and (not palier.requis or (skill ~= nil and rank >= palier.requis))
    local done = auto or (manual ~= nil and manual.done) or false
    local band = palier.de ~= nil and palier.a ~= nil
    local current = band and not done and skill ~= nil and rank >= palier.de and rank < palier.a
    local kind = palier.type or (palier.max and "formation") or (band and "recolte") or "objet"
    return {
        id = id, auto = auto, done = done, ready = ready, skill = skill, kind = kind,
        band = band,
        current = current,
        -- Dans la tranche, mais le maître plafonne : rien ne monte tant qu'on ne s'est pas formé.
        capped = current and cap <= rank and cap < palier.a,
        -- Une formation qu'on peut prendre tout de suite : c'est elle qu'on met en avant.
        now = not done and ready and kind == "formation" and (not palier.requis or skill ~= nil),
    }
end

-- La route d'un métier : statuts de chaque étape et l'étape à mettre en avant.
-- Priorité : une formation possible maintenant, puis la tranche en cours, puis la première étape restante.
function ns.RouteState(objectif)
    local items, focus, current, firstLeft = {}, nil, nil, nil
    for index, palier in ipairs(objectif.paliers or {}) do
        local status = ns.PalierStatus(objectif, palier)
        items[index] = { palier = palier, status = status }
        if not status.done then
            if status.now and not focus then focus = index end
            if status.current and not current then current = index end
            if not firstLeft then firstLeft = index end
        end
    end
    local chosen = focus or current or firstLeft
    if chosen then items[chosen].status.focus = true end
    return items, chosen
end

-- Carte : épingle Blizzard suivie + TomTom s'il est là ----------------------------------

-- Un lieu = { map, x, y } en 0-100, ou { npc } résolu en jeu par Questie (position réelle de Forever).
function ns.ResolvePlace(place)
    if type(place) ~= "table" then return nil end
    if place.npc and ns.Questie and ns.Questie.NpcPosition then
        local found = ns.Safe("position PNJ", function() return ns.Questie.NpcPosition(place.npc, place.map) end)
        if found then return found.map, found.x, found.y end
    end
    if place.map and place.x and place.y then return place.map, place.x, place.y end
end

local tomtomPoint

function ns.ShowOnMap(place, title)
    local map, x, y = ns.ResolvePlace(place)
    if not map then
        print("|cffe2b657Chillax|r : pas de position connue pour « " .. (title or "?") .. " ».")
        return false
    end
    local nx, ny = x / 100, y / 100
    local tomtom = _G.TomTom
    if tomtom and tomtom.AddWaypoint then
        if tomtomPoint and tomtom.RemoveWaypoint then pcall(tomtom.RemoveWaypoint, tomtom, tomtomPoint) end
        local ok, point = pcall(tomtom.AddWaypoint, tomtom, map, nx, ny, { title = title, from = "Chillax", persistent = false, crazy = true })
        tomtomPoint = ok and point or nil
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
        and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(map)) then
        if pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, nx, ny))
            and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
        end
    end
    -- Ouvrir la carte est interdit en combat : l'épingle et la flèche suffisent.
    if not (InCombatLockdown and InCombatLockdown()) then
        if OpenWorldMap then
            pcall(OpenWorldMap, map)
        elseif WorldMapFrame then
            pcall(ShowUIPanel, WorldMapFrame)
            if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, map) end
        end
    end
    local info = C_Map and C_Map.GetMapInfo and ns.Safe("carte", function() return C_Map.GetMapInfo(map) end)
    print(string.format("|cffe2b657Chillax|r : %s, %s %.1f, %.1f", title or "lieu", info and info.name or ("carte " .. map), x, y))
    return true
end

-- Sacs : ce que tes métiers mangent, ce qui part à la vente -----------------------------

-- Le plan est écrit à la main (« Oeil de tigre », « Epée »), le jeu dit « Œil », « Épée ».
-- On compare donc des noms sans accents, sans majuscules et avec l'apostrophe droite.
local PLAIN = {
    ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["À"] = "a", ["Â"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e",
    ["î"] = "i", ["ï"] = "i", ["Î"] = "i", ["ô"] = "o", ["ö"] = "o", ["Ô"] = "o",
    ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["Ç"] = "c",
    ["œ"] = "oe", ["Œ"] = "oe", ["’"] = "'",
}

function ns.Normalize(name)
    if type(name) ~= "string" then return "" end
    local plain = name:gsub("[\192-\247][\128-\191]*", PLAIN)
    return (plain:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Ce qu'un objet brut donne : un minerai sa barre (« minerai d'argent » → « barre d'argent », un pour un),
-- une étoffe son rouleau (deux étoffes de lin, trois de laine, quatre de soie, cinq de tisse-mage ou runique).
local BOLTS = {
    ["etoffe de lin"] = { "rouleau d'etoffe en lin", 2 },
    ["etoffe de laine"] = { "rouleau d'etoffe de laine", 3 },
    ["etoffe de soie"] = { "rouleau d'etoffe de soie", 4 },
    ["etoffe de tisse-mage"] = { "rouleau de tisse-mage", 5 },
    ["etoffe runique"] = { "rouleau d'etoffe runique", 5 },
}

local function madeInto(key)
    local metal = key:match("^minerai (d.*)$")
    if metal then return "barre " .. metal, 1, "minerai" end
    local bolt = BOLTS[key]
    if bolt then return bolt[1], bolt[2], "tissu" end
end

local function bagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function bagItem(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        return info and info.itemID and {
            id = info.itemID, count = info.stackCount or 1, link = info.hyperlink, quality = info.quality, bound = info.isBound,
        }
    end
    if not GetContainerItemInfo then return nil end
    local _, count, _, quality, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
    return id and { id = id, count = count or 1, link = link, quality = quality }
end

local function itemInfo(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local name, _, quality, itemLevel, _, _, _, _, _, texture, sellPrice, classID, subClassID, bindType = get(id)
    return name, quality, texture, sellPrice, classID, subClassID, bindType, itemLevel
end

-- Contenu des sacs regroupé par objet. Mis en cache jusqu'au prochain BAG_UPDATE.
local bagCache

function ns.Bags()
    if bagCache then return bagCache end
    local byId, items, used, total, partial = {}, {}, 0, 0, false
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local slots = bagSlots(bag)
        total = total + slots
        for slot = 1, slots do
            local item = bagItem(bag, slot)
            if item then
                used = used + 1
                local entry = byId[item.id]
                if not entry then
                    local name, quality, texture, sellPrice, classID, subClassID, bindType, itemLevel = itemInfo(item.id)
                    if not name then partial = true end
                    entry = {
                        id = item.id, count = 0, link = item.link, texture = texture,
                        name = name or (item.link and item.link:match("%[(.-)%]")) or ("objet " .. item.id),
                        quality = item.quality or quality, sellPrice = sellPrice or 0,
                        classID = classID, subClassID = subClassID, bound = item.bound or bindType == 1,
                        itemLevel = itemLevel,
                    }
                    entry.key = ns.Normalize(entry.name)
                    byId[item.id] = entry
                    table.insert(items, entry)
                end
                entry.count = entry.count + item.count
            end
        end
    end
    bagCache = { items = items, used = used, total = total, partial = partial }
    return bagCache
end

-- Combien d'exemplaires d'un objet du plan dans tes sacs, plus ceux que tes minerais ou ton tissu donneront
-- (en exemplaires de l'objet) et la nature de ce brut : "minerai" ou "tissu".
function ns.BagCount(name)
    local key, have, raw, kind = ns.Normalize(name), 0, 0, nil
    for _, entry in ipairs(ns.Bags().items) do
        if entry.key == key then
            have = have + entry.count
        else
            local into, ratio, rawKind = madeInto(entry.key)
            if into == key then
                raw = raw + math.floor(entry.count / ratio)
                kind = rawKind
            end
        end
    end
    return have, raw, kind
end

-- Ce que tes métiers vont encore manger : compos des étapes restantes, métiers appris seulement
-- (sans Couture ni Secourisme, le tissu n'est réclamé par personne : il part à la vente). Une recette
-- `stock` (les rouleaux cousus d'avance) ne compte pas : les étapes suivantes réclament déjà ces rouleaux.
function ns.Needs()
    local needs = {}
    for _, objectif in ipairs(ns.plan.objectifs or {}) do
        if objectif.skill and ns.Skill(objectif.skill) then
            for _, item in ipairs(ns.RouteState(objectif)) do
                local recette = item.palier.recette
                if recette and not recette.stock and not item.status.done then
                    for _, compo in ipairs(recette.compos or {}) do
                        local key = ns.Normalize(compo.nom)
                        needs[key] = (needs[key] or 0) + (compo.qte or 1) * (recette.fois or 1)
                    end
                end
            end
        end
    end
    return needs
end

local GEMS = { "malachite", "oeil de tigre", "agate", "gemme d'ombre", "jade", "citrine", "pierre de lune",
    "aigue-marine", "rubis", "saphir", "diamant", "emeraude", "opale", "topaze", "perle" }
local ALCHEMY_FISH = { "bouche-noire", "nagefeu" }

local function hasAny(key, words)
    for _, word in ipairs(words) do
        if key:find(word, 1, true) then return true end
    end
    return false
end

-- Un vert d'arme ou d'armure se désenchante tant que la route d'enchantement n'est pas finie, si ton rang
-- suffit pour son niveau d'objet (seuils de Classic : 1 jusqu'au niveau d'objet 20, puis 25 de plus tous
-- les 5 niveaux).
function ns.CanDisenchant(entry)
    if entry.quality ~= 2 or not (entry.classID == 2 or entry.classID == 4) then return false end
    local skill = ns.Skill("Enchantement")
    local rank = skill and skill.rank or 0
    if not skill or rank >= 300 then return false end
    local itemLevel = entry.itemLevel or 0
    local needed = itemLevel <= 20 and 1 or 25 * math.ceil((itemLevel - 20) / 5)
    return rank >= needed
end

-- Le destin d'un objet : "caisse", "garder" (tes métiers), "desenchanter", "hv" (hôtel des ventes),
-- "marchand", ou nil. `left` = besoin restant par nom, partagé entre l'objet et le brut qui le donne
-- (barres et minerais, rouleaux et étoffes) : ce qui dépasse part à la vente. Renvoie aussi, pour un brut,
-- combien il en faut par exemplaire de l'objet réclamé.
-- C'est ici que se règle la règle de la bourse : tes métiers mangent ce que tu ramasses, le reste paie.
function ns.ItemFate(entry, left)
    local key = entry.key
    if key:find("caisse", 1, true) then return "caisse" end
    if entry.quality == 0 then return "marchand" end
    if left[key] then
        local keep = math.min(entry.count, left[key])
        left[key] = left[key] - keep
        return "garder", keep, key, 1
    end
    local into, ratio = madeInto(key)
    if into and left[into] then
        local keep = math.min(entry.count, left[into] * ratio)
        left[into] = left[into] - math.ceil(keep / ratio)
        return "garder", keep, into, ratio
    end
    local gem = (entry.classID == nil or entry.classID == 7 or entry.classID == 3) and hasAny(key, GEMS)
    if gem then return "hv" end
    if entry.classID == 7 and entry.subClassID == 7 then                  -- métal et pierre : la forge
        return ns.Skill("Forge") and "garder" or "hv"
    end
    if entry.classID == 7 and entry.subClassID == 5 then return "hv" end -- tissu
    if hasAny(key, ALCHEMY_FISH) then return "hv" end
    if ns.CanDisenchant(entry) then return "desenchanter" end
    if (entry.classID == 2 or entry.classID == 4) and (entry.quality or 0) >= 2 then
        return entry.bound and "marchand" or "hv"
    end
    return nil
end

-- Prix unitaire en cuivre : Auctionator s'il a vu l'objet, sinon le prix du marchand.
function ns.ItemPrice(entry, where)
    if where == "hv" then
        local api = _G.Auctionator and Auctionator.API and Auctionator.API.v1
        if api and api.GetAuctionPriceByItemID then
            local ok, price = pcall(api.GetAuctionPriceByItemID, "Chillax", entry.id)
            if ok and type(price) == "number" and price > 0 then return price, true end
        end
    end
    return entry.sellPrice or 0, false
end

-- Le sac trié : groupes de lignes { entry, count, unit, value, known, need }, valeurs totales.
function ns.SortBags()
    local bags = ns.Bags()
    local needs = ns.Needs()
    local left = {}
    for key, quantity in pairs(needs) do left[key] = quantity end
    -- Barres avant minerais : ce qui est déjà fondu se garde en premier, le minerai en trop se vend.
    local ordered = {}
    for _, entry in ipairs(bags.items) do table.insert(ordered, entry) end
    table.sort(ordered, function(a, b)
        local oreA, oreB = madeInto(a.key) ~= nil, madeInto(b.key) ~= nil
        if oreA ~= oreB then return oreB end
        return a.key < b.key
    end)
    local groups = { caisse = {}, garder = {}, desenchanter = {}, hv = {}, marchand = {} }
    local totals = { hv = 0, marchand = 0, unknown = 0 }
    local function add(group, entry, count, need, surplus)
        if count <= 0 then return end
        local unit, known = ns.ItemPrice(entry, group)
        local row = { entry = entry, count = count, unit = unit, value = unit * count, known = known, need = need, surplus = surplus }
        table.insert(groups[group], row)
        if totals[group] then totals[group] = totals[group] + row.value end
        if group == "hv" and not known then totals.unknown = totals.unknown + 1 end
    end
    for _, entry in ipairs(ordered) do
        local fate, keep, needKey, ratio = ns.ItemFate(entry, left)
        if fate == "garder" and keep then
            local need = needs[needKey] and needs[needKey] * (ratio or 1)
            add("garder", entry, keep, need)
            add("hv", entry, entry.count - keep, need, true)
        elseif fate then
            add(fate, entry, entry.count)
        end
    end
    for _, list in pairs(groups) do
        table.sort(list, function(a, b)
            if a.value ~= b.value then return a.value > b.value end
            return a.entry.key < b.entry.key
        end)
    end
    return { groups = groups, totals = totals, used = bags.used, total = bags.total, partial = bags.partial }
end

ns.On("BAG_UPDATE", function()
    bagCache = nil
    ns.Fire("BAGS_CHANGED")
end)
-- Un nom d'objet pas encore en cache arrive plus tard : on relit les sacs à ce moment-là.
ns.On("GET_ITEM_INFO_RECEIVED", function()
    if bagCache and bagCache.partial then
        bagCache = nil
        ns.Fire("BAGS_CHANGED")
    end
end)

-- Journal → route, et ce qu'il y a à faire là où tu es -----------------------------------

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
    return ns.Safe("carte actuelle", function() return C_Map.GetBestMapForUnit("player") end)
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
    if not ns.db or ns.db.ui.reminders == false then return {} end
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

-- Gisements : où miner maintenant -------------------------------------------------------
-- Le plan donne les amas de filons de chaque zone et leur mélange de minerais. Le classement
-- suit ton rang (quels filons te font monter), ton niveau, ta route, et ce que tu mesures en
-- minant : une zone où tu attends longtemps entre deux filons (bondée) descend d'elle-même.

-- Réglages du classement (voir ns.FarmScore).
local FARM = {
    gapMax = 600,     -- plus de 10 min sans filon : tu faisais autre chose, l'écart ne compte pas
    minSamples = 4,   -- écarts mesurés avant de croire ta mesure
    baseline = 0.5,   -- filons par minute dans une zone calme (un toutes les 2 min)
    forget = 5400,    -- au-delà d'1 h 30 de mesures on divise par deux : la foule change avec l'heure
}
ns.FARM = FARM

-- Chance d'un point de métier sur un filon : orange sûr, jaune presque, vert rarement, gris jamais.
function ns.NodeOdds(requis, rank)
    if not requis or not rank or rank < requis then return 0, "rouge" end
    local gap = rank - requis
    if gap < 25 then return 1, "orange" end
    if gap < 50 then return 0.75, "jaune" end
    if gap < 100 then return 0.25, "vert" end
    return 0, "gris"
end

local oreCache
local function oreTable(data)
    if not oreCache or oreCache.data ~= data then
        oreCache = { data = data, byId = {} }
        for _, ore in ipairs(data.minerais or {}) do oreCache.byId[ore.id] = ore end
    end
    return oreCache.byId
end

-- Points de métier espérés pour un tour de l'amas. Chaque point de spawn porte un filon tiré selon
-- le mélange de l'amas, pondéré par la rareté (l'argent et l'or sortent peu). Les filons trop durs
-- pour ton rang comptent dans le mélange : ils occupent des places sans rien te rapporter.
function ns.AmasGain(amas, rank, minerais)
    local weight, gain, main, mainGain = 0, 0, nil, 0
    for key, count in pairs(amas.minerais or {}) do
        local ore = minerais[key]
        if ore then
            local share = count * (ore.rarete or 1)
            local odds = ns.NodeOdds(ore.requis, rank)
            weight = weight + share
            gain = gain + share * odds
            if share * odds > mainGain then main, mainGain = ore, share * odds end
        end
    end
    if weight == 0 or gain == 0 then return 0, 0, nil end
    return (amas.n or 0) * gain / weight, gain / weight, main
end

-- Mesure en jeu : temps entre deux filons minés sur la même carte.
function ns.RecordNode(map, now)
    if not (ns.db and map) then return end
    ns.db.gisements = ns.db.gisements or {}
    local zone = ns.db.gisements[map] or { nodes = 0, seconds = 0 }
    ns.db.gisements[map] = zone
    if zone.last and now > zone.last and now - zone.last <= FARM.gapMax then
        zone.nodes = zone.nodes + 1
        zone.seconds = zone.seconds + (now - zone.last)
        if zone.seconds > FARM.forget then
            zone.nodes, zone.seconds = zone.nodes / 2, zone.seconds / 2
        end
    end
    zone.last = now
end

-- Filons par minute mesurés sur cette carte, et le nombre d'écarts derrière ; nil tant qu'il y en a trop peu.
function ns.MeasuredRate(map)
    local zone = ns.db and ns.db.gisements and ns.db.gisements[map]
    if not zone or zone.nodes < FARM.minSamples or zone.seconds <= 0 then return nil end
    return zone.nodes * 60 / zone.seconds, zone.nodes
end

local continents = {}
function ns.Continent(map)
    if not map then return nil end
    if continents[map] == nil then
        local found, current = false, map
        for _ = 1, 6 do
            if current == 1414 then found = "kalimdor" break end
            if current == 1415 then found = "ek" break end
            local info = C_Map and C_Map.GetMapInfo and ns.Safe("carte", function() return C_Map.GetMapInfo(current) end)
            if not (info and info.parentMapID and info.parentMapID ~= 0) then break end
            current = info.parentMapID
        end
        continents[map] = found
    end
    return continents[map] or nil
end

-- Cartes de l'étape en cours et des deux suivantes : miner là-bas ne coûte pas de détour.
local function routeMaps()
    local me = ns.Me()
    local maps, here, count = {}, ns.NextStep(me), 0
    if not here then return maps end
    local started = false
    for _, phase in ipairs(ns.Legs(me)) do
        if phase == here then started = true end
        if started and count < 3 then
            count = count + 1
            for _, map in ipairs(phase.maps or {}) do maps[map] = true end
        end
    end
    return maps
end

-- Note finale d'une zone. option = { zone, amas, gain, share, rate }, ctx = { level, map, route, continent }.
-- Renvoie la note (0 = à écarter) et les raisons à afficher.
function ns.FarmScore(option, ctx)
    local zone, reasons = option.zone, {}
    local score = option.gain
    -- Danger : une zone au-dessus de ton niveau se mine, mais plus lentement (mobs, détours).
    local low = zone.niveaux and zone.niveaux[1] or 1
    if ctx.level < low - 6 then return 0, { "trop dangereuse pour l'instant" } end
    if ctx.level < low - 3 then
        score = score * 0.45
        table.insert(reasons, "zone " .. low .. "+ : reste près des routes")
    elseif ctx.level < low then
        score = score * 0.8
        table.insert(reasons, "mobs un peu plus forts que toi")
    end
    -- Trajet : là où tu es, puis ta route, puis l'autre continent (bateau, long voyage).
    if zone.map == ctx.map then
        score = score * 1.25
    elseif ctx.route[zone.map] then
        score = score * 1.1
        table.insert(reasons, "sur ta route")
    elseif ctx.continent and zone.continent and zone.continent ~= ctx.continent then
        score = score * 0.55
        table.insert(reasons, "autre continent")
    end
    -- Ta mesure : une zone bondée descend, une zone calme monte.
    if option.rate then
        score = score * math.max(0.3, math.min(1.3, option.rate / FARM.baseline))
    end
    return score, reasons
end

-- Les zones classées pour ce rang, la meilleure d'abord. Chaque option garde son meilleur amas.
function ns.BestFarm(rank, level, map)
    local data = ns.plan and ns.plan.gisements
    if not (data and rank) then return {} end
    local minerais = oreTable(data)
    local continent = ns.Continent(map)
    for _, zone in ipairs(data.zones or {}) do
        if not continent and zone.map == map then continent = zone.continent end
    end
    local ctx = { level = level or UnitLevel("player"), map = map, route = routeMaps(), continent = continent }
    local list = {}
    for _, zone in ipairs(data.zones or {}) do
        local best, bestGain, bestShare, bestMain = nil, 0, 0, nil
        for _, amas in ipairs(zone.amas or {}) do
            local gain, share, main = ns.AmasGain(amas, rank, minerais)
            if gain > bestGain then best, bestGain, bestShare, bestMain = amas, gain, share, main end
        end
        if best then
            local rate, samples = ns.MeasuredRate(zone.map)
            local option = {
                zone = zone, amas = best, gain = bestGain, share = bestShare, main = bestMain,
                rate = rate, samples = samples, here = zone.map == map,
            }
            option.score, option.reasons = ns.FarmScore(option, ctx)
            if option.score > 0 then table.insert(list, option) end
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    return list
end

-- La meilleure option pour un objectif de récolte, d'après le rang actuel du métier.
function ns.FarmHint(objectif)
    local data = ns.plan and ns.plan.gisements
    if not (data and objectif and objectif.skill == data.metier) then return nil end
    local skill = ns.Skill(objectif.skill)
    if not skill then return nil end
    return ns.BestFarm(skill.rank or 0, UnitLevel("player"), ns.CurrentMap())[1]
end

-- Un filon miné = un sort de récolte réussi (« Minage »). Les ids couvrent les rangs Classic,
-- le nom du sort sert de filet si Forever en a changé.
local GATHER_SPELLS = { [2575] = true, [2576] = true, [3564] = true, [10248] = true }
local spellNames = {}
local function spellName(spellID)
    if spellNames[spellID] == nil then
        local name
        if C_Spell and C_Spell.GetSpellName then
            name = ns.Safe("nom du sort", function() return C_Spell.GetSpellName(spellID) end)
        elseif GetSpellInfo then
            name = ns.Safe("nom du sort", function() return (GetSpellInfo(spellID)) end)
        end
        spellNames[spellID] = name or false
    end
    return spellNames[spellID] or nil
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not spellID then return end
    local data = ns.plan and ns.plan.gisements
    if not data then return end
    local name = not GATHER_SPELLS[spellID] and spellName(spellID)
    if GATHER_SPELLS[spellID] or (name and name:lower() == (data.metier or ""):lower()) then
        ns.RecordNode(ns.CurrentMap(), time())
        ns.Fire("NODE_MINED")
    end
end)

-- Instantané ----------------------------------------------------------------------

local pending = false

-- Juste après la connexion, certaines API répondent une liste vide sans erreur : les quêtes
-- terminées et les métiers ne retombent jamais à zéro, donc une liste vide n'écrase pas une liste connue.
local function kept(fresh, old)
    if type(fresh) == "table" and #fresh == 0 and type(old) == "table" and #old > 0 then return old end
    return fresh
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
    if not ns.db then return end
    local key = ns.CharacterKey()
    local previous = ns.db.chars[key] or {}
    local Safe = ns.Safe
    local live = atLogout and ns.live or ns.ReadLive()
    ns.db.chars[key] = {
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
        skills = kept(Safe("métiers", skills, previous.skills or {}), previous.skills),
        available = ns.available or previous.available,
        played = ns.played or previous.played,
        updatedAt = time(),
        addonVersion = Safe("version", function() return C_AddOns.GetAddOnMetadata(ADDON, "Version") end),
    }
end

-- QUEST_LOG_UPDATE tombe en rafale : on regroupe en un seul instantané.
function ns.ScheduleSnapshot()
    if pending then return end
    pending = true
    C_Timer.After(2, ns.Snapshot)
end

ns.On("ADDON_LOADED", function(name)
    if name == ADDON then
        initDB()
    end
end)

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
