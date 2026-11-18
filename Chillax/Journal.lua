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
        local key = ns.CharacterKey()
        ns.db.journal[key] = ns.db.journal[key] or {}
        table.insert(ns.db.journal[key], {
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
