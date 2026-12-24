-- Domain/Bonus.lua : auras lues hors combat, conseils du moment, déconnexion, heures d'Onyxia.
local ns, kit = ...
local equal, case, heard = kit.equal, kit.case, kit.heard

local ONYXIA, REPAS, SAC = 1304452, 1248406, 429959

-- Un perso inventé, dehors, niveau 22, sans rien.
local function world()
    local state = { auras = {}, bag = {}, count = {}, level = 22, map = 1431, combat = false, resting = false }
    C_UnitAuras = { GetAuraDataByIndex = function(_, index) return state.auras[index] end }
    C_Spell = { GetSpellName = function(id) return ({ [24870] = "Bien nourri" })[id] end }
    C_Secrets, issecretvalue = nil, nil
    C_Container = {
        GetContainerNumSlots = function(bag) return bag == 0 and #state.bag or 0 end,
        GetContainerItemID = function(_, slot) return state.bag[slot] end,
        GetItemCooldown = function(id) return state.cooldown == id and kit.now or 0, state.cooldown == id and 600 or 0, 1 end,
    }
    C_Item = {
        GetItemSpell = function(id) return "sort", ({ [1] = 1248377, [2] = 433, [3] = 1249914 })[id] end,
        GetItemInfo = function(id) return not state.noName and "Plat " .. id or nil, nil, nil, nil, id == 3 and 40 or 5 end,
        GetItemCount = function(id) return state.count[id] or 0 end,
    }
    UnitLevel = function() return state.level end
    UnitIsDeadOrGhost = function() return state.dead end
    InCombatLockdown = function() return state.combat end
    IsResting = function() return state.resting end
    ns.CurrentMap = function() return state.map end
    ns.live = { rested = 0, xpMax = 1000 }
    ns.ReadBonus()
    kit.fire("BAG_UPDATE_DELAYED")
    return state
end

local function aura(spell, left, duration, stacks)
    return { spellId = spell, name = "x" .. spell, applications = stacks or 0, duration = duration, expirationTime = kit.now + left }
end

local function lines()
    local out = {}
    for _, bonus in ipairs(ns.ActiveBonus()) do table.insert(out, ns.BonusLine(bonus)) end
    return table.concat(out, " · ")
end

case("bonus actifs", function()
    local state = world()
    equal(lines(), "", "bonus : rien d'actif, rien d'affiché")
    state.auras = { aura(999, 60, 60), aura(REPAS, 540, 900), aura(SAC, 4200, 7200, 3), aura(ONYXIA, 6120, 7200) }
    ns.ReadBonus()
    equal(lines(), "Onyxia 1 h 42 · Sac 3 % 1 h 10 · Repas 9 min", "bonus : grands buffs d'abord, avec le temps restant")
    kit.now = kit.now + 541
    equal(ns.Bonus("repas"), nil, "bonus : une échéance passée éteint le bonus sans relecture")
    state.auras = { { spellId = 5, name = "Bien nourri", expirationTime = 0, duration = 0 } }
    ns.ReadBonus()
    equal(lines(), "Repas", "bonus : rang inconnu reconnu par son nom, sans fin")
end)

case("auras illisibles", function()
    local state = world()
    state.auras = { aura(ONYXIA, 6120, 7200) }
    ns.ReadBonus()
    state.auras, state.combat = {}, true
    equal(ns.ReadBonus(), false, "bonus : pas de lecture en combat")
    equal(ns.Bonus("onyxia") ~= nil, true, "bonus : le dernier état connu reste en combat")
    state.combat = false
    C_Secrets = { ShouldAurasBeSecret = function() return true end }
    equal(ns.ReadBonus(), false, "bonus : pas de lecture d'auras secrètes")
    C_Secrets = nil
    state.auras = { aura(SAC, 100, 7200, 1) }
    issecretvalue = function(value) return value == SAC end
    ns.ReadBonus()
    equal(lines(), "", "bonus : une aura secrète est ignorée")
end)

