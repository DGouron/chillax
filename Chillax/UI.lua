-- Chillax : le panneau en jeu et le bouton de la minicarte.
-- v4 : fenêtre redimensionnable en deux colonnes (la route ou la liste à gauche, le détail à droite),
-- une route par métier et un bouton « Carte » sur chaque lieu (épingle Blizzard + TomTom).
-- Tout est dessiné avec des aplats, des disques et des lignes : aucune texture propre à une extension.

local _, ns = ...

local DEFAULT_W, DEFAULT_H = 900, 640
local MIN_W, MIN_H, MAX_W, MAX_H = 760, 500, 1500, 1100
local PAD = 20
local LEFT_W = 310          -- colonne de gauche, marge du panneau comprise
local TOP = 80              -- sous les onglets
local BAND_H = 66           -- bandeau des métiers
local GUTTER = 14           -- place de la barre de défilement

local C = {
    bg = { 0.055, 0.066, 0.094 },
    card = { 1, 1, 1, 0.045 },
    select = { 1, 1, 1, 0.07 },
    hairline = { 1, 1, 1, 0.09 },
    road = { 0.20, 0.21, 0.26 },
    gold = { 0.89, 0.71, 0.34 },
    ink = { 0.93, 0.91, 0.85 },
    muted = { 0.60, 0.59, 0.64 },
    done = { 0.42, 0.78, 0.54 },
    azure = { 0.52, 0.71, 0.92 },
    late = { 0.95, 0.60, 0.35 },
    alert = { 1, 0.45, 0.42 },
    violet = { 0.78, 0.62, 0.95 },
    teal = { 0.45, 0.80, 0.85 },
}

local TABS = {
    { key = "route", label = "Route" },
    { key = "metiers", label = "Métiers" },
    { key = "sac", label = "Sac" },
    { key = "decouvertes", label = "Découvertes" },
    { key = "livres", label = "Livres" },
    { key = "quetes", label = "Quêtes" },
    { key = "stats", label = "Rythme" },
    { key = "persos", label = "Persos" },
}
local OLD_TABS = { cap60 = "metiers", disponibles = "quetes" }

local KIND = {
    paysage = { "Paysage", C.azure },
    insolite = { "Insolite", C.violet },
    secret = { "Secret", C.gold },
    peche = { "Pêche", C.teal },
    quete = { "Quête", C.done },
}

local STEP_KIND = {
    formation = "Formation",
    recolte = "Récolte",
    artisanat = "Artisanat",
    objet = "Objet",
    plan = "Plan",
    quete = "Quête",
    specialisation = "Spécialisation",
    ["or"] = "Bourse",
}

local ICON = "Interface\\Icons\\"
local OBJ_ICON = {
    minage = "Trade_Mining",
    forge = "Trade_BlackSmithing",
    peche = "Trade_Fishing",
    monture = "Ability_Mount_Charger",
    cuisine = "INV_Misc_Food_15",
    secourisme = "Spell_Holy_SealOfSacrifice",
    bourse = "INV_Misc_Coin_02",
}
local STEP_ICON = {
    ["or"] = "INV_Misc_Coin_01",
    formation = "INV_Misc_Book_11",
    objet = "INV_Misc_Bag_10",
    plan = "INV_Scroll_03",
    quete = "INV_Misc_Note_01",
    specialisation = "INV_Hammer_20",
}

local TIERS = { { 75, "Apprenti" }, { 150, "Compagnon" }, { 225, "Expert" }, { 300, "Artisan" } }

local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local CHECKMARK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local MAP_ICON = ICON .. "INV_Misc_Map_01"
local FINAL_ICON = ICON .. "Ability_Mount_Charger"
local DEFAULT_ICON = ICON .. "INV_Misc_Map_01"

local function rgb(color) return color[1], color[2], color[3] end
local function hex(color)
    return string.format("|cff%02x%02x%02x", math.floor(color[1] * 255), math.floor(color[2] * 255), math.floor(color[3] * 255))
end
local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

-- Polices : la police du jeu, à des tailles un peu plus généreuses que les modèles Blizzard.
local function font(name, base, size)
    local object = CreateFont and CreateFont(name)
    local path, flags
    if base and base.GetFont then
        local basePath, _, baseFlags = base:GetFont()
        path, flags = basePath, baseFlags
    end
    if object and object.SetFont and path then
        object:SetFont(path, size, flags or "")
        return object
    end
    return base
end
local F = {
    title = font("ChillaxFontTitle", GameFontNormalLarge, 19),
    heading = font("ChillaxFontHeading", GameFontNormal, 14),
    body = font("ChillaxFontBody", GameFontHighlight, 13),
    small = font("ChillaxFontSmall", GameFontHighlightSmall, 11),
    tiny = font("ChillaxFontTiny", GameFontHighlightSmall, 10),
}
-- Le cadre de guidage (Guide.lua) reprend la même palette et les mêmes polices.
ns.C, ns.F = C, F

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
    panel:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], 0.97)
    panel:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], 0.45)
end

local render

local function saveGeometry()
    if not ns.db then return end
    local point, _, relativePoint, x, y = panel:GetPoint(1)
    ns.db.ui.geometry = { w = panel:GetWidth(), h = panel:GetHeight(), point = point, relativePoint = relativePoint, x = x, y = y }
end

local function restoreGeometry()
    local g = ns.db and ns.db.ui.geometry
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
    render()
end)

-- Onglets plats : texte gris, l'onglet actif passe en or et se souligne.
local tabButtons = {}
local tabX = PAD - 8
for _, tab in ipairs(TABS) do
    local button = CreateFrame("Button", nil, panel)
    button.text = button:CreateFontString(nil, "OVERLAY")
    button.text:SetFontObject(F.heading)
    button.text:SetPoint("CENTER", 0, 1)
    button.text:SetText(tab.label)
    local width = (button.text:GetStringWidth() or 60) + 22
    button:SetSize(width, 26)
    button:SetPoint("TOPLEFT", panel, "TOPLEFT", tabX, -52)
    tabX = tabX + width + 4
    button.underline = button:CreateTexture(nil, "ARTWORK")
    button.underline:SetColorTexture(rgb(C.gold))
    button.underline:SetHeight(2)
    button.underline:SetPoint("BOTTOMLEFT", 9, 0)
    button.underline:SetPoint("BOTTOMRIGHT", -9, 0)
    button:SetScript("OnEnter", function(self) if not self.active then self.text:SetTextColor(rgb(C.ink)) end end)
    button:SetScript("OnLeave", function(self) if not self.active then self.text:SetTextColor(rgb(C.muted)) end end)
    tabButtons[tab.key] = button
end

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

-- Bouton discret : fond léger, texte doré, plus clair au survol ; icône optionnelle à gauche.
factories.flat = function(parent)
    local button = CreateFrame("Button", nil, parent)
    button.bg = button:CreateTexture(nil, "BACKGROUND")
    button.bg:SetAllPoints()
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetSize(14, 14)
    button.icon:SetPoint("LEFT", 7, 0)
    button.text = button:CreateFontString(nil, "OVERLAY")
    button.text:SetFontObject(F.small)
    button:SetScript("OnEnter", function(self)
        self.bg:SetColorTexture(1, 1, 1, 0.15)
        if self.tooltip then
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(self.tooltip[1], rgb(C.gold))
            if self.tooltip[2] then GameTooltip:AddLine(self.tooltip[2], 1, 1, 1, true) end
            GameTooltip:Show()
        end
    end)
    button:SetScript("OnLeave", function(self)
        self.bg:SetColorTexture(1, 1, 1, self.baseAlpha or 0.07)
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

local function difficultyColor(level)
    if level and GetQuestDifficultyColor then
        local c = GetQuestDifficultyColor(level)
        if c then return { c.r, c.g, c.b } end
    end
    return C.muted
end

local function money(copper)
    copper = copper or 0
    local gold, silver = math.floor(copper / 10000), math.floor((copper % 10000) / 100)
    if gold > 0 then return silver > 0 and (gold .. " po " .. silver .. " pa") or (gold .. " po") end
    if silver == 0 and copper > 0 then return math.floor(copper) .. " pc" end
    return silver .. " pa"
end

local function plural(count, word, words)
    return count .. " " .. (count > 1 and (words or (word .. "s")) or word)
end

-- « Les Paluns » est ici ; « Hurlevent / Forgefer » aussi quand on est à Hurlevent.
local function isHere(zone, here)
    return here ~= nil and zone ~= nil and (zone == here or zone:find(here, 1, true) ~= nil)
end

local function sameZone(a, b)
    return a ~= nil and b ~= nil and (a == b or a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil)
end

-- Sélections mémorisées par onglet.
local function selection(key) return ns.db.ui.sel[key] end
local function choose(key, value)
    ns.db.ui.sel[key] = value
    scrollTo(right, 0)
    render()
end

local function goTab(key)
    ns.db.ui.tab = key
    scrollTo(left, 0)
    scrollTo(right, 0)
    render()
end
ns.GoTab = goTab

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

local function hasPlace(place)
    return type(place) == "table" and (place.npc ~= nil or (place.map ~= nil and place.x ~= nil))
end

-- Bouton « Carte » ; renvoie la largeur occupée (0 si le lieu n'a pas de position).
local function mapButton(place, label, x, top, text, onBefore)
    if not hasPlace(place) then return 0 end
    return putButton(text or "Carte", function()
        if onBefore then onBefore() end
        openMap(place, label)
    end, x, top, { icon = MAP_ICON, tooltip = { "Voir sur la carte", "Épingle sur ta carte" .. (_G.TomTom and " et flèche TomTom." or ".") } })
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
    if isHere(place.zone, here) then table.insert(parts, hex(C.gold) .. "tu y es|r") end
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
            { icon = MAP_ICON, width = 74, tooltip = { "Voir sur la carte", "Épingle sur ta carte" .. (_G.TomTom and " et flèche TomTom." or ".") } })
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

-- Onglet Route : phases à gauche, détail de la phase choisie à droite -------------------------

-- Le trajet (phases sans `cote`) est numéroté et linéaire : une seule phase « Tu es ici »,
-- une seule « Ensuite ». Les phases à côté (donjons en groupe, quête de classe) ne sont pas numérotées.
local function routeContext()
    local me = ns.Me()
    local here = ns.NextStep(me)
    local ctx = { me = me, level = me.level, here = here, legs = {}, sides = {}, number = {}, fit = {}, gap = {}, behind = {},
        relayed = {}, fast = ns.FastActive(me) }
    local _, states = ns.LegStates(me)
    local passedHere = here == nil
    ctx.phases = ns.RoutePhases(me)
    for _, phase in ipairs(ctx.phases) do
        if ns.ForWho(phase, me) then
            ctx.fit[phase], ctx.gap[phase] = ns.PhaseFit(phase, me.level)
            if phase.cote then
                table.insert(ctx.sides, phase)
            else
                local state = states[phase]
                ctx.behind[phase] = state.behind
                ctx.relayed[phase] = state.relayed
                table.insert(ctx.legs, phase)
                ctx.number[phase] = #ctx.legs
                if passedHere and not ctx.upNext and phase ~= here and not state.skipped and not state.status.allDone then
                    ctx.upNext = phase
                end
                if phase == here then passedHere = true end
            end
        end
    end
    -- Le moment idéal de chaque donjon à venir : une étape du trajet, sans l'y intercaler. Seules
    -- comptent les étapes encore à faire : un moment déjà passé glisse sur la prochaine.
    ctx.moment, ctx.dungeonsAt = {}, {}
    local open = {}
    for _, leg in ipairs(ctx.legs) do
        local state = states[leg]
        if not (state.skipped or state.behind or state.status.allDone) then table.insert(open, leg) end
    end
    for _, side in ipairs(ctx.sides) do
        if side.cote == "groupe" and ctx.fit[side] ~= "depassee" and not ns.PhaseStatus(side, me).allDone then
            local leg, target = ns.DungeonMoment(side, open)
            if leg then
                ctx.moment[side] = { leg = leg, level = target }
                ctx.dungeonsAt[leg] = ctx.dungeonsAt[leg] or {}
                table.insert(ctx.dungeonsAt[leg], side)
            end
        end
    end
    return ctx
end

-- « Les Mortemines en groupe » → « Les Mortemines ».
local function dungeonName(side)
    return side.court or (side.title or "?"):gsub(" en groupe$", "")
end

local function phaseLook(phase, status, ctx)
    local fit, gap = ctx.fit[phase], ctx.gap[phase] or 0
    if status.allDone then return "Terminée", C.done end
    if phase.cote == "groupe" then
        if fit == "depassee" then return "Dépassée", C.muted end
        if fit == "tot" then return "En groupe, plus tard", C.muted end
        return "En groupe, à l'occasion", C.azure
    end
    if phase.cote then return "Quête de classe", C.azure end
    if phase == ctx.here then
        if fit == "tot" then return "Tu es ici, il te manque " .. plural(gap, "niveau", "niveaux"), C.late end
        return "Tu es ici", C.gold
    end
    if ctx.relayed[phase] then return "Passée en Ultra fast", C.muted end
    if fit == "depassee" then return "Dépassée", C.muted end
    if ctx.behind[phase] then return "Laissée", C.muted end
    if phase == ctx.upNext then return "Ensuite", C.ink end
    return "Plus tard", C.muted
end

-- Il manque des niveaux pour l'étape en cours : ce qui peut combler, d'après ton journal et tes sorties.
local function renderCatchUp(phase, gap, ctx)
    local xpState = ns.Safe("XP", ns.XPState)
    local top = beginCard()
    addText("Il te manque " .. plural(gap, "niveau", "niveaux") .. " pour cette étape.", F.heading, C.ink, 16, 4, cur.width - 32)
    if xpState and xpState.readyCount > 0 then
        addText(hex(C.gold) .. "Rends " .. plural(xpState.readyCount, "quête finie", "quêtes finies") .. "|r : +"
            .. xpState.ready .. " XP" .. (xpState.levelUpReady and ", de quoi passer un niveau." or "."),
            F.small, C.ink, 16, 3, cur.width - 32)
    end
    local elsewhere = ctx.journal and #ctx.journal.elsewhere or 0
    if elsewhere > 0 then
        addText("Ton journal a " .. plural(elsewhere, "quête", "quêtes") .. " hors de la route : c'est le bon moment.",
            F.small, C.ink, 16, 3, cur.width - 32)
    end
    for _, side in ipairs(ctx.sides) do
        if side.cote == "groupe" and ctx.fit[side] == "ok" and not ns.PhaseStatus(side, ctx.me).allDone then
            addText("En groupe à ton niveau : " .. side.title .. ".", F.small, C.ink, 16, 3, cur.width - 32)
            break
        end
    end
    addText("Sinon, l'onglet Quêtes liste ce que Questie voit autour de toi.", F.small, C.muted, 16, 2, cur.width - 32)
    endCard(top, C.late)
end

-- Quête finie dans le journal : à qui la rendre. Pas encore prise : qui la donne.
-- En cours : rien, Questie montre déjà les objectifs sur la carte.
local function questPlaces(step)
    local places = {}
    if not (ns.Questie and ns.Questie.QuestInfo) then return places end
    for _, questID in ipairs(ns.StepQuests(step)) do
        if not ns.QuestDone(questID) then
            local info = ns.Safe("quête Questie", function() return ns.Questie.QuestInfo(questID) end)
            if info then
                local inLog = ns.QuestInLog(questID)
                local complete = inLog and C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID)
                local npc = complete and info.finisherId or (not inLog and info.starterId) or nil
                if npc then
                    local who = ns.Questie.NpcName and ns.Safe("nom PNJ", function() return ns.Questie.NpcName(npc) end)
                    table.insert(places, {
                        npc = npc,
                        nom = (complete and "Rendre à " or "Prendre chez ") .. (who or "?"),
                        note = info.name,
                    })
                end
            end
        end
    end
    return places
