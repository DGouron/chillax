-- Chillax : lecture de l'équipement réellement porté et calcul du vrai gain (+Δ) d'une récompense.
-- Module de domaine pur : protégé par pcall, compatible WoW Forever (C_Item / GetItemStats).

local _, ns = ...

-- Correspondance libellé de slot (FR / EN) -> emplacements d'inventaire WoW.
local SLOT_IDS = {
    ["tête"] = { 1 }, ["tete"] = { 1 }, ["head"] = { 1 },
    ["cou"] = { 2 }, ["neck"] = { 2 },
    ["épaules"] = { 3 }, ["epaules"] = { 3 }, ["shoulder"] = { 3 },
    ["torse"] = { 5 }, ["chest"] = { 5 }, ["robe"] = { 5 },
    ["taille"] = { 6 }, ["waist"] = { 6 },
    ["jambes"] = { 7 }, ["legs"] = { 7 },
    ["pieds"] = { 8 }, ["feet"] = { 8 },
    ["poignets"] = { 9 }, ["wrist"] = { 9 },
    ["mains"] = { 10 }, ["hands"] = { 10 },
    ["doigt"] = { 11, 12 }, ["anneau"] = { 11, 12 }, ["finger"] = { 11, 12 }, ["ring"] = { 11, 12 },
    ["bijou"] = { 13, 14 }, ["trinket"] = { 13, 14 },
    ["dos"] = { 15 }, ["cape"] = { 15 }, ["back"] = { 15 }, ["cloak"] = { 15 },
    ["une main"] = { 16 }, ["main droite"] = { 16 }, ["one-hand"] = { 16 }, ["main hand"] = { 16 },
    ["deux mains"] = { 16, 17, combined = true }, ["two-hand"] = { 16, 17, combined = true },
    ["main gauche"] = { 17 }, ["bouclier"] = { 17 }, ["off-hand"] = { 17 }, ["shield"] = { 17 }, ["holdable"] = { 17 },
    ["distance"] = { 18 }, ["baguette"] = { 18 }, ["ranged"] = { 18 }, ["wand"] = { 18 },
}

local EQUIP_LOC_SLOT = {
    INVTYPE_HEAD = "head",
    INVTYPE_NECK = "neck",
    INVTYPE_SHOULDER = "shoulder",
    INVTYPE_CHEST = "chest",
    INVTYPE_ROBE = "robe",
    INVTYPE_WAIST = "waist",
    INVTYPE_LEGS = "legs",
    INVTYPE_FEET = "feet",
    INVTYPE_WRIST = "wrist",
    INVTYPE_HAND = "hands",
    INVTYPE_FINGER = "finger",
    INVTYPE_TRINKET = "trinket",
    INVTYPE_CLOAK = "cloak",
    INVTYPE_WEAPON = "one-hand",
    INVTYPE_WEAPONMAINHAND = "main hand",
    INVTYPE_2HWEAPON = "two-hand",
    INVTYPE_WEAPONOFFHAND = "off-hand",
    INVTYPE_SHIELD = "shield",
    INVTYPE_HOLDABLE = "holdable",
    INVTYPE_RANGED = "ranged",
    INVTYPE_RANGEDRIGHT = "ranged",
    INVTYPE_THROWN = "ranged",
}

-- Clés Blizzard (GetItemStats) -> clés canoniques utilisées par GearAdvisor.
local BLIZZ_STAT = {
    ITEM_MOD_STAMINA_SHORT = "stamina",
    ITEM_MOD_STRENGTH_SHORT = "strength",
    ITEM_MOD_AGILITY_SHORT = "agility",
    ITEM_MOD_INTELLECT_SHORT = "intellect",
    ITEM_MOD_SPIRIT_SHORT = "spirit",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "defense",
    ITEM_MOD_DODGE_RATING_SHORT = "dodge",
    ITEM_MOD_PARRY_RATING_SHORT = "parry",
    ITEM_MOD_BLOCK_VALUE_SHORT = "block",
    ITEM_MOD_BLOCK_RATING_SHORT = "block",
    ITEM_MOD_ATTACK_POWER_SHORT = "attack_power",
    ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "attack_power",
    ITEM_MOD_SPELL_POWER_SHORT = "spell_power",
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "spell_power",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "healing",
    ITEM_MOD_SHADOW_DAMAGE_SHORT = "shadow_power",
    ITEM_MOD_SHADOW_DAMAGE_DONE_SHORT = "shadow_power",
    ITEM_MOD_HOLY_DAMAGE_SHORT = "holy_power",
    ITEM_MOD_HOLY_DAMAGE_DONE_SHORT = "holy_power",
    ITEM_MOD_FIRE_DAMAGE_SHORT = "fire_power",
    ITEM_MOD_FIRE_DAMAGE_DONE_SHORT = "fire_power",
    ITEM_MOD_FROST_DAMAGE_SHORT = "frost_power",
    ITEM_MOD_FROST_DAMAGE_DONE_SHORT = "frost_power",
    ITEM_MOD_NATURE_DAMAGE_SHORT = "nature_power",
    ITEM_MOD_NATURE_DAMAGE_DONE_SHORT = "nature_power",
    ITEM_MOD_ARCANE_DAMAGE_SHORT = "arcane_power",
    ITEM_MOD_ARCANE_DAMAGE_DONE_SHORT = "arcane_power",
    ITEM_MOD_SPELL_HIT_RATING_SHORT = "spell_hit",
    ITEM_MOD_SPELL_CRIT_RATING_SHORT = "spell_crit",
    ITEM_MOD_HIT_RATING_SHORT = "hit",
    ITEM_MOD_CRIT_RATING_SHORT = "crit",
    ITEM_MOD_HASTE_RATING_SHORT = "haste",
    ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
    ITEM_MOD_MANA_REGENERATION_SHORT = "mp5",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
    RESISTANCE0_NAME = "armor",
}

