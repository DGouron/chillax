-- La tournée sur la carte (l'idée de l'affichage de RestedXP, en plus sobre) : les prochains gestes du
-- guidage, numérotés dans l'ordre, sur la carte du monde et la minicarte, reliés par un trait sur la
-- carte du monde. Passe par HereBeDragons-Pins (ns.MapPins, fourni par Questie ou TomTom) : sans elle,
-- rien ne s'affiche et rien ne casse. La tournée ne se recalcule que si le hub, le geste ou sa cible
-- changent (pas à chaque seconde : c'est une simulation de plusieurs gestes).

local _, ns = ...
local REF = "ChillaxTournee"
-- Disque blanc du jeu (masque de portrait) : teinté par geste ; à défaut, un carré de couleur.
local DISC = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local WORLD_SIZE, MINI_SIZE = 24, 16

local worldPins, miniPins, lines = {}, {}, {}
local shown = { pins = {}, path = {} }
local lastHub, lastKey, lineLayer, hooked

local function color(name)
    local C = ns.C or {}
    return C[name] or { 1, 1, 1 }
end

function ns.GuideMapOn(who)
    return ns.FastSettings(who).carte ~= false
end

-- Les repères d'une tournée ------------------------------------------------------------------

-- Deux points de la même carte à moins de ns.GUIDE.fusion mètres font un seul repère.
local function close(a, b)
    local gap = ns.Gap(a, b.map, b.x, b.y)
    if not gap then return false end
    local size = ns.MapYards(a.map)
    if size then return gap / 100 * size.h <= ns.GUIDE.fusion end
    return gap <= ns.GUIDE.arrive
end

-- Un repère par lieu, dans l'ordre du premier geste qui y passe : { map, x, y, kind, entries } ;
-- entries = { number (rang dans la tournée), gesture, point }. `path` : les repères dans l'ordre de la
-- tournée, sans répéter deux fois de suite le même (le trait de la carte).
function ns.TourPins(tour)
    local pins, path = {}, {}
    for index, item in ipairs(tour or {}) do
        local point = item.point
        if point and point.map and point.x and point.y then
            local found
            for pinIndex, pin in ipairs(pins) do
                if pin.map == point.map and close(pin, point) then found = pinIndex break end
            end
            if not found then
                pins[#pins + 1] = { map = point.map, x = point.x, y = point.y, kind = item.gesture.kind, entries = {} }
                found = #pins
            end
            table.insert(pins[found].entries, { number = index, gesture = item.gesture, point = point })
            if path[#path] ~= found then path[#path + 1] = found end
        end
    end
    return pins, path
end

-- Les cadres des repères ---------------------------------------------------------------------

local function showTooltip(self)
    local data = self.data
    if not data or not GameTooltip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Chillax · tournée")
    for _, entry in ipairs(data.entries) do
        local look = ns.GESTURE_LOOK[entry.gesture.kind] or { entry.gesture.kind, "ink" }
        local tint = color(look[2])
        GameTooltip:AddLine(entry.number .. ". " .. look[1] .. " · " .. (entry.gesture.name or ""), tint[1], tint[2], tint[3])
        local where = ns.GestureWhere(entry.gesture, entry.point)
        if where then GameTooltip:AddLine("    " .. where, 0.75, 0.75, 0.78) end
    end
    GameTooltip:Show()
end

local function disc(texture)
    -- SetTexture répond false si le fichier manque : on garde alors une pastille carrée.
    if texture:SetTexture(DISC) == false then texture:SetColorTexture(1, 1, 1) end
end

local function pinFrame(pool, index, size)
    if pool[index] then return pool[index] end
    local pin = CreateFrame("Button", nil, UIParent)
    pin:SetSize(size, size)
    local ring = pin:CreateTexture(nil, "BACKGROUND")
    ring:SetAllPoints()
    disc(ring)
    ring:SetVertexColor(0.03, 0.03, 0.05, 0.98)
    local fill = pin:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT", 2.5, -2.5)
    fill:SetPoint("BOTTOMRIGHT", -2.5, 2.5)
    disc(fill)
    local label = pin:CreateFontString(nil, "OVERLAY")
    label:SetFontObject((ns.F and ns.F.small) or GameFontHighlightSmall)
    label:SetPoint("CENTER", 0, 0)
    label:SetTextColor(1, 1, 1)
    if label.SetShadowOffset then
        label:SetShadowOffset(1, -1)
        label:SetShadowColor(0, 0, 0, 1)
    end
    pin.fill, pin.label = fill, label
    pin:SetScript("OnEnter", showTooltip)
    pin:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    pin:Hide()
    pool[index] = pin
    return pin
end

-- Teinte du geste, numéro du premier passage (« 2+ » quand plusieurs gestes s'y font), et la suite
-- pâlit : le prochain geste se lit d'un coup d'œil.
local function dress(pin, data, rank)
    pin.data = data
    local look = ns.GESTURE_LOOK[data.kind] or { "", "gold" }
    local tint = color(look[2])
    pin.fill:SetVertexColor(tint[1], tint[2], tint[3], 1)
    pin.label:SetText(data.entries[1].number .. (#data.entries > 1 and "+" or ""))
    pin:SetAlpha(math.max(0.45, 1 - (rank - 1) * 0.1))
end

local function clearPins()
    ns.MapPins.RemoveAll(REF)
    ns.MapPins.RemoveAllWorld(REF)
    for _, pin in ipairs(worldPins) do pin:Hide() end
    for _, pin in ipairs(miniPins) do pin:Hide() end
end

-- Le trait de la carte du monde ----------------------------------------------------------------
-- Au-dessus des tuiles de carte et du brouillard de guerre (2015 sur Forever, comme Questie), et
-- relevé dynamiquement au-dessus de la carte continue d'OpenMap (PIN_FRAME_LEVEL_OPENMAP_STITCH + 80)
-- tout en restant sous nos repères numérotés (PIN_FRAME_LEVEL_AREA_POI / pastilles HBD).
local LINE_FRAME_LEVEL = 2015
local OPENMAP_ART_RANGE = 80
local DASH_PX, GAP_PX = 9, 6
local CHEVRON_STEP_PX, CHEVRON_MIN_LEG_PX = 78, 30
local CHEVRON_ARM_PX, CHEVRON_HALF_PX = 6, 4.2
local MAX_STROKES = 260
local PLAYER_COLOR = { 1.0, 0.85, 0.35 }
local lineBorders = {}
local lastMapId, lastW, lastH, lastScale, lastTriedLevel, lastPx, lastPy, linesDirty
local lastStats = { legs = 0, strokes = 0, chevrons = 0, playerLeg = false }

local function hideLines()
    for _, line in ipairs(lines) do line:Hide() end
    for _, border in ipairs(lineBorders) do border:Hide() end
end

local function emitStroke(layer, idx, x1, y1, x2, y2, thick, borderThick, r, g, b, alpha)
    if idx > MAX_STROKES then return idx end
    local border = lineBorders[idx]
    if not border then
        border = layer:CreateLine(nil, "OVERLAY", nil, -1)
        lineBorders[idx] = border
    end
    local line = lines[idx]
    if not line then
        line = layer:CreateLine(nil, "OVERLAY", nil, 0)
        lines[idx] = line
    end
    border:SetColorTexture(0, 0, 0, alpha * 0.6)
    border:SetThickness(borderThick)
    border:SetStartPoint("TOPLEFT", layer, x1, -y1)
    border:SetEndPoint("TOPLEFT", layer, x2, -y2)
    border:Show()
    line:SetColorTexture(r, g, b, alpha)
    line:SetThickness(thick)
    line:SetStartPoint("TOPLEFT", layer, x1, -y1)
    line:SetEndPoint("TOPLEFT", layer, x2, -y2)
    line:Show()
    return idx
end

local function canChangeLevel()
    return not (InCombatLockdown and InCombatLockdown())
end

local function targetLineLevel(map)
    local minFloor = LINE_FRAME_LEVEL
    local target = minFloor
    local fl = map and map.GetPinFrameLevelsManager and map:GetPinFrameLevelsManager()
    if fl and fl.GetValidFrameLevel then
        local okStitch, stitch = pcall(fl.GetValidFrameLevel, fl, "PIN_FRAME_LEVEL_OPENMAP_STITCH")
        if okStitch and type(stitch) == "number" and stitch > 0 then
            -- OpenMap réserve ART_RANGE = 80 niveaux au-dessus de PIN_FRAME_LEVEL_OPENMAP_STITCH.
            local overStitch = stitch + OPENMAP_ART_RANGE + 1
            if overStitch > minFloor then minFloor = overStitch end
        end
        target = minFloor
        local okPoi, poi = pcall(fl.GetValidFrameLevel, fl, "PIN_FRAME_LEVEL_AREA_POI")
        if okPoi and type(poi) == "number" and poi > 1 then
            local underPoi = poi - 1
            if underPoi > target then target = underPoi end
        end
    end
    -- Si les repères HBD affichés ont été relevés (ou bridés) autrement, on suit juste dessous
    -- sans jamais redescendre sous les tuiles d'OpenMap (minFloor).
    local minPin
    for _, pin in ipairs(worldPins) do
        if pin.IsShown and pin:IsShown() and pin.GetFrameLevel then
            local okLvl, lvl = pcall(pin.GetFrameLevel, pin)
            if okLvl and type(lvl) == "number" and lvl > 1 then
                local underPin = lvl - 1
                if not minPin or underPin < minPin then minPin = underPin end
            end
        end
    end
    if minPin and minPin >= minFloor then
        if target > minPin or (target == minFloor and minPin > minFloor) then
            target = minPin
        end
    end
    return target
end

local function ensureLineLayer(canvas)
    if lineLayer and (not lineLayer.GetParent or lineLayer:GetParent() == canvas) then
        return lineLayer
    end
    if lineLayer then
        if lineLayer.Hide then lineLayer:Hide() end
        if lineLayer.SetScript then lineLayer:SetScript("OnUpdate", nil) end
    end
    lineLayer = CreateFrame("Frame", nil, canvas)
    lines, lineBorders, lastTriedLevel = {}, {}, nil
    lineLayer:SetAllPoints(canvas)
    -- Un pilote OnUpdate sur le canvas ne tourne que quand la carte est ouverte : aucun coût fermé,
    -- et il redessine aussitôt après un changement de zone, de taille, de zoom ou de calque (OpenMap).
    if lineLayer.SetScript then
        lineLayer:SetScript("OnUpdate", function()
            local map = _G.WorldMapFrame
            if not map or not map:IsShown() or not map.GetCanvas or not map.GetMapID then return end
            local c = map:GetCanvas()
            if not c then return end
            local m = map:GetMapID()
            local w, h = c:GetWidth() or 0, c:GetHeight() or 0
            local s = (map.GetCanvasScale and map:GetCanvasScale()) or 1
            local levelChanged = false
            if canChangeLevel() and lineLayer.GetFrameLevel then
                local wanted = targetLineLevel(map)
                levelChanged = lineLayer:GetFrameLevel() ~= wanted and lastTriedLevel ~= wanted
            end
            local playerMoved = false
            if #shown.path > 0 and ns.PlayerSpot then
                local spot = ns.PlayerSpot()
                if spot and spot.map == m then
                    if not lastPx or not lastPy
                        or math.abs(spot.x - lastPx) > 0.5
                        or math.abs(spot.y - lastPy) > 0.5 then
                        playerMoved = true
                    end
                elseif lastPx or lastPy then
                    playerMoved = true
                end
            end
            if linesDirty or levelChanged or playerMoved or m ~= lastMapId or w ~= lastW or h ~= lastH or math.abs(s - (lastScale or 1)) > 0.05 then
                ns.Safe("carte tournée", ns.GuideMapLines)
            end
        end)
    end
    return lineLayer
end

-- Relie le joueur au 1er repère puis les repères dans l'ordre de la tournée (pointillés + chevrons
-- directionnels), en suivant le réseau routier ns.RoadGraph quand disponible.
-- Renvoie le nombre de tronçons tracés.
local function drawPolyline(layer, pts, width, height, scale, used, tint, alpha, chevronsCount)
    if #pts < 2 or used >= MAX_STROKES then return used, chevronsCount end
    local invScale = 1 / math.max(scale or 1, 0.1)
    local thick = 2.6 * invScale
    local borderThick = thick + 1.8 * invScale
    local dashLen = DASH_PX * invScale
    local gapLen = GAP_PX * invScale
    local period = dashLen + gapLen
    local chevronStep = CHEVRON_STEP_PX * invScale
    local chevronMin = CHEVRON_MIN_LEG_PX * invScale
    local arm = CHEVRON_ARM_PX * invScale
    local half = CHEVRON_HALF_PX * invScale
    -- Longueur totale de la polyligne en pixels canvas pour centrer les chevrons courts.
    local totalLen = 0
    for i = 1, #pts - 1 do
        local dx = (pts[i + 1].x - pts[i].x) / 100 * width
        local dy = (pts[i + 1].y - pts[i].y) / 100 * height
        totalLen = totalLen + math.sqrt(dx * dx + dy * dy)
    end
    local nextChevron = totalLen >= chevronMin and math.min(totalLen * 0.5, chevronStep * 0.6) or nil
    local distSoFar = 0
    for i = 1, #pts - 1 do
        local x1, y1 = pts[i].x / 100 * width, pts[i].y / 100 * height
        local x2, y2 = pts[i + 1].x / 100 * width, pts[i + 1].y / 100 * height
        local dx, dy = x2 - x1, y2 - y1
        local segLen = math.sqrt(dx * dx + dy * dy)
        if segLen > 0.5 then
            local ux, uy = dx / segLen, dy / segLen
            local pos = 0
            while pos < segLen and used < MAX_STROKES do
                local phase = (distSoFar + pos) % period
                if phase < dashLen then
                    local step = math.min(dashLen - phase, segLen - pos)
                    if step > 0.6 then
                        used = used + 1
                        emitStroke(layer, used,
                            x1 + ux * pos, y1 + uy * pos,
                            x1 + ux * (pos + step), y1 + uy * (pos + step),
                            thick, borderThick, tint[1], tint[2], tint[3], alpha)
                    end
                    pos = pos + step + gapLen
                else
                    pos = pos + (period - phase)
                end
            end
            while nextChevron and nextChevron <= distSoFar + segLen and used + 2 <= MAX_STROKES do
                local along = nextChevron - distSoFar
                if along >= arm * 0.5 and along <= segLen - arm * 0.5 then
                    local cx, cy = x1 + ux * along, y1 + uy * along
                    local nx, ny = -uy, ux
                    local lx, ly = cx - ux * arm + nx * half, cy - uy * arm + ny * half
                    local rx, ry = cx - ux * arm - nx * half, cy - uy * arm - ny * half
                    used = used + 1
                    emitStroke(layer, used, lx, ly, cx, cy, thick, borderThick, tint[1], tint[2], tint[3], math.min(1, alpha + 0.1))
                    used = used + 1
                    emitStroke(layer, used, rx, ry, cx, cy, thick, borderThick, tint[1], tint[2], tint[3], math.min(1, alpha + 0.1))
                    chevronsCount = chevronsCount + 1
                end
                nextChevron = nextChevron + chevronStep
            end
            distSoFar = distSoFar + segLen
        end
    end
    return used, chevronsCount
end

local function routePoints(mapID, from, to)
    if ns.RoadGraph and ns.RoadGraph.FindPath then
        return ns.RoadGraph.FindPath(mapID, from.x, from.y, to.x, to.y)
    end
    return { { x = from.x, y = from.y }, { x = to.x, y = to.y } }
end

local function drawLines()
    linesDirty = false
    hideLines()
    lastStats = { legs = 0, strokes = 0, chevrons = 0, playerLeg = false }
    local map = _G.WorldMapFrame
    if not map or not map:IsShown() or not map.GetCanvas or not map.GetMapID then return 0 end
    local canvas = map:GetCanvas()
    local mapID = map:GetMapID()
    local width, height = canvas and canvas:GetWidth(), canvas and canvas:GetHeight()
    if not width or width == 0 or not height or height == 0 then return 0 end
    local layer = ensureLineLayer(canvas)
    layer:ClearAllPoints()
    layer:SetAllPoints(canvas)
    if layer.SetFrameStrata and canvas.GetFrameStrata then
        local strata = canvas:GetFrameStrata()
        if strata then layer:SetFrameStrata(strata) end
    end
    if layer.SetFrameLevel and canChangeLevel() then
        local wanted = targetLineLevel(map)
        lastTriedLevel = wanted
        if not layer.GetFrameLevel or layer:GetFrameLevel() ~= wanted then
            pcall(layer.SetFrameLevel, layer, wanted)
        end
    end
    if layer.Show then layer:Show() end
    local scale = map.GetCanvasScale and map:GetCanvasScale() or 1
    lastMapId, lastW, lastH, lastScale = mapID, width, height, scale
    local used, chevrons, legs, playerLeg = 0, 0, 0, false
    -- Tronçon prioritaire : position du joueur -> repère 1 (or vif, masqué si déjà sur place).
    local spot = ns.PlayerSpot and ns.PlayerSpot()
    if spot and spot.map == mapID then
        lastPx, lastPy = spot.x, spot.y
        local first = #shown.path >= 1 and shown.pins[shown.path[1]]
        if first and first.map == mapID then
            local gap = ns.Gap and ns.Gap(spot, first.map, first.x, first.y)
            local arrive = (ns.GUIDE and ns.GUIDE.arrive) or 1.5
            if not gap or gap > arrive then
                local pts = routePoints(mapID, spot, first)
                used, chevrons = drawPolyline(layer, pts, width, height, scale, used, PLAYER_COLOR, 0.95, chevrons)
                legs = legs + 1
                playerLeg = true
            end
        end
    else
        lastPx, lastPy = nil, nil
    end
    -- Tournée numérotée : 1 -> 2 -> 3...
    for step = 1, #shown.path - 1 do
        local from, to = shown.pins[shown.path[step]], shown.pins[shown.path[step + 1]]
        if from and to and from.map == mapID and to.map == mapID then
            local tint = color((ns.GESTURE_LOOK[to.kind] or { "", "gold" })[2])
            local alpha = math.max(0.55, 0.90 - (step - 1) * 0.07)
            local pts = routePoints(mapID, from, to)
            used, chevrons = drawPolyline(layer, pts, width, height, scale, used, tint, alpha, chevrons)
            legs = legs + 1
        end
    end
    lastStats = { legs = legs, strokes = used, chevrons = chevrons, playerLeg = playerLeg }
    return legs
end
ns.GuideMapLines = drawLines

function ns.GuideMapStats()
    return lastStats
end

local function hookMap()
    local map = _G.WorldMapFrame
    if hooked or not map then return end
    hooked = true
    local function markDirty()
        linesDirty, lastTriedLevel = true, nil
        ns.Safe("carte tournée", drawLines)
    end
    if map.HookScript then
        map:HookScript("OnShow", markDirty)
        map:HookScript("OnHide", hideLines)
    end
    if hooksecurefunc then
        if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", markDirty) end
        if map.SetMapID then hooksecurefunc(map, "SetMapID", markDirty) end
        if map.RefreshAllData then hooksecurefunc(map, "RefreshAllData", markDirty) end
        if map.OnCanvasScaleChanged then hooksecurefunc(map, "OnCanvasScaleChanged", markDirty) end
        if map.ScrollContainer and map.ScrollContainer.OnCanvasSizeChanged then
            hooksecurefunc(map.ScrollContainer, "OnCanvasSizeChanged", markDirty)
        end
    end
end

-- Synchronisation ----------------------------------------------------------------------------

-- Appelé par le cadre de guidage. `key` résume le geste et sa cible : même hub et même clé, rien ne
-- bouge. Sans hub, réglage coupé ou sans HereBeDragons : la carte se vide. Renvoie le nombre de repères.
function ns.GuideMapSync(hub, pos, key)
    if not hub or not ns.GuideMapOn() or not ns.MapPins.GetLib() then
        if lastHub or #shown.pins > 0 then
            clearPins()
            hideLines()
        end
        lastHub, lastKey, shown = nil, nil, { pins = {}, path = {} }
        return 0
    end
    if hub == lastHub and key == lastKey then return #shown.pins end
    lastHub, lastKey = hub, key
    hookMap()
    local pins, path = ns.TourPins(ns.GestureTour(hub, pos, ns.GUIDE.carte))
    clearPins()
    for rank, data in ipairs(pins) do
        local pin = pinFrame(worldPins, rank, WORLD_SIZE)
        dress(pin, data, rank)
        ns.MapPins.AddWorldMapIcon(REF, pin, data.map, data.x / 100, data.y / 100)
        if rank <= ns.GUIDE.mini then
            local mini = pinFrame(miniPins, rank, MINI_SIZE)
            dress(mini, data, rank)
            ns.MapPins.AddMinimapIcon(REF, mini, data.map, data.x / 100, data.y / 100, false, rank == 1)
        end
    end
    shown = { pins = pins, path = path }
    drawLines()
    return #pins
end

function ns.GuideMapLayer()
    return lineLayer
end

-- Pour les tests : les repères posés, { map, x, y, label }.
function ns.GuideMapShown()
    local list = {}
    for rank, data in ipairs(shown.pins) do
        local pin = worldPins[rank]
        list[#list + 1] = { map = data.map, x = data.x, y = data.y, label = pin and pin.label:GetText() }
    end
    return list
end
