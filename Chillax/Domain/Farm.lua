-- Gisements : où miner maintenant.
-- Le plan donne les amas de filons de chaque zone et leur mélange de minerais. Le classement
-- suit ton rang (quels filons te font monter), ton niveau, ta route, et ce que tu mesures en
-- minant : une zone où tu attends longtemps entre deux filons (bondée) descend d'elle-même.

local _, ns = ...

-- Réglages du classement (voir ns.FarmScore).
local FARM = {
    gapMax = 600,     -- plus de 10 min sans filon : tu faisais autre chose, l'écart ne compte pas
    minSamples = 4,   -- écarts mesurés avant de croire ta mesure
    baseline = 0.5,   -- filons par minute dans une zone calme (un toutes les 2 min)
    forget = 5400,    -- au-delà d'1 h 30 de mesures on divise par deux : la foule change avec l'heure
}
ns.FARM = FARM

-- Chance d'un point de métier sur un filon : orange sûr, jaune presque, vert rarement, gris jamais.
function ns.NodeOdds(requis, rank)
    if not requis or not rank or rank < requis then return 0, "rouge" end
    local gap = rank - requis
    if gap < 25 then return 1, "orange" end
    if gap < 50 then return 0.75, "jaune" end
    if gap < 100 then return 0.25, "vert" end
    return 0, "gris"
end

local oreCache
local function oreTable(data)
    if not oreCache or oreCache.data ~= data then
        oreCache = { data = data, byId = {} }
        for _, ore in ipairs(data.minerais or {}) do oreCache.byId[ore.id] = ore end
    end
    return oreCache.byId
end

-- Points de métier espérés pour un tour de l'amas. Chaque point de spawn porte un filon tiré selon
-- le mélange de l'amas, pondéré par la rareté (l'argent et l'or sortent peu). Les filons trop durs
-- pour ton rang comptent dans le mélange : ils occupent des places sans rien te rapporter.
function ns.AmasGain(amas, rank, minerais)
    local weight, gain, main, mainGain = 0, 0, nil, 0
    for key, count in pairs(amas.minerais or {}) do
        local ore = minerais[key]
        if ore then
            local share = count * (ore.rarete or 1)
            local odds = ns.NodeOdds(ore.requis, rank)
            weight = weight + share
            gain = gain + share * odds
            if share * odds > mainGain then main, mainGain = ore, share * odds end
        end
    end
    if weight == 0 or gain == 0 then return 0, 0, nil end
    return (amas.n or 0) * gain / weight, gain / weight, main
end

-- Mesure en jeu : temps entre deux filons minés sur la même carte.
function ns.RecordNode(map, now)
    if not (ns.Store.DB() and map) then return end
    local nodes = ns.Store.Nodes()
    local zone = nodes[map] or { nodes = 0, seconds = 0 }
    nodes[map] = zone
    if zone.last and now > zone.last and now - zone.last <= FARM.gapMax then
        zone.nodes = zone.nodes + 1
        zone.seconds = zone.seconds + (now - zone.last)
        if zone.seconds > FARM.forget then
            zone.nodes, zone.seconds = zone.nodes / 2, zone.seconds / 2
        end
    end
    zone.last = now
end

-- Filons par minute mesurés sur cette carte, et le nombre d'écarts derrière ; nil tant qu'il y en a trop peu.
function ns.MeasuredRate(map)
    if not ns.Store.DB() then return nil end
    local zone = ns.Store.Nodes()[map]
    if not zone or zone.nodes < FARM.minSamples or zone.seconds <= 0 then return nil end
    return zone.nodes * 60 / zone.seconds, zone.nodes
end

local continents = {}
function ns.Continent(map)
    if not map then return nil end
    if continents[map] == nil then
        local found, current = false, map
        for _ = 1, 6 do
            if current == 1414 then found = "kalimdor" break end
            if current == 1415 then found = "ek" break end
            local info = C_Map and C_Map.GetMapInfo and ns.Safe("carte", function() return C_Map.GetMapInfo(current) end)
            if not (info and info.parentMapID and info.parentMapID ~= 0) then break end
            current = info.parentMapID
        end
        continents[map] = found
    end
    return continents[map] or nil
end

-- Cartes de l'étape en cours et des deux suivantes : miner là-bas ne coûte pas de détour.
local function routeMaps()
    local me = ns.Me()
    local maps, here, count = {}, ns.NextStep(me), 0
    if not here then return maps end
    local started = false
    for _, phase in ipairs(ns.Legs(me)) do
        if phase == here then started = true end
        if started and count < 3 then
            count = count + 1
            for _, map in ipairs(phase.maps or {}) do maps[map] = true end
        end
    end
    return maps
