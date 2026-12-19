-- Chillax : les livres de bibliothèque de Forever.
-- Chaque livre trouvé dans le monde se rend au bibliothécaire de Hurlevent (Garion Wendell, ou Jennea Cannon pour
-- ceux de niveau 60) : c'est une quête par livre. Le nombre de livres rendus débloque des paliers (10, 20, 25, 35)
-- avec une récompense au choix. Ce module compte les livres, dit ce que chacun rapporte, conseille une récompense
-- selon la classe, pose des repères sur la minicarte et annonce les livres de la zone où tu entres.
-- Données : plan.livres, écrit par feuille-de-route/livres/build_livres.py (QuestieDB + Wowhead Forever FR).

local _, ns = ...

local CHAT = "|cffe2b657Chillax|r : "
local BOOK_ICON = "Interface\\Icons\\INV_Misc_Book_09"
local LIBRARIAN_ICON = "Interface\\Icons\\INV_Misc_Book_11"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local PINS_REF = "Chillax-livres"

-- taille : diamètre d'un repère de minicarte, en pixels.
ns.LIVRES = { taille = 16 }

local EMPTY = { livres = {}, paliers = {}, pnj = {} }
function ns.LivresData() return ns.plan.livres or EMPTY end

-- Réglages du compte : repères de minicarte et annonce de zone, actifs par défaut.
function ns.LivresReglages()
    return ns.Store.Livres()
end

local function itemCount(id)
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    if not get then return 0 end
    local ok, count = pcall(get, id, true)
    return ok and tonumber(count) or 0
end

-- « rendu », « sac » (livre ramassé ou quête prise, pas encore rendu) ou « trouver ».
function ns.LivreEtat(book)
    if ns.QuestDone(book.quete) then return "rendu" end
    if itemCount(book.objet) > 0 or ns.QuestInLog(book.quete) then return "sac" end
    return "trouver"
end

-- Tous les endroits où ce livre peut se ramasser (Rumi de Gnomeregan en a deux).
function ns.LivreLieux(book)
    local list = {}
    if book.map and book.x then table.insert(list, book) end
    for _, other in ipairs(book.autres or {}) do table.insert(list, other) end
    return list
end

function ns.LivreSurCarte(book, map)
    for _, place in ipairs(ns.LivreLieux(book)) do
        if place.map == map then return place end
    end
end

-- XP à ton niveau : la mesure Forever (au niveau du livre) réduite comme en Classic quand tu le dépasses
-- de plus de 5 niveaux. Rien au niveau 60.
local XP_SCALE = { [6] = 0.8, [7] = 0.6, [8] = 0.4, [9] = 0.2 }
function ns.LivreXP(book, level)
    level = level or UnitLevel("player") or 1
    if level >= 60 or not book.xp then return nil end
    local gap = level - (book.niveau or level)
    local ratio = gap <= 5 and 1 or (XP_SCALE[gap] or 0.1)
    return math.floor(book.xp * ratio / 5 + 0.5) * 5
end

