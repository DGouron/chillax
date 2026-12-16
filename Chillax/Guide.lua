-- Guidage Ultra fast. Quand tu coches l'Ultra fast, le but est d'aller au plus vite : le hub en cours
-- devient une suite de gestes (prendre, faire, rendre) dans l'ordre qui évite les allers-retours, avec
-- une flèche vers le prochain. Le cadre remplace le suivi de Questie, qu'on cache sans toucher à ses
-- réglages : il revient dès que le mode s'arrête.

local _, ns = ...

-- proche   : rayon (en % de la hauteur de la carte) où l'on prend et rend tout avant de partir ;
-- arrive   : sous cette distance, tu y es ;
-- camp     : une apparition d'objectif compte comme un camp si au moins `voisins` autres sont à moins
--            de `camp` : la flèche préfère un camp à une apparition isolée ;
-- liste    : quêtes en cours montrées sous le geste ;
-- tournee  : gestes listés dans l'onglet Route.
-- vide     : secondes sans rien à prendre ni à faire dans un hub avant de le passer.
ns.GUIDE = { proche = 8, arrive = 1.5, camp = 5, voisins = 2, liste = 5, tournee = 8, vide = 10 }

local HUGE = math.huge
local ASPECT = 1.5 -- largeur / hauteur d'une carte de zone, quand le jeu ne donne pas sa taille
local atan2 = math.atan2 or math.atan
local unpack = unpack or table.unpack

-- Position et distances ------------------------------------------------------------------

local sizes = {}
-- Taille d'une carte en mètres (yards) : { w, h }, ou nil si le client ne sait pas la donner.
function ns.MapYards(map)
    if sizes[map] ~= nil then return sizes[map] or nil end
    local w, h
    if C_Map and C_Map.GetMapWorldSize then
        local ok, a, b = pcall(C_Map.GetMapWorldSize, map)
        if ok and type(a) == "number" and a > 0 and type(b) == "number" and b > 0 then w, h = a, b end
    end
    if not w and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        -- Coin nord-ouest et coin sud-est : dans le monde, x va vers le nord et y vers l'ouest.
        local ok1, _, p1 = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
        local ok2, _, p2 = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
        if ok1 and ok2 and p1 and p2 and p1.GetXY then
            local x1, y1 = p1:GetXY()
            local x2, y2 = p2:GetXY()
            if x1 and x2 and math.abs(y2 - y1) > 0 then w, h = math.abs(y2 - y1), math.abs(x2 - x1) end
        end
    end
    sizes[map] = w and { w = w, h = h } or false
    return sizes[map] or nil
end

-- Où tu es : { map, x, y } en 0-100, ou nil (instance, écran de chargement).
function ns.PlayerSpot()
    local map = ns.CurrentMap()
    if not map or not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, point = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or type(point) ~= "table" or not point.GetXY then return nil end
    local x, y = point:GetXY()
    if not x or not y or (x == 0 and y == 0) then return nil end
    return { map = map, x = x * 100, y = y * 100 }
end

-- Écart entre toi et un point de la même carte, en % de sa hauteur (nil sur une autre carte).
-- dx vers l'est, dy vers le sud, à la même échelle.
function ns.Gap(pos, map, x, y)
    if not pos or not map or map ~= pos.map or not x or not y then return nil end
    local size = ns.MapYards(map)
    local aspect = size and size.w / size.h or ASPECT
    local dx, dy = (x - pos.x) * aspect, y - pos.y
    return math.sqrt(dx * dx + dy * dy), dx, dy
end

-- Rotation de la flèche (radians, sens inverse des aiguilles d'une montre, 0 = droit devant).
-- GetPlayerFacing : 0 au nord, pi/2 à l'ouest.
function ns.ArrowAngle(dx, dy, facing)
    return atan2(-dx, -dy) - (facing or 0)
end

local function yards(map, gap)
    local size = map and ns.MapYards(map)
    if not size or not gap then return nil end
    return gap / 100 * size.h
end

-- Coordonnées du monde d'un point de carte : { continent, north, west } en mètres (yards), ou nil
-- (instance, carte sans repère). `keep` garde le résultat : pour les points fixes, pas pour toi.
local worldCache = {}
function ns.WorldPos(map, x, y, keep)
    if not map or not x or not y or not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local key = keep and (map .. ":" .. x .. ":" .. y)
    if key and worldCache[key] ~= nil then return worldCache[key] or nil end
    local value = false
    local ok, continent, point = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(x / 100, y / 100))
    if ok and continent and point and point.GetXY then
        local north, west = point:GetXY()
        if north and west then value = { continent = continent, north = north, west = west } end
    end
    if key then worldCache[key] = value end
    return value or nil
end

-- Écart vers un point d'une autre carte du même continent, à vol d'oiseau : mètres, dx vers l'est,
-- dy vers le sud (même repère que ns.Gap, pour la flèche).
function ns.WorldGap(pos, map, x, y)
    if not pos then return nil end
    local from, to = ns.WorldPos(pos.map, pos.x, pos.y), ns.WorldPos(map, x, y, true)
    if not from or not to or from.continent ~= to.continent then return nil end
    local dx, dy = from.west - to.west, from.north - to.north
    return math.sqrt(dx * dx + dy * dy), dx, dy
end

