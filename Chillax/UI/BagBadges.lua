-- Chillax : badges visuels sur les emplacements de sac et de marchand
-- (composants de métiers principaux/secondaires, désenchantement, camelote / surplus).

local _, ns = ...

local BADGE_STYLE = {
    now        = { color = { 0.96, 0.78, 0.24 }, border = true,  glyph = "★", size = 10 },
    ready      = { color = { 0.32, 0.90, 0.45 }, border = true,  glyph = "✓", size = 10 },
    later      = { color = { 0.45, 0.75, 0.95 }, border = false, glyph = "●", size = 8 },
    secondary  = { color = { 0.56, 0.78, 0.60 }, border = false, glyph = "●", size = 7 },
    disenchant = { color = { 0.42, 0.72, 1.00 }, border = false, glyph = "◆", size = 8 },
    surplus    = { color = { 0.66, 0.64, 0.58 }, border = false, glyph = "○", size = 8 },
    junk       = { color = { 0.72, 0.70, 0.66 }, border = false, glyph = "●", size = 7 },
}

function ns.BagBadgesEnabled()
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    if not ui then return true end
    return ui.bagBadges ~= false
end

function ns.SetBagBadges(enabled)
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    if not ui then return false end
    ui.bagBadges = enabled and true or false
    ns.Fire("STATE_CHANGED")
    if ns.RefreshBagBadges then ns.Safe("badges sacs", ns.RefreshBagBadges) end
    return true
end

-- Détermine le type de badge à afficher pour un objet ({ id, quality, classID, itemLevel }).
-- Renvoie nil ou un des codes de BADGE_STYLE.
function ns.ItemBadgeKind(item)
    if type(item) ~= "table" or not item.id then return nil end
    if ns.ProfessionNeed then
        local need = ns.ProfessionNeed(item.id)
        if need then
            if need.state == "surplus" then return "surplus" end
            if not need.primary then return "secondary" end
            return need.state
        end
    end
    if item.quality == 2 and ns.CanDisenchant and ns.CanDisenchant(item) then
        return "disenchant"
    end
    if item.quality == 0 then
        return "junk"
    end
    return nil
end

local function ensureBadge(button)
    if button.ChillaxBadge then return button.ChillaxBadge end
    local frame = CreateFrame("Frame", nil, button)
    frame:SetAllPoints(button)
    if button.GetFrameLevel then
        frame:SetFrameLevel(button:GetFrameLevel() + 3)
    end
    local dot = frame:CreateFontString(nil, "OVERLAY")
    if dot.SetFont and GameFontNormalSmall then
        local font = GameFontNormalSmall:GetFont()
        if font then dot:SetFont(font, 11, "OUTLINE") end
    end
    dot:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
    frame.dot = dot

    local border = frame:CreateTexture(nil, "OVERLAY")
    border:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    if border.SetBlendMode then border:SetBlendMode("ADD") end
    border:SetPoint("CENTER", frame, "CENTER", 0, 0)
    if button.GetWidth and button:GetWidth() and button:GetWidth() > 0 then
        local size = button:GetWidth() * 1.55
        border:SetSize(size, size)
    end
    border:Hide()
    frame.border = border

    button.ChillaxBadge = frame
    return frame
end

local function applyBadge(button, kind)
    if not button then return end
    if not kind or not ns.BagBadgesEnabled() then
        if button.ChillaxBadge then button.ChillaxBadge:Hide() end
        return
    end
    local style = BADGE_STYLE[kind]
    if not style then return end
    local badge = ensureBadge(button)
    local c = style.color
    if badge.dot then
        badge.dot:SetText(style.glyph)
        badge.dot:SetTextColor(c[1], c[2], c[3])
    end
    if badge.border then
        if style.border then
            badge.border:SetVertexColor(c[1], c[2], c[3], 0.65)
            badge.border:Show()
        else
            badge.border:Hide()
        end
    end
    badge:Show()
end

