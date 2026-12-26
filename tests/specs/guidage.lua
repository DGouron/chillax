-- Domain/Guide*.lua : passer d'un hub au suivant, trajet, choix du geste, temps, grottes, passages, foyer.
local ns, kit = ...
local equal, case, heard, who = kit.equal, kit.case, kit.heard, kit.who
local Engine = ns.GuideEngine

-- Une carte de 3000 x 2000 m : 1 % de hauteur = 20 m. Les distances en hauteur se lisent en % directement.
local MAP, OTHER, FAR = 9101, 9102, 9103
local function world()
    C_Map.GetMapWorldSize = function() return 3000, 2000 end
    ns.Questie = nil
    GetUnitSpeed = nil
    ns.CircuitReset()
end
local function at(y) return { map = MAP, x = 50, y = y } end
local function npc(kind, quest, y, extra)
    local gesture = { kind = kind, quest = quest, map = MAP, x = 50, y = y }
    for key, value in pairs(extra or {}) do gesture[key] = value end
    return gesture
end
local function hunt(quest, ys, crowd, extra)
    local gesture = { kind = "faire", quest = quest, points = {} }
    for index, y in ipairs(ys) do gesture.points[index] = { map = MAP, x = 50, y = y, crowd = crowd or 2 } end
    for key, value in pairs(extra or {}) do gesture[key] = value end
    return gesture
end
local function pick(gestures, y, order)
    local gesture = ns.PickGesture(gestures, at(y), nil, order)
    return gesture and gesture.kind .. gesture.quest or "rien"
end

-- Le hub -----------------------------------------------------------------------------------

case("hub vide passé tout seul", function()
    world()
    local ready, retried = true, 0
    ns.Questie = { AvailableReady = function() return ready end }
    ns.QuestDone = function(id) return id == 1 end
    local ns_me = who(22, { 1 })
    ns.Me = function() return ns_me end
    local function found(id, quests, gestures, fast, levels)
        return { phase = { rapide = fast ~= false }, step = { id = id, label = "Hub " .. id, quests = quests, niveaux = levels }, gestures = gestures or {} }
    end
    local since = kit.now
    local function retry() retried = retried + 1; since = kit.now - since end
    local empty = found("v1", { 1, 2, 3 })
    equal(Engine.skipEmptyHub(empty, retry), false, "hub vide : on attend d'abord")
    kit.now = kit.now + 9.9
    equal(Engine.skipEmptyHub(empty, retry), false, "hub vide : pas avant dix secondes")
    kit.now = kit.now + 0.1
    equal(Engine.skipEmptyHub(empty, retry), true, "hub vide : passé à dix secondes")
    equal(ns.ManualState("v1").done, true, "hub vide : il est coché")
    equal(heard("« Hub v1 » passé, rien à y prendre pour l'instant (2 quêtes non faites)"), 1, "hub vide : le chat compte ce qui reste")
    kit.advance(1)
    equal(retried, 1, "hub vide : le cadre est relancé une fois l'attente finie, même si rien ne bouge")
    equal(since >= ns.GUIDE.vide, true, "hub vide : pas avant qu'il puisse être passé")

    local single = found("v2", { 1, 2 })
    Engine.skipEmptyHub(single); kit.now = kit.now + 10; Engine.skipEmptyHub(single)
    equal(heard("(1 quête non faite)"), 1, "hub vide : au singulier")

    -- L'attente repart de zéro si quelque chose apparaît, ou si le hub change.
    local busy = found("v3", { 2 })
    Engine.skipEmptyHub(busy)
    kit.now = kit.now + 6
    busy.gestures = { { kind = "prendre", quest = 2 } }
    equal(Engine.skipEmptyHub(busy), false, "hub vide : une quête apparue, le hub reste")
    busy.gestures = {}
    kit.now = kit.now + 6
    equal(Engine.skipEmptyHub(busy), false, "hub vide : l'attente recommence depuis le début")
    kit.now = kit.now + 6
    Engine.skipEmptyHub(found("v4", { 2 }))
    kit.now = kit.now + 5
    equal(Engine.skipEmptyHub(busy), false, "hub vide : l'attente d'un hub ne sert pas à un autre")

    local function passes(hub)
        Engine.skipEmptyHub(hub)
        kit.now = kit.now + 20
        return Engine.skipEmptyHub(hub)
    end
    equal(passes(found("v5", { 2 }, { { kind = "prendre", quest = 9, ahead = true } })), true, "hub vide : une quête du hub suivant ne retient pas celui-ci")
    equal(passes(found("v6", { 2 }, { { kind = "pv" } })), true, "hub vide : un point de vol non plus")
    equal(passes(found("v7", { 2 }, {}, true, { 40 })), false, "hub vide : une quête trop haute attend ton niveau, on ne le passe pas")
    equal(passes(found("v8", { 2 }, {}, false)), false, "hub vide : hors route rapide, on ne coche rien")
    ready = false
    equal(passes(found("v9", { 2 })), false, "hub vide : Questie n'a pas fini de calculer, on attend")
    equal(Engine.skipEmptyHub(nil), false, "hub vide : pas de hub")
end)

case("hub quitté", function()
    world()
    local me = who(22, {}, {}, { current = false })
    ns.Me = function() return me end
    ns.plan.rapide = { { id = "r1", title = "Une", rapide = true, steps = { { id = "h1", quests = { 1 } }, { id = "h2", quests = { 2 } } } },
        { id = "r2", title = "Deux", rapide = true, steps = { { id = "h3", quests = { 3 } } } } }
    ns.db.perso["Test-Royaume"] = { etapes = {}, rapide = { on = true } }
    local perso = ns.db.perso["Test-Royaume"]
    ns.CharacterKey = function() return "Test-Royaume" end
    local function go(phase, step) Engine.keepForward({ phase = ns.plan.rapide[phase], step = ns.plan.rapide[phase].steps[step] }) end
    local function state(id) local manual = ns.ManualState(id) if not manual then return "vierge" end return manual.done and "coché" or "décoché" end
    go(1, 1)
    equal(perso.rapide.hub .. state("h1"), "h1vierge", "hub quitté : au premier hub, rien à cocher")
    go(1, 2)
    equal(state("h1"), "coché", "hub quitté : le hub d'avant est coché en passant au suivant")
    go(2, 1)
    equal(state("h2"), "coché", "hub quitté : pareil en changeant de zone")
    perso.etapes.h2 = nil
    go(1, 2)
    equal(state("h3"), "vierge", "hub quitté : revenir en arrière ne coche pas le hub plus loin")
    perso.etapes.h2 = { done = false, at = 1 }
    go(2, 1)
    equal(state("h2"), "décoché", "hub quitté : décoché exprès, il le reste")
    Engine.keepForward({ phase = {}, step = { id = "n1" } })
    Engine.keepForward(nil)
    equal(perso.rapide.hub, "h3", "hub quitté : une étape de la route normale n'est pas suivie")
    equal(heard("laissé derrière"), 0, "hub quitté : aucune zone abandonnée, le chat se tait")
    perso.rapide.hub = "disparu"
    go(2, 1)
    equal(state("disparu"), "vierge", "hub quitté : un hub qui n'est plus dans le plan est oublié")
end)

