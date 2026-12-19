-- Quêtes chronométrées. Questie montre le chrono dans son suivi (il cache le cadre de Blizzard), et
-- l'Ultra fast cache ce suivi : le chrono n'était plus visible nulle part. Ce module prévient, quel que
-- soit le mode : à l'acceptation (durée, à qui rendre), aux rappels, à l'échec. Il retient aussi la
-- durée de chaque chrono rencontré, pour le dire dès la fenêtre du donneur la fois suivante (rerolls).
-- Le cadre de guidage (Guide.lua) affiche le décompte et fait passer la quête avant tout le reste.

local _, ns = ...

-- alertes  : secondes restantes où l'on prévient (écran + son), une fois chacune ;
-- urgent   : sous ce seuil, le décompte passe au rouge ;
-- appris   : délai (s) après une acceptation où un nouveau chrono donne sa durée complète.
-- Estimer si un détour tient (Guide.lua, ns.ChronoDetour) :
-- vitesse  : mètres (yards) par seconde quand le jeu ne donne pas ta vitesse (7 = à pied) ;
-- parler   : secondes pour prendre ou rendre chez un PNJ ;
-- unite    : secondes par monstre à tuer ou objet à ramasser qui reste (« Loup tué : 3/8 » → 5 × unite) ;
-- objectif : secondes pour un objectif sans compte (explorer, utiliser un objet) ;
-- securite : on compte large (chemin pas droit, monstres sur la route) : estimation × securite + reserve ;
-- reserve  : secondes gardées de côté quoi qu'il arrive.
ns.CHRONO = {
    alertes = { 300, 120, 60, 30 }, urgent = 120, appris = 5,
    vitesse = 7, parler = 10, unite = 25, objectif = 60, securite = 1.3, reserve = 30,
}

ns.CHRONO_ICON = "|TInterface\\Icons\\INV_Misc_PocketWatch_01:12:12:0:0:64:64:5:59:5:59|t"

local function now() return GetTime and GetTime() or 0 end