-- Où tu en es : livres rendus, dans le sac, état de chaque palier.
-- Palier : « fait », « livres » (il en manque), « avant » (le palier précédent du même bibliothécaire n'est pas
-- rendu), « niveau » (niveau requis pas atteint) ou « pret » (va le chercher).
function ns.LivresBilan(level)
    local data = ns.LivresData()
    level = level or UnitLevel("player") or 1
    local bilan = { total = #data.livres, rendus = 0, sac = 0, etats = {}, paliers = {}, sacPar = {} }
    for _, book in ipairs(data.livres) do
        local etat = ns.LivreEtat(book)
        bilan.etats[book.quete] = etat
        if etat == "rendu" then
            bilan.rendus = bilan.rendus + 1
        elseif etat == "sac" then
            bilan.sac = bilan.sac + 1
            bilan.sacPar[book.pnj] = (bilan.sacPar[book.pnj] or 0) + 1
        end
    end
    bilan.compte = bilan.rendus + bilan.sac
    local previous = {}
    for _, palier in ipairs(data.paliers) do
        local state = { palier = palier, manque = math.max(0, palier.livres - bilan.rendus) }
        local before = previous[palier.pnj]
        if ns.QuestDone(palier.quete) then
            state.etat = "fait"
        elseif state.manque > 0 then
            state.etat = "livres"
        elseif before and not ns.QuestDone(before) then
            state.etat = "avant"
        elseif level < (palier.requis or 1) then
            state.etat = "niveau"
        else
            state.etat = "pret"
        end
        previous[palier.pnj] = palier.quete
        table.insert(bilan.paliers, state)
        if state.etat ~= "fait" and not bilan.prochain then bilan.prochain = state end
    end
    return bilan
end

-- Le palier qu'atteint ton n-ième livre : le premier pas encore rendu qui en demande au moins n.
function ns.LivrePalier(bilan, n)
    for _, state in ipairs(bilan.paliers) do
        if state.etat ~= "fait" and state.palier.livres >= n then return state end
    end
end

-- Conseil de récompense -----------------------------------------------------------------------

-- Qui peut porter quoi : boucliers et arcs ne vont pas à toutes les classes.
local PORT = {
    Bouclier = { PALADIN = true, WARRIOR = true, SHAMAN = true },
    Arc = { WARRIOR = true, HUNTER = true, ROGUE = true },
}
-- Poids des valeurs d'une récompense (plan.livres → recompenses[].valeurs) par classe.
-- Gros Mur est paladin protection : défense, endurance et bouclier d'abord.
ns.LIVRES_POIDS = {
    PALADIN = { ["Défense"] = 3, Endurance = 2, Bouclier = 20, Force = 1.5, Bloquer = 0.3, ["Agilité"] = 0.5, Armure = 0.01 },
    WARRIOR = { Force = 2, Endurance = 2, ["Défense"] = 2, ["Agilité"] = 1.5, Bouclier = 10, Bloquer = 0.3, Armure = 0.01 },
    PRIEST = { Intelligence = 2, Esprit = 2, soins = 1.5, ["dégâts des sorts"] = 1, Endurance = 0.5 },
    MAGE = { Intelligence = 2, ["dégâts des sorts"] = 1.5, ["dégâts de feu"] = 1, Esprit = 1, Endurance = 0.5 },
    HUNTER = { ["Agilité"] = 2, Endurance = 1, Intelligence = 0.5 },
    ROGUE = { ["Agilité"] = 2, Force = 1, Endurance = 1 },
}
local POIDS_DEFAUT = { Endurance = 1, Force = 1, ["Agilité"] = 1, Intelligence = 1, Esprit = 1, soins = 1, ["dégâts des sorts"] = 1 }

function ns.LivreConseil(palier, classe)
    classe = classe or select(2, UnitClass("player"))
    if ns.ScoreItem then
        local spec = ns.GEAR_DEFAULT_SPEC and ns.GEAR_DEFAULT_SPEC[classe] or "default"
        if classe == (UnitClass and select(2, UnitClass("player"))) and ns.GearSpec then
            spec = ns.GearSpec()
        end
        local best, bestScore
        for _, reward in ipairs(palier.recompenses or {}) do
            local score, ok = ns.ScoreItem(reward, classe, spec)
            if ok and (not bestScore or score > bestScore) then best, bestScore = reward, score end
        end
        return best
    end
    local poids = ns.LIVRES_POIDS[classe] or POIDS_DEFAUT
    local best, bestScore
    for _, reward in ipairs(palier.recompenses or {}) do
        local allowed = PORT[reward.type]
        if not allowed or allowed[classe] then
            local score = 0
            for stat, value in pairs(reward.valeurs or {}) do score = score + (poids[stat] or 0) * value end
            if score > 0 and (not bestScore or score > bestScore) then best, bestScore = reward, score end
        end
    end
    return best
end

-- Infobulle commune (minicarte, tableau) -----------------------------------------------------

local function color(name, fallback)
    local c = ns.C and ns.C[name]
    return c or fallback or { 1, 1, 1 }
end

local QUALITY = { [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 }, [4] = { 0.64, 0.21, 0.93 } }
function ns.QualiteCouleur(quality) return QUALITY[quality] or { 1, 1, 1 } end

-- Nom de zone d'un lieu de livre : celui du plan (comme le reste de Chillax), sinon celui du jeu.
function ns.LivreZone(place)
    return place.zone or ns.MapName(place.map) or "?"
end

-- Lignes { text, color, wrap } : où, état, ce que ce livre rapporte et le palier qu'il fait avancer.
-- court = true : sans la liste des récompenses du palier (l'onglet l'affiche juste en dessous).
function ns.LivreLignes(book, bilan, court)
    bilan = bilan or ns.LivresBilan()
    local data = ns.LivresData()
    local lines = {}
    local function add(text, c, wrap) table.insert(lines, { text = text, color = c, wrap = wrap }) end
    local etat = bilan.etats[book.quete] or ns.LivreEtat(book)
    local pnj = data.pnj[book.pnj] or {}
    for index, place in ipairs(ns.LivreLieux(book)) do
        add(string.format("%s%s · %.1f, %.1f", index > 1 and "ou " or "", ns.LivreZone(place), place.x, place.y), color("muted"))
    end
    if book.source then add("Sur place : " .. book.source .. " · livre de niveau " .. (book.niveau or "?"), color("muted")) end
    if etat == "rendu" then
        add("Déjà rendu.", color("done"))
    elseif etat == "sac" then
        add("Dans ton sac : à rendre à " .. (pnj.nom or "la bibliothèque") .. " (" .. (pnj.zone or "Hurlevent") .. ").", color("gold"), true)
    else
        add("À trouver.", color("ink"))
    end
    if etat ~= "rendu" then
        local n = bilan.compte + (etat == "trouver" and 1 or 0)
        local xp = ns.LivreXP(book)
        local gain = xp and ("Rapporte ≈ " .. xp .. " XP et 1 livre") or "Rapporte 1 livre"
        local target = ns.LivrePalier(bilan, n)
        if target and n == target.palier.livres then
            gain = gain .. string.format(" : le %de, il débloque le palier %d !", n, n)
        elseif target then
            gain = gain .. string.format(" : %d / %d vers le palier %d.", n, target.palier.livres, target.palier.livres)
        else
            gain = gain .. " (tous les paliers sont pris)."
        end
        add(gain, target and n == target.palier.livres and color("gold") or color("ink"), true)
        if target and not court then
            add("Palier " .. target.palier.livres .. " (« " .. target.palier.nom .. " », niveau " .. (target.palier.requis or 1)
                .. ") : au choix", color("gold"), true)
            local advice = ns.LivreConseil(target.palier)
            for _, reward in ipairs(target.palier.recompenses or {}) do
                add("  " .. (reward == advice and "★ " or "") .. reward.nom .. " : " .. (reward.resume or ""), ns.QualiteCouleur(reward.qualite), true)
            end
        end
    end
    if book.note then add(book.note, color("late"), true) end
    return lines
end

function ns.LivreTooltip(tooltip, book, pnj)
    local gold, muted = color("gold"), color("muted")
    if book then
        tooltip:AddLine(book.nom, gold[1], gold[2], gold[3])
        for _, line in ipairs(ns.LivreLignes(book)) do
            tooltip:AddLine(line.text, line.color[1], line.color[2], line.color[3], line.wrap and true or false)
        end
    elseif pnj then
        local bilan = ns.LivresBilan()
        tooltip:AddLine(pnj.nom or "Bibliothécaire", gold[1], gold[2], gold[3])
        tooltip:AddLine("Bibliothécaire · " .. (pnj.zone or "Hurlevent"), muted[1], muted[2], muted[3])
        local count = bilan.sacPar[pnj.id] or 0
        if count > 0 then
            tooltip:AddLine(count .. " livre" .. (count > 1 and "s" or "") .. " à lui rendre.", 1, 1, 1)
        end
        for _, state in ipairs(bilan.paliers) do
            if state.palier.pnj == pnj.id and state.etat == "pret" then
                tooltip:AddLine("Palier " .. state.palier.livres .. " à prendre chez lui.", gold[1], gold[2], gold[3])
            end
        end
    end
    tooltip:AddLine("Clic : onglet Livres de Chillax", muted[1], muted[2], muted[3])
end

-- Ouvre l'onglet Livres, sur un livre si on en donne un.
function ns.OpenLivre(quete)
    if not ns.Store.DB() then return end
    local ui = ns.Store.UI()
    ui.sel = ui.sel or {}
    if quete then ui.sel.livre = quete end
    if ns.OpenTab then ns.OpenTab("livres") end
end

-- Repères de minicarte ------------------------------------------------------------------------
-- HereBeDragons-Pins (fourni par Questie et TomTom) place, tourne et zoome les repères avec la minicarte.
-- Un livre de ta zone reste collé au bord quand il est loin (la direction à prendre) ; un livre d'une autre zone
-- n'apparaît qu'à portée de minicarte. Livres dans le sac : le bibliothécaire devient un repère.

local pinPool, pinsUsed = {}, 0

ns.LivresPinsLib = ns.MapPins.GetLib

local function newPin()
    local size = ns.LIVRES.taille
    local pin = CreateFrame("Button", nil, Minimap)
    pin:SetSize(size, size)
    pin:SetFrameStrata("MEDIUM")
    pin:SetFrameLevel(9)
    pin.ring = pin:CreateTexture(nil, "BACKGROUND")
    pin.ring:SetTexture(CIRCLE)
    pin.ring:SetAllPoints()
    pin.icon = pin:CreateTexture(nil, "ARTWORK")
    pin.icon:SetSize(size - 4, size - 4)
    pin.icon:SetPoint("CENTER")
    if pin.icon.SetMask then pin.icon:SetMask(CIRCLE) else pin.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    pin:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        ns.Safe("infobulle livre", function() ns.LivreTooltip(GameTooltip, self.book, self.pnj) end)
        GameTooltip:Show()
    end)
    pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pin:SetScript("OnClick", function(self) ns.OpenLivre(self.book and self.book.quete) end)
    return pin
