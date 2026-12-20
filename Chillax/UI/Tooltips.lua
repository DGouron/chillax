-- Chillax : infobulles enrichies (#8 amélioration d'équipement + métiers principaux + désenchantement + camelote).
-- Hook unique via TooltipDataProcessor.AddTooltipPostCall (avec repli OnTooltipSetItem).

local _, ns = ...

local function specLabel(spec)
    return (ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[spec]) or spec or ""
end

local function formatDelta(value)
    if not value then return "0" end
    local rounded = math.floor(value * 10 + 0.5) / 10
    if rounded == math.floor(rounded) then
        return string.format("%d", rounded)
    end
    return (string.format("%.1f", rounded):gsub("%.", ","))
end

-- Calcule les lignes Chillax à ajouter à une infobulle d'objet.
-- Renvoie une liste de { text, r, g, b }.
function ns.TooltipLinesForItem(link, itemId, quality)
    local lines = {}
    if not itemId and type(link) == "string" then
        itemId = tonumber(link:match("item:(%d+)"))
    end
    if type(quality) ~= "number" and itemId then
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if type(get) == "function" then
            local ok, _, _, q = pcall(get, link or itemId)
            if ok and type(q) == "number" then quality = q end
        end
    end

    -- 1. Amélioration d'équipement (#8)
    if type(link) == "string" and ns.EvaluateItemLink then
        local ok, eval = pcall(ns.EvaluateItemLink, link)
        if ok and eval and not eval.equipped then
            local spec = specLabel(eval.spec)
            if eval.equippedScore == nil then
                table.insert(lines, {
                    text = string.format("Chillax (%s) : +%s (%s)", spec, formatDelta(eval.score), ns.T("tip_empty_slot")),
                    r = 0.35, g = 0.88, b = 0.45,
                })
            elseif eval.delta and eval.delta > 0.05 then
                local vs = eval.equippedName and (" vs " .. eval.equippedName) or ""
                table.insert(lines, {
                    text = string.format("Chillax (%s) : +%s%s", spec, formatDelta(eval.delta), vs),
                    r = 0.35, g = 0.88, b = 0.45,
                })
            elseif eval.delta and eval.delta < -0.05 then
                table.insert(lines, {
                    text = string.format("Chillax (%s) : %s", spec, formatDelta(eval.delta)),
                    r = 0.72, g = 0.56, b = 0.54,
                })
            end
        end
    end

    -- 2. Utilité pour les métiers appris (principaux en priorité)
    if itemId and ns.ProfessionNeed then
        local ok, need = pcall(ns.ProfessionNeed, itemId)
        if ok and need and need.main then
            local main = need.main
            local target = (need.needNow and need.needNow > 0) and need.needNow or need.needTotal
            local bankPart = (need.haveBank and need.haveBank > 0) and ns.T("tip_prof_bank", need.haveBank) or ""
            local rawTotal = (need.rawBag or 0) + (need.rawBank or 0)
            local rawPart = (not need.isRaw and rawTotal > 0) and ns.T("tip_prof_raw", rawTotal) or ""
            local kindTag = need.primary and "" or ns.T("tip_prof_secondary")
            local counts = string.format("%d/%d%s%s", need.totalHave or 0, target, bankPart, rawPart)
            if need.state == "now" then
                table.insert(lines, {
                    text = string.format("%s%s (%s) : %s", main.skill, kindTag, ns.T("tip_prof_now"), counts),
                    r = 0.96, g = 0.78, b = 0.28,
                })
            elseif need.state == "ready" then
                table.insert(lines, {
                    text = string.format("%s%s (%s) : %s", main.skill, kindTag, ns.T("tip_prof_ready"), counts),
                    r = 0.35, g = 0.88, b = 0.45,
                })
            elseif need.state == "later" then
                table.insert(lines, {
                    text = string.format("%s%s (%s) : %s", main.skill, kindTag, ns.T("tip_prof_later"), counts),
                    r = 0.55, g = 0.78, b = 0.95,
                })
            elseif need.state == "surplus" then
                table.insert(lines, {
                    text = string.format("%s%s (%s) : %s — %s", main.skill, kindTag, ns.T("tip_prof_surplus"), counts, ns.T("tip_prof_sellable")),
                    r = 0.65, g = 0.64, b = 0.58,
                })
            end
        end
    end

    -- 3. Désenchantement
    if itemId and quality == 2 and ns.CanDisenchant then
        local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        if type(get) == "function" then
            local ok, _, _, q, itemLevel, _, _, _, _, _, _, _, classID = pcall(get, link or itemId)
            if ok and q == 2 then
                local fake = { quality = q, classID = classID, itemLevel = itemLevel }
                local okDe, can = pcall(ns.CanDisenchant, fake)
                if okDe and can then
                    table.insert(lines, {
                        text = ns.T("tip_disenchant"),
                        r = 0.48, g = 0.76, b = 1.0,
                    })
                end
            end
        end
    end

    -- 4. Camelote (#9)
    if quality == 0 and ns.AutoSellEnabled and ns.AutoSellEnabled() then
        table.insert(lines, {
            text = ns.T("tip_junk"),
            r = 0.62, g = 0.62, b = 0.64,
        })
    end

    return lines
end

local lastTip = {}

local function enrichTooltip(tooltip, itemLink, itemId)
    if not tooltip or not tooltip.AddLine then return end
    if ns.Store and ns.Store.UI and ns.Store.UI().tooltips == false then return end
    if not itemLink and tooltip.GetItem then
        local ok, _, link = pcall(tooltip.GetItem, tooltip)
        if ok then itemLink = link end
    end
    if not itemId and type(itemLink) == "string" then
        itemId = tonumber(itemLink:match("item:(%d+)"))
    end
    if not itemId and not itemLink then return end
    -- Évite les doublons si Blizzard appelle deux fois le hook pour le même affichage.
    local key = (itemLink or tostring(itemId)) .. ":" .. tostring(tooltip.NumLines and tooltip:NumLines() or 0)
    if lastTip[tooltip] == key then return end
    local lines = ns.TooltipLinesForItem(itemLink, itemId)
    if #lines == 0 then return end
    for _, line in ipairs(lines) do
        tooltip:AddLine(line.text, line.r, line.g, line.b, true)
    end
    lastTip[tooltip] = (itemLink or tostring(itemId)) .. ":" .. tostring(tooltip.NumLines and tooltip:NumLines() or 0)
    if tooltip.Show then pcall(tooltip.Show, tooltip) end
end

local hooked = false
local function setupTooltipHooks()
    if hooked then return end
    hooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tooltip, data)
            local itemId = data and data.id
            local link = data and data.hyperlink
            ns.Safe("infobulle", function() enrichTooltip(tooltip, link, itemId) end)
        end)
    else
        for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tip and tip.HookScript then
                pcall(tip.HookScript, tip, "OnTooltipSetItem", function(self)
                    ns.Safe("infobulle", function() enrichTooltip(self) end)
                end)
            end
        end
    end
    for _, tip in ipairs({ GameTooltip, ItemRefTooltip }) do
        if tip and tip.HookScript then
            pcall(tip.HookScript, tip, "OnTooltipCleared", function(self)
                lastTip[self] = nil
            end)
        end
    end
end

ns.On("PLAYER_LOGIN", setupTooltipHooks)