case("conseil de repas", function()
    local state = world()
    local hunt = { hunting = true, distance = 50 }
    equal(ns.BonusHint(hunt), nil, "repas : rien à manger, rien à dire")
    state.bag = { 2, 3, 1 }
    kit.fire("BAG_UPDATE_DELAYED")
    equal(ns.BonusHint(hunt), "Mange avant : Plat 1", "repas : le plat à XP de son niveau, pas le pain")
    equal(ns.BonusHint({ hunting = true, distance = 121 }), nil, "repas : trop loin des monstres")
    equal(ns.BonusHint({ hunting = false, distance = 5 }), nil, "repas : pas pour rendre une quête")
    equal(ns.BonusHint({ hunting = true, distance = 5, travel = true }), nil, "repas : pas en trajet")
    state.combat = true
    equal(ns.BonusHint(hunt), nil, "repas : rien en combat")
    state.combat, state.dead = false, true
    equal(ns.BonusHint(hunt), nil, "repas : rien une fois mort")
    state.dead, state.level = nil, 60
    equal(ns.BonusHint(hunt), nil, "repas : plus d'XP au niveau 60")
    state.level = 22
    ns.SetBonus(false)
    equal(ns.BonusHint(hunt), nil, "repas : conseils coupés")
    ns.SetBonus(true)
    state.auras = { aura(REPAS, 500, 900) }
    ns.ReadBonus()
    equal(ns.BonusHint(hunt), nil, "repas : déjà nourri")
end)

case("nom du plat en retard", function()
    local state = world()
    state.bag, state.noName = { 1 }, true
    kit.fire("BAG_UPDATE_DELAYED")
    equal(ns.XPMeal(), nil, "repas : nom pas encore reçu")
    state.noName = nil
    equal(ns.XPMeal() and ns.XPMeal().name, "Plat 1", "repas : redemandé sans attendre un changement de sac")
end)

case("conseil de sac de couchage", function()
    local state = world()
    equal(ns.BonusHint({}), nil, "sac : pas possédé")
    state.count[211527] = 1
    equal(ns.BonusHint({}), ns.T("bonus_hint_sac"), "sac : prêt et sans bonus")
    state.resting = true
    equal(ns.BonusHint({}), nil, "sac : inutilisable en auberge")
    state.resting, state.cooldown = false, 211527
    equal(ns.BonusHint({}), nil, "sac : en recharge")
    state.cooldown = nil
    state.auras = { aura(SAC, 601, 7200, 3) }
    ns.ReadBonus()
    equal(ns.BonusHint({}), nil, "sac : le bonus dure encore")
    kit.now = kit.now + 2
    equal(ns.BonusHint({}), ns.T("bonus_hint_sac_relance"), "sac : bientôt fini, une minute suffit")
end)

case("Onyxia en capitale", function()
    local state = world()
    state.map, state.resting, state.level = 1453, true, 60
    equal(ns.BonusHint({ travel = true }), ns.T("bonus_hint_onyxia"), "Onyxia : absent en capitale, même au niveau 60")
    state.auras = { aura(ONYXIA, 7200, 7200) }
    ns.ReadBonus()
    equal(ns.BonusHint({ travel = true }), nil, "Onyxia : déjà là")
end)

