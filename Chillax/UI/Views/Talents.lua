-- Chillax : onglet Talents. À gauche le plan (vision au 60, prochain point, étapes et leur pourquoi),
-- à droite l'arbre réel du client dessiné en trois arbres, en mode « maintenant » ou « vision 60 ».

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local hex, rgb = UI.hex, UI.rgb
local left, right = UI.left, UI.right
local acquire, use = UI.acquire, UI.use
local addSpace, addText, putText, rect, segment = UI.addSpace, UI.addText, UI.putText, UI.rect, UI.segment
local putButton = UI.putButton
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section

local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_Book_11"
local STATE_LOOK = {
    fait = { "fait", C.done },
    afaire = { "à prendre", C.ink },
    bloque = { "pas encore accessible", C.late },
    absent = { "introuvable dans ton arbre", C.alert },
}

-- Case de talent : icône, liseré d'état, rang en bas à droite, halo pour le prochain point.
UI.factories.talentnode = function(parent)
    local button = CreateFrame("Button", nil, parent)
    button.glow = button:CreateTexture(nil, "BACKGROUND", nil, -2)
    button.glow:SetPoint("TOPLEFT", -4, 4)
    button.glow:SetPoint("BOTTOMRIGHT", 4, -4)
    button.edge = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    button.edge:SetAllPoints()
    button.icon = button:CreateTexture(nil, "ARTWORK")
    button.icon:SetPoint("TOPLEFT", 2, -2)
    button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    button.rankBg = button:CreateTexture(nil, "OVERLAY", nil, 1)
    button.rankBg:SetPoint("BOTTOMRIGHT", 3, -3)
    button.rank = button:CreateFontString(nil, "OVERLAY")
    button.rank:SetFontObject(F.tiny)
    button.rank:SetPoint("CENTER", button.rankBg, "CENTER", 0, 0)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return button
end

local function planOf()
    return ns.TalentPlan and ns.TalentPlan() or nil
end

-- Étapes du plan qui concernent un nœud de l'arbre.
local function stepsOf(plan, node)
    local list = {}
    for _, item in ipairs(plan.steps) do
        if item.node == node then table.insert(list, item) end
    end
    return list
end

local function levelsText(step)
    if step.from and step.level and step.level > step.from then return "niv. " .. step.from .. "–" .. step.level end
    return "niv. " .. (step.level or step.from or "?")
end

local function showTooltip(owner, plan, node)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local shown = node.spell and GameTooltip.SetSpellByID and pcall(GameTooltip.SetSpellByID, GameTooltip, node.spell)
    if not shown then GameTooltip:AddLine(node.name, rgb(C.gold)) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Ton rang : " .. node.rank .. "/" .. node.max, rgb(C.ink))
    local target = plan.final[node.id] or 0
    if target > 0 then
        GameTooltip:AddLine("Plan Chillax : rang " .. target .. "/" .. node.max .. " au final", rgb(C.gold))
        for _, item in ipairs(stepsOf(plan, node)) do
            if item.step.why then
                GameTooltip:AddLine(levelsText(item.step) .. " : " .. item.step.why, C.muted[1], C.muted[2], C.muted[3], true)
            end
        end
    else
        GameTooltip:AddLine("Hors du plan Chillax", rgb(C.muted))
    end
    GameTooltip:AddLine("Clic : détail dans l'onglet", rgb(C.muted))
    GameTooltip:Show()
end

-- Couleur et rang affichés d'un nœud selon le mode.
local function nodeLook(plan, node, vision)
    local target = plan.final[node.id] or 0
    local isNext = plan.next and plan.next.node == node
    if vision then
        if target > 0 then return C.gold, target .. "/" .. node.max, false, 1 end
        return C.road, nil, true, 0.45
    end
    if isNext then return C.gold, node.rank .. "/" .. node.max, false, 1 end
    if node.rank > 0 and target == 0 then return C.late, node.rank .. "/" .. node.max, false, 1 end
    if target > 0 and node.rank >= target then return C.done, node.rank .. "/" .. node.max, false, 1 end
    if target > 0 then return C.azure, node.rank .. "/" .. target, node.rank == 0, node.rank > 0 and 1 or 0.8 end
    return C.road, nil, true, 0.45
end

