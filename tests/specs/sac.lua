-- Domain/Bags.lua : contenu des sacs et de la banque, besoins des métiers, destin de chaque objet, alertes.
local ns, kit = ...
local equal, case, heard = kit.equal, kit.case, kit.heard

local LAINE, SOIE, ROULEAU, MINERAI, BARRE = 2592, 4306, 2997, 2771, 3576

-- Sacs et banque inventés : contents[sac] = { { id, nombre }, ... }, items[id] = { nom, qualité, prix, classe, sous-classe, lien }.
local function world(items)
    local state = { contents = { [0] = {} }, items = items or {}, skills = {}, reads = 0 }
    C_Container.GetContainerNumSlots = function(bag) return state.contents[bag] and #state.contents[bag] or 0 end
    C_Container.GetContainerItemInfo = function(bag, slot)
        state.reads = state.reads + 1
        local item = (state.contents[bag] or {})[slot]
        return item and item[1] and { itemID = item[1], stackCount = item[2], isBound = item.bound } or nil
    end
    C_Item = nil
    GetItemInfo = function(id)
        local item = state.items[id]
        if item then return item[1], nil, item[2], item.level or 1, 1, "", "", 1, "", "", item[3], item[4], item[5], item[6] end
    end
    Auctionator = nil
    ns.Skill = function(name) return state.skills[name] end
    ns.ResetProfessionReadyAlerts()
    function state.refresh() kit.fire("BAG_UPDATE", 0); kit.advance(0.2) end
    function state.bag(list) state.contents[0] = list; state.refresh() end
    state.refresh()
    return state
end

-- Un métier et ses étapes : { id, label, compos, now = étape en cours, done = faite, fois, stock }.
local function trade(skill, steps)
    local items = {}
    for index, step in ipairs(steps) do
        items[index] = { status = { focus = step.now, done = step.done },
            palier = { id = step.id, label = step.label, recette = { nom = step.label, fois = step.fois, stock = step.stock, compos = step.compos } } }
    end
    return { skill = skill, items = items }
end
local function plan(state, ...)
    ns.plan.objectifs = { ... }
    ns.RouteState = function(objectif) return objectif.items end
    for _, objectif in ipairs(ns.plan.objectifs) do state.skills[objectif.skill] = { rank = 50 } end
    ns.ClearNeedIndex()
end

case("noms comparés", function()
    equal(ns.Normalize("  Œil   de TIGRE "), "oeil de tigre", "nom : ligature, majuscules et espaces en trop")
    equal(ns.Normalize("Minerai d’Étain"), "minerai d'etain", "nom : apostrophe courbe et accent")
    equal(ns.Normalize(nil), "", "nom : rien")
end)

