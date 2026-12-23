-- Domain/RoadGraph.lua : chemins par la route, détours, cols appris. Une petite carte inventée, faite pour
-- calculer les longueurs de tête : proportion 1, une route horizontale à y = 50 de x = 10 à x = 90.
local ns, kit = ...
local equal, case = kit.equal, kit.case

local MAP = 9201
local function world(data)
    ns.ROADS = { [MAP] = data or { nodes = { { 10, 50 }, { 90, 50 } }, edges = { { 1, 2 } } } }
    ns.MapYards = function() return { w = 1000, h = 1000 } end
    ns.RoadGraph.Reset()
end
local function text(points)
    local out = {}
    for _, p in ipairs(points) do out[#out + 1] = string.format("%.1f,%.1f", p.x, p.y) end
    return table.concat(out, " ")
end
local function path(...) return text(ns.RoadGraph.FindPath(MAP, ...)) end
local function walk(...) return string.format("%.1f", ns.RoadGraph.Walk(MAP, ...)) end

case("suivre la route", function()
    world()
    equal(path(20, 55, 80, 55), "20.0,55.0 20.0,50.0 80.0,50.0 80.0,55.0", "route : la rejoindre au plus près, la suivre, la quitter en face de l'arrivée")
    equal(path(20, 80, 80, 80), "20.0,80.0 80.0,80.0", "route : trop loin, elle ne vaut pas le détour")
    equal(path(20, 55, 26, 55), "20.0,55.0 26.0,55.0", "route : quelques pas, tout droit")
    equal(path(20, 50, 80, 50), "20.0,50.0 80.0,50.0", "route : déjà dessus, un seul trait sans point en double")
    -- 60 en ligne droite ; par la route 60 × 0,65 + 2 × d. Gain exigé : 10 %, soit 54 au plus, d < 7,5.
    equal(#ns.RoadGraph.FindPath(MAP, 20, 57.4, 80, 57.4), 4, "route : elle fait gagner un peu plus de 10 %, on la prend")
    equal(#ns.RoadGraph.FindPath(MAP, 20, 57.6, 80, 57.6), 2, "route : un peu moins de 10 %, tout droit")
    equal(walk(20, 55, 80, 55), "60.0", "route : sans obstacle, la distance à marcher est la ligne droite")
    equal(text(ns.RoadGraph.FindPath(9299, 1, 2, 3, 4)), "1.0,2.0 3.0,4.0", "route : carte sans relevé, tout droit")
end)

case("sentiers et carrefours", function()
    -- Deux chemins de 1 à 4 : par 2 (route) ou par 3 (sentier, plus cher que la route à longueur égale).
    world({ nodes = { { 10, 50 }, { 50, 40 }, { 50, 60 }, { 90, 50 } }, edges = { { 1, 2 }, { 2, 4 }, { 1, 3, 1.5 }, { 3, 4, 1.5 } } })
    equal(path(10, 50, 90, 50), "10.0,50.0 50.0,40.0 90.0,50.0", "carrefour : la route plutôt que le sentier de même longueur")
    world({ nodes = { { 10, 50 }, { 50, 20 }, { 50, 52 }, { 90, 50 } }, edges = { { 1, 2 }, { 2, 4 }, { 1, 3 }, { 3, 4 } } })
    equal(path(10, 50, 90, 50), "10.0,50.0 50.0,52.0 90.0,50.0", "carrefour : entre deux routes, la plus courte")
    local zones, nodes = ns.RoadGraph.Count()
    equal(zones .. "/" .. nodes, "1/4", "carrefour : zones et nœuds comptés")
    equal(ns.RoadGraph.HasZone(MAP), true, "carrefour : zone relevée")
    equal(ns.RoadGraph.HasZone(9299), false, "carrefour : zone pas relevée")
end)

-- Un mur vertical à x = 50, de y = 20 à y = 80 ; la route le contourne par le nord (y = 10).
local function wall()
    world({ nodes = { { 40, 10 }, { 60, 10 } }, edges = { { 1, 2 } }, blocks = { { 50, 20, 50, 80 } } })
end

case("contourner un obstacle", function()
    wall()
    -- (40,40) → (40,10) → (60,10) → (60,40) : 30 + 20 + 30.
    equal(walk(40, 40, 60, 40), "80.0", "obstacle : la vraie longueur du détour")
    equal(walk(60, 40, 40, 40), "80.0", "obstacle : la même dans l'autre sens")
    equal(walk(40, 40, 48, 40), "8.0", "obstacle : du même côté, tout droit")
    equal(walk(40, 85, 60, 85), "20.0", "obstacle : sous le mur, tout droit")
    equal(path(48, 40, 52, 40), "48.0,40.0 48.0,10.0 52.0,10.0 52.0,40.0", "obstacle : même à quatre pas, on ne traverse pas le mur")
    equal(string.format("%.1f", ns.RoadGraph.Length(ns.RoadGraph.FindPath(MAP, 40, 40, 60, 40), MAP)), "80.0", "obstacle : le trait dessiné a cette longueur")
    world({ nodes = {}, edges = {}, blocks = { { 50, 20, 50, 80 } } })
    equal(walk(40, 40, 60, 40), "20.0", "obstacle : aucun chemin connu, la ligne droite faute de mieux")
    equal(path(40, 40, 60, 40), "40.0,40.0 60.0,40.0", "obstacle : et le trait droit")
end)

case("cols", function()
    wall()
    local graph = ns.RoadGraph
    local function cols() return #(ns.db.cols and ns.db.cols[MAP] or {}) end
    equal(graph.Learn(MAP, 40, 50, 45, 50), false, "col : un pas qui ne franchit rien")
    equal(graph.Learn(MAP, 48.9, 50, 51, 50), false, "col : plus de deux en une seconde, ce n'est pas de la marche")
    equal(cols(), 0, "col : et rien n'est retenu")
    equal(graph.Learn(MAP, 49, 50, 51, 50), false, "col : un premier passage ne suffit pas")
    equal(cols(), 1, "col : mais il est retenu")
    equal(graph.Learn(MAP, 49, 50, 51, 50), false, "col : le même sens deux fois ne suffit pas (un saut)")
    equal(walk(40, 50, 60, 50), "100.0", "col : la crête reste fermée")
    equal(graph.Learn(MAP, 51, 51.4, 49, 51.4), true, "col : l'autre sens, à côté, l'ouvre")
    equal(cols(), 1, "col : c'est le même col")
    equal(walk(40, 50, 60, 50), "20.0", "col : on passe tout droit")
    equal(walk(40, 51.4, 60, 51.4), "20.0", "col : pareil juste à côté")
    equal(walk(40, 60, 60, 60) + 0 < 40, true, "col : plus loin sur la crête, on fait le crochet par le col")
    equal(path(40, 60, 60, 60), "40.0,60.0 50.0,50.0 60.0,60.0", "col : et le trait y passe")
    graph.Learn(MAP, 49, 52, 51, 52)
    equal(cols(), 2, "col : à deux de là, c'est un autre")

    -- Mémoire bornée : le plus ancien jamais confirmé cède sa place, un col ouvert reste.
    world({ nodes = {}, edges = {}, blocks = { { 50, 0, 50, 100 } } })
    ns.db.cols = nil
    graph.Learn(MAP, 49, 2, 51, 2); graph.Learn(MAP, 51, 2, 49, 2)
    for index = 1, 19 do graph.Learn(MAP, 49, 2 + index * 4, 51, 2 + index * 4) end
    equal(cols(), 20, "col : vingt au plus")
    graph.Learn(MAP, 49, 90, 51, 90)
    equal(kit.text(cols(), ns.db.cols[MAP][1].y, ns.db.cols[MAP][2].y, ns.db.cols[MAP][20].y), "20 2 10 90",
        "col : le plus ancien jamais confirmé cède sa place")
end)

-- Un col appris se raccorde aux routes voisines : on prend la route jusqu'à lui, pas à travers champs.
case("col raccordé à la route", function()
    world({ nodes = { { 10, 50 }, { 44, 50 }, { 56, 50 }, { 90, 50 } }, edges = { { 1, 2 }, { 3, 4 } }, blocks = { { 50, 0, 50, 100 } } })
    equal(path(10, 58, 90, 58), "10.0,58.0 90.0,58.0", "col et route : fermé, aucun chemin connu")
    ns.RoadGraph.Learn(MAP, 49, 50, 51, 50); ns.RoadGraph.Learn(MAP, 51, 50, 49, 50)
    equal(path(10, 58, 90, 58), "10.0,58.0 10.0,50.0 44.0,50.0 50.0,50.0 56.0,50.0 90.0,50.0 90.0,58.0", "col et route : ouvert, la route y mène des deux côtés")
    -- Un mur entre le col et un bout de route : ce bout n'est pas raccordé.
    world({ nodes = { { 10, 50 }, { 44, 50 }, { 56, 50 }, { 90, 50 } }, edges = { { 1, 2 }, { 3, 4 } }, blocks = { { 50, 0, 50, 100 }, { 47, 45, 47, 50.55 } } })
    equal(path(10, 58, 90, 58), "10.0,58.0 56.0,50.0 90.0,50.0 90.0,58.0", "col et route : une falaise entre les deux, la route barrée est évitée")
end)