local ARMOR_SUBTYPE_LABEL = {
    [2] = "Cuir",
    [3] = "Mailles",
    [4] = "Plaque",
    [6] = "Bouclier",
}

local function readItemStats(link)
    if type(link) ~= "string" then return nil end
    local getter = (C_Item and C_Item.GetItemStats) or GetItemStats
    if type(getter) ~= "function" then return nil end
    local ok, raw = pcall(getter, link)
    if not ok or type(raw) ~= "table" then return nil end
    local stats = {}
    for key, value in pairs(raw) do
        local mapped = BLIZZ_STAT[key] or key
        if type(value) == "number" and value > 0 then
            stats[mapped] = (stats[mapped] or 0) + value
        end
    end
    return stats
end

local function readSlot(slotId)
    if type(GetInventoryItemLink) ~= "function" then return nil end
    local ok, link = pcall(GetInventoryItemLink, "player", slotId)
    if not ok or type(link) ~= "string" or link == "" then return nil end
    local name = link:match("%[(.-)%]") or link
    local itemId = tonumber(link:match("item:(%d+)"))
    local stats = readItemStats(link) or {}
    -- Détecte un bouclier équipé via GetItemInfoInstant si disponible (classID 4, subClassID 6).
    local kind
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(instant) == "function" then
        local okInst, _, _, _, equipLoc, _, classID, subClassID = pcall(instant, link)
        if okInst and (equipLoc == "INVTYPE_SHIELD" or (classID == 4 and subClassID == 6)) then
            kind = "Bouclier"
            stats.shield = stats.shield or 1
        end
    end
    return { slotId = slotId, id = itemId, link = link, name = name, type = kind, stats = stats }
end

local equippedCache

function ns.ClearEquipmentCache()
    equippedCache = nil
end

-- Instantané de l'équipement porté par le personnage connecté ({ [slotId] = { id, name, stats, ... } }).
function ns.Equipped()
    if equippedCache then return equippedCache end
    local out = {}
    for slotId = 1, 18 do
        local item = readSlot(slotId)
        if item then out[slotId] = item end
    end
    equippedCache = out
    return out
end

-- Renvoie le score actuellement porté pour un libellé de slot donné, et le nom de l'objet comparé.
function ns.EquippedSlotScore(slotLabel, class, spec, who)
    if type(slotLabel) ~= "string" then return nil, nil end
    local info = SLOT_IDS[slotLabel:lower()]
    if not info then return nil, nil end
    -- Un personnage hors ligne (ns.Other) n'a pas d'inventaire live inspectable.
    if who and who.current == false then return nil, nil end
    local eq = ns.Equipped()
    if info.combined then
        local total, names = 0, {}
        local foundAny = false
        for _, sid in ipairs(info) do
            local cur = eq[sid]
            if cur then
                foundAny = true
                local s = ns.ScoreItem and ns.ScoreItem(cur, class, spec) or 0
                total = total + s
                table.insert(names, cur.name)
            end
        end
        if not foundAny then return nil, nil end
        return total, table.concat(names, " + ")
    end
    -- Pour les slots doubles (Doigt, Bijou), on compare face au plus faible des deux.
    local weakestScore, weakestName
    for _, sid in ipairs(info) do
        local cur = eq[sid]
        if not cur then
            -- Un emplacement vide = score 0 (tout objet valide est une amélioration).
            if #info > 1 then return 0, nil end
            return nil, nil
        end
        local s = ns.ScoreItem and ns.ScoreItem(cur, class, spec) or 0
        if not weakestScore or s < weakestScore then
            weakestScore, weakestName = s, cur.name
        end
    end
    return weakestScore, weakestName
end