local function bagItemMeta(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if not (info and info.itemID) then return nil end
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local classID, itemLevel
        if type(get) == "function" then
            local ok, _, _, _, ilvl, _, _, _, _, _, _, _, cid = pcall(get, info.itemID)
            if ok then itemLevel, classID = ilvl, cid end
        end
        return { id = info.itemID, quality = info.quality, classID = classID, itemLevel = itemLevel }
    end
    if not GetContainerItemInfo then return nil end
    local _, _, _, quality, _, _, _, _, _, id = GetContainerItemInfo(bag, slot)
    if not id then return nil end
    return { id = id, quality = quality }
end

local function updateContainerButton(button, bag, slot)
    if not button or bag == nil or slot == nil then return end
    if not ns.BagBadgesEnabled() then return applyBadge(button, nil) end
    local meta = bagItemMeta(bag, slot)
    applyBadge(button, meta and ns.ItemBadgeKind(meta) or nil)
end

local function updateContainerFrame(frame)
    if not frame then return end
    if frame.EnumerateValidItems then
        for _, button in frame:EnumerateValidItems() do
            local bag = button.GetBagID and button:GetBagID()
            local slot = button.GetID and button:GetID()
            if bag ~= nil and slot ~= nil then
                updateContainerButton(button, bag, slot)
            end
        end
        return
    end
    local name = frame.GetName and frame:GetName()
    local bag = frame.GetID and frame:GetID()
    local size = frame.size or 0
    if not (name and bag ~= nil and size > 0) then return end
    for index = 1, size do
        local button = _G[name .. "Item" .. index]
        if button then
            local slot = button.GetID and button:GetID() or (size - index + 1)
            updateContainerButton(button, bag, slot)
        end
    end
end

local function updateMerchantFrame()
    if not (ns.BagBadgesEnabled() and ns.MerchantNeeds) then return end
    local needs = ns.MerchantNeeds()
    local perPage = MERCHANT_ITEMS_PER_PAGE or 10
    local page = MerchantFrame and MerchantFrame.page or 1
    for i = 1, perPage do
        local index = (page - 1) * perPage + i
        local button = _G["MerchantItem" .. i .. "ItemButton"]
        if button then
            local need = needs[index]
            local kind = need and (need.primary and need.state or "secondary") or nil
            applyBadge(button, kind)
        end
    end
end

function ns.RefreshBagBadges()
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags:IsShown() then
        updateContainerFrame(ContainerFrameCombinedBags)
    end
    local count = NUM_CONTAINER_FRAMES or 13
    for i = 1, count do
        local frame = _G["ContainerFrame" .. i]
        if frame and frame:IsShown() then
            updateContainerFrame(frame)
        end
    end
    if MerchantFrame and MerchantFrame:IsShown() then
        updateMerchantFrame()
    end
end

local hooked = false
local function setupBagBadgeHooks()
    if hooked then return end
    hooked = true
    if ContainerFrameCombinedBags and ContainerFrameCombinedBags.UpdateItems then
        pcall(hooksecurefunc, ContainerFrameCombinedBags, "UpdateItems", updateContainerFrame)
    end
    if type(ContainerFrame_Update) == "function" then
        pcall(hooksecurefunc, "ContainerFrame_Update", updateContainerFrame)
    end
    if type(MerchantFrame_UpdateMerchantInfo) == "function" then
        pcall(hooksecurefunc, "MerchantFrame_UpdateMerchantInfo", updateMerchantFrame)
    end
    -- Adaptateur léger Bagnon si présent.
    if Bagnon and Bagnon.Item and Bagnon.Item.Update then
        pcall(hooksecurefunc, Bagnon.Item, "Update", function(button)
            local bag = button.GetBag and button:GetBag()
            local slot = button.GetID and button:GetID()
            if bag ~= nil and slot ~= nil then
                updateContainerButton(button, bag, slot)
            end
        end)
    end
end

ns.On("PLAYER_LOGIN", setupBagBadgeHooks)
-- Sacs, banque et état changent souvent ensemble : une seule relecture des badges pour tous.
local badgesQueued = false
local function queueBadges()
    if badgesQueued then return end
    badgesQueued = true
    C_Timer.After(0.1, function()
        badgesQueued = false
        ns.Safe("badges sacs", ns.RefreshBagBadges)
    end)
end
for _, signal in ipairs({ "BAGS_CHANGED", "BANK_CHANGED", "STATE_CHANGED" }) do ns.Listen(signal, queueBadges) end
ns.On("MERCHANT_SHOW", function() ns.Safe("badges marchand", updateMerchantFrame) end)
