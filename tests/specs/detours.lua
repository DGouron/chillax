-- Domain/Detours.lua : proposer un détour utile, l'accepter, l'écarter, et toujours dire pourquoi.
local ns, kit = ...
local equal, case, who, heard = kit.equal, kit.case, kit.who, kit.heard

local ASTRANAAR, SERRES = 1440, 1442

-- Prêtre 22 à Orneval, une lettre à rendre aux Serres qui donne une robe ; `state` règle le reste.
local function scene()
    local state = { map = ASTRANAAR, resting = false, spots = { [12] = { map = SERRES, x = 60, y = 67 } },
        items = { [500] = { name = "Robe neuve", loc = "INVTYPE_ROBE", level = 25, stats = { ITEM_MOD_INTELLECT_SHORT = 10 } } },
        rewards = { [7] = { 500 } }, equipped = {}, timers = {}, gap = 900 }
    state.log = { { id = 7, title = "Lettre", complete = true, objectives = {}, finisherId = 12 } }
    state.me = who(22, nil, { 7 }, { key = ns.CharacterKey(), current = true, class = "PRIEST" })
    ns.Me = function() return state.me end
    ns.CurrentMap = function() return state.map end
    ns.PlayerSpot = function() return { map = state.map, x = 37, y = 50 } end
    ns.QuestLog = function() return state.log end
    ns.QuestTimers = function() return state.timers end
    ns.WorldGap = function() return state.gap end
    ns.Continent = function(map) return map == 1429 and "ek" or "kalimdor" end
    ns.GuideTarget = function() return state.phase end
    ns.DuvetProposal = function() return state.duvet, state.duvet and 1 end
    ns.GuideRefresh = function() end
    ns.MapName = function() return "Serres" end
    ns.GuideEngine.npcSpot = function(id) return state.spots[id], "Kaela" end
    ns.Equipped = function() return state.equipped end
    ns.EvaluateItemLink = function(link)
        return state.eval and state.eval(link) or { delta = 20, score = 20 }
    end
    IsResting = function() return state.resting end
    InCombatLockdown = function() return state.combat end
    GetNumQuestLogChoices = function() return 0 end
    GetNumQuestLogRewards = function(quest) return #(state.rewards[quest] or {}) end
    GetQuestLogRewardInfo = function(index, quest) return "?", nil, 1, 2, state.usable ~= false, state.rewards[quest][index] end
    local function item(link) return state.items[tonumber(link:match("item:(%d+)"))] end
    C_Item = {
        GetItemInfo = function(link) local it = item(link); if it then return it.name, link, 2, it.level end end,
        GetItemInfoInstant = function(link) return 1, "", "", item(link).loc end,
    }
    function state.offer() kit.advance(ns.DETOUR.relire + 1) return ns.DetourOffer(state.me) end
    ns.Fire("STATE_CHANGED")
    kit.advance(1)
    return state
end

case("proposer une récompense", function()
    local state = scene()
    local offer = state.offer()
    equal(offer.text, "Détour ? Robe neuve · Serres", "détour : proposé en une ligne")
    equal(offer.details[1], "Robe neuve, emplacement vide chez toi", "détour : dit ce que tu y gagnes")
    state.eval = function() return { delta = 1, score = 21, equippedScore = 20, equippedName = "Vieille robe" } end
    equal(state.offer(), nil, "détour : un gain minime ne vaut pas le trajet")
    state.eval = function() return { delta = 8, score = 28, equippedScore = 20, equippedName = "Vieille robe" } end
    equal(state.offer().why, "Robe neuve, mieux que Vieille robe", "détour : comparé à ce que tu portes")
    state.usable = false
    equal(state.offer(), nil, "détour : objet que tu ne peux pas porter")
end)

case("quand se taire", function()
    local state = scene()
    state.gap = ns.DETOUR.loin + 1
    equal(state.offer(), nil, "détour : trop loin")
    state.gap = 900
    state.spots[12].map = 1429
    equal(state.offer(), nil, "détour : pas sur l'autre continent")
    state.spots[12].map = ASTRANAAR
    equal(state.offer(), nil, "détour : sur ta carte, ce n'en est pas un")
    state.spots[12].map = SERRES
    state.combat = true
    equal(state.offer(), nil, "détour : rien en combat")
    state.combat = false
    state.timers = { [1] = 60 }
    equal(state.offer(), nil, "détour : rien pendant un chrono")
    state.timers = {}
    state.log[1].complete, state.log[1].objectives = false, { { done = false } }
    equal(state.offer(), nil, "détour : quête pas finie")
    state.log[1].complete = true
    local phases = { { maps = { ASTRANAAR } }, { maps = { 1 } }, { maps = { SERRES } }, { maps = { 2 } } }
    ns.plan.rapide, state.phase = phases, phases[1]
    equal(state.offer(), nil, "détour : la route y passe bientôt")
    phases[3].maps, phases[4].maps = { 3 }, { SERRES }
    equal(state.offer() ~= nil, true, "détour : la route n'y passe que bien plus tard")
    SlashCmdList.CHILLAX("detour")
    equal(state.offer(), nil, "détour : /chill detour coupe les propositions")
    equal(heard("coupées"), 1, "détour : la commande le dit")
end)

