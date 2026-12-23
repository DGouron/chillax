-- Domain/Route.lua : bandes de niveau, compte d'un hub, restes d'une zone, Ultra fast, zones au choix, donjons.
local ns, kit = ...
local equal, case, who = kit.equal, kit.case, kit.who

case("tranches de niveaux", function()
    local normal, fast = { range = { 20, 24 } }, { range = { 20, 24 }, rapide = true }
    local function fit(phase, level) local place, gap = ns.PhaseFit(phase, level) return place .. gap end
    equal(fit(normal, 17), "tot3", "tranche : trois niveaux sous la zone, trop tôt")
    equal(fit(normal, 18), "ok0", "tranche : deux niveaux sous la zone, on peut y aller")
    equal(fit(normal, 28), "ok0", "tranche : quatre niveaux au-dessus, la zone rapporte encore")
    equal(fit(normal, 29), "depassee5", "tranche : cinq niveaux au-dessus, dépassée")
    equal(fit(fast, 26), "ok0", "tranche : en Ultra fast, deux niveaux au-dessus passent encore")
    equal(fit(fast, 27), "depassee3", "tranche : en Ultra fast, trois niveaux au-dessus, dépassée")
    equal(fit(normal, nil), "ok0", "tranche : niveau inconnu, la zone reste proposée")
end)

case("quête grise, à faire ou trop haute", function()
    local me = who(22) -- gris jusqu'à 15
    equal(ns.QuestBand(15, 10, me), "grise", "niveau 22 : une quête 15 est grise")
    equal(ns.QuestBand(16, 10, me), nil, "niveau 22 : une quête 16 rapporte encore")
    equal(ns.QuestBand(26, 10, me), nil, "niveau 22 : une quête 26 (orange) se fait")
    equal(ns.QuestBand(27, 10, me), "haute", "niveau 22 : une quête 27 (rouge) attend")
    equal(ns.QuestBand(22, 22, me), nil, "niveau 22 : niveau requis 22, elle se prend")
    equal(ns.QuestBand(22, 23, me), "haute", "niveau 22 : niveau requis 23, elle attend")
    equal(ns.QuestBand(30, 28, who(0)), nil, "niveau pas encore connu : aucune quête écartée")
    equal(ns.QuestBand(10, 8, who(1)), "haute", "niveau 1 : une quête 10 est bien trop haute")
end)

case("compte d'un hub", function()
    local hub = { id = "h", quests = { 1, 2, 3, 4, 5 }, marge = 1 }
    local counted, done, needed = ns.StepCounts(hub, who(22, { 1, 2 }), {})
    equal(counted .. "/" .. done .. "/" .. needed, "5/2/4", "hub : cinq quêtes, deux faites, quatre suffisent avec une marge d'une")
    hub.quests, hub.marge = { 1, 2 }, 5
    equal(select(3, ns.StepCounts(hub, who(22), {})), 1, "hub : la marge laisse toujours au moins une quête à faire")
    equal(ns.StepStatus(hub, who(22), {}).done, false, "hub : une grande marge ne valide pas un hub où rien n'est fait")

    hub.marge = nil
    equal(ns.StepStatus(hub, who(22), {}).progress, false, "hub : rien de pris, pas commencé")
    equal(ns.StepStatus(hub, who(22, {}, { 1 }), {}).progress, true, "hub : une quête prise, commencé")
    equal(ns.StepStatus(hub, who(22, { 1 }), {}).progress, true, "hub : une quête rendue, commencé")
    equal(ns.StepStatus(hub, who(22, { 1, 2 }), {}).progress, false, "hub : tout rendu, il n'est plus en cours")
end)

case("hub trop haut", function()
    -- Un hub neuf à chaque fois : les niveaux d'une étape ne sont lus qu'une fois.
    local function make(first) return { id = "h", quests = { 1, 2 }, niveaux = { first, 20 }, requis = { 10, 26 } } end
    local hub = make(28)
    local counted, _, _, _, ahead, awaited = ns.StepCounts(hub, who(22), {})
    equal(counted .. "/" .. ahead .. "/" .. awaited, "0/2/24", "attente : deux quêtes trop hautes, la première s'ouvre au niveau 24")
    equal(select(6, ns.StepCounts(make(31), who(22), {})), 26, "attente : le niveau requis d'une quête verte compte aussi")
    equal(ns.StepWaits(hub, who(22), {}), true, "attente : que du trop haut, le hub attend")
    equal(ns.StepWaits(make(22), who(22), {}), false, "attente : une quête à ta portée suffit pour y aller")
    equal(ns.StepWaits({ id = "vide" }, who(22), {}), false, "attente : une étape sans quête n'attend pas de niveau")
    equal(ns.StepWaits({ id = "un", quests = { 1 }, niveaux = { 40 } }, who(22), {}), true, "attente : une seule quête trop haute suffit")
end)

