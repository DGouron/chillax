-- Domain/TourPlanner.lua : l'ordre des objectifs d'un hub, quand il change et quand il est gardé.
local ns, kit = ...
local equal, case = kit.equal, kit.case

local MAP, OTHER = 9301, 9302
local function world()
    C_Map.GetMapWorldSize = function() return 2000, 2000 end
    ns.ROADS, ns.Questie, GetUnitSpeed, debugprofilestop = nil, nil, nil, nil
    ns.CircuitReset()
    ns.PlanReset()
end
local function at(y, map) return { map = map or MAP, x = 50, y = y } end
local function goal(quest, ys, back, extra)
    local gesture = { kind = "faire", quest = quest, state = "0", points = {} }
    for index, y in ipairs(ys) do gesture.points[index] = { map = MAP, x = 50, y = y, crowd = 3 } end
    if back then gesture.follow = function() return { kind = "rendre", quest = quest, map = MAP, x = 50, y = back } end end
    for key, value in pairs(extra or {}) do gesture[key] = value end
    return gesture
end
local function hub(...) return { step = { id = "h" }, gestures = { ... } } end
-- L'ordre prévu, en clair : « 2,1,3 », ou « au plus proche ».
local function order(target, pos)
    local rank = ns.PlanHub(target, pos)
    if not rank then return "au plus proche" end
    local list = {}
    for quest, place in pairs(rank) do list[place] = quest end
    return table.concat(list, ",")
end

case("quand planifier", function()
    world()
    equal(order(hub(goal(1, { 60 })), at(50)), "au plus proche", "ordre : un seul objectif, rien à ranger")
    -- Au plus proche : 60, 70, 80 puis retour à 38 (72 à marcher) ; en passant d'abord à 38 : 54.
    local line = hub(goal(1, { 60 }), goal(2, { 38 }), goal(3, { 70 }), goal(4, { 80 }))
    equal(order(line, at(50)), "2,1,3,4", "ordre : l'objectif isolé d'abord, au lieu d'y revenir")
    ns.PlanReset()
    line.gestures[2].timed = true
    equal(order(line, at(50)), "au plus proche", "ordre : une quête chronométrée commande, on ne planifie pas")
    line.gestures[2].timed, line.gestures[2].ahead = nil, true
    equal(order(line, at(50)), "au plus proche", "ordre : une quête du hub suivant ne compte pas")
    equal(order(hub(goal(1, { 60 }), goal(2, { 70 }), goal(3, { 80 })), at(50)), "au plus proche", "ordre : tout dans le même sens, rien à gagner")
    equal(ns.PlanHub(line, nil), nil, "ordre : position inconnue")
    equal(ns.PlanHub(nil, at(50)), nil, "ordre : pas de hub")
end)

case("quête à prendre dans le plan", function()
    world()
    local take = { kind = "prendre", quest = 2, map = MAP, x = 50, y = 50, follow = function() return goal(2, { 38 }) end }
    equal(order(hub(goal(1, { 60 }), take, goal(3, { 70 }), goal(4, { 80 })), at(50)), "2,1,3,4", "ordre : une quête à prendre ici compte pour son objectif")
    ns.PlanReset()
    take.next, take.ahead = nil, true
    equal(order(hub(goal(1, { 60 }), take, goal(3, { 70 }), goal(4, { 80 })), at(50)), "au plus proche", "ordre : celle du hub suivant, non")
end)

