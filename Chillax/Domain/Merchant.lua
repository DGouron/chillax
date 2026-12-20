-- Chillax : vente automatique de la camelote (#9) et garde-fou composants de métiers.
-- Module de domaine pur : ne vend jamais qu'un objet gris (qualité 0) avec un prix > 0,
-- et protège tout objet réclamé par un métier appris (ns.ProfessionNeed).

local _, ns = ...

local function moneyText(copper)
    copper = math.floor(copper or 0)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    local pc = copper % 100
    local parts = {}
    if gold > 0 then table.insert(parts, gold .. " po") end
    if silver > 0 or gold > 0 then table.insert(parts, silver .. " pa") end
    table.insert(parts, pc .. " pc")
    return table.concat(parts, " ")
end

local function bagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function slotInfo(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info and info.itemID then
            return {
                id = info.itemID,
                count = info.stackCount or 1,
                quality = info.quality,
                locked = info.isLocked,
                hasNoValue = info.hasNoValue,
                link = info.hyperlink,
            }
        end
        return nil
    end
    if not GetContainerItemInfo then return nil end
    local _, count, locked, quality, _, _, link, _, hasNoValue, id = GetContainerItemInfo(bag, slot)
    if not id then return nil end
    return { id = id, count = count or 1, quality = quality, locked = locked, hasNoValue = hasNoValue, link = link }
end

local function itemSellPrice(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return 0 end
    local ok, _, _, _, _, _, _, _, _, _, _, sellPrice = pcall(get, id)
    return ok and type(sellPrice) == "number" and sellPrice or 0
end

local function sellSlot(bag, slot)
    if C_Container and C_Container.UseContainerItem then
        return pcall(C_Container.UseContainerItem, bag, slot)
    end
    if type(UseContainerItem) == "function" then
        return pcall(UseContainerItem, bag, slot)
    end
    return false
end

function ns.AutoSellEnabled()
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    if not ui then return true end
    return ui.autoSell ~= false
end

function ns.SetAutoSell(enabled)
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    if not ui then return false end
    ui.autoSell = enabled and true or false
    ns.Fire("STATE_CHANGED")
    return true
end

-- Renvoie true uniquement si l'objet est de la camelote vendable sans risque :
-- qualité 0 (gris), prix > 0, non verrouillé, non réclamé par un métier appris.
function ns.ShouldAutoSell(info)
    if type(info) ~= "table" or not info.id then return false end
    if info.quality ~= 0 then return false end
    if info.locked or info.hasNoValue then return false end
    -- Garde-fou : si un métier du plan réclame cet itemID, on ne le vend jamais.
    if ns.ProfessionNeed then
        local need = ns.ProfessionNeed(info.id)
        if need and need.state ~= "surplus" then return false end
    end
    local price = info.sellPrice
    if price == nil then price = itemSellPrice(info.id) end
    return type(price) == "number" and price > 0
end

-- Vend tous les gris éligibles dans les sacs. Renvoie count, totalCopper.
function ns.SellJunk(silent)
    local soldCount, totalCopper = 0, 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local slots = bagSlots(bag)
        for slot = 1, slots do
            local info = slotInfo(bag, slot)
            if info then
                info.sellPrice = itemSellPrice(info.id)
                if ns.ShouldAutoSell(info) then
                    local ok = sellSlot(bag, slot)
                    if ok then
                        local qty = info.count or 1
                        soldCount = soldCount + qty
                        totalCopper = totalCopper + info.sellPrice * qty
                    end
                end
            end
        end
    end
    if soldCount > 0 and not silent then
        local quiet = ns.Store and ns.Store.IsQuiet and ns.Store.IsQuiet() or false
        if not quiet then
            print("|cffe2b657Chillax|r : " .. ns.T("merchant_sold_junk", soldCount, moneyText(totalCopper)))
        end
    end
    return soldCount, totalCopper
end

-- Renvoie la liste des emplacements du marchand ouvert qui vendent un composant manquant
-- pour un métier appris (priorité aux métiers principaux et à l'étape en cours).
function ns.MerchantNeeds()
    local out = {}
    if type(GetMerchantNumItems) ~= "function" or type(GetMerchantItemLink) ~= "function" then
        return out
    end
    local okNum, num = pcall(GetMerchantNumItems)
    if not okNum or type(num) ~= "number" or num <= 0 then return out end
    for index = 1, num do
        local okLink, link = pcall(GetMerchantItemLink, index)
        local itemId = okLink and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if itemId and ns.ProfessionNeed then
            local need = ns.ProfessionNeed(itemId)
            if need and (need.state == "now" or need.state == "later") then
                out[index] = need
            end
        end
    end
    return out
end

ns.On("MERCHANT_SHOW", function()
    if ns.AutoSellEnabled() then
        ns.Safe("vente gris", function() ns.SellJunk(false) end)
    end
end)