case("zone laissée derrière", function()
    world()
    local me = who(22, {}, {}, { current = true, manual = function(id) return ns.ManualState(id) end })
    ns.Me = function() return me end
    ns.CharacterKey = function() return "Test-Royaume" end
    ns.CurrentMap = function() return OTHER end
    UnitOnTaxi = nil
    ns.plan.rapide = {
        { id = "r1", title = "Une", rapide = true, range = { 12, 20 }, maps = { MAP }, steps = { { id = "h1", quests = { 1 } }, { id = "h2", quests = { 2 }, option = true }, { id = "h3", quests = { 3 } } } },
        { id = "r2", title = "Deux", rapide = true, range = { 19, 29 }, maps = { OTHER }, steps = { { id = "h4", quests = { 4, 5, 6, 7 } } } } }
    ns.db.perso["Test-Royaume"] = { etapes = { h1 = { done = true, at = 1 } }, rapide = { on = true } }
    local _, step = ns.NextStep()
    Engine.keepForward({ phase = ns.plan.rapide[2], step = step })
    equal(step.id, "h4", "zone laissée : la route est passée à la suivante")
    equal((ns.ManualState("h3") or {}).done, true, "zone laissée : son hub obligatoire est coché")
    equal(ns.ManualState("h2"), nil, "zone laissée : la facultative n'est pas touchée")
    equal(ns.ManualState("h1").at, 1, "zone laissée : un hub déjà coché garde sa date")
    equal(heard("Une laissé derrière"), 1, "zone laissée : le chat la nomme")
end)

-- Le trajet ----------------------------------------------------------------------------------

case("étape du trajet", function()
    world()
    local legs = {
        { type = "vol", vers = 2 }, { type = "pv", sur = 2 }, { type = "tram", sur = 2, vers = 3 },
        { type = "marche", sur = 3, par = { 4, 5 }, vers = 6 }, { type = "pv", sur = 6 },
    }
    equal(ns.TravelLegIndex(legs, 99), 1, "trajet : de n'importe où, le vol")
    equal(ns.TravelLegIndex(legs, 2), 2, "trajet : arrivé en vol, le point de vol de la ville")
    ns.db.perso["Gros-Royaume"] = { etapes = {}, pv = { [2] = 1 } }
    equal(ns.TravelLegIndex(legs, 2), 3, "trajet : point de vol pris, le tram")
    equal(ns.TravelLegIndex(legs, 3), 4, "trajet : descendu du tram, à pied")
    equal(ns.TravelLegIndex(legs, 5), 4, "trajet : sur une carte traversée, toujours à pied")
    equal(ns.TravelLegIndex(legs, 6), 5, "trajet : arrivé, le point de vol")
    ns.db.perso["Gros-Royaume"].pv[6] = 1
    equal(ns.TravelLegIndex(legs, 6), nil, "trajet : tout est fait")
    equal(ns.TravelLegIndex({ { type = "bateau", sur = 7, vers = 8 }, { type = "vol", vers = 9 } }, 99), 2, "trajet : le vol passe avant un bateau qui part d'ailleurs")
    equal(ns.TravelLegIndex({ { type = "bateau", sur = 7, vers = 8 }, { type = "tram", sur = 8, vers = 9 } }, 99), 1, "trajet : aucune étape d'ici, la première")
end)

case("trajet affiché ou non", function()
    world()
    ns.WorldGap = function() return nil end
    local phase = { maps = { MAP }, voyage = { { type = "bateau", sur = OTHER, vers = MAP, x = 10, y = 20 } } }
    local hub = { phase = phase, step = {} }
    local pos = { map = OTHER, x = 50, y = 50 }
    local travel = ns.Travel(hub, pos)
    equal(travel.target.x .. "," .. travel.target.y, "10,20", "trajet : la flèche vise le quai")
    equal(ns.Travel(hub, pos, 12), nil, "trajet : un geste du hub est sur ta carte, pas de trajet")
    equal(ns.Travel(hub, { map = MAP, x = 1, y = 1 }), nil, "trajet : déjà dans la zone, pas de trajet")
    equal(ns.Travel(hub, nil), nil, "trajet : position inconnue, pas de trajet")
    phase.voyage = {}
    equal(ns.Travel(hub, pos), nil, "trajet : zone sans étapes, pas de trajet")
end)

case("vol direct", function()
    world()
    ns.WorldGap = function(_, map) return map == MAP and 500 or nil end
    local phase = { maps = { MAP }, title = "Zone", voyage = {
        { type = "bateau", sur = OTHER, vers = MAP }, { type = "pv", sur = MAP, texte = "Point de vol : Auberdine" } } }
    local hub, pos = { phase = phase, step = {} }, { map = FAR, x = 50, y = 50 }
    equal(ns.Travel(hub, pos).leg.type, "bateau", "vol direct : point de vol pas encore pris, le trajet du plan")
    ns.db.perso["Gros-Royaume"] = { etapes = {}, pv = { [MAP] = 1 } }
    local travel = ns.Travel(hub, pos)
    equal(travel.leg.type .. " " .. travel.leg.texte, "vol Vol pour Auberdine", "vol direct : le point de vol est connu, on y vole")
    equal(ns.Travel(hub, { map = OTHER, x = 1, y = 1 }).leg.type, "bateau", "vol direct : au départ du bateau, on prend le bateau")
    ns.WorldGap = function() return nil end
    equal(ns.Travel(hub, pos).leg.type, "bateau", "vol direct : autre continent, pas de vol")
end)

case("maître de vol le plus proche", function()
    world()
    local gaps = { [1] = 300, [2] = 100, [3] = 200 }
    ns.Questie = { NpcPosition = function(id, map) return id < 9 and { map = map, x = id, y = 1 } or { map = 1, x = 1, y = 1 } end,
        NpcName = function(id) return "Maître " .. id end }
    ns.WorldGap = function(_, map) return gaps[map] end
    ns.plan.vols = { { map = 1, pnj = 1 }, { map = 2, pnj = 2 }, { map = 3, pnj = 3 }, { map = 4, pnj = 4 }, { map = 5, pnj = 9 } }
    equal(ns.NearestFlightMaster(at(50)).npc, "Maître 2", "maître de vol : le plus proche")
    equal(ns.NearestFlightMaster(at(50), 2).npc, "Maître 3", "maître de vol : pas celui de l'arrivée")
    gaps = { [2] = 100, [3] = 100 }
    equal(ns.NearestFlightMaster(at(50)).npc, "Maître 2", "maître de vol : à égalité, le premier (la flèche n'hésite pas)")
    ns.plan.vols[6] = { map = MAP, pnj = 6 }
    gaps = { [2] = 1000 }
    ns.Questie.NpcPosition = function(id, map) return { map = map, x = 50, y = 60 } end
    equal(ns.NearestFlightMaster(at(50)).map, MAP, "maître de vol : sans coordonnées du monde, la distance sur ta carte (200 m)")
    gaps, ns.plan.vols[6] = {}, nil
    equal(ns.NearestFlightMaster(at(50)), nil, "maître de vol : aucun sur ce continent")
end)

