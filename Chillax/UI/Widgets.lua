-- Chillax : panneau principal, toiles défilantes, réserves de widgets et composants de dessin.

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local rgb, clamp = UI.rgb, UI.clamp
local DEFAULT_W, DEFAULT_H = UI.DEFAULT_W, UI.DEFAULT_H
local MIN_W, MIN_H, MAX_W, MAX_H = UI.MIN_W, UI.MIN_H, UI.MAX_W, UI.MAX_H
local PAD = UI.PAD
local CIRCLE, WHITE8, CHECKMARK, MAP_ICON, DEFAULT_ICON = UI.CIRCLE, UI.WHITE8, UI.CHECKMARK, UI.MAP_ICON, UI.DEFAULT_ICON
local isHere, hasPlace, hasTomTom = UI.isHere, UI.hasPlace, UI.hasTomTom

-- Panneau ------------------------------------------------------------------------------

local panel = CreateFrame("Frame", "ChillaxPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
panel:SetSize(DEFAULT_W, DEFAULT_H)
panel:SetPoint("CENTER")
panel:SetFrameStrata("HIGH")
panel:SetMovable(true)
panel:SetResizable(true)
if panel.SetResizeBounds then
    panel:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H)
elseif panel.SetMinResize then
    panel:SetMinResize(MIN_W, MIN_H)
    if panel.SetMaxResize then panel:SetMaxResize(MAX_W, MAX_H) end
end
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetClampedToScreen(true)
panel:Hide()
table.insert(UISpecialFrames, "ChillaxPanel")
if panel.SetBackdrop then
    panel:SetBackdrop({
        bgFile = WHITE8,
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    panel:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 1.0)
    panel:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.72)
end

local function saveGeometry()
    if not ns.Store.DB() then return end
    local point, _, relativePoint, x, y = panel:GetPoint(1)
    ns.Store.UI().geometry = { w = panel:GetWidth(), h = panel:GetHeight(), point = point, relativePoint = relativePoint, x = x, y = y }
end

local function restoreGeometry()
    local g = ns.Store.DB() and ns.Store.UI().geometry
    if not g then return end
    local screenW = (UIParent:GetWidth() or MAX_W) - 40
    local screenH = (UIParent:GetHeight() or MAX_H) - 40
    panel:SetSize(clamp(g.w or DEFAULT_W, MIN_W, math.max(MIN_W, screenW)), clamp(g.h or DEFAULT_H, MIN_H, math.max(MIN_H, screenH)))
    if g.point then
        panel:ClearAllPoints()
        panel:SetPoint(g.point, UIParent, g.relativePoint or g.point, g.x or 0, g.y or 0)
    end
end

panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    saveGeometry()
end)

local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalHuge")
title:SetPoint("TOPLEFT", PAD, -16)
title:SetText("Chillax")
title:SetTextColor(rgb(C.gold))

local subtitle = panel:CreateFontString(nil, "OVERLAY")
subtitle:SetFontObject(F.small)
subtitle:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 12, 3)
subtitle:SetTextColor(rgb(C.muted))

local closeButton = CreateFrame("Button", nil, panel, "UIPanelCloseButton")
closeButton:SetPoint("TOPRIGHT", -4, -4)

-- Poignée de redimensionnement, en bas à droite.
local grip = CreateFrame("Button", nil, panel)
grip:SetSize(16, 16)
grip:SetPoint("BOTTOMRIGHT", -5, 5)
grip:SetFrameLevel(panel:GetFrameLevel() + 20)
grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
grip:SetScript("OnMouseDown", function() panel:StartSizing("BOTTOMRIGHT") end)
grip:SetScript("OnMouseUp", function()
    panel:StopMovingOrSizing()
    saveGeometry()
    if UI.render then UI.render() end
end)

local separator = panel:CreateTexture(nil, "ARTWORK")
separator:SetColorTexture(1, 1, 1, 0.08)
separator:SetHeight(1)
separator:SetPoint("TOPLEFT", PAD, -79)
separator:SetPoint("TOPRIGHT", -PAD, -79)

