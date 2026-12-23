-- Domain/Chrono.lua : décompte affiché, rappels, durée apprise, échec, fenêtre du donneur.
local ns, kit = ...
local equal, case, heard = kit.equal, kit.case, kit.heard

case("temps affiché", function()
    equal(ns.ChronoText(3599.9), "59:59", "chrono : sous une heure, minutes et secondes")
    equal(ns.ChronoText(3600), "1 h 00", "chrono : une heure pile")
    equal(ns.ChronoText(3540), "59:00", "chrono : 59 minutes pile")
    equal(ns.ChronoText(10740), "2 h 59", "chrono : au-delà, heures et minutes")
    equal(ns.ChronoText(61), "1:01", "chrono : une minute et une seconde")
    equal(ns.ChronoText(-3), "0:00", "chrono : jamais de temps négatif")
    equal(ns.ChronoText(nil), "0:00", "chrono : durée inconnue")
    equal(ns.ChronoLeft({ deadline = kit.now + 90 }), 90, "chrono : secondes restantes")
    equal(ns.ChronoLeft({ deadline = kit.now - 10 }), 0, "chrono : échéance passée, zéro")
    equal(ns.ChronoLeft({}), nil, "chrono : sans échéance, rien")
    equal(ns.ChronoLeft(nil), nil, "chrono : sans quête, rien")
end)

-- Un journal inventé : `timers` donne les secondes restantes par quête.
local function world()
    local state = { timers = {}, failed = {}, log = {}, sounds = {}, screen = 0 }
    ns.QuestTimers = function() return state.timers end
    ns.QuestLog = function() return state.log end
    ns.QuestInLog = function(id) return state.failed[id] ~= nil end
    ns.QuestFailed = function(id) return state.failed[id] == true end
    ns.GuideOn = function() return false end
    ns.Questie = nil
    SOUNDKIT = { RAID_WARNING = "alarme", READY_CHECK = "douce" }
    PlaySound = function(sound) table.insert(state.sounds, sound) end
    RaidWarningFrame = {}
    RaidNotice_AddMessage = function() state.screen = state.screen + 1 end
    function state.tick(timers) state.timers = timers; ns.ChronoTick() end
    state.tick({})
    kit.said, state.sounds, state.screen = {}, {}, 0
    return state
end

