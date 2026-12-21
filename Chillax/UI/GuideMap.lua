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
-- Même calque que Questie (2015, juste sous ses icônes à 2016+) et RestedXP (2010+) : au-dessus des
-- tuiles de carte et du brouillard de guerre, qui dépassent souvent le niveau 1800 sur Forever.
local LINE_FRAME_LEVEL = 2015
local lineBorders = {}
local lastMapId, lastW, lastH, lastScale, linesDirty

local function hideLines()
    for _, line in ipairs(lines) do line:Hide() end
    for _, border in ipairs(lineBorders) do border:Hide() end
end

local function ensureLineLayer(canvas)
    if lineLayer and (not lineLayer.GetParent or lineLayer:GetParent() == canvas) then
        return lineLayer
    end
    lineLayer = CreateFrame("Frame", nil, canvas)
    lines, lineBorders = {}, {}
    lineLayer:SetAllPoints(canvas)
    -- Un pilote OnUpdate sur le canvas ne tourne que quand la carte est ouverte : aucun coût fermé,
    -- et il redessine aussitôt après un changement de zone, de taille ou de zoom (comme Questie).
    if lineLayer.SetScript then
        lineLayer:SetScript("OnUpdate", function()
            local map = _G.WorldMapFrame
            if not map or not map:IsShown() or not map.GetCanvas or not map.GetMapID then return end
            local c = map:GetCanvas()
            if not c then return end
            local m = map:GetMapID()
            local w, h = c:GetWidth() or 0, c:GetHeight() or 0
            local s = (map.GetCanvasScale and map:GetCanvasScale()) or 1
            if linesDirty or m ~= lastMapId or w ~= lastW or h ~= lastH or math.abs(s - (lastScale or 1)) > 0.05 then
                ns.Safe("carte tournée", ns.GuideMapLines)
            end
        end)
    end
    return lineLayer
end

-- Relie les repères dans l'ordre de la tournée, sur la carte affichée seulement. Renvoie le nombre de
-- traits dessinés.
local function drawLines()
    linesDirty = false
    hideLines()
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
    if layer.SetFrameLevel then layer:SetFrameLevel(LINE_FRAME_LEVEL) end
    if layer.Show then layer:Show() end
    -- Le trait garde la même épaisseur à l'écran quand on zoome la carte.
    local scale = map.GetCanvasScale and map:GetCanvasScale() or 1
    lastMapId, lastW, lastH, lastScale = mapID, width, height, scale
    local thick = 3 / math.max(scale or 1, 0.1)
    local count = 0
    for step = 1, #shown.path - 1 do
        local from, to = shown.pins[shown.path[step]], shown.pins[shown.path[step + 1]]
        if from and to and from.map == mapID and to.map == mapID then
            count = count + 1
            local border = lineBorders[count]
            if not border then
                border = layer:CreateLine(nil, "OVERLAY", nil, -1)
                lineBorders[count] = border
            end
            local line = lines[count]
            if not line then
                line = layer:CreateLine(nil, "OVERLAY", nil, 0)
                lines[count] = line
            end
            local x1, y1 = from.x / 100 * width, -from.y / 100 * height
            local x2, y2 = to.x / 100 * width, -to.y / 100 * height
            local alpha = math.max(0.55, 0.92 - (step - 1) * 0.07)
            border:SetColorTexture(0, 0, 0, alpha * 0.55)
            border:SetThickness(thick + 2 / math.max(scale or 1, 0.1))
            border:SetStartPoint("TOPLEFT", layer, x1, y1)
            border:SetEndPoint("TOPLEFT", layer, x2, y2)
            border:Show()
            local tint = color((ns.GESTURE_LOOK[to.kind] or { "", "gold" })[2])
            line:SetColorTexture(tint[1], tint[2], tint[3], alpha)
            line:SetThickness(thick)
            line:SetStartPoint("TOPLEFT", layer, x1, y1)
            line:SetEndPoint("TOPLEFT", layer, x2, y2)
            line:Show()
        end
    end
    return count
end
ns.GuideMapLines = drawLines

local function hookMap()
    local map = _G.WorldMapFrame
    if hooked or not map then return end
    hooked = true
    local function markDirty()
        linesDirty = true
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