local divider = panel:CreateTexture(nil, "ARTWORK")
divider:SetColorTexture(1, 1, 1, 0.07)
divider:SetWidth(1)

local bandLine = panel:CreateTexture(nil, "ARTWORK")
bandLine:SetColorTexture(1, 1, 1, 0.07)
bandLine:SetHeight(1)

-- Toiles : une zone de dessin avec ses réserves d'éléments, défilante ou non ---------------

local canvases = {}

local function updateThumb(canvas)
    local scroll, thumb = canvas.scroll, canvas.thumb
    local visible, total = canvas.viewH or 0, canvas.contentH or 0
    if visible <= 0 or total <= visible + 1 then
        thumb:Hide()
        scroll:SetVerticalScroll(0)
        return
    end
    local maxScroll = total - visible
    local offset = clamp(scroll:GetVerticalScroll() or 0, 0, maxScroll)
    local height = math.max(28, visible * visible / total)
    thumb:SetHeight(height)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 5, -(visible - height) * offset / maxScroll)
    thumb:Show()
end

local function scrollTo(canvas, value)
    local maxScroll = math.max(0, (canvas.contentH or 0) - (canvas.viewH or 0))
    canvas.scroll:SetVerticalScroll(clamp(value, 0, maxScroll))
    updateThumb(canvas)
end

local function newCanvas(parent, scrollable)
    local canvas = { pools = {}, used = {}, y = 0, width = 100 }
    if not scrollable then
        canvas.content = parent
        table.insert(canvases, canvas)
        return canvas
    end
    local scroll = CreateFrame("ScrollFrame", nil, parent)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(100, 1)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(_, delta)
        scrollTo(canvas, (scroll:GetVerticalScroll() or 0) - delta * 54)
    end)
    -- Barre fine et discrète, qu'on peut aussi attraper à la souris.
    local thumb = CreateFrame("Button", nil, parent)
    thumb:SetWidth(4)
    thumb.tex = thumb:CreateTexture(nil, "OVERLAY")
    thumb.tex:SetAllPoints()
    thumb.tex:SetColorTexture(1, 1, 1, 0.16)
    thumb:SetHitRectInsets(-5, -5, 0, 0)
    thumb:SetScript("OnEnter", function(self) self.tex:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.55) end)
    thumb:SetScript("OnLeave", function(self) self.tex:SetColorTexture(1, 1, 1, 0.16) end)
    thumb:SetScript("OnMouseDown", function(self)
        local _, cursorY = GetCursorPosition()
        local scale = self:GetEffectiveScale()
        local startY, startScroll = cursorY / scale, scroll:GetVerticalScroll() or 0
        self:SetScript("OnUpdate", function()
            local _, nowY = GetCursorPosition()
            local visible, total = canvas.viewH or 1, canvas.contentH or 1
            local ratio = (total - visible) / math.max(1, visible - (self:GetHeight() or 28))
            scrollTo(canvas, startScroll + (startY - nowY / scale) * ratio)
        end)
    end)
    thumb:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    thumb:Hide()
    canvas.scroll, canvas.content, canvas.thumb = scroll, content, thumb
    table.insert(canvases, canvas)
    return canvas
end

local band = CreateFrame("Frame", nil, panel)
local bandCanvas = newCanvas(band, false)
local left = newCanvas(panel, true)
local right = newCanvas(panel, true)

-- Réserves d'éléments, recyclés à chaque rendu --------------------------------------------

local factories = {}

factories.text = function(parent)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFontObject(F.body)
    fs:SetJustifyV("TOP")
    fs:SetWordWrap(true)
    return fs
end

factories.tex = function(parent)
    return parent:CreateTexture(nil, "BACKGROUND")
end

-- Line n'existe pas partout : sans elle, la route est tracée en pointillés de disques.
factories.line = function(parent)
    if not parent.CreateLine then return nil end
    return parent:CreateLine(nil, "BORDER")
end

