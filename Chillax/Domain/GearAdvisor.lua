-- Chillax : optimisation d'équipement par classe et spécialisation (livres + récompenses de route).
-- Module de domaine pur : aucune dépendance UI, supporte les clés de stats FR et EN.
-- Les tables de poids et alias proviennent de Domain/SpecWeights.lua (généré depuis data/specs/weights.json).

local _, ns = ...

local function canonicalStat(stat)
    if type(stat) ~= "string" then return nil end
    local lowered = stat:lower()
    return (ns.GEAR_STAT_ALIAS and ns.GEAR_STAT_ALIAS[lowered]) or lowered
end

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
    -- Tolère les alias FR/EN courants (générés depuis data/specs/weights.json).
    normalized = (ns.GEAR_SPEC_ALIAS and ns.GEAR_SPEC_ALIAS[normalized]) or normalized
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
