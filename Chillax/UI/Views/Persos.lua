-- Chillax : onglet Persos (un profil par personnage, où en est chacun).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local hex, money, plural = UI.hex, UI.money, UI.plural
local right = UI.right
local use, addText, putButton = UI.use, UI.addText, UI.putButton
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading = UI.eyebrow, UI.heading

local CLASS_FR = {
    PALADIN = "Paladin", PRIEST = "Prêtre", WARRIOR = "Guerrier", MAGE = "Mage", ROGUE = "Voleur",
    HUNTER = "Chasseur", WARLOCK = "Démoniste", DRUID = "Druide", SHAMAN = "Chaman",
}

local function classColor(class)
    local color = RAID_CLASS_COLORS and class and RAID_CLASS_COLORS[class]
    if color then return { color.r, color.g, color.b } end
    return C.ink
end

local function seenAgo(at)
    if not at or at == 0 then return "pas encore vu" end
    local seconds = time() - at
    if seconds < 120 then return "à l'instant" end
    return "vu il y a " .. ns.Duration(seconds)
end

local function renderPersos()
    use(right)
    local cur = UI.cur
    eyebrow(ns.T("persos_eyebrow"))
    heading(ns.T("persos_heading"))
    addText(ns.T("persos_intro"), F.body, C.muted, 0, 12)
    local current = ns.CharacterKey()
    local chars = ns.Store.Chars()
    local keys = {}
    for key, char in pairs(chars) do
        if type(char) == "table" then table.insert(keys, key) end
    end
    if not chars[current] then table.insert(keys, current) end
    table.sort(keys, function(a, b)
        if (a == current) ~= (b == current) then return a == current end
        local ca, cb = chars[a] or {}, chars[b] or {}
        if (ca.level or 0) ~= (cb.level or 0) then return (ca.level or 0) > (cb.level or 0) end
        return a < b
    end)
    local width = cur.width - 32
    for _, key in ipairs(keys) do
        local isMe = key == current
        local char = chars[key] or {}
        local who = isMe and ns.Me() or ns.Other(key)
        local live = isMe and ns.ReadLive() or char
        local top = beginCard()
        local name = char.name or (who and who.name) or key:match("^(.-)%-") or key
        local class = who and who.class or char.class
        local classLabel = class and ns.L and ns.L["class_" .. class] or CLASS_FR[class] or class or "?"
        addText(name .. hex(C.muted) .. "  ·  " .. classLabel .. " niveau "
            .. tostring(who and who.level or char.level or "?") .. "|r", F.heading, classColor(class), 16, 3, width)
        local parts = {}
        if live.xpMax and live.xpMax > 0 and (who and who.level or 0) < 60 then
            table.insert(parts, math.floor((live.xp or 0) / live.xpMax * 100) .. " % du niveau suivant")
        end
        if live.money then table.insert(parts, money(live.money)) end
        local zone = isMe and ns.Zone() or char.zone
        if zone then table.insert(parts, zone) end
        table.insert(parts, isMe and ns.T("persos_online") or seenAgo(char.updatedAt))
        addText(table.concat(parts, "  ·  "), F.small, C.muted, 16, 4, width)
        if who and who.profil == "mule" then
            addText(ns.T("persos_mule_desc"), F.small, C.ink, 16, 4, width)
        elseif who then
            local phase, step = ns.NextStep(who)
            if phase then
                local fit, gap = ns.PhaseFit(phase, who.level)
                local late = fit == "tot" and (hex(C.late) .. "  ·  il manque " .. plural(gap, "niveau", "niveaux") .. "|r") or ""
                addText(hex(C.gold) .. "Étape : |r" .. phase.title .. hex(C.muted) .. "  ·  " .. step.label .. "|r" .. late,
                    F.small, C.ink, 16, 4, width)
            else
                addText(ns.T("persos_done"), F.small, C.done, 16, 4, width)
            end
        end
        local fast = who and who.profil ~= "mule" and #(ns.plan.rapide or {}) > 0
        if fast and ns.FastActive(who) then
            local target = ns.FastSettings(who).cible
            addText(hex(C.gold) .. "Ultra fast|r" .. hex(C.muted) .. "  ·  " .. (target and ("jusqu'au niveau " .. target) or "jusqu'à 60") .. "|r",
                F.small, C.ink, 16, 4, width)
        end
        local other = (who and who.profil == "mule") and "route" or "mule"
        local buttonTop = cur.y + 2
        local x = 16 + putButton(other == "mule" and ns.T("persos_to_mule") or ns.T("persos_to_route"), function() ns.SetProfil(other, key) end, 16, buttonTop) + 8
        if fast then
            local on = ns.FastSettings(who).on
            putButton(on and ns.T("persos_fast_stop") or ns.T("persos_fast_start"), function() ns.SetFast(not on, key) end, x, buttonTop,
                { tooltip = { "Ultra fast", "La route rapide pour ce perso : les zones qui paient le plus d'XP, sans détour." } })
        end
        cur.y = cur.y + 30
        endCard(top, isMe and C.gold or C.hairline)
    end

    -- Section Packs de données actifs (intégré + LoadOnDemand externes).
    if ns.Packs then
        local packs = ns.Packs()
        cur.y = cur.y + 8
        eyebrow("Données modulaires")
        heading("Packs actifs (" .. #packs .. ")")
        for _, m in ipairs(packs) do
            local top = beginCard()
            local badge = m.builtin and (hex(C.gold) .. "intégré|r") or (hex(C.done) .. "LoadOnDemand|r")
            addText((m.name or m.id) .. hex(C.muted) .. "  ·  v" .. tostring(m.version or "?") .. "  ·  |r" .. badge,
                F.body, C.ink, 16, 3, width)
            local clsCount = type(m.classes) == "table" and #m.classes or 0
            local info = "ID : " .. tostring(m.id) .. "  ·  Faction : " .. tostring(m.faction or "Neutral")
                .. (clsCount > 0 and ("  ·  " .. clsCount .. " classe" .. (clsCount > 1 and "s" or "")) or "")
            addText(info, F.small, C.muted, 16, 2, width)
            endCard(top, m.builtin and C.hairline or C.done)
        end
    end
end

UI.RegisterTab({
    key = "persos",
    label = "Persos",
    order = 80,
    split = false,
    render = renderPersos,
})
