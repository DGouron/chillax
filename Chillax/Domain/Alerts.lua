-- Chillax : alertes élites/patrouilles (#6), rares à proximité (plaques/survol, sans TargetUnit)
-- et lookup des marchands à objets limités (#12).
-- Correspondance prioritaire par npcID (extrait de UnitGUID) : fonctionne en FR et en EN.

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

local function guidNpcId(unit)
    if type(UnitGUID) ~= "function" then return nil end
    local ok, guid = pcall(UnitGUID, unit)
    if not ok or type(guid) ~= "string" then return nil end
    if ns.IsSecret and ns.IsSecret(guid) then return nil end
    -- Format standard WoW : "Creature-0-XXXX-XXXX-XXXX-<npcID>-XXXX"
    local kind, _, _, _, _, npcId = guid:match("^(%a+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)%-(%d+)")
    if (kind == "Creature" or kind == "Vehicle") and npcId then
        return tonumber(npcId)
    end
    return nil
end

ns.GuidNpcId = guidNpcId

-- Élites, rares et patrouilles Forever (#6) -----------------------------------------------

function ns.DangerousInZone(mapId)
    mapId = mapId or (ns.CurrentMap and ns.CurrentMap())
    return (ns.DANGEROUS_BY_MAP and mapId and ns.DANGEROUS_BY_MAP[mapId]) or {}
end

function ns.MatchDangerousNpc(npcId, name, mapId)
    if type(npcId) == "number" and ns.DANGEROUS_BY_ID and ns.DANGEROUS_BY_ID[npcId] then
        return ns.DANGEROUS_BY_ID[npcId]
    end
    if type(name) ~= "string" or name == "" then return nil end
    local wanted = norm(name)
    for _, mob in ipairs(ns.DangerousInZone(mapId)) do
        if norm(mob.nom) == wanted then
            return mob
        end
    end
    return nil
end

-- Marchands à objets limités (#12) — découverts automatiquement en jeu ------------------
-- Aucune base tierce : chaque marchand dont un article a un stock limité (numAvailable >= 0)
-- est mémorisé localement dans ChillaxDB.limitedVendors lors de MERCHANT_SHOW.

local function vendorStore()
    local db = ns.Store and ns.Store.DB and ns.Store.DB()
    if not db then return nil end
    db.limitedVendors = db.limitedVendors or {}
    return db.limitedVendors
end

function ns.RecordLimitedVendor(mapId, name, x, y, itemIds, faction)
    if not (mapId and name and type(itemIds) == "table" and #itemIds > 0) then return false end
    local store = vendorStore()
    if not store then return false end
    local key = mapId .. ":" .. norm(name)
    local entry = store[key] or {
        map = mapId,
        nom = name,
        x = x and (math.floor(x * 10 + 0.5) / 10) or nil,
        y = y and (math.floor(y * 10 + 0.5) / 10) or nil,
        kind = "limite",
        faction = faction or playerFaction(),
        items = {},
    }
    local seen = {}
    for _, id in ipairs(entry.items) do seen[id] = true end
    for _, id in ipairs(itemIds) do
        if type(id) == "number" and not seen[id] then
            seen[id] = true
            table.insert(entry.items, id)
        end
    end
    store[key] = entry
    return true
end

function ns.ScanMerchantLimitedStock()
    if type(GetMerchantNumItems) ~= "function" then return 0 end
    local okN, num = pcall(GetMerchantNumItems)
    if not okN or type(num) ~= "number" or num <= 0 then return 0 end
    local limited = {}
    for i = 1, num do
        local numAvail
        if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
            local okI, info = pcall(C_MerchantFrame.GetItemInfo, i)
            if okI and type(info) == "table" then numAvail = info.numAvailable end
        elseif type(GetMerchantItemInfo) == "function" then
            local okI, _, _, _, _, avail = pcall(GetMerchantItemInfo, i)
            if okI then numAvail = avail end
        end
        -- numAvailable == -1 signifie stock illimité ; >= 0 signifie stock limité !
        if type(numAvail) == "number" and numAvail >= 0 then
            local okL, link = pcall(GetMerchantItemLink, i)
            local itemId = okL and type(link) == "string" and tonumber(link:match("item:(%d+)"))
            if itemId then table.insert(limited, itemId) end
        end
    end
    if #limited == 0 then return 0 end
    local pos = ns.PlayerSpot and ns.PlayerSpot()
    local mapId = (pos and pos.map) or (ns.CurrentMap and ns.CurrentMap())
    local npcName = type(UnitName) == "function" and select(2, pcall(UnitName, "npc")) or nil
    if not npcName or npcName == "" then npcName = "Marchand" end
    if ns.RecordLimitedVendor(mapId, npcName, pos and pos.x, pos and pos.y, limited) then
        return #limited
    end
    return 0
end

function ns.LimitedVendorsInZone(mapId, faction)
    mapId = mapId or (ns.CurrentMap and ns.CurrentMap())
    faction = faction or playerFaction()
    local out = {}
    local store = vendorStore()
    if store then
        for _, v in pairs(store) do
            if v.map == mapId and (v.faction == "Neutre" or v.faction == faction) then
                table.insert(out, v)
            end
        end
    end
    table.sort(out, function(a, b) return (a.nom or "") < (b.nom or "") end)
    return out
end

ns.On("MERCHANT_SHOW", function()
    ns.Safe("marchands limités", ns.ScanMerchantLimitedStock)
end)

-- Alertes rares & dangers (compatibles Forever >= 1.15.8 : aucun TargetUnit) --------------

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

local function clsLabel(cls)
    if cls == "Elite" then return ns.T("cls_elite") end
    if cls == "Rare" then return ns.T("cls_rare") end
    if cls == "RareElite" then return ns.T("cls_rare_elite") end
    return cls
end

function ns.CheckUnitAlert(unit)
    if type(unit) ~= "string" or type(UnitName) ~= "function" then return nil end
    clearAlertsIfZoneChanged()
    local okName, name = pcall(UnitName, unit)
    if not okName or type(name) ~= "string" or name == "" then return nil end
    if ns.IsSecret and ns.IsSecret(name) then return nil end
    if UnitIsDead and UnitIsDead(unit) then return nil end

    local npcId = guidNpcId(unit)
    local alertKey = npcId and ("id:" .. npcId) or ("name:" .. norm(name))

    -- 1. Rare / Rare élite (lu en direct sur l'unité : fonctionne toutes langues)
    if type(UnitClassification) == "function" then
        local okCls, cls = pcall(UnitClassification, unit)
        if okCls and (cls == "rare" or cls == "rareelite") then
            if not alerted[alertKey] then
                alerted[alertKey] = true
                local okLvl, lvl = pcall(UnitLevel, unit)
                local lvlText = (okLvl and type(lvl) == "number" and lvl > 0) and (" (" .. ns.T("stats_lvl_prefix", lvl) .. ")") or ""
                local msg = ns.T("alert_rare", name, lvlText)
                alertMessage(msg, true)
                return { kind = "rare", id = npcId, name = name, message = msg }
            end
            return nil
        end
    end

    -- 2. Élite / patrouille connue (priorité npcID, repli nom)
    local danger = ns.MatchDangerousNpc(npcId, name)
    if danger and not alerted[alertKey] then
        alerted[alertKey] = true
        local lvl = danger.min and (danger.max and danger.max ~= danger.min and (danger.min .. "-" .. danger.max) or tostring(danger.min))
        local detail = {}
        if lvl and danger.min > 0 then table.insert(detail, (ns.T("stats_lvl_prefix", danger.min):gsub(tostring(danger.min) .. "$", lvl))) end
        if danger.cls then table.insert(detail, clsLabel(danger.cls)) end
        if danger.patrol then table.insert(detail, ns.T("alert_patrol")) end
        local msg = ns.T("alert_danger", name, table.concat(detail, " · "))
        alertMessage(msg, danger.cls == "Elite" or danger.cls == "RareElite")
        return { kind = "danger", id = danger.id, name = name, message = msg }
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
