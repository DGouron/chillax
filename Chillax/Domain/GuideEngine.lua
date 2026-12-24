-- Moteur de guidage Ultra fast (logique pure et état, sans cadre UI ni accès direct au suivi Questie).
-- Ce fichier : réglages, position, distances, foyer et points de vol. La suite, dans l'ordre du .toc :
--   GuideGestures : le hub en cours devient une suite de gestes (prendre, faire, rendre, point de vol, foyer) ;
--   GuideChoice   : le prochain geste, pour limiter les allers-retours et tenir les chronos ;
--   GuideTravel   : entrées de grottes, passages entre cartes et trajets ;
--   GuideProgress : passage d'un hub au suivant.
-- ns.GuideEngine porte ce que ces fichiers et UI/GuideHUD.lua partagent sans que ce soit public.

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

-- Recharge restante d'un objet en secondes (0 si prêt).
function ns.ItemCooldown(id)
    local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if type(get) ~= "function" then return 0 end
    local ok, start, duration, enabled = pcall(get, id)
    if not ok or type(start) ~= "number" or type(duration) ~= "number" or enabled == 0 or enabled == false then
        return 0
    end
    if start <= 0 or duration <= 0 then return 0 end
    local now = GetTime and GetTime() or 0
    return math.max(0, (start + duration) - now)
end

local HEARTH_ITEM = 6948
function ns.HearthCooldown() return ns.ItemCooldown(HEARTH_ITEM) end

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

Engine.ASPECT = ASPECT
Engine.yards = yards
Engine.distanceText = distanceText
Engine.knowFlightPoint = knowFlightPoint
