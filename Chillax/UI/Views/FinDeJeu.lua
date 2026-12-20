-- Chillax : onglet Fin de jeu (#2) — T0.5 Soulforge (Paladin) et accès/clés Forever.

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local selection, choose = UI.selection, UI.choose
local left, right = UI.left, UI.right
local use, addSpace, addText, addCheck, putText, rect = UI.use, UI.addSpace, UI.addText, UI.addCheck, UI.putText, UI.rect
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section
local listRow = UI.listRow

local function kindLabel(kind)
    if kind == "t05" then return ns.T("eg_kind_t05") end
    if kind == "acces" then return ns.T("eg_kind_acces") end
    if kind == "cle" then return ns.T("eg_kind_cle") end
    return kind
end

local function renderEndgame()
    local me = ns.Me and ns.Me() or {}
    local chains = ns.EndgameChains and ns.EndgameChains(me) or {}
    if #chains == 0 then
        use(right)
        addText(ns.T("endgame_empty"), F.body, C.muted, 0, 8)
        return
    end

    local selectedId = selection("endgame")
    local selected
    for _, ch in ipairs(chains) do
        if ch.id == selectedId then selected = ch break end
    end
    if not selected then selected = chains[1] end

    use(left)
    local cur = UI.cur
    eyebrow(ns.T("endgame_eyebrow"))
    local currentGroup
    for _, ch in ipairs(chains) do
        if ch.kind ~= currentGroup then
            currentGroup = ch.kind
            addSpace(6)
            putText(string.upper(kindLabel(ch.kind)), F.tiny, C.gold, 0, cur.y, cur.width)
            cur.y = cur.y + 16
        end
        local st = ns.EndgameChainStatus(ch, me)
        local active = ch.id == selected.id
        local chId = ch.id
        listRow({
            title = ch.title,
            count = st.done .. "/" .. st.total,
            countColor = st.allDone and C.done or C.muted,
            dot = not st.allDone and st.done > 0,
            selected = active,
            onClick = function() choose("endgame", chId) end,
        })
    end

    use(right)
    cur = UI.cur
    local status = ns.EndgameChainStatus(selected, me)
    eyebrow(kindLabel(selected.kind))
    heading(selected.title, status.allDone and C.done or C.ink)
    local top = cur.y + 2
    local ratio = status.total > 0 and status.done / status.total or 0
    rect(0, top, cur.width, 5, C.road, 1, "BORDER")
    rect(0, top, math.max(1, cur.width * ratio), 5, status.allDone and C.done or C.gold, 1, "ARTWORK")
    cur.y = top + 14
    addText(ns.T("eg_progress", status.done, status.total, status.allDone and ns.T("eg_done_suffix") or ""),
        F.small, status.allDone and C.done or C.muted, 0, 10)

    section(ns.T("section_steps"))
    local cardTop = beginCard()
    for _, entry in ipairs(status.steps) do
        local step, st = entry.step, entry.status
        local note
        if st.auto then
            note = ns.T("route_auto_done")
        elseif st.inLog then
            note = ns.T("route_in_log")
        elseif step.items and #step.items > 0 then
            local parts = {}
            for _, it in ipairs(step.items) do
                table.insert(parts, it.nom .. (it.qte > 1 and (" ×" .. it.qte) or ""))
            end
            note = table.concat(parts, ", ")
        end
        local stepKey = st.id
        local label = step.label .. (note and ("  (" .. note .. ")") or "")
        addCheck(label, st.done, not st.auto, function(checked)
            if ns.SetManualState then
                ns.SetManualState(stepKey, checked)
            elseif ns.Store and ns.Store.Perso then
                local etapes = ns.Store.Perso().etapes or {}
                ns.Store.Perso().etapes = etapes
                etapes[stepKey] = { done = checked, at = time and time() or 0 }
                ns.Fire("STATE_CHANGED")
            end
            UI.render()
        end, st.done and C.done or C.ink, 14)
    end
    endCard(cardTop, status.allDone and C.done or C.hairline)
end

UI.RegisterTab({
    key = "endgame",
    label = "Fin de jeu",
    order = 35,
    split = true,
    render = renderEndgame,
})
