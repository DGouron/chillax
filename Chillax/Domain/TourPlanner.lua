-- L'ordre des objectifs d'un hub. Toujours aller au plus proche laisse un objectif isolé derrière soi et y
-- revient à la fin. Ici on cherche le tour le plus court : partir d'où tu es, passer par un camp de chaque
-- quête, finir près de quelqu'un à qui rendre. Lacs et crêtes comptent pour leur détour (RoadGraph.Walk).
-- La règle de vitesse (ns.GUIDE_ORDER) reste seule maître du reste : à portée, on prend et on rend d'abord.
-- Ce tour est un modèle (il ignore les rendus faits en passant) : un ordre n'est gardé que si la vraie
-- tournée, rejouée geste par geste, est plus courte avec lui que sans.

local _, ns = ...

-- quetes : au-delà, on ne planifie que les plus proches ; camps : camps gardés par quête ;
-- passes : tours d'amélioration ; gain : sous ce gain, l'ordre au plus proche suffit ;
-- gestes : longueur de la tournée rejouée pour comparer ;
-- bouge  : écart (en % de la hauteur) après lequel l'ordre est revu, tu n'es plus d'où il partait ;
-- tranche : millisecondes de calcul par image, le reste attend la suivante (jamais de gel) ;
-- garde  : un nouvel ordre ne remplace l'ancien que s'il gagne au moins ça (sinon la flèche hésiterait).
ns.PLAN = { quetes = 12, camps = 4, passes = 3, gain = 0.03, gestes = 120, bouge = 12, garde = 0.05,
    tranche = 3 }

local HUGE = math.huge

