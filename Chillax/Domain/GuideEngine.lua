-- Moteur de guidage Ultra fast (logique pure et état, sans cadre UI ni accès direct au suivi Questie).
-- Transforme le hub en cours en une suite de gestes (prendre, faire, rendre, point de vol, foyer)
-- ordonnés pour limiter les allers-retours, et gère les entrées de grottes, passages et trajets.

local _, ns = ...
local Engine = {}
ns.GuideEngine = Engine

-- proche   : rayon (en % de la hauteur de la carte) où l'on prend et rend tout avant de partir ;
-- arrive   : sous cette distance, tu y es ;
-- camp     : une apparition d'objectif compte comme un camp si au moins `voisins` autres sont à moins
--            de `camp` : la flèche préfère un camp à une apparition isolée ;
-- liste    : quêtes en cours montrées sous le geste ;
-- tournee  : gestes listés dans l'onglet Route ;
-- vide     : secondes sans rien à prendre ni à faire dans un hub avant de le passer ;
-- carte    : gestes de la tournée numérotés sur la carte du monde, `mini` sur la minicarte ;
-- fusion   : deux repères à moins de ça (mètres) n'en font qu'un ;
-- revisite : secondes avant qu'un camp quitté redevienne une cible (le temps que ses monstres reviennent) ;
-- chemin   : un objectif à moins de ça (en % de la hauteur) du trajet vers le geste se fait en chemin.
ns.GUIDE = { proche = 8, arrive = 1.5, camp = 5, voisins = 2, liste = 5, tournee = 8, vide = 10,
    carte = 7, mini = 3, fusion = 40, revisite = 300, chemin = 3 }

local HUGE = math.huge
local ASPECT = 1.5 -- largeur / hauteur d'une carte de zone, quand le jeu ne donne pas sa taille
local atan2 = math.atan2 or math.atan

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
    -- Position masquée par le jeu (combat, instance) : pas de point plutôt qu'une erreur à chaque image.
    if ns.IsSecret(x, y) then return nil end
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

local function distanceText(distance)
    if distance >= 1000 then return (string.format("%.1f km", distance / 1000):gsub("%.", ",")) end
    return string.format("%d m", math.floor(distance / 5 + 0.5) * 5)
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

-- Recharge restante de la pierre de foyer (itemID 6948) en secondes (0 si prête).
local HEARTH_ITEM = 6948
function ns.HearthCooldown()
    local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if type(get) ~= "function" then return 0 end
    local ok, start, duration, enabled = pcall(get, HEARTH_ITEM)
    if not ok or type(start) ~= "number" or type(duration) ~= "number" or enabled == 0 or enabled == false then
        return 0
    end
    if start <= 0 or duration <= 0 then return 0 end
    local now = GetTime and GetTime() or 0
    return math.max(0, (start + duration) - now)
end