case("rappels", function()
    local state = world()
    state.log = { { id = 1, title = "Vite", finisher = "Marcy", zone = "Bois" }, { id = 2, title = "Sans fin" } }
    state.tick({ [1] = 400 })
    equal(heard("Vite"), 1, "rappel : la quête chronométrée est annoncée")
    equal(heard("Marcy (Bois)"), 1, "rappel : avec le PNJ qui la reprend et sa zone")
    equal(state.sounds[1], "douce", "rappel : l'annonce ne sonne pas l'alarme")
    equal(state.screen, 1, "rappel : elle s'affiche aussi à l'écran")
    local marks = {}
    for _, left in ipairs({ 301, 300, 299, 121, 120, 119, 61, 60, 59, 31, 30, 29 }) do
        local before = heard("plus que")
        state.tick({ [1] = left })
        if heard("plus que") > before then marks[#marks + 1] = left end
    end
    equal(table.concat(marks, ","), "300,120,60,30", "rappel : à 5 min, 2 min, 1 min et 30 s, une seule fois chacun")
    equal(table.concat(state.sounds, ","), "douce,douce,alarme,alarme,alarme", "rappel : l'alarme sonne à partir de 2 min")
    state.tick({})
    equal(heard("échoué"), 0, "rappel : rendue à temps, aucun message d'échec")

    -- Reconnexion à 60 s pile : le rappel de la minute est déjà passé.
    kit.said = {}
    state.tick({ [1] = 60 })
    state.tick({ [1] = 58 })
    equal(heard("plus que"), 0, "rappel : reconnecté en plein chrono, les seuils passés ne sont pas rejoués")
    state.tick({ [1] = 30 })
    equal(heard("plus que 0:30"), 1, "rappel : le seuil suivant est bien annoncé")
    state.tick({})
    -- Sans fenêtre d'alerte du jeu, le chat suffit.
    kit.said, RaidWarningFrame, SOUNDKIT = {}, nil, nil
    state.tick({ [2] = 500 })
    equal(heard("Sans fin"), 1, "rappel : sans alerte d'écran ni son dans le jeu, le chat prévient")
    equal(#ns.Store.Errors(), 0, "rappel : et sans erreur")
    state.tick({})
end)

case("ordre des chronos", function()
    local state = world()
    state.tick({ [1] = 500, [2] = 100, [3] = 300 })
    local order = {}
    for _, item in ipairs(ns.ChronoRunning()) do order[#order + 1] = item.quest end
    equal(table.concat(order, ","), "2,3,1", "chrono : le plus pressé en premier")
    equal(ns.ChronoRunning()[1].title, "Quête 2", "chrono : une quête absente du journal garde un nom lisible")
    equal(ns.ChronoLeft(ns.ChronoRunning()[1]), 100, "chrono : l'échéance suit l'horloge du jeu")
    state.tick({})
end)

case("durée apprise", function()
    local state = world()
    state.tick({ [1] = 400 })
    equal(ns.ChronoKnown(1), nil, "durée : vue à la reconnexion, on ne sait pas d'où elle partait")
    state.tick({})
    kit.fire("QUEST_ACCEPTED", 1)
    state.timers = { [1] = 899.6 }
    kit.advance(1)
    equal(ns.ChronoKnown(1), 900, "durée : une seconde après l'acceptation, la durée complète est retenue")
    state.tick({})
    kit.fire("QUEST_ACCEPTED", 1)
    kit.now = kit.now + 5
    state.tick({ [1] = 595 })
    equal(ns.ChronoKnown(1), 900, "durée : une valeur plus courte ne remplace pas la bonne")
    state.tick({})
    state.tick({ [3] = 595 })
    equal(ns.ChronoKnown(3), 600, "durée : apprise jusqu'à cinq secondes après l'acceptation")
    state.tick({})
    kit.now = kit.now + 1
    state.tick({ [4] = 594 })
    equal(ns.ChronoKnown(4), nil, "durée : passé ce délai, on ne devine pas")
    state.tick({})
    equal(ns.ChronoKnown(nil), nil, "durée : pas de quête, pas de durée")
end)

case("échec", function()
    local state = world()
    state.log = { { id = 1, title = "Vite" } }
    state.tick({ [1] = 200 })
    state.sounds, state.failed = {}, { [1] = true }
    state.tick({})
    equal(heard("« Vite » a échoué"), 1, "échec : dit dans le chat")
    equal(state.sounds[1], "alarme", "échec : avec l'alarme")
    state.failed = { [1] = false }
    state.tick({ [1] = 200 })
    state.tick({})
    equal(heard("a échoué"), 1, "échec : chrono terminé mais quête réussie encore au journal, pas d'échec")
    state.failed = {}
    ns.QuestFailed = function() return true end
    state.tick({ [1] = 200 })
    state.tick({})
    equal(heard("a échoué"), 1, "échec : quête abandonnée, on ne dit pas qu'elle a échoué")
end)

case("fenêtre du donneur", function()
    world()
    local asked = 5
    GetQuestID, GetTitleText = function() return asked end, function() return "Course" end
    ns.db.chronos = { [5] = 90, [6] = 20 }
    kit.fire("QUEST_DETAIL")
    equal(heard("« Course » est chronométrée : 2 min"), 1, "donneur : 90 s, annoncées 2 min")
    asked = 6
    kit.fire("QUEST_DETAIL")
    equal(heard("« Course » est chronométrée : 1 min"), 1, "donneur : jamais « 0 min »")
    asked, kit.said = 7, {}
    kit.fire("QUEST_DETAIL")
    equal(#kit.said, 0, "donneur : quête sans chrono connu, rien à dire")
    equal(#ns.Store.Errors(), 0, "donneur : et sans erreur")
end)