end

-- Note finale d'une zone. option = { zone, amas, gain, share, rate }, ctx = { level, map, route, continent }.
-- Renvoie la note (0 = à écarter) et les raisons à afficher.
function ns.FarmScore(option, ctx)
    local zone, reasons = option.zone, {}
    local score = option.gain
    -- Danger : une zone au-dessus de ton niveau se mine, mais plus lentement (mobs, détours).
    local low = zone.niveaux and zone.niveaux[1] or 1
    if ctx.level < low - 6 then return 0, { "trop dangereuse pour l'instant" } end
    if ctx.level < low - 3 then
        score = score * 0.45
        table.insert(reasons, "zone " .. low .. "+ : reste près des routes")
    elseif ctx.level < low then
        score = score * 0.8
        table.insert(reasons, "mobs un peu plus forts que toi")
    end
    -- Trajet : là où tu es, puis ta route, puis l'autre continent (bateau, long voyage).
    if zone.map == ctx.map then
        score = score * 1.25
    elseif ctx.route[zone.map] then
        score = score * 1.1
        table.insert(reasons, "sur ta route")
    elseif ctx.continent and zone.continent and zone.continent ~= ctx.continent then
        score = score * 0.55
        table.insert(reasons, "autre continent")
    end
    -- Ta mesure : une zone bondée descend, une zone calme monte.
    if option.rate then
        score = score * math.max(0.3, math.min(1.3, option.rate / FARM.baseline))
    end
    return score, reasons
end

-- Les zones classées pour ce rang, la meilleure d'abord. Chaque option garde son meilleur amas.
function ns.BestFarm(rank, level, map)
    local data = ns.plan and ns.plan.gisements
    if not (data and rank) then return {} end
    local minerais = oreTable(data)
    local continent = ns.Continent(map)
    for _, zone in ipairs(data.zones or {}) do
        if not continent and zone.map == map then continent = zone.continent end
    end
    local ctx = { level = level or UnitLevel("player"), map = map, route = routeMaps(), continent = continent }
    local list = {}
    for _, zone in ipairs(data.zones or {}) do
        local best, bestGain, bestShare, bestMain = nil, 0, 0, nil
        for _, amas in ipairs(zone.amas or {}) do
            local gain, share, main = ns.AmasGain(amas, rank, minerais)
            if gain > bestGain then best, bestGain, bestShare, bestMain = amas, gain, share, main end
        end
        if best then
            local rate, samples = ns.MeasuredRate(zone.map)
            local option = {
                zone = zone, amas = best, gain = bestGain, share = bestShare, main = bestMain,
                rate = rate, samples = samples, here = zone.map == map,
            }
            option.score, option.reasons = ns.FarmScore(option, ctx)
            if option.score > 0 then table.insert(list, option) end
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    return list
end

-- La meilleure option pour un objectif de récolte, d'après le rang actuel du métier.
function ns.FarmHint(objectif)
    local data = ns.plan and ns.plan.gisements
    if not (data and objectif and objectif.skill == data.metier) then return nil end
    local skill = ns.Skill(objectif.skill)
    if not skill then return nil end
    return ns.BestFarm(skill.rank or 0, UnitLevel("player"), ns.CurrentMap())[1]
end

-- Un filon miné = un sort de récolte réussi (« Minage »). Les ids couvrent les rangs Classic,
-- le nom du sort sert de filet si Forever en a changé.
local GATHER_SPELLS = { [2575] = true, [2576] = true, [3564] = true, [10248] = true }
local spellNames = {}
local function spellName(spellID)
    if spellNames[spellID] == nil then
        local name
        if C_Spell and C_Spell.GetSpellName then
            name = ns.Safe("nom du sort", function() return C_Spell.GetSpellName(spellID) end)
        elseif GetSpellInfo then
            name = ns.Safe("nom du sort", function() return (GetSpellInfo(spellID)) end)
        end
        spellNames[spellID] = name or false
    end
    return spellNames[spellID] or nil
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(unit, _, spellID)
    if unit ~= "player" or not spellID then return end
    local data = ns.plan and ns.plan.gisements
    if not data then return end
    local name = not GATHER_SPELLS[spellID] and spellName(spellID)
    if GATHER_SPELLS[spellID] or (name and name:lower() == (data.metier or ""):lower()) then
        ns.RecordNode(ns.CurrentMap(), time())
        ns.Fire("NODE_MINED")
    end
end)
