-- Domain/Duvet.lua : la halte en cours, en passant sur la route, en détour demandé, et la proposition.
local ns, kit = ...
local equal, case, who, heard = kit.equal, kit.case, kit.who, kit.heard

local CHAIN = { 79008, 79192, 79980, 79974, 79975, 79976 }

local function rank(level, done, log, extra) return (select(2, ns.DuvetHalte(who(level, done, log, extra)))) end

case("halte en cours", function()
    equal(rank(13), nil, "duvet : pas avant le niveau 14")
    equal(rank(14), 1, "duvet : la première quête se prend au niveau 14")
    equal(rank(22, nil, nil, { faction = "Horde" }), nil, "duvet : chaîne de l'Alliance")
    for index, quest in ipairs(CHAIN) do
        equal(rank(22, nil, { quest }), index + 1, "duvet : quête " .. index .. " prise, halte suivante")
    end
    equal(rank(22, { 79008 }), 2, "duvet : rendue sans prendre la suite, même endroit")
    equal(rank(22, { 79008, 79192 }, { 79980 }), 4, "duvet : la quête la plus avancée commande")
    equal(rank(22, CHAIN), nil, "duvet : chaîne finie")
end)

case("en passant", function()
    local me = who(22, nil, { 79008 })
    equal(ns.DuvetGesture(1440, me), nil, "duvet : rien sur une carte sans halte")
    local gesture = ns.DuvetGesture(1413, me)
    equal(kit.text(gesture.kind, gesture.quest, #gesture.points, gesture.points[1].map), "faire 79192 1 1413", "duvet : la halte de ta carte")
    equal(ns.DuvetGesture(1413, who(60, nil, { 79008 })), nil, "duvet : rien au niveau 60")
    ns.SetBonus(false)
    equal(ns.DuvetGesture(1413, me), nil, "duvet : rien avec les conseils coupés")
end)

-- Deux emplacements connus : arrivé au premier, reparti, la flèche vise l'autre.
case("deux emplacements", function()
    C_Map.GetMapWorldSize = function() return 2000, 2000 end
    ns.CircuitReset()
    local gesture = ns.DuvetGesture(1442, who(22, nil, { 79192 }))
    local function aim(x) return (select(2, ns.PickGesture({ gesture }, { map = 1442, x = x, y = 52.5 }))) end
    local first = aim(54)
    equal(first.x, 54.63, "duvet : le plus proche d'abord")
    ns.CircuitTick(gesture, first, { map = 1442, x = 54.6, y = 52.5 })
    ns.CircuitTick(gesture, first, { map = 1442, x = 48, y = 52.5 })
    local second = aim(48)
    equal(second.x, 40.75, "duvet : le premier vide, on essaie l'autre")
    local me = who(22, nil, { 79192 })
    equal(ns.DuvetGesture(1442, me) ~= nil, true, "duvet : il reste un endroit à voir")
    ns.CircuitTick(gesture, second, { map = 1442, x = 40.7, y = 52.5 })
    ns.CircuitTick(gesture, second, { map = 1442, x = 30, y = 52.5 })
    equal(ns.DuvetGesture(1442, me), nil, "duvet : rien trouvé, la flèche passe à autre chose")
    ns.CircuitReset()
end)

local function connected(level, done, log, map)
    local me = who(level, done, log, { key = ns.CharacterKey(), current = true })
    ns.Me = function() return me end
    ns.CurrentMap = function() return map end
    ns.FastActive = function() return false end
    ns.PinnedGoal = function() return nil end
    ns.QuestTimers = function() return {} end
    ns.GuideRefresh = function() end
    return me
end

case("détour demandé", function()
    local me = connected(22, nil, { 79008 }, 1440)
    equal(kit.text(ns.DuvetGuided(me), ns.GuideOn(me), ns.HubGestures(me)), "false false nil", "duvet : rien sans demande")
    SlashCmdList.CHILLAX("duvet")
    equal(kit.text(ns.DuvetGuided(me), ns.GuideOn(me)), "true true", "duvet : /chill duvet allume la flèche")
    local hub = ns.HubGestures(me)
    equal(kit.text(hub.step.id, #hub.gestures, hub.done, hub.needed), "duvet 1 1 7", "duvet : le détour remplace la route")
    local travel = ns.Travel(hub, { map = 1440, x = 50, y = 50 }, nil)
    equal(kit.text(travel.leg.vers, travel.target.map, travel.target.x), "1413 1413 46.2", "duvet : le trajet vise la halte")
    equal(ns.Travel(hub, { map = 1413, x = 50, y = 50 }, 5), nil, "duvet : sur place, plus de trajet")
    ns.QuestTimers = function() return { [1] = 60 } end
    equal(ns.DuvetHub(me), nil, "duvet : une quête chronométrée passe avant")
    ns.QuestTimers = function() return {} end
    SlashCmdList.CHILLAX("duvet")
    equal(ns.DuvetGuided(me), false, "duvet : à nouveau, la route reprend")
    ns.SetDuvet(true)
    local finished = connected(22, CHAIN, nil, 1440)
    equal(ns.DuvetGuided(finished), false, "duvet : chaîne finie, la route reprend seule")
    SlashCmdList.CHILLAX("duvet")
    equal(heard("chaîne finie"), 1, "duvet : la commande dit que c'est fini")
end)

case("proposition", function()
    local me = connected(22, nil, { 79008 }, 1440)
    equal(ns.DuvetProposal(1453, me), nil, "duvet : trop loin, pas de proposition")
    kit.fire("ZONE_CHANGED_NEW_AREA")
    kit.advance(5)
    kit.fire("ZONE_CHANGED_NEW_AREA")
    kit.advance(5)
    equal(heard("halte 2/7"), 1, "duvet : proposé une fois en arrivant à côté")
    equal(ns.DuvetProposal(1413, me) ~= nil, true, "duvet : sur la carte de la halte, proposé sans flèche")
    ns.FastActive = function() return true end
    equal(ns.DuvetProposal(1413, me), nil, "duvet : la flèche la montre déjà")
    me.level = 60
    equal(ns.DuvetProposal(1440, me), nil, "duvet : rien au niveau 60")
end)

-- Une halte ne retient pas un hub fini : elle reste facultative.
case("ne bloque pas la route", function()
    ns.Questie = { AvailableReady = function() return true end }
    ns.StepCounts = function() return 0, 0, 0, false, 0 end
    ns.StepQuests = function() return {} end
    ns.SetManual = function(id) kit.manual = id end
    ns.QuestDone = function() return false end
    local hub = { phase = { rapide = true }, step = { id = "h-duvet" }, gestures = { { kind = "faire", quest = 1, duvet = true } } }
    ns.GuideEngine.skipEmptyHub(hub)
    kit.now = kit.now + ns.GUIDE.vide + 1
    equal(kit.text(ns.GuideEngine.skipEmptyHub(hub), kit.manual), "true h-duvet", "duvet : le hub fini se passe quand même")
end)
