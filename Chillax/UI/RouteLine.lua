-- Le trait de la tournée : une courbe continue plutôt que des tirets à angles vifs.
--   forme     : les virages de la route sont arrondis (arcs de Bézier), les lignes droites restent droites ;
--   hiérarchie: le tronçon vers le prochain geste est épais et doré, les suivants fins, teintés, de plus en plus sombres ;
--   mouvement : la tête du trait suit le joueur sans rien recalculer, et des éclats coulent vers le but.
-- Ici, seulement la forme et le dessin, en unités du canvas ; UI/GuideMap.lua décide quoi tracer et quand.

local _, ns = ...
local RouteLine = {}
ns.RouteLine = RouteLine

local MEDIA = "Interface\\AddOns\\Chillax\\Media\\"
-- virage  : rayon d'arrondi, en part de la largeur de la carte ; pas : un morceau d'arc tous les tant de radians ;
-- ecart   : le joueur à moins de ça du trait (part de la largeur) est dessus ;
-- vitesse : unités par seconde des éclats ; espace : entre deux éclats ; fondu : apparition et disparition.
RouteLine.LOOK = { virage = 0.045, pas = 0.2, ecart = 0.006, vitesse = 42, espace = 64, eclats = 14, fondu = 22,
    epais = 5.2, fin = 3.2, bord = 2.6 }
local LOOK = RouteLine.LOOK

