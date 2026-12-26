-- Les détours et leur raison. Tout tient sur la ligne du bas du cadre : en détour, elle dit pourquoi ;
-- sinon elle peut en proposer un (sac de couchage, récompense meilleure que ton équipement) ou signaler un
-- équipement faible en ville. Rien ne part sans un clic, et ce qui est écarté ne revient pas.

local _, ns = ...

-- gain : part de mieux qu'il faut face à l'objet porté ; loin : distance (m) au-delà de laquelle on ne
-- propose pas ; bientot : zones suivantes de la route où tu passeras de toute façon ; relire : secondes ;
-- retard : niveaux d'objet sous ton niveau à partir desquels une pièce est faible.
ns.DETOUR = { gain = 0.15, loin = 5000, bientot = 2, relire = 5, retard = 8 }

local function contains(list, value)
    for _, item in ipairs(list or {}) do if item == value then return true end end
    return false
end

local function peek(who) return who.current ~= false and ns.Store.PeekPerso(who.key) or nil end

function ns.DetoursOn() return ns.Store.UI().detours ~= false end

local function dismissed(who, key)
    local perso = peek(who)
    return perso ~= nil and perso.ecartes ~= nil and perso.ecartes[key] == true
end

-- Récompenses ---------------------------------------------------------------------------------------

local WAND_USERS = { PRIEST = true, MAGE = true, WARLOCK = true }
local WAND_SLOT = 18

local function itemLevel(link)
    local detailed = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    local level = detailed and link and detailed(link)
    if type(level) == "number" and level > 0 then return level end
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not info or not link then return nil end
    level = select(4, info(link))
    return type(level) == "number" and level or nil
end

local function itemName(link)
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    return info and (info(link)) or nil
end

-- Ce qu'un objet t'apporte : { name, instead } s'il est nettement meilleur que le tien, sinon nil.
-- Une baguette se juge au niveau d'objet : les poids de caractéristiques ignorent ses dégâts.
local function upgrade(itemID, who)
    local link = "item:" .. itemID
    local name = itemName(link)
    if not name then return nil end -- pas encore reçu du serveur : on relira
    local instant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    local equipLoc = instant and select(4, instant(link))
    if WAND_USERS[who.class] and equipLoc == "INVTYPE_RANGEDRIGHT" then
        local mine, level = ns.Equipped()[WAND_SLOT], itemLevel(link)
        local current = mine and itemLevel(mine.link) or nil
        if not level or mine and (not current or level < current * (1 + ns.DETOUR.gain)) then return nil end
        return { name = name, instead = mine and mine.name, score = level }
    end
    local eval = ns.EvaluateItemLink(link, who)
    if not eval or eval.equipped then return nil end
    local current = eval.equippedScore
    if current and eval.delta < math.max(1, current * ns.DETOUR.gain) then return nil end
    return { name = name, instead = current and eval.equippedName or nil, score = eval.delta }
end

-- La meilleure récompense d'une quête du journal pour toi, ou nil. Lue au jeu, par l'id de la quête.
function ns.QuestUpgrade(questID, who)
    who = who or ns.Me()
    local best
    for _, source in ipairs({ { GetNumQuestLogChoices, GetQuestLogChoiceInfo }, { GetNumQuestLogRewards, GetQuestLogRewardInfo } }) do
        local count, read = source[1], source[2]
        for index = 1, count and read and count(questID) or 0 do
            local _, _, _, _, usable, itemID = read(index, questID)
            local found = itemID and usable ~= false and upgrade(itemID, who)
            if found and (not best or found.score > best.score) then best = found end
        end
    end
    return best
end

-- Équipement faible ---------------------------------------------------------------------------------

-- Dans l'ordre d'importance. Les bijoux, le cou, la tête et les épaules sont vides longtemps : normal.
local SLOTS = { { 16, "arme" }, { 5, "torse" }, { 7, "jambes" }, { 8, "pieds" }, { 10, "mains" }, { 6, "taille" },
    { 9, "poignets" }, { 15, "dos" } }

-- Marchands de baguettes d'après Questie, et niveau d'objet de la meilleure vendue à chaque niveau.
local WAND_SELLERS = { Alliance = { [1453] = 1312, [1455] = 5133 }, Horde = { [1458] = 5754, [1454] = 5816 } }
local WAND_STOCK = { { 30, 35 }, { 29, 34 }, { 20, 25 }, { 16, 21 }, { 15, 20 } }

