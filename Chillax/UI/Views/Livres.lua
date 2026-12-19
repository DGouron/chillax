-- Chillax : onglet Livres (paliers à gauche, livres à rendre, récompenses et tableau des livres à droite).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local ICON, MAP_ICON = UI.ICON, UI.MAP_ICON
local plural, choose, hasTomTom = UI.plural, UI.choose, UI.hasTomTom
local left, right = UI.left, UI.right
local acquire, use, scrollTo = UI.acquire, UI.use, UI.scrollTo
local addSpace, addText, putText, rect, disc = UI.addSpace, UI.addText, UI.putText, UI.rect, UI.disc
local addCheck, putButton = UI.addCheck, UI.putButton
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section
local openMap, mapButton, placeRow, listRow, drawNodes = UI.openMap, UI.mapButton, UI.placeRow, UI.listRow, UI.drawNodes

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
    local cur = UI.cur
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
    local cur = UI.cur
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
    local cur = UI.cur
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
        local ui = ns.Store.UI()
        ui.sel = ui.sel or {}
        ui.sel.livre = nil
        UI.render()
    end, x, actionsTop)
    cur.y = actionsTop + 28
    endCard(top, label[2])
end

-- Tableau : état, livre, où, XP ; survol = l'infobulle du livre, clic = son détail en haut.
local function renderLivresTable(list, bilan, here, selected)
    local cur = UI.cur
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
            local ui = ns.Store.UI()
            ui.sel = ui.sel or {}
            ui.sel.livre = book.quete
            scrollTo(right, 0)
            UI.render()
        end)
        if place and etat ~= "rendu" then
            putButton("", function() openMap(place, book.nom) end, w - 26, rowTop + (height - 22) / 2,
                { icon = MAP_ICON, width = 24, tooltip = { "Voir sur la carte", "Épingle sur ta carte" .. (hasTomTom() and " et flèche TomTom." or ".") } })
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
    local ui = ns.Store.UI()
    ui.sel = ui.sel or {}
    local sel = ui.sel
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
                UI.render()
            end,
        })
    end
    addSpace(12)
    local lib = (ns.MapPins and ns.MapPins.GetLib and ns.MapPins.GetLib()) or (ns.LivresPinsLib and ns.LivresPinsLib())
    addCheck("Repères sur la minicarte", lib ~= nil and reglages.pins ~= false, lib ~= nil, function(checked)
        reglages.pins = checked
        ns.Safe("repères livres", ns.LivresPins)
        UI.render()
    end, C.muted, 0)
    if not lib then addText("Il faut Questie ou TomTom (HereBeDragons) pour les repères.", F.small, C.muted, 0, 6) end
    addCheck("Annonce en entrant dans une zone", reglages.annonce ~= false, true, function(checked)
        reglages.annonce = checked
        UI.render()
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

UI.RegisterTab({
    key = "livres",
    label = "Livres",
    order = 50,
    split = true,
    render = renderLivres,
})
