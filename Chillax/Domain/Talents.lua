-- Chillax : ordre des talents multi-classes, calcul du point à dépenser immédiatement
-- (rang exact + arbre + conseil leveling) et détection des points non dépensés.

local _, ns = ...

-- Fallback multi-classes léger si aucun pack `talentOrders` n'est chargé.
ns.DEFAULT_TALENT_ORDERS = {
    PRIEST = {
        shadow = {
            ["10"] = "Connexion spirituelle", ["11"] = "Connexion spirituelle", ["12"] = "Connexion spirituelle",
            ["13"] = "Connexion spirituelle", ["14"] = "Connexion spirituelle",
            ["15"] = "Spécialisation Baguette", ["16"] = "Spécialisation Baguette", ["17"] = "Spécialisation Baguette",
            ["18"] = "Spécialisation Baguette", ["19"] = "Spécialisation Baguette",
            ["20"] = "Focalisation noire", ["21"] = "Focalisation noire", ["22"] = "Focalisation noire",
            ["23"] = "Focalisation noire", ["24"] = "Focalisation noire",
        },
        holy = {
            ["10"] = "Connexion spirituelle", ["11"] = "Connexion spirituelle", ["12"] = "Connexion spirituelle",
            ["13"] = "Connexion spirituelle", ["14"] = "Connexion spirituelle",
            ["15"] = "Spécialisation Baguette", ["16"] = "Spécialisation Baguette", ["17"] = "Spécialisation Baguette",
            ["18"] = "Spécialisation Baguette", ["19"] = "Spécialisation Baguette",
        },
    },
}

-- Conseils courts orientés leveling (survie, tempo, baguette, zéro pause).
local TALENT_META = {
    -- Prêtre Ombre / Baguette
    ["Connexion spirituelle"] = { tree = "Ombre", why = "+100 % Esprit après chaque kill : zéro pause mana." },
    ["Spécialisation Baguette"] = { tree = "Discipline", why = "+5 % dégâts baguette / rang : kill rapide sans mana." },
    ["Focalisation noire"] = { tree = "Ombre", why = "+2 % toucher Ombre / rang : moins de résistances (Douleur, Cri, Attaque)." },
    ["Mot de l'ombre : Douleur amélioré"] = { tree = "Ombre", why = "+3 s de DoT / rang : rentabilise pendant que tu finis à la baguette." },
    ["Attaque mentale améliorée"] = { tree = "Ombre", why = "-0,5 s CD / rang : meilleur burst pour finir vite." },
    ["Fouet mental"] = { tree = "Ombre", why = "Canalisation Ombre efficace + ralentit la cible (survie)." },
    ["Allonge de l'Ombre"] = { tree = "Ombre", why = "+10 % portée Ombre / rang : pull plus sûr." },
    ["Tissage de l'Ombre"] = { tree = "Ombre", why = "Cumule jusqu'à +15 % dégâts Ombre sur la cible." },
    ["Silence"] = { tree = "Ombre", why = "Coupe les incantations ennemies (gros gain survie)." },
    ["Étreinte vampirique"] = { tree = "Ombre", why = "Te soigne sur tes dégâts Ombre : enchaîne sans boire." },
    ["Ténèbres"] = { tree = "Ombre", why = "+2 % dégâts d'Ombre / rang." },
    ["Forme d'Ombre"] = { tree = "Ombre", why = "+15 % dégâts Ombre et -15 % dégâts physiques subis." },
    ["Mot de pouvoir : Bouclier amélioré"] = { tree = "Discipline", why = "Bouclier plus épais : meilleure survie en pull." },
    ["Mot de pouvoir : Robuste amélioré"] = { tree = "Discipline", why = "Plus d'Endurance pour toi et ton groupe." },
    ["Agilité mentale"] = { tree = "Discipline", why = "Réduit le coût mana de tes instantanés (Douleur, Bouclier)." },
    ["Méditation"] = { tree = "Discipline", why = "Régénération mana maintenue même en combat." },
    ["Focalisation améliorée"] = { tree = "Discipline", why = "Un sort gratuit toutes les 3 min." },
    ["Force mentale"] = { tree = "Discipline", why = "+2 % mana maximum / rang." },
    -- Paladin
    ["Redoute"] = { tree = "Protection", why = "Chances de bloquer accrues après un crit subi." },
    ["Précision"] = { tree = "Protection", why = "+1 % toucher / rang : moins de ratés." },
    ["Devoir sacré"] = { tree = "Protection", why = "+3 % Endurance / rang + CD Bouclier réduit." },
    ["Rempart de templier"] = { tree = "Protection", why = "Réduit les dégâts subis et aide à tenir." },
    ["Spécialisation Bouclier"] = { tree = "Protection", why = "Meilleure valeur de blocage : survie au corps à corps." },
    -- Guerrier
    ["Déviation"] = { tree = "Armes", why = "+1 % parade / rang." },
    ["Pourfendre amélioré"] = { tree = "Armes", why = "Augmente les dégâts de Pourfendre." },
    ["Spécialisation Tactique"] = { tree = "Armes", why = "Conserve ta rage au changement de posture." },
    -- Mage
    ["Trait de givre amélioré"] = { tree = "Givre", why = "Incantation plus rapide : plus de DPS et contrôle." },
    ["Morsure de givre"] = { tree = "Givre", why = "Chance de geler la cible sur place (survie)." },
    ["Éclats de glace"] = { tree = "Givre", why = "Critiques Givre beaucoup plus forts." },
}