factories.check = function(parent)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check:SetSize(22, 22)
    check.label = check:CreateFontString(nil, "OVERLAY")
    check.label:SetFontObject(F.body)
    check.label:SetPoint("TOPLEFT", check, "TOPRIGHT", 4, -4)
    check.label:SetJustifyH("LEFT")
    check.label:SetWordWrap(true)
    return check
end

-- Bouton façon WoW sobre : fond sombre chaud, bordure dorée fine, survol marqué ; icône optionnelle.
factories.flat = function(parent)
    local button = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    if button.SetBackdrop then
        button:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
        button:SetBackdropColor(0.14, 0.13, 0.16, 0.92)
        button:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.36)
    end
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(14, 14)
    button.icon:SetPoint("LEFT", 7, 0)
    button.text = button:CreateFontString(nil, "OVERLAY")
    button.text:SetFontObject(F.small)
    button:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.18)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.85)
        end
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.tooltip[1], rgb(C.gold))
            if self.tooltip[2] then GameTooltip:AddLine(self.tooltip[2], 1, 1, 1, true) end
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(1, 1, 1, self.baseAlpha or 0.06)
        if self.SetBackdropBorderColor then
            self:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.36)
        end
        if self.tooltip then GameTooltip:Hide() end
    end)
    return button
end

