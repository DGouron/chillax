-- Chillax : icône sur la meilleure récompense de quête (#1) — amélioration d'équipement
-- en priorité, ou meilleur prix de revente quand aucune récompense n'est une amélioration.

local _, ns = ...

local UPGRADE_ICON = "Interface\\Icons\\UI_Promotion_Icon"
local UPGRADE_FALLBACK = "↑"
local GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"

local rewardIcons = {}

local function ensureIcon(button, key)
    local id = key .. ":" .. tostring(button)
    if rewardIcons[id] then return rewardIcons[id] end
    local frame = CreateFrame("Frame", nil, button)
    frame:SetSize(18, 18)
    frame:SetPoint("TOPRIGHT", button, "TOPRIGHT", -2, -2)
    if button.GetFrameLevel then
        frame:SetFrameLevel(button:GetFrameLevel() + 4)
    end
    local bg = frame:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.06, 0.06, 0.08, 0.85)

    local tex = frame:CreateTexture(nil, "ARTWORK")
    tex:SetSize(14, 14)
    tex:SetPoint("CENTER")
    frame.tex = tex

    local label = frame:CreateFontString(nil, "OVERLAY")
    if label.SetFont and GameFontNormalSmall then
        local font = GameFontNormalSmall:GetFont()
        if font then label:SetFont(font, 12, "OUTLINE") end
    end
    label:SetPoint("CENTER", frame, "CENTER", 0, 0)
    frame.label = label

    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(self)
        if not (GameTooltip and self.tipText) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(self.tipText, self.tipR or 1, self.tipG or 0.82, self.tipB or 0)
        if self.tipSub then GameTooltip:AddLine(self.tipSub, 0.8, 0.8, 0.82, true) end
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    frame:Hide()
    rewardIcons[id] = frame
    return frame
end

local function hideAll(prefix)
    for id, frame in pairs(rewardIcons) do
        if id:sub(1, #prefix) == prefix then frame:Hide() end
    end
end

local function formatDelta(value)
    if not value then return "0" end
    local rounded = math.floor(value * 10 + 0.5) / 10
    if rounded == math.floor(rounded) then return string.format("%d", rounded) end
    return (string.format("%.1f", rounded):gsub("%.", ","))
end

local function formatGold(copper)
    copper = math.floor(copper or 0)
    local gold = math.floor(copper / 10000)
    local silver = math.floor((copper % 10000) / 100)
    if gold > 0 then return gold .. " po " .. silver .. " pa" end
    if silver > 0 then return silver .. " pa" end
    return (copper % 100) .. " pc"
end

local function choiceButton(prefix, index)
    return _G[prefix .. index]
end

local function updateRewards(isQuestLog)
    local prefix = isQuestLog and "QuestLogItem" or "QuestInfoRewardsFrameQuestInfoItem"
    hideAll(prefix)
    if not ns.EvaluateQuestChoices then return end
    local numChoices = isQuestLog
        and (GetNumQuestLogChoices and GetNumQuestLogChoices() or 0)
        or (GetNumQuestChoices and GetNumQuestChoices() or 0)
    if type(numChoices) ~= "number" or numChoices <= 1 then return end

    local result = ns.EvaluateQuestChoices(numChoices, isQuestLog)
    local targetIndex = result.bestUpgrade or result.bestSell
    if not targetIndex then return end
    local button = choiceButton(prefix, targetIndex)
    if not button then return end

    local icon = ensureIcon(button, prefix)
    if result.bestUpgrade then
        local eval = result.bestUpgradeEval
        local spec = (eval and eval.spec and ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[eval.spec]) or ""
        icon.tex:Hide()
        icon.label:SetText(UPGRADE_FALLBACK)
        icon.label:SetTextColor(0.32, 0.92, 0.45)
        icon.label:Show()
        icon.tipText = "Chillax — meilleure amélioration" .. (spec ~= "" and (" (" .. spec .. ")") or "")
        icon.tipSub = eval and eval.equippedScore ~= nil
            and ("+" .. formatDelta(eval.delta) .. " vs " .. (eval.equippedName or "équipé"))
            or ("+" .. formatDelta(eval and eval.score or 0) .. " (emplacement vide)")
        icon.tipR, icon.tipG, icon.tipB = 0.32, 0.92, 0.45
    else
        icon.label:Hide()
        icon.tex:SetTexture(GOLD_ICON)
        icon.tex:Show()
        icon.tipText = "Chillax — meilleure revente"
        icon.tipSub = formatGold(result.bestSellPrice) .. " au marchand (aucune amélioration détectée)."
        icon.tipR, icon.tipG, icon.tipB = 0.96, 0.78, 0.24
    end
    icon:Show()
end

function ns.RefreshQuestRewardIcons(isQuestLog)
    ns.Safe("récompenses quête", function() updateRewards(isQuestLog) end)
end

ns.On("QUEST_COMPLETE", function()
    if C_Timer and C_Timer.After then
        C_Timer.After(0.05, function() ns.RefreshQuestRewardIcons(false) end)
    else
        ns.RefreshQuestRewardIcons(false)
    end
end)
ns.On("QUEST_FINISHED", function() hideAll("QuestInfoRewardsFrameQuestInfoItem") end)
ns.On("PLAYER_LOGIN", function()
    if type(QuestLog_UpdateQuestDetails) == "function" then
        pcall(hooksecurefunc, "QuestLog_UpdateQuestDetails", function()
            ns.RefreshQuestRewardIcons(true)
        end)
    end
end)
