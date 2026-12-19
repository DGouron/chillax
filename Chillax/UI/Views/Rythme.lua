-- Chillax : onglet Rythme (tuiles de progression et temps niveau par niveau).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local right = UI.right
local use, addSpace, addText, putText, rect = UI.use, UI.addSpace, UI.addText, UI.putText, UI.rect

local function tiles(list)
    local cur = UI.cur
    local gap = 12
    local columns = cur.width >= 760 and 4 or 2
    local width = (cur.width - gap * (columns - 1)) / columns
    for index, item in ipairs(list) do
        local col = (index - 1) % columns
        local row = math.floor((index - 1) / columns)
        local x, top = col * (width + gap), cur.y + row * 84
        rect(x, top, width, 72, C.card)
        putText(item[1], F.small, C.muted, x + 14, top + 11, width - 28)
        putText(item[2], F.title, C.ink, x + 14, top + 27, width - 28)
        if item[3] then putText(item[3], F.small, C.muted, x + 14, top + 52, width - 28) end
    end
    cur.y = cur.y + math.ceil(#list / columns) * 84 + 8
end

-- Temps de jeu par niveau (journal Chillax), sinon temps réel entre deux niveaux (journal Questie).
local function levelRows()
    local rows = {}
    local journal = ns.Store.Journal(ns.CharacterKey())
    if #journal > 1 then
        for index = 2, #journal do
            table.insert(rows, { level = journal[index].level, seconds = journal[index].played - journal[index - 1].played })
        end
        return rows, "Temps de jeu pour atteindre chaque niveau."
    end
    local journey = ns.Questie and ns.Questie.Journey and ns.Questie.Journey()
    local levels = {}
    for _, event in ipairs(journey or {}) do
        if event.Event == "Level" and event.NewLevel and event.Timestamp then
            table.insert(levels, event)
        end
    end
    for index = 2, #levels do
        table.insert(rows, { level = levels[index].NewLevel, seconds = levels[index].Timestamp - levels[index - 1].Timestamp })
    end
    return rows, "Temps réel entre deux niveaux, hors ligne compris (journal de Questie)."
end

local function renderStats()
    use(right)
    local cur = UI.cur
    local level = UnitLevel("player")
    local xp, xpMax = UnitXP("player"), UnitXPMax("player")
    local list = { { "Niveau", tostring(level), math.floor(xp / math.max(xpMax, 1) * 100) .. " % vers le suivant" } }
    local rested = ns.Safe("repos", GetXPExhaustion)
    if rested and rested > 0 then
        table.insert(list, { "Reposé", math.floor(rested / math.max(xpMax, 1) * 100) .. " %", "d'un niveau en bonus" })
    end
    local pace = ns.Pace()
    if pace then
        table.insert(list, { "Temps de jeu", ns.Duration(pace.total), "dont " .. ns.Duration(pace.levelPlayed) .. " sur ce niveau" })
        if pace.perHour then
            table.insert(list, { "Rythme", math.floor(pace.perHour) .. " XP/h", "niveau suivant dans " .. ns.Duration(pace.eta) })
        end
    end
    tiles(list)
    if not pace then
        addText("Le temps de jeu arrive quelques secondes après la connexion.", F.small, C.muted, 0, 10)
    end

    local rows, source = levelRows()
    if #rows > 0 then
        addSpace(10)
        addText("Niveau par niveau", F.heading, C.ink, 0, 3)
        addText(source, F.small, C.muted, 0, 14)
        local longest = 1
        for _, row in ipairs(rows) do longest = math.max(longest, row.seconds) end
        local barX, barW = 60, cur.width - 60 - 96
        for index = #rows, 1, -1 do
            local row = rows[index]
            putText("niv. " .. row.level, F.small, row.level == level and C.gold or C.muted, 0, cur.y, 56)
            rect(barX, cur.y + 4, barW, 8, C.road, 1, "BORDER")
            rect(barX, cur.y + 4, math.max(barW * row.seconds / longest, 3), 8, C.gold, 1, "ARTWORK")
            putText(ns.Duration(row.seconds), F.small, C.ink, cur.width - 90, cur.y, 90, "RIGHT")
            cur.y = cur.y + 20
        end
    end
end

UI.RegisterTab({
    key = "stats",
    label = "Rythme",
    order = 70,
    split = false,
    render = renderStats,
})
