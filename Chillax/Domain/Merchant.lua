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

-- Vente par petits lots : vendre tout le sac d'un coup fige le jeu.
local SELL_BATCH = 5
local SELL_DELAY = 0.25
local merchantOpen = false
local selling = 0

-- Vend tous les gris éligibles dans les sacs : un premier lot tout de suite, la suite toutes les SELL_DELAY s.
-- Renvoie le nombre et la valeur de ce qui part à la vente ; le chat annonce, à la fin, ce qui est vraiment parti.
function ns.SellJunk(silent)
    local queue, plannedCount, plannedCopper = {}, 0, 0
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        for slot = 1, bagSlots(bag) do
            local info = slotInfo(bag, slot)
            if info and ns.ShouldAutoSell(info) then
                table.insert(queue, { bag = bag, slot = slot, id = info.id })
                plannedCount = plannedCount + info.count
                plannedCopper = plannedCopper + itemSellPrice(info.id) * info.count
            end
        end
    end

    selling = selling + 1
    local run, index, soldCount, soldCopper = selling, 1, 0, 0
    local function report()
        local quiet = ns.Store and ns.Store.IsQuiet and ns.Store.IsQuiet() or false
        if soldCount == 0 or silent or quiet then return end
        print("|cffe2b657Chillax|r : " .. ns.T("merchant_sold_junk", soldCount, moneyText(soldCopper)))
    end
    local function sellBatch()
        for _ = 1, SELL_BATCH do
            local item = queue[index]
            if not item then break end
            index = index + 1
            -- La case a pu changer entre deux lots : on ne vend que le gris repéré au départ.
            local info = slotInfo(item.bag, item.slot)
            if info and info.id == item.id and ns.ShouldAutoSell(info) and sellSlot(item.bag, item.slot) then
                soldCount = soldCount + info.count
                soldCopper = soldCopper + itemSellPrice(info.id) * info.count
            end
        end
        if not queue[index] then return report() end
        C_Timer.After(SELL_DELAY, function()
            -- Marchand fermé, « utiliser » un objet l'équiperait au lieu de le vendre : on s'arrête là.
            if not merchantOpen or run ~= selling then return report() end
            ns.Safe("vente gris", sellBatch)
        end)
    end
    sellBatch()
    return plannedCount, plannedCopper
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

ns.On("MERCHANT_CLOSED", function() merchantOpen = false end)
ns.On("MERCHANT_SHOW", function()
    merchantOpen = true
    if ns.AutoSellEnabled() then
        ns.Safe("vente gris", function() ns.SellJunk(false) end)
    end
end)