end

-- Donjons : sur un donjon, l'étape du trajet où il tombe bien ; sur une étape, les donjons de ce moment-là.
local function renderDungeonMoment(phase, ctx)
    local moment = ctx.moment and ctx.moment[phase]
    if moment then
        addSpace(4)
        local top = beginCard()
        local leg = moment.leg
        local when = leg == ctx.here and "pendant ton étape actuelle"
            or ("pendant l'étape " .. (ctx.number[leg] or "?") .. " de ta route")
        addText("Moment idéal : vers le niveau " .. moment.level .. ", " .. when .. ".", F.small, C.azure, 16, 3, cur.width - 32)
        addText(leg.title .. hex(C.muted) .. "  ·  " .. (leg.when or "") .. "|r", F.body, C.ink, 16, 4, cur.width - 32)
        putButton("Voir l'étape", function() choose("route", leg.id) end, 16, cur.y)
        cur.y = cur.y + 26
        endCard(top, C.azure)
        return
    end
    local dungeons = ctx.dungeonsAt and ctx.dungeonsAt[phase]
    if not dungeons then return end
    addSpace(4)
    local top = beginCard()
    addText("Bon moment pour un donjon, si un groupe se monte :", F.small, C.azure, 16, 4, cur.width - 32)
    for _, side in ipairs(dungeons) do
        local rowTop = cur.y
        local range = side.range and ("niveaux " .. side.range[1] .. " à " .. side.range[2]) or ""
        putText(dungeonName(side) .. hex(C.muted) .. "  ·  " .. range .. "|r", F.body, C.ink, 16, rowTop + 4, cur.width - 110)
        putButton("Voir", function() choose("route", side.id) end, cur.width - 80, rowTop, { width = 64 })
        cur.y = rowTop + 26
    end
    endCard(top, C.azure)
end

-- Titres des phases du plan qu'une alternative remplace.
local function replacedTitles(alt)
    local titles = {}
    for _, id in ipairs(ns.Replaced(alt)) do
        for _, phase in ipairs(ns.plan.phases or {}) do
            if phase.id == id then table.insert(titles, phase.title) break end
        end
    end
    return titles
end

-- Zone au choix : la zone du plan et ses alternatives du même créneau, un bouton par zone.
-- Le choix ne vaut que pour ce perso : un reroll peut voir autre chose que le main.
local function renderZoneChoice(phase, ctx)
    if phase.cote then return end
    local options = ns.ZoneOptions(phase, ctx.me)
    if #options < 2 then return end
    local slot = ns.SlotOf(phase.id)
    section("Zone au choix")
    addText("Déjà vue avec un autre perso, ou envie d'ailleurs : une autre zone du même niveau prend cette place sur ta route.",
        F.small, C.muted, 0, 8)
    local instead = replacedTitles(phase)
    if #instead > 1 then
        addText(hex(C.gold) .. "Sur ta route à la place de :|r " .. table.concat(instead, ", ") .. ".", F.small, C.ink, 0, 8)
    end
    local buttonW = math.min(190, math.floor(cur.width * 0.5))
    for _, option in ipairs(options) do
        local active = option == phase
        local top = cur.y
        local instead = replacedTitles(option)
        local label, title, why = option.court or option.title, option.title, option.why
        local note = (option.when or "") .. (option.zone and ("  ·  " .. option.zone) or "")
        if #instead > 1 then
            why = (why and (why .. "\n\n") or "") .. "À la place de : " .. table.concat(instead, ", ") .. "."
            note = note .. "  ·  à la place de " .. #instead .. " étapes"
        end
        -- Sur une zone qui remplace plusieurs étapes, revenir en arrière rend toutes ces étapes, pas
        -- seulement la première : le bouton le dit.
        local planSteps = #instead == 0 and replacedTitles(phase) or {}
        if #planSteps > 1 then
            label, title = "Route du plan", "Route du plan"
            why = "Reprendre les étapes du plan : " .. table.concat(planSteps, ", ") .. "."
            note = "reprend " .. #planSteps .. " étapes du plan"
        end
        putButton(label, function()
            ns.SetZone(slot, option.id)
            choose("route", option.id)
        end, 0, top, {
            active = active,
            color = active and C.gold or C.ink,
            width = buttonW,
            tooltip = { title, why },
        })
        if active then note = hex(C.gold) .. "Sur ta route|r" .. hex(C.muted) .. "  ·  " .. note .. "|r" end
        putText(note, F.small, C.muted, buttonW + 10, top + 5, cur.width - buttonW - 10)
        cur.y = top + 28
    end
    addSpace(2)
end

local function renderPhaseDetail(phase, ctx)
    local status = ns.PhaseStatus(phase)
    local statusText, color = phaseLook(phase, status, ctx)
    eyebrow(hex(color) .. statusText .. "|r" .. hex(C.muted) .. "  ·  " .. (phase.when or "") .. "  ·  " .. (phase.zone or "") .. "|r")
    heading(ctx.number[phase] and (ctx.number[phase] .. ". " .. phase.title) or phase.title)
    local total = status.total
    local barTop = cur.y + 2
    rect(0, barTop, 160, 4, C.road, 1, "BORDER")
    if status.doneCount > 0 then rect(0, barTop, 160 * status.doneCount / math.max(total, 1), 4, C.done, 1, "ARTWORK") end
    putText(status.doneCount .. " sur " .. total, F.small, C.muted, 172, barTop - 5, 100)
    cur.y = barTop + 16
    if phase.why then addText(phase.why, F.body, C.muted, 0, 6) end
    local fit, gap = ctx.fit[phase], ctx.gap[phase] or 0
    if not status.allDone and ctx.relayed[phase] then
        addSpace(4)
        local top = beginCard()
        addText("Passée en Ultra fast : tu as monté ces niveaux sur la route rapide, la route normale reprend à ton niveau. "
            .. "Ses étapes restent là si l'envie te prend.", F.small, C.muted, 16, 2, cur.width - 32)
        endCard(top, C.hairline)
    elseif not status.allDone and fit ~= "depassee" and ctx.behind[phase] then
        addSpace(4)
        local top = beginCard()
        addText("Laissée derrière toi : tu as déjà bouclé la suite du trajet, la route n'y revient pas. "
            .. "Ses étapes restent là si l'envie te prend.", F.small, C.muted, 16, 2, cur.width - 32)
        endCard(top, C.hairline)
    elseif not status.allDone and fit == "depassee" then
        addSpace(4)
        local top = beginCard()
        addText("Dépassée de " .. plural(gap, "niveau", "niveaux") .. " : ses quêtes ne te rapportent presque plus d'XP, "
            .. "la route passe à la suite. Tu peux quand même la finir pour l'histoire.", F.small, C.muted, 16, 2, cur.width - 32)
        endCard(top, C.hairline)
    elseif ctx.here == phase and fit == "tot" then
        addSpace(4)
        renderCatchUp(phase, gap, ctx)
    end
    -- Route rapide : comment rejoindre la zone, tant qu'aucune quête n'y est rendue.
    -- Les étapes du trajet (`voyage`) numérotées, celles déjà faites cochées (point de vol, foyer).
    if (phase.trajet or phase.voyage) and status.doneCount == 0 and not status.allDone then
        addSpace(4)
        local top = beginCard()
        addText(hex(C.gold) .. "Pour y aller|r", F.small, C.ink, 16, 3, cur.width - 32)
        if phase.trajet then addText(phase.trajet, F.small, C.muted, 16, 4, cur.width - 32) end
        for index, leg in ipairs(phase.voyage or {}) do
            local done = ns.LegDone and ns.LegDone(leg)
            local mark = done and ("|T" .. CHECKMARK .. ":12|t ") or (index .. ". ")
            addText(mark .. leg.texte .. (leg.note and (hex(C.muted) .. " · " .. leg.note .. "|r") or ""),
                F.small, done and C.muted or C.ink, 22, 2, cur.width - 38)
        end
        endCard(top, C.gold)
    end
    renderDungeonMoment(phase, ctx)
    renderZoneChoice(phase, ctx)
    section("Étapes")
    local detailShown = false
    for stepIndex, step in ipairs(phase.steps) do
        local s = status.statuses[stepIndex]
        if not s.hidden then
            local label = step.label
            if s.auto then
                label = label .. hex(C.done) .. "  validée par tes quêtes|r"
            elseif s.progress then
                label = label .. hex(C.azure) .. "  dans ton journal|r"
            elseif step.option and not s.done then
                label = label .. hex(C.muted) .. "  facultatif|r"
            end
            addCheck(label, s.done, not s.auto, function(checked)
                ns.SetManual(step.id, checked)
            end, nil, 0)
            -- Seul le détail de la prochaine étape obligatoire s'affiche ; une étape facultative garde le sien.
            if not s.done and (step.option or not detailShown) then
                if step.detail then addText(step.detail, F.body, C.muted, 26, 6, cur.width - 26) end
                for _, place in ipairs(step.ou or {}) do
                    cur.y = cur.y + 2
                    placeRow(place, step.label)
                end
                -- Les PNJ des quêtes de l'étape, d'après Questie : qui la donne, ou à qui la rendre.
                for _, place in ipairs(questPlaces(step)) do
                    cur.y = cur.y + 2
                    placeRow(place, step.label)
                end
                if not step.option then detailShown = true end
                addSpace(4)
            end
        end
    end
    -- Les quêtes du journal que la route ne cite pas mais qui se rendent ou se jouent ici.
    local extra = ctx.journal and ctx.journal.byPhase[phase.id]
    if extra and #extra > 0 then
        section("Aussi dans ton journal")
        for _, item in ipairs(extra) do
            local quest = item.quest
            if quest.complete and quest.finisherId then
                cur.y = cur.y + 2
                placeRow({ npc = quest.finisherId, map = item.map, zone = ns.MapName(item.map),
                    nom = "Rendre à " .. (quest.finisher or "?"), note = quest.title }, quest.title)
            else
                local state = quest.complete and (hex(C.done) .. "finie|r") or (hex(C.muted) .. "en cours|r")
                addText(quest.title .. "  " .. state, F.body, C.ink, 14, 5, cur.width - 14)
            end
        end
    end
    if ctx.here == phase then
        local talentLevel, talent = ns.NextTalent()
        if talent then
            addSpace(10)
            local top = beginCard()
            addText("Prochain talent, au niveau " .. talentLevel, F.small, C.azure, 16, 3)
            addText(talent, F.heading, C.ink, 16, 2)
            endCard(top, C.azure)
        end
    end
end

local function renderCapSummary()
    local level = UnitLevel("player")
    eyebrow("Niveau " .. level .. " sur 60")
    heading("Cap sur 60")
    addText("Métiers montés, monture, et tout le reste du monde à voir. Pas de course.", F.body, C.muted, 0, 12)
    local objectifs, notLearned = ns.Objectifs()
    for _, objectif in ipairs(objectifs) do
        local items, focus = ns.RouteState(objectif)
        local skill = objectif.skill and ns.Skill(objectif.skill)
        local nextItem = focus and items[focus]
        local top = beginCard()
        addText(objectif.titre, F.heading, C.ink, 16, 3, cur.width - 140)
        if skill then putText((skill.rank or 0) .. " / " .. (skill.max or 0), F.small, C.muted, cur.width - 120, top + 14, 104, "RIGHT") end
        if nextItem then
            local tag = nextItem.status.now and (hex(C.gold) .. "Maintenant : |r") or (hex(C.muted) .. "Ensuite : |r")
            local hint = nextItem.palier.gisement and ns.Safe("gisements", function() return ns.FarmHint(objectif) end)
            addText(tag .. nextItem.palier.label .. (hint and (hex(C.muted) .. "  ·  " .. hint.zone.zone .. "|r") or ""),
                F.body, C.ink, 16, 2, cur.width - 32)
        else
            addText("Tout est fait.", F.body, C.done, 16, 2)
        end
        endCard(top, nextItem and nextItem.status.now and C.gold or C.hairline)
    end
    if #notLearned > 0 then
        local names = {}
        for _, objectif in ipairs(notLearned) do table.insert(names, objectif.skill) end
        addText("Pas appris sur ce perso : " .. table.concat(names, ", ") .. ".", F.small, C.muted, 0, 10)
    end
    putButton("Ouvrir les métiers", function() goTab("metiers") end, 0, cur.y)
    addSpace(30)
end