-- Points d'une route (0-100) -> courbe { x, y, at } en unités du canvas ; `at` = longueur depuis le départ.
-- `bend` : rayon d'arrondi des virages, si ce n'est pas celui de la carte du monde.
function RouteLine.Curve(points, width, height, bend)
    local raw, curve = {}, {}
    for index, point in ipairs(points) do raw[index] = { x = point.x / 100 * width, y = point.y / 100 * height } end
    local function add(x, y)
        local previous = curve[#curve]
        local step = previous and math.sqrt((x - previous.x) ^ 2 + (y - previous.y) ^ 2) or 0
        if previous and step < 0.5 then return end
        curve[#curve + 1] = { x = x, y = y, at = previous and previous.at + step or 0 }
    end
    if raw[1] then add(raw[1].x, raw[1].y) end
    for index = 2, #raw - 1 do
        local before, corner, after = raw[index - 1], raw[index], raw[index + 1]
        local ax, ay, bx, by = before.x - corner.x, before.y - corner.y, after.x - corner.x, after.y - corner.y
        local la, lb = math.sqrt(ax * ax + ay * ay), math.sqrt(bx * bx + by * by)
        if la > 0.01 and lb > 0.01 then
            -- La moitié de chaque côté au plus : deux virages voisins se rejoignent sans cassure.
            local radius = math.min(bend or LOOK.virage * width, la / 2, lb / 2)
            local cosine = math.max(-1, math.min(1, -(ax * bx + ay * by) / (la * lb)))
            local pieces = math.max(1, math.min(10, math.ceil(math.acos(cosine) / LOOK.pas)))
            local x1, y1 = corner.x + ax / la * radius, corner.y + ay / la * radius
            local x2, y2 = corner.x + bx / lb * radius, corner.y + by / lb * radius
            for piece = 0, pieces do
                local t = piece / pieces
                local u = 1 - t
                add(u * u * x1 + 2 * u * t * corner.x + t * t * x2, u * u * y1 + 2 * u * t * corner.y + t * t * y2)
            end
        end
    end
    local final = raw[#raw]
    if final and #raw > 1 then add(final.x, final.y) end
    return curve
end

-- Où est (x, y) sur la courbe, en cherchant à partir du morceau `from` : morceau, longueur `at`, écart au trait.
function RouteLine.Locate(curve, x, y, from)
    local best, bestAt, bestGap
    for index = from or 1, #curve - 1 do
        local a, b = curve[index], curve[index + 1]
        local ex, ey = b.x - a.x, b.y - a.y
        local t = math.max(0, math.min(1, ((x - a.x) * ex + (y - a.y) * ey) / math.max(ex * ex + ey * ey, 1e-6)))
        local gap = math.sqrt((a.x + ex * t - x) ^ 2 + (a.y + ey * t - y) ^ 2)
        if not bestGap or gap < bestGap then best, bestAt, bestGap = index, a.at + (b.at - a.at) * t, gap end
    end
    return best, bestAt, bestGap
end

-- Le point à la longueur `at` ; `index` : morceau d'où partir vers l'arrière (les éclats se lisent de la fin au début).
local function pointAt(curve, at, index)
    index = index or #curve - 1
    while index > 1 and curve[index].at > at do index = index - 1 end
    local a, b = curve[index], curve[index + 1]
    local t = (at - a.at) / math.max(b.at - a.at, 1e-6)
    return a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, index
end

local function paint(texture, file, r, g, b, a)
    -- SetTexture répond false si le fichier manque (jeu pas relancé depuis la mise à jour) : aplat de couleur.
    if not texture.chillaxReady then
        texture.chillaxReady = true
        if texture:SetTexture(MEDIA .. file) == false then texture:SetColorTexture(1, 1, 1) end
    end
    texture:SetVertexColor(r, g, b, a)
end

-- Un groupe de morceaux réutilisés d'un dessin à l'autre : { lines, borders, used }.
function RouteLine.Pool() return { lines = {}, borders = {}, used = 0 } end

function RouteLine.Clear(pool, from)
    for index = from or 1, pool.used do
        pool.lines[index]:Hide()
        pool.borders[index]:Hide()
    end
    pool.used = math.min(pool.used, (from or 1) - 1)
end

function RouteLine.Thickness(pool, scale)
    for index = 1, pool.used do
        local line = pool.lines[index]
        line:SetThickness(line.chillaxWidth * scale)
        pool.borders[index]:SetThickness((line.chillaxWidth + LOOK.bord) * scale)
    end
end

local function place(texture, layer, a, b)
    texture:SetStartPoint("TOPLEFT", layer, a.x, -a.y)
    texture:SetEndPoint("TOPLEFT", layer, b.x, -b.y)
end

-- Ajoute une courbe au groupe. `width` = épaisseur à l'écran ; `scale` = unités de canvas par unité d'écran.
-- Traits opaques : deux morceaux qui se touchent ne laissent pas de point plus sombre à la jointure.
function RouteLine.Draw(pool, layer, curve, width, scale, tint)
    for index = 1, #curve - 1 do
        local slot = pool.used + 1
        local line, border = pool.lines[slot], pool.borders[slot]
        if not line then
            border = layer:CreateLine(nil, "OVERLAY", nil, -1)
            line = layer:CreateLine(nil, "OVERLAY", nil, 0)
            pool.lines[slot], pool.borders[slot] = line, border
        end
        pool.used = slot
        line.chillaxWidth = width
        paint(border, "trait", 0.04, 0.03, 0.02, 0.85)
        paint(line, "trait", tint[1], tint[2], tint[3], 1)
        border:SetThickness((width + LOOK.bord) * scale)
        line:SetThickness(width * scale)
        place(border, layer, curve[index], curve[index + 1])
        place(line, layer, curve[index], curve[index + 1])
        border:Show()
        line:Show()
    end
end

-- La tête du trait suit le joueur : on cache ce qui est derrière et on raccourcit le morceau en cours. Rend la
-- longueur déjà parcourue et le morceau, ou nil si le joueur a quitté le trait (il faut alors un nouveau chemin).
function RouteLine.Follow(pool, layer, curve, x, y, width, from)
    local piece, at, gap = RouteLine.Locate(curve, x, y, from)
    if not piece or gap > LOOK.ecart * width then return nil end
    for index = from or 1, piece - 1 do
        pool.lines[index]:Hide()
        pool.borders[index]:Hide()
    end
    local head = { x = x, y = y }
    place(pool.borders[piece], layer, head, curve[piece + 1])
    place(pool.lines[piece], layer, head, curve[piece + 1])
    return at, piece
end

-- Les éclats : `state` = { dots, clock }. Comptés depuis l'arrivée, ils ne sautent pas quand la tête avance.
function RouteLine.Flow(state, layer, curve, head, elapsed, scale)
    local total = curve and #curve > 1 and curve[#curve].at or 0
    state.dots = state.dots or {}
    local left = total - (head or 0)
    local space = math.max(LOOK.espace, left / LOOK.eclats)
    state.clock = ((state.clock or 0) + LOOK.vitesse * elapsed) % space
    local shown, index = 0, nil
    if left > LOOK.fondu then
        local at = total - space + state.clock
        while at > head and shown < LOOK.eclats do
            shown = shown + 1
            local dot = state.dots[shown]
            if not dot then
                dot = layer:CreateTexture(nil, "OVERLAY", nil, 1)
                dot:SetBlendMode("ADD")
                state.dots[shown] = dot
            end
            local x, y
            x, y, index = pointAt(curve, at, index)
            local size = LOOK.epais * 2.2 * scale
            paint(dot, "eclat", 1, 0.97, 0.82, math.min(1, (at - head) / LOOK.fondu, (total - at) / LOOK.fondu))
            dot:SetSize(size, size)
            dot:SetPoint("CENTER", layer, "TOPLEFT", x, -y)
            dot:Show()
            at = at - space
        end
    end
    for slot = shown + 1, state.shown or 0 do state.dots[slot]:Hide() end
    state.shown = shown
    return shown
end