case("contenu des sacs", function()
    local state = world({ [LAINE] = { "Étoffe de laine", 1, 33 }, [ROULEAU] = { "Rouleau d'étoffe de laine", 1, 100 } })
    state.contents[4], state.contents[5] = { { LAINE, 5 } }, { { LAINE, 50 } }
    state.bag({ { LAINE, 20 }, {}, { LAINE, 3 }, { ROULEAU, 2 } })
    local bags = ns.Bags()
    equal(bags.used .. "/" .. bags.total, "4/5", "sacs : emplacements pris et total, les cinq sacs mais pas la banque")
    equal(#bags.items, 2, "sacs : un objet par ligne, ses piles réunies")
    equal(bags.items[1].count, 28, "sacs : piles additionnées d'un sac à l'autre")
    equal(bags.partial, false, "sacs : tous les noms connus")
    local have, raw, kind = ns.BagCount(ROULEAU)
    equal(have .. "+" .. raw .. " " .. tostring(kind), "2+9 tissu", "sacs : 28 étoffes donnent 9 rouleaux, le reste ne compte pas")
    have, raw = ns.BagCount("Rouleau d'étoffe de laine")
    equal(have .. "+" .. raw, "2+9", "sacs : pareil en cherchant par nom")
    state.contents[0][1] = nil
    equal(ns.Bags().used, 4, "sacs : lus une seule fois tant que rien ne bouge")

    -- Un nom pas encore reçu du serveur : on relit quand il arrive.
    state.bag({ { 777, 1 } })
    equal(ns.Bags().partial, true, "sacs : un nom manque")
    equal(ns.Bags().items[1].name, "objet 777", "sacs : en attendant, l'objet garde un nom lisible")
    state.items[777] = { "Fiole", 1, 5 }
    kit.fire("GET_ITEM_INFO_RECEIVED")
    equal(ns.Bags().items[1].name, "Fiole", "sacs : le nom arrivé, les sacs sont relus")
end)

case("rafale de changements", function()
    local state = world()
    local changes = 0
    local fire = ns.Fire
    ns.Fire = function(name) if name == "BAGS_CHANGED" then changes = changes + 1 end return fire(name) end
    for _ = 1, 6 do kit.fire("BAG_UPDATE", 0) end
    equal(changes, 0, "rafale : rien pendant la rafale")
    kit.advance(1)
    equal(changes, 1, "rafale : six changements, une seule mise à jour")
    state.refresh()
    equal(changes, 2, "rafale : le changement suivant est bien vu")
end)

case("banque", function()
    local state = world()
    state.contents[-1], state.contents[5], state.contents[11], state.contents[12] =
        { { SOIE, 7 } }, { { SOIE, 3 }, { LAINE, 9 } }, { { SOIE, 1 } }, { { SOIE, 90 } }
    state.refresh()
    equal(ns.BankCount(SOIE), 0, "banque : jamais ouverte, on ne sait rien")
    kit.fire("BANKFRAME_OPENED")
    equal(ns.BankCount(SOIE), 11, "banque : le coffre et ses sept sacs, additionnés")
    state.contents[-1] = { { SOIE, 20 } }
    kit.fire("PLAYERBANKSLOTS_CHANGED")
    equal(ns.BankCount(SOIE), 24, "banque : un dépôt est vu pendant qu'elle est ouverte")
    kit.fire("BANKFRAME_CLOSED")
    state.contents[-1] = {}
    kit.fire("PLAYERBANKSLOTS_CHANGED")
    state.refresh()
    equal(ns.BankCount(SOIE), 24, "banque : fermée, on garde ce qu'on a vu")
    equal(ns.BankCount("4306"), 0, "banque : seulement par identifiant d'objet")
end)

case("besoins des métiers", function()
    local state = world({ [ROULEAU] = { "Rouleau", 1, 1 }, [LAINE] = { "Laine", 1, 1 } })
    plan(state, trade("Couture", {
        { id = "a", label = "Capes", now = true, fois = 4, compos = { { nom = "Rouleau", id = ROULEAU, qte = 2 } } },
        { id = "b", label = "Robes", fois = 3, compos = { { nom = "Rouleau", id = ROULEAU } } },
        { id = "c", label = "Faite", done = true, fois = 50, compos = { { nom = "Rouleau", id = ROULEAU } } },
        { id = "d", label = "Avance", stock = true, fois = 50, compos = { { nom = "Rouleau", id = ROULEAU } } },
    }), trade("Secourisme", { { id = "s", label = "Bandages", now = true, fois = 5, compos = { { nom = "Laine", id = LAINE } } } }))
    equal(ns.NeedsById()[ROULEAU], 11, "besoins : 4 × 2 + 3, sans l'étape faite ni les rouleaux d'avance")
    equal(ns.Needs()["rouleau"], 11, "besoins : le même compte par nom")
    local function need(id) local n = ns.ProfessionNeed(id) return n and n.state .. " " .. n.needNow .. "/" .. n.needTotal or "aucun" end
    equal(need(ROULEAU), "now 8/11", "besoins : il en manque pour l'étape en cours")
    state.bag({ { ROULEAU, 7 }, { LAINE, 2 } })
    equal(need(ROULEAU), "now 8/11", "besoins : sept rouleaux et deux étoffes, encore un de trop peu")
    state.bag({ { ROULEAU, 7 }, { LAINE, 3 } })
    equal(need(ROULEAU), "ready 8/11", "besoins : trois étoffes font le huitième rouleau")
    state.bag({ { ROULEAU, 10 } })
    equal(need(ROULEAU), "ready 8/11", "besoins : assez pour l'étape, pas pour la suite")
    state.bag({ { ROULEAU, 11 } })
    equal(need(ROULEAU), "surplus 8/11", "besoins : tout est couvert")
    state.bag({ { ROULEAU, 6 } })
    ns.Perso().bank = { [ROULEAU] = 1, [LAINE] = 4 }
    equal(need(ROULEAU), "ready 8/11", "besoins : la banque compte, rouleaux et étoffes")
    equal(need(LAINE), "now 5/5", "besoins : l'étoffe réclamée pour elle-même (bandages) passe avant le rouleau")
    equal(need(SOIE), "aucun", "besoins : personne ne réclame la soie")
    equal(ns.ProfessionNeed(LAINE).primary, false, "besoins : le secourisme est un métier secondaire")
    equal(ns.ProfessionNeed({ id = ROULEAU }).primary, true, "besoins : la couture, un métier principal")

    -- Une étape à venir seulement.
    plan(state, trade("Forge", { { id = "f", label = "Heaume", compos = { { nom = "Barre", id = BARRE, qte = 6 } } } }))
    equal(need(BARRE), "later 0/6", "besoins : une étape à venir, on garde pour plus tard")
    local ore = ns.ProfessionNeed(MINERAI)
    equal(ore.isRaw and ore.productId, BARRE, "besoins : le minerai compte pour sa barre")
    state.skills.Forge = nil
    ns.ClearNeedIndex()
    equal(need(BARRE), "aucun", "besoins : métier pas appris, rien à garder")
end)

case("métier principal d'abord", function()
    local state = world()
    plan(state,
        trade("Secourisme", { { id = "s", label = "Bandages", now = true, fois = 40, compos = { { nom = "Soie", id = SOIE } } } }),
        trade("Couture", { { id = "a", label = "Capes", fois = 5, compos = { { nom = "Soie", id = SOIE } } } }),
        trade("Travail du cuir", { { id = "x", label = "Potion", now = true, fois = 2, compos = { { nom = "Soie", id = SOIE } } } }))
    local need = ns.ProfessionNeed(SOIE)
    local order = {}
    for _, entry in ipairs(need.entries) do order[#order + 1] = entry.skill end
    equal(table.concat(order, ","), "Travail du cuir,Couture,Secourisme", "métiers : principal en cours, principal à venir, puis secondaire")
    equal(need.main.focusLabel, "Potion", "métiers : l'étape montrée est celle en cours")
    equal(need.needNow .. "/" .. need.needTotal, "2/7", "métiers : le besoin compté est celui des métiers principaux")
    equal(ns.IsPrimaryProfession("Pêche"), false, "métiers : la pêche est secondaire, avec ou sans accent")
    equal(ns.IsPrimaryProfession("Minage"), true, "métiers : le minage est principal")
    equal(ns.IsPrimaryProfession(nil), false, "métiers : sans nom, aucun")
end)

case("besoins gardés en mémoire", function()
    local state = world()
    plan(state, trade("Forge", { { id = "f", label = "Heaume", compos = { { nom = "Barre", id = BARRE, qte = 6 } } } }))
    local reads, route = 0, ns.RouteState
    ns.RouteState = function(objectif) reads = reads + 1 return route(objectif) end
    ns.ProfessionNeed(BARRE); ns.ProfessionNeed(BARRE)
    equal(reads, 1, "mémoire : la route des métiers n'est lue qu'une fois")
    kit.now = kit.now + 5
    ns.ProfessionNeed(BARRE)
    equal(reads, 1, "mémoire : gardée cinq secondes")
    kit.now = kit.now + 1
    ns.ProfessionNeed(BARRE)
    equal(reads, 2, "mémoire : relue ensuite, si le jeu n'a rien signalé")
    kit.fire("SKILL_LINES_CHANGED")
    ns.ProfessionNeed(BARRE)
    equal(reads, 3, "mémoire : relue dès qu'un métier monte")
    ns.plan.objectifs = { ns.plan.objectifs[1] }
    ns.ProfessionNeed(BARRE)
    equal(reads, 4, "mémoire : relue si le plan change")
end)

case("alerte « assez de composants »", function()
    local state = world({ [ROULEAU] = { "Rouleau", 1, 1 } })
    plan(state, trade("Couture", { { id = "a", label = "Capes", now = true, fois = 4, compos = { { nom = "Rouleau de laine", id = ROULEAU, qte = 2 } } } }),
        trade("Secourisme", { { id = "s", label = "Bandages", now = true, compos = { { nom = "Soie", id = SOIE } } } }))
    state.bag({ { ROULEAU, 7 }, { SOIE, 9 } })
    equal(heard("assez de"), 0, "alerte : il en manque un, silence (et rien pour un métier secondaire)")
    state.bag({ { ROULEAU, 9 } })
    equal(heard("Couture — assez de Rouleau de laine (8/8) pour « Capes »"), 1, "alerte : le compte y est")
    state.bag({ { ROULEAU, 10 } })
    equal(heard("assez de"), 1, "alerte : dite une seule fois")
    state.bag({ { ROULEAU, 2 } })
    state.bag({ { ROULEAU, 8 } })
    equal(heard("assez de"), 2, "alerte : redite après être redescendu")
    ns.ResetProfessionReadyAlerts()
    ns.Perso().bank = { [LAINE] = 3 }
    state.bag({ { ROULEAU, 6 }, { LAINE, 3 } })
    equal(heard("assez de"), 3, "alerte : l'étoffe de la banque et celle du sac comptent (6 + 2)")
    ns.Perso().bank = nil
    ns.ResetProfessionReadyAlerts()
    ns.db.ui.reminders = false
    state.bag({ { ROULEAU, 8 } })
    equal(heard("assez de"), 3, "alerte : muette quand les rappels sont coupés")
end)

case("désenchantement", function()
    local state = world()
    local function can(rank, itemLevel, classID, quality)
        state.skills.Enchantement = rank and { rank = rank } or nil
        return ns.CanDisenchant({ quality = quality or 2, classID = classID or 2, itemLevel = itemLevel })
    end
    equal(can(1, 20), true, "désenchanter : niveau d'objet 20, dès le premier point")
    equal(can(24, 21), false, "désenchanter : niveau d'objet 21, il faut 25")
    equal(can(25, 25), true, "désenchanter : 25 suffisent jusqu'au niveau d'objet 25")
    equal(can(49, 26), false, "désenchanter : niveau d'objet 26, il faut 50")
    equal(can(224, 65), false, "désenchanter : niveau d'objet 65, il faut 225")
    equal(can(225, 65), true, "désenchanter : 225 suffisent au niveau d'objet 65")
    equal(can(300, 10), false, "désenchanter : enchantement fini, plus besoin")
    equal(can(299, 10), true, "désenchanter : à 299 il reste un point")
    equal(can(nil, 10), false, "désenchanter : sans le métier, non")
    equal(can(100, 10, 7), false, "désenchanter : ni arme ni armure, non")
    equal(can(100, 10, 4, 3), false, "désenchanter : un bleu se garde")
end)

case("destin d'un objet", function()
    local state = world()
    local function fate(item, left, leftById) return (ns.ItemFate(item, left or {}, leftById)) or "ignoré" end
    equal(fate({ key = "caisse egaree", quality = 0 }), "caisse", "destin : une caisse se livre, même grise")
    equal(fate({ key = "dent", quality = 0 }), "marchand", "destin : gris au marchand")
    equal(fate({ key = "epee", quality = 2, classID = 2, bound = true }), "marchand", "destin : un vert lié, au marchand")
    equal(fate({ key = "casque", quality = 3, classID = 4 }), "hv", "destin : un bleu non lié, à l'hôtel des ventes")
    equal(fate({ key = "epee", quality = 1, classID = 2 }), "ignoré", "destin : une arme blanche n'est pas triée")
    equal(fate({ key = "rubis", quality = 2, classID = 3 }), "hv", "destin : une gemme se vend")
    equal(fate({ key = "anneau de rubis", quality = 2, classID = 4, bound = true }), "marchand", "destin : un anneau de rubis n'est pas une gemme")
    equal(fate({ key = "minerai de fer", quality = 1, classID = 7, subClassID = 7 }), "hv", "destin : sans la forge, le minerai se vend")
    state.skills.Forge = { rank = 1 }
    equal(fate({ key = "minerai de fer", quality = 1, classID = 7, subClassID = 7 }), "garder", "destin : avec la forge, il se garde")
    equal(fate({ key = "etoffe de lin", quality = 1, classID = 7, subClassID = 5 }), "hv", "destin : le tissu que personne ne réclame se vend")
    equal(fate({ key = "peau", quality = 1, classID = 7, subClassID = 6 }), "ignoré", "destin : le reste n'est pas trié")

    -- Le besoin se partage entre l'objet et son brut.
    local left = { [ROULEAU] = 5 }
    local function keep(id, count) return (select(2, ns.ItemFate({ id = id, key = "x", quality = 1, count = count }, {}, left))) end
    equal(keep(ROULEAU, 3), 3, "partage : trois rouleaux gardés sur cinq")
    equal(keep(LAINE, 20), 6, "partage : six étoffes pour les deux qui manquent, pas vingt")
    equal(left[ROULEAU], 0, "partage : le besoin est couvert")
    equal(keep(ROULEAU, 4), 0, "partage : la suite est en trop")
    left[ROULEAU] = 5
    equal(keep(LAINE, 7), 7, "partage : sept étoffes, toutes gardées")
    equal(left[ROULEAU], 2, "partage : elles comptent pour trois rouleaux")
    local byName = { ["rouleau d'etoffe de laine"] = 2 }
    local _, kept = ns.ItemFate({ key = "etoffe de laine", quality = 1, count = 10 }, byName)
    equal(kept .. "/" .. byName["rouleau d'etoffe de laine"], "6/0", "partage : pareil sans identifiant, par le nom")
end)

case("prix et tri", function()
    local state = world({ [1] = { "Zèbre", 0, 3 }, [2] = { "Arc", 0, 3 }, [3] = { "Rubis", 2, 10, 3 }, [4] = { "Saphir", 2, 45, 3 },
        [BARRE] = { "Barre", 1, 20, 7, 7 }, [MINERAI] = { "Minerai", 1, 5, 7, 7 } })
    plan(state, trade("Forge", { { id = "f", label = "Heaume", compos = { { nom = "Lingot", id = BARRE, qte = 6 } } } }))
    local prices = { [3] = 500, [4] = 0 }
    Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(_, id) return prices[id] end } } }
    state.bag({ { 1, 2 }, { 2, 2 }, { 3, 2 }, { 4, 1 }, { MINERAI, 10 }, { BARRE, 4 } })
    local sorted = ns.SortBags()
    local function row(group, index) local r = sorted.groups[group][index] return r and r.entry.name .. "×" .. r.count .. "=" .. r.value or "rien" end
    equal(row("garder", 1), "Barre×4=80", "tri : les barres d'abord")
    equal(row("garder", 2), "Minerai×2=10", "tri : puis deux minerais pour finir les six")
    equal(row("hv", 1), "Rubis×2=1000", "tri : le plus cher en tête, au prix de l'hôtel des ventes")
    equal(row("hv", 2), "Saphir×1=45", "tri : pas de prix vu (0), celui du marchand")
    equal(row("hv", 3), "Minerai×8=40", "tri : les huit minerais en trop se vendent")
    equal(row("marchand", 1) .. " " .. row("marchand", 2), "Arc×2=6 Zèbre×2=6", "tri : à valeur égale, par nom")
    equal(sorted.totals.hv .. "/" .. sorted.totals.marchand .. "/" .. sorted.totals.unknown, "1085/12/2", "tri : totaux, et deux prix inconnus")
end)
