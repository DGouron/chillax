-- UI/MinimapLine.lua : le trait de la tournée sur la minicarte.
local ns, kit = ...
local equal, case = kit.equal, kit.case
local Line = ns.MinimapLine

local MAP = 9401
local spot, cvars, facing, searches

-- Carte de 2000 m de côté : 1 % = 20 m. Minicarte de 200 px qui voit à 100 m : 1 m = 1 px.
local function world()
    cvars, facing, searches = { rotateMinimap = "0" }, 0, 0
    spot = { map = MAP, x = 50, y = 50 }
    C_Map.GetMapWorldSize = function() return 2000, 2000 end
    C_Minimap = { GetViewRadius = function() return 100 end }
    GetCVar = function(name) return cvars[name] end
    GetPlayerFacing = function() return facing end
    GetMinimapShape = nil
    Minimap.w, Minimap.h = 200, 200
    ns.PlayerSpot = function() return spot end
    ns.RoadGraph.FindPath = function(_, fromX, fromY, toX, toY)
        searches = searches + 1
        return { { x = fromX, y = fromY }, { x = toX, y = toY } }
    end
end
local function pin(x, y, kind, map) return { map = map or MAP, x = x, y = y, kind = kind or "faire", entries = {} } end
local function tick(seconds) Line.Layer().scripts.OnUpdate(nil, seconds or 0.05) end

-- Les deux bouts du premier morceau visible, en pixels depuis le centre (droite, bas).
local function ends(which)
    local piece = Line.Pieces(which)[1]
    return string.format("%.0f %.0f > %.0f %.0f", piece.from[1] - 100, -piece.from[2] - 100, piece.to[1] - 100, -piece.to[2] - 100)
end

case("découpe", function()
    local function clip(points, square)
        local out = {}
        for _, run in ipairs(Line.Clip(points, 100, 10, square)) do
            local list = {}
            for _, p in ipairs(run) do list[#list + 1] = string.format("%.0f,%.0f", p.x, p.y) end
            out[#out + 1] = table.concat(list, " ")
        end
        return table.concat(out, " | ")
    end
    equal(clip({ { x = 0, y = 0 }, { x = 50, y = 0 } }), "10,0 50,0", "découpe : la flèche du joueur reste libre")
    equal(clip({ { x = 0, y = 0 }, { x = 300, y = 0 } }), "10,0 100,0", "découpe : arrêt au bord rond")
    equal(clip({ { x = -300.0, y = 0.0 }, { x = 300.0, y = 0.0 } }), "-100,0 -10,0 | 10,0 100,0", "découpe : une route qui traverse passe des deux côtés de la flèche")
    equal(clip({ { x = -300.0, y = 150.0 }, { x = 300.0, y = 150.0 } }), "", "découpe : rien au large")
    equal(clip({ { x = 20, y = 0 }, { x = 50, y = 0 }, { x = 50, y = 40 } }), "20,0 50,0 50,40", "découpe : un virage reste un trait continu")
    equal(clip({ { x = 20, y = 0 }, { x = 50, y = 0 }, { x = 50, y = 300 }, { x = 60, y = 300 }, { x = 60, y = 0 } }),
        "20,0 50,0 50,87 | 60,80 60,0", "découpe : un trait sorti puis revenu fait deux morceaux")
    equal(clip({ { x = 90, y = 90 }, { x = 90, y = 300 } }, true), "90,90 90,100", "découpe : minicarte carrée, les coins comptent")
    equal(clip({ { x = 90, y = 90 }, { x = 90, y = 300 } }), "", "découpe : minicarte ronde, non")
end)

case("trait et suite", function()
    world()
    Line.Set({ pin(54, 50), pin(54, 52, "rendre"), pin(54, 48, "faire", MAP + 1) }, { 1, 2, 3 })
    equal(kit.text(Line.Stats().active, Line.Stats().next), "1 1", "minicarte : trait en cours et suite sur la même carte")
    equal(ends(1), "9 0 > 80 0", "minicarte : trait vers l'est, à l'échelle de la minicarte")
    equal(ends(2), "80 0 > 80 40", "minicarte : la suite part du premier repère")
    facing = math.pi / 2
    tick()
    equal(ends(1), "9 0 > 80 0", "minicarte : nord en haut, l'orientation ne compte pas")
    cvars.rotateMinimap = "1"
    tick()
    equal(ends(1), "0 9 > 0 80", "minicarte tournante : face à l'ouest, l'est est derrière toi")
    facing = nil
    tick()
    equal(Line.Stats().active, 0, "minicarte tournante : orientation inconnue, pas de trait faux")
    Line.Set(nil)
    equal(kit.text(Line.Stats().active, Line.Stats().next, Line.Layer():IsShown()), "0 0 false", "minicarte : tournée retirée, tout disparaît")
end)

case("suivi du joueur", function()
    world()
    Line.Set({ pin(60, 50) }, { 1 })
    equal(searches, 1, "suivi : un chemin au départ")
    for step = 1, 8 do spot = { map = MAP, x = 50 + step, y = 50 } tick(0.5) end
    equal(kit.text(searches, ends(1)), "1 9 0 > 40 0", "suivi : la tête avance sans nouveau chemin")
    spot = { map = MAP, x = 58, y = 53 }
    tick(0.05)
    equal(searches, 2, "suivi : hors du trait, un nouveau chemin")
    spot = { map = MAP, x = 58, y = 56 }
    tick(0.05)
    equal(searches, 2, "suivi : pas plus d'un par seconde")
    tick(1)
    equal(searches, 3, "suivi : cherché ensuite, même si tu t'es arrêté")
    tick(1); tick(1)
    equal(searches, 3, "suivi : immobile, plus rien à faire")
    spot = { map = MAP, x = 60, y = 50 }
    tick(1)
    equal(Line.Stats().active, 0, "suivi : arrivé, le trait disparaît")
    spot = nil
    tick(1)
    equal(Line.Stats().active, 0, "suivi : position masquée, pas de trait")
    spot = { map = MAP + 1, x = 50, y = 50 }
    tick(1)
    equal(Line.Stats().active, 0, "suivi : autre carte, pas de trait")
    spot = { map = MAP, x = 50, y = 50 }
    tick(1)
    equal(Line.Stats().active, 1, "suivi : de retour, le trait revient")
    equal(#ns.Store.Errors(), 0, "suivi : aucune erreur notée")
    Line.Set(nil)
end)

case("rayon sans l'API", function()
    world()
    C_Minimap = nil
    Minimap.GetZoom = function() return 3 end
    cvars.minimapZoom = "3"
    Line.Set({ pin(52, 50) }, { 1 })
    equal(ends(1), "9 0 > 30 0", "rayon : dehors (267 m de large)")
    cvars.minimapZoom = "0"
    Line.Set({ pin(52, 50) }, { 1 })
    equal(ends(1), "9 0 > 67 0", "rayon : dedans, la minicarte voit moins loin (120 m)")
    Minimap.GetZoom = nil
    Line.Set(nil)
end)
Minimap.w, Minimap.h = nil, nil
