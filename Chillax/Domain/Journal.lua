-- Journal du temps de jeu : /played à chaque niveau, pour le rythme réel (hors AFK et hors ligne).

local _, ns = ...
local pendingLevel
local requestedByUs = false

local function requestPlayed()
    if not RequestTimePlayed then return end
    requestedByUs = true
    RequestTimePlayed()
end

-- Masque le message de /played dans le chat quand c'est l'addon qui l'a demandé.
if type(ChatFrame_DisplayTimePlayed) == "function" then
    local original = ChatFrame_DisplayTimePlayed
    ChatFrame_DisplayTimePlayed = function(...)
        if requestedByUs then return end
        return original(...)
    end
end

ns.On("TIME_PLAYED_MSG", function(total, thisLevel)
    ns.played = { total = total, level = thisLevel, at = time() }
    if pendingLevel then
        if not ns.Store.DB() then return end
        local key = ns.CharacterKey()
        table.insert(ns.Store.Journal(key), {
            level = pendingLevel,
            played = total,
            at = time(),
            zone = ns.Zone(),
        })
        pendingLevel = nil
    end
    C_Timer.After(1, function() requestedByUs = false end)
    ns.Fire("STATE_CHANGED")
end)

ns.On("PLAYER_LEVEL_UP", function(newLevel)
    pendingLevel = newLevel
    C_Timer.After(1, requestPlayed)
end)

ns.On("PLAYER_ENTERING_WORLD", function()
    if not ns.played then
        C_Timer.After(4, requestPlayed)
    end
end)

-- Rythme du niveau en cours : XP gagnée depuis le début du niveau / temps de jeu sur ce niveau.
function ns.Pace()
    if not ns.played then return nil end
    local levelPlayed = ns.played.level + (time() - ns.played.at)
    local xp, xpMax = UnitXP("player"), UnitXPMax("player")
    if levelPlayed < 300 or xp <= 0 then
        return { levelPlayed = levelPlayed, total = ns.played.total + (time() - ns.played.at) }
    end
    local perHour = xp / levelPlayed * 3600
    return {
        levelPlayed = levelPlayed,
        total = ns.played.total + (time() - ns.played.at),
        perHour = perHour,
        eta = (xpMax - xp) / perHour * 3600,
    }
end

function ns.Duration(seconds)
    if not seconds then return "?" end
    seconds = math.floor(seconds)
    local hours, minutes = math.floor(seconds / 3600), math.floor((seconds % 3600) / 60)
    if hours >= 24 then
        return string.format("%d j %d h", math.floor(hours / 24), hours % 24)
    end
    if hours > 0 then
        return string.format("%d h %02d", hours, minutes)
    end
    return string.format("%d min", minutes)
end

-- Durées par niveau (en secondes) d'un personnage depuis ChillaxDB.journal.
function ns.LevelDurations(key)
    local out = {}
    local journal = ns.Store and ns.Store.Journal and ns.Store.Journal(key or ns.CharacterKey()) or {}
    for index = 2, #journal do
        local prev, cur = journal[index - 1], journal[index]
        if cur.level and type(cur.played) == "number" and type(prev.played) == "number" and cur.played >= prev.played then
            out[cur.level] = cur.played - prev.played
        end
    end
    return out
end

-- Compare les temps par niveau du perso courant face à un reroll de référence (#10).
-- Si `refKey` est nil, choisit automatiquement le perso ayant le plus de niveaux communs.
-- Renvoie { refKey, refName, totalDelta, rows = { { level, cur, ref, delta } } } ou nil.
function ns.CompareLevelSplits(charKey, refKey)
    charKey = charKey or (ns.CharacterKey and ns.CharacterKey())
    if not charKey or not (ns.Store and ns.Store.DB and ns.Store.DB()) then return nil end
    local mine = ns.LevelDurations(charKey)
    local journals = ns.Store.DB().journal or {}
    local bestKey, bestOverlap = nil, 0
    if not refKey then
        for key in pairs(journals) do
            if key ~= charKey then
                local other = ns.LevelDurations(key)
                local overlap = 0
                for lvl in pairs(mine) do if other[lvl] then overlap = overlap + 1 end end
                if overlap > bestOverlap then bestKey, bestOverlap = key, overlap end
            end
        end
        refKey = bestKey
    end
    if not refKey or refKey == charKey then return nil end
    local ref = ns.LevelDurations(refKey)
    local rows, totalDelta = {}, 0
    for lvl, curSecs in pairs(mine) do
        if ref[lvl] then
            local delta = curSecs - ref[lvl]
            totalDelta = totalDelta + delta
            table.insert(rows, { level = lvl, cur = curSecs, ref = ref[lvl], delta = delta })
        end
    end
    if #rows == 0 then return nil end
    table.sort(rows, function(a, b) return a.level < b.level end)
    local refName = refKey:match("^(.-)%-") or refKey
    return { refKey = refKey, refName = refName, totalDelta = totalDelta, rows = rows }
end