-- « 14:05 », « 0:42 », « 1 h 05 ».
function ns.ChronoText(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds >= 3600 then
        return string.format("%d h %02d", math.floor(seconds / 3600), math.floor((seconds % 3600) / 60))
    end
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end

-- Secondes restantes d'un geste ou d'une quête suivie ({ deadline }).
function ns.ChronoLeft(item)
    if not item or not item.deadline then return nil end
    return math.max(0, item.deadline - now())
end

-- Durée apprise d'une quête (secondes), pour tout le compte : ChillaxDB.chronos[questID].
function ns.ChronoKnown(questID)
    if not (questID and ns.Store.DB()) then return nil end
    return ns.Store.Chronos()[questID]
end

local function minutes(seconds)
    local count = math.max(1, math.floor((seconds or 0) / 60 + 0.5))
    return count .. " min"
end

-- Chat, gros texte au milieu de l'écran (comme un avertissement de raid) et son.
local function announce(text, urgent)
    print("|cffe2b657Chillax|r : " .. text)
    if RaidNotice_AddMessage and RaidWarningFrame then
        ns.Safe("alerte chrono", function()
            RaidNotice_AddMessage(RaidWarningFrame, text, (ChatTypeInfo and ChatTypeInfo.RAID_WARNING) or { r = 1, g = 0.45, b = 0.42 })
        end)
    end
    if PlaySound and SOUNDKIT then
        ns.Safe("son chrono", function()
            PlaySound(urgent and SOUNDKIT.RAID_WARNING or (SOUNDKIT.READY_CHECK or SOUNDKIT.RAID_WARNING))
        end)
    end
end

-- Chronos suivis : running[questID] = { quest, title, finisher, zone, complete, deadline, warned }.
local running = {}
local acceptedAt

function ns.ChronoRunning()
    local list = {}
    for _, item in pairs(running) do list[#list + 1] = item end
    table.sort(list, function(a, b) return (a.deadline or 0) < (b.deadline or 0) end)
    return list
end

-- Titre, PNJ qui la reprend et zone, depuis le journal (une fois, à l'apparition du chrono).
local function describe(items)
    local byId = {}
    for _, entry in ipairs(ns.Safe("journal", ns.QuestLog, {}) or {}) do byId[entry.id] = entry end
    for _, item in ipairs(items) do
        local entry = byId[item.quest] or {}
        item.title = entry.title or item.title or ("Quête " .. item.quest)
        item.finisher, item.zone, item.complete = entry.finisher, entry.zone, entry.complete
    end
end

local function startText(item, left)
    local task = item.complete and "pour la rendre" or "pour la finir et la rendre"
    local who = item.finisher and (" à " .. item.finisher .. (item.zone and (" (" .. ns.CleanZone(item.zone) .. ")") or "")) or ""
    local first = ns.GuideOn and ns.Safe("guidage", ns.GuideOn) and " La flèche la fait passer avant tout le reste." or ""
    return string.format("quête chronométrée « %s » : %s %s%s.%s", item.title, ns.ChronoText(left), task, who, first)
end

local function failedText(questID, title)
    local info = ns.Questie and ns.Safe("quête", function() return ns.Questie.QuestInfo(questID) end) or {}
    local starter = info.starterId and ns.Questie.NpcName and ns.Safe("nom PNJ", function() return ns.Questie.NpcName(info.starterId) end)
    return string.format("« %s » a échoué (chrono écoulé). Abandonne-la dans le journal et reprends-la%s.",
        title or info.name or ("Quête " .. questID), starter and (" chez " .. starter) or "")
end

-- Un pas, une fois par seconde (et juste après une acceptation).
function ns.ChronoTick()
    if not ns.Store.DB() then return end
    local timers = ns.QuestTimers()
    local fresh = {}
    for questID, left in pairs(timers) do
        local item = running[questID]
        if not item then
            item = { quest = questID, warned = {} }
            running[questID] = item
            fresh[#fresh + 1] = item
            -- Reconnecté en plein chrono : on ne rejoue pas les rappels déjà passés.
            for _, mark in ipairs(ns.CHRONO.alertes) do
                if left <= mark then item.warned[mark] = true end
            end
        end
        item.left, item.deadline = left, now() + left
    end
    if #fresh > 0 then
        describe(fresh)
        local justAccepted = acceptedAt and now() - acceptedAt <= ns.CHRONO.appris
        for _, item in ipairs(fresh) do
            if justAccepted then
                -- Le chrono part à la seconde près : 899,6 s pour un chrono de 15 min.
                local chronos = ns.Store.Chronos()
                chronos[item.quest] = math.max(chronos[item.quest] or 0, math.ceil(item.left / 60) * 60)
            end
            announce(startText(item, item.left), false)
        end
        ns.Fire("STATE_CHANGED")
    end
    for questID, item in pairs(running) do
        if timers[questID] then
            local crossed
            for _, mark in ipairs(ns.CHRONO.alertes) do
                if item.left <= mark and not item.warned[mark] then
                    item.warned[mark] = true
                    crossed = true
                end
            end
            if crossed then
                announce(string.format("« %s » : plus que %s !", item.title, ns.ChronoText(item.left)), item.left <= ns.CHRONO.urgent)
            end
        else
            running[questID] = nil
            if ns.QuestInLog(questID) and ns.QuestFailed(questID) then
                announce(failedText(questID, item.title), true)
            end
            ns.Fire("STATE_CHANGED")
        end
    end
end

-- Fenêtre du donneur : une quête dont on connaît le chrono le dit avant d'accepter.
function ns.ChronoDetail()
    local questID = GetQuestID and GetQuestID()
    local known = ns.ChronoKnown(questID)
    if not known then return end
    local title = GetTitleText and GetTitleText() or ("Quête " .. questID)
    announce(string.format("« %s » est chronométrée : %s une fois acceptée. Prends-la quand tu peux la faire d'une traite.",
        title, minutes(known)), false)
end

ns.On("QUEST_ACCEPTED", function()
    acceptedAt = now()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.5, function() ns.Safe("chrono", ns.ChronoTick) end)
    end
end)
ns.On("QUEST_DETAIL", function() ns.Safe("chrono", ns.ChronoDetail) end)
ns.On("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(1, function() ns.Safe("chrono", ns.ChronoTick) end)
    end
end)