local function phaseNode(phase, ctx, selected)
    local status = ns.PhaseStatus(phase)
    local statusText, color = phaseLook(phase, status, ctx)
    local extra = ctx.journal and ctx.journal.byPhase[phase.id]
    local journalTag = (extra and #extra > 0) and (" · " .. #extra .. " du journal") or ""
    -- Le choix de zone ne se signale que sur une phase encore devant soi.
    local ahead = not status.allDone and statusText ~= "Dépassée" and statusText ~= "Laissée"
    local choiceTag = (ahead and not phase.cote and #ns.ZoneOptions(phase, ctx.me) > 1) and " · zone au choix" or ""
    local dungeonTag = ""
    local moment = ctx.moment and ctx.moment[phase]
    if moment and ctx.number[moment.leg] then
        dungeonTag = " · idéal à l'étape " .. ctx.number[moment.leg]
    end
    local dungeons = ctx.dungeonsAt and ctx.dungeonsAt[phase]
    if dungeons then
        local names = {}
        for _, side in ipairs(dungeons) do table.insert(names, dungeonName(side)) end
        dungeonTag = hex(C.azure) .. " · donjon : " .. table.concat(names, ", ") .. "|r"
    end
    return {
        title = phase.title,
        meta = hex(color) .. statusText .. "|r · " .. (phase.when or "") .. journalTag .. choiceTag .. dungeonTag,
        icon = phase.icon and (ICON .. phase.icon),
        color = color,
        number = ctx.number[phase] and tostring(ctx.number[phase]) or nil,
        done = status.allDone,
        here = ctx.here == phase,
        dim = statusText == "Plus tard" or statusText == "Dépassée" or statusText == "Laissée",
        -- La sélection suit le créneau : changer de zone garde la phase ouverte.
        selected = ns.Covers(phase, selected) or ns.Covers(phase, ns.SlotOf(selected)),
        onClick = function() choose("route", phase.id) end,
    }
end

-- Là où tu es, quand ce n'est pas l'étape en cours : quêtes à rendre et formations dues ici.
local function renderHere(map)
    local things = ns.ThingsHere(map)
    eyebrow("Là où tu es")
    heading(ns.MapName(map) or ns.Zone() or "Ici")
    if #things == 0 then
        addText("Rien à rendre ni à apprendre ici.", F.body, C.muted)
        return
    end
    for _, thing in ipairs(things) do
        local name = thing.kind == "rendre" and ("Rendre à " .. (thing.who or "?")) or thing.label
        local note = thing.kind == "rendre" and thing.label or (thing.who and ("chez " .. thing.who) or nil)
        local place = thing.place
        placeRow({ npc = place.npc, map = place.map, x = place.x, y = place.y, zone = ns.MapName(map), nom = name, note = note }, name)
    end
end

local function renderLive(ctx)
    local xpState = ns.Safe("XP", ns.XPState)
    local gold = ns.Safe("or", ns.GoldState)
    local width = cur.width - 32
    local top = beginCard()
    if xpState and xpState.xpMax > 0 and ctx.level < 60 then
        local barTop = cur.y + 2
        local fill = math.min(xpState.xp / xpState.xpMax, 1)
        local withReady = math.min((xpState.xp + xpState.ready) / xpState.xpMax, 1)
        rect(16, barTop, width, 6, C.road, 1, "BORDER")
        if withReady > fill then rect(16, barTop, width * withReady, 6, C.gold, 0.35, "ARTWORK", 0) end
        rect(16, barTop, math.max(width * fill, 1), 6, C.gold, 1, "ARTWORK", 1)
        cur.y = barTop + 13
        local line = math.floor(fill * 100) .. " % vers le niveau " .. (ctx.level + 1)
        if xpState.readyCount > 0 then line = line .. hex(C.gold) .. "  ·  +" .. xpState.ready .. " XP à rendre|r" end
        addText(line, F.small, C.ink, 16, 3, width)
        if xpState.levelUpReady then
            addText("Rends tes quêtes finies : tu passes niveau " .. (ctx.level + 1) .. ".", F.small, C.gold, 16, 3, width)
        end
    end
    if gold then
        local line = "Or : " .. money(gold.money)
        if gold.session and gold.session ~= 0 then
            line = line .. hex(C.muted) .. "  ·  " .. (gold.session > 0 and "+" or "-") .. money(math.abs(gold.session)) .. " cette session|r"
        end
        addText(line, F.small, C.ink, 16, 3, width)
        if gold.goal then
            local eta = gold.eta and (", dans " .. ns.Duration(gold.eta) .. " à ce rythme") or ""
            addText("Prochain cap : " .. gold.goal.label .. eta, F.small, C.muted, 16, 2, width)
        end
    end
    endCard(top, C.hairline)
end

-- Ultra fast : une case pour passer sur la route rapide, et le niveau où elle rend la main à la route
-- normale. Le réglage vaut pour ce perso seulement.
local function renderFastToggle(ctx)
    if #(ns.plan.rapide or {}) == 0 then return end
    local settings = ns.FastSettings(ctx.me)
    local width = cur.width - 32
    local top = beginCard()
    addCheck("Ultra fast", settings.on, true, function(checked) ns.SetFast(checked) end,
        ctx.fast and C.gold or C.ink, 12, width)
    if not settings.on then
        addText("Une route pour monter vite : les zones qui paient le plus d'XP de quêtes dans Forever, sans détour "
            .. "ni élite. Pratique pour un reroll ; décoche quand tu veux.", F.small, C.muted, 16, 4, width)
    else
        local target = settings.cible
        local line
        if ctx.fast then
            line = target and ("S'arrête au niveau " .. target .. ", puis la route normale reprend.")
                or "Jusqu'au niveau 60."
        else
            line = "Fini au niveau " .. target .. " : la route normale a repris à ton niveau."
        end
        addText(line, F.small, ctx.fast and C.ink or C.muted, 16, 4, width)
        local rowTop = cur.y + 2
        local lowest = math.min(ctx.level + 1, 59)
        local x = 16
        x = x + putButton("-", function() ns.SetFastTarget(math.max(lowest, (target or 60) - 1)) end, x, rowTop,
            { width = 28, tooltip = { "Niveau cible", "Un niveau de moins avant de repasser en route normale." } }) + 6
        x = x + putButton("+", function() ns.SetFastTarget(target and target + 1 or nil) end, x, rowTop,
            { width = 28, tooltip = { "Niveau cible", "Un niveau de plus." } }) + 6
        putButton("Jusqu'à 60", function() ns.SetFastTarget(nil) end, x, rowTop,
            { active = target == nil, color = target == nil and C.gold or C.ink })
        cur.y = rowTop + 30
        if ctx.fast then
            local guide = settings.guide ~= false
            addCheck("Flèche de guidage", guide, true, function(checked) ns.SetGuideOption("guide", checked) end,
                guide and C.ink or C.muted, 12, width)
            addCheck("Cacher le suivi Questie (il revient à l'arrêt)", settings.questie ~= false, guide,
                function(checked) ns.SetGuideOption("questie", checked) end, C.muted, 12, width)
        end
    end
    endCard(top, ctx.fast and C.gold or C.hairline)
end

-- Ultra fast : la tournée du hub en cours, geste par geste, dans l'ordre le plus court.
local function renderGestureTour(ctx)
    if not ctx.fast or not ns.HubGestures then return end
    local hub = ns.Safe("guidage", ns.HubGestures)
    if not hub then return end
    local width = cur.width - 32
    local top = beginCard()
    addText(hex(C.gold) .. "Dans l'ordre|r · " .. (hub.step.label or "hub"), F.heading, C.ink, 16, 6, width)
    local tour = ns.GestureTour(hub, ns.PlayerSpot())
    if #tour == 0 then
        addText("Rien de prenable pour l'instant : un niveau ou la quête d'avant manque.", F.small, C.muted, 16, 4, width)
    end
    for index, item in ipairs(tour) do
        local gesture = item.gesture
        local look = ns.GESTURE_LOOK[gesture.kind]
        local where = ns.GestureWhere(gesture, item.point)
        if gesture.timed then
            where = (where and (where .. " · ") or "") .. hex(C.alert) .. "chrono " .. ns.ChronoText(ns.ChronoLeft(gesture)) .. "|r"
        elseif item.detour then
            where = (where and (where .. " · ") or "") .. hex(C.done) .. ns.DetourText(item.detour) .. "|r"
        end
        addText(string.format("%s%d. %s|r  %s%s", hex(C[look[2]]), index, look[1], gesture.name,
            where and (hex(C.muted) .. " · " .. where .. "|r") or ""), F.small, index == 1 and C.ink or C.muted, 16, 3, width)
    end
    local first = tour[1]
    if first and first.point and first.point.map then
        cur.y = cur.y + 4
        putButton("Carte", function() ns.ShowOnMap(first.point, first.gesture.name) end, 16, cur.y,
            { icon = MAP_ICON, width = 74, tooltip = { "Premier geste", "Épingle sur ta carte" .. (_G.TomTom and " et flèche TomTom." or ".") } })
        cur.y = cur.y + 28
    end
    endCard(top, C.azure)
end

local function renderRoute()
    local ctx = routeContext()
    if ctx.me.profil == "mule" then
        use(left)
        eyebrow("Profil mule")
        addText("Pas de route pour ce perso : les sacs, l'or et les métiers suffisent.", F.body, C.muted, 0, 10)
        putButton("Lui donner une route", function() ns.SetProfil("route") end, 0, cur.y)
        cur.y = cur.y + 32
        renderLive(ctx)
        use(right)
        renderCapSummary()
        return
    end
    ctx.journal = ns.Safe("journal → route", ns.JournalOnRoute)
    local level = UnitLevel("player")
    local map = ns.CurrentMap()
    local offRoute = ctx.here ~= nil and map ~= nil and ctx.here.maps ~= nil and not ns.PhaseHasMap(ctx.here, map)
    local selected = selection("route")
    -- Une phase choisie sur l'autre route (Ultra fast coché ou décoché depuis) n'est plus là.
    local known = selected == "cap60" or selected == "ici"
    for _, phase in ipairs(ctx.phases) do
        if selected and (ns.Covers(phase, selected) or ns.Covers(phase, ns.SlotOf(selected))) then known = true break end
    end
    if not selected or not known or (selected == "ici" and not offRoute) then
        selected = ctx.here and ctx.here.id or "cap60"
    end

    use(left)
    eyebrow(ctx.fast and "Ta route · Ultra fast" or "Ta route")
    addText("Niveau " .. level .. " · " .. (ns.Zone() or "?"), F.small, C.muted, 0, 10)
    renderFastToggle(ctx)
    renderGestureTour(ctx)
    renderLive(ctx)
    -- Hors de l'étape en cours : la route ne t'oublie pas, elle dit ce qu'il y a ici.
    if offRoute then
        local things = ns.Safe("autour de toi", function() return ns.ThingsHere(map) end, {}) or {}
        local top = beginCard()
        addText("Tu es à " .. (ns.MapName(map) or ns.Zone() or "?") .. ", hors de l'étape en cours.", F.small, C.ink, 16, 4, cur.width - 32)
        for _, leg in ipairs(ctx.legs) do
            if leg ~= ctx.here and ctx.fit[leg] ~= "depassee" and not ctx.behind[leg] and ns.PhaseHasMap(leg, map)
                and not ns.PhaseStatus(leg).allDone then
                addText("Ta route y repasse à l'étape " .. ctx.number[leg] .. " : " .. leg.title .. ".", F.small, C.muted, 16, 4, cur.width - 32)
                break
            end
        end
        if #things > 0 then
            addText(hex(C.gold) .. #things .. " chose" .. (#things > 1 and "s" or "") .. " à faire ici|r", F.heading, C.ink, 16, 6, cur.width - 32)
            putButton("Voir", function() choose("route", "ici") end, 16, cur.y)
            cur.y = cur.y + 28
        else
            addText("Rien à rendre ni à apprendre ici : profite du paysage.", F.small, C.muted, 16, 2, cur.width - 32)
        end
        endCard(top, #things > 0 and C.gold or C.hairline)
    end
    local nodes = {}
    for _, phase in ipairs(ctx.legs) do
        table.insert(nodes, phaseNode(phase, ctx, selected))
    end
    table.insert(nodes, {
        title = "Cap sur 60",
        meta = "Métiers, destrier, le monde",
        icon = FINAL_ICON,
        color = level >= 60 and C.done or C.gold,
        number = "60",
        done = level >= 60,
        selected = selected == "cap60",
        onClick = function() choose("route", "cap60") end,
    })
    drawNodes(nodes)

    if #ctx.sides > 0 then
        addSpace(8)
        eyebrow("À côté de la route")
        addText("Pas des étapes du trajet : des sorties en groupe et tes quêtes de classe, quand l'occasion vient.",
            F.small, C.muted, 0, 10)
        local sideNodes = {}
        for _, phase in ipairs(ctx.sides) do
            table.insert(sideNodes, phaseNode(phase, ctx, selected))
        end
        drawNodes(sideNodes, true)
    end

    use(right)
    if selected == "cap60" then
        renderCapSummary()
        return
    end
    if selected == "ici" then
        renderHere(map)
        return
    end
    local selectedSlot = ns.SlotOf(selected)
    for _, phase in ipairs(ctx.phases) do
        if (ns.Covers(phase, selected) or ns.Covers(phase, selectedSlot)) and ns.ForWho(phase, ctx.me) then
            renderPhaseDetail(phase, ctx)
            return
        end
    end
    renderCapSummary()
end

-- Onglet Métiers : une pastille par métier, la route du métier, le détail de l'étape ----------

local function objectifIcon(objectif)
    return ICON .. (objectif.icon or OBJ_ICON[objectif.id] or "INV_Misc_Note_01")
end

local function shortName(objectif)
    return objectif.court or objectif.skill or (objectif.titre or "?"):gsub("%s*%(facultatif%)", "")
end

local function stepIcon(objectif, palier, status)
    if status.kind == "recolte" or status.kind == "artisanat" then return objectifIcon(objectif) end
    return ICON .. (palier.icon or STEP_ICON[status.kind] or "INV_Misc_Note_01")
end

-- Étiquette et couleur d'une étape : c'est ce que l'œil doit attraper en premier.
local function stepLook(status)
    if status.done then return "Fait", C.done end
    if status.kind == "or" then
        if status.focus then return "Prochain cap", C.gold end
        return "Plus tard", C.muted
    end
    if status.now then return "Maintenant", C.gold end
    if status.capped then return "Bloqué par ton plafond", C.late end
    if status.current then return "Tu es ici", C.gold end
    if status.ready and not status.band then return "Possible", C.azure end
    return "Plus tard", C.muted
end

local function stepMeta(objectif, palier, status)
    local parts = {}
    if status.band then
        table.insert(parts, palier.de .. "-" .. palier.a)
    elseif palier.po then
        table.insert(parts, money(palier.po * 10000))
    elseif palier.max then
        table.insert(parts, "plafond " .. palier.max)
    elseif palier.requis and objectif.skill then
        table.insert(parts, objectif.skill .. " " .. palier.requis)
    end
    if palier.level then table.insert(parts, "niv. " .. palier.level) end
    if palier.zone then table.insert(parts, palier.zone) end
    return table.concat(parts, " · ")
end

local function renderBand(objectifs, selectedId)
    use(bandCanvas)
    local width = cur.width
    local count = #objectifs
    local moneyW, gap = 104, 8
    local chipW = math.floor((width - moneyW - gap * (count - 1)) / math.max(count, 1))
    if chipW < 108 then
        moneyW = 0
        chipW = math.floor((width - gap * (count - 1)) / math.max(count, 1))
    end
    local level = UnitLevel("player")
    for index, objectif in ipairs(objectifs) do
        local chip = acquire("chip")
        local selected = objectif.id == selectedId
        chip:SetSize(chipW, 46)
        chip:SetPoint("TOPLEFT", cur.content, "TOPLEFT", (index - 1) * (chipW + gap), -10)
        if chip.SetBackdropColor then
            chip:SetBackdropColor(1, 1, 1, selected and 0.08 or 0.04)
            chip:SetBackdropBorderColor(C.gold[1], C.gold[2], C.gold[3], selected and 0.55 or 0)
        end
        chip.icon:SetTexture(objectifIcon(objectif))
        local facultatif = objectif.facultatif or (objectif.titre or ""):find("facultatif", 1, true) ~= nil
        chip.icon:SetDesaturated(facultatif and not selected)
        chip.name:SetText(shortName(objectif))
        chip.name:SetWidth(chipW - 52)
        chip.name:SetTextColor(rgb(selected and C.gold or (facultatif and C.muted or C.ink)))
        local skill = objectif.skill and ns.Skill(objectif.skill)
        local items = ns.RouteState(objectif)
        local nowCount = 0
        for _, item in ipairs(items) do if item.status.now then nowCount = nowCount + 1 end end
        local sub, ratio
        if objectif.cibleOr then
            local copper = ns.Safe("or", GetMoney, 0) or 0
            sub = math.floor(copper / 10000) .. " / " .. objectif.cibleOr .. " po"
            ratio = copper / (objectif.cibleOr * 10000)
        elseif objectif.skill then
            sub = skill and ((skill.rank or 0) .. " / " .. (skill.max or 0)) or "pas appris"
            ratio = skill and (skill.rank or 0) / (objectif.cible or 300) or 0
        else
            local target = 60
            for _, item in ipairs(items) do
                if not item.status.done and item.palier.level then target = item.palier.level break end
            end
            sub = "niv. " .. level .. " / " .. target
            ratio = level / target
        end
        if nowCount > 0 then sub = sub .. hex(C.gold) .. " · " .. nowCount .. " à faire|r" end
        chip.sub:SetText(sub)
        chip.sub:SetWidth(chipW - 52)
        chip.sub:SetTextColor(rgb(C.muted))
        local barW = chipW - 56
        chip.track:ClearAllPoints()
        chip.track:SetPoint("BOTTOMLEFT", chip, "BOTTOMLEFT", 46, 7)
        chip.track:SetWidth(barW)
        chip.track:SetColorTexture(rgb(C.road))
        chip.fill:ClearAllPoints()
        chip.fill:SetPoint("BOTTOMLEFT", chip, "BOTTOMLEFT", 46, 7)
        chip.fill:SetWidth(math.max(1, barW * clamp(ratio, 0, 1)))
        chip.fill:SetColorTexture(rgb(nowCount > 0 and C.gold or C.done))
        chip:SetScript("OnClick", function() choose("metiers", objectif.id) end)
        chip:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:AddLine(objectif.titre, rgb(C.gold))
            if objectif.pourquoi then GameTooltip:AddLine(objectif.pourquoi, 1, 1, 1, true) end
            GameTooltip:Show()
        end)
        chip:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    if moneyW > 0 then
        local copper = ns.Safe("or", GetMoney, 0) or 0
        putText(money(copper), F.heading, C.gold, width - moneyW, 16, moneyW, "RIGHT")
        putText("en poche", F.small, C.muted, width - moneyW, 36, moneyW, "RIGHT")
    end
end

local function tierRail(objectif, skill)
    local cible = objectif.cible or 300
    local width = cur.width - 8
    local top = cur.y + 4
    local level = UnitLevel("player")
    local ratio, ticks = 0, {}
    if objectif.cibleOr then
        local copper = ns.Safe("or", GetMoney, 0) or 0
        ratio = copper / (objectif.cibleOr * 10000)
        for _, palier in ipairs(objectif.paliers or {}) do
            if palier.po then
                table.insert(ticks, { at = palier.po / objectif.cibleOr, label = palier.po .. " po", reached = copper >= palier.po * 10000 })
            end
        end
    elseif objectif.skill then
        ratio = skill and (skill.rank or 0) / cible or 0
        for _, tier in ipairs(TIERS) do
            table.insert(ticks, { at = tier[1] / cible, label = tostring(tier[1]), reached = skill ~= nil and (skill.max or 0) >= tier[1] })
        end
    else
        ratio = level / 60
        for _, mark in ipairs({ 20, 40, 60 }) do
            table.insert(ticks, { at = mark / 60, label = "niv. " .. mark, reached = level >= mark })
        end
    end
    rect(0, top, width, 5, C.road, 1, "BORDER")
    if ratio > 0 then rect(0, top, width * clamp(ratio, 0, 1), 5, C.gold, 1, "ARTWORK") end
    -- Tous les repères ont leur trait ; une étiquette trop proche de la précédente se tait.
    local lastLabel = -math.huge
    for _, tick in ipairs(ticks) do
        local tx = width * tick.at
        local color = tick.reached and C.done or C.muted
        rect(tx - 1, top - 4, 2, 13, color, 0.9, "ARTWORK")
        if tx - lastLabel >= 44 then
            putText(tick.label, F.tiny, color, clamp(tx - 25, 0, width - 50), top + 12, 50, "CENTER")
            lastLabel = tx
        end
    end
    cur.y = top + 30
end

local function everyMinutes(rate)
    local minutes = 1 / rate
    if minutes < 1.5 then return "un filon par minute" end
    return "un filon toutes les " .. math.floor(minutes + 0.5) .. " min"
end

-- Où miner maintenant : les trois meilleures zones pour ton rang, avec leur meilleur amas.
local function renderFarm(objectif)
    local data = ns.plan.gisements
    local skill = objectif.skill and ns.Skill(objectif.skill)
    if not (data and skill and objectif.skill == data.metier) then return end
    local map = ns.CurrentMap()
    local best = ns.Safe("gisements", function() return ns.BestFarm(skill.rank or 0, UnitLevel("player"), map) end) or {}
    section("Où miner maintenant")
    if #best == 0 then
        addText("Aucun amas connu ne te fait monter à ce rang.", F.body, C.muted, 0, 4)
        return
    end
    local shownHere = false
    for index = 1, math.min(3, #best) do
        local option = best[index]
        local parts = {}
        if index == 1 then table.insert(parts, hex(C.gold) .. "le meilleur pour toi|r") end
        table.insert(parts, "amas de " .. option.amas.n .. " filons")
        table.insert(parts, math.floor(option.share * 100 + 0.5) .. " % te font monter"
            .. (option.main and (", surtout " .. (option.main.court or option.main.nom)) or ""))
        for _, reason in ipairs(option.reasons or {}) do table.insert(parts, reason) end
        if option.rate then table.insert(parts, "ta mesure : " .. everyMinutes(option.rate)) end
        if option.here then shownHere = true end
        placeRow({
            nom = option.zone.zone, zone = option.zone.zone,
            map = option.zone.map, x = option.amas.x, y = option.amas.y,
            note = table.concat(parts, " · "),
        })
    end
    -- Là où tu es, si ta mesure l'a fait sortir du classement : dis-le, c'est la raison du changement.
    local rate, samples
    if map then rate, samples = ns.MeasuredRate(map) end
    if rate and not shownHere then
        addText(string.format("Ici (%s) : %s sur tes %d derniers, la zone est trop disputée en ce moment.",
            ns.MapName(map) or "ta zone", everyMinutes(rate), math.floor(samples + 0.5)), F.small, C.late, 0, 4)
    end
    addText("Classé pour ton rang, ton niveau et ta route. Chaque filon miné mesure le temps qui le sépare du précédent : "
        .. "une zone bondée descend d'elle-même.", F.small, C.muted, 0, 4)
end

local function renderStepDetail(objectif, items, index)
    local item = items[index]
    if not item then
        heading("Tout est fait")
        addText("Plus rien sur cette route. Profite.", F.body, C.muted)
        return
    end
    local palier, status = item.palier, item.status
    local skill = status.skill
    local level = UnitLevel("player")
    local copper = ns.Safe("or", GetMoney, 0) or 0
    local look, color = stepLook(status)
    eyebrow((STEP_KIND[status.kind] or "Étape") .. "  ·  " .. hex(color) .. look .. "|r")
    heading(palier.label)

    -- Prérequis en pastilles : vert si c'est bon, orange sinon.
    local needs = {}
    if status.band then
        table.insert(needs, { text = "Rang " .. palier.de .. " à " .. palier.a, color = C.muted })
    end
    if palier.requis and objectif.skill then
        local ok = skill ~= nil and (skill.rank or 0) >= palier.requis
        table.insert(needs, { text = objectif.skill .. " " .. palier.requis, color = ok and C.done or C.late })
    end
    if palier.level then table.insert(needs, { text = "Niveau " .. palier.level, color = level >= palier.level and C.done or C.late }) end
    if palier.gold and palier.gold > 0 then
        table.insert(needs, { text = money(palier.gold * 10000), color = copper >= palier.gold * 10000 and C.done or C.late })
    end
    if palier.max then table.insert(needs, { text = "Plafond " .. palier.max, color = C.muted }) end
    if palier.po then
        table.insert(needs, { text = money(copper) .. " / " .. palier.po .. " po", color = copper >= palier.po * 10000 and C.done or C.late })
    end
    pills(needs)

    -- La bourse se remplit d'abord avec ce qui dort dans tes sacs.
    if objectif.cibleOr and not status.done then
        local bag = ns.Safe("sacs", ns.SortBags)
        if bag then
            local top = cur.y
            putText("Dans tes sacs : " .. money(bag.totals.hv + bag.totals.marchand) .. " à vendre", F.body, C.ink, 0, top + 4, cur.width - 110)
            putButton("Voir le sac", function() goTab("sac") end, cur.width - 100, top, { width = 96 })
            cur.y = top + 32
        end
    end

    if status.capped then
        local top = beginCard()
        addText("Tu plafonnes à " .. ((skill and skill.max) or "?") .. " : cette tranche ne rapporte plus rien tant que tu ne t'es pas formé.",
            F.body, C.late, 16, 6, cur.width - 32)
        for _, other in ipairs(items) do
            if other.status.kind == "formation" and not other.status.done then
                putButton("Voir la formation", function() choose("metier-" .. objectif.id, other.palier.id) end, 16, cur.y)
                cur.y = cur.y + 26
                break
            end
        end
        endCard(top, C.late)
    end

    if palier.detail then addText(palier.detail, F.body, C.ink, 0, 8) end
    if palier.forever then addText("Propre à Forever.", F.small, C.azure, 0, 6) end

    local recette = palier.recette
    if recette and recette.nom then
        section("Recette")
        local top = beginCard()
        addText(recette.nom .. (recette.fois and ("  ×" .. recette.fois) or ""), F.heading, C.ink, 16, 5, cur.width - 32)
        for _, compo in ipairs(recette.compos or {}) do
            -- Ce que tes sacs contiennent déjà face à tout ce que la tranche va manger.
            local counter = ""
            if not status.done then
                local need = (compo.qte or 1) * (recette.fois or 1)
                local counts = ns.Safe("sacs", function() return { ns.BagCount(compo.nom) } end)
                if counts then
                    local have, raw, kind = counts[1], counts[2], counts[3]
                    counter = hex(have >= need and C.done or C.muted) .. "  ·  " .. have .. " / " .. need .. "|r"
                    if raw > 0 and have < need then
                        local source = kind == "tissu" and " avec ton tissu" or " en minerai"
                        counter = counter .. hex(C.muted) .. " (+" .. raw .. source .. ")|r"
                    end
                end
            end
            addText((compo.qte or 1) .. " × " .. compo.nom .. counter, F.body, C.muted, 16, 2, cur.width - 32)
        end
        endCard(top, C.hairline)
    end

    if palier.gisement and not status.done then renderFarm(objectif) end

    if palier.ou and #palier.ou > 0 then
        section(palier.ouTitre or "Où")
        for _, place in ipairs(palier.ou) do placeRow(place, palier.label) end
    end

    addSpace(6)
    if status.auto then
        addText(hex(C.done) .. "Validé automatiquement|r par ton métier ou ton niveau.", F.small, C.muted, 0, 6)
    else
        local manual = ns.ManualState(status.id)
        local hint = (status.band or palier.max) and " (se cochera seul quand ton métier y sera)" or ""
        addCheck("C'est fait" .. hint, manual ~= nil and manual.done, true, function(checked)
            ns.SetManual(status.id, checked)
        end, nil, 0)
    end

    for nextIndex = index + 1, #items do
        if not items[nextIndex].status.done then
            local nextPalier = items[nextIndex].palier
            addSpace(10)
            rect(0, cur.y, cur.width, 1, C.hairline, nil, "BORDER")
            addSpace(10)
            addText(hex(C.muted) .. "Ensuite : |r" .. nextPalier.label .. hex(C.muted) .. "  ·  " .. stepMeta(objectif, nextPalier, items[nextIndex].status) .. "|r",
                F.body, C.ink, 0, 4)
            break
        end
    end
end

local function renderMetiers()
    local objectifs, notLearned = ns.Objectifs()
    if #objectifs == 0 then
        use(right)
        if #notLearned > 0 then
            addText("Aucun métier du plan n'est appris sur ce perso.", F.body, C.muted)
        else
            addText("Les objectifs arriveront avec la prochaine synchro.", F.body, C.muted)
        end
        return
    end
    local selectedId = selection("metiers")
    local objectif
    for _, candidate in ipairs(objectifs) do
        if candidate.id == selectedId then objectif = candidate end
    end
    if not objectif then
        for _, candidate in ipairs(objectifs) do
            local candidateItems, candidateFocus = ns.RouteState(candidate)
            if candidateFocus and candidateItems[candidateFocus].status.now then objectif = candidate break end
        end
        objectif = objectif or objectifs[1]
    end
    renderBand(objectifs, objectif.id)

    local items, focus = ns.RouteState(objectif)
    local skill = objectif.skill and ns.Skill(objectif.skill)
    local key = "metier-" .. objectif.id
    local selectedIndex
    for index, item in ipairs(items) do
        if item.palier.id == selection(key) then selectedIndex = index end
    end
    selectedIndex = selectedIndex or focus

    use(left)
    local headline
    if objectif.cibleOr then
        headline = money(ns.Safe("or", GetMoney, 0) or 0) .. " / " .. objectif.cibleOr .. " po"
    elseif objectif.skill then
        headline = skill and ((skill.rank or 0) .. " / " .. (objectif.cible or 300)) or "pas encore appris"
    else
        headline = "niveau " .. UnitLevel("player") .. " / 60"
    end
    eyebrow(shortName(objectif) .. "  ·  " .. headline)
    tierRail(objectif, skill)

    local doneCount = 0
    for _, item in ipairs(items) do if item.status.done then doneCount = doneCount + 1 end end
    local showDone = ns.db.ui.showDone[objectif.id]
    if doneCount > 0 then
        local top = cur.y
        putText(hex(C.done) .. doneCount .. " étape" .. (doneCount > 1 and "s" or "") .. " derrière toi|r", F.small, C.ink, 0, top + 4, cur.width - 90)
        putButton(showDone and "masquer" or "afficher", function()
            ns.db.ui.showDone[objectif.id] = not showDone
            render()
        end, cur.width - 80, top, { width = 72, height = 20 })
        cur.y = top + 32
    end

    local nodes = {}
    for index, item in ipairs(items) do
        if showDone or not item.status.done or index == selectedIndex then
            local look, color = stepLook(item.status)
            local meta = stepMeta(objectif, item.palier, item.status)
            table.insert(nodes, {
                title = item.palier.label,
                meta = hex(color) .. look .. "|r" .. (meta ~= "" and (" · " .. meta) or ""),
                icon = stepIcon(objectif, item.palier, item.status),
                color = color,
                done = item.status.done,
                here = item.status.now or (index == focus and not item.status.done),
                dim = look == "Plus tard",
                selected = index == selectedIndex,
                onClick = function() choose(key, item.palier.id) end,
            })
        end
    end
    drawNodes(nodes)
    if objectif.pourquoi then addText(objectif.pourquoi, F.small, C.muted, 0, 4) end

    use(right)
    renderStepDetail(objectif, items, selectedIndex)
end

-- Onglet Découvertes : zones à gauche, cartes d'indices à droite ------------------------------

local function zoneHasSpot(zone)
    for _, spot in ipairs(ns.plan.peche or {}) do
        if sameZone(spot.zone, zone) then return spot end
    end
end

local function renderSpot(spot, here)
    local top = beginCard()
    local label = (isHere(spot.zone, here) and "Pêcher ici" or "Coin de pêche") .. "  ·  compétence " .. (spot.competence or "?")
    addText(label, F.small, C.teal, 16, 3)
    addText(spot.titre or spot.zone, F.heading, C.ink, 16, 8, cur.width - 32)
    local fish = {}
    for _, item in ipairs(spot.poissons or {}) do
        table.insert(fish, { text = item.nom, color = C.teal, tooltip = item.usage and { item.nom, item.usage } })
    end
    -- Une pastille par poisson ; son usage s'affiche au survol.
    local x, rowTop = 16, cur.y
    for _, item in ipairs(fish) do
        local button = acquire("flat")
        button.icon:Hide()
        button.text:ClearAllPoints()
        button.text:SetPoint("CENTER")
        button.text:SetText(item.text)
        button.text:SetTextColor(rgb(item.color))
        button.baseAlpha = 0.07
        button.bg:SetColorTexture(1, 1, 1, button.baseAlpha)
        local width = (button.text:GetStringWidth() or 40) + 16
        if x > 16 and x + width > cur.width - 16 then
            x = 16
            rowTop = rowTop + 25
        end
        button:SetSize(width, 20)
        button:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -rowTop)
        button.tooltip = item.tooltip
        button:SetScript("OnClick", nil)
        x = x + width + 6
    end
    if #fish > 0 then cur.y = rowTop + 28 end
    if spot.conseil then addText(spot.conseil, F.body, C.muted, 16, 8, cur.width - 32) end
    local width = mapButton(spot, spot.titre or spot.zone, 16, cur.y)
    if width > 0 then cur.y = cur.y + 28 end
    endCard(top, C.teal)
end

local function renderFind(item)
    local id = "dec-" .. item.id
    local state = ns.ManualState(id)
    local isFound = state ~= nil and state.done
    local revealed = ns.db.revealed[item.id] or isFound
    local kind = KIND[item.type] or { "Découverte", C.muted }
    local top = beginCard()
    addText(kind[1], F.small, kind[2], 16, 3)
    if item.titre then addText(item.titre, F.heading, isFound and C.muted or C.ink, 16, 5, cur.width - 32) end
    addText(item.indice, F.body, isFound and C.muted or C.ink, 16, 8, cur.width - 32)
    if revealed then
        addText(item.lieu, F.body, C.done, 16, 4, cur.width - 32)
        if item.prudence then addText(item.prudence, F.small, C.late, 16, 4, cur.width - 32) end
        addSpace(4)
    end
    local x = 16
    local actionsTop = cur.y
    if not revealed then
        x = x + putButton("Révéler", function()
            ns.db.revealed[item.id] = true
            render()
        end, x, actionsTop, { tooltip = { "Révéler", "Seulement si tu cales : le lieu exact s'affiche." } }) + 8
    end
    x = x + mapButton(item, item.titre or kind[1], x, actionsTop, revealed and "Carte" or "Voir sur la carte", function()
        ns.db.revealed[item.id] = true
    end)
    local check = acquire("check")
    check:SetPoint("TOPLEFT", cur.content, "TOPLEFT", cur.width - 92, -actionsTop + 1)
    check:SetChecked(isFound)
    check:SetEnabled(true)
    check.label:SetWidth(60)
    check.label:SetText("Trouvé")
    check.label:SetTextColor(rgb(isFound and C.done or C.ink))
    check:SetHitRectInsets(0, -60, 0, 0)
    check:SetScript("OnClick", function(self) ns.SetManual(id, self:GetChecked()) end)
    cur.y = actionsTop + 26
    endCard(top, kind[2], isFound and 0.025 or nil)
end

local function renderContest(contest)
    eyebrow("Rendez-vous")
    heading(contest.titre)
    if contest.quand then addText(contest.quand, F.heading, C.gold, 0, 4) end
    if contest.lieu then addText(contest.lieu, F.body, C.ink, 0, 8) end
    if contest.detail then addText(contest.detail, F.body, C.muted, 0, 10) end
    if hasPlace(contest) then
        section("Où")
        placeRow(contest, contest.lieu)
    end
end

local function renderDecouvertes()
    local list = ns.plan.decouvertes or {}
    if #list == 0 then
        use(right)
        addText("Les découvertes arriveront avec la prochaine synchro.", F.body, C.muted)
        return
    end
    local here = ns.Zone()
    local zones, byZone = {}, {}
    for _, item in ipairs(list) do
        if not byZone[item.zone] then
            byZone[item.zone] = {}
            table.insert(zones, item.zone)
        end
        table.insert(byZone[item.zone], item)
    end
    table.sort(zones, function(a, b)
        if isHere(a, here) ~= isHere(b, here) then return isHere(a, here) end
        return a < b
    end)
    local selected = selection("decouvertes")
    if selected ~= "concours" and not byZone[selected or ""] then selected = zones[1] end

    use(left)
    local contest = ns.plan.concours
    if contest and contest.titre then
        listRow({
            title = contest.titre,
            sub = (contest.quand or "") .. (contest.lieu and (" · " .. contest.lieu) or ""),
            selected = selected == "concours",
            onClick = function() choose("decouvertes", "concours") end,
        })
        addSpace(10)
    end
    local totalFound = 0
    for _, zone in ipairs(zones) do
        local found = 0
        for _, item in ipairs(byZone[zone]) do
            local state = ns.ManualState("dec-" .. item.id)
            if state and state.done then found = found + 1 end
        end
        totalFound = totalFound + found
        local sub = #byZone[zone] .. " indice" .. (#byZone[zone] > 1 and "s" or "")
        if zoneHasSpot(zone) then sub = sub .. " · coin de pêche" end
        if isHere(zone, here) then sub = hex(C.gold) .. "tu y es|r · " .. sub end
        listRow({
            title = zone,
            sub = sub,
            count = found .. " / " .. #byZone[zone],
            countColor = found == #byZone[zone] and C.done or C.muted,
            dot = isHere(zone, here),
            selected = selected == zone,
            onClick = function() choose("decouvertes", zone) end,
        })
    end
    addSpace(12)
    addText(totalFound .. " trouvée" .. (totalFound > 1 and "s" or "") .. " sur " .. #list .. ".", F.small, C.muted, 0, 8)
    addCheck("Masquer les trouvées", ns.db.ui.hideFound and true or false, true, function(checked)
        ns.db.ui.hideFound = checked
        render()
    end, C.muted, 0)

    use(right)
    if selected == "concours" then
        renderContest(contest)
        return
    end
    local items = byZone[selected] or {}
    local found = 0
    for _, item in ipairs(items) do
        local state = ns.ManualState("dec-" .. item.id)
        if state and state.done then found = found + 1 end
    end
    eyebrow(isHere(selected, here) and "Tu y es" or "Zone")
    heading(selected)
    addText(found .. " trouvée" .. (found > 1 and "s" or "") .. " sur " .. #items .. " · des indices, pas un itinéraire", F.small, C.muted, 0, 14)
    for _, spot in ipairs(ns.plan.peche or {}) do
        if sameZone(spot.zone, selected) then renderSpot(spot, here) end
    end
    local hidden = 0
    for _, item in ipairs(items) do
        local state = ns.ManualState("dec-" .. item.id)
        if ns.db.ui.hideFound and state and state.done then
            hidden = hidden + 1
        else
            renderFind(item)
        end
    end
    if hidden > 0 then addText(hidden .. " trouvée(s) masquée(s).", F.small, C.muted, 0, 4) end
end

-- Onglet Livres : paliers à gauche, livres à rendre, récompenses et tableau des livres à droite --

local LIVRE_ETAT = {
    rendu = { "Rendu", C.done },
    sac = { "Dans ton sac", C.gold },
    trouver = { "À trouver", C.muted },
}
local LIVRE_FILTRES = {
    { key = "tous", label = "Tous les livres" },
    { key = "ici", label = "Dans cette zone" },
    { key = "trouver", label = "À trouver" },
    { key = "sac", label = "Dans ton sac" },
    { key = "rendu", label = "Rendus" },
}

local function itemIcon(id)
    local get = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
    return get and ns.Safe("icône objet", function() return get(id) end) or nil
end

local function palierEtat(state)
    local etat = state.etat
    if etat == "fait" then return "pris", C.done end
    if etat == "pret" then return "à prendre chez le bibliothécaire", C.gold end
    if etat == "niveau" then return "assez de livres, niveau " .. (state.palier.requis or 1) .. " requis", C.late end
    if etat == "avant" then return "prends d'abord le palier précédent", C.late end
    return "encore " .. plural(state.manque, "livre"), C.muted
end

local function livreMatch(filter, etat, book, here)
    if filter == "ici" then return here ~= nil and ns.LivreSurCarte(book, here) ~= nil end
    if filter == "tous" then return true end
    return etat == filter
end

local function rewardRow(reward, advised)
    local top = cur.y
    local width = cur.width - 32
    local nameText = putText((advised and "★ " or "") .. reward.nom, F.heading, ns.QualiteCouleur(reward.qualite), 16, top, width)
    local sub = (reward.resume or "") .. (advised and "  ·  conseillé pour toi" or "")
    local subText = putText(sub, F.small, advised and C.gold or C.muted, 16, top + nameText:GetStringHeight() + 3, width)
    local height = nameText:GetStringHeight() + subText:GetStringHeight() + 6
    local hit = acquire("itemhit")
    hit:SetPoint("TOPLEFT", cur.content, "TOPLEFT", 8, -(top - 3))
    hit:SetSize(cur.width - 16, height + 4)
    hit.link, hit.itemID = nil, reward.id
    hit.reason = advised and "Chillax : le choix conseillé pour ta classe." or nil
    cur.y = top + height + 8
end

local function renderPalierCard(state, bilan)
    local palier = state.palier
    local pnj = ns.LivresData().pnj[palier.pnj] or {}
    local status, statusColor = palierEtat(state)
    local top = beginCard()
    addText("Palier · " .. palier.livres .. " livres rendus · niveau " .. (palier.requis or 1), F.small, C.gold, 16, 3)
    addText("« " .. palier.nom .. " » chez " .. (pnj.nom or "le bibliothécaire"), F.heading, C.ink, 16, 4, cur.width - 32)
    addText(status .. " · tu en as rendu " .. bilan.rendus .. (bilan.sac > 0 and (", " .. bilan.sac .. " dans ton sac") or ""),
        F.small, statusColor, 16, 10, cur.width - 32)
    addText("Une récompense au choix (survol : l'objet en jeu)", F.small, C.muted, 16, 6)
    local advice = ns.LivreConseil(palier)
    for _, reward in ipairs(palier.recompenses or {}) do rewardRow(reward, reward == advice) end
    if palier.note then addText(palier.note, F.small, C.late, 16, 4, cur.width - 32) end
    endCard(top, state.etat == "fait" and C.done or C.gold, state.etat == "fait" and 0.025 or nil)
end

local function renderLivreCard(book, bilan)
    local etat = bilan.etats[book.quete] or ns.LivreEtat(book)
    local label = LIVRE_ETAT[etat] or LIVRE_ETAT.trouver
    local top = beginCard()
    addText("Livre · " .. label[1], F.small, label[2], 16, 3)
    addText(book.nom, F.heading, C.ink, 16, 6, cur.width - 32)
    for _, line in ipairs(ns.LivreLignes(book, bilan, true)) do
        addText(line.text, F.small, line.color, 16, 3, cur.width - 32)
    end
    addSpace(6)
    local x = 16
    local actionsTop = cur.y
    local place = ns.LivreLieux(book)[1]
    if place and etat ~= "rendu" then
        x = x + mapButton(place, book.nom, x, actionsTop) + 8
    elseif etat ~= "rendu" then
        local pnj = ns.LivresData().pnj[book.pnj]
        if pnj then x = x + mapButton(pnj, pnj.nom, x, actionsTop, pnj.nom) + 8 end
    end
    putButton("Fermer", function()
        ns.db.ui.sel.livre = nil
        render()
    end, x, actionsTop)
    cur.y = actionsTop + 28
    endCard(top, label[2])
end

-- Tableau : état, livre, où, XP ; survol = l'infobulle du livre, clic = son détail en haut.
local function renderLivresTable(list, bilan, here, selected)
    local w = cur.width
    local colWhere = math.floor(w * 0.47)
    local colXP = w - 30 - 76
    local top = cur.y
    putText("Livre", F.tiny, C.muted, 22, top, colWhere - 30)
    putText("Où", F.tiny, C.muted, colWhere, top, colXP - colWhere - 8)
    putText("Rapporte", F.tiny, C.muted, colXP, top, 76)
    cur.y = top + 16
    rect(0, cur.y, w, 1, C.hairline, nil, "BORDER")
    addSpace(4)
    local level
    local data = ns.LivresData()
    for _, book in ipairs(list) do
        if book.niveau ~= level then
            level = book.niveau
            local pnj = data.pnj[book.pnj] or {}
            addSpace(6)
            addText("Livres de niveau " .. (level or "?") .. " · à rendre à " .. (pnj.nom or "la bibliothèque"), F.small, C.gold, 0, 4)
        end
        local etat = bilan.etats[book.quete]
        local label = LIVRE_ETAT[etat] or LIVRE_ETAT.trouver
        local rowTop = cur.y
        local place = ns.LivreLieux(book)[1]
        local isHereRow = here ~= nil and ns.LivreSurCarte(book, here) ~= nil
        local nameText = putText(book.nom, F.body, etat == "rendu" and C.muted or C.ink, 22, rowTop + 4, colWhere - 30)
        local where
        if place then
            where = ns.LivreZone(place) .. "\n" .. string.format("%.1f, %.1f", place.x, place.y)
                .. (book.autres and " · +" .. #book.autres or "")
        else
            where = "emplacement inconnu"
        end
        local whereText = putText(where, F.small, isHereRow and C.gold or C.muted, colWhere, rowTop + 5, colXP - colWhere - 8)
        local xp = etat ~= "rendu" and ns.LivreXP(book) or nil
        putText(etat == "rendu" and "rendu" or (xp and ("≈ " .. xp .. " XP") or "1 livre"), F.small,
            etat == "rendu" and C.done or C.muted, colXP, rowTop + 5, 76)
        local height = math.max(nameText:GetStringHeight(), whereText:GetStringHeight()) + 10
        disc(10, rowTop + 4 + 7, 8, label[2], 1, "ARTWORK")
        if selected == book.quete then
            rect(0, rowTop, w, height, C.select, nil, "BACKGROUND", -6)
            rect(0, rowTop, 2, height, C.gold, 0.9, "BORDER")
        end
        local hit = acquire("tiphit")
        hit:SetPoint("TOPLEFT", cur.content, "TOPLEFT", 0, -rowTop)
        hit:SetSize(w - 30, height)
        hit.tip = function(tooltip) ns.LivreTooltip(tooltip, book) end
        hit:SetScript("OnClick", function()
            ns.db.ui.sel.livre = book.quete
            scrollTo(right, 0)
            render()
        end)
        if place and etat ~= "rendu" then
            putButton("", function() openMap(place, book.nom) end, w - 26, rowTop + (height - 22) / 2,
                { icon = MAP_ICON, width = 24, tooltip = { "Voir sur la carte", "Épingle sur ta carte" .. (_G.TomTom and " et flèche TomTom." or ".") } })
        end
        cur.y = rowTop + height + 2
    end
end

local function renderLivres()
    local data = ns.LivresData()
    if #data.livres == 0 then
        use(right)
        addText("Les livres arriveront avec la prochaine synchro.", F.body, C.muted)
        return
    end
    local bilan = ns.LivresBilan()
    local here = ns.CurrentMap()
    local sel = ns.db.ui.sel
    local filter = sel.livres or "tous"
    local reglages = ns.LivresReglages()
    local shownPalier = bilan.prochain or bilan.paliers[#bilan.paliers]
    for _, state in ipairs(bilan.paliers) do
        if state.palier.quete == sel.livresPalier then shownPalier = state end
    end

    use(left)
    eyebrow("Paliers")
    local nodes = {}
    for index, state in ipairs(bilan.paliers) do
        local palier = state.palier
        local status = palierEtat(state)
        local advice = ns.LivreConseil(palier)
        nodes[index] = {
            title = palier.livres .. " livres",
            meta = status .. " · niveau " .. (palier.requis or 1) .. (advice and ("\n★ " .. advice.nom) or ""),
            icon = advice and itemIcon(advice.id) or (ICON .. "INV_Misc_Book_09"),
            color = state.etat == "fait" and C.done or C.gold,
            done = state.etat == "fait",
            here = state == bilan.prochain,
            dim = state.etat == "fait",
            selected = state == shownPalier,
            hint = "Clic : voir les récompenses",
            onClick = function() choose("livresPalier", palier.quete) end,
        }
    end
    drawNodes(nodes)
    section("Livres")
    for _, item in ipairs(LIVRE_FILTRES) do
        local count = 0
        for _, book in ipairs(data.livres) do
            if livreMatch(item.key, bilan.etats[book.quete], book, here) then count = count + 1 end
        end
        listRow({
            title = item.label,
            count = item.key == "tous" and (bilan.rendus .. " / " .. bilan.total) or tostring(count),
            countColor = (item.key == "sac" and count > 0) and C.gold or C.muted,
            dim = count == 0 and item.key ~= "tous",
            selected = filter == item.key,
            onClick = function()
                sel.livres = item.key
                scrollTo(right, 0)
                render()
            end,
        })
    end
    addSpace(12)
    local lib = ns.LivresPinsLib()
    addCheck("Repères sur la minicarte", lib ~= nil and reglages.pins ~= false, lib ~= nil, function(checked)
        reglages.pins = checked
        ns.Safe("repères livres", ns.LivresPins)
        render()
    end, C.muted, 0)
    if not lib then addText("Il faut Questie ou TomTom (HereBeDragons) pour les repères.", F.small, C.muted, 0, 6) end
    addCheck("Annonce en entrant dans une zone", reglages.annonce ~= false, true, function(checked)
        reglages.annonce = checked
        render()
    end, C.muted, 0)

    use(right)
    eyebrow("Bibliothèque de Hurlevent")
    heading("Livres de bibliothèque")
    addText(string.format("%d rendus sur %d%s · chaque livre est une quête rendue au bibliothécaire ; les paliers donnent une récompense au choix.",
        bilan.rendus, bilan.total, bilan.sac > 0 and (" · " .. bilan.sac .. " dans ton sac") or ""), F.small, C.muted, 0, 12)
    if bilan.sac > 0 then
        section("À rendre")
        for _, key in ipairs({ "garion", "jennea" }) do
            local count, pnj = bilan.sacPar[key], data.pnj[key]
            if count and count > 0 and pnj then
                placeRow({ npc = pnj.npc, map = pnj.map, x = pnj.x, y = pnj.y, nom = pnj.nom, zone = pnj.zone,
                    note = plural(count, "livre") .. " à lui rendre" })
            end
        end
        addSpace(6)
    end
    local selectedBook
    for _, book in ipairs(data.livres) do
        if book.quete == sel.livre then selectedBook = book end
    end
    if selectedBook then renderLivreCard(selectedBook, bilan) end
    if shownPalier then renderPalierCard(shownPalier, bilan) end
    local list = {}
    for _, book in ipairs(data.livres) do
        if livreMatch(filter, bilan.etats[book.quete], book, here) then table.insert(list, book) end
    end
    local filterLabel = "Tous les livres"
    for _, item in ipairs(LIVRE_FILTRES) do
        if item.key == filter then filterLabel = item.label end
    end
    section(filterLabel .. " · " .. #list .. " · survol : ce que le livre rapporte, clic : son détail")
    if #list == 0 then
        addText(filter == "ici" and "Aucun livre dans cette zone." or "Aucun livre ici.", F.body, C.muted, 0, 8)
        return
    end
    renderLivresTable(list, bilan, here, sel.livre)
end

-- Onglet Quêtes : journal ou quêtes autour de toi, par zone -----------------------------------

local function questRow(quest, isLog)
    local top = cur.y
    putText(tostring(quest.level or "?"), F.heading, difficultyColor(quest.level), 0, top + 1, 30, "CENTER")
    local titleColor = (isLog and quest.complete) and C.done or C.ink
    local titleText = (quest.title or quest.name or "?") .. ((isLog and quest.complete) and (hex(C.done) .. "  à rendre|r") or "")
    cur.y = top
    addText(titleText, F.heading, titleColor, 40, 4, cur.width - 130)
    for _, objective in ipairs(quest.objectives or {}) do
        if objective.text and objective.text ~= "" then
            addText(objective.text, F.small, objective.done and C.done or C.muted, 40, 2, cur.width - 130)
        end
    end
    -- Journal : le PNJ de rendu seulement quand la quête est finie (en cours, Questie montre déjà les objectifs).
    -- Autour de toi : qui la donne.
    local npcId
    if isLog then
        npcId = quest.complete and quest.finisherId or nil
    else
        npcId = quest.starterId
    end
    local npcLabel
    if isLog and quest.complete and quest.finisher then
        npcLabel = "Rendre à " .. quest.finisher
    elseif not isLog and npcId and ns.Questie and ns.Questie.NpcName then
        local name = ns.Safe("nom PNJ", function() return ns.Questie.NpcName(npcId) end)
        if name then npcLabel = "Donnée par " .. name end
    end
    if npcLabel then addText(npcLabel, F.small, C.muted, 40, 2, cur.width - 130) end
    if npcId then
        mapButton({ npc = npcId }, npcLabel or (quest.title or quest.name), cur.width - 80, top, nil)
    end
    cur.y = math.max(cur.y, top + 26) + 10
end

local function renderQuetes()
    local mode = ns.db.ui.questMode or "journal"
    local log = ns.Safe("journal de quêtes", ns.QuestLog, {}) or {}
    local around = (ns.Questie and (ns.available or ns.Safe("quêtes disponibles", ns.Questie.RefreshAvailable, {}))) or {}
    local quests = mode == "journal" and log or around
    local here = ns.Zone()
    local zones, byZone = {}, {}
    for _, quest in ipairs(quests) do
        local zone = quest.zone or "Autres"
        if not byZone[zone] then
            byZone[zone] = {}
            table.insert(zones, zone)
        end
        table.insert(byZone[zone], quest)
    end
    table.sort(zones, function(a, b)
        if isHere(a, here) ~= isHere(b, here) then return isHere(a, here) end
        return a < b
    end)
    local key = "quetes-" .. mode
    local selected = selection(key)
    if not byZone[selected or ""] then selected = zones[1] end

    use(left)
    local x = 0
    x = x + putButton("Journal  " .. #log, function() ns.db.ui.questMode = "journal" render() end, x, 0,
        { active = mode == "journal", color = mode == "journal" and C.gold or C.muted, height = 24 }) + 6
    putButton("Autour de toi  " .. #around, function() ns.db.ui.questMode = "autour" render() end, x, 0,
        { active = mode == "autour", color = mode == "autour" and C.gold or C.muted, height = 24 })
    cur.y = 36
    if mode == "autour" then
        addText("D'après Questie : ce que tu peux prendre à ton niveau, sans les grises.", F.small, C.muted, 0, 10)
    else
        addText(#log .. " quêtes sur 40.", F.small, C.muted, 0, 10)
    end
    for _, zone in ipairs(zones) do
        local count = #byZone[zone]
        local ready = 0
        for _, quest in ipairs(byZone[zone]) do if quest.complete then ready = ready + 1 end end
        listRow({
            title = zone,
            sub = (isHere(zone, here) and (hex(C.gold) .. "tu y es|r") or nil),
            count = tostring(count) .. (ready > 0 and (hex(C.done) .. " · " .. ready .. "|r") or ""),
            dot = isHere(zone, here),
            selected = selected == zone,
            onClick = function() choose(key, zone) end,
        })
    end

    use(right)
    if #quests == 0 then
        addText(mode == "autour" and "Questie n'a pas encore calculé les quêtes disponibles. Réessaie dans quelques secondes."
            or "Ton journal est vide. Va voir l'onglet « Autour de toi ».", F.body, C.muted)
        return
    end
    eyebrow(mode == "journal" and "Ton journal" or "Autour de toi")
    heading(selected or "")
    addSpace(4)
    local list = byZone[selected] or {}
    table.sort(list, function(a, b) return (a.level or 0) < (b.level or 0) end)
    for _, quest in ipairs(list) do questRow(quest, mode == "journal") end
end

-- Onglet Rythme ---------------------------------------------------------------------------------

local function tiles(list)
    local gap = 12
    local columns = cur.width >= 760 and 4 or 2
    local width = (cur.width - gap * (columns - 1)) / columns
    for index, item in ipairs(list) do
        local col = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        local x, top = col * (width + gap), cur.y + row * 84
        rect(x, top, width, 72, C.card)
        putText(item[1], F.small, C.muted, x + 14, top + 11, width - 28)
        putText(item[2], F.title, C.ink, x + 14, top + 27, width - 28)
        if item[3] then putText(item[3], F.small, C.muted, x + 14, top + 52, width - 28) end
    end
    cur.y = cur.y + math.ceil(#list / columns) * 84 + 8
end

-- Temps de jeu par niveau (journal Chillax), sinon temps réel entre deux niveaux (journal Questie).
local function levelRows()
    local rows = {}
    local journal = ns.db.journal[ns.CharacterKey()] or {}
    if #journal > 1 then
        for index = 2, #journal do
            table.insert(rows, { level = journal[index].level, seconds = journal[index].played - journal[index - 1].played })
        end
        return rows, "Temps de jeu pour atteindre chaque niveau."
    end
    local journey = ns.Safe("journal Questie", function()
        return Questie and Questie.db and Questie.db.char and Questie.db.char.journey
    end)
    local levels = {}
    for _, event in ipairs(journey or {}) do
        if event.Event == "Level" and event.NewLevel and event.Timestamp then
            table.insert(levels, event)
        end
    end
    for index = 2, #levels do
        table.insert(rows, { level = levels[index].NewLevel, seconds = levels[index].Timestamp - levels[index - 1].Timestamp })
    end
    return rows, "Temps réel entre deux niveaux, hors ligne compris (journal de Questie)."
end

local function renderStats()
    use(right)
    local level = UnitLevel("player")
    local xp, xpMax = UnitXP("player"), UnitXPMax("player")
    local list = { { "Niveau", tostring(level), math.floor(xp / math.max(xpMax, 1) * 100) .. " % vers le suivant" } }
    local rested = ns.Safe("repos", GetXPExhaustion)
    if rested and rested > 0 then
        table.insert(list, { "Reposé", math.floor(rested / math.max(xpMax, 1) * 100) .. " %", "d'un niveau en bonus" })
    end
    local pace = ns.Pace()
    if pace then
        table.insert(list, { "Temps de jeu", ns.Duration(pace.total), "dont " .. ns.Duration(pace.levelPlayed) .. " sur ce niveau" })
        if pace.perHour then
            table.insert(list, { "Rythme", math.floor(pace.perHour) .. " XP/h", "niveau suivant dans " .. ns.Duration(pace.eta) })
        end
    end
    tiles(list)
    if not pace then
        addText("Le temps de jeu arrive quelques secondes après la connexion.", F.small, C.muted, 0, 10)
    end

    local rows, source = levelRows()
    if #rows > 0 then
        addSpace(10)
        addText("Niveau par niveau", F.heading, C.ink, 0, 3)
        addText(source, F.small, C.muted, 0, 14)
        local longest = 1
        for _, row in ipairs(rows) do longest = math.max(longest, row.seconds) end
        local barX, barW = 60, cur.width - 60 - 96
        for index = #rows, 1, -1 do
            local row = rows[index]
            putText("niv. " .. row.level, F.small, row.level == level and C.gold or C.muted, 0, cur.y, 56)
            rect(barX, cur.y + 4, barW, 8, C.road, 1, "BORDER")
            rect(barX, cur.y + 4, math.max(barW * row.seconds / longest, 3), 8, C.gold, 1, "ARTWORK")
            putText(ns.Duration(row.seconds), F.small, C.ink, cur.width - 90, cur.y, 90, "RIGHT")
            cur.y = cur.y + 20
        end
    end
end

-- Persos : un profil par perso, où en est chacun ---------------------------------------------

local CLASS_FR = {
    PALADIN = "Paladin", PRIEST = "Prêtre", WARRIOR = "Guerrier", MAGE = "Mage", ROGUE = "Voleur",
    HUNTER = "Chasseur", WARLOCK = "Démoniste", DRUID = "Druide", SHAMAN = "Chaman",
}

local function classColor(class)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then return { color.r, color.g, color.b } end
    return C.ink
end

local function seenAgo(at)
    if not at or at == 0 then return "pas encore vu" end
    local seconds = time() - at
    if seconds < 120 then return "à l'instant" end
    return "vu il y a " .. ns.Duration(seconds)
end

local function renderPersos()
    use(right)
    eyebrow("Tes persos")
    heading("Un profil par perso")
    addText("Chaque perso a sa route, ses cases cochées et son or. Les autres se mettent à jour quand tu te connectes avec eux.",
        F.body, C.muted, 0, 12)
    local current = ns.CharacterKey()
    local keys = {}
    for key, char in pairs(ns.db.chars) do
        if type(char) == "table" then table.insert(keys, key) end
    end
    if not ns.db.chars[current] then table.insert(keys, current) end
    table.sort(keys, function(a, b)
        if (a == current) ~= (b == current) then return a == current end
        local ca, cb = ns.db.chars[a] or {}, ns.db.chars[b] or {}
        if (ca.level or 0) ~= (cb.level or 0) then return (ca.level or 0) > (cb.level or 0) end
        return a < b
    end)
    local width = cur.width - 32
    for _, key in ipairs(keys) do
        local isMe = key == current
        local char = ns.db.chars[key] or {}
        local who = isMe and ns.Me() or ns.Other(key)
        local live = isMe and ns.ReadLive() or char
        local top = beginCard()
        local name = char.name or (who and who.name) or key:match("^(.-)%-") or key
        local class = who and who.class or char.class
        addText(name .. hex(C.muted) .. "  ·  " .. (CLASS_FR[class] or class or "?") .. " niveau "
            .. tostring(who and who.level or char.level or "?") .. "|r", F.heading, classColor(class), 16, 3, width)
        local parts = {}
        if live.xpMax and live.xpMax > 0 and (who and who.level or 0) < 60 then
            table.insert(parts, math.floor((live.xp or 0) / live.xpMax * 100) .. " % du niveau suivant")
        end
        if live.money then table.insert(parts, money(live.money)) end
        local zone = isMe and ns.Zone() or char.zone
        if zone then table.insert(parts, zone) end
        table.insert(parts, isMe and "connecté" or seenAgo(char.updatedAt))
        addText(table.concat(parts, "  ·  "), F.small, C.muted, 16, 4, width)
        if who and who.profil == "mule" then
            addText("Profil mule : pas de route.", F.small, C.ink, 16, 4, width)
        elseif who then
            local phase, step = ns.NextStep(who)
            if phase then
                local fit, gap = ns.PhaseFit(phase, who.level)
                local late = fit == "tot" and (hex(C.late) .. "  ·  il manque " .. plural(gap, "niveau", "niveaux") .. "|r") or ""
                addText(hex(C.gold) .. "Étape : |r" .. phase.title .. hex(C.muted) .. "  ·  " .. step.label .. "|r" .. late,
                    F.small, C.ink, 16, 4, width)
            else
                addText("Route terminée.", F.small, C.done, 16, 4, width)
            end
        end
        local fast = who and who.profil ~= "mule" and #(ns.plan.rapide or {}) > 0
        if fast and ns.FastActive(who) then
            local target = ns.FastSettings(who).cible
            addText(hex(C.gold) .. "Ultra fast|r" .. hex(C.muted) .. "  ·  " .. (target and ("jusqu'au niveau " .. target) or "jusqu'à 60") .. "|r",
                F.small, C.ink, 16, 4, width)
        end
        local other = (who and who.profil == "mule") and "route" or "mule"
        local buttonTop = cur.y + 2
        local x = 16 + putButton(other == "mule" and "Passer en mule" or "Lui donner une route", function() ns.SetProfil(other, key) end, 16, buttonTop) + 8
        if fast then
            local on = ns.FastSettings(who).on
            putButton(on and "Couper l'Ultra fast" or "Ultra fast", function() ns.SetFast(not on, key) end, x, buttonTop,
                { tooltip = { "Ultra fast", "La route rapide pour ce perso : les zones qui paient le plus d'XP, sans détour." } })
        end
        cur.y = cur.y + 30
        endCard(top, isMe and C.gold or C.hairline)
    end
end

-- Sac : forge, vente, caisses ------------------------------------------------------------

local MARCY = { nom = "Marcy (Trois-Chemins)", zone = "Les Carmines", map = 1433, x = 9.7, y = 70.9, npc = 256390 }

local function qualityColor(quality)
    local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if color then return { color.r, color.g, color.b } end
    return C.ink
end

local function itemIcon(texture, x, top, size)
    local tex = acquire("tex")
    tex:SetDrawLayer("ARTWORK", 0)
    tex:SetVertexColor(1, 1, 1, 1)
    tex:SetTexture(texture or (ICON .. "INV_Misc_QuestionMark"))
    tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tex:SetSize(size, size)
    tex:SetPoint("TOPLEFT", cur.content, "TOPLEFT", x, -top)
    return tex
end

-- Une ligne : icône, nom (couleur de qualité) et quantité, note dessous, valeur à droite.
local function itemRow(row, valueText, note, reason)
    local entry = row.entry
    local top = cur.y
    local height = 34
    itemIcon(entry.texture, 6, top + 5, 24)
    local textW = cur.width - (valueText and 150 or 50)
    local name = entry.name .. (row.count > 1 and (hex(C.muted) .. "  ×" .. row.count .. "|r") or "")
    putText(name, F.body, qualityColor(entry.quality), 40, top + (note and 3 or 10), textW)
    if note then putText(note, F.tiny, C.muted, 40, top + 19, textW) end
    if valueText then putText(valueText, F.small, C.ink, cur.width - 108, top + 10, 100, "RIGHT") end
    local hit = acquire("itemhit")
    hit:SetPoint("TOPLEFT", cur.content, "TOPLEFT", 0, -top)
    hit:SetSize(cur.width, height)
    hit.link, hit.itemID, hit.reason = entry.link, entry.id, reason
    cur.y = top + height + 2
end

local function sacSummaryLine(label, value, color)
    local top = cur.y
    putText(label, F.body, C.muted, 0, top, cur.width - 100)
    putText(value, F.body, color or C.ink, cur.width - 100, top, 100, "RIGHT")
    cur.y = top + 20
end

local function renderSac()
    local sorted = ns.Safe("sacs", ns.SortBags)
    if not sorted then
        use(right)
        addText("Impossible de lire tes sacs : tape /chill debug.", F.body, C.alert)
        return
    end
    local groups, totals = sorted.groups, sorted.totals

    use(left)
    eyebrow("Ton sac  ·  " .. sorted.used .. " / " .. sorted.total .. " emplacements")
    local top = cur.y + 4
    local ratio = sorted.total > 0 and sorted.used / sorted.total or 0
    rect(0, top, cur.width, 5, C.road, 1, "BORDER")
    rect(0, top, math.max(1, cur.width * clamp(ratio, 0, 1)), 5, ratio >= 0.9 and C.late or C.gold, 1, "ARTWORK")
    cur.y = top + 18
    heading(money(totals.hv + totals.marchand) .. " à vendre", C.gold)
    sacSummaryLine("Hôtel des ventes", money(totals.hv))
    sacSummaryLine("Marchand", money(totals.marchand))
    sacSummaryLine("Gardé pour tes métiers", #groups.garder .. " objet" .. (#groups.garder > 1 and "s" or ""), C.done)
    if #groups.desenchanter > 0 then sacSummaryLine("À désenchanter", tostring(#groups.desenchanter), C.azure) end
    if #groups.caisse > 0 then sacSummaryLine("Caisses", tostring(#groups.caisse), C.gold) end
    addSpace(6)
    if totals.unknown > 0 then
        local hasAuctionator = _G.Auctionator and Auctionator.API and Auctionator.API.v1
        addText(hasAuctionator
            and (totals.unknown .. " objet" .. (totals.unknown > 1 and "s" or "") .. " sans prix HV : lance un scan Auctionator à l'hôtel des ventes.")
            or "Auctionator absent : prix du marchand à la place des prix HV.",
            F.small, C.late, 0, 8)
    end
    -- La règle dite selon les métiers du perso : la forge mange le minerai, la couture le tissu,
    -- l'enchantement les verts.
    local eats = {}
    if ns.Skill("Forge") then table.insert(eats, "la forge mange ce que tu mines") end
    if ns.Skill("Couture") then table.insert(eats, "la couture ton tissu") end
    if ns.Skill("Enchantement") then table.insert(eats, "l'enchantement tes verts") end
    local rule = #eats > 0 and (table.concat(eats, ", ") .. ", avec tout ce que tes recettes réclament encore. ")
        or "Tout ce que tes recettes réclament encore se garde. "
    addText(rule:gsub("^%l", string.upper) .. "Le reste paie : tissu en trop, verts, gemmes, poissons d'alchimie. "
        .. "Sacs seulement, pas la banque.", F.small, C.muted, 0, 8)
    for _, objectif in ipairs((ns.Objectifs())) do
        if objectif.cibleOr then
            for _, palier in ipairs(objectif.paliers or {}) do
                if palier.ou and #palier.ou > 0 then
                    section("Où vendre")
                    for _, place in ipairs(palier.ou) do placeRow(place, "Hôtel des ventes") end
                    break
                end
            end
        end
    end

    use(right)
    if #groups.caisse > 0 then
        section("Caisses à livrer")
        local cardTop = beginCard()
        for _, row in ipairs(groups.caisse) do itemRow(row) end
        addText("Remplis-la avec ce qu'elle réclame, puis livre-la à Marcy aux Trois-Chemins : de la Faveur marchande pour les plans de Stondry.",
            F.small, C.ink, 16, 6, cur.width - 32)
        endCard(cardTop, C.gold)
        placeRow(MARCY)
    end

    if #groups.desenchanter > 0 then
        section("À désenchanter")
        for _, row in ipairs(groups.desenchanter) do
            itemRow(row, nil, row.entry.itemLevel and ("niveau d'objet " .. row.entry.itemLevel) or nil,
                "Poussières et essences pour ta route d'enchantement : mieux que la vente.")
        end
    end

    section("À l'hôtel des ventes  ·  " .. money(totals.hv))
    if #groups.hv == 0 then addText("Rien à mettre en vente.", F.small, C.muted, 0, 6) end
    for _, row in ipairs(groups.hv) do
        local note
        if not row.known then
            note = "pas encore de prix HV : prix marchand"
        elseif row.count > 1 then
            note = money(row.unit) .. " pièce"
        end
        local reason = row.surplus and ("Tes recettes en réclament " .. row.need .. " : le reste se vend.") or nil
        itemRow(row, row.known and money(row.value) or (hex(C.muted) .. money(row.value) .. "|r"), note, reason)
    end

    section("Au marchand  ·  " .. money(totals.marchand))
    if #groups.marchand == 0 then addText("Pas de gris dans tes sacs.", F.small, C.muted, 0, 6) end
    for _, row in ipairs(groups.marchand) do
        itemRow(row, money(row.value), row.entry.quality ~= 0 and "lié : seulement au marchand" or nil)
    end

    section("Pour tes métiers")
    if #groups.garder == 0 then addText("Rien pour tes métiers pour l'instant.", F.small, C.muted, 0, 6) end
    for _, row in ipairs(groups.garder) do
        local note = row.need and ("tes recettes en réclament encore " .. row.need) or "minerai, barre ou pierre : la forge"
        itemRow(row, row.need and (row.count .. " / " .. row.need) or nil, note, "Ne le vends pas : tes métiers en ont besoin.")
    end
end

local RENDERERS = {
    route = renderRoute,
    metiers = renderMetiers,
    sac = renderSac,
    decouvertes = renderDecouvertes,
    livres = renderLivres,
    quetes = renderQuetes,
    stats = renderStats,
    persos = renderPersos,
}

-- Mise en page des colonnes selon l'onglet et la taille de la fenêtre.
local function layout(tab)
    local width, height = panel:GetWidth(), panel:GetHeight()
    local split = tab ~= "stats" and tab ~= "persos"
    local top = TOP + 14
    band:SetShown(tab == "metiers")
    bandLine:SetShown(tab == "metiers")
    if tab == "metiers" then
        band:ClearAllPoints()
        band:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -TOP)
        band:SetSize(width - PAD * 2, BAND_H)
        bandCanvas.width = width - PAD * 2
        bandLine:ClearAllPoints()
        bandLine:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -(TOP + BAND_H))
        bandLine:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -(TOP + BAND_H))
        top = TOP + BAND_H + 14
    end
    local viewH = height - top - PAD
    left.scroll:SetShown(split)
    if not split then left.thumb:Hide() end
    divider:SetShown(split)
    local rightX = PAD
    if split then
        left.width = LEFT_W - PAD - GUTTER - 8
        left.scroll:ClearAllPoints()
        left.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -top)
        left.scroll:SetSize(left.width, viewH)
        left.content:SetWidth(left.width)
        left.viewH = viewH
        divider:ClearAllPoints()
        divider:SetPoint("TOPLEFT", panel, "TOPLEFT", LEFT_W, -(top - 14))
        divider:SetPoint("BOTTOMLEFT", panel, "BOTTOMLEFT", LEFT_W, PAD)
        rightX = LEFT_W + 24
    end
    right.width = width - rightX - PAD - GUTTER
    right.scroll:ClearAllPoints()
    right.scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", rightX, -top)
    right.scroll:SetSize(right.width, viewH)
    right.content:SetWidth(right.width)
    right.viewH = viewH
end

render = function()
    if not panel:IsShown() or not ns.db then return end
    local ui = ns.db.ui
    ui.sel = ui.sel or {}
    ui.showDone = ui.showDone or {}
    local tab = OLD_TABS[ui.tab] or ui.tab
    if not RENDERERS[tab] then tab = "route" end
    ui.tab = tab
    releaseAll()
    layout(tab)
    for key, button in pairs(tabButtons) do
        button.active = key == tab
        button.text:SetTextColor(rgb(button.active and C.gold or C.muted))
        button.underline:SetShown(button.active)
    end
    local profil = ns.Perso().profil == "mule" and " · mule" or ""
    if profil == "" and ns.FastActive() then
        local target = ns.FastSettings().cible
        profil = " · ultra fast" .. (target and (" jusqu'à " .. target) or "")
    end
    subtitle:SetText((UnitName("player") or "") .. " · niveau " .. UnitLevel("player") .. profil .. " · " .. (ns.Zone() or ""))
    local ok, err = pcall(RENDERERS[tab])
    if not ok then
        use(right)
        addText("Erreur d'affichage : " .. tostring(err), F.small, C.alert)
        ns.Safe("affichage", function() error(err, 0) end)
    end
    for _, canvas in ipairs({ left, right }) do
        canvas.contentH = canvas.y + 16
        canvas.content:SetHeight(canvas.contentH)
        updateThumb(canvas)
    end
end
ns.Render = render

for key, button in pairs(tabButtons) do
    button:SetScript("OnClick", function() goTab(key) end)
end

panel:SetScript("OnShow", render)

-- Redimensionnement : on redessine au plus vingt fois par seconde.
local sizingQueued = false
panel:SetScript("OnSizeChanged", function()
    if sizingQueued or not panel:IsShown() then return end
    sizingQueued = true
    C_Timer.After(0.05, function()
        sizingQueued = false
        render()
    end)
end)

function ns.TogglePanel()
    if panel:IsShown() then panel:Hide() else panel:Show() end
end

-- Ouvre l'onglet Route sur l'étape en cours (clic droit sur le cadre de guidage).
function ns.OpenRoute()
    ns.db.ui.sel.route = nil
    panel:Show()
    ns.GoTab("route")
end

-- Ouvre le panneau sur un onglet (clic sur un repère de livre de la minicarte).
function ns.OpenTab(key)
    panel:Show()
    ns.GoTab(key)
end

-- Rafraîchit le panneau ouvert, au plus une fois par seconde.
local refreshQueued = false
local function queueRefresh()
    if refreshQueued or not panel:IsShown() then return end
    refreshQueued = true
    C_Timer.After(1, function()
        refreshQueued = false
        render()
    end)
end
ns.Listen("STATE_CHANGED", queueRefresh)
ns.On("QUEST_LOG_UPDATE", queueRefresh)
ns.On("ZONE_CHANGED_NEW_AREA", queueRefresh)
ns.On("SKILL_LINES_CHANGED", queueRefresh)
-- Les sacs bougent sans arrêt en jouant : on ne redessine que les onglets qui les montrent.
ns.Listen("BAGS_CHANGED", function()
    local tab = ns.db and ns.db.ui.tab
    if tab == "sac" or tab == "metiers" or tab == "livres" then queueRefresh() end
end)
-- XP, or et niveau : la route, le rythme et les persos les montrent en direct.
ns.Listen("LIVE_CHANGED", function()
    local tab = ns.db and ns.db.ui.tab
    if tab == "route" or tab == "stats" or tab == "persos" then queueRefresh() end
end)
-- Un filon miné peut changer le classement des zones de récolte.
ns.Listen("NODE_MINED", function()
    if ns.db and ns.db.ui.tab == "metiers" then queueRefresh() end
end)

-- Bouton de la minicarte ------------------------------------------------------------------

local minimapButton = CreateFrame("Button", "ChillaxMinimapButton", Minimap)
minimapButton:SetSize(31, 31)
minimapButton:SetFrameStrata("MEDIUM")
minimapButton:SetFrameLevel(8)
minimapButton:RegisterForClicks("AnyUp")
minimapButton:RegisterForDrag("LeftButton")
minimapButton:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local background = minimapButton:CreateTexture(nil, "BACKGROUND")
background:SetSize(20, 20)
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
background:SetPoint("TOPLEFT", 7, -5)
local icon = minimapButton:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetTexture(DEFAULT_ICON)
icon:SetPoint("TOPLEFT", 7, -6)
local border = minimapButton:CreateTexture(nil, "OVERLAY")
border:SetSize(53, 53)
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
border:SetPoint("TOPLEFT")

local function placeButton()
    local angle = math.rad(ns.db and ns.db.minimap.angle or 200)
    local radius = Minimap:GetWidth() / 2 + 10
    minimapButton:ClearAllPoints()
    minimapButton:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local atan2 = math.atan2 or function(dy, dx) return math.atan(dy, dx) end

minimapButton:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local px, py = GetCursorPosition()
        local scale = Minimap:GetEffectiveScale()
        ns.db.minimap.angle = math.deg(atan2(py / scale - my, px / scale - mx))
        placeButton()
    end)
end)
minimapButton:SetScript("OnDragStop", function(self)
    self:SetScript("OnUpdate", nil)
end)
minimapButton:SetScript("OnClick", function()
    ns.TogglePanel()
end)
minimapButton:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:AddLine("Chillax", rgb(C.gold))
    local phase, step = ns.NextStep()
    if step then
        GameTooltip:AddLine("Tu es ici : " .. phase.title, rgb(C.muted))
        GameTooltip:AddLine(step.label, 1, 1, 1, true)
    end
    -- Une formation de métier à prendre maintenant mérite d'être signalée ici aussi.
    for _, objectif in ipairs((ns.Objectifs())) do
        local items, focus = ns.RouteState(objectif)
        if focus and items[focus].status.now then
            GameTooltip:AddLine("Maintenant : " .. items[focus].palier.label, rgb(C.gold))
        end
    end
    -- Quêtes chronométrées en cours : le décompte, sinon on l'oublie.
    for _, item in ipairs(ns.ChronoRunning and ns.ChronoRunning() or {}) do
        GameTooltip:AddLine(ns.CHRONO_ICON .. " « " .. (item.title or "Quête") .. " » : " .. ns.ChronoText(ns.ChronoLeft(item))
            .. " restantes", rgb(C.alert))
    end
    -- Livres de bibliothèque : ceux du sac à rendre, sinon celui de la zone.
    local bilan = ns.Safe("livres", ns.LivresBilan)
    if bilan and bilan.sac > 0 then
        GameTooltip:AddLine("Livres : " .. plural(bilan.sac, "livre") .. " à rendre à Hurlevent", rgb(C.gold))
    elseif bilan then
        local map = ns.CurrentMap()
        for _, book in ipairs(ns.LivresData().livres) do
            if bilan.etats[book.quete] == "trouver" and map and ns.LivreSurCarte(book, map) then
                GameTooltip:AddLine("Livre dans cette zone : « " .. book.nom .. " »", rgb(C.gold))
                break
            end
        end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Clic : ouvrir ou fermer", rgb(C.muted))
    GameTooltip:AddLine("Glisser : déplacer le bouton", rgb(C.muted))
    GameTooltip:Show()
end)
minimapButton:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

ns.On("PLAYER_LOGIN", function()
    placeButton()
    restoreGeometry()
end)

-- Commandes : /chill, /chillax, /fdr ---------------------------------------------------------

SLASH_CHILLAX1 = "/chill"
SLASH_CHILLAX2 = "/chillax"
SLASH_CHILLAX3 = "/fdr"
SlashCmdList.CHILLAX = function(message)
    message = (message or ""):lower()
    if message == "sync" then
        ns.Safe("instantané", ns.Snapshot)
        local data = ns.db.chars[ns.CharacterKey()]
        if data then
            print(string.format("|cffe2b657Chillax|r : %d quêtes en cours, %d terminées, %d métiers. Fais /reload pour l'écrire sur disque.",
                #(data.quests or {}), #(data.completed or {}), #(data.skills or {})))
        else
            print("|cffe2b657Chillax|r : instantané impossible, tape /chill debug.")
        end
        return
    end
    if message == "debug" then
        local list = ns.db.errors or {}
        if #list == 0 then
            print("|cffe2b657Chillax|r : aucune erreur enregistrée.")
        end
        for _, entry in ipairs(list) do
            print(string.format("|cffe2b657Chillax|r [%s] %s : %s", date("%H:%M", entry.at), entry.label, entry.message))
        end
        return
    end
    local profil = message:match("^profil%s*(%a*)$")
    if profil then
        if profil ~= "" and ns.SetProfil(profil) then
            print("|cffe2b657Chillax|r : profil « " .. profil .. " » pour ce perso.")
        else
            print("|cffe2b657Chillax|r : profil actuel « " .. (ns.Perso().profil or "route") .. " ». /chill profil route ou /chill profil mule.")
        end
        return
    end
    -- /chill rapide : bascule ; /chill rapide 40 : jusqu'au niveau 40 ; /chill rapide 60 : sans arrêt ;
    -- /chill rapide off : retour à la route normale.
    local fast = message:match("^rapide%s*(%w*)$") or message:match("^ultra%s*(%w*)$")
    if fast then
        local level = tonumber(fast)
        local settings = ns.FastSettings()
        if fast == "off" or fast == "non" then
            ns.SetFast(false)
        elseif level then
            ns.SetFastTarget(level)
            ns.SetFast(true)
        elseif fast == "" then
            ns.SetFast(not settings.on)
        else
            print("|cffe2b657Chillax|r : /chill rapide, /chill rapide 40 (s'arrête au niveau 40), /chill rapide off.")
            return
        end
        settings = ns.FastSettings()
        if ns.FastActive() then
            print("|cffe2b657Chillax|r : Ultra fast " .. (settings.cible and ("jusqu'au niveau " .. settings.cible) or "jusqu'à 60")
                .. ". /chill rapide off pour revenir à la route normale.")
        else
            print("|cffe2b657Chillax|r : route normale.")
        end
        return
    end
    -- /chill guide : flèche de l'Ultra fast oui / non ; /chill guide questie : suivi Questie caché ou non.
    local guide = message:match("^guide%s*(%a*)$")
    if guide then
        local settings = ns.FastSettings()
        if guide == "questie" then
            ns.SetGuideOption("questie", settings.questie == false)
        elseif guide == "on" or guide == "off" or guide == "" then
            local on = guide == "on" or (guide == "" and settings.guide == false)
            ns.SetGuideOption("guide", on)
        else
            print("|cffe2b657Chillax|r : /chill guide (flèche oui / non), /chill guide questie (suivi Questie caché ou non).")
            return
        end
        settings = ns.FastSettings()
        local state = settings.guide ~= false and "flèche de guidage activée" or "flèche de guidage coupée"
        local questie = (settings.guide ~= false and settings.questie ~= false) and "suivi Questie caché" or "suivi Questie visible"
        local hint = ns.FastActive() and "" or " (elle ne joue qu'en Ultra fast : /chill rapide)"
        print("|cffe2b657Chillax|r : " .. state .. ", " .. questie .. hint .. ".")
        return
    end
    if message == "rappels" then
        local on = ns.db.ui.reminders == false
        ns.db.ui.reminders = on
        print("|cffe2b657Chillax|r : rappels de passage " .. (on and "activés." or "coupés (/chill rappels pour les remettre)."))
        return
    end
    if message == "sac" or message == "livres" then
        panel:Show()
        goTab(message)
        return
    end
    if message == "reset" then
        ns.db.ui.geometry = nil
        panel:ClearAllPoints()
        panel:SetPoint("CENTER")
        panel:SetSize(DEFAULT_W, DEFAULT_H)
        panel:Show()
        render()
        print("|cffe2b657Chillax|r : fenêtre remise au centre, taille d'origine.")
        return
    end
    ns.TogglePanel()
end
