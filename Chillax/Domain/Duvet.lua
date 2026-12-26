-- La chaîne cachée du sac de couchage (Alliance, niveau 14) : six quêtes qui se rendent et se reprennent en
-- cliquant des objets du décor, sans combat. Une halte se fait en passant quand la route traverse sa carte ;
-- /chill duvet y mène exprès. Questie n'a pas de PNJ pour ces quêtes : les lieux sont ici.

local _, ns = ...

local CHAT = "|cffe2b657Chillax|r : "

ns.DUVET = { niveau = 14, max = 60 }

-- Dans l'ordre : la halte `i` rend la quête `i - 1` et donne la quête `i` ; la dernière donne le sac.
-- points : { carte, x, y }, plusieurs quand le lieu exact n'est pas sûr ou touche deux cartes.
-- pres : cartes voisines d'où le détour se propose. xp : quêtes de la chaîne d'après Questie (Forever).
local HALTES = {
    { quest = 79008, objet = "restes calcinés", lieu = "ferme des Alexston, Marche de l'Ouest",
        points = { { 1436, 37.3, 50.4 } }, pres = { 1429, 1453, 1431 }, route = "dans la Marche de l'Ouest" },
    { quest = 79192, objet = "planche clouée", lieu = "tour brûlée, sud des Tarides",
        points = { { 1413, 46.2, 74.1 } }, pres = { 1440, 1442, 1445 },
        route = "évite la Croisée et le camp Taurajo (gardes de la Horde)" },
    { quest = 79980, objet = "contenu de poches", lieu = "camp après la retraite de Roche-Soleil",
        points = { { 1442, 54.63, 52.44 }, { 1442, 40.75, 52.57 } }, pres = { 1413, 1440, 1443 },
        route = "par les Tarides, loin de la Croisée" },
    { quest = 79974, objet = "monticule de terre", lieu = "colline au nord du camp",
        points = { { 1442, 39.6, 49.85 } }, pres = { 1413, 1440, 1443 }, route = "dans les Serres-Rocheuses" },
    { quest = 79975, objet = "figurine sculptée", lieu = "corniche du barrage, nord du Loch Modan",
        points = { { 1432, 49.44, 12.92 } }, pres = { 1426, 1455, 1437 }, route = "par Forgefer, puis le barrage" },
    { quest = 79976, objet = "sacoche de messager", lieu = "en haut du mur de Thoradin",
        points = { { 1424, 87.36, 49.62 }, { 1417, 22.48, 24.14 } }, pres = { 1437 },
        route = "grimpe par la charrette et les rochers, entre Hautebrande et Arathi" },
    { objet = "sacoche roulée", lieu = "sous le lit, en haut du mur de Thoradin",
        points = { { 1424, 87.36, 49.62 }, { 1417, 22.48, 24.15 } }, pres = { 1437 },
        route = "en haut du mur, entre Hautebrande et Arathi" },
}

