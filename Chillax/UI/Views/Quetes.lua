-- Chillax : onglet Quêtes (journal ou quêtes autour de toi, par zone).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local hex, difficultyColor, isHere = UI.hex, UI.difficultyColor, UI.isHere
local selection, choose = UI.selection, UI.choose
local left, right = UI.left, UI.right
local use, addSpace, addText, putText, putButton = UI.use, UI.addSpace, UI.addText, UI.putText, UI.putButton
local eyebrow, heading = UI.eyebrow, UI.heading
local mapButton, listRow = UI.mapButton, UI.listRow

local function questRow(quest, isLog)
    local cur = UI.cur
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
    local ui = ns.Store.UI()
    local mode = ui.questMode or "journal"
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
    x = x + putButton("Journal  " .. #log, function()
        ns.Store.UI().questMode = "journal"
        UI.render()
    end, x, 0, { active = mode == "journal", color = mode == "journal" and C.gold or C.muted, height = 24 }) + 6
    putButton("Autour de toi  " .. #around, function()
        ns.Store.UI().questMode = "autour"
        UI.render()
    end, x, 0, { active = mode == "autour", color = mode == "autour" and C.gold or C.muted, height = 24 })
    UI.cur.y = 36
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

UI.RegisterTab({
    key = "quetes",
    label = "Quêtes",
    order = 60,
    split = true,
    render = renderQuetes,
})
