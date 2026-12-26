-- Cadre flottant de guidage Ultra fast (ChillaxGuide).
-- Affiche la flèche (une icône du geste une fois sur place), le geste ou l'étape de trajet en cours et la liste du hub ;
-- délègue la logique au moteur (ns.GuideEngine) et le masquage du suivi Questie à ns.Questie.

local _, ns = ...
local unpack = unpack or table.unpack

function ns.QuestieHidden()
    return ns.Questie and ns.Questie.IsTrackerHidden and ns.Questie.IsTrackerHidden() or false
end

-- Le cadre ---------------------------------------------------------------------------------

local MEDIA = "Interface\\AddOns\\Chillax\\Media\\"
local frame, arrow, hereIcon, kindText, countText, nameText, subText, line, rows, footer, footerButton
local hub, gesture, aim, target, travel, detour
local onTheWay = {} -- quêtes du hub dont un objectif est sur le trajet (ns.OnTheWay)
local syncQuestItems -- défini plus bas, appelé dès le glisser du cadre
local ROW_H, TOP_H, WIDTH = 17, 66, 316

local function color(name)
    local C = ns.C or {}
    return C[name] or { 1, 1, 1 }
end

local function hexColor(c)
    local function byte(v) return math.floor(v * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3]))
end

local function fontOf(name, fallback)
    return (ns.F and ns.F[name]) or fallback
end

local function savePosition(self)
    local point, _, relative, x, y = self:GetPoint()
    ns.Store.UI().guide = { point = point, relative = relative, x = x, y = y }
end