-- Conseil pierre de foyer (#7) : la garder pour un long retour si le trajet est court,
-- ou indiquer si elle se rechargera pendant le trajet.
function ns.HearthAdvice(travelSeconds)
    local cd = ns.HearthCooldown()
    travelSeconds = tonumber(travelSeconds) or 0
    if cd <= 0 then
        if travelSeconds >= 180 then
            return { ready = true, cooldown = 0, action = "use", reason = ns.T("hs_use") }
        end
        if travelSeconds > 0 then
            return { ready = true, cooldown = 0, action = "save", reason = ns.T("hs_save") }
        end
        return { ready = true, cooldown = 0, action = "ready", reason = ns.T("hs_ready") }
    end
    if travelSeconds > 0 and cd <= travelSeconds then
        return { ready = false, cooldown = cd, action = "wait", reason = ns.T("hs_wait") }
    end
    return { ready = false, cooldown = cd, action = "cooldown", reason = ns.T("hs_cd", math.ceil(cd / 60)) }
end

-- Conseil « Farme ici jusqu'au niveau X » (#4) quand un hub attend le niveau du joueur.
-- Renvoie { targetLevel, currentLevel, missing, zone, tip } ou nil si le hub a encore des gestes.
function ns.GrindTarget(hub, who)
    if not (hub and hub.step) then return nil end
    who = who or (ns.Me and ns.Me()) or {}
    local level = who.level or (UnitLevel and UnitLevel("player")) or 1
    local target
    for _, gesture in ipairs(hub.gestures or {}) do
        if gesture.ahead and gesture.quest and ns.Questie and ns.Questie.QuestInfo then
            local info = ns.Safe("quête", function() return ns.Questie.QuestInfo(gesture.quest) end)
            local req = info and (info.requiredLevel or info.minLevel)
            if type(req) == "number" and req > level and (not target or req < target) then
                target = req
            end
        end
    end
    if not target and type(hub.phase and hub.phase.niveaux) == "table" then
        local minLvl = hub.phase.niveaux[1]
        if type(minLvl) == "number" and minLvl > level then target = minLvl end
    end
    if not target then return nil end
    local zone = (ns.Zone and ns.Zone()) or (hub.phase and hub.phase.title) or "la zone"
    local tip
    if ns.Skill and ns.Skill("Minage") and ns.BestFarm then
        local rank = (ns.Skill("Minage").rank or 0)
        local mapId = ns.CurrentMap and ns.CurrentMap()
        local spots = ns.Safe("farm", function() return ns.BestFarm(rank, level, mapId) end, {}) or {}
        if spots[1] and spots[1].zone then
            tip = ns.T("grind_tip_mining", spots[1].zone.zone)
        end
    end
    return {
        targetLevel = target,
        currentLevel = level,
        missing = target - level,
        zone = zone,
        tip = tip or ns.T("grind_tip_zone", zone),
    }
end

-- Un point de vol (pv) ou un foyer est fait d'après le jeu ; les déplacements, d'après ta carte.
function ns.LegDone(leg)
    if leg.type == "pv" then
        local known = ns.Store.DB() and ns.Store.Perso().pv
        return known ~= nil and known[leg.sur] ~= nil
    elseif leg.type == "foyer" then
        return boundAt(leg.lieu)
    end
    return false
end

-- Points de vol connus de ce perso : parler à un maître (la carte des vols s'ouvre), décoller, atterrir.
local function knowFlightPoint(map)
    if not map or not ns.Store.DB() then return end
    local perso = ns.Store.Perso()
    perso.pv = perso.pv or {}
    if perso.pv[map] then return end
    perso.pv[map] = time and time() or 0
    ns.Fire("STATE_CHANGED")
end
ns.On("TAXIMAP_OPENED", function() knowFlightPoint(ns.CurrentMap()) end)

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
        if entry.complete and entry.finisherId then finished[#finished + 1] = entry end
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
    -- Finie et rendue ici, d'où qu'elle vienne : de l'XP au passage (une escorte qui finit dans la zone d'après).
    for _, entry in ipairs(finished) do
        local spot = not seen[entry.id] and npcSpot(entry.finisherId, here or hub.prefer)
        if spot and (spot.map == here or contains(maps, spot.map)) then add(entry.id, false) end
    end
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
                if #hub.gestures > before and added.kind == "prendre" then added.ahead = true end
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
        local map, x, y = ns.ResolvePlace and ns.ResolvePlace(place)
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

-- L'ordre ---------------------------------------------------------------------------------

-- Le point d'un geste le plus proche de toi : le PNJ, ou le plus proche des points d'objectif.
-- Pour des objectifs : le camp le plus proche (un point entouré d'autres), et une apparition isolée
-- seulement s'il n'y a pas de camp sur la carte.
-- Le circuit de chasse : un camp où tu es allé et que tu as quitté ne se revise pas tout de suite, ses
-- monstres ne sont pas revenus. La flèche passe au camp suivant, comme un tour (le #loop de RestedXP).
-- visited[quête:carte:x:y] = moment où tu as quitté ce point ; inside = le camp où tu es.
local visited, inside = {}, nil

local function clockNow() return GetTime and GetTime() or 0 end

local function pointKey(questID, point)
    return (questID or 0) .. ":" .. point.map .. ":" .. math.floor(point.x + 0.5) .. ":" .. math.floor(point.y + 0.5)
end

local function isVisited(gesture, point, at)
    if not gesture.quest then return false end
    if next(visited) == nil then return false end
    local left = visited[pointKey(gesture.quest, point)]
    return left ~= nil and at - left < ns.GUIDE.revisite
end

-- Appelé à chaque choix du geste : arrivé à un camp, tu y es ; reparti au-delà du camp, lui et ses
-- voisins sont « visités ».
function ns.CircuitTick(gesture, point, pos)
    if not pos then return end
    if inside then
        local gap = ns.Gap(pos, inside.point.map, inside.point.x, inside.point.y)
        if not gap or gap > ns.GUIDE.camp then
            local at = clockNow()
            for _, other in ipairs(inside.points) do
                local near = ns.Gap(inside.point, other.map, other.x, other.y)
                if near and near <= ns.GUIDE.camp then visited[pointKey(inside.quest, other)] = at end
            end
            inside = nil
        end
    end
    if not inside and gesture and gesture.kind == "faire" and gesture.quest and gesture.points and point and point.map then
        local gap = ns.Gap(pos, point.map, point.x, point.y)
        if gap and gap <= ns.GUIDE.arrive then
            inside = { quest = gesture.quest, point = point, points = gesture.points }
        end
    end
end

-- La chasse de cette quête a commencé : au moins un de ses camps vient d'être quitté.
local function huntStarted(gesture)
    if next(visited) == nil then return false end
    local at = clockNow()
    for _, point in ipairs(gesture.points or {}) do
        if isVisited(gesture, point, at) then return true end
    end
    return false
end

function ns.CircuitReset() visited, inside = {}, nil end

local function reach(gesture, pos)
    if gesture.points then
        local at = clockNow()
        -- Premier passage sans les camps déjà visités ; s'il n'en reste aucun, on les reprend tous.
        for pass = 1, 2 do
            local best, bestPoint, lone, lonePoint
            for _, point in ipairs(gesture.points) do
                local gap = (pass == 2 or not isVisited(gesture, point, at)) and ns.Gap(pos, point.map, point.x, point.y)
                if gap then
                    if (point.crowd or 0) >= ns.GUIDE.voisins then
                        if not best or gap < best then best, bestPoint = gap, point end
                    elseif not lone or gap < lone then
                        lone, lonePoint = gap, point
                    end
                end
            end
            if best then return best, bestPoint end
            if lone then return lone, lonePoint end
        end
        return nil, gesture.points[1]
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
--   4. rendre le reste, 5. prendre le reste, 6. le point de vol et le foyer s'ils sont loin,
--   7. rendre ce qui se rend hors de la zone.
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
    { ailleurs = true },
}

-- Le temps, pour une quête chronométrée -----------------------------------------------------------

-- Ta vitesse de course (monture comprise), en mètres (yards) par seconde.
local function pace()
    if GetUnitSpeed then
        local ok, _, run = pcall(GetUnitSpeed, "player")
        -- Forever rend parfois la vitesse « secrète » : la comparer lève une erreur et casse le guidage.
        local secret = issecretvalue and issecretvalue(run)
        if ok and not secret and type(run) == "number" and run > 0 then return run end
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

-- « détour 20 s, le chrono tient » (arrondi à 5 s).
function ns.DetourText(seconds)
    return "détour " .. math.max(5, math.floor((seconds or 0) / 5 + 0.5) * 5) .. " s, le chrono tient"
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

-- Le geste qui suit celui-ci une fois fait (prendre → faire → rendre), calculé une seule fois.
function ns.FollowUp(gesture)
    if gesture.next == nil then gesture.next = gesture.follow and gesture.follow() or false end
    return gesture.next or nil
end

-- L'objectif que veut l'ordre planifié (ns.PlanHub : rang par quête), son point et son écart. Rien si le
-- plan ne classe aucun geste, si la chasse a commencé (le circuit de camps décide), ou si tu es déjà dans
-- le camp d'une autre quête : autant la faire, tu y es.
local function planned(gestures, order, measure)
    local first, firstRank
    for _, gesture in ipairs(gestures) do
        local rank = gesture.kind == "faire" and not gesture.ahead and order[gesture.quest]
        if rank then
            if huntStarted(gesture) then return nil end
            if not firstRank or rank < firstRank then first, firstRank = gesture, rank end
        end
    end
    if not first then return nil end
    local gap, point = measure(first)
    if not gap then return nil end
    if gap > ns.GUIDE.camp then
        for _, gesture in ipairs(gestures) do
            if gesture ~= first and gesture.kind == "faire" and not gesture.ahead then
                local other = measure(gesture)
                if other and other <= ns.GUIDE.camp then return nil end
            end
        end
    end
    return first, point, gap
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
-- `order` : l'ordre des objectifs prévu par ns.PlanHub ; sans lui, l'objectif le plus proche.
function ns.PickGesture(gestures, pos, spent, order)
    local timed = ns.ChronoGesture(gestures)
    if timed then
        local detour, point, gap, extra = ns.ChronoDetour(gestures, timed, pos, spent)
        if detour then return detour, point, gap, extra end
    end
    -- Un geste se mesure une fois par choix, pas une fois par règle.
    local gaps, spots = {}, {}
    local function measure(gesture)
        if gaps[gesture] == nil then
            local gap, point = reach(gesture, pos)
            gaps[gesture], spots[gesture] = gap or false, point or false
        end
        return gaps[gesture] or nil, spots[gesture] or nil
    end
    for _, rule in ipairs(ns.GUIDE_ORDER) do
        local best, bestGap, bestPoint
        if order and rule.kind == "faire" then
            local goal, point, gap = planned(gestures, order, measure)
            if goal then return goal, point, gap end
        end
        for _, gesture in ipairs(gestures) do
            -- Une quête du hub suivant ne se prend qu'à portée : on ne part pas la chercher.
            if (not rule.kind or gesture.kind == rule.kind) and (not rule.timed or gesture.timed)
                and (rule.near or not gesture.ahead) and (not gesture.ailleurs or rule.ailleurs or rule.timed)
                and (not rule.ailleurs or gesture.ailleurs) then
                local gap, point = measure(gesture)
                -- Hub suivant : vraiment sur ton passage (rayon d'un camp), pas tout le quartier.
                local near = gap ~= nil and gap <= (gesture.ahead and ns.GUIDE.camp or ns.GUIDE.proche)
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
-- `order` : un ordre à essayer, false pour aucun ; absent, celui de ns.PlanHub.
-- `pause` : appelée entre deux gestes, pour étaler un long calcul sur plusieurs images.
function ns.GestureTour(hub, pos, limit, order, pause)
    local pool, tour, here, spent, speed = {}, {}, pos, 0, pace()
    if order == nil and ns.PlanHub then order = ns.PlanHub(hub, pos) end
    for _, gesture in ipairs(hub and hub.gestures or {}) do pool[#pool + 1] = gesture end
    while #tour < (limit or ns.GUIDE.tournee) do
        if pause then pause() end
        local gesture, point, _, detour = ns.PickGesture(pool, here, spent, order)
        if not gesture then break end
        tour[#tour + 1] = { gesture = gesture, point = point, detour = detour }
        -- Le temps passe aussi dans la tournée : un chrono ne tient pas deux fois le même détour.
        spent = spent + (here and point and walk(here, point, speed) or 0) + ns.GestureSeconds(gesture)
        for index, other in ipairs(pool) do
            if other == gesture then table.remove(pool, index) break end
        end
        local follow = ns.FollowUp(gesture)
        if follow then pool[#pool + 1] = follow end
        if point and point.map then here = { map = point.map, x = point.x, y = point.y } end
    end
    return tour
end

-- En chemin (le #completewith de RestedXP) : les quêtes du hub dont un objectif est à moins de
-- ns.GUIDE.chemin du trajet entre toi et la cible, devant toi, sur ta carte. Le cadre les signale : tu
-- les fais en passant au lieu d'y revenir. Rien pour un trajet court : tu y es presque.
function ns.OnTheWay(gestures, current, pos, target)
    local found = {}
    if not pos or not target or target.map ~= pos.map then return found end
    local length, ex, ey = ns.Gap(pos, target.map, target.x, target.y)
    if not length or length <= ns.GUIDE.chemin * 2 then return found end
    local size = ns.MapYards(pos.map)
    local aspect = size and size.w / size.h or ASPECT
    for _, other in ipairs(gestures or {}) do
        if other ~= current and other.kind == "faire" and other.quest and other.points and not found[other.quest] then
            for _, point in ipairs(other.points) do
                if point.map == pos.map then
                    local px, py = (point.x - pos.x) * aspect, point.y - pos.y
                    local along = (px * ex + py * ey) / (length * length)
                    if along > 0 and along < 1 then
                        local cx, cy = px - along * ex, py - along * ey
                        if math.sqrt(cx * cx + cy * cy) <= ns.GUIDE.chemin then
                            found[other.quest] = true
                            break
                        end
                    end
                end
            end
        end
    end
    return found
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

-- Sur place, la flèche laisse la place à une icône qui dit quoi faire (Media/ici-<nom>.tga, dessinées par
-- tools/icones_guide.py). `target` = le point visé : une entrée de grotte ou un passage passe avant le geste.
-- Rend le nom de l'icône et sa couleur.
local HERE_ICON = { prendre = "prendre", reprendre = "prendre", rendre = "rendre", pv = "vol", vol = "vol",
    foyer = "foyer", bateau = "bateau", tram = "tram" }
function ns.HereIcon(gesture, leg, target)
    local kind = leg and leg.type or gesture and gesture.kind
    local look = (leg and ns.LEG_LOOK or ns.GESTURE_LOOK)[kind]
    local icon = HERE_ICON[kind] or (not leg and target and target.action) or "lieu"
    if target and (target.entree or (target.passage and not HERE_ICON[kind])) then icon = "entree" end
    return icon, look and look[2] or "done"
end

-- Réglages : flèche active par défaut en Ultra fast, ou en route normale si objectif épinglé / guideAlways.
function ns.GuideOn(who)
    who = who or ns.Me()
    if ns.FastSettings(who).guide == false then return false end
    if ns.FastActive(who) then return true end
    return (ns.PinnedGoal and ns.PinnedGoal(who) ~= nil) or ns.GuideAlways(who)
end

function ns.SetGuideOption(name, value, key)
    local perso = ns.Store.Perso(key)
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
    local entrees = ns.Store.Entrees()
    entrees[map] = entrees[map] or {}
    return entrees[map]
end

-- Un pas d'apprentissage, une fois par seconde.
function ns.LearnCaves()
    if not ns.Store.DB() then return end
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
    if not point or not point.map or not ns.Store.DB() then return point end
    local list = ns.Store.Entrees()[point.map]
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
    local known = ns.Store.DB() and ns.Store.Passages()[from]
    local door = known and known[to]
    if door then return { map = from, x = door.x, y = door.y, passage = true } end
end

local lastSpot, wasOnTaxi

-- Un pas d'apprentissage, une fois par seconde : passages, et points de vol au décollage et à l'atterrissage.
function ns.LearnPassages()
    if not ns.Store.DB() then return end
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
                local passages = ns.Store.Passages()
                passages[lastSpot.map] = passages[lastSpot.map] or {}
                passages[lastSpot.map][pos.map] = { x = round1(lastSpot.x), y = round1(lastSpot.y) }
            end
        end
    end
    if lastSpot and lastSpot.map == pos.map and not (IsSwimming and IsSwimming()) and not (IsFalling and IsFalling())
        and not (IsIndoors and IsIndoors()) then
        ns.RoadGraph.Learn(pos.map, lastSpot.x, lastSpot.y, pos.x, pos.y)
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

-- D'une carte dont aucune étape ne part, la première étape n'a pas de sens (partir de Menethil pour
-- Sombrivage quand tu es en Orneval) : à pied par le passage que tu connais, sinon en vol si tu as déjà
-- le point de vol de la zone, sur ce continent.
local function directLeg(phase, legs, pos)
    for _, map in ipairs(phase.maps or {}) do
        if ns.Passage(pos.map, map) then
            return { type = "marche", sur = pos.map, vers = map, texte = "À pied : " .. (ns.MapName(map) or phase.title) }
        end
    end
    for _, leg in ipairs(legs) do
        if leg.type == "pv" and ns.PhaseHasMap(phase, leg.sur) and ns.LegDone(leg)
            and ns.WorldGap(pos, leg.sur, 50, 50) then
            local lieu = (leg.texte or ""):match(": (.+)$") or ns.MapName(leg.sur) or phase.title
            return { type = "vol", vers = leg.sur, lieu = lieu, texte = "Vol pour " .. lieu }
        end
    end
end

-- Le trajet en cours, ou nil : tu es sur une carte de la phase, ou un geste du hub est sur ta carte
-- (`gap` connu). { phase, legs, index, leg, target }.
function ns.Travel(hub, pos, gap)
    local legs = hub and hub.phase.voyage
    if not legs or #legs == 0 or not pos or gap then return nil end
    if ns.PhaseHasMap(hub.phase, pos.map) then return nil end
    local index = ns.TravelLegIndex(legs, pos.map)
    if not index then return nil end
    local planned = legs[index]
    if planned.sur and planned.sur ~= pos.map and not contains(planned.par or {}, pos.map) then
        local direct = directLeg(hub.phase, legs, pos)
        if direct then
            return { phase = hub.phase, legs = { direct }, index = 1, leg = direct, target = legTarget(direct, pos, hub) }
        end
    end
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

-- Avancement des hubs ----------------------------------------------------------------------

-- Un hub où il ne reste rien à prendre ni rien dans ton journal (niveau trop bas, quête d'avant faite
-- ailleurs, quête que Questie ne propose pas) ne doit pas figer la route. Il est passé tout seul après
-- `vide` secondes, le temps que Questie montre une éventuelle suite de quête, et seulement une fois que
-- Questie a calculé les quêtes prenables. Coché comme à la main : décochable dans l'onglet Route.
local emptyStep, emptySince

local function questGestures(found)
    local count = 0
    for _, item in ipairs(found.gestures) do if item.quest and not item.ahead and not item.ailleurs then count = count + 1 end end
    return count
end

local function skipEmptyHub(found, onRetry)
    if not (found and found.phase and found.phase.rapide) then
        emptyStep = nil
        return false
    end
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

-- Contrat interne partagé avec Chillax/UI/GuideHUD.lua.
Engine.clearPoints = clearPoints
Engine.distanceText = distanceText
Engine.skipEmptyHub = skipEmptyHub
Engine.keepForward = keepForward
