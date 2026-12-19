-- Chillax : ordre des talents multi-classes (Paladin Protection, Prêtre Ombre/Sacré/Discipline, packs).

local _, ns = ...

-- Fallback multi-classes léger si aucun pack `talentOrders` n'est chargé.
ns.DEFAULT_TALENT_ORDERS = {
    PRIEST = {
        shadow = {
            ["10"] = "Connexion spirituelle", ["11"] = "Connexion spirituelle", ["12"] = "Connexion spirituelle",
            ["13"] = "Connexion spirituelle", ["14"] = "Connexion spirituelle",
            ["15"] = "Focalisation noire", ["16"] = "Focalisation noire", ["17"] = "Focalisation noire",
            ["18"] = "Focalisation noire", ["19"] = "Focalisation noire",
            ["20"] = "Fouet mental",
        },
        holy = {
            ["10"] = "Connexion spirituelle", ["11"] = "Connexion spirituelle", ["12"] = "Connexion spirituelle",
            ["13"] = "Connexion spirituelle", ["14"] = "Connexion spirituelle",
            ["15"] = "Spécialisation Soins", ["16"] = "Spécialisation Soins", ["17"] = "Spécialisation Soins",
            ["18"] = "Fureur divine", ["19"] = "Fureur divine",
        },
    },
}

function ns.TalentOrderFor(class, spec)
    local plan = ns.plan or {}
    if type(plan.talentOrders) == "table" and class and plan.talentOrders[class] then
        local bySpec = plan.talentOrders[class]
        if spec and bySpec[spec] then return bySpec[spec] end
        if bySpec.default then return bySpec.default end
    end
    if class and plan.talentClasse == class and type(plan.talentOrder) == "table" then
        return plan.talentOrder
    end
    local fallback = class and ns.DEFAULT_TALENT_ORDERS[class]
    if fallback then
        return (spec and fallback[spec]) or fallback.shadow or fallback.default
    end
    return nil
end

function ns.NextTalentFor(who)
    who = who or (ns.Me and ns.Me()) or {}
    local class = who.class
    local spec = ns.GearSpec and ns.GearSpec(who) or nil
    local order = ns.TalentOrderFor(class, spec)
    if not order then return nil end
    local level = who.level or (UnitLevel and UnitLevel("player")) or 1
    local name = order[tostring(level + 1)]
    if name then return level + 1, name end
    return nil
end