-- Zone cliquable invisible (titre d'un jalon, ligne de liste).
factories.hit = function(parent)
    local hit = CreateFrame("Button", nil, parent)
    hit:SetScript("OnLeave", function(self) if self.hover then self.hover:Hide() end end)
    return hit
end

-- Ligne d'objet du sac : survol léger et vraie infobulle d'objet, avec la raison du tri.
factories.itemhit = function(parent)
    local hit = CreateFrame("Button", nil, parent)
    hit.hover = hit:CreateTexture(nil, "BACKGROUND")
    hit.hover:SetAllPoints()
    hit.hover:SetColorTexture(1, 1, 1, 0.05)
    hit.hover:Hide()
    hit:SetScript("OnEnter", function(self)
        self.hover:Show()
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.link then
            GameTooltip:SetHyperlink(self.link)
        elseif self.itemID and GameTooltip.SetItemByID then
            GameTooltip:SetItemByID(self.itemID)
        end
        if self.reason then GameTooltip:AddLine(self.reason, C.gold[1], C.gold[2], C.gold[3], true) end
        GameTooltip:Show()
    end)
    hit:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    return hit
end

-- Ligne de tableau : survol léger, infobulle écrite par une fonction (self.tip), clic au choix.
factories.tiphit = function(parent)
    local hit = CreateFrame("Button", nil, parent)
    hit.hover = hit:CreateTexture(nil, "BACKGROUND")
    hit.hover:SetAllPoints()
    hit.hover:SetColorTexture(1, 1, 1, 0.05)
    hit.hover:Hide()
    hit:SetScript("OnEnter", function(self)
        self.hover:Show()
        if self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            ns.Safe("infobulle", function() self.tip(GameTooltip) end)
            GameTooltip:Show()
        end
    end)
    hit:SetScript("OnLeave", function(self)
        self.hover:Hide()
        GameTooltip:Hide()
    end)
    return hit
end

-- Jalon de la route : disque coloré, icône ronde, numéro, coche quand c'est fait, halo qui pulse ici.
factories.pin = function(parent)
    local pin = CreateFrame("Button", nil, parent)
    pin:SetSize(38, 38)
    pin:SetFrameLevel(parent:GetFrameLevel() + 5)
    pin.glow = pin:CreateTexture(nil, "BACKGROUND")
    pin.glow:SetTexture(CIRCLE)
    pin.glow:SetSize(60, 60)
    pin.glow:SetPoint("CENTER")
    pin.ring = pin:CreateTexture(nil, "BORDER")
    pin.ring:SetTexture(CIRCLE)
    pin.ring:SetAllPoints()
    pin.inner = pin:CreateTexture(nil, "ARTWORK", nil, 0)
    pin.inner:SetTexture(CIRCLE)
    pin.inner:SetSize(32, 32)
    pin.inner:SetPoint("CENTER")
    pin.inner:SetVertexColor(C.bg[1], C.bg[2], C.bg[3], 1)
    pin.icon = pin:CreateTexture(nil, "ARTWORK", nil, 1)
    pin.icon:SetSize(28, 28)
    pin.icon:SetPoint("CENTER")
    if pin.icon.SetMask then
        pin.icon:SetMask(CIRCLE)
    else
        pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    end
    pin.badge = pin:CreateTexture(nil, "ARTWORK", nil, 7)
    pin.badge:SetTexture(CIRCLE)
    pin.badge:SetSize(17, 17)
    pin.badge:SetPoint("TOPLEFT", -4, 4)
    pin.number = pin:CreateFontString(nil, "OVERLAY")
    pin.number:SetFontObject(F.tiny)
    pin.number:SetPoint("CENTER", pin.badge, "CENTER", 0, 0)
    pin.check = pin:CreateTexture(nil, "OVERLAY")
    pin.check:SetTexture(CHECKMARK)
    pin.check:SetSize(18, 18)
    pin.check:SetPoint("BOTTOMRIGHT", 5, -3)
    local group = pin.glow.CreateAnimationGroup and pin.glow:CreateAnimationGroup()
    if group then
        group:SetLooping("BOUNCE")
        local fade = group:CreateAnimation("Alpha")
        if fade and fade.SetFromAlpha then
            fade:SetFromAlpha(0.15)
            fade:SetToAlpha(0.6)
            fade:SetDuration(1.4)
            pin.pulse = group
        end
    end
    return pin
end

-- Pastille de métier du bandeau : icône, nom, rang, mini-barre.
factories.chip = function(parent)
    local chip = CreateFrame("Button", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    if chip.SetBackdrop then
        chip:SetBackdrop({ bgFile = WHITE8, edgeFile = WHITE8, edgeSize = 1 })
    end
    chip.icon = chip:CreateTexture(nil, "ARTWORK")
    chip.icon:SetSize(28, 28)
    chip.icon:SetPoint("LEFT", 9, 0)
    if chip.icon.SetMask then chip.icon:SetMask(CIRCLE) else chip.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    chip.name = chip:CreateFontString(nil, "OVERLAY")
    chip.name:SetFontObject(F.heading)
    chip.name:SetPoint("TOPLEFT", chip.icon, "TOPRIGHT", 9, 2)
    chip.name:SetJustifyH("LEFT")
    chip.sub = chip:CreateFontString(nil, "OVERLAY")
    chip.sub:SetFontObject(F.small)
    chip.sub:SetPoint("TOPLEFT", chip.name, "BOTTOMLEFT", 0, -2)
    chip.sub:SetJustifyH("LEFT")
    chip.track = chip:CreateTexture(nil, "ARTWORK")
    chip.track:SetHeight(3)
    chip.fill = chip:CreateTexture(nil, "OVERLAY")
    chip.fill:SetHeight(3)
    return chip
end

local function acquire(kind)
    local canvas = canvases.current
    canvas.used[kind] = (canvas.used[kind] or 0) + 1
    canvas.pools[kind] = canvas.pools[kind] or {}
    local widget = canvas.pools[kind][canvas.used[kind]]
    if not widget then
        widget = factories[kind](canvas.content)
        if not widget then
            canvas.used[kind] = canvas.used[kind] - 1
            return nil
        end
        canvas.pools[kind][canvas.used[kind]] = widget
    end
    if widget.ClearAllPoints then widget:ClearAllPoints() end
    widget:Show()
    return widget
end

local function releaseAll()
    for _, canvas in ipairs(canvases) do
        for kind, list in pairs(canvas.pools) do
            for _, widget in ipairs(list) do
                widget:Hide()
                if widget.pulse then widget.pulse:Stop() end
            end
            canvas.used[kind] = 0
        end
        canvas.y = 0
    end
end

-- Mise en page verticale sur la toile courante : chaque ajout descend le curseur y ---------

local cur
local function use(canvas)
    cur = canvas
    UI.cur = canvas
    canvases.current = canvas
end

local function addSpace(height)
    cur.y = cur.y + (height or 8)
end

local function styleText(fs, str, fontObject, color, width, justify)
    fs:SetFontObject(fontObject or F.body)
    fs:SetWidth(math.max(width, 10))
    fs:SetJustifyH(justify or "LEFT")
    if fs.SetSpacing then fs:SetSpacing(fontObject == F.body and 2 or 1) end
    fs:SetText(str)
    local c = color or C.ink
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end

local function addText(str, fontObject, color, x, gap, width, justify)
    local fs = acquire("text")
    x = x or 0
    styleText(fs, str, fontObject, color, width or (cur.width - x), justify)
    fs:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -cur.y)
    cur.y = cur.y + fs:GetStringHeight() + (gap or 4)
    return fs
end

-- Texte posé à une hauteur donnée, sans faire descendre le curseur.
local function putText(str, fontObject, color, x, top, width, justify)
    local fs = acquire("text")
    styleText(fs, str, fontObject, color, width, justify)
    fs:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -top)
    return fs
