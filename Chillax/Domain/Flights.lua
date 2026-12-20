-- Chillax : durée des vols (#5), apprentissage des temps réels et compte à rebours en vol.
-- S'appuie sur ns.FLIGHT_DATA (Forever) et ChillaxDB.flights pour les durées mesurées.

local _, ns = ...

local activeFlight = nil
local pendingFlight = nil
local flightBar = nil

local function now() return GetTime and GetTime() or 0 end

local function norm(text)
    if ns.Normalize then return ns.Normalize(text or "") end
    return (tostring(text or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Correspondances FR -> EN des principaux points de vol Classic / Forever pour que
-- les durées pré-remplies fonctionnent dès le premier vol sur un client frFR.
local NODE_FR_TO_EN = {
    ["hurlevent"] = "stormwind",
    ["forgefer"] = "ironforge",
    ["darnassus"] = "darnassus",
    ["orgrimmar"] = "orgrimmar",
    ["les pitons du tonnerre"] = "thunder bluff",
    ["pitons-du-tonnerre"] = "thunder bluff",
    ["fossoyeuse"] = "undercity",
    ["colline des sentinelles"] = "sentinel hill",
    ["comte-du-lac"] = "lakeshire",
    ["sombre-comte"] = "darkshire",
    ["baie-du-butin"] = "booty bay",
    ["thelsamar"] = "thelsamar",
    ["port de menethil"] = "menethil harbor",
    ["austrivage"] = "southshore",
    ["moulin-de-tarren"] = "tarren mill",
    ["refuge de l'orniere"] = "refuge pointe",
    ["refuge de la pointe"] = "refuge pointe",
    ["nid-de-l'aigle"] = "aerie peak",
    ["camp du noroit"] = "chillwind camp",
    ["chapelle de l'espoir de lumiere"] = "light's hope chapel",
    ["veille de morgan"] = "morgan's vigil",
    ["halte du thorium"] = "thorium point",
    ["cabestan"] = "ratchet",
    ["la croisee"] = "crossroads",
    ["camp taurajo"] = "camp taurajo",
    ["auberdine"] = "auberdine",
    ["village de rut'theran"] = "rut'theran village",
    ["astranaar"] = "astranaar",
    ["poste de bois-brise"] = "splintertree post",
    ["avant-poste de zoram'gar"] = "zoram'gar outpost",
    ["pic des serres-rocheuses"] = "stonetalon peak",
    ["retraite de roche-soleil"] = "sun rock retreat",
    ["ile de theramore"] = "theramore",
    ["theramore"] = "theramore",
    ["mur-de-fougères"] = "brackenwall village",
    ["mur-de-fougeres"] = "brackenwall village",
    ["gadgetzan"] = "gadgetzan",
    ["long-guet"] = "everlook",
    ["havre de la serre"] = "feathermoon",
    ["pennons-de-lune"] = "feathermoon",
    ["camp mojache"] = "camp mojache",
    ["poste de librevent"] = "freewind post",
    ["pointe de nijel"] = "nijel's point",
    ["proie-de-l'ombre"] = "shadowprey village",
    ["sanctuaire de remulos"] = "moonglade",
    ["reflet-de-lune"] = "moonglade",
    ["refuge des marechaux"] = "marshal's refuge",
    ["fort cenarien"] = "cenarion hold",
    ["pietinement"] = "kargath",
    ["kargath"] = "kargath",
    ["pierreroche"] = "stonard",
    ["grom'gol"] = "grom'gol",
    ["cime des flammes"] = "flame crest",
    ["sepulcre"] = "the sepulcher",
    ["trépas-d'orgrim"] = "hammerfall",
    ["trepas-d'orgrim"] = "hammerfall",
    ["village des vengebroche"] = "revantusk village",
    ["halte de talrendis"] = "talrendis point",
    ["valormok"] = "valormok",
    ["serre-de-bois"] = "talonbranch glade",
    ["poste du veneneux"] = "bloodvenom post",
    ["rempart"] = "bulwark",
}

local function nodeIdByName(name, faction)
    if not (name and ns.FLIGHT_DATA) then return nil end
    local tableFaction = ns.FLIGHT_DATA[faction or "Alliance"]
    if not tableFaction then return nil end
    local wanted = norm(name)
    -- Correspondance exacte d'abord, puis sur la ville avant la virgule (avec alias FR -> EN).
    local wantedHead = (wanted:match("^([^,]+)") or wanted):gsub("%s+$", "")
    local aliasHead = NODE_FR_TO_EN[wantedHead] or wantedHead
    local partial
    for id, data in pairs(tableFaction) do
        local n = norm(data.name)
        if n == wanted then return id end
        local head = (n:match("^([^,]+)") or n):gsub("%s+$", "")
        if (head == wantedHead or head == aliasHead) and not partial then partial = id end
    end
    return partial
end

local function playerFaction()
    if type(UnitFactionGroup) == "function" then
        local ok, f = pcall(UnitFactionGroup, "player")
        if ok and (f == "Alliance" or f == "Horde") then return f end
    end
    return "Alliance"
end

local function learnedStore()
    local db = ns.Store and ns.Store.DB and ns.Store.DB()
    if not db then return nil end
    db.flights = db.flights or {}
    return db.flights
end

local function flightKey(fromName, toName, faction)
    return (faction or playerFaction()) .. ":" .. norm(fromName) .. "->" .. norm(toName)
end

-- Durée estimée d'un vol en secondes (mesurée par Chillax en priorité, sinon base Forever).
function ns.FlightDuration(fromName, toName, faction)
    if not fromName or not toName then return nil end
    faction = faction or playerFaction()
    local store = learnedStore()
    local key = flightKey(fromName, toName, faction)
    if store and type(store[key]) == "number" and store[key] > 0 then
        return store[key], "appris"
    end
    local fromId = nodeIdByName(fromName, faction)
    local toId = nodeIdByName(toName, faction)
    if fromId and toId and ns.FLIGHT_DATA and ns.FLIGHT_DATA[faction] and ns.FLIGHT_DATA[faction][fromId] then
        local secs = ns.FLIGHT_DATA[faction][fromId][toId]
        if type(secs) == "number" and secs > 0 then return secs, "forever" end
    end
    return nil
end

function ns.RecordFlightDuration(fromName, toName, seconds, faction)
    if not (fromName and toName and type(seconds) == "number" and seconds >= 5 and seconds <= 1800) then return false end
    local store = learnedStore()
    if not store then return false end
    store[flightKey(fromName, toName, faction)] = math.floor(seconds + 0.5)
    return true
end

function ns.ActiveFlight()
    if not activeFlight then return nil end
    local elapsed = math.max(0, now() - activeFlight.startedAt)
    local duration = activeFlight.duration
    local remaining = duration and math.max(0, duration - elapsed) or nil
    local progress = duration and duration > 0 and math.min(1, elapsed / duration) or nil
    return {
        from = activeFlight.from,
        to = activeFlight.to,
        elapsed = elapsed,
        duration = duration,
        remaining = remaining,
        progress = progress,
    }
end

local function formatTime(secs)
    secs = math.max(0, math.floor(secs + 0.5))
    return string.format("%d:%02d", math.floor(secs / 60), secs % 60)
end

local function ensureBar()
    if flightBar then return flightBar end
    if type(CreateFrame) ~= "function" or not UIParent then return nil end
    local f = CreateFrame("Frame", "ChillaxFlightBar", UIParent)
    f:SetSize(220, 22)
    f:SetPoint("TOP", UIParent, "TOP", 0, -90)
    f:SetFrameStrata("MEDIUM")
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.08, 0.85)
    local fill = f:CreateTexture(nil, "ARTWORK")
    fill:SetPoint("TOPLEFT")
    fill:SetPoint("BOTTOMLEFT")
    fill:SetWidth(1)
    fill:SetColorTexture(0.89, 0.71, 0.34, 0.75)
    f.fill = fill
    local text = f:CreateFontString(nil, "OVERLAY")
    if text.SetFontObject and GameFontHighlightSmall then
        text:SetFontObject(GameFontHighlightSmall)
    end
    text:SetPoint("CENTER")
    f.text = text
    f:SetScript("OnUpdate", function()
        local state = ns.ActiveFlight()
        if not state then f:Hide() return end
        local label = state.to or "Vol"
        if state.remaining then
            f.text:SetText(label .. "  ·  " .. formatTime(state.remaining))
            f.fill:SetWidth(math.max(1, 220 * (state.progress or 0)))
        else
            f.text:SetText(label .. "  ·  " .. formatTime(state.elapsed))
            f.fill:SetWidth(1)
        end
    end)
    f:Hide()
    flightBar = f
    return f
end

local function currentTaxiNode()
    if type(NumTaxiNodes) ~= "function" or type(TaxiNodeGetType) ~= "function" then return nil end
    local okN, count = pcall(NumTaxiNodes)
    if not okN or type(count) ~= "number" then return nil end
    for i = 1, count do
        local okT, kind = pcall(TaxiNodeGetType, i)
        if okT and kind == "CURRENT" then
            local okName, name = pcall(TaxiNodeName, i)
            return okName and name or nil
        end
    end
    return nil
end

function ns.PrepareFlight(fromName, toName)
    if not toName then return end
    local duration = ns.FlightDuration(fromName, toName)
    pendingFlight = { from = fromName, to = toName, duration = duration, preparedAt = now() }
end

function ns.StartFlight()
    if pendingFlight and (now() - (pendingFlight.preparedAt or 0)) <= 15 then
        activeFlight = {
            from = pendingFlight.from,
            to = pendingFlight.to,
            duration = pendingFlight.duration,
            startedAt = now(),
        }
        pendingFlight = nil
    else
        activeFlight = { from = nil, to = nil, duration = nil, startedAt = now() }
    end
    local bar = ensureBar()
    if bar then bar:Show() end
    ns.Fire("FLIGHT_CHANGED")
end

function ns.EndFlight()
    if activeFlight then
        local elapsed = now() - activeFlight.startedAt
        if activeFlight.from and activeFlight.to then
            ns.RecordFlightDuration(activeFlight.from, activeFlight.to, elapsed)
        end
        activeFlight = nil
    end
    if flightBar then flightBar:Hide() end
    ns.Fire("FLIGHT_CHANGED")
end

local hooked = false
ns.On("PLAYER_LOGIN", function()
    if not hooked and type(TakeTaxiNode) == "function" and type(hooksecurefunc) == "function" then
        hooked = true
        pcall(hooksecurefunc, "TakeTaxiNode", function(index)
            local okName, toName = pcall(TaxiNodeName, index)
            if okName and toName then
                ns.PrepareFlight(currentTaxiNode(), toName)
            end
        end)
    end
end)
ns.On("PLAYER_CONTROL_LOST", function()
    if UnitOnTaxi and UnitOnTaxi("player") then
        ns.Safe("vol", ns.StartFlight)
    end
end)
ns.On("PLAYER_CONTROL_GAINED", function()
    if activeFlight then
        ns.Safe("vol", ns.EndFlight)
    end
end)
