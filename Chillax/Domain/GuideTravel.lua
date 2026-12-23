-- Moteur de guidage : comment y aller (grottes, passages entre cartes, vols, trajets du plan).

local _, ns = ...
local Engine = ns.GuideEngine
local yards, knowFlightPoint = Engine.yards, Engine.knowFlightPoint
local npcSpot, contains = Engine.npcSpot, Engine.contains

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