end

local function rect(x, top, width, height, color, alpha, layer, sublevel)
    local tex = acquire("tex")
    tex:SetDrawLayer(layer or "BACKGROUND", sublevel or 0)
    tex:SetVertexColor(1, 1, 1, 1)
    tex:SetColorTexture(color[1], color[2], color[3], alpha or color[4] or 1)
    tex:SetSize(math.max(width, 1), math.max(height, 1))
    tex:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -top)
    return tex
end

local function disc(cx, cy, size, color, alpha, layer)
    local tex = acquire("tex")
    tex:SetDrawLayer(layer or "BORDER", 0)
    tex:SetTexture(CIRCLE)
    tex:SetTexCoord(0, 1, 0, 1) -- la texture vient peut-être d'une icône d'objet rognée
    tex:SetVertexColor(color[1], color[2], color[3], alpha or 1)
    tex:SetSize(size, size)
    tex:SetPoint("CENTER", cur.content, "TOPLEFT", cx, -cy)
    return tex
end

local function segment(x1, y1, x2, y2, thickness, color, alpha, layer)
    local line = acquire("line")
    if not line then return nil end
    line:SetDrawLayer(layer or "BORDER", 0)
    line:SetColorTexture(color[1], color[2], color[3], alpha or 1)
    line:SetThickness(thickness)
    line:SetStartPoint("TOPLEFT", cur.content, x1, -y1)
    line:SetEndPoint("TOPLEFT", cur.content, x2, -y2)
    return line
end

local function addCheck(label, checked, enabled, onClick, color, x, width)
    local check = acquire("check")
    x = x or 0
    width = width or (cur.width - x)
    check:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x - 3, -cur.y + 3)
    check:SetChecked(checked)
    check:SetEnabled(enabled)
    check.label:SetWidth(math.max(width - 28, 10))
    check.label:SetText(label)
    local c = color or (checked and C.muted or C.ink)
    check.label:SetTextColor(c[1], c[2], c[3])
    check:SetHitRectInsets(0, -(width - 28), 0, 0)
    check:SetScript("OnClick", function(self) onClick(self:GetChecked()) end)
    cur.y = cur.y + math.max(24, check.label:GetStringHeight() + 9)
    return check
end

-- Bouton plat posé à (x, top) ; renvoie sa largeur pour aligner le suivant.
local function putButton(label, onClick, x, top, options)
    options = options or {}
    local button = acquire("flat")
    button.baseAlpha = options.active and 0.16 or 0.07
    button.bg:SetColorTexture(1, 1, 1, button.baseAlpha)
    button.text:SetText(label)
    local color = options.color or C.gold
    button.text:SetTextColor(rgb(color))
    button.text:ClearAllPoints()
    local textWidth = button.text:GetStringWidth() or 60
    local width
    if options.icon then
        button.icon:SetTexture(options.icon)
        button.icon:Show()
        button.text:SetPoint("LEFT", button.icon, "RIGHT", 5, 0)
        width = textWidth + 38
    else
        button.icon:Hide()
        button.text:SetPoint("CENTER")
        width = textWidth + 22
    end
    width = options.width or width
    button:SetSize(width, options.height or 22)
    button:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -top)
    button.tooltip = options.tooltip
    button:SetScript("OnClick", onClick)
    return width