case("où vise une étape", function()
    world()
    ns.WorldGap = function() return nil end
    local phase = { maps = { MAP } }
    local hub = { phase = phase, step = { ou = { { map = MAP, x = 7, y = 8, nom = "Camp" } } } }
    local function target(from, fields)
        phase.voyage = { fields }
        local travel = ns.Travel(hub, { map = from, x = 50, y = 50 })
        return travel.target and kit.text(travel.target.map, travel.target.x, travel.target.y) or "rien"
    end
    local walk = { type = "marche", sur = OTHER, par = { FAR }, vers = MAP, x = 11, y = 12 }
    equal(target(OTHER, walk), OTHER .. " 11 12", "cible : à pied, le point de sortie du plan")
    equal(target(FAR, walk), MAP .. " 7 8", "cible : sur une carte traversée, sans passage connu, le hub")
    ns.db.passages = { [FAR] = { [MAP] = { x = 21, y = 22 } } }
    equal(target(FAR, walk), FAR .. " 21 22", "cible : le passage appris, sinon")
    ns.db.passages = nil
    ns.Questie = { NpcPosition = function(id, map) return id == 5 and { map = map, x = 31, y = 32 } or nil end, NpcName = function() return "Guide" end }
    walk.pnj = 5
    equal(target(FAR, walk), MAP .. " 31 32", "cible : le PNJ d'arrivée passe avant le lieu du hub")
    local boat = { type = "bateau", sur = OTHER, vers = MAP, pnj = 5, x = 11, y = 12 }
    equal(target(OTHER, boat), OTHER .. " 31 32", "cible : bateau, le PNJ du quai")
    boat.pnj = 6
    equal(target(OTHER, boat), OTHER .. " 11 12", "cible : PNJ introuvable, le point du plan")
    boat.x = nil
    equal(target(OTHER, boat), "rien", "cible : aucun repère, le texte seul")
    ns.db.passages = { [OTHER] = { [MAP] = { x = 41, y = 42 } } }
    equal(target(OTHER, boat), OTHER .. " 41 42", "cible : ou le passage appris")
    hub.step.ou, walk.pnj, ns.db.passages = nil, nil, nil
    equal(target(FAR, walk), "rien", "cible : à pied sans rien de connu, le texte seul")
end)

-- Le choix du geste --------------------------------------------------------------------------

case("ordre des gestes", function()
    world()
    local take, give = npc("prendre", 1, 58), npc("rendre", 2, 51)
    equal(pick({ give, take }, 50), "prendre1", "geste : on prend tout ce qui est à portée avant de rendre")
    take.y = 58.1
    equal(pick({ give, take }, 50), "rendre2", "geste : hors de portée, prendre attend")
    equal(pick({ hunt(3, { 52 }), npc("rendre", 2, 60) }, 50), "faire3", "geste : l'objectif avant un rendu lointain")
    equal(pick({ hunt(3, { 90 }), npc("rendre", 2, 60) }, 50), "faire3", "geste : même s'il est plus loin")
    equal(pick({ npc("prendre", 1, 60), npc("rendre", 2, 80) }, 50), "rendre2", "geste : au loin, rendre avant prendre")
    equal(pick({ npc("reprendre", 1, 60), npc("prendre", 2, 90) }, 50), "prendre2", "geste : reprendre une quête ratée après les autres")
    equal(pick({ npc("rendre", 1, 57), npc("rendre", 2, 54) }, 50), "rendre2", "geste : le plus proche des deux")
    equal(pick({ npc("rendre", 1, 54), npc("rendre", 2, 46) }, 50), "rendre1", "geste : à égalité, le premier de la liste (la flèche n'hésite pas)")
    equal(pick({ npc("prendre", 1, 55, { ahead = true }) }, 50), "prendre1", "geste : une quête du hub suivant, à un camp de toi")
    equal(pick({ npc("prendre", 1, 55.1, { ahead = true }) }, 50), "rien", "geste : un peu plus loin, on ne se détourne pas")
    local stop = npc("pv", 0, 57)
    equal(pick({ npc("prendre", 1, 51), stop }, 50), "pv0", "geste : un point de vol à portée d'abord")
    stop.y = 60
    equal(pick({ npc("prendre", 1, 90), stop }, 50), "prendre1", "geste : un point de vol lointain en dernier")
    equal(pick({ npc("rendre", 1, 51, { ailleurs = true }), npc("prendre", 2, 90) }, 50), "prendre2", "geste : ce qui se rend hors de la zone après tout le reste")
    equal(pick({}, 50), "rien", "geste : rien à faire")
    local gesture, point, gap = ns.PickGesture({ npc("prendre", 1, 57) }, at(50))
    equal(gap, 7, "geste : la distance est en % de la hauteur de la carte")
    equal(point, gesture, "geste : la flèche vise le PNJ")
    _, _, gap = ns.PickGesture({ { kind = "prendre", quest = 1, map = OTHER, x = 1, y = 1 } }, at(50))
    equal(gap, nil, "geste : sur une autre carte, pas de distance")
end)

case("camps", function()
    world()
    local mixed = hunt(1, { 90, 70 })
    mixed.points[3] = { map = MAP, x = 50, y = 51, crowd = 1 }
    local _, point = ns.PickGesture({ mixed }, at(50))
    equal(point.y, 70, "camp : le camp le plus proche, pas le monstre isolé à côté de toi")
    local lone = hunt(1, { 90, 60 }, 1)
    _, point = ns.PickGesture({ lone }, at(50))
    equal(point.y, 60, "camp : sans camp, le monstre isolé le plus proche")
    -- Le circuit : quitter un camp l'écarte, lui et ses voisins, jusqu'au retour des monstres.
    local round = hunt(1, { 60, 64, 66, 80 })
    local function aim(y) return (select(2, ns.PickGesture({ round }, at(y)))).y end
    ns.CircuitTick(round, round.points[1], at(61.6))
    ns.CircuitTick(round, round.points[1], at(50))
    equal(aim(50), 60, "circuit : passer à côté d'un camp n'est pas y aller")
    ns.CircuitTick(round, round.points[1], at(61.5))
    ns.CircuitTick(round, round.points[1], at(65))
    equal(aim(50), 60, "circuit : encore dans le camp, il reste la cible")
    ns.CircuitTick(round, round.points[1], at(65.1))
    equal(aim(50), 66, "circuit : le camp quitté et son voisin sont écartés")
    kit.now = kit.now + 299
    equal(aim(50), 66, "circuit : pendant cinq minutes")
    kit.now = kit.now + 1
    equal(aim(50), 60, "circuit : puis les monstres sont revenus")
end)

case("ordre planifié", function()
    world()
    local one, two = hunt(1, { 60 }), hunt(2, { 90 })
    local order = { [1] = 2, [2] = 1 }
    equal(pick({ one, two }, 50, order), "faire2", "plan : la flèche suit l'ordre, pas le plus proche")
    equal(pick({ one, two }, 55, order), "faire1", "plan : déjà dans un camp de l'autre quête, autant la faire")
    equal(pick({ one, two }, 54.9, order), "faire2", "plan : juste hors du camp, le plan reprend")
    equal(pick({ hunt(3, { 58 }), one, two }, 50, order), "faire2", "plan : une quête hors du plan ne le casse pas")
    ns.CircuitTick(two, two.points[1], at(90))
    ns.CircuitTick(two, two.points[1], at(50))
    equal(pick({ one, two }, 50, order), "faire1", "plan : la chasse commencée, c'est le circuit de camps qui décide")
end)