local function build()
    if frame then return end
    frame = CreateFrame("Button", "ChillaxGuide", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    frame:SetSize(WIDTH, TOP_H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local saved = ns.Store.UI().guide
    if saved and saved.point then
        frame:SetPoint(saved.point, UIParent, saved.relative or saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -240)
    end
    local bg = color("bg")
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 12,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        frame:SetBackdropColor(bg[1], bg[2], bg[3], 0.94)
        local g = color("gold")
        frame:SetBackdropBorderColor(g[1], g[2], g[3], 0.55)
    else
        local back = frame:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(bg[1], bg[2], bg[3], 0.94)
    end
    local edge = frame:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", 3, -3)
    edge:SetPoint("BOTTOMLEFT", 3, 3)
    edge:SetWidth(3)
    frame.edge = edge

    arrow = frame:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture(MEDIA .. "fleche")
    arrow:SetSize(38, 38)
    arrow:SetPoint("TOPLEFT", 12, -12)
    -- Texture à part : changer celle de la flèche en marche la ferait clignoter le temps du chargement.
    hereIcon = frame:CreateTexture(nil, "ARTWORK")
    hereIcon:SetSize(38, 38)
    hereIcon:SetPoint("TOPLEFT", 12, -12)
    hereIcon:Hide()

    local function text(fontName, fallback, anchor, x, y, width, justify)
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(fontOf(fontName, fallback))
        fs:SetPoint(anchor, x, y)
        if width then fs:SetWidth(width) end
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    kindText = text("tiny", GameFontHighlightSmall, "TOPLEFT", 60, -9, 150)
    countText = text("tiny", GameFontHighlightSmall, "TOPRIGHT", -10, -9, 90, "RIGHT")
    nameText = text("heading", GameFontNormal, "TOPLEFT", 60, -22, WIDTH - 70)
    subText = text("small", GameFontHighlightSmall, "TOPLEFT", 60, -40, WIDTH - 70)
    line = frame:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", 10, -TOP_H)
    line:SetPoint("TOPRIGHT", -10, -TOP_H)
    line:SetHeight(1)
    local hair = color("hairline")
    line:SetColorTexture(hair[1], hair[2], hair[3], hair[4] or 0.09)
    rows = {}
    for index = 1, ns.GUIDE.liste do
        local top = -TOP_H - 6 - (index - 1) * ROW_H
        rows[index] = {
            left = text("small", GameFontHighlightSmall, "TOPLEFT", 14, top, WIDTH - 100),
            right = text("small", GameFontHighlightSmall, "TOPRIGHT", -10, top, 80, "RIGHT"),
        }
    end

    footer = text("small", GameFontHighlightSmall, "BOTTOMLEFT", 14, 8, WIDTH - 28)
    -- La ligne du bas se clique seulement quand elle propose un détour ou en explique un.
    footerButton = CreateFrame("Button", "ChillaxGuideDetour", frame)
    footerButton:SetPoint("BOTTOMLEFT", 6, 4)
    footerButton:SetSize(WIDTH - 12, ROW_H + 2)
    footerButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    footerButton:SetScript("OnClick", function(self, button)
        if self.offer and button == "RightButton" then
            ns.DismissDetour(self.offer)
        elseif self.offer then
            ns.AcceptDetour(self.offer)
        elseif button == "RightButton" then
            ns.StopDetour()
        end
        if GameTooltip then GameTooltip:Hide() end
    end)
    footerButton:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        local offer = self.offer
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(ns.T(not offer and "detour_tip_encours" or offer.kind == "equipement" and "detour_tip_faible" or "detour_tip"))
        for _, detail in ipairs(offer and offer.details or { self.why }) do GameTooltip:AddLine(detail, 1, 1, 1, true) end
        if offer and offer.kind ~= "equipement" then
            GameTooltip:AddLine(ns.T("detour_tip_oui"), unpack(color("gold")))
        elseif offer and offer.place then
            GameTooltip:AddLine(ns.T("detour_tip_carte"), unpack(color("gold")))
        end
        GameTooltip:AddLine(ns.T(offer and "detour_tip_non" or "detour_tip_fin"), 0.6, 0.6, 0.64)
        GameTooltip:Show()
    end)
    footerButton:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    footerButton:Hide()

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition(self)
        self.movedAt = GetTime and GetTime() or 0
        syncQuestItems()
    end)
    frame:SetScript("OnClick", function(self, button)
        -- Le bouton relâché au bout d'un glisser n'est pas un clic.
        if self.movedAt and GetTime and GetTime() - self.movedAt < 0.3 then return end
        if button == "RightButton" then
            if ns.OpenRoute then ns.OpenRoute() end
        elseif target and (travel or gesture) then
            ns.ShowOnMap(target, travel and travel.leg.texte or gesture.name)
        end
    end)
    frame:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(ns.T("hud_tip_title"))
        GameTooltip:AddLine(ns.T("hud_tip_click"), 1, 1, 1)
        GameTooltip:AddLine(ns.T("hud_tip_right"), 1, 1, 1)
        GameTooltip:AddLine(ns.T("hud_tip_drag"), 0.6, 0.6, 0.64)
        for _, bonus in ipairs(ns.BonusOn() and ns.ActiveBonus() or {}) do
            GameTooltip:AddLine(ns.BonusLine(bonus), unpack(color("gold")))
        end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    local elapsedSum, ticks, lastArrowError = 0, 0, nil
    frame:SetScript("OnUpdate", function(_, elapsed)
        elapsedSum = elapsedSum + (elapsed or 0)
        if elapsedSum < 0.05 then return end
        elapsedSum = 0
        ticks = ticks + 1
        -- Toutes les secondes : en marchant, l'objectif le plus proche change.
        -- Protégé : une erreur ici se répéterait 20 fois par seconde ; on la note une seule fois.
        local ok, err = pcall(function()
            if ticks % 20 == 0 then ns.GuidePick() end
            ns.GuideArrow()
        end)
        if not ok and err ~= lastArrowError then
            lastArrowError = err
            if ns.Store and ns.Store.LogError then ns.Store.LogError("flèche", err) end
        end
    end)
end