end

-- Carte : un fond léger et un liseré coloré à gauche, dessinés une fois le contenu posé.
local function beginCard()
    local top = cur.y
    cur.y = cur.y + 13
    return top
end

local function endCard(top, accent, alpha)
    cur.y = cur.y + 9
    rect(0, top, cur.width, cur.y - top, C.card, alpha, "BACKGROUND", -6)
    if accent then rect(0, top, 3, cur.y - top, accent, 0.9, "BORDER") end
    addSpace(12)
end

local function eyebrow(str, color)
    addText(str, F.small, color or C.gold, 0, 3)
end

local function heading(str, color)
    addText(str, F.title, color or C.ink, 0, 6)
end

local function section(str)
    addSpace(8)
    addText(str, F.small, C.muted, 0, 6)
end

-- Carte du monde : la carte prend la place, Chillax revient quand on la ferme. --------------

local reopenAfterMap, mapHooked = false, false
local function openMap(place, label)
    if not ns.ShowOnMap(place, label) then return end
    local map = _G.WorldMapFrame
    if map and map.IsShown and map:IsShown() then
        if not mapHooked and map.HookScript then
            map:HookScript("OnHide", function()
                if reopenAfterMap then
                    reopenAfterMap = false
                    panel:Show()
                end
            end)
            mapHooked = true
        end
        reopenAfterMap = mapHooked
        panel:Hide()
    end
end

-- Bouton « Carte » ; renvoie la largeur occupée (0 si le lieu n'a pas de position).
local function mapButton(place, label, x, top, text, onBefore)
    if not hasPlace(place) then return 0 end
    return putButton(text or "Carte", function()
        if onBefore then onBefore() end
        openMap(place, label)
    end, x, top, { icon = MAP_ICON, tooltip = { "Voir sur la carte", "Épingle sur ta carte" .. (hasTomTom() and " et flèche TomTom." or ".") } })
end

-- Ligne de lieu : nom, zone et coordonnées, bouton Carte à droite.
local function placeRow(place, fallbackName)
    local here = ns.Zone()
    local name = place.nom or place.name
    if not name and place.npc and ns.Questie and ns.Questie.NpcName then
        name = ns.Safe("nom PNJ", function() return ns.Questie.NpcName(place.npc) end)
    end
    name = name or place.zone or fallbackName or "Lieu"
    local parts = {}
    if place.zone and place.zone ~= name then table.insert(parts, place.zone) end
    if isHere(place.zone, here) then table.insert(parts, UI.hex(C.gold) .. "tu y es|r") end
    local map, x, y = ns.ResolvePlace(place)
    if map and x then table.insert(parts, string.format("%.1f, %.1f", x, y)) end
    if place.note then table.insert(parts, place.note) end
    local top = cur.y
    local textW = cur.width - 120
    local nameText = putText(name, F.heading, C.ink, 14, top + 9, textW)
    local subText = putText(table.concat(parts, " · "), F.small, C.muted, 14, top + 12 + nameText:GetStringHeight(), textW)
    local height = 22 + nameText:GetStringHeight() + subText:GetStringHeight()
    rect(0, top, cur.width, height, C.card, nil, "BACKGROUND", -6)
    if isHere(place.zone, here) then rect(0, top, 3, height, C.gold, 0.9, "BORDER") end
    if hasPlace(place) then
        putButton("Carte", function() openMap(place, name) end, cur.width - 86, top + (height - 22) / 2,
            { icon = MAP_ICON, width = 74, tooltip = { "Voir sur la carte", "Épingle sur ta carte" .. (hasTomTom() and " et flèche TomTom." or ".") } })
    end
    cur.y = top + height + 6
end

-- Ligne de liste sélectionnable (zones, filtres) : fond au survol, liseré quand choisie.
local function listRow(options)
    local top = cur.y
    local textW = cur.width - 64 - (options.dot and 16 or 0)
    local x = options.dot and 26 or 12
    local nameText = putText(options.title, F.heading, options.selected and C.gold or (options.dim and C.muted or C.ink), x, top + 9, textW)
    local height = 18 + nameText:GetStringHeight()
    if options.sub then
        local subText = putText(options.sub, F.small, C.muted, x, top + 11 + nameText:GetStringHeight(), textW)
        height = height + subText:GetStringHeight() + 2
    end
    if options.count then putText(options.count, F.small, options.countColor or C.muted, cur.width - 56, top + 10, 46, "RIGHT") end
    if options.dot then disc(14, top + height / 2, 9, C.gold, 1, "ARTWORK") end
    if options.selected then
        rect(0, top, cur.width, height, C.select, nil, "BACKGROUND", -6)
        rect(0, top, 2, height, C.gold, 0.9, "BORDER")
    end
    local hit = acquire("hit")
    hit:SetPoint("TOPLEFT", cur.content, "TOPLEFT", 0, -top)
    hit:SetSize(cur.width, height)
    hit:SetScript("OnClick", options.onClick)
    hit:SetScript("OnEnter", nil)
    cur.y = top + height + 3
end

-- Pastilles qui passent à la ligne (poissons, prérequis) ; infobulle optionnelle.
local function pills(list)
    local x, rowTop, rowH = 0, cur.y, 20
    for _, item in ipairs(list) do
        local button = acquire("flat")
        button.icon:Hide()
        button.text:ClearAllPoints()
        button.text:SetPoint("CENTER")
        button.text:SetText(item.text)
        button.text:SetTextColor(rgb(item.color or C.muted))
        button.baseAlpha = 0.07
        button.bg:SetColorTexture(1, 1, 1, button.baseAlpha)
        local width = (button.text:GetStringWidth() or 40) + 16
        if x > 0 and x + width > cur.width then
            x = 0
            rowTop = rowTop + rowH + 5
        end
        button:SetSize(width, rowH)
        button:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -rowTop)
        button.tooltip = item.tooltip
        button:SetScript("OnClick", nil)
        x = x + width + 6
    end
    if #list > 0 then cur.y = rowTop + rowH + 8 end