local function drawTree(plan, vision, selected)
    local cur = UI.cur
    local tree = plan.tree
    local bandCount = #tree.bands
    local totalCols = 0
    for _, band in ipairs(tree.bands) do totalCols = totalCols + band.cols end
    local gap = 18
    local cell = math.floor((cur.width - gap * (bandCount - 1)) / math.max(totalCols, 1))
    cell = math.max(30, math.min(cell, 50))
    local size = cell - 10
    local top = cur.y
    local headerH = 34
    local height = headerH + tree.rows * cell + 6
    local x = 0
    local centers = {}
    for index, band in ipairs(tree.bands) do
        local width = band.cols * cell
        rect(x, top, width, height, C.card, nil, "BACKGROUND", -6)
        local label = ns.TalentBandLabel(plan.class, index) or ("Arbre " .. index)
        putText(label, F.heading, C.ink, x + 8, top + 6, width - 16)
        local finalPts = plan.bandFinal[index] or 0
        local sub = vision and (finalPts .. " pts au 60") or (band.spent .. " pts" .. (finalPts > 0 and (" · visé " .. finalPts) or ""))
        putText(sub, F.tiny, finalPts > 0 and C.gold or C.muted, x + 8, top + 21, width - 16)
        for _, node in ipairs(band.nodes) do
            centers[node.id] = { x + (node.col - 0.5) * cell, top + headerH + (node.row - 0.5) * cell }
        end
        x = x + width + gap
    end
    -- Flèches de prérequis sous les icônes.
    for _, node in ipairs(tree.nodes) do
        local to = centers[node.id]
        for _, parentID in ipairs(node.req) do
            local from = centers[parentID]
            if from and to then
                local lit = (vision and (plan.final[node.id] or 0) > 0) or (not vision and node.rank > 0)
                segment(from[1], from[2] + size / 2, to[1], to[2] - size / 2, 2, lit and C.gold or C.muted, lit and 0.7 or 0.35, "BORDER")
            end
        end
    end
    for _, node in ipairs(tree.nodes) do
        local center = centers[node.id]
        local button = acquire("talentnode")
        if button and center then
            local color, rankText, dim, alpha = nodeLook(plan, node, vision)
            local isNext = not vision and plan.next and plan.next.node == node
            button:SetSize(size, size)
            button:SetPoint("CENTER", cur.content, "TOPLEFT", center[1], -center[2])
            button.icon:SetTexture(node.icon or FALLBACK_ICON)
            button.icon:SetDesaturated(dim and true or false)
            button.icon:SetAlpha(alpha)
            local edgeColor = (selected == node.id) and C.ink or color
            button.edge:SetColorTexture(edgeColor[1], edgeColor[2], edgeColor[3], 1)
            button.glow:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 0.35)
            button.glow:SetShown(isNext and true or false)
            button.rankBg:SetShown(rankText ~= nil)
            button.rank:SetShown(rankText ~= nil)
            if rankText then
                button.rank:SetText(rankText)
                button.rank:SetTextColor(rgb(color))
                button.rankBg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 0.92)
                button.rankBg:SetSize((button.rank:GetStringWidth() or 18) + 6, 13)
            end
            button:SetScript("OnEnter", function(self) showTooltip(self, plan, node) end)
            button:SetScript("OnClick", function() UI.choose("talent", node.id) end)
        end
    end
    cur.y = top + height + 10
end

local function renderSelected(plan, node)
    local top = beginCard()
    local target = plan.final[node.id] or 0
    addText(node.name, F.heading, C.ink, 16, 3)
    local band = ns.TalentBandLabel(plan.class, node.band) or ""
    addText(band .. " · ton rang " .. node.rank .. "/" .. node.max .. (target > 0 and (" · visé " .. target .. "/" .. node.max) or " · hors plan"),
        F.small, target > 0 and C.gold or C.muted, 16, 6)
    local steps = stepsOf(plan, node)
    for _, item in ipairs(steps) do
        addText(levelsText(item.step) .. " · rang " .. item.step.rank .. (item.step.why and (" : " .. item.step.why) or ""),
            F.body, C.ink, 16, 4, UI.cur.width - 32)
    end
    if #steps == 0 then
        addText(node.rank > 0 and "Points hors du plan : ils ne gênent pas, le plan continue avec les autres talents."
            or "Le plan ne prend pas ce talent.", F.body, C.muted, 16, 4, UI.cur.width - 32)
    end
    if #node.req > 0 then
        local names = {}
        for _, parentID in ipairs(node.req) do
            local parent = plan.tree.byID[parentID]
            if parent then table.insert(names, parent.name) end
        end
        addText("Demande : " .. table.concat(names, ", "), F.small, C.muted, 16, 4)
    end
    endCard(top, target > 0 and C.gold or C.muted)
