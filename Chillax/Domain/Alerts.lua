-- Chillax : alertes élites/patrouilles (#6), rares à proximité (plaques/survol, sans TargetUnit)
-- et lookup des marchands à objets limités (#12).

local _, ns = ...

local function playerFaction()
    if type(UnitFactionGroup) == "function" then
        local ok, f = pcall(UnitFactionGroup, "player")
        if ok and (f == "Alliance" or f == "Horde") then return f end
    end
    return "Alliance"
end

local function norm(text)
    if ns.Normalize then return ns.Normalize(text or "") end
    return (tostring(text or ""):lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Élites et patrouilles Forever (#6) -----------------------------------------------------

function ns.DangerousInZone(mapId, faction)
    mapId = mapId or (ns.CurrentMap and ns.CurrentMap())
    faction = faction or playerFaction()
    local byFac = ns.DANGEROUS_MOBS and ns.DANGEROUS_MOBS[faction]
    return (byFac and mapId and byFac[mapId]) or {}
end

function ns.MatchDangerousMob(name, mapId, faction)
    if type(name) ~= "string" or name == "" then return nil end
    local wanted = norm(name)
    for _, mob in ipairs(ns.DangerousInZone(mapId, faction)) do
        if norm(mob.nom) == wanted then
            return mob
        end
    end
    return nil
end

-- Marchands à objets limités (#12) -------------------------------------------------------

function ns.LimitedVendorsInZone(mapId, faction)
    mapId = mapId or (ns.CurrentMap and ns.CurrentMap())
    faction = faction or playerFaction()
    local out = {}
    for _, v in ipairs(ns.LIMITED_VENDORS or {}) do
        if v.map == mapId and (v.faction == "Neutre" or v.faction == faction) then
            table.insert(out, v)
        end
    end
    return out
end

-- Alertes rares & dangers (100% compatibles Forever >= 1.15.8 : aucun TargetUnit) --------

local alerted = {}
local lastZone = nil

local function clearAlertsIfZoneChanged()
    local zone = ns.CurrentMap and ns.CurrentMap()
    if zone ~= lastZone then
        alerted = {}
        lastZone = zone
    end
end

local function shouldAlert()
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    local quiet = ns.Store and ns.Store.IsQuiet and ns.Store.IsQuiet() or false
    return (not ui or ui.reminders ~= false) and not quiet
end

local function alertMessage(text, urgent)
    if not shouldAlert() then return end
    print("|cffe2b657Chillax|r : " .. text)
    if urgent and PlaySound and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        pcall(PlaySound, SOUNDKIT.RAID_WARNING)
    end
end

function ns.CheckUnitAlert(unit)
    if type(unit) ~= "string" or type(UnitName) ~= "function" then return nil end
    clearAlertsIfZoneChanged()
    local okName, name = pcall(UnitName, unit)
    if not okName or type(name) ~= "string" or name == "" then return nil end
    if ns.IsSecret and ns.IsSecret(name) then return nil end
    if UnitIsDead and UnitIsDead(unit) then return nil end

    -- 1. Rare / Rare élite
    if type(UnitClassification) == "function" then
        local okCls, cls = pcall(UnitClassification, unit)
        if okCls and (cls == "rare" or cls == "rareelite") then
            local key = "rare:" .. norm(name)
            if not alerted[key] then
                alerted[key] = true
                local okLvl, lvl = pcall(UnitLevel, unit)
                local lvlText = (okLvl and type(lvl) == "number" and lvl > 0) and (" (niv. " .. lvl .. ")") or ""
                local msg = string.format("rare à proximité : %s%s !", name, lvlText)
                alertMessage(msg, true)
                return { kind = "rare", name = name, message = msg }
            end
            return nil
        end
    end

    -- 2. Élite / patrouille dangereuse Forever (#6)
    local danger = ns.MatchDangerousMob(name)
    if danger then
        local key = "danger:" .. norm(name)
        if not alerted[key] then
            alerted[key] = true
            local lvl = danger.min and (danger.max and danger.max ~= danger.min and (danger.min .. "-" .. danger.max) or tostring(danger.min))
            local detail = {}
            if lvl then table.insert(detail, "niv. " .. lvl) end
            if danger.cls and danger.cls ~= "Normal" then table.insert(detail, danger.cls) end
            if danger.mvt and danger.mvt ~= "Idle" then table.insert(detail, danger.mvt) end
            if danger.note then table.insert(detail, danger.note) end
            local msg = string.format("danger : %s (%s).", danger.nom, table.concat(detail, " · "))
            alertMessage(msg, danger.cls == "Elite")
            return { kind = "danger", name = danger.nom, message = msg }
        end
    end
    return nil
end

function ns.ResetUnitAlerts()
    alerted = {}
end

ns.On("NAME_PLATE_UNIT_ADDED", function(unit)
    ns.Safe("alerte unité", function() ns.CheckUnitAlert(unit) end)
end)
ns.On("UPDATE_MOUSEOVER_UNIT", function()
    ns.Safe("alerte survol", function() ns.CheckUnitAlert("mouseover") end)
end)
ns.On("PLAYER_TARGET_CHANGED", function()
    ns.Safe("alerte cible", function() ns.CheckUnitAlert("target") end)
end)
