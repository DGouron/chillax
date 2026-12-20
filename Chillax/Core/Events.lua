-- Chillax : bus d'événements interne, protection pcall et données statiques du plan.

local ADDON, ns = ...
ns.ADDON = ADDON

local frame = CreateFrame("Frame")
ns.handlers = {}
ns.listeners = {}

function ns.On(event, handler)
    if not ns.handlers[event] then
        ns.handlers[event] = {}
        -- Un événement inconnu du client (Forever en retire ou en ajoute) ne doit pas bloquer le chargement.
        pcall(frame.RegisterEvent, frame, event)
    end
    table.insert(ns.handlers[event], handler)
end

frame:SetScript("OnEvent", function(_, event, ...)
    for _, handler in ipairs(ns.handlers[event]) do
        handler(...)
    end
end)

-- Forever rend certaines valeurs « secrètes » (position, orientation, vitesse… en combat ou en instance) :
-- les comparer ou calculer avec lève une erreur. Vrai si l'une des valeurs l'est.
function ns.IsSecret(...)
    if not issecretvalue then return false end
    for i = 1, select("#", ...) do
        if issecretvalue((select(i, ...))) then return true end
    end
    return false
end

-- Signaux internes entre modules (rafraîchir l'interface, etc.).
function ns.Listen(name, handler)
    ns.listeners[name] = ns.listeners[name] or {}
    table.insert(ns.listeners[name], handler)
end

function ns.Fire(name)
    for _, handler in ipairs(ns.listeners[name] or {}) do
        handler()
    end
end

-- Forever renvoie les zones en deux langues : « Bois de la Pénombre (Duskwood) ». On garde le français.
function ns.CleanZone(zone)
    if type(zone) ~= "string" then return zone end
    return (zone:gsub("%s*%b()%s*$", ""))
end

function ns.Zone()
    return ns.CleanZone(ns.Safe("zone", GetRealZoneText))
end

-- Forever change parfois l'API (ex. C_SkillInfo). Chaque morceau est protégé :
-- une fonction absente ne vide plus tout, et l'erreur reste lisible via /chill debug.
function ns.Safe(label, fn, fallback)
    local ok, result = pcall(fn)
    if ok then return result end
    if ns.Store and ns.Store.LogError then
        ns.Store.LogError(label, tostring(result))
    elseif ns.db then
        ns.db.errors = ns.db.errors or {}
        local list = ns.db.errors
        if #list >= 10 then table.remove(list, 1) end
        table.insert(list, { label = label, message = tostring(result), at = time() })
    end
    return fallback
end

-- Plan statique généré par sync.py (Plan.lua). Chillax_Sync reste facultatif (compatibilité ascendante).
ns.plan = Chillax_Plan or { phases = {}, decouvertes = {}, talentOrder = {} }
ns.sync = Chillax_Sync or { etapes = {} }