end

-- Ligne d'étape : niveaux, talent et rang visé, pourquoi ; clic = le montrer dans l'arbre.
local function stepRow(plan, item)
    local cur = UI.cur
    local top = cur.y
    local isNext = plan.next == item
    local look = STATE_LOOK[item.state or "afaire"] or STATE_LOOK.afaire
    local nameColor = isNext and C.gold or (item.state == "fait" and C.muted) or (item.state == "absent" and C.alert) or C.ink
    local width = cur.width - 24
    local key = item.step.key and "★ " or ""
    local title = putText(key .. (item.name or "?") .. "  " .. hex(C.muted) .. "rang " .. item.step.rank .. "|r", F.heading, nameColor, 12, top + 6, width - 64)
    putText(levelsText(item.step), F.tiny, isNext and C.gold or C.muted, cur.width - 70, top + 8, 62, "RIGHT")
    local height = 10 + title:GetStringHeight()
    local sub = isNext and "prochain point" or (item.state ~= "afaire" and look[1]) or nil
    local why = item.step.why
    local line = (sub and (sub .. (why and " · " or "")) or "") .. (why or "")
    if line ~= "" then
        local subColor = C.muted
        if isNext then subColor = C.gold elseif item.state == "bloque" or item.state == "absent" then subColor = look[2] end
        local subText = putText(line, F.small, subColor, 12, top + 8 + title:GetStringHeight(), width)
        height = height + subText:GetStringHeight() + 2
    end
    if isNext then
        rect(0, top, cur.width, height + 4, C.select, nil, "BACKGROUND", -6)
        rect(0, top, 2, height + 4, C.gold, 0.9, "BORDER")
    end
    if item.node then
        local hit = acquire("hit")
        hit:SetPoint("TOPLEFT", cur.content, "TOPLEFT", 0, -top)
        hit:SetSize(cur.width, height + 4)
        hit:SetScript("OnClick", function() UI.choose("talent", item.node.id) end)
        hit:SetScript("OnEnter", nil)
    end
    cur.y = top + height + 7
end

