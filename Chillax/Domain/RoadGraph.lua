-- Graphe de routes, sentiers et cols par zone, relevé sur les cartes du jeu (RoadData.lua).
-- Utilisé par GuideMap.lua pour tracer un chemin réaliste le long des axes principaux et contourner
-- les grands obstacles (lacs, crêtes montagneuses, gouffres) au lieu d'un trait droit à travers tout.

local _, ns = ...
local RoadGraph = {}
ns.RoadGraph = RoadGraph

-- Une route est jugée ~35 % moins coûteuse que le hors-piste (vitesse, moins de détours/monstres).
local ROAD_FACTOR = 0.65
-- En dessous de cette distance (en % de hauteur de carte) et sans obstacle, on va en ligne droite.
local MIN_ROAD_DIST = 7
-- La route doit coûter au moins 10 % de moins que la ligne droite : sinon, un crochet pour presque rien.
local ROAD_GAIN = 0.9
local DEFAULT_ASPECT = 1.5
local HUGE = math.huge

-- Un col appris ouvre la crête sur ce rayon (en % de hauteur de carte) ; au-delà de `PAS` en une seconde, ce
-- n'est plus de la marche ; un col se relie aux nœuds visibles à moins de PORTEE.
local COL, PAS, PORTEE, MAX_COLS = 1.5, 2, 45, 20

-- Les zones viennent de RoadData.lua, généré par tools/routes_carte.py à partir des cartes du jeu : les routes
-- d'abord, puis les sentiers, qui portent un poids.
local graphs = {}

local function getAspect(mapID)
    local size = ns.MapYards and ns.MapYards(mapID)
    return (size and size.h and size.h > 0 and size.w / size.h) or DEFAULT_ASPECT
end

local function dist(ax, ay, bx, by, aspect)
    local dx, dy = (bx - ax) * aspect, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

local function orient(ax, ay, bx, by, cx, cy)
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
end

local function crosses(ax, ay, bx, by, cx, cy, dx, dy)
    local o1 = orient(ax, ay, bx, by, cx, cy)
    local o2 = orient(ax, ay, bx, by, dx, dy)
    local o3 = orient(cx, cy, dx, dy, ax, ay)
    local o4 = orient(cx, cy, dx, dy, bx, by)
    return (o1 > 0 and o2 < 0 or o1 < 0 and o2 > 0) and (o3 > 0 and o4 < 0 or o3 < 0 and o4 > 0)
end

-- Le mur coupé par ce segment, et où ; un mur ne bloque pas près d'un col appris.
local function wallHit(zone, ax, ay, bx, by)
    local blocks, cols = zone.blocks, zone.cols
    if not blocks then return nil end
    local minX, maxX = math.min(ax, bx), math.max(ax, bx)
    local minY, maxY = math.min(ay, by), math.max(ay, by)
    for i = 1, #blocks do
        local b = blocks[i]
        local x1, y1, x2, y2 = b[1], b[2], b[3], b[4]
        if (x1 >= minX or x2 >= minX) and (x1 <= maxX or x2 <= maxX) and (y1 >= minY or y2 >= minY)
            and (y1 <= maxY or y2 <= maxY) and crosses(ax, ay, bx, by, x1, y1, x2, y2) then
            local side = orient(x1, y1, x2, y2, ax, ay)
            local t = side / (side - orient(x1, y1, x2, y2, bx, by))
            local x, y, open = ax + (bx - ax) * t, ay + (by - ay) * t, false
            for c = 1, cols and #cols or 0 do
                if dist(x, y, cols[c].x, cols[c].y, zone.aspect) <= COL then open = true break end
            end
            if not open then return b, x, y, side > 0 end
        end
    end
    return nil
end

local function isBlocked(zone, ax, ay, bx, by)
    return wallHit(zone, ax, ay, bx, by) ~= nil
end

