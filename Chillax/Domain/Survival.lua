-- Chillax : alertes de survie (noyade) et skip gossip ciblé (maître de vol / aubergiste).
-- Ne touche jamais aux quêtes en mode découverte : sélectionne uniquement la ligne taxi/binder unique.

local _, ns = ...

local breathActive = false
local breathWarned = false

local function shouldAlert()
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    local quiet = ns.Store and ns.Store.IsQuiet and ns.Store.IsQuiet() or false
    return (not ui or ui.reminders ~= false) and not quiet
end

-- Alerte noyade (< 35 % de souffle restant)
function ns.CheckBreath(value, maxValue)
    if type(value) ~= "number" or type(maxValue) ~= "number" or maxValue <= 0 then return false end
    local ratio = value / maxValue
    if ratio < 0.35 and not breathWarned then
        breathWarned = true
        if shouldAlert() then
            print("|cffe2b657Chillax|r : attention, souffle bas (noyade imminente) !")
            if PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
                pcall(PlaySound, SOUNDKIT.RAID_WARNING)
            end
        end
        return true
    end
    if ratio >= 0.5 then breathWarned = false end
    return false
end

ns.On("MIRROR_TIMER_START", function(timerName, value, maxValue, rate)
    if timerName ~= "BREATH" then return end
    if type(rate) == "number" and rate > 0 then
        breathActive, breathWarned = false, false
        return
    end
    breathActive = true
    ns.CheckBreath(value, maxValue)
end)

ns.On("MIRROR_TIMER_STOP", function(timerName)
    if timerName == "BREATH" then
        breathActive, breathWarned = false, false
    end
end)

ns.On("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(1, function()
            if breathActive and type(GetMirrorTimerProgress) == "function" then
                local ok, val = pcall(GetMirrorTimerProgress, "BREATH")
                if ok and type(val) == "number" then
                    -- La jauge de souffle Classic/Forever vaut 60000 ms (60 s).
                    ns.CheckBreath(val, 60000)
                end
            end
        end)
    end
end)

-- Skip gossip ciblé (taxi / binder uniquement) ------------------------------------------

function ns.SkipGossipEnabled()
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    if not ui then return true end
    return ui.skipGossip ~= false
end

function ns.SetSkipGossip(enabled)
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    if not ui then return false end
    ui.skipGossip = enabled and true or false
    return true
end

-- Renvoie l'option unique de vol ou d'aubergiste à sélectionner automatiquement, ou nil.
function ns.PickAutoGossipOption(options)
    if type(options) ~= "table" or #options == 0 then return nil end
    -- Ne jamais sauter un dialogue qui propose des quêtes.
    if (GetNumGossipAvailableQuests and (GetNumGossipAvailableQuests() or 0) > 0)
        or (GetNumGossipActiveQuests and (GetNumGossipActiveQuests() or 0) > 0) then
        return nil
    end
    if C_GossipInfo then
        if C_GossipInfo.GetAvailableQuests and #(C_GossipInfo.GetAvailableQuests() or {}) > 0 then return nil end
        if C_GossipInfo.GetActiveQuests and #(C_GossipInfo.GetActiveQuests() or {}) > 0 then return nil end
    end
    for _, opt in ipairs(options) do
        local icon = opt.icon or 0
        local gType = opt.type or opt.gossipOptionType
        if gType == "taxi" or gType == "binder" or icon == 132057 or icon == 132052 then
            return opt
        end
    end
    return nil
end

ns.On("GOSSIP_SHOW", function()
    if not ns.SkipGossipEnabled() then return end
    if C_GossipInfo and C_GossipInfo.GetOptions and C_GossipInfo.SelectOption then
        local ok, options = pcall(C_GossipInfo.GetOptions)
        if not ok then return end
        local pick = ns.PickAutoGossipOption(options)
        if pick and pick.gossipOptionID then
            pcall(C_GossipInfo.SelectOption, pick.gossipOptionID)
        end
    end
end)