end

-- Route : jalons reliés par une route en S ---------------------------------------------------

local PIN_X = { 24, 62 }
local LABEL_X = 100
local PIN_SIZE = 38

-- Courbe en S (Bézier cubique) d'un jalon au suivant : la route serpente au lieu de zigzaguer.
local function road(x1, y1, x2, y2, travelled)
    local steps = 10
    local bend = (y2 - y1) * 0.55
    local points = {}
    for i = 0, steps do
        local t = i / steps
        local u = 1 - t
        local px = u * u * u * x1 + 3 * u * u * t * x1 + 3 * u * t * t * x2 + t * t * t * x2
        local py = u * u * u * y1 + 3 * u * u * t * (y1 + bend) + 3 * u * t * t * (y2 - bend) + t * t * t * y2
        points[i + 1] = { px, py }
    end
    local center = travelled and C.done or C.gold
    for i = 1, steps do
        local a, b = points[i], points[i + 1]
        if segment(a[1], a[2], b[1], b[2], 12, C.road, 1, "BACKGROUND") then
            disc(b[1], b[2], 12, C.road, 1, "BACKGROUND")
            if i % 2 == 1 then
                segment(a[1], a[2], b[1], b[2], 2, center, travelled and 0.75 or 0.35, "BORDER")
            end
        else
            disc(a[1], a[2], 9, C.road, 1, "BACKGROUND")
            disc((a[1] + b[1]) / 2, (a[2] + b[2]) / 2, 9, C.road, 1, "BACKGROUND")
        end
    end
end