case("plan gardé ou revu", function()
    world()
    local line = hub(goal(1, { 60 }), goal(2, { 38 }), goal(3, { 70 }), goal(4, { 80 }))
    local start = ns.PlanRevision()
    order(line, at(50)); order(line, at(51))
    equal(ns.PlanRevision() - start, 1, "plan : calculé une fois, pas à chaque pas")
    order(line, at(62))
    equal(ns.PlanRevision() - start, 1, "plan : gardé tant que tu restes à 12 % du départ")
    order(line, at(62.1))
    equal(ns.PlanRevision() - start, 2, "plan : revu plus loin")
    line.gestures[1].state = "1"
    order(line, at(62.1))
    equal(ns.PlanRevision() - start, 3, "plan : revu quand un objectif est rempli")
    line.step = { id = "autre" }
    order(line, at(62.1))
    equal(ns.PlanRevision() - start, 4, "plan : revu en changeant de hub")
    line.gestures[3].points = nil
    line.gestures[1].state = "0"
    equal(order(line, at(62.1)), "au plus proche", "plan : un calcul en erreur laisse l'ordre au plus proche")
    equal(#ns.Store.Errors(), 1, "plan : et l'erreur est notée")
end)

case("choix des camps", function()
    world()
    -- La quête 1 a un camp des deux côtés : celui de 75 est sur le chemin, celui de 44 oblige à revenir.
    local both = hub(goal(1, { 44, 75 }), goal(2, { 70 }), goal(3, { 80 }), goal(4, { 90 }))
    local rank = order(both, at(50))
    local length, here = 0, at(50)
    for _, item in ipairs(ns.GestureTour(both, at(50))) do
        length = length + math.abs(item.point.y - here.y)
        here = item.point
    end
    equal(length <= 52, true, "camps : la tournée ne dépasse pas le meilleur trajet (" .. rank .. ", " .. length .. ")")
    -- Un objectif sur une autre carte n'entre pas dans le plan de celle-ci.
    ns.PlanReset()
    local away = goal(2, { 38 })
    away.points[1].map = OTHER
    equal(order(hub(goal(1, { 60 }), away, goal(3, { 70 }), goal(4, { 80 })), at(50)), "au plus proche", "camps : un objectif d'une autre carte ne change pas l'ordre ici")
    -- Des apparitions isolées ne comptent pas s'il y a un camp.
    ns.PlanReset()
    local mixed = goal(2, { 38 })
    table.insert(mixed.points, { map = MAP, x = 50, y = 65, crowd = 0 })
    equal(order(hub(goal(1, { 60 }), mixed, goal(3, { 70 }), goal(4, { 80 })), at(50)), "2,1,3,4", "camps : on va au camp, pas au monstre isolé sur le chemin")
end)

case("finir près du rendu", function()
    world()
    -- Trois objectifs au sud et un au nord, tous rendus tout au nord : on finit par le nord.
    local north = hub(goal(1, { 60 }, 20), goal(2, { 44 }, 20), goal(3, { 70 }, 20))
    local list = {}
    for _, item in ipairs(ns.GestureTour(north, at(50))) do list[#list + 1] = item.gesture.kind:sub(1, 1) .. item.gesture.quest end
    equal(table.concat(list, ","):sub(1, 8), "f1,f3,f2", "rendu : le côté du PNJ en dernier")
end)

-- Un calcul long s'étale sur plusieurs images : la flèche garde l'ordre d'avant, et un hub quitté
-- pendant son calcul ne laisse pas le sien derrière lui.
case("calcul par tranches", function()
    world()
    local clock = 0
    debugprofilestop = function() clock = clock + 1 return clock end
    local line = hub(goal(1, { 60 }), goal(2, { 38 }), goal(3, { 70 }), goal(4, { 80 }))
    local other = hub(goal(5, { 60 }), goal(6, { 38 }), goal(7, { 70 }), goal(8, { 80 }))
    other.step = { id = "autre" }
    local start = ns.PlanRevision()
    equal(order(line, at(50)), "au plus proche", "tranches : rien de prêt à la première image")
    order(line, at(50))
    equal(ns.PlanRevision() - start, 0, "tranches : le calcul continue plus tard")
    kit.advance(1)
    equal(order(line, at(50)) .. " " .. ns.PlanRevision() - start, "2,1,3,4 1", "tranches : l'ordre arrive, calculé une seule fois")
    -- Trop loin du départ : l'ordre d'avant sert pendant que le nouveau se calcule.
    equal(order(line, at(64)), "2,1,3,4", "tranches : l'ordre d'avant sert pendant le calcul")
    -- Changer de hub en plein calcul : le nouveau remplace l'ancien.
    order(other, at(50))
    kit.advance(1)
    equal(order(other, at(50)) .. " " .. ns.PlanRevision() - start, "6,5,7,8 2", "tranches : le calcul du hub quitté est abandonné")
    debugprofilestop = function() return 0 end
    ns.PlanReset()
    equal(order(line, at(50)), "2,1,3,4", "tranches : assez rapide, tout tient dans une image")
end)

case("limite et égalités", function()
    world()
    -- Quatorze quêtes : seules les douze plus proches sont rangées, les deux du bout ne le sont pas.
    local many = hub(goal(100, { 38 }))
    for index = 1, 13 do many.gestures[index + 1] = goal(index, { 58 + index * 3 }) end
    local rank = ns.PlanHub(many, at(50))
    local count = 0
    for _ in pairs(rank or {}) do count = count + 1 end
    equal(count, 12, "limite : douze quêtes rangées")
    equal(kit.text(rank[100], rank[1], rank[12], rank[13]), "1 2 nil nil", "limite : ce sont les plus proches")
end)

case("l'ordre ne change pas pour rien", function()
    world()
    local function camp(quest, x, y) return goal(quest, {}, nil, { points = { { map = MAP, x = x, y = y, crowd = 3 } } }) end
    -- Après 15 % de marche, l'ordre inverse serait à peine plus court (moins de 5 %).
    local line = hub(camp(1, 65, 85), camp(2, 35, 60), camp(3, 45, 55), camp(4, 40, 30))
    local before, after = { map = MAP, x = 75, y = 45 }, { map = MAP, x = 90, y = 45 }
    equal(order(line, before), "4,3,2,1", "garde : l'ordre de départ")
    equal(order(line, after), "4,3,2,1", "garde : un gain de moins de 5 % ne fait pas changer la flèche d'avis")
    ns.PlanReset()
    equal(order(line, after), "1,2,3,4", "garde : sans ordre d'avant, le plus court")
end)

-- Le plan n'est gardé que s'il raccourcit la vraie tournée : jamais pire que le plus proche d'abord, sur
-- cinquante hubs tirés au sort (toujours les mêmes).
case("jamais plus long", function()
    world()
    local seed = 7
    local function random(limit) seed = (seed * 16807) % 2147483647 return seed % limit + 1 end
    local worse, better = 0, 0
    for index = 1, 50 do
        ns.PlanReset()
        local gestures = {}
        for quest = 1, 3 + random(4) do
            gestures[quest] = goal(quest, {}, nil, { points = {} })
            for camp = 1, random(3) do gestures[quest].points[camp] = { map = MAP, x = random(99), y = random(99), crowd = 3 } end
            local x, y = random(99), random(99)
            gestures[quest].follow = function() return { kind = "rendre", quest = quest, map = MAP, x = x, y = y } end
        end
        local target, from = { step = { id = "t" .. index }, gestures = gestures }, { map = MAP, x = random(99), y = random(99) }
        local function length(rank)
            local total, here = 0, from
            for _, item in ipairs(ns.GestureTour(target, from, 100, rank)) do
                total = total + ns.Gap(here, MAP, item.point.x, item.point.y)
                here = { map = MAP, x = item.point.x, y = item.point.y }
            end
            return total
        end
        local nearest, planned = length(false), length(ns.PlanHub(target, from) or false)
        if planned > nearest + 1e-6 then worse = worse + 1 end
        if planned < nearest - 1e-6 then better = better + 1 end
    end
    equal(worse, 0, "plan : jamais plus long que d'aller au plus proche (50 hubs)")
    equal(better >= 15, true, "plan : et souvent plus court (" .. better .. " sur 50)")
end)
