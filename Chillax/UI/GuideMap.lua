-- La tournée sur la carte (l'idée de l'affichage de RestedXP, en plus sobre) : les prochains gestes du
-- guidage, numérotés dans l'ordre, sur la carte du monde et la minicarte, reliés par un trait (celui de la
-- minicarte est dans UI/MinimapLine.lua). Passe par HereBeDragons-Pins (ns.MapPins, fourni par Questie ou
-- TomTom) : sans elle,
-- rien ne s'affiche et rien ne casse. La tournée ne se recalcule que si le hub, le geste ou sa cible
-- changent (pas à chaque seconde : c'est une simulation de plusieurs gestes).

local _, ns = ...
local REF = "ChillaxTournee"
-- Disque blanc du jeu (masque de portrait) : teinté par geste ; à défaut, un carré de couleur.
local DISC = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local WORLD_SIZE, MINI_SIZE = 24, 16

local worldPins, miniPins = {}, {}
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
-- Le trait en cours (toi -> repère 1) se dessine à part de la suite : quand tu quittes la route, lui seul
-- est refait. La forme et le dessin sont dans UI/RouteLine.lua.
local FOLLOW_SEC, CHECK_SEC, REROUTE_SEC = 0.05, 0.12, 0.4
local ZOOM_STEP = 0.04
local PLAYER_COLOR = { 1.0, 0.82, 0.30 }
local activePool, nextPool, flow = ns.RouteLine.Pool(), ns.RouteLine.Pool(), {}
local activeCurve, activeHead, activePiece, activeX, activeY
local lastMapId, lastW, lastH, lastScale, lastTriedLevel, hadPlayer
local linesDirty, followAcc, checkAcc, rerouteAcc = false, 0, 0, 0
local lastStats = { legs = 0, strokes = 0, playerLeg = false }

local function hideActive()
    ns.RouteLine.Clear(activePool)
    ns.RouteLine.Flow(flow, lineLayer, nil, 0, 0, 1)
    activeCurve = nil
end

local function hideLines()
    hideActive()
    ns.RouteLine.Clear(nextPool)
    lastStats = { legs = 0, strokes = 0, playerLeg = false }
end

-- Unités de canvas pour une unité d'écran : le trait garde son épaisseur à tous les zooms.
local function inkScale(scale)
    return math.max(0.4, math.min(1.6, 1 / math.max(scale or 1, 0.1)))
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

local function routePoints(mapID, from, to)
    return ns.RoadGraph.FindPath(mapID, from.x, from.y, to.x, to.y)
end

-- Le trait doré : de toi au premier repère, par la route. Rien si tu y es déjà ou sur une autre carte.
local function drawActive(layer, mapID, spot, width, height, scale)
    ns.RouteLine.Clear(activePool)
    activeCurve, rerouteAcc = nil, 0
    local first = shown.path[1] and shown.pins[shown.path[1]]
    if spot and spot.map == mapID and first and first.map == mapID then
        local gap = ns.Gap(spot, first.map, first.x, first.y)
        if gap and gap > ns.GUIDE.arrive then
            local curve = ns.RouteLine.Curve(routePoints(mapID, spot, first), width, height)
            if #curve > 1 then
                activeCurve, activeHead, activePiece, activeX, activeY = curve, 0, 1, spot.x, spot.y
                ns.RouteLine.Draw(activePool, layer, curve, ns.RouteLine.LOOK.epais, inkScale(scale), PLAYER_COLOR)
            end
        end
    end
    if not activeCurve then ns.RouteLine.Flow(flow, layer, nil, 0, 0, 1) end
end

-- La suite de la tournée, repère après repère : plus fine, teintée du geste, de plus en plus sombre.
local function drawNext(layer, mapID, width, height, scale)
    ns.RouteLine.Clear(nextPool)
    local legs = 0
    for step = 1, #shown.path - 1 do
        local from, to = shown.pins[shown.path[step]], shown.pins[shown.path[step + 1]]
        if from.map == mapID and to.map == mapID then
            local tint = color((ns.GESTURE_LOOK[to.kind] or { "", "gold" })[2])
            local fade = math.max(0.5, 0.92 - (step - 1) * 0.08)
            legs = legs + 1
            ns.RouteLine.Draw(nextPool, layer, ns.RouteLine.Curve(routePoints(mapID, from, to), width, height),
                ns.RouteLine.LOOK.fin, inkScale(scale), { tint[1] * fade, tint[2] * fade, tint[3] * fade })
        end
    end
    return legs
end

local function updateStats(legs)
    lastStats = { legs = legs + (activeCurve and 1 or 0), next = legs, strokes = activePool.used + nextPool.used,
        playerLeg = activeCurve ~= nil }
end

-- Le joueur a bougé : la tête du trait suit. Il a quitté la route : nouveau chemin, au plus deux fois par seconde.
local function follow(layer, mapID, width, height, scale)
    local spot = ns.PlayerSpot()
    if not spot or spot.map ~= mapID then
        if activeCurve then hideActive() updateStats(lastStats.next or 0) end
        hadPlayer = false
        return
    end
    if hadPlayer and spot.x == activeX and spot.y == activeY then return end
    if activeCurve then
        local at, piece = ns.RouteLine.Follow(activePool, layer, activeCurve, spot.x / 100 * width, spot.y / 100 * height,
            width, activePiece)
        local first = shown.pins[shown.path[1]]
        local gap = first and ns.Gap(spot, first.map, first.x, first.y)
        if at and gap and gap > ns.GUIDE.arrive then
            activeHead, activePiece, activeX, activeY = at, piece, spot.x, spot.y
            return
        end
    end
    if rerouteAcc < REROUTE_SEC then return end
    drawActive(layer, mapID, spot, width, height, scale)
    hadPlayer, activeX, activeY = true, spot.x, spot.y
    updateStats(lastStats.next or 0)
end

-- À chaque image, carte ouverte : les éclats avancent. Le reste est cadencé, et ne redessine que ce qui a changé.
local function animate(elapsed)
    local map = _G.WorldMapFrame
    if not map or not map:IsShown() or #shown.path == 0 then return end
    local canvas, mapID = map:GetCanvas(), map:GetMapID()
    if not canvas then return end
    followAcc, checkAcc, rerouteAcc = followAcc + elapsed, checkAcc + elapsed, rerouteAcc + elapsed
    local width, height = canvas:GetWidth() or 0, canvas:GetHeight() or 0
    if checkAcc >= CHECK_SEC then
        checkAcc = 0
        local wanted = lineLayer.GetFrameLevel and canChangeLevel() and targetLineLevel(map)
        if wanted and lineLayer:GetFrameLevel() ~= wanted and lastTriedLevel ~= wanted then linesDirty = true end
    end
    if linesDirty or mapID ~= lastMapId or width ~= lastW or height ~= lastH then
        ns.GuideMapLines()
        return
    end
    if followAcc >= FOLLOW_SEC then
        followAcc = 0
        local scale = map.GetCanvasScale and map:GetCanvasScale() or 1
        if math.abs(scale - lastScale) > lastScale * ZOOM_STEP then
            lastScale = scale
            ns.RouteLine.Thickness(activePool, inkScale(scale))
            ns.RouteLine.Thickness(nextPool, inkScale(scale))
        end
        follow(lineLayer, mapID, width, height, scale)
    end
    if activeCurve then ns.RouteLine.Flow(flow, lineLayer, activeCurve, activeHead, elapsed, inkScale(lastScale)) end
end

local function ensureLineLayer(canvas)
    if lineLayer and (not lineLayer.GetParent or lineLayer:GetParent() == canvas) then return lineLayer end
    if lineLayer then
        lineLayer:Hide()
        lineLayer:SetScript("OnUpdate", nil)
    end
    lineLayer = CreateFrame("Frame", nil, canvas)
    lineLayer:SetAllPoints(canvas)
    activePool, nextPool, flow, lastTriedLevel = ns.RouteLine.Pool(), ns.RouteLine.Pool(), {}, nil
    activeCurve = nil
    local last = 0
    local function tick() animate(last) end
    lineLayer:SetScript("OnUpdate", function(_, elapsed)
        last = elapsed or 0.016
        ns.Safe("carte tournée", tick)
    end)
    return lineLayer
end

-- Redessine tout : nouvelle tournée, autre carte, autre taille. Renvoie le nombre de tronçons tracés.
local function drawLines()
    linesDirty = false
    local map = _G.WorldMapFrame
    local canvas = map and map:IsShown() and map.GetCanvas and map.GetMapID and map:GetCanvas()
    local width, height = canvas and canvas:GetWidth() or 0, canvas and canvas:GetHeight() or 0
    if width == 0 or height == 0 then
        hideLines()
        return 0
    end
    local mapID = map:GetMapID()
    local layer = ensureLineLayer(canvas)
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
    layer:Show()
    local scale = map.GetCanvasScale and map:GetCanvasScale() or 1
    lastMapId, lastW, lastH, lastScale = mapID, width, height, scale
    local spot = ns.PlayerSpot()
    hadPlayer = spot ~= nil and spot.map == mapID
    activeX, activeY = spot and spot.x, spot and spot.y
    drawActive(layer, mapID, spot, width, height, scale)
    updateStats(drawNext(layer, mapID, width, height, scale))
    return lastStats.legs
end
ns.GuideMapLines = drawLines

function ns.GuideMapStats()
    return lastStats
end

local function hookMap()
    local map = _G.WorldMapFrame
    if hooked or not map then return end
    hooked = true
    local function markDirtyNow()
        linesDirty, lastTriedLevel = true, nil
        ns.Safe("carte tournée", drawLines)
    end
    local function markDirtySoon()
        linesDirty, lastTriedLevel = true, nil
    end
    if map.HookScript then
        map:HookScript("OnShow", markDirtyNow)
        map:HookScript("OnHide", hideLines)
    end
    if hooksecurefunc then
        if map.OnMapChanged then hooksecurefunc(map, "OnMapChanged", markDirtySoon) end
        if map.SetMapID then hooksecurefunc(map, "SetMapID", markDirtySoon) end
        if map.RefreshAllData then hooksecurefunc(map, "RefreshAllData", markDirtySoon) end
        if map.ScrollContainer and map.ScrollContainer.OnCanvasSizeChanged then
            hooksecurefunc(map.ScrollContainer, "OnCanvasSizeChanged", markDirtySoon)
        end
    end
end

-- Synchronisation ----------------------------------------------------------------------------

-- Ce qui change la tournée : le hub, et pour chaque geste sa quête et l'état de ses objectifs. Le journal
-- bouge à chaque monstre tué (3/8, 4/8) : la tournée, non. Une quête chronométrée dépend du temps : toujours neuve.
local function hubKey(hub)
    local parts = { hub.step.id }
    for _, gesture in ipairs(hub.gestures) do
        if gesture.timed then return hub end
        parts[#parts + 1] = gesture.kind .. (gesture.quest or gesture.name or "") .. (gesture.state or "")
    end
    return table.concat(parts, ",")
end

-- Les textes des infobulles (« Loup : 4/8 ») viennent du geste : on remplace l'ancien par le neuf.
local function refreshGestures(hub)
    local fresh = {}
    for _, gesture in ipairs(hub.gestures) do
        if gesture.quest then fresh[gesture.kind .. gesture.quest] = gesture end
    end
    for _, pin in ipairs(shown.pins) do
        for _, entry in ipairs(pin.entries) do
            entry.gesture = entry.gesture.quest and fresh[entry.gesture.kind .. entry.gesture.quest] or entry.gesture
        end
    end
end

-- Mêmes repères, mêmes numéros : les cadres déjà posés restent, sans clignoter.
local function sameTour(pins, path)
    if #pins ~= #shown.pins or #path ~= #shown.path then return false end
    for index, pin in ipairs(pins) do
        local old = shown.pins[index]
        if pin.map ~= old.map or pin.x ~= old.x or pin.y ~= old.y or pin.kind ~= old.kind
            or #pin.entries ~= #old.entries or pin.entries[1].number ~= old.entries[1].number then return false end
    end
    for index, value in ipairs(path) do if value ~= shown.path[index] then return false end end
    return true
end

-- Appelé par le cadre de guidage. `key` résume le geste et sa cible : même tournée et même clé, rien ne
-- bouge. Sans hub, réglage coupé ou sans HereBeDragons : la carte se vide. Renvoie le nombre de repères.
function ns.GuideMapSync(hub, pos, key)
    if not hub or not ns.GuideMapOn() or not ns.MapPins.GetLib() then
        if lastHub or #shown.pins > 0 then
            clearPins()
            hideLines()
            ns.MinimapLine.Set(nil)
        end
        lastHub, lastKey, shown = nil, nil, { pins = {}, path = {} }
        return 0
    end
    local wanted = hubKey(hub)
    if wanted == lastHub and key == lastKey then
        refreshGestures(hub)
        return #shown.pins
    end
    lastHub, lastKey = wanted, key
    hookMap()
    local pins, path = ns.TourPins(ns.GestureTour(hub, pos, ns.GUIDE.carte))
    if sameTour(pins, path) then
        shown = { pins = pins, path = path }
        for rank, data in ipairs(pins) do
            worldPins[rank].data = data
            if miniPins[rank] then miniPins[rank].data = data end
        end
        return #pins
    end
    clearPins()
    for rank, data in ipairs(pins) do
        local pin = pinFrame(worldPins, rank, WORLD_SIZE)
        dress(pin, data, rank)
        ns.MapPins.AddWorldMapIcon(REF, pin, data.map, data.x / 100, data.y / 100)
        if rank <= ns.GUIDE.mini then
            local mini = pinFrame(miniPins, rank, MINI_SIZE)
            dress(mini, data, rank)
            ns.MapPins.AddMinimapIcon(REF, mini, data.map, data.x / 100, data.y / 100, false, rank == 1)
            ns.MinimapLine.Raise(mini)
        end
    end
    shown = { pins = pins, path = path }
    ns.MinimapLine.Set(pins, path)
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
