-- Chillax : enveloppe du panneau, registre dynamique des onglets, minicarte et commandes.

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local rgb, plural = UI.rgb, UI.plural
local DEFAULT_W, DEFAULT_H = UI.DEFAULT_W, UI.DEFAULT_H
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
        UI.addText("Erreur d'affichage : " .. tostring(err), F.small, C.alert)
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

-- Commandes : /chill, /chillax, /fdr ---------------------------------------------------------

SLASH_CHILLAX1 = "/chill"
SLASH_CHILLAX2 = "/chillax"
SLASH_CHILLAX3 = "/fdr"
SlashCmdList.CHILLAX = function(message)
    message = (message or ""):lower()
    if message == "aide" or message == "help" then
        print("|cffe2b657Chillax|r — commandes disponibles :")
        print("  /chill : ouvrir/fermer le panneau · /chill sync : instantané · /chill debug : erreurs")
        print("  /chill spe <nom> : spé équipement · /chill vente on|off : gris auto · /chill badges on|off")
        print("  /chill bulles on|off : infobulles · /chill gossip on|off : skip vol/auberge")
        print("  /chill sorts : sorts manqués · /chill orphelines : quêtes hors route · /chill hv : scan HV")
        print("  /chill cible [off] : macro de ciblage · /chill dangers · /chill marchands")
        print("  /chill rapide [niveau|off] · /chill guide [normal|off] · /chill rappels on|off")
        return
    end
    if message == "sync" then
        ns.Safe("instantané", ns.Snapshot)
        local data = ns.Store.Char(ns.CharacterKey())
        if data then
            print(string.format("|cffe2b657Chillax|r : %d quêtes en cours, %d terminées, %d métiers. Fais /reload pour l'écrire sur disque.",
                #(data.quests or {}), #(data.completed or {}), #(data.skills or {})))
        else
            print("|cffe2b657Chillax|r : instantané impossible, tape /chill debug.")
        end
        return
    end
    if message == "debug" then
        local list = ns.Store.Errors()
        if #list == 0 then
            print("|cffe2b657Chillax|r : aucune erreur enregistrée.")
        end
        for _, entry in ipairs(list) do
            print(string.format("|cffe2b657Chillax|r [%s] %s : %s", date("%H:%M", entry.at), entry.label, entry.message))
        end
        return
    end
    if message == "now" or message == "quoi" then
        local rec = ns.Direct and ns.Safe("director", function() return ns.Direct() end)
        if not rec or not rec.primary then
            print("|cffe2b657Chillax|r : " .. ns.T("director_cmd_none"))
            return
        end
        print("|cffe2b657Chillax|r : " .. rec.primary.title .. " (" .. (rec.primary.summary or "") .. ").")
        for i = 1, math.min(2, #rec.alternatives) do
            local alt = rec.alternatives[i]
            print("  • " .. alt.title .. " — " .. (alt.summary or ""))
        end
        return
    end
    if message == "unpin" or message == "auto" then
        if ns.ClearPinnedGoal then ns.ClearPinnedGoal() end
        print("|cffe2b657Chillax|r : suivi adaptatif automatique réactivé.")
        return
    end
    if message == "export" then
        if ns.OpenExportDialog then ns.OpenExportDialog() end
        return
    end
    if message == "import" or message:match("^import%s+") then
        local importRaw = message:match("^import%s+(.*)$") or ""
        if importRaw ~= "" then
            local ok, info = ns.ImportState(importRaw)
            if ok then
                print("|cffe2b657Chillax|r : import réussi (" .. tostring(info) .. " étape(s) mise(s) à jour).")
            else
                print("|cffe2b657Chillax|r : échec de l'import — " .. tostring(info))
            end
        elseif ns.OpenImportDialog then
            ns.OpenImportDialog()
        end
        return
    end
    local spe = message:match("^spe%s*(%S*)$")
    if spe then
        if spe ~= "" and ns.SetGearSpec and ns.SetGearSpec(spe) then
            local current = ns.GearSpec()
            local label = (ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[current]) or current
            print("|cffe2b657Chillax|r : " .. ns.T("gear_set_ok", label))
        else
            local current = ns.GearSpec and ns.GearSpec() or "default"
            local label = (ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[current]) or current
            print("|cffe2b657Chillax|r : " .. ns.T("gear_set_usage", label))
        end
        return
    end
    local vente = message:match("^vente%s*(%a*)$")
    if vente then
        if vente == "on" then
            ns.SetAutoSell(true)
        elseif vente == "off" then
            ns.SetAutoSell(false)
        end
        local on = ns.AutoSellEnabled and ns.AutoSellEnabled()
        print("|cffe2b657Chillax|r : " .. ns.T("helper_autosell_state", on and ns.T("state_on") or ns.T("state_off")))
        return
    end
    local badges = message:match("^badges%s*(%a*)$")
    if badges then
        if badges == "on" then
            ns.SetBagBadges(true)
        elseif badges == "off" then
            ns.SetBagBadges(false)
        end
        local on = ns.BagBadgesEnabled and ns.BagBadgesEnabled()
        print("|cffe2b657Chillax|r : " .. ns.T("helper_badges_state", on and ns.T("state_on") or ns.T("state_off")))
        return
    end
    local bulles = message:match("^bulles%s*(%a*)$")
    if bulles then
        local ui = ns.Store.UI()
        if bulles == "on" then
            ui.tooltips = true
        elseif bulles == "off" then
            ui.tooltips = false
        end
        local on = ui.tooltips ~= false
        print("|cffe2b657Chillax|r : " .. ns.T("helper_tooltips_state", on and ns.T("state_on") or ns.T("state_off")))
        return
    end
    if message == "sorts" or message == "formateur" then
        local missing = ns.TrainerSpellsDue and ns.TrainerSpellsDue(nil, nil, true) or {}
        if #missing == 0 then
            local nextLvl, count = ns.NextTrainerLevel and ns.NextTrainerLevel()
            if nextLvl then
                print(string.format("|cffe2b657Chillax|r : tous tes sorts sont à jour (prochains au niveau %d : %d).", nextLvl, count))
            else
                print("|cffe2b657Chillax|r : tous tes sorts sont à jour.")
            end
        else
            print(string.format("|cffe2b657Chillax|r : %d sort(s) non appris :", #missing))
            for i = 1, math.min(8, #missing) do
                local s = missing[i]
                print(string.format("  • niv. %d : %s%s", s.level, s.name, s.race and " (racial)" or ""))
            end
            if #missing > 8 then print(string.format("  … et %d autre(s).", #missing - 8)) end
        end
        return
    end
    if message == "orphelines" or message == "orphans" then
        local orphans = ns.OrphanQuests and ns.OrphanQuests() or {}
        if #orphans == 0 then
            print("|cffe2b657Chillax|r : aucune quête orpheline dans ton journal.")
        else
            print(string.format("|cffe2b657Chillax|r : %d quête(s) hors route :", #orphans))
            for i = 1, math.min(8, #orphans) do
                local q = orphans[i]
                print(string.format("  • [%d] %s%s", q.level or 0, q.title, q.zone and (" (" .. q.zone .. ")") or ""))
            end
        end
        return
    end
    if message == "dangers" then
        local list = ns.DangerousInZone and ns.DangerousInZone() or {}
        if #list == 0 then
            print("|cffe2b657Chillax|r : aucun élite ou patrouille répertorié dans cette zone.")
        else
            print(string.format("|cffe2b657Chillax|r : %d danger(s) connu(s) ici :", #list))
            for i = 1, math.min(8, #list) do
                local m = list[i]
                local lvl = m.min and (m.max and m.max ~= m.min and (m.min .. "-" .. m.max) or tostring(m.min)) or "?"
                print(string.format("  • %s (niv. %s · %s%s)", m.nom, lvl, m.cls or "Normal", m.patrol and " · patrouille" or ""))
            end
        end
        return
    end
    if message == "marchands" or message == "vendors" then
        local list = ns.LimitedVendorsInZone and ns.LimitedVendorsInZone() or {}
        if #list == 0 then
            print("|cffe2b657Chillax|r : aucun marchand à objets limités connu dans cette zone.")
        else
            print(string.format("|cffe2b657Chillax|r : %d marchand(s) à objets limités ici :", #list))
            for i = 1, math.min(8, #list) do
                local v = list[i]
                print(string.format("  • %s (%.1f, %.1f — %s)", v.nom, v.x, v.y, v.kind))
            end
        end
        return
    end
    if message == "cible off" then
        local ok = ns.DeleteTargetMacro and ns.DeleteTargetMacro()
        print("|cffe2b657Chillax|r : " .. (ok and "macro ChillaxCible supprimée." or "macro absente ou combat en cours."))
        return
    end
    if message == "cible" then
        local names = ns.CurrentGuideTargetNames and ns.CurrentGuideTargetNames() or {}
        local ok, status = ns.UpdateTargetMacro and ns.UpdateTargetMacro(names, 8)
        if ok then
            print(string.format("|cffe2b657Chillax|r : macro ChillaxCible %s (%s).",
                status == "created" and "créée" or "mise à jour", table.concat(names, ", ")))
        elseif status == "combat" then
            print("|cffe2b657Chillax|r : impossible de modifier la macro en combat.")
        else
            print("|cffe2b657Chillax|r : aucune cible détectée pour la macro (sélectionne une cible ou active un hub).")
        end
        return
    end
    local gossip = message:match("^gossip%s*(%a*)$")
    if gossip then
        if gossip == "on" then
            ns.SetSkipGossip(true)
        elseif gossip == "off" then
            ns.SetSkipGossip(false)
        end
        local on = ns.SkipGossipEnabled and ns.SkipGossipEnabled()
        print("|cffe2b657Chillax|r : " .. ns.T("helper_gossip_state", on and ns.T("state_on") or ns.T("state_off")))
        return
    end
    if message == "hv" then
        local ok, err = ns.ScanAHUpgrades and ns.ScanAHUpgrades()
        if ok then
            print("|cffe2b657Chillax|r : scan HV lancé, résultat affiché dès réception.")
        elseif err == "cooldown" then
            print("|cffe2b657Chillax|r : scan complet HV en recharge, réessaie plus tard.")
        else
            print("|cffe2b657Chillax|r : ouvre d'abord l'Hôtel des Ventes pour scanner les améliorations.")
        end
        return
    end
    local profil = message:match("^profil%s*(%a*)$")
    if profil then
        if profil ~= "" and ns.SetProfil(profil) then
            print("|cffe2b657Chillax|r : profil « " .. profil .. " » pour ce perso.")
        else
            print("|cffe2b657Chillax|r : profil actuel « " .. (ns.Store.Perso().profil or "route") .. " ». /chill profil route ou /chill profil mule.")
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
    -- /chill guide : flèche oui / non ; /chill guide questie : suivi Questie ; /chill guide normal : flèche adaptative hors Ultra fast.
    -- /chill guide carte : la tournée numérotée sur la carte du monde et la minicarte.
    local guide = message:match("^guide%s*(%a*)$")
    if guide then
        local settings = ns.FastSettings()
        if guide == "questie" then
            ns.SetGuideOption("questie", settings.questie == false)
        elseif guide == "carte" then
            ns.SetGuideOption("carte", settings.carte == false)
            print("|cffe2b657Chillax|r : tournée sur la carte " .. (settings.carte == false and "affichée." or "masquée."))
            return
        elseif guide == "normal" or guide == "always" or guide == "adaptatif" then
            ns.SetGuideAlways(not ns.GuideAlways())
            print("|cffe2b657Chillax|r : guidage adaptatif en route normale " .. (ns.GuideAlways() and "activé." or "coupé."))
            return
        elseif guide == "on" or guide == "off" or guide == "" then
            local on = guide == "on" or (guide == "" and settings.guide == false)
            ns.SetGuideOption("guide", on)
        else
            print("|cffe2b657Chillax|r : /chill guide [on|off|normal|questie|carte].")
            return
        end
        settings = ns.FastSettings()
        local state = settings.guide ~= false and "flèche de guidage activée" or "flèche de guidage coupée"
        local questie = (settings.guide ~= false and settings.questie ~= false) and "suivi Questie caché" or "suivi Questie visible"
        local hint = ns.GuideOn() and "" or " (active en Ultra fast, sur objectif épinglé ou /chill guide normal)"
        print("|cffe2b657Chillax|r : " .. state .. ", " .. questie .. hint .. ".")
        return
    end
    if message == "talent debug" or message == "talents debug" then
        print("|cffe2b657Chillax|r : diagnostic des talents :")
        for _, line in ipairs(ns.TalentPointsDebug and ns.TalentPointsDebug() or {}) do
            print("  · " .. line)
        end
        return
    end
    if message == "talent" or message == "talents" then
        local info = ns.TalentBannerRefresh and ns.TalentBannerRefresh(nil, true)
        if info and info.name then
            local rankTxt = (info.rank and info.maxRank and info.maxRank > 1) and (" (rang " .. info.rank .. "/" .. info.maxRank .. ")") or ""
            local treeTxt = info.tree and (" [" .. info.tree .. "]") or ""
            print("|cffe2b657Chillax|r : " .. info.count .. " point(s) libre(s) → " .. info.name .. rankTxt .. treeTxt .. (info.why and (" — " .. info.why) or ""))
        elseif info then
            print("|cffe2b657Chillax|r : " .. info.count .. " point(s) libre(s), aucun talent du plan trouvé dans ton arbre (onglet Talents, /chill talent debug).")
        else
            local lv, name = ns.NextTalent and ns.NextTalent()
            if lv and name then
                print("|cffe2b657Chillax|r : aucun point libre. Prochain (niv. " .. lv .. ") : " .. name .. ".")
            else
                print("|cffe2b657Chillax|r : aucun point de talent à dépenser.")
            end
        end
        return
    end
    if message == "packs" then
        local packs = ns.Packs and ns.Packs() or {}
        print("|cffe2b657Chillax|r : " .. #packs .. " pack(s) actif(s) :")
        for _, m in ipairs(packs) do
            local kind = m.builtin and "intégré" or "LoadOnDemand"
            print("  · " .. tostring(m.name or m.id) .. " v" .. tostring(m.version or "?") .. " [" .. tostring(m.faction or "Neutral") .. ", " .. kind .. "]")
        end
        return
    end
    if message == "rappels" then
        local ui = ns.Store.UI()
        local on = ui.reminders == false
        ui.reminders = on
        print("|cffe2b657Chillax|r : rappels de passage " .. (on and "activés." or "coupés (/chill rappels pour les remettre)."))
        return
    end
    if message == "sac" or message == "livres" then
        panel:Show()
        goTab(message)
        return
    end
    if message == "reset" then
        ns.Store.UI().geometry = nil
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