-- Quelques camps d'une quête, éloignés les uns des autres : le plus proche, puis chaque fois le plus loin
-- de ceux déjà pris. Les vrais camps d'abord ; les apparitions isolées seulement s'il n'y a pas de camp.
local function campsOf(gesture, pos)
    local pool, lone = {}, {}
    for _, point in ipairs(gesture.points) do
        if point.map == pos.map then
            local list = (point.crowd or 0) >= ns.GUIDE.voisins and pool or lone
            list[#list + 1] = point
        end
    end
    if #pool == 0 then pool = lone end
    local camps, apart = {}, {}
    local pick, pickGap = nil, HUGE
    for index, point in ipairs(pool) do
        local gap = ns.Gap(pos, point.map, point.x, point.y)
        if gap < pickGap then pick, pickGap = index, gap end
        apart[index] = HUGE
    end
    while pick and #camps < ns.PLAN.camps do
        local camp = pool[pick]
        camps[#camps + 1] = camp
        local far = ns.GUIDE.camp * 1.5
        pick = nil
        for index, point in ipairs(pool) do
            apart[index] = math.min(apart[index], (ns.Gap(camp, point.map, point.x, point.y)))
            if apart[index] > far then pick, far = index, apart[index] end
        end
    end
    return camps, pickGap
end

-- Les quêtes à ordonner : celles à faire, et celles à prendre ici qui deviendront à faire.
local function stops(hub, pos)
    local list, ends, key = {}, {}, { hub.step.id, pos.map }
    for _, gesture in ipairs(hub.gestures) do
        if gesture.timed then return nil end
        local goal = gesture
        if gesture.kind == "prendre" and not gesture.ahead then goal = ns.FollowUp(gesture) end
        if goal and goal.kind == "faire" and goal.quest and not goal.ahead then
            key[#key + 1] = goal.quest .. "=" .. (goal.state or "")
            list[#list + 1] = { quest = goal.quest, gesture = goal }
        end
    end
    return list, ends, table.concat(key, ",")
end

local function measureStops(list, ends, pos, pause)
    local kept = {}
    for _, stop in ipairs(list) do
        pause()
        stop.camps, stop.gap = campsOf(stop.gesture, pos)
        if #stop.camps > 0 then
            kept[#kept + 1] = stop
            local back = ns.FollowUp(stop.gesture)
            if back and back.map == pos.map then ends[#ends + 1] = back end
        end
    end
    table.sort(kept, function(a, b)
        if a.gap ~= b.gap then return a.gap < b.gap end
        return a.quest < b.quest
    end)
    while #kept > ns.PLAN.quetes do table.remove(kept) end
    return kept
end

-- Longueur du meilleur tour qui respecte cet ordre : pour chaque quête, le camp qui arrange la suite.
-- `gap` : distances entre camps, par numéro (0 = toi) ; `home` : de chaque camp au rendu le plus proche.
local function tourLength(order, gap, home)
    local costs, ids = { 0 }, { 0 }
    for index = 1, #order do
        local camps, nextCosts = order[index].ids, {}
        for i = 1, #camps do
            local row, best = gap[camps[i]], HUGE
            for j = 1, #ids do
                local total = costs[j] + row[ids[j]]
                if total < best then best = total end
            end
            nextCosts[i] = best
        end
        costs, ids = nextCosts, camps
    end
    local best = HUGE
    for i = 1, #ids do best = math.min(best, costs[i] + home[ids[i]]) end
    return best
end

local function moved(order, from, to)
    local copy = {}
    for index, stop in ipairs(order) do copy[index] = stop end
    table.insert(copy, to, table.remove(copy, from))
    return copy
end

local function reversed(order, from, to)
    local copy = {}
    for index, stop in ipairs(order) do
        copy[index] = index >= from and index <= to and order[from + to - index] or stop
    end
    return copy
end

-- Le plus proche d'abord : l'ordre de départ.
local function nearestFirst(list, gap)
    local left, order, here = {}, {}, 0
    for index, stop in ipairs(list) do left[index] = stop end
    while #left > 0 do
        local pick, pickId, pickGap = nil, nil, HUGE
        for index, stop in ipairs(left) do
            for _, id in ipairs(stop.ids) do
                if gap[id][here] < pickGap then pick, pickId, pickGap = index, id, gap[id][here] end
            end
        end
        order[#order + 1] = table.remove(left, pick)
        here = pickId
    end
    return order
end

-- Déplacer une quête ou retourner un bout du tour, tant que ça raccourcit.
local function improve(order, gap, home, pause)
    local length = tourLength(order, gap, home)
    for _ = 1, ns.PLAN.passes do
        local before = length
        for from = 1, #order do
            pause()
            for to = 1, #order do
                if from ~= to then
                    local try = moved(order, from, to)
                    local cost = tourLength(try, gap, home)
                    if cost < length - 1e-6 then order, length = try, cost end
                    if from < to - 1 then
                        try = reversed(order, from, to)
                        cost = tourLength(try, gap, home)
                        if cost < length - 1e-6 then order, length = try, cost end
                    end
                end
            end
        end
        if length >= before - 1e-6 then break end
    end
    return order
end

-- Toutes les distances d'un coup : entre camps, depuis toi (0), et vers le rendu le plus proche.
local function distances(list, ends, pos, pause)
    local spots, gap, home, free = { [0] = pos }, {}, {}, {}
    for _, stop in ipairs(list) do
        stop.ids = {}
        for _, camp in ipairs(stop.camps) do
            spots[#spots + 1] = camp
            stop.ids[#stop.ids + 1] = #spots
        end
    end
    local walk = ns.RoadGraph.Walk
    for i = 0, #spots do gap[i] = {} end
    for i = 1, #spots do
        pause()
        local a, best = spots[i], #ends == 0 and 0 or HUGE
        for j = 0, i - 1 do
            pause()
            local d = walk(pos.map, a.x, a.y, spots[j].x, spots[j].y)
            gap[i][j], gap[j][i] = d, d
        end
        gap[i][i] = 0
        for _, back in ipairs(ends) do
            pause()
            best = math.min(best, walk(pos.map, a.x, a.y, back.x, back.y))
        end
        home[i], free[i] = best, 0
    end
    return gap, home, free
end

-- La vraie tournée avec cet ordre (false : au plus proche), en % de hauteur de carte à marcher.
local function realLength(hub, pos, rank, pause)
    local total, here = 0, pos
    for _, item in ipairs(ns.GestureTour(hub, pos, ns.PLAN.gestes, rank, pause)) do
        local point = item.point
        if point and point.map == here.map and point.x then
            pause()
            total = total + ns.RoadGraph.Walk(here.map, here.x, here.y, point.x, point.y)
            here = point
        end
    end
    return total
end

local function ranks(order)
    local rank = {}
    for index, stop in ipairs(order) do rank[stop.quest] = index end
    return rank
end

local plan = nil     -- le dernier ordre trouvé : { key, from, rank } ; sans rank, le plus proche suffit
local job = nil      -- le calcul en cours : { key }
local revision = 0   -- change avec l'ordre : la carte sait qu'elle doit redessiner la tournée

local function compute(hub, pos, key, previous, pause)
    local list, ends = stops(hub, pos)
    list = measureStops(list, ends, pos, pause)
    local rank
    if #list >= 2 then
        pause()
        local best = realLength(hub, pos, false, pause) * (1 - ns.PLAN.gain)
        if previous then
            local kept = realLength(hub, pos, previous, pause)
            if kept <= best then best, rank = kept * (1 - ns.PLAN.garde), previous end
        end
        -- Deux modèles : finir près d'un rendu, ou finir n'importe où (les rendus se font en passant).
        local gap, home, free = distances(list, ends, pos, pause)
        local nearest = nearestFirst(list, gap)
        for _, finish in ipairs({ home, free }) do
            local try = ranks(improve(nearest, gap, finish, pause))
            local length = realLength(hub, pos, try, pause)
            if length <= best then best, rank = length, try end
        end
    end
    return { key = key, from = { map = pos.map, x = pos.x, y = pos.y }, rank = rank }
end

-- Lance le calcul, par tranches quand le jeu donne un chronomètre ; un nouveau calcul remplace l'ancien.
local function start(hub, pos, key, previous)
    local clock = debugprofilestop
    local mine = { key = key }
    job = mine
    local began = clock and clock() or 0
    local function pause()
        if clock and clock() - began > ns.PLAN.tranche then coroutine.yield() end
    end
    local work = coroutine.create(function() return compute(hub, pos, key, previous, pause) end)
    local function step()
        if job ~= mine then return end
        began = clock and clock() or 0
        local ok, result = coroutine.resume(work)
        if ok and coroutine.status(work) ~= "dead" then
            C_Timer.After(0, step)
            return
        end
        job = nil
        if not ok then
            ns.Store.LogError("ordre de tournée", tostring(result))
            result = { key = key, from = pos }
        end
        plan, revision = result, revision + 1
    end
    step()
end

-- L'ordre des objectifs du hub depuis `pos` : rang par quête, ou nil quand aller au plus proche fait aussi
-- bien (ou qu'une quête chronométrée commande). Gardé tant que les quêtes à faire sont les mêmes et que tu
-- restes dans le coin : appelé chaque seconde, il ne calcule presque jamais. Pendant un calcul, l'ordre
-- d'avant sert encore : la flèche n'hésite pas.
function ns.PlanHub(hub, pos)
    if not hub or not hub.step or not pos then return nil end
    local list, _, key = stops(hub, pos)
    if not list or #list < 2 then return nil end
    local same = plan and plan.key == key
    local near = same and (ns.Gap(pos, plan.from.map, plan.from.x, plan.from.y) or HUGE) <= ns.PLAN.bouge
    if not near and not (job and job.key == key) then
        start(hub, pos, key, same and plan.rank or nil)
    end
    return plan and plan.rank
end

function ns.PlanRevision() return revision end

function ns.PlanReset() plan, job = nil, nil end
