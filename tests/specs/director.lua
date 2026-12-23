-- Domain/Director.lua : ce que chaque situation ajoute ou retire au score d'une zone, et ce qui sort en tête.
-- Zone témoin : à ta mesure, sans rien d'autre pour elle, 42 points (32 + 10 au milieu de sa tranche).
local ns, kit = ...
local equal, case = kit.equal, kit.case

local HERE, AWAY = 9401, 9402
local function world()
    local state = { log = {}, map = AWAY, group = false, level = 22, linear = nil, farm = {}, books = {}, training = {} }
    local perso = ns.Store.Perso("Test-Royaume")
    state.perso = perso
    state.phase = { id = "z", title = "Zone", range = { 20, 24 }, maps = { HERE }, steps = { { id = "z1", quests = { 1, 2, 3, 4, 5 } } } }
    ns.plan.phases, ns.plan.alternatives, ns.plan.rapide = { state.phase }, {}, {}
    ns.CurrentMap = function() return state.map end
    ns.MapName = function(map) return "Carte " .. map end
    ns.QuestLog = function() return state.log end
    ns.InGroup = function() return state.group end
    ns.NextStep = function() return state.linear end
    ns.Skill = function() return state.mining end
    ns.BestFarm = function() return state.farm end
    ns.Objectifs = function() return state.training end
    ns.RouteState = function(objectif) return { { status = { now = objectif.now }, palier = { label = "Expert", ou = { { map = HERE } } } } }, 1 end
    ns.ResolvePlace = function(place) return place.map end
    ns.LivresData = function() return { livres = state.books } end
    ns.LivreEtat = function(book) return book.etat end
    ns.LivreLieux = function() return { { map = HERE } } end
    ns.LivresBilan = function() return state.bilan or {} end
    ns.RouteGearHints = function() return state.gear or {} end
    ns.ChronoRunning = function() return state.chronos or {} end
    function state.direct() return ns.Direct(kit.who(state.level, state.done, {}, { current = true, class = "PALADIN" })) end
    function state.score()
        for _, item in ipairs(state.direct().all) do if item.id == "z" then return item.score end end
        return "écartée"
    end
    function state.why() return state.direct().primary.summary end
    return state
end

case("score d'une zone", function()
    local state = world()
    equal(state.score(), 42, "score : zone à ta mesure, au milieu de sa tranche")
    equal(state.why(), "tranche idéale (niv. 22)", "score : et la raison le dit")
    state.level = 24
    equal(state.score(), 40, "score : au bout de la tranche, un peu moins")
    state.level = 22
    state.linear = state.phase
    equal(state.score(), 42 + 14, "score : la suite du trajet")
    state.linear, state.perso.pv = nil, { [HERE] = 1 }
    equal(state.score(), 42 + 22, "score : point de vol déjà connu")
    state.perso.pv, state.perso.style = nil, { xp = 2 }
    equal(state.score(), 84, "score : le style observé pèse sur l'intérêt de la tranche")
    state.perso.style = { xp = 9 }
    equal(state.score(), 84, "score : un style aberrant est borné")
    state.perso.style, state.map = nil, HERE
    equal(state.score(), 42 + 55, "score : tu es sur place")
    equal(state.why(), "tu es déjà sur place", "score : la présence remplace « tranche idéale »")
end)

