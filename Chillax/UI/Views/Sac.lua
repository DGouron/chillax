-- Chillax : onglet Sac (forge, vente à l'HV / marchand, caisses à livrer).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local ICON = UI.ICON
local hex, clamp, money = UI.hex, UI.clamp, UI.money
local left, right = UI.left, UI.right
local acquire, use, addSpace, addText, putText, rect = UI.acquire, UI.use, UI.addSpace, UI.addText, UI.putText, UI.rect
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section
local placeRow = UI.placeRow

local MARCY = { nom = "Marcy (Trois-Chemins)", zone = "Les Carmines", map = 1433, x = 9.7, y = 70.9, npc = 256390 }

local function qualityColor(quality)
    local color = ITEM_QUALITY_COLORS and quality and ITEM_QUALITY_COLORS[quality]
    if color then return { color.r, color.g, color.b } end
    return C.ink
end

local function itemIcon(texture, x, top, size)
    local cur = UI.cur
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
    local cur = UI.cur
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
    local cur = UI.cur
    local top = cur.y
    putText(label, F.body, C.muted, 0, top, cur.width - 100)
    putText(value, F.body, color or C.ink, cur.width - 100, top, 100, "RIGHT")
    cur.y = top + 20
end

local function renderSac()
    local sorted = ns.Safe("sacs", ns.SortBags)
    if not sorted then
        use(right)
        addText(ns.T("bags_read_error"), F.body, C.alert)
        return
    end
    local groups, totals = sorted.groups, sorted.totals

    use(left)
    local cur = UI.cur
    eyebrow(ns.T("bags_slots_eyebrow", sorted.used, sorted.total))
    local top = cur.y + 4
    local ratio = sorted.total > 0 and sorted.used / sorted.total or 0
    rect(0, top, cur.width, 5, C.road, 1, "BORDER")
    rect(0, top, math.max(1, cur.width * clamp(ratio, 0, 1)), 5, ratio >= 0.9 and C.late or C.gold, 1, "ARTWORK")
    cur.y = top + 18
    heading(ns.T("bags_to_sell", money(totals.hv + totals.marchand)), C.gold)
    sacSummaryLine(ns.T("bags_group_hv"), money(totals.hv))
    sacSummaryLine(ns.T("bags_group_marchand"), money(totals.marchand))
    sacSummaryLine(ns.T("bags_group_garder"), #groups.garder .. " objet" .. (#groups.garder > 1 and "s" or ""), C.done)
    if #groups.desenchanter > 0 then sacSummaryLine(ns.T("bags_group_desenchanter"), tostring(#groups.desenchanter), C.azure) end
    if #groups.caisse > 0 then sacSummaryLine(ns.T("bags_group_caisse"), tostring(#groups.caisse), C.gold) end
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
                    section(ns.T("bags_where_sell"))
                    for _, place in ipairs(palier.ou) do placeRow(place, ns.T("bags_group_hv")) end
                    break
                end
            end
        end
    end

    use(right)
    cur = UI.cur
    if #groups.caisse > 0 then
        section(ns.T("bags_crates_section"))
        local cardTop = beginCard()
        for _, row in ipairs(groups.caisse) do itemRow(row) end
        addText("Remplis-la avec ce qu'elle réclame, puis livre-la à Marcy aux Trois-Chemins : de la Faveur marchande pour les plans de Stondry.",
            F.small, C.ink, 16, 6, cur.width - 32)
        endCard(cardTop, C.gold)
        placeRow(MARCY)
    end

    if #groups.desenchanter > 0 then
        section(ns.T("bags_group_desenchanter"))
        for _, row in ipairs(groups.desenchanter) do
            itemRow(row, nil, row.entry.itemLevel and ("niveau d'objet " .. row.entry.itemLevel) or nil,
                "Poussières et essences pour ta route d'enchantement : mieux que la vente.")
        end
    end

    section(ns.T("bags_ah_section", money(totals.hv)))
    if #groups.hv == 0 then addText(ns.T("bags_ah_empty"), F.small, C.muted, 0, 6) end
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

    section(ns.T("bags_vendor_section", money(totals.marchand)))
    if #groups.marchand == 0 then addText(ns.T("bags_vendor_empty"), F.small, C.muted, 0, 6) end
    for _, row in ipairs(groups.marchand) do
        itemRow(row, money(row.value), row.entry.quality ~= 0 and "lié : seulement au marchand" or nil)
    end

    section(ns.T("bags_prof_section"))
    if #groups.garder == 0 then addText(ns.T("bags_prof_empty"), F.small, C.muted, 0, 6) end
    for _, row in ipairs(groups.garder) do
        local info = ns.ProfessionNeed and ns.ProfessionNeed(row.entry.id)
        local note
        if info and info.main then
            local tag = info.state == "ready" and "prêt !" or (info.state == "now" and "en cours" or "plus tard")
            local bankPart = (info.haveBank and info.haveBank > 0) and (", " .. info.haveBank .. " en banque") or ""
            note = info.main.skill .. " (" .. tag .. ")" .. bankPart
        else
            note = row.need and ("tes recettes en réclament encore " .. row.need) or "minerai, barre ou pierre : la forge"
        end
        itemRow(row, row.need and (row.count .. " / " .. row.need) or nil, note, "Ne le vends pas : tes métiers en ont besoin.")
    end
end

UI.RegisterTab({
    key = "sac",
    label = "Sac",
    order = 30,
    split = true,
    render = renderSac,
})