-- Le temps -----------------------------------------------------------------------------------

case("temps et détours", function()
    world()
    equal(ns.GestureSeconds({ kind = "faire", texts = { "Loup : 3/8", "Ours : 2 / 2", "Explorer" } }), 185, "temps : cinq loups, aucun ours, un lieu")
    equal(ns.GestureSeconds({ kind = "faire", texts = { "Ours : 5/2" } }), 60, "temps : plus rien à compter, le temps d'un objectif")
    equal(ns.GestureSeconds({ kind = "prendre" }), 10, "temps : parler à un PNJ")
    equal(ns.DetourText(2), "détour 5 s, le chrono tient", "détour : au moins cinq secondes")
    equal(ns.DetourText(22), "détour 20 s, le chrono tient", "détour : arrondi à cinq secondes")
    equal(ns.DetourText(23), "détour 25 s, le chrono tient", "détour : au plus proche")

    -- 7 m/s, 1 % = 20 m. Quête à 35 % (100 s), rien à y tuer mais 60 s sur place, retour au PNJ d'ici (100 s) et 10 s
    -- pour rendre : 270 s. Prendre en route, à 7 % : 10 s de plus. (270 + 10) × 1,3 + 30 = 394 s.
    local function timed(left)
        local goal = hunt(1, { 85 }, 2, { timed = true, deadline = kit.now + left })
        goal.follow = function() return npc("rendre", 1, 50) end
        return goal
    end
    local function first(left, spent)
        local gesture, _, _, extra = ns.PickGesture({ timed(left), npc("prendre", 2, 57) }, at(50), spent)
        return gesture.quest .. (extra and string.format("+%.0f", extra) or "")
    end
    equal(first(394.1), "2+10", "chrono : le détour tient tout juste, on prend la quête en passant")
    equal(first(393.9), "1", "chrono : une fraction de seconde de moins, la quête chronométrée d'abord")
    equal(first(494.1, 100), "2+10", "chrono : le temps déjà passé dans la tournée compte")
    equal(first(493.9, 100), "1", "chrono : et peut faire renoncer au détour")
    GetUnitSpeed = function() return 0, 14 end
    equal(first(264.1), "2+10", "chrono : à cheval, le même détour tient avec moins de temps")
    local far = ns.PickGesture({ timed(5000), npc("prendre", 2, 58.1) }, at(50))
    equal(far.quest, 1, "chrono : un PNJ hors de portée ne détourne jamais")
    local near = ns.PickGesture({ timed(5000), npc("prendre", 2, 57), npc("prendre", 3, 52), npc("prendre", 4, 55) }, at(50))
    equal(near.quest, 3, "chrono : de plusieurs détours possibles, le plus proche")
    local both = { npc("rendre", 1, 60, { timed = true, deadline = kit.now + 90 }), npc("rendre", 2, 60, { timed = true, deadline = kit.now + 80 }) }
    equal(ns.ChronoGesture(both).quest, 2, "chrono : la plus pressée des deux")
    equal(ns.ChronoGesture({ npc("rendre", 1, 60) }), nil, "chrono : aucune quête chronométrée")
end)

