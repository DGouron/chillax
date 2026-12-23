-- Domain/Merchant.lua : ce qui part à la vente, par lots, et ce que le chat en dit.
local ns, kit = ...
local equal, case, heard = kit.equal, kit.case, kit.heard

-- Un sac inventé : { id, nombre, qualité, prix, options }. Vendre une case la vide.
local function bag(items)
    local sold = {}
    C_Container.GetContainerNumSlots = function(index) return index == 0 and #items or 0 end
    C_Container.GetContainerItemInfo = function(index, slot)
        local item = index == 0 and items[slot]
        if not item or item.gone then return nil end
        return { itemID = item[1], stackCount = item[2], quality = item[3], isLocked = item.locked, hasNoValue = item.noValue }
    end
    C_Container.UseContainerItem = function(_, slot) items[slot].gone = true; sold[#sold + 1] = items[slot][1] end
    C_Item = nil
    GetItemInfo = function(id)
        for _, item in ipairs(items) do
            if item[1] == id then return "Objet " .. id, nil, item[3], 1, 1, "", "", 1, "", "", item[4] end
        end
    end
    ns.ProfessionNeed = function() return nil end
    return sold
end

case("ce qui se vend", function()
    local function sells(info) return ns.ShouldAutoSell(info) end
    ns.ProfessionNeed = function(id) return id == 9 and { state = "later" } or nil end
    equal(sells({ id = 1, quality = 0, sellPrice = 1 }), true, "vente : un gris d'une pièce de cuivre se vend")
    equal(sells({ id = 1, quality = 0, sellPrice = 0 }), false, "vente : un gris sans prix reste")
    equal(sells({ id = 1, quality = 1, sellPrice = 50 }), false, "vente : un objet blanc reste")
    equal(sells({ id = 1, quality = 0, sellPrice = 5, locked = true }), false, "vente : une case verrouillée reste")
    equal(sells({ id = 1, quality = 0, sellPrice = 5, hasNoValue = true }), false, "vente : un objet sans valeur marchande reste")
    equal(sells({ id = 9, quality = 0, sellPrice = 5 }), false, "vente : un gris qu'un métier réclame reste")
    equal(sells({ quality = 0, sellPrice = 5 }), false, "vente : objet inconnu, on n'y touche pas")
    equal(sells(nil), false, "vente : case vide, on n'y touche pas")
end)

case("annonce de la vente", function()
    local function message(price, count, silent)
        kit.said = {}
        bag({ { 1, count, 0, price } })
        ns.SellJunk(silent)
        return kit.said[1] or "rien"
    end
    local function says(price, count, text, label)
        local line = message(price, count)
        equal(line:sub(-#text), text, label .. " (" .. line .. ")")
    end
    says(12345, 1, "(1 po 23 pa 45 pc).", "annonce : or, argent et cuivre")
    says(10005, 1, "(1 po 0 pa 5 pc).", "annonce : zéro argent dit quand il y a de l'or")
    says(250, 3, "(7 pa 50 pc).", "annonce : le prix compte toute la pile")
    says(10099, 1, "(1 po 0 pa 99 pc).", "annonce : 99 pièces de cuivre après l'or")
    says(9999, 1, "(99 pa 99 pc).", "annonce : juste sous une pièce d'or")
    says(20000, 1, "(2 po 0 pa 0 pc).", "annonce : deux pièces d'or pile")
    says(100, 1, "(1 pa 0 pc).", "annonce : une pièce d'argent pile")
    says(99, 1, "(99 pc).", "annonce : du cuivre seul")
    equal(message(250, 3):find(": 3 gris", 1, true) ~= nil, true, "annonce : le nombre d'objets, pas de piles")
    equal(message(100, 1, true), "rien", "annonce : silencieuse sur demande")
    ns.db.ui.reminders = false
    equal(message(100, 1), "rien", "annonce : rien quand les rappels sont coupés")
    ns.db.ui.reminders = true
    equal(message(0, 1), "rien", "annonce : rien vendu, rien à dire")
end)

case("vente par lots", function()
    local function greys(count)
        local items = {}
        for id = 1, count do items[id] = { id, 2, 0, 10 } end
        return items
    end
    local items = greys(12)
    local sold = bag(items)
    kit.fire("MERCHANT_SHOW")
    equal(#sold, 5, "lots : cinq objets d'abord")
    items[6][1], items[6][3] = 99, 2 -- un objet vert a pris la place du gris repéré
    kit.advance(0.25)
    equal(#sold, 9, "lots : cinq cases de plus, sauf celle où un autre objet est arrivé")
    kit.advance(0.25)
    equal(#sold, 11, "lots : puis la fin")
    equal(items[6].gone, nil, "lots : l'objet arrivé entre-temps est gardé")
    equal(heard(": 22 gris"), 1, "lots : une seule annonce, à la fin, avec ce qui est vraiment parti")

    sold, kit.said = bag(greys(12)), {}
    kit.fire("MERCHANT_SHOW")
    kit.fire("MERCHANT_CLOSED")
    kit.advance(2)
    equal(#sold, 5, "lots : marchand fermé, on s'arrête (« utiliser » équiperait l'objet)")
    equal(heard(": 10 gris"), 1, "lots : et le chat dit ce qui est parti")

    sold = bag(greys(12))
    kit.fire("MERCHANT_SHOW")
    kit.fire("MERCHANT_CLOSED")
    kit.fire("MERCHANT_SHOW")
    equal(#sold, 10, "lots : marchand rouvert, la vente reprend")
    kit.advance(0.25)
    equal(#sold, 12, "lots : l'ancienne vente ne continue pas à côté de la nouvelle")

    sold = bag(greys(3))
    ns.SetAutoSell(false)
    kit.fire("MERCHANT_SHOW")
    equal(#sold, 0, "lots : vente automatique coupée, rien ne part")
    equal(ns.SetAutoSell(true), true, "lots : le réglage est gardé")
    kit.fire("MERCHANT_SHOW")
    equal(#sold, 3, "lots : remise, elle vend")
    local count, copper = (function() bag(greys(3)) return ns.SellJunk(true) end)()
    equal(count .. "/" .. copper, "6/60", "lots : nombre et valeur de ce qui part")
    kit.fire("MERCHANT_CLOSED")
end)

case("sacs visités", function()
    local sold = bag({ { 1, 1, 0, 5 } })
    local visited = {}
    C_Container.GetContainerNumSlots = function(index) visited[#visited + 1] = index return 0 end
    ns.SellJunk(true)
    equal(table.concat(visited, ","), "0,1,2,3,4", "vente : les cinq sacs portés, jamais la banque")
    equal(#sold, 0, "vente : sacs vides, rien ne part")
end)

case("composants chez le marchand", function()
    local stock = { "item:1:0", "item:2:0", "item:3:0", "item:4:0", "objet sans lien" }
    GetMerchantNumItems = function() return #stock end
    GetMerchantItemLink = function(index) return stock[index] end
    local states = { "now", "later", "ready", "surplus" }
    ns.ProfessionNeed = function(id) return { state = states[id] } end
    local function wanted() local out = {} for index in pairs(ns.MerchantNeeds()) do out[#out + 1] = index end table.sort(out) return table.concat(out, ",") end
    equal(wanted(), "1,2", "composants : seulement ceux qui manquent, maintenant ou plus tard")
    stock = { "item:1:0" }
    equal(wanted(), "1", "composants : un marchand d'un seul objet")
    GetMerchantNumItems = function() error("fermé") end
    equal(wanted(), "", "composants : marchand déjà fermé, aucune erreur")
    GetMerchantNumItems = nil
    equal(wanted(), "", "composants : API absente, aucune erreur")
end)

case("gris réclamé par un métier", function()
    local need
    ns.ProfessionNeed = function() return need end
    local grey = { id = 1, quality = 0, sellPrice = 5 }
    equal(ns.ShouldAutoSell(grey), true, "vente : un gris dont aucun métier ne veut part")
    for _, state in ipairs({ "now", "later", "ready", "surplus" }) do
        need = { state = state }
        equal(ns.ShouldAutoSell(grey), false, "vente : un gris réclamé par un métier reste (" .. state .. ")")
    end
end)
