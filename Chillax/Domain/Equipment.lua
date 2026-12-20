-- Chillax : lecture de l'équipement réellement porté et calcul du vrai gain (+Δ) d'une récompense.
-- Module de domaine pur : protégé par pcall, compatible WoW Forever (C_Item / GetItemStats).

local _, ns = ...

-- Correspondance libellé de slot (FR / EN) -> emplacements d'inventaire WoW.
local SLOT_IDS = {
    ["tête"] = { 1 }, ["tete"] = { 1 }, ["head"] = { 1 },
    ["cou"] = { 2 }, ["neck"] = { 2 },
    ["épaules"] = { 3 }, ["epaules"] = { 3 }, ["shoulder"] = { 3 },
    ["torse"] = { 5 }, ["chest"] = { 5 },
    ["taille"] = { 6 }, ["waist"] = { 6 },
    ["jambes"] = { 7 }, ["legs"] = { 7 },
    ["pieds"] = { 8 }, ["feet"] = { 8 },
    ["poignets"] = { 9 }, ["wrist"] = { 9 },
    ["mains"] = { 10 }, ["hands"] = { 10 },
    ["doigt"] = { 11, 12 }, ["anneau"] = { 11, 12 }, ["finger"] = { 11, 12 }, ["ring"] = { 11, 12 },
    ["bijou"] = { 13, 14 }, ["trinket"] = { 13, 14 },
    ["dos"] = { 15 }, ["cape"] = { 15 }, ["back"] = { 15 },
    ["une main"] = { 16 }, ["main droite"] = { 16 }, ["one-hand"] = { 16 }, ["main hand"] = { 16 },
    ["deux mains"] = { 16, 17, combined = true }, ["two-hand"] = { 16, 17, combined = true },
    ["main gauche"] = { 17 }, ["bouclier"] = { 17 }, ["off-hand"] = { 17 }, ["shield"] = { 17 },
    ["distance"] = { 18 }, ["baguette"] = { 18 }, ["ranged"] = { 18 }, ["wand"] = { 18 },
}

-- Clés Blizzard (GetItemStats) -> clés canoniques utilisées par GearAdvisor.
local BLIZZ_STAT = {
    ITEM_MOD_STAMINA_SHORT = "stamina",
    ITEM_MOD_STRENGTH_SHORT = "strength",
    ITEM_MOD_AGILITY_SHORT = "agility",
    ITEM_MOD_INTELLECT_SHORT = "intellect",
    ITEM_MOD_SPIRIT_SHORT = "spirit",
    ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "defense",
    ITEM_MOD_BLOCK_VALUE_SHORT = "block",
    ITEM_MOD_BLOCK_RATING_SHORT = "block",
    ITEM_MOD_SPELL_POWER_SHORT = "spell_power",
    ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "spell_power",
    ITEM_MOD_SPELL_HEALING_DONE_SHORT = "healing",
    ITEM_MOD_SHADOW_DAMAGE_SHORT = "shadow_power",
    ITEM_MOD_HOLY_DAMAGE_SHORT = "holy_power",
    ITEM_MOD_FIRE_DAMAGE_SHORT = "fire_power",
    ITEM_MOD_SPELL_HIT_RATING_SHORT = "spell_hit",
    ITEM_MOD_SPELL_CRIT_RATING_SHORT = "spell_crit",
    ITEM_MOD_HIT_RATING_SHORT = "hit",
    ITEM_MOD_CRIT_RATING_SHORT = "crit",
    ITEM_MOD_POWER_REGEN0_SHORT = "mp5",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "dps",
    RESISTANCE0_NAME = "armor",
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

ns.On("PLAYER_EQUIPMENT_CHANGED", function()
    equippedCache = nil
    ns.Fire("STATE_CHANGED")
end)