case("journal", function()
    local state = world()
    local function quests(active, ready)
        state.log = {}
        for id = 1, active do state.log[#state.log + 1] = { id = id } end
        for id = 1, ready do state.log[#state.log + 1] = { id = 100 + id, complete = true, zone = "Carte " .. HERE } end
        return state.score() - 42
    end
    equal(quests(1, 0), 18, "journal : une quête en cours")
    equal(quests(4, 0), 72, "journal : quatre")
    equal(quests(5, 0), 72, "journal : pas plus de 72 points")
    equal(quests(0, 1), 25, "journal : une quête prête, reconnue par le nom de sa zone")
    equal(quests(0, 4), 75, "journal : pas plus de 75 points")
    equal(quests(2, 1), 61, "journal : les deux s'ajoutent")
    equal(state.why(), "1 quête prête à rendre · 2 quêtes en cours", "journal : singulier et pluriel")
    state.log = { { id = 900, zone = "Ailleurs" } }
    equal(state.score(), 42, "journal : une quête d'une autre zone ne compte pas")
end)

case("zone trop haute ou dépassée", function()
    local state = world()
    state.phase.range = { 25, 30 }
    equal(state.score(), -54, "niveau : trois niveaux trop haute, encore citée, loin derrière")
    state.phase.range = { 26, 30 }
    equal(state.score(), "écartée", "niveau : quatre niveaux, écartée")
    state.map = HERE
    equal(state.score(), 55 - 72, "niveau : sauf si tu y es déjà")
    state.map, state.phase.range = AWAY, { 10, 17 }
    equal(state.score(), "écartée", "niveau : dépassée, écartée")
    state.log = { { id = 1 } }
    equal(state.score(), 18 - 45, "niveau : dépassée mais une quête y est en cours")
    state.log, state.perso.pin = {}, "z"
    equal(state.score(), 500 - 45, "niveau : dépassée mais épinglée")
end)

case("équipement, métiers et livres", function()
    local state = world()
    state.gear = { { delta = 20, equippedName = "Vieille épée", item = { nom = "Verigan" } } }
    equal(state.score(), 42 + 14, "gain : 0,7 point par point d'équipement gagné")
    equal(state.why():find("upgrade Verigan vs Vieille épée", 1, true) ~= nil, true, "gain : la raison nomme les deux objets")
    state.gear[1].delta = 500
    equal(state.score(), 42 + 55, "gain : borné à 55")
    state.gear[1].delta = -3
    equal(state.score(), 42, "gain : un objet moins bon n'ajoute rien")
    state.gear, state.mining, state.farm = nil, { rank = 120 }, { { zone = { map = 1 } }, { zone = { map = 2 } }, { zone = { map = HERE } } }
    equal(state.score(), 42 + 24, "gain : zone dans les trois meilleures pour miner")
    state.farm[3], state.farm[4] = { zone = { map = 3 } }, { zone = { map = HERE } }
    equal(state.score(), 42, "gain : la quatrième ne compte pas")
    state.farm, state.mining = { { zone = { map = HERE } } }, { rank = 300 }
    equal(state.score(), 42, "gain : minage fini, plus besoin de filons")
    state.farm, state.training = {}, { { now = true } }
    equal(state.score(), 42 + 20, "gain : une formation due ici")
    state.training[1].now = false
    equal(state.score(), 42, "gain : pas encore due, non")
    state.training = {}
    for count = 1, 4 do state.books[count] = { etat = "a_trouver" } end
    equal(state.score(), 42 + 24, "gain : quatre livres, pas plus de 24 points")
    state.books = { { etat = "a_trouver" }, { etat = "lu" } }
    equal(state.score(), 42 + 8, "gain : seulement les livres à trouver")
end)

case("donjon", function()
    local state = world()
    state.phase.cote = "groupe"
    equal(state.score(), 42 - 14, "donjon : seul et sans rien à y gagner, un peu en retrait")
    state.log = { { id = 1 } }
    equal(state.score(), 42 + 18, "donjon : une quête en cours lève ce retrait")
    state.log, state.group = {}, true
    equal(state.score(), 42 + 160, "donjon : en groupe, il passe devant")
    state.level = 27
    equal(state.score(), 32 + 5 + 160, "donjon : encore à ta mesure un peu au-dessus")
    state.level = 29
    state.log = { { id = 1 } }
    equal(state.score(), 18 - 45, "donjon : dépassé, le groupe n'y change rien")
end)

case("poids du style observé", function()
    local state = world()
    local function with(kind, weight) state.perso.style = { [kind] = weight } return state.score() end
    state.books = { { etat = "a_trouver" } }
    equal(with("books", 2) .. " " .. with("books", 0.5), "58 46", "poids : un livre vaut 8, 16 ou 4 points selon le goût pour les livres")
    state.books, state.mining, state.farm = {}, { rank = 120 }, { { zone = { map = HERE } } }
    equal(with("professions", 2) .. " " .. with("professions", 0.5), "90 54", "poids : les filons, selon le goût pour les métiers")
    state.farm, state.training = {}, { { now = true } }
    equal(with("professions", 2) .. " " .. with("professions", 0.5), "82 52", "poids : la formation aussi")
    state.training, state.gear = {}, { { delta = 20, item = { nom = "Verigan" } } }
    equal(with("gear", 2) .. " " .. with("gear", 0.5), "70 49", "poids : l'équipement, selon le goût pour l'équipement")
    equal(with("dungeon", 2), 56, "poids : hors donjon, le goût du donjon ne joue pas sur l'équipement")
    state.phase.cote = "groupe"
    equal(with("dungeon", 2) .. " " .. with("dungeon", 0.5), "70 49", "poids : en donjon, si")
    state.gear, state.group = nil, true
    equal(with("dungeon", 2) .. " " .. with("dungeon", 0.5), "362 122", "poids : en groupe, selon le goût du donjon")
    state.phase.cote, state.group, state.bilan = nil, false, { sac = 2 }
    state.perso.style = { books = 2 }
    equal(state.direct().primary.score, 96, "poids : rendre ses livres aussi")
end)

case("route rapide", function()
    local state = world()
    ns.plan.alternatives = { { id = "a", title = "a", range = { 20, 24 }, maps = {}, steps = { { quests = { 9 } } } } }
    equal(#state.direct().all, 2, "rapide : en route normale, les zones au choix sont proposées")
    ns.FastActive = function() return true end
    ns.RoutePhases = function() return { state.phase } end
    equal(#state.direct().all, 1, "rapide : en route rapide, non")
    equal(state.score(), math.floor(42 * 1.3 + 0.5), "rapide : l'expérience pèse un peu plus")
    ns.PhaseFit = function() return "autre", 0 end
    state.linear = state.phase
    equal(state.why(), "suite logique du trajet", "rapide : sans autre raison, la suite du trajet")
    state.linear = nil
    equal(state.why(), "disponible", "rapide : sans aucune raison, disponible")
    state.log = { { id = 1, complete = true }, { id = 2, complete = true } }
    equal(state.why(), "2 quêtes prêtes à rendre", "rapide : pluriel accordé")
end)

case("ce qui sort en tête", function()
    local state = world()
    local function zone(id, extra)
        local phase = { id = id, title = id, range = { 20, 24 }, maps = { id }, steps = { { id = id .. "1", quests = { id .. "q" } } } }
        for key, value in pairs(extra or {}) do phase[key] = value end
        return phase
    end
    ns.plan.phases = { zone("c"), zone("b"), zone("d", { range = { 21, 25 } }), zone("e", { range = { 18, 22 } }), zone("f", { classe = "PRIEST" }) }
    ns.plan.alternatives = { zone("a") }
    local function ids(list) local out = {} for _, item in ipairs(list) do out[#out + 1] = item.id end return table.concat(out, ",") end
    local result = state.direct()
    equal(ids(result.all), "a,b,c,d,e", "tête : par score, puis par nom ; pas la zone d'une autre classe")
    equal(result.primary.id .. "/" .. ids(result.alternatives), "a/b,c,d", "tête : une recommandation et trois autres pistes")
    equal(tostring(result.primary.isAlternative) .. tostring(result.all[2].isAlternative), "truefalse", "tête : une zone au choix est marquée comme telle")

    state.perso.pin = "e"
    equal(state.direct().primary.id, "e", "tête : l'objectif épinglé")
    state.done = { "eq" }
    result = state.direct()
    equal(result.primary.id .. tostring(result.pinned) .. tostring(state.perso.pin), "anilnil", "tête : objectif fini, il se désépingle tout seul")
    state.done = nil

    state.bilan = { sac = 1 }
    equal(state.direct().primary.id, "a", "livres : un seul livre en sac ne vaut pas le voyage")
    state.bilan = { sac = 2 }
    equal(kit.text(state.direct().primary.id, state.direct().primary.score), "livres-hurlevent 48", "livres : deux, si")
    state.bilan = { pret = { livres = 10 } }
    equal(state.direct().primary.score, 88, "livres : un palier débloqué")
    state.perso.pin, state.chronos = "e", { { quest = 7, title = "Vite", deadline = kit.now + 65 } }
    result = state.direct()
    equal(result.primary.id .. " " .. result.primary.summary, "chrono-7 chrono en cours (1:05)", "tête : une quête chronométrée passe avant tout")

    result = ns.Direct(kit.who(22, {}, {}, { profil = "mule" }))
    equal(#result.all, 0, "tête : une mule n'a pas de conseil")
    -- Un autre perso : ni ta position, ni ton journal, ni ton groupe.
    state.perso.pin, state.map, state.group = nil, "c", true
    equal(ns.Direct(kit.who(22)).primary.id, "a", "tête : pour un autre perso, ta position ne compte pas")
end)

case("style observé", function()
    local state = world()
    ns.RecordStyle("gear", 0.3, "Test-Royaume")
    equal(state.perso.style.gear, 1.3, "style : une action le fait bouger")
    ns.RecordStyle("gear", 5, "Test-Royaume")
    equal(state.perso.style.gear, 2, "style : au plus 2")
    ns.RecordStyle("gear", -9, "Test-Royaume")
    equal(state.perso.style.gear, 0.5, "style : au moins 0,5")
    equal(ns.RecordStyle("inconnu", 1, "Test-Royaume"), false, "style : un goût inconnu est refusé")
    ns.CharacterKey = function() return "Test-Royaume" end
    state.perso.style = nil
    state.books = { { quete = 77 } }
    ns.plan.phases = { { id = "d", cote = "groupe", steps = { { quests = { 88 } } } }, { id = "n", steps = { { quests = { 99 } } } } }
    for _, id in ipairs({ 77, 88, 99 }) do kit.fire("QUEST_TURNED_IN", id) end
    equal(table.concat({ state.perso.style.books, state.perso.style.dungeon, state.perso.style.gear }, " "), "1.12 1.15 1.08",
        "style : rendre un livre, puis une quête de donjon")
end)

case("suivre un conseil", function()
    local state = world()
    ns.CharacterKey = function() return "Test-Royaume" end
    local alternative = { id = "x", title = "X", remplace = "z", steps = {} }
    ns.plan.alternatives = { alternative }
    ns.Listen = nil
    ns.Fire = function() end
    equal(ns.FollowCandidate(nil), false, "suivre : rien à suivre")
    ns.FollowCandidate({ id = "z", phase = state.phase }, false)
    equal(tostring(state.perso.pin) .. ns.db.ui.sel.route, "nilz", "suivre : ouvrir le détail sans épingler")
    ns.FollowCandidate({ id = "x", phase = alternative, isAlternative = true })
    equal(state.perso.pin .. state.perso.zones.z, "xx", "suivre : une zone au choix est choisie et épinglée")
    local opened
    ns.OpenTab = function(tab) opened = tab end
    state.perso.pin = nil
    ns.FollowCandidate({ id = "livres-hurlevent", tab = "livres" })
    equal(tostring(opened) .. tostring(state.perso.pin), "livresnil", "suivre : les livres ouvrent leur onglet")
end)