case("tournée simulée", function()
    world()
    local goal = hunt(1, { 70 })
    goal.follow = function() return npc("rendre", 1, 50) end
    local hub = { gestures = { goal, npc("prendre", 2, 52) } }
    local function tour(limit)
        local out = {}
        for _, item in ipairs(ns.GestureTour(hub, at(50), limit, false)) do out[#out + 1] = item.gesture.kind .. item.gesture.quest end
        return table.concat(out, ",")
    end
    equal(tour(), "prendre2,faire1,rendre1", "tournée : prendre, faire, puis revenir rendre")
    equal(tour(2), "prendre2,faire1", "tournée : pas plus de gestes que demandé")
    equal(#hub.gestures, 2, "tournée : la simulation ne touche pas aux gestes du hub")
    equal(#ns.GestureTour(nil, at(50), nil, false), 0, "tournée : pas de hub")
end)

case("objectifs en chemin", function()
    world()
    local target = npc("rendre", 9, 70)
    local function onWay(y, x, goalY)
        target.y = goalY or 70
        local other = { kind = "faire", quest = 1, points = { { map = MAP, x = x or 50, y = y } } }
        return ns.OnTheWay({ target, other }, target, at(50), target)[1] == true
    end
    -- 1 % de largeur vaut 1,5 % de hauteur : 2 % sur le côté = 3 % d'écart.
    equal(onWay(60, 52), true, "en chemin : à 3 % du trajet, on le fait en passant")
    equal(onWay(60, 52.1), false, "en chemin : un peu plus loin, non")
    equal(onWay(49), false, "en chemin : derrière toi, non")
    equal(onWay(71), false, "en chemin : après l'arrivée, non")
    equal(onWay(53, 50, 56), false, "en chemin : trajet de quelques pas, rien à signaler")
    equal(onWay(53, 50, 56.1), true, "en chemin : trajet un peu plus long, si")
    equal(next(ns.OnTheWay({ hunt(1, { 60 }) }, nil, at(50), { map = OTHER, x = 1, y = 1 })), nil, "en chemin : cible sur une autre carte, rien")
end)

-- Repères ------------------------------------------------------------------------------------

case("distances et flèche", function()
    world()
    equal(Engine.distanceText(987), "985 m", "distance : arrondie à cinq mètres")
    equal(Engine.distanceText(1000), "1,0 km", "distance : en kilomètres, virgule française")
    equal(Engine.distanceText(12), "10 m", "distance : 12 m, dix")
    equal(Engine.distanceText(13), "15 m", "distance : 13 m, quinze")
    local gap, dx, dy = ns.Gap({ map = MAP, x = 50, y = 50 }, MAP, 52, 46)
    equal(string.format("%.0f %.0f %.0f", gap, dx, dy), "5 3 -4", "distance : l'est et l'ouest à l'échelle de la carte")
    local yards, _, _, there = ns.Aim(at(50), { map = MAP, x = 50, y = 51.5 })
    equal(kit.text(yards, there), "30 true", "distance : à 1,5 %, tu y es")
    equal(select(4, ns.Aim(at(50), { map = MAP, x = 50, y = 51.6 })), false, "distance : à 1,6 %, pas encore")
    C_Map.GetMapWorldSize = nil
    CreateVector2D = nil
    equal((ns.Gap({ map = 9150, x = 50, y = 50 }, 9150, 52, 50)), 3, "distance : taille de carte inconnue, proportion habituelle")
end)

case("pierre de foyer", function()
    world()
    local start, duration, enabled = 0, 0, 1
    C_Container.GetItemCooldown = function() return start, duration, enabled end
    local function advice(seconds) return ns.HearthAdvice(seconds).action end
    equal(ns.HearthCooldown(), 0, "foyer : prête")
    equal(advice(180), "use", "foyer : un long trajet, on l'utilise")
    equal(advice(179), "save", "foyer : un trajet court, on la garde")
    equal(advice(0), "ready", "foyer : pas de trajet, elle est prête")
    start, duration = kit.now - 600, 1800
    equal(ns.HearthCooldown(), 1200, "foyer : vingt minutes de recharge restantes")
    equal(advice(1200), "wait", "foyer : elle sera prête à l'arrivée")
    equal(advice(1199), "cooldown", "foyer : elle ne le sera pas")
    equal(ns.HearthAdvice(0).reason:find("20", 1, true) ~= nil, true, "foyer : le conseil dit combien de minutes")
    enabled = 0
    equal(ns.HearthCooldown(), 0, "foyer : recharge pas commencée")
    enabled, start = 1, kit.now - 2000
    equal(ns.HearthCooldown(), 0, "foyer : recharge finie, jamais négative")
end)

case("niveau à atteindre", function()
    world()
    ns.Zone = function() return "Orneval" end
    ns.Skill = function() return nil end
    local required = { [1] = 25, [2] = 24, [3] = 22 }
    ns.Questie = { QuestInfo = function(id) return { requiredLevel = required[id] } end }
    local function goal(level, ...)
        local gestures = {}
        for index, id in ipairs({ ... }) do gestures[index] = { quest = id, ahead = true } end
        local result = ns.GrindTarget({ step = {}, phase = { niveaux = { 23, 30 } }, gestures = gestures }, who(level))
        return result and result.targetLevel .. "-" .. result.missing or "rien"
    end
    equal(goal(22, 1, 2, 3), "24-2", "niveau : la première quête à venir s'ouvre au niveau 24")
    equal(goal(22), "23-1", "niveau : sinon le début de la zone")
    equal(goal(23), "rien", "niveau : la zone est à ta mesure")
    equal(ns.GrindTarget(nil, who(22)), nil, "niveau : pas de hub")
end)

case("entrées de grottes", function()
    world()
    local spot, indoors, zone = nil, false, ""
    ns.PlayerSpot = function() return spot end
    IsIndoors = function() return indoors end
    GetSubZoneText = function() return zone end
    local function step(x, y, inside, name, map) spot, indoors, zone = { map = map or MAP, x = x, y = y }, inside, name or ""; ns.LearnCaves() end
    local function caves() return #(ns.db.entrees and ns.db.entrees[MAP] or {}) end
    spot = nil; ns.LearnCaves()
    step(50, 50, true, "Mine")
    equal(caves(), 0, "grotte : connecté dedans, on n'a pas vu l'entrée")
    step(50, 50, false); step(50, 51, true, "")
    equal(caves(), 0, "grotte : un intérieur sans nom ne s'apprend pas")
    step(50, 50, false, "", OTHER); step(50, 51, true, "Mine")
    equal(caves(), 0, "grotte : changer de carte n'est pas passer une porte")
    step(50, 50, false); step(50, 52, true, "Mine"); step(48, 60, true, "Mine"); step(53, 55, true, "Mine")
    local mine = ns.db.entrees[MAP][1]
    equal(kit.text(mine.x, mine.y), "50 51", "grotte : l'entrée est entre le dernier pas dehors et le premier dedans")
    equal(kit.text(mine.minX, mine.maxX, mine.minY, mine.maxY), "48 53 52 60", "grotte : l'étendue suit tes pas")
    step(50, 53, false); step(50, 55, true, "Mine")
    equal(caves(), 1, "grotte : une porte à 3 % est la même")
    step(50, 54, false); step(50, 54.4, true, "Mine")
    equal(caves(), 2, "grotte : plus loin, c'est une autre entrée")
    indoors, zone = false, ""
    ns.LearnCaves()
    ns.db.entrees[MAP][2] = nil
    local function through(x, y) return ns.ThroughEntrance({ map = MAP, x = x, y = y }).entree or "direct" end
    equal(through(47, 51), "Mine", "grotte : objectif au bord de l'intérieur connu, par l'entrée")
    equal(through(46.9, 55), "direct", "grotte : à l'ouest de l'intérieur, tout droit")
    equal(through(54.1, 55), "direct", "grotte : à l'est, tout droit")
    equal(through(50, 50.9), "direct", "grotte : au nord, tout droit")
    equal(through(50, 61.1), "direct", "grotte : au sud, tout droit")
    indoors, zone = true, "Mine"
    equal(through(50, 55), "direct", "grotte : déjà dedans, tout droit")
end)

case("passages et points de vol appris", function()
    world()
    local spot, taxi, dead = nil, false, false
    ns.PlayerSpot = function() return spot end
    UnitOnTaxi = function() return taxi end
    UnitIsDeadOrGhost = function() return dead end
    IsSwimming, IsFalling, IsIndoors = nil, nil, nil
    -- Deux cartes l'une sous l'autre : y = 100 sur la première touche y = 0 sur la seconde.
    ns.WorldPos = function(map, x, y) return { continent = map == FAR and 2 or 1, north = (map == OTHER and -2000 or 0) - y * 20, west = -x * 30 } end
    local function step(map, x, y) spot = { map = map, x = x, y = y }; ns.LearnPassages() end
    local function door(from, to) local p = ns.Passage(from, to) return p and kit.text(p.x, p.y) or "inconnu" end
    spot = nil; ns.LearnPassages()
    step(MAP, 40, 99); step(OTHER, 40, 2)
    equal(door(MAP, OTHER), "40 99", "passage : 60 m d'une seconde à l'autre, un pas de course")
    step(MAP, 20, 99); step(OTHER, 20, 2.1)
    equal(door(MAP, OTHER), "40 99", "passage : 62 m, c'est un saut, rien appris")
    step(OTHER, 30, 1); step(FAR, 30, 1)
    equal(door(OTHER, FAR), "inconnu", "passage : pas d'un continent à l'autre")
    dead = true; step(OTHER, 41, 1); step(MAP, 41, 99); dead = false
    step(MAP, 41, 99)
    equal(door(OTHER, MAP), "inconnu", "passage : un fantôme n'apprend rien")
    equal((ns.Perso().pv or {})[MAP], nil, "vol : marcher ne fait pas connaître un point de vol")
    taxi = true; step(MAP, 41, 99)
    equal((ns.Perso().pv or {})[MAP] ~= nil, true, "vol : décoller fait connaître celui d'ici")
    step(FAR, 1, 1)
    equal((ns.Perso().pv or {})[FAR], nil, "vol : survoler une carte, non")
    taxi = false; step(OTHER, 1, 1)
    equal((ns.Perso().pv or {})[OTHER] ~= nil, true, "vol : atterrir, si")
end)

-- Les gestes d'un hub --------------------------------------------------------------------------

-- Un hub dont tout est inventé : journal, donneurs, points d'objectif.
local function hubWorld()
    world()
    local state = { log = {}, info = {}, points = {}, places = {}, closed = {}, me = who(22), here = MAP, calls = 0 }
    ns.Me = function() return state.me end
    ns.CurrentMap = function() return state.here end
    ns.QuestLog = function() return state.log end
    ns.GuideTarget = function() return state.phase, state.step end
    ns.Questie = {
        QuestInfo = function(id) return state.info[id] end,
        IsAvailable = function(id) return not state.closed[id] end,
        NpcPosition = function(id) return state.places[id] end,
        NpcName = function(id) return "PNJ " .. id end,
        ObjectivePoints = function(id, map) state.calls = state.calls + 1 return map == MAP and state.points[id] or {} end,
    }
    function state.set(...) -- un ensemble de hubs, le premier en cours
        state.phase = { id = "p", title = "Zone", rapide = true, maps = { MAP, OTHER }, steps = { ... } }
        state.step = state.phase.steps[1]
        Engine.clearPoints()
    end
    function state.kinds()
        local out = {}
        for _, g in ipairs(ns.HubGestures().gestures) do
            out[#out + 1] = g.kind .. (g.quest or "") .. (g.ahead and "+" or "") .. (g.ailleurs and "!" or "")
        end
        return table.concat(out, " ")
    end
    return state
end

case("points d'objectif et camps", function()
    local state = hubWorld()
    state.set({ id = "c1", quests = { 1 } })
    state.log = { { id = 1, title = "Loups", objectives = { { text = "Loup : 0/8" } } } }
    -- 1 % de largeur = 1,5 % de hauteur ; un camp : au moins deux autres points à 5 % ou moins.
    state.points[1] = { { x = 20, y = 20 }, { x = 20, y = 25 }, { x = 22, y = 22 }, { x = 20, y = 27.5 }, { x = 60, y = 60 }, { x = 64, y = 60 }, { x = 57, y = 60 } }
    local function crowds()
        local out = {}
        Engine.clearPoints()
        for _, p in ipairs(ns.HubGestures().gestures[1].points) do out[#out + 1] = p.x .. "," .. p.y .. (p.crowd >= 2 and "camp" or "seul") end
        return table.concat(out, " ")
    end
    equal(crowds(), "20,20camp 20,25camp 22,22camp 20,27.5seul 60,60seul 64,60seul 57,60seul",
        "camp : deux voisins à 5 % au plus, à l'échelle de la carte")
    -- Les apparitions collées n'en font qu'une, sauf pour deux objectifs différents.
    state.points[1] = { { x = 20, y = 20 }, { x = 20.1, y = 20.1 }, { x = 20.1, y = 20.2, objective = 2 }, { x = 20, y = 24 } }
    equal(crowds(), "20,20camp 20.1,20.2camp 20,24camp", "camp : les points collés sont réunis, un par objectif")
    -- Le calcul est gardé tant que les objectifs ne changent pas.
    Engine.clearPoints()
    state.calls = 0
    ns.HubGestures(); ns.HubGestures()
    equal(state.calls, 2, "camp : une lecture par carte de la zone, pas à chaque seconde")
    state.log[1].objectives[1].done = true
    ns.HubGestures()
    equal(state.calls, 4, "camp : un objectif rempli fait relire les points")
    state.points[1], state.phase.maps = { { x = 1, y = 1 } }, { MAP }
    kit.fire("ZONE_CHANGED_NEW_AREA")
    equal(ns.HubGestures().gestures[1].points[1].map, MAP, "camp : chaque point connaît sa carte")
end)

case("gestes d'un hub", function()
    local state = hubWorld()
    state.set({ id = "c1", quests = { 1, 2, 3, 4 }, bonus = { 4 } }, { id = "c2", quests = { 5, 6, 7 }, bonus = { 7 } }, { id = "c3", quests = { 8, 9 } })
    state.closed[3] = true
    state.log = { { id = 2, title = "Prise", objectives = { { text = "A : 1/2", done = true }, { text = "B : 0/4" } } }, { id = 6, title = "En avance" }, { id = 9, title = "Loin" } }
    equal(state.kinds(), "prendre1 faire2 faire6 faire9 prendre5+", "hub : à prendre, en cours (toute la zone), puis le hub suivant seulement")
    local hub = ns.HubGestures()
    equal(hub.gestures[2].note, "B : 0/4", "hub : le texte dit le premier objectif pas rempli")
    equal(hub.gestures[2].texts[1] == nil and hub.gestures[2].texts[2], "B : 0/4", "hub : chaque texte garde le rang de son objectif")
    equal(#hub.current, 3, "hub : les quêtes en cours, pour la liste sous la flèche")
    equal(hub.done .. "/" .. hub.needed, "0/3", "hub : avancement, sans le bonus pas pris")
    equal(table.concat(hub.maps, ","), MAP .. "," .. OTHER, "hub : les cartes de la zone")
    state.here = OTHER
    equal(table.concat(ns.HubGestures().maps, ","), OTHER .. "," .. MAP, "hub : la tienne d'abord, sans doublon")
    state.here = FAR
    equal(table.concat(ns.HubGestures().maps, ","), MAP .. "," .. OTHER, "hub : hors de la zone, ses cartes seulement")
    state.phase = nil
    equal(ns.HubGestures(), nil, "hub : pas de cible, pas de hub")
end)

-- Astranaar, prêtre niveau 23 : il ne restait que deux livraisons pour les Serres-Rocheuses, hors de la route, et
-- une suite dont la quête d'avant est dans le hub d'après. Le hub ne finissait jamais, la flèche partait là-bas.
case("livraisons hors de la zone et suites", function()
    local state = hubWorld()
    state.me = who(22, { 1 }, { 2 })
    local first = { id = "c1", quests = { 1, 2, 3 }, niveaux = { 20, 20, 30 } }
    local second = { id = "c2", quests = { 4 }, niveaux = { 21 } }
    state.set(first, second)
    ns.plan.rapide = { state.phase }
    state.info[2] = { finisherId = 12, delivery = true }
    state.places[12] = { map = FAR, x = 1, y = 1 }
    local function count() local counted, done = ns.StepCounts(first, state.me) return counted .. "/" .. done end
    equal(count(), "1/1", "livraison : à rendre hors de la zone, elle ne compte plus pour le hub")
    equal(ns.StepStatus(first, state.me).done, true, "livraison : le hub est fini, la route continue")
    state.places[12].map = OTHER
    equal(count(), "2/1", "livraison : à rendre dans la zone, elle compte")
    state.info[2].delivery, state.places[12].map = false, FAR
    equal(count(), "2/1", "livraison : des objectifs à faire ici, elle compte encore")

    -- Prise dans une autre zone de la route, elle se rend en arrivant ici.
    state.log, state.info[60] = { { id = 60, title = "Lettre", objectives = {}, finisherId = 12 } }, { finisherId = 12, delivery = true }
    state.step = second
    equal(state.kinds():find("60") == nil, true, "livraison : d'une autre zone, rendue encore ailleurs, on n'en parle pas")
    state.places[12].map = MAP
    equal(state.kinds():match("%S+60%S*"), "rendre60", "livraison : arrivé dans sa zone, elle est à rendre")
    state.log, state.step = {}, first

    -- Une quête à ton niveau mais fermée, à côté d'une trop haute : le hub est passé au lieu de bloquer.
    ns.Questie.AvailableReady = function() return true end
    local stuck = { phase = state.phase, step = { id = "c5", label = "Bloqué", quests = { 6, 3 }, niveaux = { 20, 30 } }, gestures = { { kind = "rendre", quest = 2, ailleurs = true } } }
    Engine.skipEmptyHub(stuck)
    kit.now = kit.now + ns.GUIDE.vide
    equal(Engine.skipEmptyHub(stuck), true, "hub bloqué : passé, même avec une quête trop haute")
    stuck.step = { id = "c6", label = "Haut", quests = { 3 }, niveaux = { 30 } }
    Engine.skipEmptyHub(stuck)
    kit.now = kit.now + ns.GUIDE.vide
    equal(Engine.skipEmptyHub(stuck), false, "hub trop haut : il attend toujours ton niveau")

    -- La suite débloquée d'un hub passé : en passant à côté du donneur, pas de retour exprès.
    local links = {}
    ns.Questie.QuestLinks = function(id) return links[id] end
    first.quests, first.niveaux, state.step, state.me = { 1, 7, 8 }, nil, second, who(22, { 1 })
    state.set({ id = "c0", quests = { 1, 7, 8 } }, second)
    state.step = second
    links[7] = { level = 21, single = { 4 } }
    state.closed[7] = true
    equal(state.kinds(), "prendre4", "suite : pas encore débloquée, ni une quête simplement laissée")
    state.closed[7], state.me = nil, who(22, { 1, 4 })
    equal(state.kinds(), "prendre7+", "suite : débloquée, à prendre seulement en passant")
end)

case("à rendre", function()
    local state = hubWorld()
    state.set({ id = "c1", quests = { 1, 2, 3 } })
    state.log = { { id = 1, title = "Finie", complete = true, finisherId = 11 }, { id = 2, title = "Livraison", objectives = {} }, { id = 3, title = "Escorte", objectives = {} } }
    state.info[2], state.info[3] = { finisherId = 12, delivery = true }, { finisherId = 12, delivery = false }
    state.places = { [11] = { map = OTHER, x = 5, y = 6 }, [12] = { map = FAR, x = 1, y = 1 } }
    equal(state.kinds(), "rendre1 rendre2! faire3", "rendre : finie ici, livraison lointaine, escorte encore à faire")
    local hub = ns.HubGestures()
    equal(hub.gestures[1].npc .. " " .. hub.gestures[1].x, "PNJ 11 5", "rendre : le PNJ et sa position")
    equal(hub.gestures[1].name, "Finie", "rendre : le nom du journal")
    state.log[2].failed = true
    equal(state.kinds(), "rendre1 reprendre2 faire3", "rendre : ratée, elle se reprend")
    -- Une quête finie d'une autre zone, rendue ici, est proposée ; rendue ailleurs, non.
    state.log = { { id = 50, title = "Venue d'ailleurs", complete = true, finisherId = 11 }, { id = 51, complete = true, finisherId = 12 }, { id = 52, finisherId = 11 } }
    state.closed = { [1] = true, [2] = true, [3] = true }
    equal(state.kinds(), "rendre50", "rendre : une quête d'une autre zone, seulement si elle est finie et se rend ici")
    state.log[1].complete, state.log[1].timeLeft = false, 90
    equal(ns.HubGestures().gestures[1].deadline, kit.now + 90, "rendre : une quête chronométrée hors du hub garde son échéance")
    state.log[1].failed = true
    equal(state.kinds(), "", "rendre : chronométrée mais ratée hors du hub, on n'en parle plus")
end)

case("donneur, sinon objet, sinon hub", function()
    local state = hubWorld()
    state.set({ id = "c1", quests = { 1 }, ou = { { map = MAP, x = 30, y = 31, nom = "Camp" } } })
    local function take() local g = ns.HubGestures().gestures[1] return g.npc .. " " .. g.x .. " " .. g.name end
    equal(take(), "Camp 30 Quête 1", "prendre : donneur inconnu, le lieu du hub")
    state.info[1] = { name = "Avis", starterObjectId = 40 }
    ns.Questie.ObjectPosition = function() return { map = MAP, x = 44, y = 1 } end
    ns.Questie.ObjectName = function() return nil end
    equal(take(), "objet : à cliquer 44 Avis", "prendre : un objet sans nom reste indiqué")
    state.info[1].starterId, state.places[41] = 41, { map = MAP, x = 45, y = 1 }
    equal(take(), "PNJ 41 45 Avis", "prendre : le donneur d'abord")
    -- La suite : les objectifs, ou directement le rendu s'il n'y a rien à faire.
    local pickUp = ns.HubGestures().gestures[1]
    equal(ns.FollowUp(pickUp).kind, "rendre", "suite : aucun objectif connu, on va la rendre")
    state.points[1] = { { x = 10, y = 10 } }
    Engine.clearPoints()
    pickUp = ns.HubGestures().gestures[1]
    equal(ns.FollowUp(pickUp).kind .. ns.FollowUp(ns.FollowUp(pickUp)).kind, "fairerendre", "suite : la faire, puis la rendre")
    -- Point de vol et foyer du hub.
    state.closed[1] = true
    state.phase.voyage = { { type = "pv", sur = MAP, texte = "Vol" }, { type = "foyer", sur = MAP, lieu = "Camp" }, { type = "vol", vers = MAP },
        { type = "pv", sur = FAR }, { type = "pv", sur = MAP, etape = "c2" } }
    equal(state.kinds(), "pv foyer", "arrivée : le point de vol et le foyer de ce hub seulement")
    state.step = { id = "c9", quests = {} }
    state.phase.steps[2] = state.step
    equal(state.kinds(), "", "arrivée : par défaut au premier hub de la zone, pas aux suivants")
end)

case("cible du guidage", function()
    world()
    local me = who(22)
    ns.FastActive = function() return false end
    local always, pinned = false, nil
    ns.GuideAlways, ns.PinnedGoal = function() return always end, function() return pinned end
    local phase = { id = "p", steps = { { id = "a", quests = { 1 } }, { id = "b", quests = { 2 }, option = true }, { id = "c", metier = "Minage" }, { id = "d", quests = { 3 } } } }
    ns.Direct = function() return { primary = { phase = phase } } end
    local function target(...) local _, step = ns.GuideTarget(who(22, { ... })) return step and step.id or "rien" end
    equal(target(), "rien", "cible : route normale sans objectif épinglé, pas de flèche")
    always = true
    equal(target(), "a", "cible : guidage normal activé, la première étape")
    equal(target(1), "d", "cible : ni la facultative ni celle d'un métier absent tant qu'il reste une obligatoire")
    equal(target(1, 3), "b", "cible : il ne reste que la facultative")
    equal(target(1, 2, 3), "rien", "cible : tout est fait")
    always, pinned = false, "p"
    equal(target(), "a", "cible : un objectif épinglé suffit")
    ns.Direct = function() return {} end
    equal(target(), "rien", "cible : aucun conseil, pas de flèche")
    ns.FastActive = function() return true end
    ns.NextStep = function() return phase, phase.steps[4] end
    equal(ns.GuideTarget(me), nil, "cible : en Ultra fast, seulement une phase de la route rapide")
    phase.rapide = true
    equal(target(), "d", "cible : en Ultra fast, le prochain hub")
end)

-- Repères du jeu --------------------------------------------------------------------------------

case("ta position", function()
    world()
    local map, point = MAP, nil
    ns.CurrentMap = function() return map end
    C_Map.GetPlayerMapPosition = function() return point end
    local function spot(x, y)
        point = { GetXY = function() return x, y end }
        local at = ns.PlayerSpot()
        return at and kit.text(at.map, at.x, at.y) or "rien"
    end
    equal(spot(0.25, 0.5), MAP .. " 25 50", "position : en pourcentage de la carte")
    equal(spot(0, 0), "rien", "position : 0,0 veut dire que le jeu ne sait pas")
    equal(spot(0, 0.5), MAP .. " 0 50", "position : le bord gauche est un vrai endroit")
    equal(spot(0.5, 0), MAP .. " 50 0", "position : le bord haut aussi")
    equal(spot(nil, nil), "rien", "position : sans coordonnées")
    point = nil
    equal(ns.PlayerSpot(), nil, "position : en instance, le jeu ne rend pas de point")
    point = {}
    equal(ns.PlayerSpot(), nil, "position : un point illisible est ignoré")
    C_Map.GetPlayerMapPosition = function() error("carte interdite") end
    equal(ns.PlayerSpot(), nil, "position : une erreur du jeu ne casse rien")
    map = nil
    equal(ns.PlayerSpot(), nil, "position : pas de carte")
end)

case("taille d'une carte et monde", function()
    world()
    -- Le monde : x vers le nord, y vers l'ouest. Carte témoin : 3000 m de large, 2000 m de haut.
    CreateVector2D = function(x, y) return { x = x, y = y } end
    C_Map.GetMapWorldSize = nil
    C_Map.GetWorldPosFromMapPos = function(map, p)
        if map == FAR + 9 then return nil end
        return map == FAR and 1 or 0, { GetXY = function() return 5000 - p.y * 2000, 7000 - p.x * 3000 end }
    end
    -- Le jeu garde la taille d'une carte pour toute la session : des cartes neuves ici.
    local size = ns.MapYards(9391)
    equal(kit.text(size.w, size.h), "3000 2000", "carte : taille lue dans le monde si le jeu ne la donne pas")
    equal(ns.MapYards(FAR + 9), nil, "carte : aucune mesure possible")
    C_Map.GetMapWorldSize = function() return 0, 0 end
    size = ns.MapYards(9392)
    equal(kit.text(size.w, size.h), "3000 2000", "carte : une taille nulle ne compte pas")
    C_Map.GetMapWorldSize = function() return 900, 600 end
    size = ns.MapYards(9393)
    equal(kit.text(size.w, size.h), "900 600", "carte : sinon celle du jeu")

    local place = ns.WorldPos(9391, 50, 25)
    equal(kit.text(place.continent, place.north, place.west), "0 4500 5500", "monde : un point de carte en mètres")
    equal(ns.WorldPos(9391, nil, 25), nil, "monde : sans coordonnées")
    equal(ns.WorldPos(FAR + 9, 1, 1), nil, "monde : carte sans repère")
    local pos = { map = 9391, x = 50, y = 50 }
    equal(kit.text(ns.WorldGap(pos, 9392, 60, 70)), "500 300 400", "monde : 300 m à l'est et 400 m au sud")
    equal(ns.WorldGap(pos, FAR, 60, 70), nil, "monde : un autre continent n'a pas de distance")
    equal(ns.WorldGap(pos, FAR + 9, 60, 70), nil, "monde : ni une carte sans repère")
    equal(kit.text(ns.Aim(pos, { map = 9392, x = 60, y = 70 })), "500 300 400 false", "flèche : elle vise aussi la carte voisine, sans jamais dire que tu y es")
    equal(ns.Aim(pos, { x = 1, y = 1 }), nil, "flèche : une cible sans carte")
    equal(ns.Aim(nil, { map = 9392, x = 1, y = 1 }), nil, "flèche : position inconnue")
    equal(ns.Aim(pos, nil), nil, "flèche : rien à viser")
end)

case("recharge et conseil de foyer", function()
    world()
    local start, duration, enabled = 0, 0, 1
    C_Container.GetItemCooldown = function() return start, duration, enabled end
    local function advice(travel) local a = ns.HearthAdvice(travel) return a.action .. " " .. tostring(a.ready) end
    start, duration = kit.now - 100, 0
    equal(ns.HearthCooldown(), 0, "foyer : durée nulle, elle est prête")
    start, duration = kit.now - 100, 400
    equal(ns.HearthCooldown(), 300, "foyer : le reste de la recharge")
    equal(advice(300), "wait false", "foyer : prête à l'arrivée")
    equal(advice(299), "cooldown false", "foyer : pas encore prête à l'arrivée")
    equal(advice(0), "cooldown false", "foyer : sans trajet connu")
    enabled = 0
    equal(ns.HearthCooldown(), 0, "foyer : recharge désactivée par le jeu")
    enabled, start = 1, nil
    equal(ns.HearthCooldown(), 0, "foyer : réponse illisible")
    equal(advice(1) .. " " .. advice(179) .. " " .. advice(180) .. " " .. advice(0), "save true save true use true ready true",
        "foyer : gardée sous trois minutes de trajet, utilisée au-delà")
end)

case("filon conseillé en attendant", function()
    world()
    local asked, spots = nil, { { zone = { zone = "Collines" } } }
    ns.Zone, ns.CurrentMap = function() return "Marais" end, function() return MAP end
    ns.Skill = function() return { rank = 80 } end
    ns.BestFarm = function(rank, level, map) asked = kit.text(rank, level, map) return spots end
    local hub = { step = {}, gestures = {}, phase = { title = "Zone", niveaux = { 25 } } }
    local goal = ns.GrindTarget(hub, who(22))
    equal(goal.tip, ns.T("grind_tip_mining", "Collines"), "attente : un seul filon connu suffit au conseil")
    equal(asked, "80 22 " .. MAP, "attente : cherché pour ton métier, ton niveau et ta carte")
    equal(kit.text(goal.targetLevel, goal.missing) .. goal.zone, "25 3Marais", "attente : niveau visé et zone où tu es")
    spots = {}
    equal(ns.GrindTarget(hub, who(22)).tip, ns.T("grind_tip_zone", "Marais"), "attente : aucun filon, la zone")
    ns.Zone = function() return nil end
    equal(ns.GrindTarget(hub, who(22)).zone, "Zone", "attente : lieu inconnu, le nom de la zone du plan")
    equal(ns.GrindTarget(hub, who(25)), nil, "attente : niveau atteint, rien à attendre")
end)

case("point de vol appris une fois", function()
    world()
    ns.CharacterKey = function() return "Test-Royaume" end
    ns.CurrentMap = function() return MAP end
    kit.fire("TAXIMAP_OPENED")
    local known = ns.Store.Perso().pv
    equal(known[MAP], time(), "point de vol : appris en parlant au maître")
    known[MAP] = 1
    kit.fire("TAXIMAP_OPENED")
    equal(known[MAP], 1, "point de vol : la première date reste")
end)