-- Le graphe d'une carte : les données livrées, plus les cols appris par ce compte.
local function graphOf(mapID)
    local data = mapID and ns.ROADS and ns.ROADS[mapID]
    if not data then return nil end
    if graphs[mapID] then return graphs[mapID] end
    local zone = { nodes = {}, edges = {}, blocks = data.blocks, cols = {}, adj = {}, aspect = getAspect(mapID) }
    for i, node in ipairs(data.nodes) do zone.nodes[i] = node end
    for i, edge in ipairs(data.edges) do zone.edges[i] = edge end
    for _, col in ipairs(ns.Store and ns.Store.Cols and ns.Store.Cols()[mapID] or {}) do
        if col.aller and col.retour then zone.cols[#zone.cols + 1] = col end
    end
    for _, col in ipairs(zone.cols) do
        local index = #zone.nodes + 1
        for i, node in ipairs(zone.nodes) do
            if dist(col.x, col.y, node[1], node[2], zone.aspect) < PORTEE
                and not isBlocked(zone, col.x, col.y, node[1], node[2]) then
                zone.edges[#zone.edges + 1] = { i, index, 1 / ROAD_FACTOR }
            end
        end
        zone.nodes[index] = { col.x, col.y }
    end
    for i = 1, #zone.nodes do zone.adj[i] = {} end
    for _, e in ipairs(zone.edges) do
        table.insert(zone.adj[e[1]], { to = e[2], w = e[3] or 1 })
        table.insert(zone.adj[e[2]], { to = e[1], w = e[3] or 1 })
    end
    graphs[mapID] = zone
    return zone
end

-- Un pas à pied d'une seconde. S'il franchit un mur, c'est que la carte se trompe ou qu'il y a un col : retenu,
-- et ouvert une fois franchi dans les deux sens (un seul sens peut être un saut du haut de la falaise).
function RoadGraph.Learn(mapID, fromX, fromY, toX, toY)
    local zone = graphOf(mapID)
    if not zone or dist(fromX, fromY, toX, toY, zone.aspect) > PAS then return false end
    local wall, x, y, forward = wallHit(zone, fromX, fromY, toX, toY)
    if not wall then return false end
    local all = ns.Store.Cols()
    local list = all[mapID] or {}
    all[mapID] = list
    local col
    for _, known in ipairs(list) do
        if dist(x, y, known.x, known.y, zone.aspect) <= COL then col = known break end
    end
    if not col then
        if #list >= MAX_COLS then
            -- Le plus ancien jamais confirmé cède sa place ; un col ouvert reste.
            for i, known in ipairs(list) do
                if not (known.aller and known.retour) then table.remove(list, i) break end
            end
            if #list >= MAX_COLS then return false end
        end
        col = { x = math.floor(x * 10 + 0.5) / 10, y = math.floor(y * 10 + 0.5) / 10 }
        list[#list + 1] = col
    end
    if forward then col.aller = true else col.retour = true end
    if not (col.aller and col.retour) then return false end
    graphs[mapID] = nil
    return true
end

-- Oublie les graphes montés (tests, changement de base).
function RoadGraph.Reset() graphs = {} end

-- Où quitter le hors-piste pour la route (et l'inverse) : pour chaque nœud, le moins cher entre y aller tout
-- droit et rejoindre d'abord une de ses routes au point le plus proche. Rend cost[nœud], via[nœud] (ce point,
-- ou nil) et la liste des entrées { edge, x, y, d } pour les trajets qui restent sur un seul tronçon.
local function ramps(zone, x, y, aspect)
    local nodes, cost, via, entries = zone.nodes, {}, {}, {}
    for i = 1, #nodes do
        local n = nodes[i]
        cost[i] = isBlocked(zone, x, y, n[1], n[2]) and HUGE or dist(x, y, n[1], n[2], aspect)
    end
    for i = 1, #zone.edges do
        local edge = zone.edges[i]
        -- On ne rejoint en cours de route que les vraies routes : un sentier vaut le hors-piste, rien à y gagner.
        if edge[3] then break end
        local a, b, w = nodes[edge[1]], nodes[edge[2]], ROAD_FACTOR
        local ex, ey = (b[1] - a[1]) * aspect, b[2] - a[2]
        local t = (((x - a[1]) * aspect) * ex + (y - a[2]) * ey) / math.max(ex * ex + ey * ey, 1e-6)
        if t > 0 and t < 1 then
            local px, py = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
            if not isBlocked(zone, x, y, px, py) then
                local d = dist(x, y, px, py, aspect)
                local entry = { edge = i, x = px, y = py, d = d }
                entries[#entries + 1] = entry
                for side = 1, 2 do
                    local node = edge[side]
                    local total = d + dist(px, py, nodes[node][1], nodes[node][2], aspect) * w
                    if total < cost[node] then cost[node], via[node] = total, entry end
                end
            end
        end
    end
    return cost, via, entries
end

-- Le moins cher par la route : coût et points intermédiaires (Dijkstra depuis toutes les entrées à la fois ;
-- une zone a une quinzaine de nœuds). Rend HUGE si aucune entrée n'est accessible.
local function byRoad(zone, fromX, fromY, toX, toY, aspect)
    local nodes, adj = zone.nodes, zone.adj
    local cost, viaIn, entriesIn = ramps(zone, fromX, fromY, aspect)
    local exit, viaOut, entriesOut = ramps(zone, toX, toY, aspect)
    local best, bestNode, points = HUGE, nil, nil
    for _, a in ipairs(entriesIn) do
        for _, b in ipairs(entriesOut) do
            if a.edge == b.edge then
                local total = a.d + b.d + dist(a.x, a.y, b.x, b.y, aspect) * (zone.edges[a.edge][3] or 1) * ROAD_FACTOR
                if total < best then best, points = total, { a, b } end
            end
        end
    end
    local came, closed = {}, {}
    while true do
        local cur, curCost = nil, best
        for i = 1, #nodes do
            if not closed[i] and cost[i] < curCost then cur, curCost = i, cost[i] end
        end
        if not cur then break end
        closed[cur] = true
        if curCost + exit[cur] < best then best, bestNode = curCost + exit[cur], cur end
        for _, edge in ipairs(adj[cur]) do
            local a, b = nodes[cur], nodes[edge.to]
            local total = curCost + dist(a[1], a[2], b[1], b[2], aspect) * ROAD_FACTOR * edge.w
            if total < cost[edge.to] then cost[edge.to], came[edge.to], viaIn[edge.to] = total, cur, nil end
        end
    end
    if not bestNode then return best, points end
    points = {}
    if viaOut[bestNode] then points[1] = viaOut[bestNode] end
    local node = bestNode
    while node do
        table.insert(points, 1, { x = nodes[node][1], y = nodes[node][2] })
        if not came[node] and viaIn[node] then table.insert(points, 1, viaIn[node]) end
        node = came[node]
    end
    return best, points
end

function RoadGraph.HasZone(mapID)
    return ns.ROADS ~= nil and ns.ROADS[mapID] ~= nil
end

function RoadGraph.Count()
    local zones, nodes = 0, 0
    for _, z in pairs(ns.ROADS or {}) do
        zones = zones + 1
        nodes = nodes + #z.nodes
    end
    return zones, nodes
end

-- Renvoie une polyligne { { x, y }, ... } de (fromX, fromY) à (toX, toY) sur la carte mapID.
-- Suit le réseau routier quand il est avantageux ou qu'un obstacle coupe le segment direct.
function RoadGraph.FindPath(mapID, fromX, fromY, toX, toY)
    local direct = { { x = fromX, y = fromY }, { x = toX, y = toY } }
    local zone = graphOf(mapID)
    if not zone or not fromX or not fromY or not toX or not toY then return direct end
    local aspect = getAspect(mapID)
    local dDirect = dist(fromX, fromY, toX, toY, aspect)
    local blocked = isBlocked(zone, fromX, fromY, toX, toY)
    if not blocked and dDirect < MIN_ROAD_DIST then return direct end
    local cost, points = byRoad(zone, fromX, fromY, toX, toY, aspect)
    if not points or (not blocked and cost >= dDirect * ROAD_GAIN) then return direct end
    local pts = { { x = fromX, y = fromY } }
    for _, p in ipairs(points) do
        local prev = pts[#pts]
        if dist(prev.x, prev.y, p.x, p.y, aspect) > 0.5 then pts[#pts + 1] = { x = p.x, y = p.y } end
    end
    local prev = pts[#pts]
    if #pts > 1 and dist(prev.x, prev.y, toX, toY, aspect) <= 0.5 then
        prev.x, prev.y = toX, toY
    else
        pts[#pts + 1] = { x = toX, y = toY }
    end
    return pts
end

-- Pour Walk : depuis un point, le coût et la longueur réelle jusqu'à chaque nœud. `reach` s'arrête aux
-- entrées du réseau ; `field` le parcourt. Gardés tant que la carte ne change pas : le planificateur compare
-- les mêmes camps des centaines de fois.
local MEMO = 400

local function reach(zone, x, y)
    local key = x .. ":" .. y
    local known = zone.reach and zone.reach[key]
    if known then return known end
    if not zone.reach or zone.reached >= MEMO then zone.reach, zone.reached = {}, 0 end
    local cost, via = ramps(zone, x, y, zone.aspect)
    local length = {}
    for i, node in ipairs(zone.nodes) do
        local entry = via[i]
        length[i] = entry and entry.d + dist(entry.x, entry.y, node[1], node[2], zone.aspect)
            or dist(x, y, node[1], node[2], zone.aspect)
    end
    known = { cost = cost, length = length }
    zone.reach[key], zone.reached = known, zone.reached + 1
    return known
end

local function field(zone, x, y)
    local start = reach(zone, x, y)
    if start.field then return start.field end
    local nodes, cost, length, closed = zone.nodes, {}, {}, {}
    for i = 1, #nodes do cost[i], length[i] = start.cost[i], start.length[i] end
    while true do
        local cur, curCost = nil, HUGE
        for i = 1, #nodes do
            if not closed[i] and cost[i] < curCost then cur, curCost = i, cost[i] end
        end
        if not cur then break end
        closed[cur] = true
        for _, edge in ipairs(zone.adj[cur]) do
            if not closed[edge.to] then
                local d = edge.d
                if not d then
                    local a, b = nodes[cur], nodes[edge.to]
                    d = dist(a[1], a[2], b[1], b[2], zone.aspect)
                    edge.d = d
                end
                local total = curCost + d * ROAD_FACTOR * edge.w
                if total < cost[edge.to] then cost[edge.to], length[edge.to] = total, length[cur] + d end
            end
        end
    end
    start.field = { cost = cost, length = length }
    return start.field
end

-- Ce qu'il faut vraiment marcher entre deux points d'une carte (même unité que ns.Gap) : la ligne droite,
-- ou le détour quand un lac ou une crête la coupe.
function RoadGraph.Walk(mapID, fromX, fromY, toX, toY)
    local zone = graphOf(mapID)
    if zone and isBlocked(zone, fromX, fromY, toX, toY) then
        local from, to = field(zone, fromX, fromY), reach(zone, toX, toY)
        local best, length = HUGE, nil
        for i = 1, #zone.nodes do
            local total = from.cost[i] + to.cost[i]
            if total < best then best, length = total, from.length[i] + to.length[i] end
        end
        if length then return length end
    end
    return dist(fromX, fromY, toX, toY, getAspect(mapID))
end

-- Longueur d'une polyligne en unités % hauteur de carte (pratique pour les tests).
function RoadGraph.Length(pts, mapID)
    local aspect = getAspect(mapID)
    local total = 0
    for i = 1, #pts - 1 do
        total = total + dist(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, aspect)
    end
    return total
end