local CHAIN = {}
for _, halte in ipairs(HALTES) do CHAIN[#CHAIN + 1] = halte.quest end

-- La halte où aller maintenant et son rang, ou nil : chaîne finie, mauvaise faction, niveau trop bas.
function ns.DuvetHalte(who)
    who = who or ns.Me()
    if who.faction ~= "Alliance" or (who.level or 0) < ns.DUVET.niveau then return nil end
    -- La plus avancée d'abord : une quête prise ou rendue dit que celles d'avant sont passées.
    for index = #CHAIN, 1, -1 do
        if who.done(CHAIN[index]) then
            if index == #CHAIN then return nil end
            return HALTES[index + 1], index + 1
        end
        if who.inLog(CHAIN[index]) then return HALTES[index + 1], index + 1 end
    end
    return HALTES[1], 1
end

local function on(halte, map)
    for _, point in ipairs(halte.points) do if point[1] == map then return true end end
    return false
end

-- Le geste de la halte. « Faire » plutôt que « prendre » : il se range parmi les objectifs, au plus proche,
-- et la flèche passe au second point quand le premier est vide (ns.CircuitTick).
local function gestureOf(halte, rank)
    local points = {}
    for index, point in ipairs(halte.points) do
        points[index] = { map = point[1], x = point[2], y = point[3], action = "ramasser" }
    end
    return {
        kind = "faire", duvet = true, why = ns.T("duvet_why"), quest = halte.quest or CHAIN[#CHAIN], state = "duvet" .. rank,
        name = ns.T("duvet_title", rank, #HALTES), npc = halte.objet .. ", " .. halte.lieu, points = points,
    }
end

-- En passant : la halte est sur ta carte. Nil au niveau 60 (le sac ne sert qu'à l'XP), et quand tu en
-- reviens sans rien : un objet introuvable ne retient pas la flèche.
function ns.DuvetGesture(map, who)
    who = who or ns.Me()
    if not map or not ns.BonusOn() or (who.level or 0) >= ns.DUVET.max then return nil end
    local halte, rank = ns.DuvetHalte(who)
    if not halte or not on(halte, map) then return nil end
    local gesture = gestureOf(halte, rank)
    return not ns.CircuitDone(gesture) and gesture or nil
end

-- Exprès -------------------------------------------------------------------------------------------

function ns.DuvetGuided(who)
    who = who or ns.Me()
    local perso = who.current ~= false and ns.Store.PeekPerso(who.key)
    return perso ~= nil and perso ~= false and perso.duvet == true and ns.DuvetHalte(who) ~= nil
end

function ns.SetDuvet(value)
    ns.Store.Perso().duvet = value and true or nil
    ns.Fire("STATE_CHANGED")
end

-- Le « hub » du détour : une seule halte, avec son trajet quand tu n'es pas sur sa carte. Une quête
-- chronométrée en cours passe avant : nil, la route reprend la main.
function ns.DuvetHub(who)
    if not ns.DuvetGuided(who) or next(ns.QuestTimers() or {}) then return nil end
    local halte, rank = ns.DuvetHalte(who)
    local gesture = gestureOf(halte, rank)
    local maps, first = {}, gesture.points[1]
    for index, point in ipairs(gesture.points) do maps[index] = point.map end
    local title = ns.T("duvet_label")
    return {
        detour = true,
        phase = { id = "duvet", title = title, maps = maps, voyage = {
            { type = "marche", vers = first.map, texte = "À pied : " .. (ns.MapName(first.map) or halte.lieu), note = halte.route },
        } },
        step = { id = "duvet", label = title, ou = { { map = first.map, x = first.x, y = first.y } } },
        maps = maps, prefer = first.map, gestures = { gesture }, current = {}, done = rank - 1, needed = #HALTES,
    }
end

-- Proposer le détour --------------------------------------------------------------------------------

local proposed = {}
function ns.DuvetProposal(map, who)
    who = who or ns.Me()
    if not map or not ns.BonusOn() or (who.level or 0) >= ns.DUVET.max or who.profil == "mule" or ns.DuvetGuided(who) then return nil end
    local halte, rank = ns.DuvetHalte(who)
    if not halte then return nil end
    local near = on(halte, map) and not ns.GuideOn(who)
    for _, other in ipairs(halte.pres) do near = near or other == map end
    if not near then return nil end
    return ns.T("duvet_propose", rank, #HALTES, halte.lieu), rank
end

ns.On("ZONE_CHANGED_NEW_AREA", function()
    C_Timer.After(3, function()
        if not ns.Store.DB() or ns.Store.IsQuiet() then return end
        ns.Safe("sac de couchage", function()
            local text, rank = ns.DuvetProposal(ns.CurrentMap())
            -- Flèche allumée : la ligne du cadre le propose déjà, sans message (ns.DetourOffer).
            if not text or proposed[rank] or ns.GuideOn() and ns.DetoursOn() then return end
            proposed[rank] = true
            print(CHAT .. text)
        end)
    end)
end)
