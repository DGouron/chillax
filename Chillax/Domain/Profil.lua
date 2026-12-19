-- Profils et route en temps réel : XP à rendre, or de la session, annonces quand la route bouge.
-- La route elle-même (qui, phases dépassées, prochaine étape) est dans Domain/Route.lua.

local _, ns = ...

-- Le profil d'un perso (par défaut celui connecté) : "route" ou "mule". L'Ultra fast, réglage de la
-- route, est dans Domain/Route.lua (ns.SetFast, ns.SetFastTarget).
function ns.SetProfil(profil, key)
    if not ns.PROFILS[profil] then return false end
    ns.Store.Perso(key).profil = profil
    ns.Fire("STATE_CHANGED")
    return true
end

-- XP ------------------------------------------------------------------------------------
-- Ce que ton journal rapporte : les quêtes finies (à rendre tout de suite) et celles en cours.
function ns.XPState()
    local live = ns.ReadLive()
    local xp, xpMax = live.xp or 0, live.xpMax or 0
    local state = { xp = xp, xpMax = xpMax, rested = live.rested or 0, ready = 0, readyCount = 0, pending = 0 }
    for _, quest in ipairs(ns.Safe("journal de quêtes", ns.QuestLog, {}) or {}) do
        local reward = ns.Questie and ns.Questie.QuestXP
            and ns.Safe("XP de quête", function() return ns.Questie.QuestXP(quest.id) end) or nil
        if reward then
            if quest.complete then
                state.ready = state.ready + reward
                state.readyCount = state.readyCount + 1
            else
                state.pending = state.pending + reward
            end
        end
    end
    state.toLevel = math.max(xpMax - xp, 0)
    state.levelUpReady = xpMax > 0 and xp + state.ready >= xpMax
    return state
end

-- Or ------------------------------------------------------------------------------------
-- L'or de la session se compte depuis la connexion ; le prochain cap vient de la bourse du plan.
local session

ns.On("PLAYER_ENTERING_WORLD", function()
    if session then return end
    local money = ns.Safe("or", GetMoney)
    if type(money) == "number" then session = { money = money, at = time() } end
end)

function ns.GoldState()
    local money = ns.ReadLive().money or 0
    local perso = ns.Store.Perso()
    perso.richest = math.max(perso.richest or 0, money)
    local state = { money = money, richest = perso.richest }
    if session then
        state.session = money - session.money
        local elapsed = time() - session.at
        -- En dessous de dix minutes, un rythme ne veut rien dire.
        if elapsed >= 600 and state.session > 0 then state.perHour = state.session / elapsed * 3600 end
    end
    for _, objectif in ipairs((ns.Objectifs())) do
        for _, palier in ipairs(objectif.paliers or {}) do
            if palier.po and not ns.PalierStatus(objectif, palier).done then
                state.goal = { label = palier.label, copper = palier.po * 10000, objectif = objectif }
                break
            end
        end
        if state.goal then break end
    end
    if state.goal and state.perHour and state.goal.copper > money then
        state.eta = (state.goal.copper - money) / state.perHour * 3600
    end
    return state
end

-- Annonces ------------------------------------------------------------------------------
-- Quand la route bouge (quête rendue, niveau pris, case cochée), un mot dans le chat.
-- La dernière étape vue est gardée par perso : pas d'annonce à la connexion si rien n'a bougé.

local function stepKey(phase, step)
    return phase and (phase.id .. "/" .. step.id) or "fin"
end

function ns.RouteNews()
    local me = ns.Me()
    if me.profil == "mule" then return {} end
    local perso = ns.Store.Perso(me.key)
    local phase, step = ns.NextStep(me)
    local key = stepKey(phase, step)
    local lines = {}
    -- L'Ultra fast s'arrête de lui-même à sa cible : une fois, on le dit.
    local fast = perso.rapide
    if fast and fast.on and fast.cible and me.level >= fast.cible and fast.annonce ~= fast.cible then
        fast.annonce = fast.cible
        table.insert(lines, string.format("niveau %d : fin de l'Ultra fast, la route normale reprend à ton niveau.", me.level))
    end
    if perso.lastLevel and perso.lastLevel < me.level then
        for _, leg in ipairs(ns.Legs(me)) do
            if ns.PhaseFit(leg, me.level) == "depassee" and ns.PhaseFit(leg, perso.lastLevel) ~= "depassee"
                and not ns.PhaseStatus(leg, me).allDone then
                table.insert(lines, string.format("niveau %d : « %s » est derrière toi, la route passe à la suite.", me.level, leg.title))
            end
        end
    end
    if perso.lastStep and perso.lastStep ~= key then
        if phase then
            local fit, gap = ns.PhaseFit(phase, me.level)
            local late = fit == "tot" and string.format(" (il te manque %d niveau%s)", gap, gap > 1 and "x" or "") or ""
            table.insert(lines, string.format("étape suivante : %s, %s%s.", phase.title, step.label, late))
        else
            table.insert(lines, "route terminée, cap sur 60.")
        end
    end
    perso.lastStep, perso.lastLevel = key, me.level
    return lines
end

local newsQueued = false
local function queueNews(delay)
    if newsQueued then return end
    newsQueued = true
    C_Timer.After(delay or 2, function()
        newsQueued = false
        if not ns.Store.DB() then return end
        local lines = ns.Safe("annonces de route", ns.RouteNews, {}) or {}
        if ns.Store.UI().reminders == false or ns.Store.IsQuiet() then return end
        for _, line in ipairs(lines) do print("|cffe2b657Chillax|r : " .. line) end
    end)
end
ns.QueueNews = queueNews

-- Le serveur marque la quête rendue et le niveau un instant après l'événement.
for _, event in ipairs({ "QUEST_TURNED_IN", "PLAYER_LEVEL_UP" }) do
    ns.On(event, function() queueNews(2) end)
end
ns.On("PLAYER_ENTERING_WORLD", function() queueNews(6) end)
ns.Listen("STATE_CHANGED", function() queueNews(1) end)

-- XP, or et niveau bougent en jouant : le panneau suit (au plus une fois par seconde, côté UI).
for _, event in ipairs({ "PLAYER_XP_UPDATE", "PLAYER_MONEY", "PLAYER_LEVEL_UP", "QUEST_TURNED_IN" }) do
    ns.On(event, function() ns.Fire("LIVE_CHANGED") end)
end