local function showPin(cx, cy, options)
    local pin = acquire("pin")
    pin:SetPoint("CENTER", cur.content, "TOPLEFT", cx, -cy)
    local color = options.color
    pin.ring:SetVertexColor(color[1], color[2], color[3], 1)
    pin.badge:SetVertexColor(color[1], color[2], color[3], 1)
    pin.badge:SetShown(options.number ~= nil)
    pin.number:SetText(options.number or "")
    pin.number:SetTextColor(C.bg[1], C.bg[2], C.bg[3])
    pin.icon:SetTexture(options.icon or DEFAULT_ICON)
    pin.icon:SetDesaturated(options.dim and true or false)
    pin.icon:SetAlpha(options.dim and 0.7 or 1)
    pin.check:SetShown(options.done and true or false)
    pin.glow:SetVertexColor(color[1], color[2], color[3], 0.4)
    pin.glow:SetShown(options.here and true or false)
    if options.here and pin.pulse then pin.pulse:Play() end
    pin:SetScript("OnClick", options.onClick)
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(options.title or "", rgb(C.gold))
        if options.hint then GameTooltip:AddLine(options.hint, rgb(C.muted)) end
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return pin
end

-- nodes : { title, meta, icon, color, done, here, dim, number, selected, onClick }
-- free = true : jalons sans route entre eux (ce qui est à côté du trajet, pas dessus).
local function drawNodes(nodes, free)
    local previous
    for index, node in ipairs(nodes) do
        local px = free and (PIN_X[1] + PIN_X[2]) / 2 or PIN_X[(index % 2 == 1) and 1 or 2]
        local top = cur.y
        local labelW = cur.width - LABEL_X - 4
        local titleColor = node.selected and C.gold or (node.done and C.done) or (node.dim and C.muted) or C.ink
        local titleText = putText(node.title, F.heading, titleColor, LABEL_X, top + 7, labelW)
        local textH = titleText:GetStringHeight()
        if node.meta and node.meta ~= "" then
            local metaText = putText(node.meta, F.small, C.muted, LABEL_X, top + 10 + textH, labelW)
            textH = textH + 3 + metaText:GetStringHeight()
        end
        local blockH = math.max(PIN_SIZE + 18, textH + 22)
        local cy = top + PIN_SIZE / 2 + 7
        if node.selected then
            rect(LABEL_X - 10, top, cur.width - LABEL_X + 10, blockH - 6, C.select, nil, "BACKGROUND", -8)
            rect(LABEL_X - 10, top, 2, blockH - 6, C.gold, 0.9, "BORDER")
        end
        if previous and not free then road(previous.x, previous.y, px, cy, previous.done) end
        node.hint = node.hint or "Clic : voir le détail"
        showPin(px, cy, node)
        local hit = acquire("hit")
        hit:SetPoint("TOPLEFT", cur.content, "TOPLEFT", LABEL_X - 10, -top)
        hit:SetSize(cur.width - LABEL_X + 10, blockH - 6)
        hit:SetScript("OnClick", node.onClick)
        hit:SetScript("OnEnter", nil)
        cur.y = top + blockH + 2
        previous = { x = px, y = cy, done = node.done }
    end
    addSpace(10)
end

-- Exports sur ns.UI
UI.panel = panel
UI.title = title
UI.subtitle = subtitle
UI.closeButton = closeButton
UI.grip = grip
UI.separator = separator
UI.divider = divider
UI.bandLine = bandLine
UI.band = band
UI.canvases = canvases
UI.bandCanvas = bandCanvas
UI.left = left
UI.right = right
UI.factories = factories
UI.saveGeometry = saveGeometry
UI.restoreGeometry = restoreGeometry
UI.updateThumb = updateThumb
UI.scrollTo = scrollTo
UI.newCanvas = newCanvas
UI.acquire = acquire
UI.releaseAll = releaseAll
UI.use = use
UI.addSpace = addSpace
UI.styleText = styleText
UI.addText = addText
UI.putText = putText
UI.rect = rect
UI.disc = disc
UI.segment = segment
UI.addCheck = addCheck
UI.putButton = putButton
UI.beginCard = beginCard
UI.endCard = endCard
UI.eyebrow = eyebrow
UI.heading = heading
UI.section = section
UI.openMap = openMap
UI.mapButton = mapButton
UI.placeRow = placeRow
UI.listRow = listRow
UI.pills = pills
UI.road = road
UI.showPin = showPin
UI.drawNodes = drawNodes