-- Les pièces en retard sur ton niveau : { { slot, level = niveau d'objet ou nil si vide } }.
function ns.WeakGear(who)
    who = who or ns.Me()
    local weak, mine = {}, ns.Equipped()
    local floor = (who.level or 1) - ns.DETOUR.retard
    if floor <= 0 then return weak end
    local function look(slot, label)
        local item = mine[slot]
        local level = item and itemLevel(item.link)
        if not item or level and level < floor then table.insert(weak, { slot = label, level = level }) end
    end
    if WAND_USERS[who.class] then look(WAND_SLOT, "baguette") end
    for _, slot in ipairs(SLOTS) do look(slot[1], slot[2]) end
    return weak
end

-- Le marchand de baguettes de cette ville, s'il vend mieux que la tienne : { map, x, y, npc } ou nil.
local function wandSeller(who, map, current)
    local npc = (WAND_SELLERS[who.faction] or {})[map]
    if not npc then return nil end
    for _, stock in ipairs(WAND_STOCK) do
        if (who.level or 0) >= stock[1] then
            if stock[2] <= (current or 0) then return nil end
            local spot, name = ns.GuideEngine.npcSpot(npc, map)
            return spot and { map = spot.map, x = spot.x, y = spot.y, npc = name } or nil
        end
    end
end

local function gearNotice(who, map)
    if not (IsResting and IsResting()) or (who.level or 0) >= 60 then return nil end
    local key = "equipement" .. (who.level or 0)
    if dismissed(who, key) then return nil end
    local weak = ns.WeakGear(who)
    if #weak == 0 then return nil end
    local first, details = weak[1], {}
    for _, piece in ipairs(weak) do
        details[#details + 1] = ns.T("slot_" .. piece.slot) .. " : "
            .. (piece.level and ns.T("detour_ilvl", piece.level) or ns.T("tip_empty_slot"))
    end
    local seller = first.slot == "baguette" and wandSeller(who, map, first.level) or nil
    if seller then details[#details + 1] = ns.T("detour_marchand", seller.npc or "?") end
    local names = ns.T("slot_" .. first.slot) .. (#weak > 1 and (" +" .. (#weak - 1)) or "")
    return { kind = "equipement", key = key, text = ns.T("detour_faible", names), details = details, place = seller }
end

-- Le détour accepté -----------------------------------------------------------------------------------

local function readyEntry(questID)
    for _, entry in ipairs(ns.Safe("journal", ns.QuestLog, {}) or {}) do
        if entry.id == questID and ns.QuestReady(entry) then return entry end
    end
end

-- La quête du détour en cours, ou nil. Rendue ou abandonnée : la route reprend seule.
function ns.GearDetour(who)
    who = who or ns.Me()
    local perso = peek(who)
    local detour = perso and perso.detour
    return detour and who.inLog(detour.quest) and detour or nil
end

function ns.OnDetour(who)
    who = who or ns.Me()
    return ns.DuvetGuided(who) or ns.GearDetour(who) ~= nil
end

function ns.DetourHub(who)
    local detour = ns.GearDetour(who)
    if not detour or next(ns.QuestTimers() or {}) then return nil end
    local entry = readyEntry(detour.quest)
    local spot, npc = nil, nil
    if entry then spot, npc = ns.GuideEngine.npcSpot(entry.finisherId, ns.CurrentMap()) end
    if not spot then return nil end
    local place = ns.MapName(spot.map) or "?"
    local gesture = { kind = "rendre", quest = entry.id, name = entry.title, npc = npc or entry.finisher,
        map = spot.map, x = spot.x, y = spot.y, why = detour.why }
    return {
        detour = true,
        phase = { id = "detour", title = place, maps = { spot.map }, voyage = {
            { type = "marche", vers = spot.map, texte = ns.T("detour_trajet", place) },
        } },
        step = { id = "detour", label = place, ou = { { map = spot.map, x = spot.x, y = spot.y, nom = npc } } },
        maps = { spot.map }, prefer = spot.map, gestures = { gesture }, current = {}, done = 0, needed = 1,
    }
end

-- Proposer --------------------------------------------------------------------------------------------

-- La route passe bientôt par cette carte : la quête s'y rendra sans détour.
local function soonOnRoute(who, map)
    local current = ns.GuideTarget(who)
    local left
    for _, phase in ipairs(current and ns.plan.rapide or {}) do
        if phase == current then left = ns.DETOUR.bientot + 1 end
        if left then
            if contains(phase.maps, map) then return true end
            left = left - 1
            if left <= 0 then return false end
        end
    end
    return false
end

local function gearOffer(who, here)
    local pos, best = ns.PlayerSpot(), nil
    for _, entry in ipairs(ns.Safe("journal", ns.QuestLog, {}) or {}) do
        local key = "quete" .. entry.id
        if entry.finisherId and not dismissed(who, key) and ns.QuestReady(entry) then
            local spot, npc = ns.GuideEngine.npcSpot(entry.finisherId, here)
            if spot and spot.map ~= here and ns.Continent(spot.map) == ns.Continent(here) and not soonOnRoute(who, spot.map) then
                local gap = pos and ns.WorldGap(pos, spot.map, spot.x, spot.y)
                local item = (gap or 0) <= ns.DETOUR.loin and (not best or (gap or math.huge) < best.gap)
                    and ns.QuestUpgrade(entry.id, who)
                if item then
                    best = { gap = gap or math.huge, key = key, quest = entry, item = item, npc = npc, map = spot.map }
                end
            end
        end
    end
    if not best then return nil end
    local place = ns.MapName(best.map) or "?"
    local why = best.item.instead and ns.T("detour_mieux", best.item.name, best.item.instead)
        or ns.T("detour_vide", best.item.name)
    local details = { why, ns.T("detour_rendre", best.quest.title or "?", best.npc or "?", place) }
    if best.gap < math.huge then details[3] = ns.T("detour_loin", ns.GuideEngine.distanceText(best.gap)) end
    return { kind = "quete", key = best.key, quest = best.quest.id, why = why, details = details,
        text = ns.T("detour_propose", best.item.name, place) }
end

local function duvetOffer(who, here)
    local text, rank = ns.DuvetProposal(here, who)
    local key = "duvet" .. (rank or 0)
    if not text or dismissed(who, key) then return nil end
    local halte = ns.DuvetHalte(who)
    return { kind = "duvet", key = key, text = ns.T("detour_propose", ns.T("duvet_label"), ns.MapName(halte.points[1][1]) or halte.lieu),
        details = { ns.T("duvet_why"), halte.lieu .. " ; " .. halte.route } }
end

local offer, readAt
local function forget() offer, readAt = nil, nil end

-- La proposition du moment, ou nil : jamais en combat, en détour ou pendant un chrono. Relue toutes les
-- quelques secondes : le cadre la demande à chaque passage.
function ns.DetourOffer(who)
    who = who or ns.Me()
    if not ns.DetoursOn() or who.current == false or InCombatLockdown and InCombatLockdown() then return nil end
    if ns.OnDetour(who) or next(ns.QuestTimers() or {}) then return nil end
    local now = GetTime()
    if not readAt or now - readAt >= ns.DETOUR.relire then
        local here = ns.CurrentMap()
        readAt = now
        offer = here and (gearOffer(who, here) or duvetOffer(who, here) or gearNotice(who, here)) or nil
    end
    return offer
end

function ns.AcceptDetour(chosen)
    if chosen.kind == "duvet" then return ns.SetDuvet(true) end
    if chosen.kind == "equipement" then
        if chosen.place then ns.ShowOnMap(chosen.place, chosen.place.npc) end
        return
    end
    ns.Store.Perso().detour = { quest = chosen.quest, why = chosen.why }
    ns.Fire("STATE_CHANGED")
end

function ns.DismissDetour(chosen)
    local perso = ns.Store.Perso()
    perso.ecartes = perso.ecartes or {}
    perso.ecartes[chosen.key] = true
    ns.Fire("STATE_CHANGED")
end

-- Fin du détour en cours, à ta demande : la route reprend, et il n'est pas reproposé aussitôt.
function ns.StopDetour()
    local perso = ns.Store.Perso()
    local key = perso.detour and ("quete" .. perso.detour.quest)
    if ns.DuvetGuided() then key = "duvet" .. select(2, ns.DuvetHalte()) end
    perso.detour, perso.duvet = nil, nil
    if key then ns.DismissDetour({ key = key }) end
end

-- /chill detour : coupe ou remet les propositions. Remises, celles écartées reviennent.
function ns.SetDetours(on)
    ns.Store.UI().detours = on and true or false
    if on then ns.Store.Perso().ecartes = nil end
    ns.Fire("STATE_CHANGED")
end

ns.Listen("STATE_CHANGED", forget)
ns.On("ZONE_CHANGED_NEW_AREA", forget)
