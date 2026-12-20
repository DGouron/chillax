-- Chillax : optimisation d'équipement par classe et spécialisation (livres + récompenses de route).
-- Module de domaine pur : aucune dépendance UI, supporte les clés de stats FR et EN.

local _, ns = ...

-- Qui peut porter quel type d'arme/armure restreint.
ns.GEAR_PORT = {
    Bouclier = { PALADIN = true, WARRIOR = true, SHAMAN = true },
    Shield = { PALADIN = true, WARRIOR = true, SHAMAN = true },
    Arc = { WARRIOR = true, HUNTER = true, ROGUE = true },
    Bow = { WARRIOR = true, HUNTER = true, ROGUE = true },
    Plaque = { PALADIN = true, WARRIOR = true },
    Plate = { PALADIN = true, WARRIOR = true },
    Mailles = { PALADIN = true, WARRIOR = true, HUNTER = true, SHAMAN = true },
    Mail = { PALADIN = true, WARRIOR = true, HUNTER = true, SHAMAN = true },
    Cuir = { DRUID = true, ROGUE = true, HUNTER = true, SHAMAN = true, PALADIN = true, WARRIOR = true },
    Leather = { DRUID = true, ROGUE = true, HUNTER = true, SHAMAN = true, PALADIN = true, WARRIOR = true },
}

-- Synonymes FR / EN -> clé canonique interne.
local STAT_ALIAS = {
    ["défense"] = "defense", ["defense"] = "defense",
    ["endurance"] = "stamina", ["stamina"] = "stamina",
    ["bouclier"] = "shield", ["shield"] = "shield",
    ["bloquer"] = "block", ["block"] = "block", ["block value"] = "block",
    ["force"] = "strength", ["strength"] = "strength",
    ["agilité"] = "agility", ["agilite"] = "agility", ["agility"] = "agility",
    ["armure"] = "armor", ["armor"] = "armor",
    ["intelligence"] = "intellect", ["intellect"] = "intellect",
    ["esprit"] = "spirit", ["spirit"] = "spirit",
    ["soins"] = "healing", ["healing"] = "healing",
    ["puissance des sorts"] = "spell_power", ["spell power"] = "spell_power",
    ["dégâts des sorts"] = "spell_power", ["degats des sorts"] = "spell_power", ["spell damage"] = "spell_power",
    ["dégâts d'ombre"] = "shadow_power", ["degats d'ombre"] = "shadow_power", ["shadow damage"] = "shadow_power", ["shadow power"] = "shadow_power",
    ["dégâts du sacré"] = "holy_power", ["degats du sacre"] = "holy_power", ["holy damage"] = "holy_power",
    ["dégâts de feu"] = "fire_power", ["degats de feu"] = "fire_power", ["fire damage"] = "fire_power",
    ["toucher des sorts"] = "spell_hit", ["spell hit"] = "spell_hit",
    ["critique des sorts"] = "spell_crit", ["spell crit"] = "spell_crit",
    ["toucher"] = "hit", ["hit"] = "hit",
    ["critique"] = "crit", ["crit"] = "crit",
    ["mp5"] = "mp5", ["mana"] = "mp5",
    ["dps"] = "dps",
}

local function canonicalStat(stat)
    if type(stat) ~= "string" then return nil end
    local lowered = stat:lower()
    return STAT_ALIAS[lowered] or lowered
end

-- Spécialisation par défaut pour le leveling / la découverte.
ns.GEAR_DEFAULT_SPEC = {
    PALADIN = "protection",
    PRIEST = "shadow",
    WARRIOR = "arms",
    MAGE = "frost",
    HUNTER = "beastmastery",
    ROGUE = "combat",
}

-- Libellés affichables par spécialisation.
ns.GEAR_SPEC_LABEL = {
    protection = "Protection",
    retribution = "Vindicte",
    holy = "Sacré",
    shadow = "Ombre",
    discipline = "Discipline",
    frost = "Givre",
    arms = "Armes",
}

-- Poids canoniques par classe -> spécialisation.
ns.STAT_WEIGHTS = {
    PALADIN = {
        protection = { defense = 3, stamina = 2, shield = 20, strength = 1.5, block = 0.3, agility = 0.5, armor = 0.01 },
        retribution = { strength = 2.5, agility = 1.5, crit = 18, hit = 16, stamina = 1.2, intellect = 0.6, spell_power = 0.6, dps = 2 },
        holy = { intellect = 2, healing = 1.8, mp5 = 2.5, spirit = 1.4, spell_crit = 14, stamina = 0.8, shield = 6 },
    },
    PRIEST = {
        shadow = { spell_power = 2.4, shadow_power = 2.6, intellect = 2.0, spirit = 1.8, stamina = 1.0, spell_hit = 14, spell_crit = 10, healing = 0.6, mp5 = 1.5 },
        holy = { healing = 2.2, intellect = 2.0, spirit = 2.0, mp5 = 2.5, spell_power = 1.0, stamina = 0.8, spell_crit = 12 },
        discipline = { intellect = 2.2, spirit = 2.0, healing = 1.8, spell_power = 1.5, mp5 = 2.2, stamina = 1.0, spell_hit = 8 },
    },
    WARRIOR = {
        arms = { strength = 2.6, agility = 1.4, stamina = 1.5, crit = 18, hit = 16, dps = 2.2 },
        protection = { defense = 3, stamina = 2.2, shield = 18, strength = 1.5, block = 0.4, agility = 0.8, armor = 0.01 },
        default = { strength = 2, stamina = 2, defense = 2, agility = 1.5, shield = 10, block = 0.3, armor = 0.01 },
    },
    MAGE = {
        frost = { spell_power = 2.3, intellect = 2.0, spirit = 1.2, stamina = 0.9, spell_hit = 14, spell_crit = 12 },
        default = { intellect = 2, spell_power = 1.8, fire_power = 1.2, spirit = 1, stamina = 0.6, spell_hit = 12, spell_crit = 10 },
    },
    HUNTER = {
        default = { agility = 2, stamina = 1, intellect = 0.5, dps = 2 },
    },
    ROGUE = {
        default = { agility = 2, strength = 1, stamina = 1, dps = 2 },
    },
}

