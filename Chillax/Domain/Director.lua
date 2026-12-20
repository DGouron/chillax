-- Chillax : Director adaptatif ("GPS de leveling").
-- Évalue en temps réel les zones, alternatives, donjons et opportunités autour des actions réelles du joueur :
-- présence sur la carte, quêtes en cours / prêtes, gain d'équipement réel (+Δ), métiers, livres et style observé.

local _, ns = ...

local function clamp(value, lo, hi)
    if value < lo then return lo end
    if value > hi then return hi end
    return value
end

-- Style observé du joueur (poids doux entre 0.5 et 2.0, appris au fil du jeu).
local DEFAULT_STYLE = { xp = 1.0, gear = 1.0, dungeon = 1.0, professions = 1.0, books = 1.0 }

function ns.PlayerStyle(who)
    who = who or (ns.Me and ns.Me()) or {}
    local perso = who.key and ns.Store and ns.Store.PeekPerso and ns.Store.PeekPerso(who.key)
    local saved = perso and perso.style or {}
    local out = {}
    for k, v in pairs(DEFAULT_STYLE) do
        out[k] = clamp(tonumber(saved[k]) or v, 0.5, 2.0)
    end
    if ns.FastActive and ns.FastActive(who) then
        out.xp = clamp(out.xp + 0.3, 0.5, 2.0)
    end
    return out
end

function ns.RecordStyle(kind, delta, key)
    if not DEFAULT_STYLE[kind] or not (ns.Store and ns.Store.Perso) then return false end
    local perso = ns.Store.Perso(key)
    perso.style = perso.style or {}
    local cur = tonumber(perso.style[kind]) or DEFAULT_STYLE[kind]
    perso.style[kind] = clamp(cur + (delta or 0.08), 0.5, 2.0)
    return true
end

