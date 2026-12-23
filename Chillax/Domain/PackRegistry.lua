-- Chillax : registre dynamique de packs de données (compatible addons LoadOnDemand).
-- Permet à des packs externes (ex. Chillax_Data_Alliance, futur Chillax_Data_Horde) de se brancher
-- sans modifier le moteur.

local _, ns = ...

local packs = {}
local byId = {}

local function appendAll(target, extra)
    if type(extra) ~= "table" then return target end
    target = target or {}
    for _, item in ipairs(extra) do table.insert(target, item) end
    return target
end

local function mergeMap(target, extra)
    if type(extra) ~= "table" then return target end
    target = target or {}
    for k, v in pairs(extra) do target[k] = v end
    return target
end

local function applyPackData(data)
    if type(data) ~= "table" then return end
    local plan = ns.plan
    for _, key in ipairs({ "phases", "alternatives", "rapide", "decouvertes", "objectifs", "peche", "or", "vols" }) do
        if data[key] then plan[key] = appendAll(plan[key], data[key]) end
    end
    for _, key in ipairs({ "gisements", "talentOrders", "talentTrees" }) do
        if data[key] then plan[key] = mergeMap(plan[key], data[key]) end
    end
    if type(data.livres) == "table" and not plan.livres then
        plan.livres = data.livres
    end
end

-- Enregistre un pack de route/données. `manifest` : { id, version, faction, classes, locales, name }.
function ns.RegisterPack(manifest, data)
    if type(manifest) ~= "table" or not manifest.id then return false, "manifest invalide" end
    if byId[manifest.id] then return false, "pack déjà enregistré" end
    local entry = { manifest = manifest, data = data }
    byId[manifest.id] = entry
    table.insert(packs, entry)
    if manifest.builtin ~= true then
        applyPackData(data)
        if ns.Fire then ns.Fire("STATE_CHANGED") end
    end
    return true
end

function ns.Packs()
    local out = {}
    for _, entry in ipairs(packs) do table.insert(out, entry.manifest) end
    return out
end

function ns.PacksFor(faction, class)
    local out = {}
    for _, entry in ipairs(packs) do
        local m = entry.manifest
        local factionOk = not m.faction or not faction or m.faction == faction or m.faction == "Neutral"
        local classOk = true
        if type(m.classes) == "table" and #m.classes > 0 and class then
            classOk = false
            for _, c in ipairs(m.classes) do
                if c == class then classOk = true break end
            end
        end
        if factionOk and classOk then table.insert(out, m) end
    end
    return out
end

-- Charge les addons de données LoadOnDemand disponibles pour la faction du joueur.
function ns.LoadDataPacks(faction)
    local load = C_AddOns and C_AddOns.LoadAddOn or LoadAddOn
    if type(load) ~= "function" then return {} end
    faction = faction or (UnitFactionGroup and ns.Safe("faction", function() return (UnitFactionGroup("player")) end))
    local candidates = { "Chillax_Data_Professions", "Chillax_Data_Books" }
    if faction == "Alliance" then
        table.insert(candidates, "Chillax_Data_Alliance")
    elseif faction == "Horde" then
        table.insert(candidates, "Chillax_Data_Horde")
    end
    local loaded = {}
    for _, addonName in ipairs(candidates) do
        local ok = pcall(load, addonName)
        if ok then table.insert(loaded, addonName) end
    end
    return loaded
end

-- La version du .toc, le seul endroit où elle s'écrit.
local VERSION = ns.Safe("version", function() return C_AddOns.GetAddOnMetadata(ns.ADDON, "Version") end) or "?"

-- Enregistre le plan intégré comme pack de base Alliance.
ns.RegisterPack({
    id = "chillax-builtin-alliance",
    name = "Chillax Alliance (intégré)",
    version = VERSION,
    faction = "Alliance",
    classes = { "PALADIN", "PRIEST", "MAGE", "WARRIOR", "HUNTER", "ROGUE", "WARLOCK", "DRUID" },
    locales = { "frFR", "enUS" },
    builtin = true,
}, ns.plan)

-- API publique globale pour les addons de données externes (LoadOnDemand : Chillax_Data_Horde, etc.).
_G.ChillaxAPI = _G.ChillaxAPI or {}
_G.ChillaxAPI.Version = VERSION
_G.ChillaxAPI.RegisterPack = function(manifest, data)
    return ns.RegisterPack(manifest, data)
end
_G.ChillaxAPI.Packs = function()
    return ns.Packs()
end
_G.ChillaxAPI.PacksFor = function(faction, class)
    return ns.PacksFor(faction, class)
end

-- Charge automatiquement les packs externes correspondants à la faction au login.
if ns.On then
    ns.On("PLAYER_LOGIN", function()
        ns.LoadDataPacks()
    end)
end
