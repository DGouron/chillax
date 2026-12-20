-- Boutons des objets de quête à utiliser, en colonne contre le cadre de guidage.
-- Boutons sécurisés (seul moyen d'utiliser un objet d'un clic) : le jeu interdit de les changer, déplacer,
-- montrer ou cacher en combat. Ils dépendent de UIParent, pas du cadre de guidage, pour que celui-ci reste
-- libre de bouger et de se cacher en combat ; tout changement demandé en combat attend sa fin.

local _, ns = ...

local SIZE, GAP = 34, 4
local buttons = {}
local wanted, pending, signature = nil, false, nil

local function inCombat() return InCombatLockdown and InCombatLockdown() or false end

local function updateCooldown(button)
    local get = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if not (get and button.itemID and button.cooldown) then return end
    local ok, start, duration, enabled = pcall(get, button.itemID)
    if ok and type(duration) == "number" and duration > 0 and enabled ~= 0 and enabled ~= false then
        button.cooldown:SetCooldown(start, duration)
        button.cooldown:Show()
    else
        button.cooldown:Hide()
    end
end

local function questTitle(quest)
    if not (quest and C_QuestLog and C_QuestLog.GetTitleForQuestID) then return nil end
    local ok, title = pcall(C_QuestLog.GetTitleForQuestID, quest)
    return ok and title or nil
end

local function button(index)
    if buttons[index] then return buttons[index] end
    local b = CreateFrame("Button", "ChillaxQuestItem" .. index, UIParent, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:SetFrameStrata("MEDIUM")
    b:SetClampedToScreen(true)
    -- Comme Questie : le modèle sécurisé ne garde que la phase (appui ou relâche) que le jeu attend.
    b:RegisterForClicks("AnyUp", "AnyDown")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square")
    b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cooldown:SetAllPoints()
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.count:SetPoint("BOTTOMRIGHT", -2, 2)
    b:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.itemID) then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        if GameTooltip.SetItemByID then
            GameTooltip:SetItemByID(self.itemID)
        else
            GameTooltip:SetHyperlink("item:" .. self.itemID)
        end
        local title = questTitle(self.quest)
        if title then GameTooltip:AddLine("Pour : " .. title, 1, 0.82, 0) end
        GameTooltip:AddLine("Clic : utiliser", 0.6, 0.6, 0.64)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    b:Hide()
    buttons[index] = b
    return b
end

-- Colonne à gauche du cadre ; à droite s'il colle au bord gauche de l'écran. Coordonnées absolues :
-- s'ancrer au cadre le rendrait protégé à son tour.
local function place(b, index, anchor)
    b:ClearAllPoints()
    local left, top, right = anchor:GetLeft(), anchor:GetTop(), anchor:GetRight()
    local step = (index - 1) * (SIZE + GAP)
    if not (left and top) then
        b:SetPoint("CENTER", UIParent, "CENTER", 0, -step)
    elseif left > SIZE + GAP * 2 or not right then
        b:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left - GAP, top - step)
    else
        b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right + GAP, top - step)
    end
end

local function apply()
    pending = false
    local anchor = wanted and wanted.anchor
    local list = (anchor and anchor:IsShown()) and ns.QuestUseItems(wanted.quests) or {}
    local parts = { anchor and tostring(anchor:GetLeft()) or "-", anchor and tostring(anchor:GetTop()) or "-" }
    for _, item in ipairs(list) do table.insert(parts, item.id .. ":" .. (item.quest or 0) .. ":" .. (item.count or 1)) end
    local key = table.concat(parts, ",")
    if key == signature then return end
    signature = key
    for index = 1, math.max(#list, #buttons) do
        local item, b = list[index], buttons[index]
        if item then
            b = button(index)
            b.itemID, b.quest = item.id, item.quest
            b:SetAttribute("type", "item")
            b:SetAttribute("item", "item:" .. item.id)
            b.icon:SetTexture(item.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
            b.count:SetText((item.count or 1) > 1 and tostring(item.count) or "")
            place(b, index, anchor)
            updateCooldown(b)
            b:Show()
        elseif b then
            b:Hide()
            b:SetAttribute("item", nil)
            b.itemID, b.quest = nil, nil
        end
    end
end

-- Demande les boutons des quêtes données (ordre de priorité) à côté de `anchor` ; rien si anchor est caché.
function ns.QuestItemsUpdate(questIDs, anchor)
    if questIDs or anchor then wanted = { quests = questIDs, anchor = anchor } end
    if inCombat() then
        pending = true
        return
    end
    apply()
end

-- Les objets montrés (pour les tests).
function ns.QuestItemsShown()
    local out = {}
    for _, b in ipairs(buttons) do
        if b:IsShown() and b.itemID then table.insert(out, { id = b.itemID, quest = b.quest }) end
    end
    return out
end

ns.On("PLAYER_REGEN_ENABLED", function()
    if pending then
        signature = nil
        ns.Safe("objets de quête", apply)
    end
end)
ns.On("BAG_UPDATE_COOLDOWN", function()
    for _, b in ipairs(buttons) do
        if b:IsShown() then updateCooldown(b) end
    end
end)
ns.Listen("BAGS_CHANGED", function()
    if wanted then ns.Safe("objets de quête", ns.QuestItemsUpdate) end
end)