function ns.TalentMeta(name)
    if not name then return nil end
    return TALENT_META[name]
end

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

-- Nombre de points de talent actuellement disponibles (non dépensés) sur le joueur.
function ns.UnspentTalentPoints()
    if UnitCharacterPoints then
        local ok, pts = pcall(UnitCharacterPoints, "player")
        if ok and type(pts) == "number" and pts >= 0 then return pts end
    end
    if GetUnspentTalentPoints then
        local ok, pts = pcall(GetUnspentTalentPoints)
        if ok and type(pts) == "number" and pts >= 0 then return pts end
    end
    return 0
end

-- Calcule le rang visé (ex. 2/5) d'un talent à une étape donnée de l'ordre 10-60.
function ns.TalentRankInfo(order, pickLevel)
    if type(order) ~= "table" or not pickLevel then return nil, nil end
    local name = order[tostring(pickLevel)]
    if not name then return nil, nil end
    local rank, maxRank = 0, 0
    for lv = 10, 60 do
        if order[tostring(lv)] == name then
            maxRank = maxRank + 1
            if lv <= pickLevel then rank = rank + 1 end
        end
    end
    return rank, maxRank
end

-- Renvoie le talent exact à dépenser MAINTENANT tant que le joueur a au moins 1 point libre.
function ns.PendingTalent(who, levelOverride)
    who = who or (ns.Me and ns.Me()) or {}
    local unspent = ns.UnspentTalentPoints()
    if unspent <= 0 then return nil end
    local level = levelOverride or (UnitLevel and UnitLevel("player")) or who.level or 1
    if level < 10 then return nil end
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local spec = ns.GearSpec and ns.GearSpec(who) or nil
    local order = ns.TalentOrderFor(class, spec)
    local totalEarned = math.max(0, level - 9)
    local spent = math.max(0, totalEarned - unspent)
    local pickLevel = math.min(level, 10 + spent)
    local name = order and (order[tostring(pickLevel)] or order[tostring(level)]) or nil
    local rank, maxRank
    if name then
        rank, maxRank = ns.TalentRankInfo(order, pickLevel)
    end
    local meta = ns.TalentMeta(name)
    local specLabel = (spec and ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[spec]) or spec or ""
    return {
        count = unspent,
        level = pickLevel,
        playerLevel = level,
        name = name,
        rank = rank,
        maxRank = maxRank,
        tree = meta and meta.tree or nil,
        why = meta and meta.why or nil,
        spec = spec,
        specLabel = specLabel,
        class = class,
    }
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
