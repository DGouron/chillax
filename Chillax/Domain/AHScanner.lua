-- Chillax : scanner d'améliorations à l'Hôtel des Ventes (Forever, C_AuctionHouse.ReplicateItems).
-- Évalue les annonces via ns.EvaluateItemLink et renvoie les meilleures améliorations (+Δ / prix).

local _, ns = ...

local scanning = false

-- Trie et retourne les meilleures améliorations depuis une liste { { link, buyout, minLevel } }.
function ns.PickBestAHUpgrades(listings, limit, playerLevel, who)
    limit = limit or 5
    playerLevel = playerLevel or (UnitLevel and UnitLevel("player")) or 60
    local found = {}
    for _, item in ipairs(listings or {}) do
        if type(item.link) == "string" and type(item.buyout) == "number" and item.buyout > 0 then
            if not item.minLevel or item.minLevel <= playerLevel then
                local eval = ns.EvaluateItemLink and ns.EvaluateItemLink(item.link, who)
                if eval and not eval.equipped and eval.isUpgrade and (eval.delta or 0) > 0.05 then
                    local valueRatio = eval.delta / math.max(item.buyout / 10000, 0.01)
                    table.insert(found, {
                        link = item.link,
                        buyout = item.buyout,
                        delta = eval.delta,
                        spec = eval.spec,
                        slot = eval.slot,
                        equippedName = eval.equippedName,
                        ratio = valueRatio,
                    })
                end
            end
        end
    end
    table.sort(found, function(a, b)
        if a.delta ~= b.delta then return a.delta > b.delta end
        return a.buyout < b.buyout
    end)
    local out = {}
    for i = 1, math.min(limit, #found) do out[i] = found[i] end
    return out
end

local function processReplicate(limit)
    if not (C_AuctionHouse and C_AuctionHouse.GetNumReplicateItems and C_AuctionHouse.GetReplicateItemInfo) then
        return {}
    end
    local total = C_AuctionHouse.GetNumReplicateItems() or 0
    local listings = {}
    for i = 0, total - 1 do
        local ok, _, _, _, _, _, _, _, _, buyout = pcall(C_AuctionHouse.GetReplicateItemInfo, i)
        if ok and type(buyout) == "number" and buyout > 0 then
            local okL, link = pcall(C_AuctionHouse.GetReplicateItemLink, i)
            if okL and type(link) == "string" then
                local minLvl
                local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
                if type(get) == "function" then
                    local okI, _, _, _, _, req = pcall(get, link)
                    if okI and type(req) == "number" then minLvl = req end
                end
                table.insert(listings, { link = link, buyout = buyout, minLevel = minLvl })
            end
        end
    end
    return ns.PickBestAHUpgrades(listings, limit)
end

function ns.ScanAHUpgrades()
    if not (C_AuctionHouse and C_AuctionHouse.ReplicateItems) then
        return false, "api"
    end
    if C_AuctionHouse.IsThrottledMessageSystemReady and not C_AuctionHouse.IsThrottledMessageSystemReady() then
        return false, "cooldown"
    end
    scanning = true
    local ok = pcall(C_AuctionHouse.ReplicateItems)
    if not ok then
        scanning = false
        return false, "failed"
    end
    return true
end

ns.On("REPLICATE_ITEM_LIST_UPDATE", function()
    if not scanning then return end
    scanning = false
    local top = ns.Safe("scan HV", function() return processReplicate(5) end, {}) or {}
    if #top == 0 then
        print("|cffe2b657Chillax|r : aucune amélioration abordable trouvée à l'HV.")
        return
    end
    print(string.format("|cffe2b657Chillax|r : top %d amélioration(s) HV :", #top))
    for _, item in ipairs(top) do
        local gold = math.floor(item.buyout / 10000)
        local silver = math.floor((item.buyout % 10000) / 100)
        print(string.format("  • %s (+%.1f) — %d po %d pa", item.link, item.delta, gold, silver))
    end
end)