-- Une cible pour la flèche : mètres (nil si le jeu ne donne pas l'échelle), dx, dy, et si tu y es.
-- Sur ta carte, l'échelle de la carte ; sur une autre du même continent, les coordonnées du monde.
function ns.Aim(pos, target)
    if not pos or not target or not target.map then return nil end
    local gap, dx, dy = ns.Gap(pos, target.map, target.x, target.y)
    if gap then return yards(target.map, gap), dx, dy, gap <= ns.GUIDE.arrive end
    local far, wx, wy = ns.WorldGap(pos, target.map, target.x, target.y)
    if far then return far, wx, wy, false end
end

-- Étapes de trajet faites ailleurs que sur la route : point de vol pris, pierre de foyer liée ---------

-- saut : au-delà de cette distance (mètres) entre deux secondes, un changement de carte n'est pas un
--        pas (bateau, tram, pierre de foyer, mort) : on n'en apprend pas de passage.
ns.TRAJET = { saut = 60 }

local function plain(text)
    return (tostring(text or ""):lower():gsub("’", "'"):gsub("[%s%p]", ""))
end

-- Pierre de foyer liée à `lieu`, le nom que rend GetBindLocation (casse, espaces, ponctuation ignorés).
local function boundAt(lieu)
    local bind = GetBindLocation and ns.Safe("foyer", GetBindLocation)
    return bind ~= nil and lieu ~= nil and plain(bind) == plain(lieu)
end

-- Un point de vol (pv) ou un foyer est fait d'après le jeu ; les déplacements, d'après ta carte.
function ns.LegDone(leg)
    if leg.type == "pv" then
        local known = ns.db and ns.Perso().pv
        return known ~= nil and known[leg.sur] ~= nil
    elseif leg.type == "foyer" then
        return boundAt(leg.lieu)
    end
    return false
end

-- Points de vol connus de ce perso : parler à un maître (la carte des vols s'ouvre), décoller, atterrir.
local function knowFlightPoint(map)
    if not map or not ns.db then return end
    local perso = ns.Perso()
    perso.pv = perso.pv or {}
    if perso.pv[map] then return end
    perso.pv[map] = time and time() or 0
    ns.Fire("STATE_CHANGED")
end
ns.On("TAXIMAP_OPENED", function() knowFlightPoint(ns.CurrentMap()) end)

-- Les gestes d'un hub -----------------------------------------------------------------------

local points = {}
local function clearPoints() points = {} end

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
                list[#list + 1] = { map = map, x = point.x, y = point.y, objective = point.objective }
            end
        end
    end
    for _, point in ipairs(list) do
        local crowd = 0
        for _, other in ipairs(list) do
            if other ~= point then
                local gap = ns.Gap(point, other.map, other.x, other.y)
                if gap and gap <= ns.GUIDE.camp then crowd = crowd + 1 end
            end
        end
        point.crowd = crowd
    end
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
        kind = "faire", quest = questID, name = (entry and entry.title) or info.name or ("Quête " .. questID),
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

-- Le hub en cours de la route rapide et ses gestes possibles maintenant. Nil hors Ultra fast.
-- Les quêtes du journal prises ailleurs dans la zone comptent aussi : on ne les laisse pas en plan.
function ns.HubGestures(who)
    who = who or ns.Me()
    if not ns.FastActive(who) then return nil end
    local phase, step = ns.NextStep(who)
    if not phase or not phase.rapide then return nil end
    local here = ns.CurrentMap()
    local maps = {}
    if here and ns.PhaseHasMap(phase, here) then maps[1] = here end
    for _, map in ipairs(phase.maps or {}) do
        if not contains(maps, map) then maps[#maps + 1] = map end
    end
    local hub = { phase = phase, step = step, maps = maps, prefer = maps[1], gestures = {}, current = {} }

    local log, timed = {}, {}
    for _, entry in ipairs(ns.Safe("journal", ns.QuestLog, {}) or {}) do
        log[entry.id] = entry
        if entry.timeLeft and not entry.failed then timed[#timed + 1] = entry end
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
        if entry and not entry.timeLeft and offLevel(questID, entry) and not entry.complete then return end
        if entry then
            local where = entry.timeLeft and timedHub or hub
            local gesture = entry.complete and makeTurnIn(where, questID, entry) or makeObjectives(where, questID, entry)
            local row = { quest = questID, name = gesture.name, complete = entry.complete, note = gesture.note }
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
            if available ~= false then table.insert(hub.gestures, makePickUp(hub, questID)) end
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
    -- Point de vol et foyer de la zone, dans le hub où ils tombent (le premier de la phase par défaut).
    local firstStep = phase.steps and phase.steps[1]
    for _, leg in ipairs(phase.voyage or {}) do
        if (leg.type == "pv" or leg.type == "foyer") and ns.PhaseHasMap(phase, leg.sur)
            and (leg.etape or (firstStep and firstStep.id)) == step.id and not ns.LegDone(leg) then
            table.insert(hub.gestures, makeStop(leg))
        end
    end
    local _, doneCount, needed = ns.StepCounts(step, who)
    hub.done, hub.needed = doneCount, needed
    return hub
end

-- L'ordre ---------------------------------------------------------------------------------

-- Le point d'un geste le plus proche de toi : le PNJ, ou le plus proche des points d'objectif.
-- Pour des objectifs : le camp le plus proche (un point entouré d'autres), et une apparition isolée
-- seulement s'il n'y a pas de camp sur la carte.
local function reach(gesture, pos)
    if gesture.points then
        local best, bestPoint, lone, lonePoint
        for _, point in ipairs(gesture.points) do
            local gap = ns.Gap(pos, point.map, point.x, point.y)
            if gap then
                if (point.crowd or 0) >= ns.GUIDE.voisins then
                    if not best or gap < best then best, bestPoint = gap, point end
                elseif not lone or gap < lone then
                    lone, lonePoint = gap, point
                end
            end
        end
        if best then return best, bestPoint end
        return lone, lonePoint or gesture.points[1]
    end
    if gesture.map then
        return ns.Gap(pos, gesture.map, gesture.x, gesture.y), gesture
    end
end

-- Ce que le cadre écrit sous le geste : le PNJ, ou l'objectif que vise la flèche (« Truand défias tué :
-- 0/5 » quand elle pointe un truand), pas forcément le premier de la quête.
function ns.GestureWhere(gesture, point)
    if gesture.npc then return gesture.npc end
    if point and point.objective and gesture.texts and gesture.texts[point.objective] then
        return gesture.texts[point.objective]
    end
    return gesture.note
end

-- La règle de vitesse, dans cet ordre :
--   C. une quête chronométrée d'abord, où qu'elle soit : la finir, puis la rendre (sinon elle échoue),
--   0. point de vol et foyer à portée (dix secondes, et la suite du trajet en dépend),
--   1. prendre ce qui est à portée (on vide le hub avant de partir),
--   2. rendre ce qui est à portée (l'XP tout de suite, et la suite de la quête se débloque),
--   3. faire l'objectif le plus proche (les objectifs proches s'enchaînent sans retour),
--   4. rendre le reste, 5. prendre le reste, 6. le point de vol et le foyer s'ils sont loin.
-- Une quête ratée se reprend comme une quête à prendre (« reprendre »), juste après elle.
ns.GUIDE_ORDER = {
    { timed = true },
    { kind = "pv", near = true },
    { kind = "foyer", near = true },
    { kind = "prendre", near = true },
    { kind = "reprendre", near = true },
    { kind = "rendre", near = true },
    { kind = "faire" },
    { kind = "rendre" },
    { kind = "prendre" },
    { kind = "reprendre" },
    { kind = "pv" },
    { kind = "foyer" },
}

-- Le temps, pour une quête chronométrée -----------------------------------------------------------

-- Ta vitesse de course (monture comprise), en mètres (yards) par seconde.
local function pace()
    if GetUnitSpeed then
        local ok, _, run = pcall(GetUnitSpeed, "player")
        if ok and type(run) == "number" and run > 0 then return run end
    end
    return ns.CHRONO.vitesse
end

-- Secondes pour aller d'un point à un autre, à vol d'oiseau (nil si le jeu ne donne pas l'échelle).
local function walk(from, to, speed)
    if not from or not to or not to.map then return nil end
    local distance = ns.Aim(from, to)
    return distance and distance / speed
end

-- Secondes sur place : parler au PNJ, ou ce qui reste des objectifs (« Loup tué : 3/8 » → 5 monstres).
function ns.GestureSeconds(gesture)
    if gesture.kind ~= "faire" then return ns.CHRONO.parler end
    local total = 0
    for _, text in pairs(gesture.texts or {}) do
        local have, need = tostring(text):match("(%d+)%s*/%s*(%d+)")
        if have then
            total = total + math.max(0, tonumber(need) - tonumber(have)) * ns.CHRONO.unite
        else
            total = total + ns.CHRONO.objectif
        end
    end
    return total > 0 and total or ns.CHRONO.objectif
end

-- Ce qu'il faut encore à la quête chronométrée depuis `pos` : y aller, la faire, revenir la rendre.
-- Secondes et point visé, ou nil si on ne sait pas mesurer (on ne prend alors aucun risque).
local function chronoNeed(timed, pos, speed)
    local _, point = reach(timed, pos)
    local go = point and walk(pos, point, speed)
    if not go then return nil end
    local need = go + ns.GestureSeconds(timed)
    if timed.kind == "faire" and timed.follow then
        if timed.turnIn == nil then timed.turnIn = timed.follow() or false end
        local back = timed.turnIn and walk(point, timed.turnIn, speed)
        need = need + (back or 0) + ns.CHRONO.parler
    end
    return need, point
end

-- Gestes rapides qu'on peut glisser avant une quête chronométrée, s'ils sont à portée.
local QUICK = { pv = true, foyer = true, prendre = true, rendre = true }

-- Un geste rapide à portée qui ne met pas le chrono en danger : geste, point, écart, secondes de
-- détour ; nil sinon. Le détour tient si (ce qu'il faut à la quête + le détour) × securite + reserve
-- reste sous le temps restant. `spent` : secondes déjà passées (tournée simulée).
function ns.ChronoDetour(gestures, timed, pos, spent)
    local left = ns.ChronoLeft(timed)
    if not left or not pos then return nil end
    left = left - (spent or 0)
    local speed = pace()
    local need, aimPoint = chronoNeed(timed, pos, speed)
    local direct = need and walk(pos, aimPoint, speed)
    if not direct then return nil end
    for _, rule in ipairs(ns.GUIDE_ORDER) do
        if rule.near and QUICK[rule.kind] then
            local best, bestGap, bestPoint, bestExtra
            for _, gesture in ipairs(gestures) do
                if gesture.kind == rule.kind and not gesture.timed then
                    local gap, point = reach(gesture, pos)
                    local there = gap and gap <= ns.GUIDE.proche and walk(pos, point, speed)
                    local onward = there and walk(point, aimPoint, speed)
                    if onward then
                        local extra = math.max(0, there + ns.CHRONO.parler + onward - direct)
                        local fits = (need + extra) * ns.CHRONO.securite + ns.CHRONO.reserve <= left
                        if fits and (not best or gap < bestGap) then
                            best, bestGap, bestPoint, bestExtra = gesture, gap, point, extra
                        end
                    end
                end
            end
            if best then return best, bestPoint, bestGap, bestExtra end
        end
    end
end

-- La quête chronométrée la plus pressée parmi des gestes, ou nil.
function ns.ChronoGesture(gestures)
    local urgent
    for _, gesture in ipairs(gestures or {}) do
        if gesture.timed and (not urgent or (gesture.deadline or HUGE) < (urgent.deadline or HUGE)) then urgent = gesture end
    end
    return urgent
end

-- Le prochain geste depuis `pos` : le geste, son point visé ({ map, x, y } ou nil), la distance, et les
-- secondes de détour quand un geste rapide passe avant une quête chronométrée (le chrono tient).
function ns.PickGesture(gestures, pos, spent)
    local timed = ns.ChronoGesture(gestures)
    if timed then
        local detour, point, gap, extra = ns.ChronoDetour(gestures, timed, pos, spent)
        if detour then return detour, point, gap, extra end
    end
    for _, rule in ipairs(ns.GUIDE_ORDER) do
        local best, bestGap, bestPoint
        for _, gesture in ipairs(gestures) do
            if (not rule.kind or gesture.kind == rule.kind) and (not rule.timed or gesture.timed) then
                local gap, point = reach(gesture, pos)
                local near = gap ~= nil and gap <= ns.GUIDE.proche
                if (not rule.near or near) and (not best or (gap or HUGE) < bestGap) then
                    best, bestGap, bestPoint = gesture, gap or HUGE, point
                end
            end
        end
        if best then return best, bestPoint, bestGap < HUGE and bestGap or nil end
    end
end

-- La tournée du hub : on rejoue la règle en supposant chaque geste fait (une quête prise passe à ses
-- objectifs, des objectifs faits au rendu), depuis l'endroit du geste d'avant.
function ns.GestureTour(hub, pos, limit)
    local pool, tour, here, spent, speed = {}, {}, pos, 0, pace()
    for _, gesture in ipairs(hub and hub.gestures or {}) do pool[#pool + 1] = gesture end
    while #tour < (limit or ns.GUIDE.tournee) do
        local gesture, point, _, detour = ns.PickGesture(pool, here, spent)
        if not gesture then break end
        tour[#tour + 1] = { gesture = gesture, point = point, detour = detour }
        -- Le temps passe aussi dans la tournée : un chrono ne tient pas deux fois le même détour.
        spent = spent + (here and point and walk(here, point, speed) or 0) + ns.GestureSeconds(gesture)
        for index, other in ipairs(pool) do
            if other == gesture then table.remove(pool, index) break end
        end
        local follow = gesture.follow and gesture.follow()
        if follow then pool[#pool + 1] = follow end
        if point and point.map then here = { map = point.map, x = point.x, y = point.y } end
    end
    return tour
end

ns.GESTURE_LOOK = {
    prendre = { "Prendre", "gold" },
    faire = { "Faire", "azure" },
    rendre = { "Rendre", "done" },
    reprendre = { "Reprendre", "alert" },
    pv = { "Point de vol", "teal" },
    foyer = { "Foyer", "violet" },
}

-- Les étapes du trajet, dans le cadre et l'onglet Route.
ns.LEG_LOOK = {
    vol = { "Vol", "azure" },
    marche = { "À pied", "gold" },
    bateau = { "Bateau", "azure" },
    tram = { "Tram", "azure" },
    pv = { "Point de vol", "teal" },
    foyer = { "Foyer", "violet" },
}

-- Réglages : flèche et suivi Questie caché, par perso, actifs par défaut avec l'Ultra fast.
function ns.GuideOn(who)
    who = who or ns.Me()
    return ns.FastActive(who) and ns.FastSettings(who).guide ~= false
end

function ns.SetGuideOption(name, value, key)
    local perso = ns.Perso(key)
    perso.rapide = perso.rapide or {}
    perso.rapide[name] = value and true or false
    ns.Fire("STATE_CHANGED")
end

-- Grottes et mines -------------------------------------------------------------------------

-- La carte est plate : un objectif au fond d'une mine se rejoint par son entrée. Chillax l'apprend en te
-- regardant jouer, avec n'importe quel perso : quand tu passes de dehors à dedans (IsIndoors) dans un
-- sous-lieu nommé (« Mine de Jango »), le milieu entre ta dernière position dehors et la première dedans
-- est une entrée ; tant que tu restes dedans, il note l'étendue de l'intérieur. Une maison du village
-- s'apprend pareil, avec son propre intérieur : sa porte ne sert qu'aux objectifs qui sont dedans.
-- ChillaxDB.entrees[carte] = { { nom, x, y, minX, maxX, minY, maxY }, ... }
--   ecart  : deux entrées plus proches que ça sont la même ;
--   marge  : un objectif à moins de ça de l'intérieur appris compte comme dedans ;
--   max    : lieux gardés par carte.
ns.CAVE = { ecart = 3, marge = 1, max = 40 }

local outside, indoorsBefore, inside

local function round1(value) return math.floor(value * 10 + 0.5) / 10 end

local function cavesOn(map)
    ns.db.entrees = ns.db.entrees or {}
    ns.db.entrees[map] = ns.db.entrees[map] or {}
    return ns.db.entrees[map]
end

-- Un pas d'apprentissage, une fois par seconde.
function ns.LearnCaves()
    if not ns.db then return end
    local pos = ns.PlayerSpot()
    if not pos then outside, indoorsBefore, inside = nil, nil, nil return end
    local indoors = IsIndoors and IsIndoors() or false
    if not indoors then
        outside, indoorsBefore, inside = pos, false, nil
        return
    end
    local name = GetSubZoneText and GetSubZoneText() or ""
    if indoorsBefore == false and outside and outside.map == pos.map and name ~= "" then
        local door = { x = round1((outside.x + pos.x) / 2), y = round1((outside.y + pos.y) / 2) }
        local list = cavesOn(pos.map)
        inside = nil
        for _, cave in ipairs(list) do
            local gap = ns.Gap({ map = pos.map, x = cave.x, y = cave.y }, pos.map, door.x, door.y)
            if cave.nom == name and gap and gap <= ns.CAVE.ecart then inside = cave break end
        end
        if not inside and #list < ns.CAVE.max then
            inside = { nom = name, x = door.x, y = door.y }
            table.insert(list, inside)
        end
    end
    if inside and inside.nom == name then
        inside.minX = round1(math.min(inside.minX or pos.x, pos.x))
        inside.maxX = round1(math.max(inside.maxX or pos.x, pos.x))
        inside.minY = round1(math.min(inside.minY or pos.y, pos.y))
        inside.maxY = round1(math.max(inside.maxY or pos.y, pos.y))
    end
    indoorsBefore = true
end

-- Tu es dans ce lieu : entré sous nos yeux, ou déjà dedans à la connexion (couvert, même sous-lieu).
local function within(cave)
    if inside and inside.nom == cave.nom then return true end
    return (IsIndoors and IsIndoors() and GetSubZoneText and GetSubZoneText() == cave.nom) and true or false
end

-- Le point où envoyer la flèche : l'entrée apprise si la cible est dans un intérieur et toi dehors.
function ns.ThroughEntrance(point, pos)
    if not point or not point.map or not ns.db or not ns.db.entrees then return point end
    local list = ns.db.entrees[point.map]
    if not list then return point end
    local margin = ns.CAVE.marge
    for _, cave in ipairs(list) do
        if cave.minX and point.x >= cave.minX - margin and point.x <= cave.maxX + margin
            and point.y >= cave.minY - margin and point.y <= cave.maxY + margin then
            if within(cave) then return point end
            return { map = point.map, x = cave.x, y = cave.y, entree = cave.nom }
        end
    end
    return point
end

-- Le trajet ---------------------------------------------------------------------------------

-- Changer de zone : la phase porte ses étapes (`voyage` : vol, marche, bateau, tram, point de vol,
-- foyer ; voir feuille-de-route/rapide/voyages.py). Tant que tu n'es sur aucune carte de la phase et
-- qu'aucun geste du hub n'est sur ta carte, le cadre montre le trajet : l'étape où tu en es d'après la
-- carte où tu te trouves, la liste des étapes et la flèche.

-- Passages entre cartes appris en marchant, avec n'importe quel perso : le dernier point d'une carte
-- avant d'entrer sur la suivante. ChillaxDB.passages[de][vers] = { x, y }.
function ns.Passage(from, to)
    local known = ns.db and ns.db.passages and ns.db.passages[from]
    local door = known and known[to]
    if door then return { map = from, x = door.x, y = door.y, passage = true } end
end

local lastSpot, wasOnTaxi

-- Un pas d'apprentissage, une fois par seconde : passages, et points de vol au décollage et à l'atterrissage.
function ns.LearnPassages()
    if not ns.db then return end
    local onTaxi = (UnitOnTaxi and UnitOnTaxi("player")) and true or false
    local pos = ns.PlayerSpot()
    if pos and wasOnTaxi ~= nil and onTaxi ~= wasOnTaxi then knowFlightPoint(pos.map) end
    wasOnTaxi = onTaxi
    if not pos or onTaxi or (UnitIsDeadOrGhost and UnitIsDeadOrGhost("player")) then
        lastSpot = nil
        return
    end
    if lastSpot and lastSpot.map ~= pos.map then
        local from, to = ns.WorldPos(lastSpot.map, lastSpot.x, lastSpot.y), ns.WorldPos(pos.map, pos.x, pos.y)
        if from and to and from.continent == to.continent then
            local dx, dy = from.west - to.west, from.north - to.north
            if math.sqrt(dx * dx + dy * dy) <= ns.TRAJET.saut then
                ns.db.passages = ns.db.passages or {}
                ns.db.passages[lastSpot.map] = ns.db.passages[lastSpot.map] or {}
                ns.db.passages[lastSpot.map][pos.map] = { x = round1(lastSpot.x), y = round1(lastSpot.y) }
            end
        end
    end
    lastSpot = pos
end

-- L'étape à faire depuis `map` : après la dernière étape qui mène ici, la première pas faite qui part
-- d'ici ou passe par ici ; à défaut, la première qui part de n'importe où (un vol), puis la première.
function ns.TravelLegIndex(legs, map)
    local arrived = 0
    for index, leg in ipairs(legs) do
        if leg.vers and leg.vers == map then arrived = index end
    end
    local anywhere, first
    for index = arrived + 1, #legs do
        local leg = legs[index]
        if not ns.LegDone(leg) then
            if leg.sur == map or (leg.par and contains(leg.par, map)) then return index end
            if not leg.sur and not anywhere then anywhere = index end
            first = first or index
        end
    end
    return anywhere or first
end

local masterSpots = {}
local function masterSpot(entry)
    local key = entry.pnj .. ":" .. entry.map
    if masterSpots[key] == nil then
        local spot, npc = npcSpot(entry.pnj, entry.map)
        masterSpots[key] = spot and spot.map == entry.map and { map = spot.map, x = spot.x, y = spot.y, npc = npc } or false
    end
    return masterSpots[key] or nil
end

-- Le maître de vol le plus près de toi, à vol d'oiseau sur ton continent (sur ta carte si le jeu ne
-- donne pas les coordonnées du monde). `skip` : la carte où tu vas, d'où voler n'a pas de sens.
function ns.NearestFlightMaster(pos, skip)
    local best, bestGap
    for _, entry in ipairs(ns.plan.vols or {}) do
        local spot = entry.map ~= skip and masterSpot(entry)
        if spot then
            local gap = ns.WorldGap(pos, spot.map, spot.x, spot.y)
            if not gap then
                local mapGap = ns.Gap(pos, spot.map, spot.x, spot.y)
                gap = mapGap and (yards(spot.map, mapGap) or mapGap)
            end
            if gap and (not best or gap < bestGap) then best, bestGap = spot, gap end
        end
    end
    return best
end

local function npcTarget(npcId, map)
    local spot, npc = npcSpot(npcId, map)
    if spot then return { map = spot.map, x = spot.x, y = spot.y, npc = npc } end
end

-- Où viser pour une étape : un maître de vol, un quai, un passage obligé ou appris, l'arrivée.
local function legTarget(leg, pos, hub)
    if leg.type == "vol" then return ns.NearestFlightMaster(pos, leg.vers) end
    if leg.type == "marche" then
        if leg.x and pos.map == leg.sur then return { map = leg.sur, x = leg.x, y = leg.y } end
        local chain = { leg.sur }
        for _, map in ipairs(leg.par or {}) do chain[#chain + 1] = map end
        chain[#chain + 1] = leg.vers
        for index, map in ipairs(chain) do
            if map == pos.map and chain[index + 1] then
                local door = ns.Passage(map, chain[index + 1])
                if door then return door end
            end
        end
        local arrival = leg.pnj and npcTarget(leg.pnj, leg.vers)
        if arrival then return arrival end
        local ou = hub.step.ou and hub.step.ou[1]
        if ou and ou.map then return { map = ou.map, x = ou.x, y = ou.y, npc = ou.nom } end
        return nil
    end
    local spot = leg.pnj and npcTarget(leg.pnj, leg.sur)
    if spot then return spot end
    if leg.x and leg.sur then return { map = leg.sur, x = leg.x, y = leg.y } end
    if leg.sur and leg.vers then return ns.Passage(leg.sur, leg.vers) end
end

-- Le trajet en cours, ou nil : tu es sur une carte de la phase, ou un geste du hub est sur ta carte
-- (`gap` connu). { phase, legs, index, leg, target }.
function ns.Travel(hub, pos, gap)
    local legs = hub and hub.phase.voyage
    if not legs or #legs == 0 or not pos or gap then return nil end
    if ns.PhaseHasMap(hub.phase, pos.map) then return nil end
    local index = ns.TravelLegIndex(legs, pos.map)
    if not index then return nil end
    return { phase = hub.phase, legs = legs, index = index, leg = legs[index], target = legTarget(legs[index], pos, hub) }
end

ns.On("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(1, function()
            ns.Safe("entrées", ns.LearnCaves)
            ns.Safe("passages", ns.LearnPassages)
        end)
    end
end)

-- Le suivi de Questie -----------------------------------------------------------------------

-- On cache son cadre tant que le guidage tourne ; Questie le remontre à sa prochaine mise à jour.
-- Ses boutons d'objets de quête sont protégés : jamais pendant un combat.
local questieWanted, questieHidden, questieHooked = false, false, false

local function applyQuestie()
    local frame = _G.Questie_BaseFrame
    if InCombatLockdown and InCombatLockdown() then return end
    if questieWanted and frame and not questieHooked then
        questieHooked = true
        frame:HookScript("OnShow", function(self)
            if questieHidden and not (InCombatLockdown and InCombatLockdown()) then self:Hide() end
        end)
    end
    if questieWanted and frame then
        questieHidden = true
        frame:Hide()
    elseif not questieWanted and questieHidden then
        questieHidden = false
        if ns.Questie and ns.Questie.RefreshTracker then ns.Safe("suivi Questie", ns.Questie.RefreshTracker) end
    end
end

local function setQuestie(hide)
    questieWanted = hide and true or false
    applyQuestie()
    -- Questie monte son cadre quelques secondes après la connexion : on repasse plus tard.
    if questieWanted and not questieHidden then C_Timer.After(5, applyQuestie) end
end
ns.On("PLAYER_REGEN_ENABLED", applyQuestie)

function ns.QuestieHidden() return questieHidden end

-- Le cadre ---------------------------------------------------------------------------------

local frame, arrow, kindText, countText, nameText, subText, line, rows
local hub, gesture, aim, target, travel, detour
local ROW_H, TOP_H, WIDTH = 15, 62, 280

local function color(name)
    local C = ns.C or {}
    return C[name] or { 1, 1, 1 }
end

local function hexColor(c)
    local function byte(v) return math.floor(v * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3]))
end

local function fontOf(name, fallback)
    return (ns.F and ns.F[name]) or fallback
end

local function savePosition(self)
    local point, _, relative, x, y = self:GetPoint()
    ns.db.ui.guide = { point = point, relative = relative, x = x, y = y }
end

local function build()
    if frame then return end
    frame = CreateFrame("Button", "ChillaxGuide", UIParent)
    frame:SetSize(WIDTH, TOP_H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local saved = ns.db.ui.guide
    if saved and saved.point then
        frame:SetPoint(saved.point, UIParent, saved.relative or saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -240)
    end
    local bg = color("bg")
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(bg[1], bg[2], bg[3], 0.88)
    local edge = frame:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(3)
    frame.edge = edge

    arrow = frame:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\AddOns\\Chillax\\Media\\fleche")
    arrow:SetSize(38, 38)
    arrow:SetPoint("TOPLEFT", 12, -12)

    local function text(fontName, fallback, anchor, x, y, width, justify)
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(fontOf(fontName, fallback))
        fs:SetPoint(anchor, x, y)
        if width then fs:SetWidth(width) end
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    kindText = text("tiny", GameFontHighlightSmall, "TOPLEFT", 60, -9, 150)
    countText = text("tiny", GameFontHighlightSmall, "TOPRIGHT", -10, -9, 90, "RIGHT")
    nameText = text("heading", GameFontNormal, "TOPLEFT", 60, -22, WIDTH - 70)
    subText = text("small", GameFontHighlightSmall, "TOPLEFT", 60, -40, WIDTH - 70)
    line = frame:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", 10, -TOP_H)
    line:SetPoint("TOPRIGHT", -10, -TOP_H)
    line:SetHeight(1)
    local hair = color("hairline")
    line:SetColorTexture(hair[1], hair[2], hair[3], hair[4] or 0.09)
    rows = {}
    for index = 1, ns.GUIDE.liste do
        local top = -TOP_H - 6 - (index - 1) * ROW_H
        rows[index] = {
            left = text("small", GameFontHighlightSmall, "TOPLEFT", 14, top, WIDTH - 100),
            right = text("small", GameFontHighlightSmall, "TOPRIGHT", -10, top, 80, "RIGHT"),
        }
    end

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition(self)
        self.movedAt = GetTime and GetTime() or 0
    end)
    frame:SetScript("OnClick", function(self, button)
        -- Le bouton relâché au bout d'un glisser n'est pas un clic.
        if self.movedAt and GetTime and GetTime() - self.movedAt < 0.3 then return end
        if button == "RightButton" then
            if ns.OpenRoute then ns.OpenRoute() end
        elseif target and (travel or gesture) then
            ns.ShowOnMap(target, travel and travel.leg.texte or gesture.name)
        end
    end)
    frame:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Ultra fast · prochain geste")
        GameTooltip:AddLine("Clic : sur la carte (et flèche TomTom)", 1, 1, 1)
        GameTooltip:AddLine("Clic droit : la tournée du hub dans Chillax", 1, 1, 1)
        GameTooltip:AddLine("Glisser : déplacer · /chill guide : couper", 0.6, 0.6, 0.64)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    local elapsedSum, ticks = 0, 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        elapsedSum = elapsedSum + (elapsed or 0)
        if elapsedSum < 0.05 then return end
        elapsedSum = 0
        ticks = ticks + 1
        -- Toutes les secondes : en marchant, l'objectif le plus proche change.
        if ticks % 20 == 0 then ns.GuidePick() end
        ns.GuideArrow()
    end)
end

-- Remplit le haut du cadre : le geste, son lieu ; la flèche se règle à part, en continu.
local function fillGesture(pos)
    local look = gesture and ns.GESTURE_LOOK[gesture.kind]
    local count = string.format("hub %d/%d", math.min(hub.done, hub.needed), hub.needed)
    countText:SetText(hexColor(color("muted")) .. count .. "|r")
    if not gesture then
        kindText:SetText(hexColor(color("muted")) .. "HUB|r")
        nameText:SetText(hub.step.label or "Hub")
        nameText:SetTextColor(unpack(color("ink")))
        subText:SetText("Rien de prenable pour l'instant : un niveau ou la quête d'avant manque.")
        subText:SetTextColor(unpack(color("muted")))
        frame.edge:SetColorTexture(unpack(color("hairline")))
        return
    end
    local tint = color(look[2])
    kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r")
    nameText:SetText(gesture.name)
    nameText:SetTextColor(unpack(color("ink")))
    frame.edge:SetColorTexture(tint[1], tint[2], tint[3], 0.9)
    subText:SetTextColor(unpack(color("muted")))
    local timed = ns.ChronoGesture(hub.gestures)
    if timed then
        -- Le décompte prend la place du compteur du hub : c'est lui qui compte maintenant.
        local left = ns.ChronoLeft(timed) or 0
        local urgent = color(left <= ns.CHRONO.urgent and "alert" or "gold")
        countText:SetText(ns.CHRONO_ICON .. " " .. hexColor(urgent) .. ns.ChronoText(left) .. "|r")
        if gesture.timed then
            kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r" .. hexColor(urgent) .. " · CHRONO|r")
            frame.edge:SetColorTexture(urgent[1], urgent[2], urgent[3], 0.9)
        elseif detour then
            -- Un geste rapide glissé avant : le cadre dit qu'il a fait le calcul.
            kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r" .. hexColor(color("done"))
                .. " · " .. ns.DetourText(detour) .. "|r")
        end
    end
end

-- « détour 20 s, le chrono tient » (arrondi à 5 s).
function ns.DetourText(seconds)
    return "détour " .. math.max(5, math.floor((seconds or 0) / 5 + 0.5) * 5) .. " s, le chrono tient"
end

-- En trajet : l'étape en cours en haut, toutes les étapes en dessous.
local function fillTravel()
    local leg = travel.leg
    local look = ns.LEG_LOOK[leg.type] or { "Trajet", "azure" }
    local tint = color(look[2])
    kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r")
    countText:SetText(hexColor(color("muted")) .. string.format("trajet %d/%d", travel.index, #travel.legs) .. "|r")
    nameText:SetText(leg.texte)
    nameText:SetTextColor(unpack(color("ink")))
    subText:SetTextColor(unpack(color("muted")))
    frame.edge:SetColorTexture(tint[1], tint[2], tint[3], 0.9)
end

local function setRowsHeight(shown)
    if shown > 0 then line:Show() else line:Hide() end
    frame:SetHeight(TOP_H + (shown > 0 and (12 + shown * ROW_H) or 0))
end

local function fillLegRows()
    local shown = 0
    for index, row in ipairs(rows) do
        local leg = travel.legs[index]
        if leg then
            shown = index
            local tint, state = color("muted"), ""
            if index < travel.index then
                local done = leg.type ~= "pv" and leg.type ~= "foyer" or ns.LegDone(leg)
                tint, state = done and color("done") or color("muted"), done and "fait" or "passé"
            elseif index == travel.index then
                tint, state = color("ink"), "en cours"
            end
            row.left:SetText(hexColor(tint) .. index .. ". " .. leg.texte .. "|r")
            row.right:SetText(hexColor(tint) .. state .. "|r")
            row.left:Show()
            row.right:Show()
        else
            row.left:Hide()
            row.right:Hide()
        end
    end
    setRowsHeight(shown)
end

-- Le bas : les quêtes du journal pour ce hub, comme le suivi de Questie, en plus sobre.
local function fillRows()
    local shown = 0
    for index, row in ipairs(rows) do
        local quest = hub.current[index]
        if quest then
            shown = index
            local mark = quest.complete and hexColor(color("done")) or hexColor(color("ink"))
            if quest.failed then mark = hexColor(color("alert")) end
            row.left:SetText(mark .. quest.name .. "|r")
            local progress = quest.complete and "à rendre" or (quest.note and quest.note:match("(%d+%s*/%s*%d+)%s*$")) or ""
            local tint = quest.complete and hexColor(color("done")) or hexColor(color("muted"))
            if quest.failed then
                progress, tint = "ratée", hexColor(color("alert"))
            elseif quest.deadline then
                local left = ns.ChronoLeft(quest) or 0
                progress = ns.ChronoText(left) .. (quest.complete and " · à rendre" or "")
                tint = hexColor(color(left <= ns.CHRONO.urgent and "alert" or "gold"))
            end
            row.right:SetText(tint .. progress .. "|r")
            row.left:Show()
            row.right:Show()
        else
            row.left:Hide()
            row.right:Hide()
        end
    end
    setRowsHeight(shown)
end

-- Choisit le geste depuis ta position (appelé à chaque changement et toutes les secondes).
-- Hors de la zone, sans geste sur ta carte : le trajet. Sans position (tram, instance), on garde
-- l'étape d'avant.
function ns.GuidePick()
    if not hub or not frame then return end
    local pos = ns.PlayerSpot()
    local gap
    gesture, aim, gap, detour = ns.PickGesture(hub.gestures, pos)
    if gesture and (gesture.timed or detour) then
        travel = nil
    elseif pos or not (travel and travel.phase == hub.phase) then
        travel = ns.Travel(hub, pos, gap)
    end
    if travel then
        target = travel.target
        fillTravel()
        fillLegRows()
    else
        target = ns.ThroughEntrance(aim, pos)
        fillGesture(pos)
        fillRows()
    end
    ns.GuideArrow(pos)
end

local function distanceText(distance)
    if distance >= 1000 then return (string.format("%.1f km", distance / 1000):gsub("%.", ",")) end
    return string.format("%d m", math.floor(distance / 5 + 0.5) * 5)
end

-- Oriente la flèche et écrit la distance.
function ns.GuideArrow(pos)
    if not frame or not hub then return end
    if not gesture and not travel then arrow:Hide() return end
    pos = pos or ns.PlayerSpot()
    local muted = hexColor(color("muted"))
    local who
    if travel then
        if UnitOnTaxi and UnitOnTaxi("player") then
            arrow:Hide()
            subText:SetText(muted .. "en vol" .. (travel.leg.lieu and (" vers " .. travel.leg.lieu) or "") .. "|r")
            return
        end
        who = travel.leg.note or (target and target.npc)
        if target and target.passage then
            who = "passage appris" .. (who and (" · " .. who) or "")
        end
    else
        who = ns.GestureWhere(gesture, aim)
        local known = gesture.kind == "prendre" and ns.ChronoKnown and ns.ChronoKnown(gesture.quest)
        if known then
            who = (who and (who .. " · ") or "") .. "chrono " .. math.floor(known / 60 + 0.5) .. " min"
        end
        if target and target.entree then
            who = (who and (who .. " · ") or "") .. "par l'entrée : " .. target.entree
        end
    end
    if not target then
        arrow:Hide()
        subText:SetText(muted .. (who or "Pas de position connue : lis le journal.") .. "|r")
        return
    end
    local distance, dx, dy, here = ns.Aim(pos, target)
    if not dx then
        arrow:Hide()
        subText:SetText(muted .. (who and (who .. " · ") or "") .. "sur " .. (ns.MapName(target.map) or "une autre carte") .. "|r")
        return
    end
    local facing = GetPlayerFacing and GetPlayerFacing()
    if here then
        arrow:SetRotation(0)
        arrow:SetVertexColor(unpack(color("done")))
    elseif facing then
        arrow:SetRotation(ns.ArrowAngle(dx, dy, facing))
        arrow:SetVertexColor(unpack(color("gold")))
    end
    arrow:SetShown(here or facing ~= nil)
    local where = here and (hexColor(color("done")) .. "tu y es|r")
        or (distance and distanceText(distance))
        or string.format("%.0f, %.0f", target.x, target.y)
    subText:SetText(muted .. (who and (who .. " · ") or "") .. "|r" .. (here and where or (muted .. where .. "|r")))
end

local queue

-- Un hub où il ne reste rien à prendre ni rien dans ton journal (niveau trop bas, quête d'avant faite
-- ailleurs, quête que Questie ne propose pas) ne doit pas figer la route. Il est passé tout seul après
-- `vide` secondes, le temps que Questie montre une éventuelle suite de quête, et seulement une fois que
-- Questie a calculé les quêtes prenables. Coché comme à la main : décochable dans l'onglet Route.
local emptyStep, emptySince

local function questGestures(found)
    local count = 0
    for _, item in ipairs(found.gestures) do if item.quest then count = count + 1 end end
    return count
end

local function skipEmptyHub(found)
    -- Un hub qui n'a plus que des quêtes trop hautes pour toi attend ton niveau : on ne le passe pas.
    local ahead = found and select(5, ns.StepCounts(found.step)) or 0
    if not found or questGestures(found) > 0 or ahead > 0 then
        emptyStep = nil
        return false
    end
    local ready = ns.Questie and ns.Questie.AvailableReady and ns.Safe("Questie prêt", ns.Questie.AvailableReady)
    if not ready then return false end
    local now = GetTime and GetTime() or 0
    if emptyStep ~= found.step.id then
        emptyStep, emptySince = found.step.id, now
        C_Timer.After(ns.GUIDE.vide + 0.5, function() if queue then queue() end end)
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

local function keepForward(found)
    local fast = found and ns.Perso().rapide
    if not fast then return end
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

-- Recalcule tout : appelé sur les événements de quête, de zone et de réglage.
function ns.GuideRefresh()
    local me = ns.Me()
    local on = ns.GuideOn(me)
    local found = ns.FastActive(me) and ns.Safe("guidage", ns.HubGestures) or nil
    -- Sans cadre (pas de hub) et un chrono en cours : le suivi de Questie revient, c'est lui qui le montre.
    local canHide = found or next(ns.QuestTimers()) == nil
    setQuestie(on and ns.FastSettings(me).questie ~= false and canHide)
    keepForward(found)
    -- Hub passé : SetManual relance le calcul (STATE_CHANGED) sur le hub suivant.
    if skipEmptyHub(found) then return end
    hub = on and found or nil
    if not hub then
        gesture, aim, target, travel, detour = nil, nil, nil, nil, nil
        if frame then frame:Hide() end
        return
    end
    build()
    ns.GuidePick()
    frame:Show()
end

local queued = false
function queue()
    if queued then return end
    queued = true
    C_Timer.After(0.4, function()
        queued = false
        ns.Safe("guidage", ns.GuideRefresh)
    end)
end
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
    "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
    ns.On(event, queue)
end
ns.Listen("STATE_CHANGED", queue)
ns.On("ZONE_CHANGED_NEW_AREA", clearPoints)