case("dates d'Onyxia", function()
    local state = world()
    ns.db.realm = "Royaume"
    state.auras = { aura(ONYXIA, 7190, 7200) }
    kit.fire("UNIT_AURA", "target")
    kit.advance(2)
    equal(#ns.Store.Bonus(), 0, "Onyxia : l'aura d'un autre ne compte pas")
    kit.fire("UNIT_AURA", "player")
    kit.advance(2)
    equal(#ns.Store.Bonus(), 1, "Onyxia : reçu à l'instant, noté")
    ns.ReadBonus()
    equal(#ns.Store.Bonus(), 1, "Onyxia : une relecture ne le note pas deux fois")
    state.auras = {}
    ns.ReadBonus()
    state.auras = { aura(ONYXIA, 5000, 7200) }
    ns.ReadBonus()
    equal(#ns.Store.Bonus(), 1, "Onyxia : reçu il y a longtemps, pas noté")
    state.auras = { aura(REPAS, 900, 900) }
    ns.ReadBonus()
    equal(#ns.Store.Bonus(), 1, "Onyxia : un repas n'est pas noté")
    local ten = os.time({ year = 2026, month = 12, day = 20, hour = 10 })
    ns.db.bonus = { { id = "onyxia", at = ten, realm = "Royaume" }, { id = "onyxia", at = ten + 3600, realm = "Royaume" },
        { id = "onyxia", at = ten + 3660, realm = "Royaume" }, { id = "onyxia", at = ten, realm = "Ailleurs" },
        { id = "zandalar", at = ten, realm = "Royaume" } }
    local hours = ns.BonusHours("onyxia")
    equal(kit.text(#hours, hours[1].hour, hours[1].count, hours[2].hour, hours[2].count), "2 11 2 10 1",
        "Onyxia : heures de ce royaume, la plus fréquente d'abord")
    ns.BONUS.vus = 5
    state.auras = { aura(ONYXIA, 7200, 7200) }
    ns.ReadBonus()
    equal(#ns.db.bonus, 5, "Onyxia : la liste reste bornée")
    ns.BONUS.vus = 100
end)

case("déconnexion", function()
    local state = world()
    kit.fire("PLAYER_CAMPING")
    equal(heard("ton foyer est prêt"), 1, "déconnexion : foyer prêt")
    state.cooldown = 6948
    equal(ns.LogoutAdvice(), ns.T("bonus_quit"), "déconnexion : foyer en recharge")
    state.count[211527] = 1
    equal(ns.LogoutAdvice(), ns.T("bonus_quit_sac"), "déconnexion : le sac d'abord")
    ns.live.rested = 1500
    equal(ns.LogoutAdvice(), nil, "déconnexion : repos déjà plein")
    ns.live.rested, state.resting = 0, true
    equal(ns.LogoutAdvice(), nil, "déconnexion : déjà en zone de repos")
    state.resting, state.level = false, 60
    equal(ns.LogoutAdvice(), nil, "déconnexion : inutile au niveau 60")
    state.level = 22
    ns.db.ui.reminders = false
    kit.fire("PLAYER_CAMPING")
    equal(#kit.said, 1, "déconnexion : muet avec les rappels coupés")
end)

-- Sous un grand buff, les monstres à tuer passent avant les cueillettes, même plus proches.
case("monstres d'abord", function()
    local state = world()
    C_Map.GetMapWorldSize = function() return 2000, 2000 end
    ns.CircuitReset()
    local function goal(quest, y, action, map)
        return { kind = "faire", quest = quest, points = { { map = map or 1431, x = 50, y = y, action = action } } }
    end
    local herbs, wolves = goal(1, 55, "ramasser"), goal(2, 70, "tuer")
    local here = { map = 1431, x = 50, y = 50 }
    local function pick(list, order) return (ns.PickGesture(list, here, nil, order)).quest end
    equal(pick({ herbs, wolves }), 1, "chasse : sans buff, le plus proche")
    state.auras = { aura(REPAS, 900, 900) }
    ns.ReadBonus()
    equal(pick({ herbs, wolves }), 1, "chasse : un repas ne change pas l'ordre")
    state.auras = { aura(ONYXIA, 7200, 7200) }
    ns.ReadBonus()
    equal(pick({ herbs, wolves }), 2, "chasse : sous Onyxia, les monstres d'abord")
    equal(pick({ herbs, wolves }, { [1] = 1, [2] = 2 }), 2, "chasse : le buff passe avant l'ordre prévu")
    equal(pick({ herbs }), 1, "chasse : rien à tuer, la cueillette reste")
    equal(pick({ herbs, goal(2, 70, "tuer", 9999) }), 1, "chasse : des monstres sur une autre carte n'éloignent pas")
    equal(pick({ herbs, wolves, { kind = "rendre", quest = 3, map = 1431, x = 50, y = 51 } }), 3, "chasse : un rendu à portée passe avant")
    equal(pick({ herbs, wolves, { kind = "rendre", quest = 3, map = 1431, x = 50, y = 95 } }), 2, "chasse : un rendu lointain attend")
    local timed = goal(4, 90, "ramasser")
    timed.timed = true
    equal(pick({ wolves, timed }), 4, "chasse : une quête chronométrée commande toujours")
    local ahead = goal(5, 60, "tuer")
    ahead.ahead = true
    equal(pick({ herbs, ahead }), 1, "chasse : le hub suivant ne compte pas")
    ns.SetBonus(false)
    equal(pick({ herbs, wolves }), 1, "chasse : /chill bonus off rend l'ordre habituel")
    ns.SetBonus(true)
    kit.now = kit.now + 7081
    equal(pick({ herbs, wolves }), 1, "chasse : buff presque fini, ordre habituel")
    equal(kit.text(ns.IsHunt(wolves), ns.IsHunt(herbs), ns.IsHunt(nil)), "true false false", "chasse : reconnue à ses monstres")
end)

case("commande", function()
    local state = world()
    ns.GuideOn = function() return false end
    state.auras = { aura(ONYXIA, 6120, 7200) }
    SlashCmdList.CHILLAX("bonus off")
    equal(ns.BonusOn(), false, "commande : /chill bonus off")
    SlashCmdList.CHILLAX("bonus on")
    equal(ns.BonusOn(), true, "commande : /chill bonus on")
    equal(heard("Onyxia 1 h 42"), 2, "commande : dit les bonus actifs")
end)