-- Calcule le vrai gain (+Δ) d'une récompense par rapport à ce que le joueur porte actuellement.
-- Renvoie : delta, candidateScore, equippedScore (nil si non inspecté), equippedName.
function ns.GearUpgradeDelta(reward, who)
    who = who or (ns.Me and ns.Me()) or {}
    if not ns.ScoreItem then return 0, 0, nil, nil end
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local spec = ns.GearSpec and ns.GearSpec(who) or "default"
    local candidateScore, ok = ns.ScoreItem(reward, class, spec, who.faction)
    if not ok or candidateScore <= 0 then return 0, 0, nil, nil end
    local eqScore, eqName = ns.EquippedSlotScore(reward.slot or reward.type, class, spec, who)
    if eqScore == nil then
        return candidateScore, candidateScore, nil, nil
    end
    return candidateScore - eqScore, candidateScore, eqScore, eqName
end

-- Évalue un lien d'objet réel (sac, infobulle, récompense de quête, marchand, HV) face à l'équipement porté.
-- Renvoie nil si l'objet n'est pas équipable ou n'a pas de stats exploitables.
function ns.EvaluateItemLink(link, who)
    if type(link) ~= "string" or link == "" then return nil end
    if ns.IsSecret and ns.IsSecret(link) then return nil end
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(instant) ~= "function" then return nil end
    local okInst, itemID, _, _, equipLoc, _, classID, subClassID = pcall(instant, link)
    if not okInst or not equipLoc or equipLoc == "" then return nil end
    local slotLabel = EQUIP_LOC_SLOT[equipLoc]
    if not slotLabel then return nil end
    -- Ignore les emplacements déjà équipés exactement (même lien) pour éviter un faux « +0 » ou une comparaison inutile.
    local stats = readItemStats(link) or {}
    local kind
    if equipLoc == "INVTYPE_SHIELD" or (classID == 4 and subClassID == 6) then
        kind = "Bouclier"
        stats.shield = stats.shield or 1
    elseif classID == 4 and ARMOR_SUBTYPE_LABEL[subClassID] then
        kind = ARMOR_SUBTYPE_LABEL[subClassID]
    end
    local eqInfo = SLOT_IDS[slotLabel]
    if eqInfo and not (who and who.current == false) then
        local eq = ns.Equipped()
        for _, sid in ipairs(eqInfo) do
            if eq[sid] and eq[sid].link == link then
                return { equipped = true, slot = slotLabel, id = itemID }
            end
        end
    end
    local candidate = { id = itemID, link = link, slot = slotLabel, type = kind, stats = stats }
    local delta, score, eqScore, eqName = ns.GearUpgradeDelta(candidate, who)
    if score <= 0 then return nil end
    local spec = ns.GearSpec and ns.GearSpec(who) or "default"
    return {
        id = itemID,
        link = link,
        slot = slotLabel,
        type = kind,
        spec = spec,
        delta = delta,
        score = score,
        equippedScore = eqScore,
        equippedName = eqName,
        isUpgrade = eqScore == nil or delta > 0.05,
    }
end

-- Compare les choix de récompense d'une quête (fenêtre de rendu ou journal).
-- Renvoie { bestUpgrade, bestUpgradeEval, bestSell, bestSellPrice, choices }.
function ns.EvaluateQuestChoices(numChoices, isQuestLog, who)
    local out = { choices = {}, bestUpgrade = nil, bestUpgradeEval = nil, bestSell = nil, bestSellPrice = 0 }
    if type(numChoices) ~= "number" or numChoices <= 0 then return out end
    local linkFn = isQuestLog and GetQuestLogItemLink or GetQuestItemLink
    local infoFn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(linkFn) ~= "function" then return out end
    local bestDelta = 0.05
    for index = 1, numChoices do
        local ok, link = pcall(linkFn, "choice", index)
        if ok and type(link) == "string" and link ~= "" then
            local sellPrice = 0
            if type(infoFn) == "function" then
                local okInfo, _, _, _, _, _, _, _, _, _, _, price = pcall(infoFn, link)
                if okInfo and type(price) == "number" and price > 0 then sellPrice = price end
            end
            local eval = ns.EvaluateItemLink(link, who)
            out.choices[index] = { index = index, link = link, eval = eval, sellPrice = sellPrice }
            if sellPrice > out.bestSellPrice then
                out.bestSellPrice = sellPrice
                out.bestSell = index
            end
            if eval and not eval.equipped and eval.isUpgrade and eval.delta > bestDelta then
                bestDelta = eval.delta
                out.bestUpgrade = index
                out.bestUpgradeEval = eval
            end
        end
    end
    return out
end

ns.On("PLAYER_EQUIPMENT_CHANGED", function()
    equippedCache = nil
    ns.Fire("STATE_CHANGED")
end)
