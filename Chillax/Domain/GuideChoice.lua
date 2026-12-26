-- Moteur de guidage : quel geste maintenant (ordre, circuit de chasse, chronos, objectifs en chemin).

local _, ns = ...
local ASPECT = ns.GuideEngine.ASPECT
local HUGE = math.huge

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

-- Tous les points de cette quête viennent d'être visités.
function ns.CircuitDone(gesture)
    local at = clockNow()
    for _, point in ipairs(gesture.points or {}) do
        if not isVisited(gesture, point, at) then return false end
    end
    return #(gesture.points or {}) > 0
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
--   7. rendre ce qui se rend hors de la zone (jamais sur la route rapide : seulement en y passant).
-- Sous un grand buff (ns.WorldBuff : Onyxia…), la règle 3 vise d'abord les monstres à tuer : le buff
-- s'use pendant la marche et les cueillettes, qui attendent. Ce qui est à portée passe toujours avant.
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

-- Une quête où il reste des monstres à tuer.
function ns.IsHunt(gesture)
    if not gesture or gesture.kind ~= "faire" then return false end
    for _, point in ipairs(gesture.points or {}) do
        if point.action == "tuer" then return true end
    end
    return false
end

-- Sous un grand buff : les gestes sans les objectifs qui ne tuent rien, s'il reste de quoi chasser sur
-- ta carte. Sinon la liste telle quelle.
local function huntFirst(gestures, measure)
    if not ns.WorldBuff() then return gestures end
    local kept, hunts = {}, false
    for _, gesture in ipairs(gestures) do
        local hunt = ns.IsHunt(gesture)
        if hunt and not gesture.ahead and measure(gesture) then hunts = true end
        if hunt or gesture.kind ~= "faire" or gesture.timed then kept[#kept + 1] = gesture end
    end
    return hunts and kept or gestures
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
    gestures = huntFirst(gestures, measure)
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
                and (not rule.ailleurs or gesture.ailleurs) and (not gesture.enPassant or rule.timed) then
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
    if ns.FastActive(who) or ns.DuvetGuided(who) then return true end
    return (ns.PinnedGoal and ns.PinnedGoal(who) ~= nil) or ns.GuideAlways(who)
end

function ns.SetGuideOption(name, value, key)
    local perso = ns.Store.Perso(key)
    perso.rapide = perso.rapide or {}
    perso.rapide[name] = value and true or false
    ns.Fire("STATE_CHANGED")
end
