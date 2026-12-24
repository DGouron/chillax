-- Le trait de la tournée sur la minicarte : de toi au prochain geste (doré), puis vers les gestes suivants.
-- Même forme que sur la carte du monde (UI/RouteLine.lua), mais centrée sur toi : tout est compté en mètres,
-- puis ramené au rayon de vue de la minicarte, avec les mêmes calculs que HereBeDragons pour ses repères
-- (le trait et les pastilles tombent au même endroit). Le trait s'arrête au bord de la minicarte et laisse
-- libre la flèche du joueur, au centre.

local _, ns = ...
local MinimapLine = {}
ns.MinimapLine = MinimapLine

-- bord    : part du rayon où le trait s'arrête ; centre : pixels laissés libres autour de ta flèche ;
-- epais   : épaisseur, en part de celle de la carte du monde ; virage : rayon d'arrondi, en mètres (petit : la
--           route dessinée est juste dessous) ; ecart : mètres hors du trait avant de chercher un nouveau chemin ;
-- cadence : secondes entre deux dessins ; chemin : secondes au moins entre deux recherches de chemin.
MinimapLine.LOOK = { bord = 0.94, centre = 9, epais = 0.6, virage = 25, ecart = 25, cadence = 0.03, chemin = 1 }
local LOOK = MinimapLine.LOOK
local PLAYER_COLOR = { 1.0, 0.82, 0.30 }

-- Diamètre vu par la minicarte à chaque zoom, en mètres, pour un jeu sans C_Minimap.GetViewRadius.
local OUTDOOR = { [0] = 466.67, 400, 333.33, 266.67, 200, 133.33 }
local INDOOR = { [0] = 300, 240, 180, 120, 80, 50 }

local layer
local pools = {}                      -- [1] = trait en cours, [2] = la suite
local tour = { pins = {}, path = {} }
local active, activePiece             -- courbe de toi au premier repère, en mètres ; nil : rien à tracer
local legs, legsMap = {}, nil         -- la suite, pour la carte legsMap : { curve, tint }
local drawAcc, routeAcc = 0, 0
local last = {}

local function viewRadius()
    if C_Minimap and C_Minimap.GetViewRadius then
        local radius = C_Minimap.GetViewRadius()
        if ns.IsSecret(radius) then return nil end
        if radius and radius > 0 then return radius end
    end
    local zoom = Minimap.GetZoom and Minimap:GetZoom() or 0
    local outside = not GetCVar or tonumber(GetCVar("minimapZoom")) == zoom
    return ((outside and OUTDOOR or INDOOR)[zoom] or OUTDOOR[0]) / 2
end

-- L'angle de la minicarte : 0 quand elle garde le nord en haut, nil si le jeu cache l'orientation.
local function rotation()
    if not GetCVar or GetCVar("rotateMinimap") ~= "1" then return 0 end
    local facing = GetPlayerFacing and GetPlayerFacing()
    if ns.IsSecret(facing) then return nil end
    return facing
end

-- Les parts (0-1) du segment a-b à moins de `radius` du centre, ou nil s'il passe au large.
local function insideCircle(ax, ay, bx, by, radius)
    local dx, dy = bx - ax, by - ay
    local a, b, c = dx * dx + dy * dy, ax * dx + ay * dy, ax * ax + ay * ay - radius * radius
    if a < 1e-9 then
        if c > 0 then return nil end
        return 0, 1
    end
    local delta = b * b - a * c
    if delta <= 0 then return nil end
    local root = math.sqrt(delta)
    local from, to = math.max(0, (-b - root) / a), math.min(1, (-b + root) / a)
    if from >= to then return nil end
    return from, to
end

local function insideSquare(ax, ay, bx, by, half)
    local from, to = 0, 1
    for axis = 1, 2 do
        local start, delta = axis == 1 and ax or ay, axis == 1 and bx - ax or by - ay
        if math.abs(delta) < 1e-9 then
            if math.abs(start) > half then return nil end
        else
            local t1, t2 = (-half - start) / delta, (half - start) / delta
            from, to = math.max(from, math.min(t1, t2)), math.min(to, math.max(t1, t2))
        end
    end
    if from >= to then return nil end
    return from, to