case("quêtes sans issue", function()
    local links = { [1] = { exclusive = { 9 } }, [2] = { single = { 3 } }, [3] = { level = 20, exclusive = { 8 } } }
    ns.Questie = { QuestLinks = function(id) return links[id] end }
    equal(ns.QuestReachable(1, who(22)), true, "liens : l'autre version pas encore prise, le choix reste ouvert")
    equal(ns.QuestReachable(1, who(22, {}, { 9 })), false, "liens : l'autre version est dans le journal, celle-ci est fermée")
    links[3].single, links[4] = { 4 }, { level = 10 }
    equal(ns.QuestReachable(2, who(22)), false, "liens : la chaîne commence par une quête grise, deux crans plus haut")
    equal(ns.QuestReachable(1, nil), true, "liens : perso inconnu, on ne condamne rien")
    links[5] = { group = { -4 } }
    equal(ns.QuestReachable(5, who(22, { 4 })), true, "liens : Questie note certaines quêtes d'avant en négatif")
end)

-- Une route rapide de deux zones, au milieu d'un cas ; `left` quêtes restent à faire dans la première.
local function twoZones(total, left)
    local quests, done = {}, {}
    for id = 1, total do
        quests[id] = id
        if id > left then done[#done + 1] = id end
    end
    local first = { id = "za", rapide = true, range = { 12, 20 }, maps = { 1439 }, steps = { { id = "za1", quests = quests } } }
    local second = { id = "zb", rapide = true, range = { 19, 29 }, maps = { 1440 }, steps = { { id = "zb1", quests = { 101 } } } }
    ns.plan.rapide = { first, second }
    ns.db.perso["Test-Royaume"] = { etapes = {}, rapide = { on = true } }
    return done, first
end
local function nextId(someone) local _, step = ns.NextStep(someone) return step and step.id end

case("restes d'une zone", function()
    local map = 1440
    ns.CurrentMap = function() return map end
    UnitOnTaxi = nil
    ns.Questie = nil
    -- Niveau 19 : sous le niveau de sortie, seule la part de quêtes restantes décide.
    equal(nextId(who(19, (twoZones(20, 5)), {}, { current = true })), "zb1", "restes : déjà en zone B, un quart pile à faire en A, on continue en B")
    equal(nextId(who(19, (twoZones(20, 6)), {}, { current = true })), "za1", "restes : plus d'un quart à faire en A, on y retourne")
    equal(nextId(who(19, (twoZones(20, 5)))), "za1", "restes : pour un autre perso, on ne sait pas où il est, la zone A reste")
    -- Ailleurs, au niveau de sortie : trois quêtes au plus.
    map = 1453
    equal(nextId(who(20, (twoZones(20, 3)), {}, { current = true })), "zb1", "restes : ailleurs, trois quêtes laissées, on passe à la suite")
    equal(nextId(who(20, (twoZones(20, 4)), {}, { current = true })), "za1", "restes : ailleurs, quatre quêtes, on finit la zone")
    map = nil
    equal(nextId(who(20, (twoZones(20, 3)), {}, { current = true })), "za1", "restes : position inconnue (chargement), on ne décide rien")
end)

case("une quête prise attache à sa zone", function()
    ns.CurrentMap = function() return 1453 end
    UnitOnTaxi = nil
    local info, complete, spot = {}, false, nil
    ns.Questie = { QuestInfo = function() return info end, NpcPosition = function() return spot end }
    C_QuestLog.IsComplete = function() return complete end
    local function target()
        local done = twoZones(20, 2)
        return nextId(who(20, done, { 1 }, { current = true }))
    end
    info = { finisherId = 7 }
    spot = { map = 1457 }
    equal(target(), "za1", "attache : une quête en cours ramène dans la zone")
    complete = true
    equal(target(), "zb1", "attache : finie et rendue ailleurs, elle ne ramène pas")
    spot = { map = 1439 }
    equal(target(), "za1", "attache : finie et rendue dans la zone, on y repasse")
    spot = nil
    equal(target(), "za1", "attache : on ne sait pas où elle se rend, on garde la zone")
    info, spot = {}, { map = 1457 }
    equal(target(), "za1", "attache : on ne sait pas qui la reprend, on garde la zone")
    info, complete = { finisherId = 7, delivery = true }, false
    equal(target(), "zb1", "attache : une livraison lointaine ne ramène pas")
    info = nil
    equal(target(), "za1", "attache : quête inconnue de Questie, on garde la zone")
end)

case("la route ne revient pas en arrière", function()
    local phases = {}
    for index, id in ipairs({ "a", "b", "c" }) do
        phases[index] = { id = id, range = { 20, 24 }, steps = { { id = id .. "1", quests = { index } } } }
    end
    ns.plan.phases = phases
    local _, states = ns.LegStates(who(22, { 2 }))
    equal(states[phases[1]].behind, true, "retour : une zone avant une zone bouclée est laissée derrière")
    equal(states[phases[2]].behind, false, "retour : la zone bouclée elle-même n'est pas « derrière »")
    equal(states[phases[3]].behind, false, "retour : la zone d'après reste à faire")
    equal(nextId(who(22, { 2 })), "c1", "retour : la route continue après la zone bouclée")
    equal(nextId(who(22, {}, {}, { profil = "mule" })), nil, "retour : une mule n'a pas de route")

    -- Ultra fast quitté au niveau 24 : les zones qui finissent avant 24 sont passées, pas celle qui finit à 24.
    phases[1].range, phases[2].range = { 18, 23 }, { 20, 24 }
    ns.db.perso["Test-Royaume"] = { etapes = {}, rapide = { relais = 24 } }
    _, states = ns.LegStates(who(24))
    equal(states[phases[1]].relayed, true, "relais : une zone finie avant le niveau de sortie est passée")
    equal(states[phases[2]].relayed, false, "relais : une zone qui finit à ce niveau reste à faire")
end)

case("étapes masquées et facultatives", function()
    local miner = function(name) return name == "Minage" and { rank = 50 } or nil end
    local phase = { steps = { { id = "m", metier = "Minage" }, { id = "o", option = true }, { id = "n" } } }
    local status = ns.PhaseStatus(phase, who(22))
    equal(status.total, 1, "phase : ni l'étape d'un métier absent ni la facultative ne comptent")
    equal(status.statuses[1].hidden and status.statuses[1].done, true, "phase : l'étape d'un métier absent est masquée et ne bloque pas")
    status = ns.PhaseStatus(phase, who(22, {}, {}, { skill = miner }))
    equal(status.total, 2, "phase : l'étape de minage compte pour un mineur")
    equal(ns.StepFor({ id = "x", classe = "PRIEST" }, who(22), {}), false, "phase : pas l'étape d'une autre classe")
    equal(ns.StepFor({ id = "x" }, who(22), { x = true }), false, "phase : pas une étape retirée par une zone choisie")
end)

case("réglages Ultra fast", function()
    ns.plan.rapide = { { id = "r", rapide = true, steps = {} } }
    local perso = { etapes = {} }
    ns.db.perso["Test-Royaume"] = perso
    perso.rapide = { on = true, cible = 25 }
    equal(ns.FastActive(who(24)), true, "cible : le mode joue jusqu'au niveau d'avant")
    equal(ns.FastHandoff(who(24)), nil, "cible : pas de relais tant que le mode joue")
    equal(ns.FastActive(who(25)), false, "cible : le mode s'arrête au niveau choisi")
    equal(ns.FastHandoff(who(25)), 25, "cible : la route normale repart de ce niveau")
    perso.rapide = { on = false, cible = 40, relais = 31 }
    equal(ns.FastHandoff(who(33)), 31, "cible : décoché avant la cible, le relais est le niveau où tu l'as quitté")
    perso.rapide = { cible = 40 }
    equal(ns.FastHandoff(who(33)), nil, "cible : jamais coché, aucun relais")

    ns.SetFastTarget(59, "Test-Royaume")
    equal(perso.rapide.cible, 59, "cible : 59 est une vraie cible")
    ns.SetFastTarget(60, "Test-Royaume")
    equal(perso.rapide.cible, nil, "cible : 60 veut dire jusqu'au bout")

    ns.db.chars["Test-Royaume"] = { name = "Test", level = 25, class = "PRIEST" }
    perso.rapide = { cible = 25, relais = 20 }
    ns.SetFast(true, "Test-Royaume")
    equal(perso.rapide.cible, nil, "cible : recoché au niveau de la cible, le mode repart jusqu'à 60")
    equal(perso.rapide.relais, nil, "cible : recoché, l'ancien relais est oublié")
    ns.SetFastTarget(40, "Test-Royaume")
    ns.SetFast(true, "Test-Royaume")
    equal(perso.rapide.cible, 40, "cible : une cible pas atteinte est gardée")
    ns.SetFast(false, "Test-Royaume")
    equal(perso.rapide.relais, 25, "cible : décoché pour un autre perso, le relais est son niveau, pas le tien")
end)

case("zones au choix", function()
    ns.plan.phases = { { id = "p1", steps = {} }, { id = "p2", steps = {} }, { id = "p3", steps = {} } }
    ns.plan.alternatives = {
        { id = "x", remplace = { "p2", "p3" }, retire = { 77 }, steps = {} },
        { id = "y", remplace = "p3", steps = {} },
    }
    local me = who(22)
    local function names(list) local out = {} for _, item in ipairs(list) do out[#out + 1] = item.id end return table.concat(out, ",") end
    local perso = ns.Store.Perso("Test-Royaume")
    equal(names(ns.ZoneOptions(ns.plan.phases[1], me)), "p1", "zones : une phase sans alternative n'offre qu'elle-même")
    equal(names(ns.ZoneOptions(ns.plan.phases[3], me)), "p3,x,y", "zones : celle du plan d'abord, puis celles qui la remplacent")
    ns.SetZone("p2", "x", "Test-Royaume")
    equal(names(ns.RoutePhases(me)), "p1,x", "zones : l'alternative prend la place des deux phases")
    equal((ns.ZoneChoice("p3", me) or {}).id, "x", "zones : le choix vaut pour chaque phase remplacée")
    equal(#ns.StepQuests({ quests = { 76, 77 } }, me), 1, "zones : la quête que la zone choisie retire disparaît")
    ns.SetZone("p3", "y", "Test-Royaume")
    equal(names(ns.RoutePhases(me)), "p1,p2,y", "zones : un choix qui touche la même phase remplace l'ancien")
    perso.zones.p1 = "disparue"
    ns.SetZone("p2", "x", "Test-Royaume")
    equal(perso.zones.p1, nil, "zones : un choix qui n'existe plus dans le plan est effacé")
    ns.SetZone("p2", "p2", "Test-Royaume")
    equal(names(ns.RoutePhases(me)), "p1,p2,p3", "zones : reprendre la zone du plan")
    equal(ns.Covers(nil, "p1"), false, "zones : pas de phase, rien de couvert")
    equal(ns.Covers({ id = "z" }, nil), false, "zones : pas d'id, rien de couvert")
end)

case("moment idéal d'un donjon", function()
    local side = { range = { 17, 26 }, maps = { 1436 } } -- vise le niveau 21
    local function moment(...)
        local best, target = ns.DungeonMoment(side, { ... })
        return (best and best.id or "rien") .. target
    end
    local function leg(id, low, high, map) return { id = id, range = { low, high }, maps = { map } } end
    equal(moment(leg("a", 10, 15, 1), leg("b", 20, 22, 1), leg("c", 27, 30, 1)), "b21", "donjon : l'étape qui couvre le milieu de sa tranche")
    equal(moment(leg("a", 10, 18, 1), leg("b", 23, 30, 1)), "b21", "donjon : sinon l'étape la plus proche, au-dessus")
    equal(moment(leg("a", 10, 19, 1), leg("b", 24, 30, 1)), "a21", "donjon : ou en dessous")
    equal(moment(leg("a", 20, 22, 1), leg("b", 22, 25, 1436)), "b21", "donjon : une carte commune vaut bien un niveau d'écart")
    equal(moment(leg("a", 20, 22, 1), leg("b", 23, 25, 1436)), "a21", "donjon : mais pas deux")
    equal(moment(leg("a", 15, 19, 1436), leg("b", 20, 22, 1)), "b21", "donjon : pas deux non plus en dessous")
    equal(moment(leg("a", 20, 22, 1), leg("b", 20, 22, 1)), "a21", "donjon : à égalité, la première étape du trajet")
    equal(ns.DungeonMoment({ maps = {} }, {}), nil, "donjon : sans tranche de niveaux, pas de moment")
end)