end

-- Repose tous les repères ; renvoie le nombre posé (0 si coupé ou sans HereBeDragons).
function ns.LivresPins()
    local pins = ns.MapPins.GetLib()
    if not pins or not ns.Store.DB() then return 0 end
    ns.MapPins.RemoveAll(PINS_REF)
    pinsUsed = 0
    if ns.LivresReglages().pins == false then return 0 end
    local data = ns.LivresData()
    local bilan = ns.LivresBilan()
    local here = ns.CurrentMap()
    local gold = color("gold", { 0.89, 0.71, 0.34 })
    local function put(place, book, pnj)
        pinsUsed = pinsUsed + 1
        local pin = pinPool[pinsUsed] or newPin()
        pinPool[pinsUsed] = pin
        pin.book, pin.pnj = book, pnj
        pin.icon:SetTexture(book and BOOK_ICON or LIBRARIAN_ICON)
        pin.ring:SetVertexColor(gold[1], gold[2], gold[3], 1)
        local added = ns.MapPins.AddMinimapIcon(PINS_REF, pin, place.map, place.x / 100, place.y / 100, false, place.map == here)
        if not added then
            pin:Hide()
            pinsUsed = pinsUsed - 1
        end
    end
    for _, book in ipairs(data.livres) do
        if bilan.etats[book.quete] == "trouver" then
            for _, place in ipairs(ns.LivreLieux(book)) do put(place, book) end
        end
    end
    for key, count in pairs(bilan.sacPar) do
        local pnj = data.pnj[key]
        if count > 0 and pnj and pnj.map then put(pnj, nil, pnj) end
    end
    return pinsUsed
