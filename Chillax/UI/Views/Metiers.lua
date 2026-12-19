-- Chillax : onglet Métiers (bandeau des métiers, route du métier, détail de l'étape).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local ICON, OBJ_ICON, STEP_ICON, STEP_KIND, TIERS = UI.ICON, UI.OBJ_ICON, UI.STEP_ICON, UI.STEP_KIND, UI.TIERS
local rgb, hex, clamp, money = UI.rgb, UI.hex, UI.clamp, UI.money
local selection, choose = UI.selection, UI.choose
local bandCanvas, left, right = UI.bandCanvas, UI.left, UI.right
local acquire, use, addSpace, addText, putText, rect = UI.acquire, UI.use, UI.addSpace, UI.addText, UI.putText, UI.rect
local addCheck, putButton = UI.addCheck, UI.putButton
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section
local placeRow, pills, drawNodes = UI.placeRow, UI.pills, UI.drawNodes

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
    local cur = UI.cur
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
    local cur = UI.cur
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
    section(ns.T("metiers_farm_section"))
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
    local cur = UI.cur
    local item = items[index]
    if not item then
        heading(ns.T("metiers_all_done"))
        addText(ns.T("metiers_all_done_sub"), F.body, C.muted)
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
            putButton("Voir le sac", function() UI.goTab("sac") end, cur.width - 100, top, { width = 96 })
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
    local cur = UI.cur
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
    local ui = ns.Store.UI()
    ui.showDone = ui.showDone or {}
    local showDone = ui.showDone[objectif.id]
    if doneCount > 0 then
        local top = cur.y
        putText(hex(C.done) .. doneCount .. " étape" .. (doneCount > 1 and "s" or "") .. " derrière toi|r", F.small, C.ink, 0, top + 4, cur.width - 90)
        putButton(showDone and "masquer" or "afficher", function()
            local state = ns.Store.UI()
            state.showDone = state.showDone or {}
            state.showDone[objectif.id] = not showDone
            UI.render()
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

UI.RegisterTab({
    key = "metiers",
    label = "Métiers",
    order = 20,
    split = true,
    band = true,
    render = renderMetiers,
})