-- « DÉTOUR · RENDRE » hors de la route, « RENDRE » sinon.
local function badge(label)
    return (hub.detour and (ns.T("detour_badge") .. " · ") or "") .. string.upper(label)
end

-- Remplit le haut du cadre : le geste, son lieu ; la flèche se règle à part, en continu.
local function fillGesture()
    local look = gesture and ns.GESTURE_LOOK[gesture.kind]
    local count = string.format("hub %d/%d", math.min(hub.done, hub.needed), hub.needed)
    countText:SetText(hexColor(color("muted")) .. count .. "|r")
    if not gesture then
        local grind = ns.GrindTarget and ns.GrindTarget(hub)
        if grind then
            kindText:SetText(hexColor(color("gold")) .. ns.T("hud_grind_badge") .. "|r")
            nameText:SetText(ns.T("hud_grind_title", grind.targetLevel, grind.missing))
            nameText:SetTextColor(unpack(color("gold")))
            subText:SetText(grind.tip)
            subText:SetTextColor(unpack(color("muted")))
            frame.edge:SetColorTexture(unpack(color("gold")))
            return
        end
        kindText:SetText(hexColor(color("muted")) .. "HUB|r")
        nameText:SetText(hub.step.label or "Hub")
        nameText:SetTextColor(unpack(color("ink")))
        subText:SetText(ns.T("hud_hub_empty"))
        subText:SetTextColor(unpack(color("muted")))
        frame.edge:SetColorTexture(unpack(color("hairline")))
        return
    end
    local tint = color(look[2])
    kindText:SetText(hexColor(tint) .. badge(look[1]) .. "|r")
    if hub.detour then countText:SetText("") end
    nameText:SetText(gesture.name)
    nameText:SetTextColor(unpack(color("ink")))
    frame.edge:SetColorTexture(tint[1], tint[2], tint[3], 0.9)
    subText:SetTextColor(unpack(color("muted")))
    local timed = ns.ChronoGesture(hub.gestures)
    if timed then
        -- Le décompte prend la place du compteur du hub : c'est lui qui compte maintenant.
        local left = ns.ChronoLeft(timed) or 0
        local urgent = color(left <= ns.CHRONO.urgent and "alert" or "gold")
        countText:SetText(ns.CHRONO_ICON .. " " .. hexColor(urgent) .. ns.ChronoText(left) .. "|r")
        if gesture.timed then
            kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r" .. hexColor(urgent) .. " · CHRONO|r")
            frame.edge:SetColorTexture(urgent[1], urgent[2], urgent[3], 0.9)
        elseif detour then
            -- Un geste rapide glissé avant : le cadre dit qu'il a fait le calcul.
            kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r" .. hexColor(color("done"))
                .. " · " .. ns.DetourText(detour) .. "|r")
        end
    end
end