local function distributionText(plan, values)
    local parts = {}
    for index = 1, (plan.tree and #plan.tree.bands or 3) do
        table.insert(parts, (ns.TalentBandLabel(plan.class, index) or ("Arbre " .. index)) .. " " .. (values[index] or 0))
    end
    return table.concat(parts, " · ")
end

local function renderLeft(plan)
    local build = plan.build
    eyebrow("TALENTS · " .. (plan.specLabel ~= "" and ("SPÉ " .. plan.specLabel:upper()) or "SANS SPÉ"))
    heading(build and build.title or "Pas de plan")
    if build and build.summary then addText(build.summary, F.body, C.muted, 0, 10) end

    -- Choix de la spé : seulement celles qui ont un plan.
    local specs = ns.TalentBuildSpecs and ns.TalentBuildSpecs(plan.class) or {}
    if #specs > 1 or (#specs > 0 and not build) then
        local x, top = 0, UI.cur.y
        for _, spec in ipairs(specs) do
            local label = ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[spec] or spec
            x = x + putButton(label, function()
                if ns.SetGearSpec then ns.SetGearSpec(spec) end
                UI.choose("talent", nil)
            end, x, top, { active = spec == plan.spec, color = spec == plan.spec and C.gold or C.muted }) + 6
        end
        UI.cur.y = top + 28
        addText("La spé choisie règle aussi les conseils d'équipement.", F.tiny, C.muted, 0, 8)
    end

    local tree = plan.tree
    if tree then
        local earned = math.max(0, plan.level - 9)
        local free = ns.UnspentTalentPoints(plan.level)
        local top = beginCard()
        addText("Niveau " .. plan.level .. " · " .. tree.spent .. " points placés" .. (free > 0 and (" · " .. hex(C.gold) .. free .. " à dépenser|r") or ""),
            F.heading, C.ink, 16, 4)
        local spent = {}
        for index, band in ipairs(tree.bands) do spent[index] = band.spent end
        addText("Maintenant : " .. distributionText(plan, spent), F.small, C.muted, 16, 3)
        if build then addText("Vision au 60 : " .. distributionText(plan, plan.bandFinal), F.small, C.gold, 16, 3) end
        if earned ~= tree.spent + free then
            addText("Points gagnés estimés : " .. earned .. " (un par niveau dès 10).", F.tiny, C.muted, 16, 3)
        end
        endCard(top, C.gold)
    end

    if plan.next then
        local item = plan.next
        local top = beginCard()
        addText(item.state == "bloque" and "PROCHAIN TALENT DU PLAN (PAS ENCORE ACCESSIBLE)" or "PROCHAIN POINT", F.small,
            item.state == "bloque" and C.late or C.gold, 16, 3)
        local rank = item.node and ((item.node.rank + 1) .. "/" .. item.node.max) or tostring(item.nextRank or item.step.rank)
        addText((item.name or "?") .. "  " .. hex(C.gold) .. "rang " .. rank .. "|r", F.heading, C.ink, 16, 3)
        if item.step.why then addText(item.step.why, F.body, C.muted, 16, 3, UI.cur.width - 32) end
        endCard(top, item.state == "bloque" and C.late or C.gold)
    end

    if #plan.offPlan > 0 then
        local names, total = {}, 0
        for _, entry in ipairs(plan.offPlan) do
            total = total + entry.extra
            table.insert(names, entry.node.name .. " " .. entry.extra)
        end
        addText(hex(C.late) .. total .. " point(s) hors plan|r : " .. table.concat(names, ", ")
            .. ". Le plan continue avec le reste ; un maître de classe peut tout remettre à zéro.", F.small, C.muted, 0, 8)
    end
    if plan.missing > 0 then
        addText(hex(C.alert) .. plan.missing .. " étape(s) introuvable(s) dans ton arbre|r : le plan vient d'une autre version des talents. /chill talent debug pour le détail.",
            F.small, C.muted, 0, 8)
    end

    if build then
        section("ORDRE DES POINTS · " .. #plan.steps .. " étapes · clic : voir dans l'arbre")
        for _, item in ipairs(plan.steps) do stepRow(plan, item) end
        if build.sources then addText("Sources : " .. build.sources, F.tiny, C.muted, 0, 6) end
    else
        addText("Aucun plan de talents pour cette classe et cette spé.", F.body, C.muted, 0, 8)
    end
end

local function renderRight(plan)
    local sel = ns.Store.UI().sel or {}
    local vision = sel.talentVue == "vision"
    eyebrow(vision and "VISION AU NIVEAU 60" or "TON ARBRE MAINTENANT")
    local top = UI.cur.y
    local x = putButton("Maintenant", function() UI.choose("talentVue", "maintenant") end, 0, top,
        { active = not vision, color = vision and C.muted or C.gold }) + 6
    putButton("Vision 60", function() UI.choose("talentVue", "vision") end, x, top,
        { active = vision, color = vision and C.gold or C.muted })
    UI.cur.y = top + 30
    local tree, reason = plan.tree, nil
    if not tree then
        tree, reason = ns.TalentTree()
        addText("Arbre de talents illisible sur ce client (" .. tostring(reason or "?") .. ").", F.heading, C.late, 0, 6)
        addText("Tape /chill talent debug et envoie le résultat : le plan reste lisible à gauche.", F.body, C.muted, 0, 8)
        return
    end
    drawTree(plan, vision, sel.talent)
    local legend = vision
        and (hex(C.gold) .. "■|r dans le plan au 60   " .. hex(C.muted) .. "■|r pas pris")
        or (hex(C.gold) .. "■|r prochain point   " .. hex(C.done) .. "■|r fini   " .. hex(C.azure) .. "■|r prévu   "
            .. hex(C.late) .. "■|r hors plan   " .. hex(C.muted) .. "■|r pas pris")
    addText(legend, F.small, C.ink, 0, 10)
    local selected = sel.talent and tree.byID[sel.talent] or (plan.next and plan.next.node)
    if selected then renderSelected(plan, selected) end
end

local function renderTalents()
    local plan = planOf()
    use(left)
    if not plan then
        addText("Talents indisponibles.", F.body, C.muted, 0, 8)
        return
    end
    renderLeft(plan)
    use(right)
    renderRight(plan)
end

ns.Listen("TALENTS_CHANGED", function()
    if UI.panel and UI.panel:IsShown() and ns.Store.DB() and ns.Store.UI().tab == "talents" then UI.render() end
end)

UI.RegisterTab({
    key = "talents",
    label = "Talents",
    order = 45,
    split = true,
    render = renderTalents,
})