end

-- Au plus une fois par seconde : les sacs bougent sans arrêt en jouant.
local pinsQueued = false
local function queuePins()
    if pinsQueued then return end
    pinsQueued = true
    C_Timer.After(1, function()
        pinsQueued = false
        ns.Safe("repères livres", ns.LivresPins)
    end)
end
ns.QueueLivresPins = queuePins

-- Annonce en chat : un livre à trouver dans la zone où tu entres, ou des livres à rendre là où est le bibliothécaire.
-- Une fois par session et par livre.
local announced = {}

function ns.LivresAnnonce()
    if not ns.Store.DB() or ns.LivresReglages().annonce == false then return {} end
    local map = ns.CurrentMap()
    if not map then return {} end
    local data = ns.LivresData()
    local bilan = ns.LivresBilan()
    local pinned = ns.LivresReglages().pins ~= false and ns.MapPins.GetLib() ~= nil
    local lines = {}
    for _, book in ipairs(data.livres) do
        local place = bilan.etats[book.quete] == "trouver" and ns.LivreSurCarte(book, map)
        if place and not announced[book.quete] then
            announced[book.quete] = true
            table.insert(lines, string.format("un livre de bibliothèque est dans cette zone, « %s » (%.1f, %.1f)%s.",
                book.nom, place.x, place.y, pinned and ", repère sur la minicarte" or ""))
        end
    end
    for key, count in pairs(bilan.sacPar) do
        local pnj = data.pnj[key]
        if count > 0 and pnj and pnj.map == map and announced["pnj:" .. key] ~= count then
            announced["pnj:" .. key] = count
            table.insert(lines, string.format("%d livre%s à rendre à %s, %s.", count, count > 1 and "s" or "", pnj.nom, pnj.zone or "ici"))
        end
    end
    for _, line in ipairs(lines) do print(CHAT .. line) end
    return lines
end

-- La carte du joueur n'est à jour qu'un instant après le changement de zone.
ns.On("ZONE_CHANGED_NEW_AREA", function()
    queuePins()
    C_Timer.After(2, function() ns.Safe("annonce livres", ns.LivresAnnonce) end)
end)
ns.On("PLAYER_ENTERING_WORLD", function()
    C_Timer.After(3, function() ns.Safe("repères livres", ns.LivresPins) end)
    C_Timer.After(9, function() ns.Safe("annonce livres", ns.LivresAnnonce) end)
end)
ns.On("QUEST_TURNED_IN", queuePins)
ns.Listen("BAGS_CHANGED", queuePins)
