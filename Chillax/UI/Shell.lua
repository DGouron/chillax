-- Chillax : enveloppe du panneau, registre dynamique des onglets et bouton de la minicarte.

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local rgb, plural = UI.rgb, UI.plural
local PAD, LEFT_W, TOP, BAND_H, GUTTER = UI.PAD, UI.LEFT_W, UI.TOP, UI.BAND_H, UI.GUTTER
local DEFAULT_ICON = UI.DEFAULT_ICON
local panel, subtitle, divider, band, bandLine = UI.panel, UI.subtitle, UI.divider, UI.band, UI.bandLine
local bandCanvas, left, right = UI.bandCanvas, UI.left, UI.right

-- Registre d'onglets dynamique ---------------------------------------------------------

local tabs = {}
local tabByKey = {}
local tabButtons = {}
local tabsBuilt = false

local function sortTabs()
    table.sort(tabs, function(a, b)
        local oa, ob = a.order or 100, b.order or 100
        if oa ~= ob then return oa < ob end
        return (a.key or "") < (b.key or "")
    end)
end

function UI.RegisterTab(spec)
    if type(spec) ~= "table" or not spec.key or type(spec.render) ~= "function" then return end
    if tabByKey[spec.key] then
        for index, existing in ipairs(tabs) do
            if existing.key == spec.key then
                tabs[index] = spec
                break
            end
        end
    else
        table.insert(tabs, spec)
    end
    tabByKey[spec.key] = spec
    tabsBuilt = false
end

local function goTab(key)
    ns.Store.UI().tab = key
    UI.scrollTo(left, 0)
    UI.scrollTo(right, 0)
    UI.render()
end
UI.goTab = goTab
ns.GoTab = goTab

-- Onglets plats : texte gris, l'onglet actif passe en or et se souligne.
function UI.BuildTabs()
    sortTabs()
    for key, button in pairs(tabButtons) do
        if not tabByKey[key] then button:Hide() end
    end
    local tabX = PAD - 8
    for _, tab in ipairs(tabs) do
        local button = tabButtons[tab.key]
        if not button then
            button = CreateFrame("Button", nil, panel)
            button.bg = button:CreateTexture(nil, "BACKGROUND")
            button.bg:SetAllPoints()
            button.bg:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.09)
            button.bg:Hide()
            button.text = button:CreateFontString(nil, "OVERLAY")
            button.text:SetFontObject(F.heading)
            button.text:SetPoint("CENTER", 0, 1)
            button.underline = button:CreateTexture(nil, "ARTWORK")
            button.underline:SetColorTexture(rgb(C.gold))
            button.underline:SetHeight(2)
            button.underline:SetPoint("BOTTOMLEFT", 6, 0)
            button.underline:SetPoint("BOTTOMRIGHT", -6, 0)
            button:SetScript("OnEnter", function(self)
                if not self.active then
                    self.text:SetTextColor(rgb(C.ink))
                    self.bg:SetColorTexture(1, 1, 1, 0.05)
                    self.bg:Show()
                end
            end)
            button:SetScript("OnLeave", function(self)
                if not self.active then
                    self.text:SetTextColor(rgb(C.muted))
                    self.bg:Hide()
                end
            end)
            tabButtons[tab.key] = button
        end
        -- ns.L renvoie la clé elle-même quand la traduction manque : on retombe alors sur le libellé de l'onglet.
        local labelKey = "tab_" .. tab.key
        local translated = ns.T and ns.T(labelKey)
        button.text:SetText((translated and translated ~= labelKey) and translated or tab.label)
        local width = (button.text:GetStringWidth() or 60) + 22
        button:SetSize(width, 26)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", panel, "TOPLEFT", tabX, -52)
        button:SetScript("OnClick", function() goTab(tab.key) end)
        button:Show()
        tabX = tabX + width + 4
    end
    tabsBuilt = true
end

-- Mise en page des colonnes selon l'onglet et la taille de la fenêtre.
local function layout(tab)
    if not tabsBuilt then UI.BuildTabs() end
    local tabSpec = tabByKey[tab]
    local width, height = panel:GetWidth(), panel:GetHeight()
    local split = tabSpec ~= nil and tabSpec.split ~= false
    local showBand = tabSpec ~= nil and (tabSpec.band == true or tab == "metiers")
    local top = TOP + 14
    band:SetShown(showBand)
    bandLine:SetShown(showBand)
    if showBand then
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

local function render()
    if not panel:IsShown() or not ns.Store.DB() then return end
    if not tabsBuilt then UI.BuildTabs() end
    local ui = ns.Store.UI()
    ui.sel = ui.sel or {}
    ui.showDone = ui.showDone or {}
    local tab = UI.OLD_TABS[ui.tab] or ui.tab
    if not tabByKey[tab] then
        tab = tabByKey.route and "route" or (tabs[1] and tabs[1].key)
    end
    if not tab then return end
    ui.tab = tab
    UI.releaseAll()
    layout(tab)
    for key, button in pairs(tabButtons) do
        button.active = key == tab
        button.text:SetTextColor(rgb(button.active and C.gold or C.muted))
        button.underline:SetShown(button.active)
        if button.bg then
            if button.active then
                button.bg:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.10)
                button.bg:Show()
            else
                button.bg:Hide()
            end
        end
    end
    local profil = ns.Store.Perso().profil == "mule" and " · mule" or ""
    if profil == "" and ns.FastActive() then
        local target = ns.FastSettings().cible
        profil = " · ultra fast" .. (target and (" jusqu'à " .. target) or "")
    end
    subtitle:SetText((UnitName("player") or "") .. " · niveau " .. UnitLevel("player") .. profil .. " · " .. (ns.Zone() or ""))
    local ok, err = pcall(tabByKey[tab].render)
    if not ok then
        UI.use(right)
        UI.addText(ns.T("ui_render_err", tostring(err)), F.small, C.alert)
        ns.Safe("affichage", function() error(err, 0) end)
    end
    for _, canvas in ipairs({ left, right }) do
        canvas.contentH = canvas.y + 16
        canvas.content:SetHeight(canvas.contentH)
        UI.updateThumb(canvas)
    end
end
UI.render = render
UI.Refresh = render
ns.Render = render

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
    local ui = ns.Store.UI()
    ui.sel = ui.sel or {}
    ui.sel.route = nil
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
    local tab = ns.Store.DB() and ns.Store.UI().tab
    if tab == "sac" or tab == "metiers" or tab == "livres" then queueRefresh() end
end)
-- XP, or et niveau : la route, le rythme et les persos les montrent en direct.
ns.Listen("LIVE_CHANGED", function()
    local tab = ns.Store.DB() and ns.Store.UI().tab
    if tab == "route" or tab == "stats" or tab == "persos" then queueRefresh() end
end)
-- Un filon miné peut changer le classement des zones de récolte.
ns.Listen("NODE_MINED", function()
    if ns.Store.DB() and ns.Store.UI().tab == "metiers" then queueRefresh() end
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
    local angle = math.rad(ns.Store.DB() and ns.Store.Minimap().angle or 200)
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
        ns.Store.Minimap().angle = math.deg(atan2(py / scale - my, px / scale - mx))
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
    UI.BuildTabs()
    placeButton()
    UI.restoreGeometry()
end)