-- Objectif épinglé manuellement par le joueur (reste prioritaire jusqu'à achèvement ou désépinglage).
function ns.PinnedGoal(who)
    who = who or (ns.Me and ns.Me()) or {}
    local perso = who.key and ns.Store and ns.Store.PeekPerso and ns.Store.PeekPerso(who.key)
    return perso and perso.pin or nil
end

function ns.PinGoal(id, key)
    if not (ns.Store and ns.Store.Perso) then return false end
    local perso = ns.Store.Perso(key)
    perso.pin = id
    if ns.Fire then ns.Fire("STATE_CHANGED") end
    return true
end

function ns.ClearPinnedGoal(key)
    if not (ns.Store and ns.Store.Perso) then return false end
    local perso = ns.Store.Perso(key)
    perso.pin = nil
    if ns.Fire then ns.Fire("STATE_CHANGED") end
    return true
end

-- Détecte si le joueur est actuellement en groupe ou en raid.
function ns.InGroup()
    if IsInGroup and IsInGroup() then return true end
    if IsInRaid and IsInRaid() then return true end
    if GetNumGroupMembers and GetNumGroupMembers() > 0 then return true end
    if GetNumPartyMembers and GetNumPartyMembers() > 0 then return true end
    return false
end

-- Maîtres de vol connus par le personnage (alimenté par TAXIMAP_OPENED dans GuideEngine.lua).
function ns.HasFlightOnMap(mapId, key)
    if not mapId then return false end
    local perso = ns.Store and ns.Store.PeekPerso and ns.Store.PeekPerso(key)
    return perso and type(perso.pv) == "table" and perso.pv[mapId] ~= nil or false
end

function ns.KnownFlightsList(key)
    key = key or (ns.CharacterKey and ns.CharacterKey())
    local perso = key and ns.Store and ns.Store.PeekPerso and ns.Store.PeekPerso(key)
    if not (perso and type(perso.pv) == "table") then return nil end
    local out = {}
    for mapId in pairs(perso.pv) do
        local name = (ns.MapName and ns.MapName(mapId)) or tostring(mapId)
        table.insert(out, name)
    end
    table.sort(out)
    return #out > 0 and out or nil
end

-- Compte les quêtes actives et prêtes à rendre du joueur qui appartiennent à une phase (par ID ou carte/zone).
local function phaseQuestActivity(phase, log, mapLookup)
    local active, ready = 0, 0
    local cited = {}
    for _, step in ipairs(phase.steps or {}) do
        for _, qid in ipairs(step.quests or {}) do cited[qid] = true end
    end
    for _, q in ipairs(log or {}) do
        local match = cited[q.id] == true
        if not match and q.zone then
            local clean = ns.CleanZone and ns.CleanZone(q.zone) or q.zone
            for _, map in ipairs(phase.maps or {}) do
                if mapLookup[map] and mapLookup[map] == clean then match = true break end
            end
        end
        if match then
            if q.complete then ready = ready + 1 else active = active + 1 end
        end
    end
    return active, ready
end

local function bestFarmMaps(who)
    local top = {}
    if not (who.current and ns.BestFarm and ns.Skill) then return top end
    local mining = ns.Skill("Minage")
    if not mining or (mining.rank or 0) >= 300 then return top end
    local options = ns.Safe("farm director", function()
        return ns.BestFarm(mining.rank, who.level, ns.CurrentMap and ns.CurrentMap())
    end, {}) or {}
    for i = 1, math.min(3, #options) do
        local z = options[i].zone
        if z and z.map then top[z.map] = i end
    end
    return top
end

local function trainingMaps()
    local maps = {}
    if not (ns.Objectifs and ns.RouteState and ns.ResolvePlace) then return maps end
    for _, obj in ipairs((ns.Objectifs())) do
        local items, focus = ns.RouteState(obj)
        local item = focus and items[focus]
        if item and item.status.now then
            for _, place in ipairs(item.palier.ou or {}) do
                local m = ns.ResolvePlace(place)
                if m then maps[m] = item.palier.label end
            end
        end
    end
    return maps
end

local function booksPerMap()
    local byMap = {}
    if not (ns.LivresData and ns.LivreEtat and ns.LivreLieux) then return byMap end
    for _, book in ipairs(ns.LivresData().livres or {}) do
        if ns.LivreEtat(book) == "a_trouver" then
            for _, place in ipairs(ns.LivreLieux(book)) do
                if place.map then byMap[place.map] = (byMap[place.map] or 0) + 1 end
            end
        end
    end
    return byMap
end

local function isAlternativePhase(phase)
    for _, alt in ipairs(ns.plan.alternatives or {}) do
        if alt == phase or alt.id == phase.id then return true end
    end
    return false
end

-- Calcule la recommandation principale et les meilleures alternatives autour de l'état réel du joueur.
-- Renvoie : { primary, alternatives = { ... }, pinned, all }
function ns.Direct(who)
    who = who or (ns.Me and ns.Me()) or {}
    if who.profil == "mule" then
        return { primary = nil, alternatives = {}, pinned = nil, all = {} }
    end

    local level = who.level or 1
    local style = ns.PlayerStyle(who)
    local pinnedId = ns.PinnedGoal(who)
    local currentMap = who.current and ns.CurrentMap and ns.CurrentMap() or nil
    local log = who.current and (ns.Safe("journal director", ns.QuestLog, {}) or {}) or {}
    local inGroup = who.current and ns.InGroup() or false
    local linearPhase = ns.NextStep and ns.NextStep(who) or nil
    local farmMaps = bestFarmMaps(who)
    local trainMaps = who.current and trainingMaps() or {}
    local bookMaps = who.current and booksPerMap() or {}

    local mapLookup = {}
    local function rememberMaps(phase)
        for _, m in ipairs(phase.maps or {}) do
            if not mapLookup[m] and ns.MapName then mapLookup[m] = ns.MapName(m) end
        end
    end

    -- Collecte un pool dédupliqué : phases du trajet actif + zones alternatives + donjons/classe éligibles.
    local pool, seen = {}, {}
    local function pushPhase(phase, kind)
        if not phase or not phase.id or seen[phase.id] then return end
        if not ns.ForWho(phase, who) then return end
        seen[phase.id] = true
        rememberMaps(phase)
        table.insert(pool, { phase = phase, kind = kind })
    end

    for _, phase in ipairs(ns.RoutePhases(who)) do
        pushPhase(phase, phase.cote or (phase.rapide and "rapide" or "route"))
    end
    if not (ns.FastActive and ns.FastActive(who)) then
        for _, alt in ipairs(ns.plan.alternatives or {}) do
            pushPhase(alt, "alternative")
        end
    end

    local candidates = {}

    -- 0. Quête chronométrée active : priorité absolue.
    if who.current and ns.ChronoRunning then
        local running = ns.ChronoRunning()
        if #running > 0 then
            local first = running[1]
            local left = ns.ChronoLeft and ns.ChronoLeft(first) or 0
            table.insert(candidates, {
                id = "chrono-" .. tostring(first.quest),
                kind = "chrono",
                title = first.title or ("Quête " .. tostring(first.quest)),
                zone = first.zone,
                score = 1000,
                reasons = { "chrono en cours (" .. (ns.ChronoText and ns.ChronoText(left) or "?") .. ")" },
                summary = "chrono en cours (" .. (ns.ChronoText and ns.ChronoText(left) or "?") .. ")",
            })
        end
    end

    -- 1. Palier de livres prêt à rendre à Hurlevent.
    if who.current and ns.LivresBilan then
        local bilan = ns.LivresBilan(level)
        if bilan.pret or (bilan.sac or 0) >= 2 then
            local score = (bilan.pret and 88 or 48) * style.books
            local why = bilan.pret
                and ("palier " .. bilan.pret.livres .. " livres débloqué à Hurlevent")
                or (bilan.sac .. " livres dans le sac à rendre à Hurlevent")
            table.insert(candidates, {
                id = "livres-hurlevent",
                kind = "livres",
                title = "Bibliothèque de Hurlevent",
                zone = "Hurlevent",
                tab = "livres",
                score = score,
                reasons = { why },
                summary = why,
            })
        end
    end

    -- 2. Toutes les phases du pool (route, alternatives, donjons, classe).
    for _, entry in ipairs(pool) do
        local phase, kind = entry.phase, entry.kind
        local status = ns.PhaseStatus(phase, who)
        if status.allDone then
            if pinnedId == phase.id and who.current then ns.ClearPinnedGoal(who.key) ; pinnedId = nil end
        else
            local fit, gap = ns.PhaseFit(phase, level)
            -- Écarte les zones nettement dépassées ou beaucoup trop hautes (sauf si le joueur y est déjà / épinglé).
            local here = currentMap ~= nil and ns.PhaseHasMap and ns.PhaseHasMap(phase, currentMap) or false
            local activeQ, readyQ = phaseQuestActivity(phase, log, mapLookup)
            local isPinned = pinnedId == phase.id
            local eligible = isPinned or here or activeQ > 0 or readyQ > 0 or (fit ~= "depassee" and (fit ~= "tot" or gap <= 3))

            if eligible then
                local score = 0
                local reasons = {}

                if isPinned then
                    score = score + 500
                    table.insert(reasons, "épinglé par toi")
                end

                -- Présence & inertie du journal : le GPS te suit là où tu joues vraiment.
                if here then
                    score = score + 55
                    table.insert(reasons, "tu es déjà sur place")
                end
                if readyQ > 0 then
                    score = score + math.min(readyQ * 25, 75)
                    table.insert(reasons, readyQ .. " quête" .. (readyQ > 1 and "s" or "") .. " prête" .. (readyQ > 1 and "s" or "") .. " à rendre")
                end
                if activeQ > 0 then
                    score = score + math.min(activeQ * 18, 72)
                    table.insert(reasons, activeQ .. " quête" .. (activeQ > 1 and "s" or "") .. " en cours")
                end

                -- Adéquation de niveau.
                if fit == "ok" then
                    local mid = type(phase.range) == "table" and ((phase.range[1] + phase.range[2]) / 2) or level
                    local closeness = math.max(0, 10 - math.abs(level - mid))
                    score = score + (32 + closeness) * style.xp
                    if not here and activeQ == 0 and readyQ == 0 then
                        table.insert(reasons, "tranche idéale (" .. (phase.when or ("niv. " .. level)) .. ")")
                    end
                elseif fit == "tot" then
                    score = score - gap * 18
                elseif fit == "depassee" then
                    score = score - 45
                end

                -- Vrai gain d'équipement (+Δ) vs slot actuellement équipé !
                local gearHints = ns.RouteGearHints and ns.RouteGearHints(phase, who) or {}
                local topGear = gearHints[1]
                local gearDelta = topGear and (topGear.delta or topGear.score) or 0
                if topGear and gearDelta > 0 then
                    local gearBonus = math.min(gearDelta * 0.7, 55) * style.gear * (kind == "groupe" and style.dungeon or 1)
                    score = score + gearBonus
                    local vs = topGear.equippedName and (" vs " .. topGear.equippedName) or ""
                    table.insert(reasons, "upgrade " .. (topGear.item.nom or "?") .. vs)
                end

                -- Synergie métiers (filons de minage rentables ou formation due ici).
                local farmHit, trainHit, bookCount = false, nil, 0
                for _, m in ipairs(phase.maps or {}) do
                    if farmMaps[m] then farmHit = true end
                    if trainMaps[m] then trainHit = trainMaps[m] end
                    bookCount = bookCount + (bookMaps[m] or 0)
                end
                if farmHit then
                    score = score + 24 * style.professions
                    table.insert(reasons, "filons rentables pour ton Minage")
                end
                if trainHit then
                    score = score + 20 * style.professions
                    table.insert(reasons, "formation métier due ici")
                end
                if bookCount > 0 then
                    score = score + math.min(bookCount * 8, 24) * style.books
                    table.insert(reasons, bookCount .. " livre" .. (bookCount > 1 and "s" or "") .. " à ramasser")
                end

                -- Contexte de groupe : booste automatiquement les donjons de la tranche du joueur.
                if inGroup and kind == "groupe" and fit == "ok" then
                    score = score + 160 * style.dungeon
                    table.insert(reasons, "en groupe — donjon prioritaire")
                end

                -- Points de vol déjà débloqués sur une carte de la phase (trajet plus rapide).
                local hasFlight = false
                if who.current then
                    for _, m in ipairs(phase.maps or {}) do
                        if ns.HasFlightOnMap(m, who.key) then hasFlight = true break end
                    end
                end
                if hasFlight then
                    score = score + 22
                    table.insert(reasons, "vol déjà débloqué")
                end

                -- Continuité douce sur l'étape naturelle suivante en cas d'égalité.
                if phase == linearPhase then
                    score = score + 14
                    if #reasons == 0 then table.insert(reasons, "suite logique du trajet") end
                end

                -- Léger ajustement pour ne pas imposer un donjon en solo sans upgrade ni quêtes en cours.
                if kind == "groupe" and not inGroup and gearDelta <= 0 and activeQ == 0 and readyQ == 0 and not isPinned then
                    score = score - 14
                end

                if #reasons == 0 then
                    table.insert(reasons, phase.when or "disponible")
                end

                table.insert(candidates, {
                    id = phase.id,
                    kind = kind,
                    title = phase.title,
                    zone = phase.zone,
                    phase = phase,
                    isAlternative = isAlternativePhase(phase),
                    pinned = isPinned,
                    here = here,
                    activeQuests = activeQ,
                    readyQuests = readyQ,
                    gearDelta = gearDelta,
                    topGear = topGear,
                    score = math.floor(score + 0.5),
                    reasons = reasons,
                    summary = table.concat(reasons, " · "),
                })
            end
        end
    end

    table.sort(candidates, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return (a.id or "") < (b.id or "")
    end)

    local primary = candidates[1]
    local alternatives = {}
    for i = 2, math.min(4, #candidates) do
        table.insert(alternatives, candidates[i])
    end
    return { primary = primary, alternatives = alternatives, pinned = pinnedId, all = candidates }
end

-- Applique un choix issu du Director : active l'alternative si besoin, épingle et ouvre son détail.
function ns.FollowCandidate(candidate, pin)
    if not candidate then return false end
    if candidate.tab and ns.OpenTab then
        ns.OpenTab(candidate.tab)
        return true
    end
    if candidate.phase and candidate.isAlternative and ns.Replaced and ns.SetZone then
        local slots = ns.Replaced(candidate.phase)
        if slots[1] then ns.SetZone(slots[1], candidate.phase.id) end
    end
    if pin ~= false and candidate.phase then
        ns.PinGoal(candidate.id)
    end
    if ns.Store and ns.Store.UI then
        local ui = ns.Store.UI()
        ui.sel = ui.sel or {}
        if candidate.phase then ui.sel.route = candidate.id end
    end
    if ns.Fire then ns.Fire("STATE_CHANGED") end
    return true
end

-- Apprentissage passif du style du joueur selon ses actions en jeu.
ns.Listen("NODE_MINED", function()
    ns.RecordStyle("professions", 0.04)
end)

ns.On("QUEST_TURNED_IN", function(questID)
    if not questID or not (ns.Store and ns.Store.DB and ns.Store.DB()) then return end
    for _, book in ipairs((ns.LivresData and ns.LivresData().livres) or {}) do
        if book.quete == questID then
            ns.RecordStyle("books", 0.12)
            return
        end
    end
    for _, phase in ipairs(ns.plan.phases or {}) do
        if phase.cote == "groupe" then
            for _, step in ipairs(phase.steps or {}) do
                for _, qid in ipairs(step.quests or {}) do
                    if qid == questID then
                        ns.RecordStyle("dungeon", 0.15)
                        ns.RecordStyle("gear", 0.08)
                        return
                    end
                end
            end
        end
    end
end)
