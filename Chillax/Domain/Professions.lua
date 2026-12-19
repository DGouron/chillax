-- Chillax : objectifs « cap sur 60 » (métiers, monture, jalons d'or) et état des paliers.

local _, ns = ...

-- Les objectifs de ce perso : ceux de sa classe, et un métier seulement s'il l'a appris.
-- Le second résultat liste les métiers du plan qu'il n'a pas (pour le dire, sans les détailler).
function ns.Objectifs()
    local me = ns.Me()
    local shown, notLearned = {}, {}
    for _, objectif in ipairs(ns.plan.objectifs or {}) do
        if ns.ForWho(objectif, me) then
            if objectif.skill and not ns.Skill(objectif.skill) then
                table.insert(notLearned, objectif)
            else
                table.insert(shown, objectif)
            end
        end
    end
    return shown, notLearned
end

-- Cap sur 60 : métiers, monture, or ----------------------------------------------------

function ns.Skill(name)
    if not name then return nil end
    local wanted = name:lower()
    for _, skill in ipairs(ns.Safe("métiers", ns.Skills, {})) do
        if skill.name == name or (skill.name and skill.name:lower():find(wanted, 1, true)) then
            return skill
        end
    end
end

-- Un palier se valide seul quand le métier atteint `rang`, quand le plafond appris atteint `max`
-- (palier de formation acheté) ou quand le perso atteint `niveau`. Sinon il se coche à la main.
-- `level` et `gold` sont des prérequis : ils disent seulement si le palier est à portée.
function ns.PalierStatus(objectif, palier)
    local id = "obj-" .. palier.id
    local level = UnitLevel("player")
    local skill = objectif.skill and ns.Skill(objectif.skill)
    local auto = false
    if skill then
        if palier.rang and (skill.rank or 0) >= palier.rang then auto = true end
        if palier.max and (skill.max or 0) >= palier.max then auto = true end
    end
    if palier.niveau and level >= palier.niveau then auto = true end
    local rank, cap = skill and skill.rank or 0, skill and skill.max or 0
    if skill and palier.a and rank >= palier.a then auto = true end
    local manual = ns.ManualState(id)
    local money = ns.Safe("or", GetMoney, 0) or 0
    -- Jalon d'or : validé par ce qu'on a en poche, et seulement si on l'a déjà eu une fois (on peut dépenser ensuite).
    if palier.po then
        local perso = ns.Store.Perso()
        perso.richest = math.max(perso.richest or 0, money)
        if perso.richest >= palier.po * 10000 then auto = true end
    end
    local ready = (not palier.level or level >= palier.level) and (not palier.gold or money >= palier.gold * 10000)
        and (not palier.requis or (skill ~= nil and rank >= palier.requis))
    local done = auto or (manual ~= nil and manual.done) or false
    local band = palier.de ~= nil and palier.a ~= nil
    local current = band and not done and skill ~= nil and rank >= palier.de and rank < palier.a
    local kind = palier.type or (palier.max and "formation") or (band and "recolte") or "objet"
    return {
        id = id, auto = auto, done = done, ready = ready, skill = skill, kind = kind,
        band = band,
        current = current,
        -- Dans la tranche, mais le maître plafonne : rien ne monte tant qu'on ne s'est pas formé.
        capped = current and cap <= rank and cap < palier.a,
        -- Une formation qu'on peut prendre tout de suite : c'est elle qu'on met en avant.
        now = not done and ready and kind == "formation" and (not palier.requis or skill ~= nil),
    }
end

-- La route d'un métier : statuts de chaque étape et l'étape à mettre en avant.
-- Priorité : une formation possible maintenant, puis la tranche en cours, puis la première étape restante.
function ns.RouteState(objectif)
    local items, focus, current, firstLeft = {}, nil, nil, nil
    for index, palier in ipairs(objectif.paliers or {}) do
        local status = ns.PalierStatus(objectif, palier)
        items[index] = { palier = palier, status = status }
        if not status.done then
            if status.now and not focus then focus = index end
            if status.current and not current then current = index end
            if not firstLeft then firstLeft = index end
        end
    end
    local chosen = focus or current or firstLeft
    if chosen then items[chosen].status.focus = true end
    return items, chosen
end