local FALLBACK_WEIGHTS = {
    stamina = 1, strength = 1, agility = 1, intellect = 1, spirit = 1,
    healing = 1, spell_power = 1,
}

function ns.GearSpec(who)
    who = who or (ns.Me and ns.Me()) or {}
    local key = who.key or (ns.CharacterKey and ns.CharacterKey())
    local perso = key and ns.Store and ns.Store.PeekPerso and ns.Store.PeekPerso(key)
    local saved = perso and perso.spe
    local class = who.class
    if saved and class and ns.STAT_WEIGHTS[class] and ns.STAT_WEIGHTS[class][saved] then
        return saved
    end
    return (class and ns.GEAR_DEFAULT_SPEC[class]) or "default"
end

function ns.SetGearSpec(spec, key)
    if type(spec) ~= "string" then return false end
    local normalized = spec:lower()
    -- Tolère les alias FR courants.
    local aliases = {
        prot = "protection", tank = "protection",
        vindicte = "retribution", ret = "retribution",
        sacre = "holy", ["sacré"] = "holy", heal = "holy", soins = "holy",
        ombre = "shadow", sp = "shadow",
        disc = "discipline",
        givre = "frost",
        armes = "arms",
    }
    normalized = aliases[normalized] or normalized
    local who = key and ns.Other and ns.Other(key) or (ns.Me and ns.Me()) or {}
    local class = who.class
    if class and ns.STAT_WEIGHTS[class] and not ns.STAT_WEIGHTS[class][normalized] then
        return false
    end
    local perso = ns.Store and ns.Store.Perso and ns.Store.Perso(key)
    if not perso then return false end
    perso.spe = normalized
    ns.Fire("STATE_CHANGED")
    return true
end

function ns.WeightsFor(class, spec)
    local byClass = class and ns.STAT_WEIGHTS[class]
    if byClass then
        if spec and byClass[spec] then return byClass[spec] end
        local defaultSpec = ns.GEAR_DEFAULT_SPEC[class]
        if defaultSpec and byClass[defaultSpec] then return byClass[defaultSpec] end
        if byClass.default then return byClass.default end
    end
    return FALLBACK_WEIGHTS
end

-- Calcule le score d'un objet (compatible format Livres `{ type, valeurs }` et format Route `{ type, stats, classe, faction }`).
function ns.ScoreItem(item, class, spec, faction)
    if type(item) ~= "table" then return 0, false end
    if item.classe and class and item.classe ~= class then return 0, false end
    if item.faction and faction and item.faction ~= faction then return 0, false end
    local allowed = item.type and ns.GEAR_PORT[item.type]
    if allowed and class and not allowed[class] then return 0, false end
    local weights = ns.WeightsFor(class, spec)
    local stats = item.valeurs or item.stats or {}
    local score = 0
    for stat, value in pairs(stats) do
        local key = canonicalStat(stat)
        if type(value) == "number" and key and weights[key] then
            score = score + weights[key] * value
        end
    end
    return score, score > 0
end

function ns.BestReward(rewards, who)
    who = who or (ns.Me and ns.Me()) or {}
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local spec = ns.GearSpec(who)
    local best, bestScore = nil, 0
    for _, item in ipairs(rewards or {}) do
        local score, ok = ns.ScoreItem(item, class, spec, who.faction)
        if ok and score > bestScore then
            best, bestScore = item, score
        end
    end
    return best, bestScore, spec
end

-- Retourne les meilleurs équipements à cibler sur une phase (récompenses de la phase + de ses étapes).
-- Quand l'équipement porté est connu (Domain/Equipment.lua), écarte les objets inférieurs ou égaux au slot actuel.
function ns.RouteGearHints(phase, who)
    if type(phase) ~= "table" then return {} end
    who = who or (ns.Me and ns.Me()) or {}
    local spec = ns.GearSpec(who)
    local hints = {}
    local function pickFrom(rewards, source, stepId)
        if type(rewards) ~= "table" or #rewards == 0 then return end
        local best, bestDelta, bestScore, bestEqName
        for _, item in ipairs(rewards) do
            if ns.GearUpgradeDelta then
                local delta, score, eqScore, eqName = ns.GearUpgradeDelta(item, who)
                if score > 0 and (eqScore == nil or delta > 0) then
                    if not bestDelta or delta > bestDelta then
                        best, bestDelta, bestScore, bestEqName = item, delta, score, eqName
                    end
                end
            else
                local score, ok = ns.ScoreItem(item, who.class, spec, who.faction)
                if ok and (not bestScore or score > bestScore) then
                    best, bestDelta, bestScore = item, score, score
                end
            end
        end
        if best then
            table.insert(hints, {
                item = best,
                score = bestScore,
                delta = bestDelta,
                equippedName = bestEqName,
                spec = spec,
                source = source,
                stepId = stepId,
            })
        end
    end
    pickFrom(phase.recompenses, phase.title, nil)
    for _, step in ipairs(phase.steps or {}) do
        pickFrom(step.recompenses, step.label, step.id)
    end
    table.sort(hints, function(a, b) return (a.delta or a.score) > (b.delta or b.score) end)
    return hints
end