end

-- Ce qui se voit d'une suite de points { x, y } comptés depuis le centre : des morceaux continus, coupés au
-- bord (rond, ou carré avec certaines interfaces) et autour de la flèche du joueur.
function MinimapLine.Clip(points, radius, hole, square)
    local runs, run = {}, nil
    local function add(ax, ay, bx, by, from, to)
        if to - from < 1e-6 then return end
        if not run or from > 0 then
            run = { { x = ax + (bx - ax) * from, y = ay + (by - ay) * from } }
            runs[#runs + 1] = run
        end
        run[#run + 1] = { x = ax + (bx - ax) * to, y = ay + (by - ay) * to }
        if to < 1 then run = nil end
    end
    for index = 1, #points - 1 do
        local a, b = points[index], points[index + 1]
        local from, to = (square and insideSquare or insideCircle)(a.x, a.y, b.x, b.y, radius)
        if not from then
            run = nil
        else
            local holeFrom, holeTo = insideCircle(a.x, a.y, b.x, b.y, hole)
            if not holeFrom then
                add(a.x, a.y, b.x, b.y, from, to)
            else
                add(a.x, a.y, b.x, b.y, from, math.min(to, holeFrom))
                run = nil
                add(a.x, a.y, b.x, b.y, math.max(from, holeTo), to)
            end
        end
    end
    return runs
end

local function curveBetween(map, size, from, to)
    local points = ns.RoadGraph.FindPath(map, from.x, from.y, to.x, to.y)
    return ns.RouteLine.Curve(points, size.w, size.h, LOOK.virage)
end

local function route(spot, size)
    active, routeAcc = nil, 0
    local first = tour.pins[tour.path[1]]
    if not first or first.map ~= spot.map then return end
    local gap = ns.Gap(spot, first.map, first.x, first.y)
    if not gap or gap <= ns.GUIDE.arrive then return end
    local curve = curveBetween(spot.map, size, spot, first)
    if #curve > 1 then active, activePiece = curve, 1 end
end

-- La suite : autant de tronçons que de pastilles sur la minicarte, teintés du geste, de plus en plus sombres.
local function plotLegs(map, size)
    legs, legsMap = {}, map
    for step = 1, math.min(#tour.path, ns.GUIDE.mini) - 1 do
        local from, to = tour.pins[tour.path[step]], tour.pins[tour.path[step + 1]]
        if from.map == map and to.map == map then
            local tint = (ns.C or {})[(ns.GESTURE_LOOK[to.kind] or { "", "gold" })[2]] or { 1, 1, 1 }
            local fade = math.max(0.5, 0.92 - (step - 1) * 0.08)
            legs[#legs + 1] = { curve = curveBetween(map, size, from, to),
                tint = { tint[1] * fade, tint[2] * fade, tint[3] * fade } }
        end
    end
end

-- Dessine une courbe (mètres) vue depuis le joueur. `head` : on part du joueur, puis du morceau suivant.
local function draw(pool, curve, head, view, width, tint)
    local points = {}
    local function add(point)
        local dx, dy = (point.x - view.x) * view.scaleX, (point.y - view.y) * view.scaleY
        points[#points + 1] = { x = dx * view.cos - dy * view.sin, y = dx * view.sin + dy * view.cos }
    end
    if head then add(view) end
    for index = head and head + 1 or 1, #curve do add(curve[index]) end
    for _, run in ipairs(MinimapLine.Clip(points, view.radius, LOOK.centre, view.square)) do
        for _, point in ipairs(run) do point.x, point.y = point.x + view.half, point.y + view.halfY end
        ns.RouteLine.Draw(pool, layer, run, width, LOOK.epais, tint)
    end
end

local function hide()
    for _, pool in ipairs(pools) do ns.RouteLine.Clear(pool) end
    last.x = nil
end

local function refresh()
    local spot = #tour.path > 0 and ns.PlayerSpot()
    local size = spot and ns.MapYards(spot.map)
    local radius, angle = viewRadius(), rotation()
    if not size or not radius or not angle then return hide() end
    local x, y = spot.x / 100 * size.w, spot.y / 100 * size.h
    local width, height = Minimap:GetWidth(), Minimap:GetHeight()
    if not last.astray and last.x == x and last.y == y and last.map == spot.map and last.radius == radius and last.angle == angle
        and last.width == width and last.height == height then return end
    if legsMap ~= spot.map then plotLegs(spot.map, size) end
    -- Tu suis le trait : sa tête avance. Tu l'as quitté, ou il n'y en a pas : nouveau chemin, une fois par seconde.
    last.astray = false
    if last.map ~= spot.map then
        route(spot, size)
    elseif active then
        local first = tour.pins[tour.path[1]]
        local gap = ns.Gap(spot, first.map, first.x, first.y)
        local piece, _, off = ns.RouteLine.Locate(active, x, y, activePiece)
        if not gap or gap <= ns.GUIDE.arrive then
            active = nil
        elseif piece and off <= LOOK.ecart then
            activePiece = piece
        elseif routeAcc >= LOOK.chemin then
            route(spot, size)
        else
            last.astray = true   -- même si tu t'arrêtes ici : le chemin sera cherché au prochain passage
        end
    elseif routeAcc >= LOOK.chemin then
        route(spot, size)
    end
    last.x, last.y, last.map, last.radius, last.angle = x, y, spot.map, radius, angle
    last.width, last.height = width, height
    local view = { x = x, y = y, cos = math.cos(angle), sin = math.sin(angle), half = width / 2, halfY = height / 2,
        scaleX = width / 2 / radius, scaleY = height / 2 / radius, radius = math.min(width, height) / 2 * LOOK.bord,
        square = GetMinimapShape and GetMinimapShape() == "SQUARE" }
    local before = { pools[1].used, pools[2].used }
    pools[1].used, pools[2].used = 0, 0
    for _, leg in ipairs(legs) do draw(pools[2], leg.curve, nil, view, ns.RouteLine.LOOK.fin, leg.tint) end
    if active then draw(pools[1], active, activePiece, view, ns.RouteLine.LOOK.epais, PLAYER_COLOR) end
    -- Les morceaux du dessin précédent en trop : cachés.
    for index, pool in ipairs(pools) do
        local used = pool.used
        pool.used = math.max(before[index], used)
        ns.RouteLine.Clear(pool, used + 1)
    end
end

local function ensureLayer()
    if layer then return end
    layer = CreateFrame("Frame", nil, Minimap)
    layer:SetAllPoints(Minimap)
    layer:SetFrameLevel(Minimap:GetFrameLevel() + 1)
    pools = { ns.RouteLine.Pool(), ns.RouteLine.Pool() }
    layer:SetScript("OnUpdate", function(_, elapsed)
        drawAcc, routeAcc = drawAcc + elapsed, routeAcc + elapsed
        if drawAcc < LOOK.cadence then return end
        drawAcc = 0
        ns.Safe("trait minicarte", refresh)
    end)
end

-- Une pastille de la tournée passe au-dessus du trait.
function MinimapLine.Raise(pin)
    pin:SetFrameLevel(Minimap:GetFrameLevel() + 3)
end

-- Nouvelle tournée (celle de ns.TourPins), ou nil pour tout retirer.
function MinimapLine.Set(pins, path)
    tour = { pins = pins or {}, path = path or {} }
    active, legs, legsMap, last = nil, {}, nil, {}
    if #tour.path == 0 then
        hide()
        if layer then layer:Hide() end
        return
    end
    ensureLayer()
    layer:Show()
    ns.Safe("trait minicarte", refresh)
end

-- Pour les tests.
function MinimapLine.Layer() return layer end
function MinimapLine.Stats()
    return { active = pools[1] and pools[1].used or 0, next = pools[2] and pools[2].used or 0 }
end
function MinimapLine.Pieces(which) return pools[which] and pools[which].lines or {} end