-- En trajet : l'étape en cours en haut, toutes les étapes en dessous.
local function fillTravel()
    local leg = travel.leg
    local look = ns.LEG_LOOK[leg.type] or { "Trajet", "azure" }
    local tint = color(look[2])
    kindText:SetText(hexColor(tint) .. badge(look[1]) .. "|r")
    countText:SetText(hub.detour and "" or hexColor(color("muted")) .. string.format("trajet %d/%d", travel.index, #travel.legs) .. "|r")
    nameText:SetText(leg.texte)
    nameText:SetTextColor(unpack(color("ink")))
    subText:SetTextColor(unpack(color("muted")))
    frame.edge:SetColorTexture(tint[1], tint[2], tint[3], 0.9)
end

-- Une seule ligne sous la liste, par priorité : pourquoi ce détour, le bonus à prendre maintenant, un détour
-- proposé, les bonus qui courent, l'équipement faible.
local bonusText
local function footerText()
    local why = gesture and gesture.why or hub.detour and hub.gestures[1] and hub.gestures[1].why
    footerButton.offer, footerButton.why = nil, hub.detour and why or nil
    if why then return hexColor(color("gold")) .. ns.T("why_label") .. "|r" .. hexColor(color("muted")) .. why .. "|r" end
    local hint, running = bonusText()
    if hint then return hint end
    local offer = ns.DetourOffer()
    -- L'équipement peut attendre : il ne cache pas les bonus qui courent.
    if offer and offer.kind == "equipement" and running then offer = nil end
    footerButton.offer = offer
    return offer and (hexColor(color("teal")) .. offer.text .. "|r") or running
end

-- Le conseil du moment, puis à défaut les bonus actifs.
function bonusText()
    if not ns.BonusOn() then return nil end
    local pos = ns.PlayerSpot()
    local hint = ns.BonusHint({
        travel = travel ~= nil,
        hunting = gesture and gesture.kind == "faire" and aim and aim.action == "tuer"
            or not gesture and ns.GrindTarget(hub) ~= nil,
        distance = gesture and aim and (ns.Aim(pos, aim) or math.huge) or nil,
    })
    if hint then return hexColor(color("gold")) .. hint .. "|r" end
    local parts = {}
    for _, bonus in ipairs(ns.ActiveBonus()) do table.insert(parts, ns.BonusLine(bonus)) end
    if #parts == 0 then return nil end
    -- Dit pourquoi la flèche laisse une cueillette plus proche.
    if ns.IsHunt(gesture) and not travel and ns.WorldBuff() then table.insert(parts, ns.T("bonus_chasse")) end
    return nil, hexColor(color("muted")) .. table.concat(parts, " · ") .. "|r"
end

local function setRowsHeight(shown)
    local bonus = ns.Safe("bonus", footerText)
    footer:SetText(bonus or "")
    footerButton:SetShown(footerButton.offer ~= nil or footerButton.why ~= nil)
    line:SetShown(shown > 0 or bonus ~= nil)
    local below = shown * ROW_H + (bonus and ROW_H or 0)
    frame:SetHeight(TOP_H + (below > 0 and (12 + below) or 0))
end

local function fillLegRows()
    local shown = 0
    for index, row in ipairs(rows) do
        local leg = travel.legs[index]
        if leg then
            shown = index
            local tint, state = color("muted"), ""
            if index < travel.index then
                local done = leg.type ~= "pv" and leg.type ~= "foyer" or ns.LegDone(leg)
                tint, state = done and color("done") or color("muted"), done and ns.T("hud_leg_done") or ns.T("hud_leg_skipped")
            elseif index == travel.index then
                tint, state = color("ink"), ns.T("hud_leg_active")
            end
            row.left:SetText(hexColor(tint) .. index .. ". " .. leg.texte .. "|r")
            row.right:SetText(hexColor(tint) .. state .. "|r")
            row.left:Show()
            row.right:Show()
        else
            row.left:Hide()
            row.right:Hide()
        end
    end
    setRowsHeight(shown)
end

-- Le bas : les quêtes du journal pour ce hub, comme le suivi de Questie, en plus sobre.
local function fillRows()
    local shown = 0
    for index, row in ipairs(rows) do
        local quest = hub.current[index]
        if quest then
            shown = index
            local mark = quest.complete and hexColor(color("done")) or hexColor(color("ink"))
            if quest.failed then mark = hexColor(color("alert")) end
            row.left:SetText(mark .. quest.name .. "|r")
            local progress = quest.complete and ns.T("hud_quest_turnin") or (quest.note and quest.note:match("(%d+%s*/%s*%d+)%s*$")) or ""
            local tint = quest.complete and hexColor(color("done")) or hexColor(color("muted"))
            if not quest.complete and onTheWay[quest.quest] then
                -- Un objectif sur ton trajet : à faire en passant (le geste en cours est ailleurs).
                progress = ns.T("hud_quest_ontheway") .. (progress ~= "" and (" · " .. progress) or "")
                tint = hexColor(color("teal"))
            end
            if quest.failed then
                progress, tint = ns.T("hud_quest_failed"), hexColor(color("alert"))
            elseif quest.deadline then
                local left = ns.ChronoLeft(quest) or 0
                progress = ns.ChronoText(left) .. (quest.complete and (" · " .. ns.T("hud_quest_turnin")) or "")
                tint = hexColor(color(left <= ns.CHRONO.urgent and "alert" or "gold"))
            end
            row.right:SetText(tint .. progress .. "|r")
            row.left:Show()
            row.right:Show()
        else
            row.left:Hide()
            row.right:Hide()
        end
    end
    setRowsHeight(shown)
end

-- Les quêtes du cadre pour les boutons d'objets : celle du geste d'abord, puis celles du hub.
local function guideQuests()
    local list, seen = {}, {}
    local function add(quest)
        if quest and not seen[quest] then seen[quest] = true; table.insert(list, quest) end
    end
    add(gesture and gesture.quest)
    for _, row in ipairs(hub and hub.current or {}) do add(row.quest) end
    return list
end

function syncQuestItems()
    if ns.QuestItemsUpdate then ns.Safe("objets de quête", function() ns.QuestItemsUpdate(guideQuests(), frame) end) end
end

-- La tournée sur la carte : recalculée seulement quand le geste ou sa cible changent (ns.GuideMapSync).
local function syncMap(pos)
    if not ns.GuideMapSync then return end
    local key = (travel and "trajet:" or "") .. (gesture and (gesture.kind .. (gesture.quest or "")) or "-")
        .. (aim and aim.x and (":" .. math.floor(aim.x) .. "," .. math.floor(aim.y)) or "")
        .. "#" .. ns.PlanRevision()
    ns.Safe("carte tournée", function() ns.GuideMapSync(hub, pos, key) end)
end

-- Choisit le geste depuis ta position (appelé à chaque changement et toutes les secondes).
-- Hors de la zone, sans geste sur ta carte : le trajet. Sans position (tram, instance), on garde
-- l'étape d'avant.
function ns.GuidePick()
    if not hub or not frame then return end
    local pos = ns.PlayerSpot()
    -- Circuit de chasse : le camp que la flèche visait, quitté, ne se revise pas tout de suite.
    ns.CircuitTick(gesture, aim, pos)
    local gap
    gesture, aim, gap, detour = ns.PickGesture(hub.gestures, pos, nil, ns.PlanHub(hub, pos))
    if gesture and (gesture.timed or detour) then
        travel = nil
    elseif pos or not (travel and travel.phase == hub.phase) then
        travel = ns.Travel(hub, pos, gap)
    end
    if travel then
        target = travel.target
        onTheWay = {}
        fillTravel()
        fillLegRows()
    else
        target = ns.ThroughEntrance(aim, pos)
        onTheWay = ns.OnTheWay(hub.gestures, gesture, pos, target)
        fillGesture()
        fillRows()
    end
    syncQuestItems()
    syncMap(pos)
    ns.GuideArrow(pos)
end

-- Oriente la flèche et écrit la distance ; sur place, l'icône du geste la remplace.
function ns.GuideArrow(pos)
    if not frame or not hub then return end
    hereIcon:Hide()
    if not gesture and not travel then arrow:Hide() return end
    pos = pos or ns.PlayerSpot()
    local muted = hexColor(color("muted"))
    local who
    if travel then
        if UnitOnTaxi and UnitOnTaxi("player") then
            arrow:Hide()
            local flight = ns.ActiveFlight and ns.ActiveFlight()
            local timerText = ""
            if flight and flight.remaining then
                local secs = math.max(0, math.floor(flight.remaining + 0.5))
                timerText = string.format(" · %d:%02d", math.floor(secs / 60), secs % 60)
            end
            subText:SetText(muted .. ns.T("hud_in_flight") .. (travel.leg.lieu and ns.T("hud_to_dest", travel.leg.lieu) or "") .. timerText .. "|r")
            return
        end
        who = travel.leg.note or (target and target.npc)
        if travel.leg.type == "foyer" and ns.HearthAdvice then
            local advice = ns.HearthAdvice()
            if advice and advice.reason then
                who = (who and (who .. " · ") or "") .. advice.reason
            end
        end
        if target and target.passage then
            who = "passage appris" .. (who and (" · " .. who) or "")
        end
    else
        who = ns.GestureWhere(gesture, aim)
        local known = gesture.kind == "prendre" and ns.ChronoKnown and ns.ChronoKnown(gesture.quest)
        if known then
            who = (who and (who .. " · ") or "") .. "chrono " .. math.floor(known / 60 + 0.5) .. " min"
        end
        if target and target.entree then
            who = (who and (who .. " · ") or "") .. ns.T("hud_entrance", target.entree)
        end
    end
    if not target then
        arrow:Hide()
        subText:SetText(muted .. (who or "Pas de position connue : lis le journal.") .. "|r")
        return
    end
    if not pos and target.map and target.map == ns.CurrentMap() then
        arrow:Hide()
        subText:SetText(muted .. (who and (who .. " · ") or "") .. "position masquée par le jeu pour l'instant|r")
        return
    end
    local distance, dx, dy, here = ns.Aim(pos, target)
    if not dx then
        arrow:Hide()
        subText:SetText(muted .. (who and (who .. " · ") or "") .. "sur " .. (ns.MapName(target.map) or "une autre carte") .. "|r")
        return
    end
    local facing = GetPlayerFacing and GetPlayerFacing()
    -- Orientation secrète : pas de rotation possible, on garde la distance et on cache la flèche.
    if ns.IsSecret(facing) then facing = nil end
    if here then
        local icon, tint = ns.HereIcon(gesture, travel and travel.leg, target)
        hereIcon:SetTexture(MEDIA .. "ici-" .. icon)
        hereIcon:SetVertexColor(unpack(color(tint)))
        hereIcon:Show()
    elseif facing then
        arrow:SetRotation(ns.ArrowAngle(dx, dy, facing))
        arrow:SetVertexColor(unpack(color("gold")))
    end
    arrow:SetShown(not here and facing ~= nil)
    local where = here and (hexColor(color("done")) .. "tu y es|r")
        or (distance and ns.GuideEngine.distanceText(distance))
        or string.format("%.0f, %.0f", target.x, target.y)
    subText:SetText(muted .. (who and (who .. " · ") or "") .. "|r" .. (here and where or (muted .. where .. "|r")))
end

local queue

-- Recalcule tout : appelé sur les événements de quête, de zone et de réglage.
function ns.GuideRefresh()
    local me = ns.Me()
    local on = ns.GuideOn(me)
    local found = on and ns.Safe("guidage", ns.HubGestures) or nil
    -- Sans cadre (pas de hub) et un chrono en cours : le suivi de Questie revient, c'est lui qui le montre.
    local canHide = found or next(ns.QuestTimers()) == nil
    if ns.Questie and ns.Questie.SetTrackerHidden then
        ns.Questie.SetTrackerHidden(on and ns.FastActive(me) and ns.FastSettings(me).questie ~= false and canHide)
    end
    ns.GuideEngine.keepForward(found)
    -- Hub passé : SetManual relance le calcul (STATE_CHANGED) sur le hub suivant.
    if ns.GuideEngine.skipEmptyHub(found, queue) then return end
    hub = on and found or nil
    if not hub then
        gesture, aim, target, travel, detour = nil, nil, nil, nil, nil
        if frame then frame:Hide() end
        syncQuestItems()
        syncMap(nil)
        return
    end
    build()
    ns.GuidePick()
    frame:Show()
end

local queued = false
function queue()
    if queued then return end
    queued = true
    C_Timer.After(0.4, function()
        queued = false
        ns.Safe("guidage", ns.GuideRefresh)
    end)
end
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
    "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
    ns.On(event, queue)
end
ns.Listen("STATE_CHANGED", queue)

-- Bandeau persistant de talent à dépenser (reste affiché jusqu'à ce que les points soient dépensés).
local talentBanner, tbEyebrow, tbTitle, tbWhy, tbHint, tbIcon
local dismissedTalentLevel

-- Forever garde le cadre Classic ou passe par l'interface moderne selon la version : on essaie dans l'ordre.
local function openTalentFrame()
    local util = PlayerSpellsUtil
    local candidates = {
        ToggleTalentFrame,
        PlayerTalentFrame_Toggle,
        util and util.ToggleClassTalentFrame,
        util and util.ToggleClassTalentOrSpecFrame,
    }
    for _, toggle in ipairs(candidates) do
        if type(toggle) == "function" and pcall(toggle) then return end
    end
end

local function saveTalentBannerPos(self)
    local point, _, relative, x, y = self:GetPoint()
    ns.Store.UI().talentBanner = { point = point, relative = relative, x = x, y = y }
end

local function buildTalentBanner()
    if talentBanner then return talentBanner end
    talentBanner = CreateFrame("Button", "ChillaxTalentBanner", UIParent)
    talentBanner:SetSize(380, 76)
    talentBanner:SetFrameStrata("HIGH")
    talentBanner:SetClampedToScreen(true)
    talentBanner:SetMovable(true)
    talentBanner:EnableMouse(true)
    talentBanner:RegisterForDrag("LeftButton")
    talentBanner:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local saved = ns.Store.UI().talentBanner
    if saved and saved.point then
        talentBanner:SetPoint(saved.point, UIParent, saved.relative or saved.point, saved.x or 0, saved.y or 0)
    else
        talentBanner:SetPoint("TOP", UIParent, "TOP", 0, -90)
    end

    local bg = color("bg")
    local back = talentBanner:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(bg[1], bg[2], bg[3], 0.94)

    local gold = color("gold")
    local edge = talentBanner:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(4)
    edge:SetColorTexture(gold[1], gold[2], gold[3], 1)

    local topBorder = talentBanner:CreateTexture(nil, "BORDER")
    topBorder:SetPoint("TOPLEFT", 0, 0)
    topBorder:SetPoint("TOPRIGHT", 0, 0)
    topBorder:SetHeight(1)
    topBorder:SetColorTexture(gold[1], gold[2], gold[3], 0.45)

    local botBorder = talentBanner:CreateTexture(nil, "BORDER")
    botBorder:SetPoint("BOTTOMLEFT", 0, 0)
    botBorder:SetPoint("BOTTOMRIGHT", 0, 0)
    botBorder:SetHeight(1)
    botBorder:SetColorTexture(gold[1], gold[2], gold[3], 0.45)

    tbIcon = talentBanner:CreateTexture(nil, "ARTWORK")
    tbIcon:SetTexture("Interface\\Icons\\INV_Misc_Book_11")
    tbIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    tbIcon:SetSize(40, 40)
    tbIcon:SetPoint("LEFT", 14, 0)

    local function makeText(fontName, fallback, y, justify)
        local fs = talentBanner:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(fontOf(fontName, fallback))
        fs:SetPoint("TOPLEFT", 66, y)
        fs:SetPoint("TOPRIGHT", -14, y)
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(false)
        return fs
    end

    tbEyebrow = makeText("tiny", GameFontHighlightSmall, -9)
    tbTitle = makeText("heading", GameFontNormal, -23)
    tbWhy = makeText("small", GameFontHighlightSmall, -41)
    tbHint = makeText("tiny", GameFontHighlightSmall, -57)

    talentBanner:SetScript("OnDragStart", function(self) self:StartMoving() end)
    talentBanner:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        saveTalentBannerPos(self)
        self.movedAt = GetTime and GetTime() or 0
    end)
    talentBanner:SetScript("OnClick", function(self, button)
        if self.movedAt and GetTime and GetTime() - self.movedAt < 0.3 then return end
        if button == "RightButton" then
            local info = ns.PendingTalent and ns.PendingTalent()
            dismissedTalentLevel = info and info.playerLevel or nil
            self:Hide()
            print("|cffe2b657Chillax|r : bandeau talent masqué jusqu'au prochain niveau (/chill talent pour le réafficher).")
        elseif IsShiftKeyDown and IsShiftKeyDown() and ns.OpenTab then
            ns.OpenTab("talents")
        else
            openTalentFrame()
        end
    end)
    talentBanner:Hide()
    return talentBanner
end

function ns.TalentBannerShown()
    return talentBanner ~= nil and talentBanner:IsShown() == true
end

function ns.TalentBannerRefresh(levelOverride, forceShow)
    if forceShow then dismissedTalentLevel = nil end
    local info = ns.PendingTalent and ns.PendingTalent(ns.Me(), levelOverride) or nil
    if not info then
        if talentBanner then talentBanner:Hide() end
        return nil
    end
    if dismissedTalentLevel and dismissedTalentLevel == info.playerLevel and not forceShow then
        if talentBanner then talentBanner:Hide() end
        return info
    end
    local banner = buildTalentBanner()
    local goldHex = hexColor(color("gold"))
    local inkHex = hexColor(color("ink"))
    local mutedHex = hexColor(color("muted"))
    local ptsLabel = info.count > 1 and (info.count .. " POINTS DE TALENT") or "1 POINT DE TALENT"
    local specPart = (info.specLabel and info.specLabel ~= "") and ("  ·  Spé " .. info.specLabel) or ""
    tbEyebrow:SetText(goldHex .. ptsLabel .. " À DÉPENSER" .. mutedHex .. specPart .. "|r")

    tbIcon:SetTexture(info.icon or "Interface\\Icons\\INV_Misc_Book_11")
    if info.name then
        local rankTxt = (info.rank and info.maxRank and info.maxRank > 1)
            and (" (rang " .. info.rank .. "/" .. info.maxRank .. ")")
            or ""
        local treeTxt = info.tree and ("  " .. mutedHex .. "[" .. info.tree .. "]|r") or ""
        tbTitle:SetText(inkHex .. info.name .. goldHex .. rankTxt .. "|r" .. treeTxt)
        local why = info.why or ("Prévu au niveau " .. (info.level or info.playerLevel))
        if info.locked then why = "Pas encore accessible (prérequis ou points dans l'arbre) : " .. why end
        tbWhy:SetText(mutedHex .. why .. "|r")
    elseif info.hasTree and info.source then
        tbTitle:SetText(inkHex .. "Point disponible (niveau " .. info.playerLevel .. ")|r")
        tbWhy:SetText(mutedHex .. "Aucun talent du plan ne correspond à ton arbre : vois l'onglet Talents.|r")
    else
        tbTitle:SetText(inkHex .. "Point disponible (niveau " .. info.playerLevel .. ")|r")
        tbWhy:SetText(mutedHex .. "Aucun plan de talents pour cette classe/spé.|r")
    end
    tbHint:SetText(mutedHex .. "Clic : talents  ·  Maj-clic : onglet Talents  ·  Clic droit : masquer|r")
    banner:Show()
    return info
end

ns.Listen("TALENTS_CHANGED", function()
    ns.Safe("bandeau talent", function() ns.TalentBannerRefresh() end)
end)
ns.On("PLAYER_LEVEL_UP", function(newLevel)
    dismissedTalentLevel = nil
    C_Timer.After(0.5, function()
        ns.Safe("bandeau talent level up", function() ns.TalentBannerRefresh(tonumber(newLevel)) end)
    end)
end)
ns.Listen("STATE_CHANGED", function()
    ns.Safe("bandeau talent state", function() ns.TalentBannerRefresh() end)
end)
