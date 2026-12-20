-- Chillax : onglet Découvertes (zones à gauche, cartes d'indices et coins de pêche à droite).

local _, ns = ...
local UI = ns.UI
local C, F, KIND = UI.C, UI.F, UI.KIND
local rgb, hex = UI.rgb, UI.hex
local isHere, sameZone, selection, choose, hasPlace = UI.isHere, UI.sameZone, UI.selection, UI.choose, UI.hasPlace
local left, right = UI.left, UI.right
local acquire, use, addSpace, addText, addCheck, putButton = UI.acquire, UI.use, UI.addSpace, UI.addText, UI.addCheck, UI.putButton
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section
local mapButton, placeRow, listRow = UI.mapButton, UI.placeRow, UI.listRow

local function zoneHasSpot(zone)
    for _, spot in ipairs(ns.plan.peche or {}) do
        if sameZone(spot.zone, zone) then return spot end
    end
end

local function renderSpot(spot, here)
    local cur = UI.cur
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
    local cur = UI.cur
    local id = "dec-" .. item.id
    local state = ns.ManualState(id)
    local isFound = state ~= nil and state.done
    local revealedTable = ns.Store.Revealed()
    local revealed = revealedTable[item.id] or isFound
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
            ns.Store.Revealed()[item.id] = true
            UI.render()
        end, x, actionsTop, { tooltip = { "Révéler", "Seulement si tu cales : le lieu exact s'affiche." } }) + 8
    end
    x = x + mapButton(item, item.titre or kind[1], x, actionsTop, revealed and "Carte" or "Voir sur la carte", function()
        ns.Store.Revealed()[item.id] = true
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
    eyebrow(ns.T("dec_contest_eyebrow"))
    heading(contest.titre)
    if contest.quand then addText(contest.quand, F.heading, C.gold, 0, 4) end
    if contest.lieu then addText(contest.lieu, F.body, C.ink, 0, 8) end
    if contest.detail then addText(contest.detail, F.body, C.muted, 0, 10) end
    if hasPlace(contest) then
        section(ns.T("dec_where"))
        placeRow(contest, contest.lieu)
    end
end

local function renderDecouvertes()
    local list = ns.plan.decouvertes or {}
    if #list == 0 then
        use(right)
        addText(ns.T("dec_empty"), F.body, C.muted)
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
    local ui = ns.Store.UI()
    addCheck("Masquer les trouvées", ui.hideFound and true or false, true, function(checked)
        ns.Store.UI().hideFound = checked
        UI.render()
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
    eyebrow(isHere(selected, here) and ns.T("dec_eyebrow_here") or ns.T("dec_eyebrow_zone"))
    heading(selected)
    addText(found .. " trouvée" .. (found > 1 and "s" or "") .. " sur " .. #items .. " · des indices, pas un itinéraire", F.small, C.muted, 0, 14)
    for _, spot in ipairs(ns.plan.peche or {}) do
        if sameZone(spot.zone, selected) then renderSpot(spot, here) end
    end
    local hidden = 0
    for _, item in ipairs(items) do
        local state = ns.ManualState("dec-" .. item.id)
        if ns.Store.UI().hideFound and state and state.done then
            hidden = hidden + 1
        else
            renderFind(item)
        end
    end
    if hidden > 0 then addText(hidden .. " trouvée(s) masquée(s).", F.small, C.muted, 0, 4) end

    -- Marchands à objets limités (#12) dans cette zone
    local zoneMapId
    for _, item in ipairs(items) do
        if item.map then zoneMapId = item.map break end
    end
    local vendors = (zoneMapId and ns.LimitedVendorsInZone) and ns.LimitedVendorsInZone(zoneMapId) or {}
    if #vendors > 0 then
        section(ns.T("dec_vendors_section"))
        for _, v in ipairs(vendors) do
            placeRow({
                nom = v.nom,
                zone = selected,
                map = v.map,
                x = v.x,
                y = v.y,
            }, v.kind == "potions" and "potions limitées" or "équipement limité")
        end
    end
end

UI.RegisterTab({
    key = "decouvertes",
    label = "Découvertes",
    order = 40,
    split = true,
    render = renderDecouvertes,
})