case("accepter puis finir", function()
    local state = scene()
    ns.AcceptDetour(state.offer())
    equal(kit.text(ns.OnDetour(state.me), ns.GuideOn(state.me)), "true true", "détour : accepté, la flèche suit")
    equal(state.offer(), nil, "détour : pas d'autre proposition en route")
    local hub = ns.HubGestures(state.me)
    equal(kit.text(hub.detour, hub.gestures[1].kind, hub.gestures[1].map), "true rendre 1442", "détour : il prend la place de la route")
    equal(hub.gestures[1].why, "Robe neuve, emplacement vide chez toi", "détour : la raison suit le geste")
    local travel = ns.Travel(hub, { map = ASTRANAAR, x = 37, y = 50 }, nil)
    equal(kit.text(travel.leg.vers, travel.target.x), "1442 60", "détour : le trajet vise le PNJ")
    state.timers = { [1] = 60 }
    equal(ns.DetourHub(state.me), nil, "détour : un chrono passe avant")
    state.timers = {}
    state.me.inLog = function() return false end
    equal(ns.OnDetour(state.me), false, "détour : quête rendue, la route reprend seule")
end)

case("écarter", function()
    local state = scene()
    ns.DismissDetour(state.offer())
    equal(state.offer(), nil, "détour : écarté, il ne revient pas")
    ns.SetDetours(true)
    ns.AcceptDetour(state.offer())
    ns.StopDetour()
    equal(kit.text(ns.OnDetour(state.me), state.offer()), "false nil", "détour : arrêté en route, il n'est pas reproposé")
    state.log, state.duvet = {}, "halte"
    local offer = state.offer()
    equal(offer.kind, "duvet", "détour : le sac de couchage passe par la même ligne")
    ns.AcceptDetour(offer)
    equal(ns.DuvetGuided(state.me), true, "détour : clic, cap sur le sac de couchage")
    ns.StopDetour()
    equal(kit.text(ns.DuvetGuided(state.me), state.offer()), "false nil", "détour : sac de couchage arrêté, pas reproposé")
end)

case("baguette et équipement faible", function()
    local state = scene()
    state.items[600] = { name = "Baguette", loc = "INVTYPE_RANGEDRIGHT", level = 30 }
    state.items[601] = { name = "Vieille baguette", loc = "INVTYPE_RANGEDRIGHT", level = 12 }
    state.rewards[7] = { 600 }
    state.equipped = { [18] = { link = "item:601", name = "Vieille baguette" } }
    equal(state.offer().why, "Baguette, mieux que Vieille baguette", "détour : une baguette se juge au niveau d'objet")
    state.items[601].level = 28
    equal(state.offer(), nil, "détour : baguette à peine meilleure")

    state.log, state.items[601].level = {}, 12
    for _, slot in ipairs({ 5, 6, 7, 8, 9, 10, 15, 16 }) do state.equipped[slot] = { link = "item:500", name = "Pièce" } end
    equal(state.offer(), nil, "équipement : rien hors d'un lieu de repos")
    state.resting = true
    equal(state.offer().text, "Équipement faible : baguette", "équipement : la baguette en retard, au repos")
    state.equipped[9] = nil
    equal(state.offer().text, "Équipement faible : baguette +1", "équipement : une ligne, le reste dans l'infobulle")
    equal(state.offer().details[2], "poignets : emplacement vide", "équipement : le détail par pièce")
    equal(state.offer().place, nil, "équipement : pas de marchand ici")
    state.map, state.spots[1312] = 1453, { map = 1453, x = 52.9, y = 74.8 }
    equal(state.offer().place.x, 52.9, "équipement : en ville, le marchand de baguettes")
    state.items[601].level = 25
    equal(state.offer().place, nil, "équipement : pas de marchand s'il ne vend pas mieux")
    ns.DismissDetour(state.offer())
    equal(state.offer(), nil, "équipement : écarté pour ce niveau")
    state.me.level = 23
    equal(state.offer() ~= nil, true, "équipement : redit au niveau suivant")
    state.me.class, state.equipped[9] = "WARRIOR", state.equipped[5]
    equal(state.offer(), nil, "équipement : pas de baguette pour un guerrier")
end)
