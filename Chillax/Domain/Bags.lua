-- Sacs : ce que tes métiers mangent, ce qui part à la vente.

local _, ns = ...

-- Le plan est écrit à la main (« Oeil de tigre », « Epée »), le jeu dit « Œil », « Épée ».
-- On compare donc des noms sans accents, sans majuscules et avec l'apostrophe droite.
local PLAIN = {
    ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["À"] = "a", ["Â"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e",
    ["î"] = "i", ["ï"] = "i", ["Î"] = "i", ["ô"] = "o", ["ö"] = "o", ["Ô"] = "o",
    ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["Ç"] = "c",
    ["œ"] = "oe", ["Œ"] = "oe", ["’"] = "'",
}

function ns.Normalize(name)
    if type(name) ~= "string" then return "" end
    local plain = name:gsub("[\192-\247][\128-\191]*", PLAIN)
    return (plain:lower():gsub("%s+", " "):gsub("^ ", ""):gsub(" $", ""))
end

-- Conversion brut -> produit par Item ID (indépendant de la langue du client : frFR, enUS, etc.).
local RAW_BY_ID = {
    -- Minerais -> barres (1 pour 1)
    [2770] = { into = 2840, ratio = 1, kind = "minerai" },   -- Copper Ore -> Copper Bar
    [2771] = { into = 3576, ratio = 1, kind = "minerai" },   -- Tin Ore -> Tin Bar
    [2775] = { into = 2842, ratio = 1, kind = "minerai" },   -- Silver Ore -> Silver Bar
    [2772] = { into = 3575, ratio = 1, kind = "minerai" },   -- Iron Ore -> Iron Bar
    [2776] = { into = 3577, ratio = 1, kind = "minerai" },   -- Gold Ore -> Gold Bar
    [3858] = { into = 3860, ratio = 1, kind = "minerai" },   -- Mithril Ore -> Mithril Bar
    [7911] = { into = 6037, ratio = 1, kind = "minerai" },   -- Truesilver Ore -> Truesilver Bar
    [10620] = { into = 12359, ratio = 1, kind = "minerai" }, -- Thorium Ore -> Thorium Bar
    -- Étoffes -> rouleaux
    [2589] = { into = 2996, ratio = 2, kind = "tissu" },     -- Linen Cloth -> Bolt of Linen Cloth
    [2592] = { into = 2997, ratio = 3, kind = "tissu" },     -- Wool Cloth -> Bolt of Wool Cloth
    [4306] = { into = 4305, ratio = 4, kind = "tissu" },     -- Silk Cloth -> Bolt of Silk Cloth
    [4338] = { into = 4339, ratio = 5, kind = "tissu" },     -- Mageweave Cloth -> Bolt of Mageweave
    [14047] = { into = 14048, ratio = 5, kind = "tissu" },   -- Runecloth -> Bolt of Runecloth
}
ns.RAW_BY_ID = RAW_BY_ID

-- Repli par nom normalisé (uniquement quand un objet ou une recette n'a pas encore d'itemID).
local BOLTS = {
    ["etoffe de lin"] = { "rouleau d'etoffe en lin", 2 },
    ["etoffe de laine"] = { "rouleau d'etoffe de laine", 3 },
    ["etoffe de soie"] = { "rouleau d'etoffe de soie", 4 },
    ["etoffe de tisse-mage"] = { "rouleau de tisse-mage", 5 },
    ["etoffe runique"] = { "rouleau d'etoffe runique", 5 },
}

local function madeInto(key)
    local metal = key:match("^minerai (d.*)$")
    if metal then return "barre " .. metal, 1, "minerai" end
    local bolt = BOLTS[key]
    if bolt then return bolt[1], bolt[2], "tissu" end
end

local function rawTarget(entry)
    local byId = entry and entry.id and RAW_BY_ID[entry.id]
    if byId then return byId.into, byId.ratio, byId.kind, true end
    local into, ratio, kind = madeInto(entry and entry.key or "")
    return into, ratio, kind, false
end

function ns.ProductFromRaw(entry)
    return rawTarget(entry)
end

local function bagSlots(bag)
    if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

local function bagItem(bag, slot)
    if C_Container and C_Container.GetContainerItemInfo then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        return info and info.itemID and {
            id = info.itemID, count = info.stackCount or 1, link = info.hyperlink, quality = info.quality, bound = info.isBound,
        }
    end
    if not GetContainerItemInfo then return nil end
    local _, count, _, quality, _, _, link, _, _, id = GetContainerItemInfo(bag, slot)
    return id and { id = id, count = count or 1, link = link, quality = quality }
end

local function itemInfo(id)
    local get = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if not get then return nil end
    local name, _, quality, itemLevel, _, _, _, _, _, texture, sellPrice, classID, subClassID, bindType = get(id)
    return name, quality, texture, sellPrice, classID, subClassID, bindType, itemLevel
end

-- Contenu des sacs regroupé par objet. Mis en cache jusqu'au prochain BAG_UPDATE.
local bagCache

function ns.Bags()
    if bagCache then return bagCache end
    local byId, items, used, total, partial = {}, {}, 0, 0, false
    for bag = 0, (NUM_BAG_SLOTS or 4) do
        local slots = bagSlots(bag)
        total = total + slots
        for slot = 1, slots do
            local item = bagItem(bag, slot)
            if item then
                used = used + 1
                local entry = byId[item.id]
                if not entry then
                    local name, quality, texture, sellPrice, classID, subClassID, bindType, itemLevel = itemInfo(item.id)
                    if not name then partial = true end
                    entry = {
                        id = item.id, count = 0, link = item.link, texture = texture,
                        name = name or (item.link and item.link:match("%[(.-)%]")) or ("objet " .. item.id),
                        quality = item.quality or quality, sellPrice = sellPrice or 0,
                        classID = classID, subClassID = subClassID, bound = item.bound or bindType == 1,
                        itemLevel = itemLevel,
                    }
                    entry.key = ns.Normalize(entry.name)
                    byId[item.id] = entry
                    table.insert(items, entry)
                end
                entry.count = entry.count + item.count
            end
        end
    end
    bagCache = { items = items, used = used, total = total, partial = partial }
    return bagCache
end

-- Métiers secondaires (tous les autres objectifs `skill` du plan sont des métiers principaux).
local SECONDARY_SKILLS = {
    ["cuisine"] = true, ["cooking"] = true,
    ["secourisme"] = true, ["first aid"] = true,
    ["peche"] = true, ["fishing"] = true,
}

function ns.IsPrimaryProfession(skillName)
    if not skillName then return false end
    return not SECONDARY_SKILLS[ns.Normalize(skillName)]
end

-- Mémoire de banque : mémorisée à l'ouverture de la banque (ChillaxDB.perso[key].bank).
local BANK_CONTAINER = _G.BANK_CONTAINER or -1
local bankOpen = false

local function scanBank()
    if not (ns.Store and ns.Store.DB and ns.Store.DB()) then return end
    local counts = {}
    local bags = { BANK_CONTAINER }
    local firstBag = (NUM_BAG_SLOTS or 4) + 1
    local numBank = NUM_BANKBAGSLOTS or 7
    for bag = firstBag, firstBag + numBank - 1 do
        table.insert(bags, bag)
    end
    for _, bag in ipairs(bags) do
        local slots = bagSlots(bag)
        for slot = 1, slots do
            local item = bagItem(bag, slot)
            if item and item.id then
                counts[item.id] = (counts[item.id] or 0) + (item.count or 1)
            end
        end
    end
    local perso = ns.Store.Perso()
    perso.bank = counts
    ns.Fire("BANK_CHANGED")
end

function ns.BankItems()
    local perso = ns.Store and ns.Store.DB and ns.Store.DB() and ns.Store.PeekPerso and ns.Store.PeekPerso()
    return (perso and perso.bank) or {}
end

function ns.BankCount(itemId)
    if type(itemId) ~= "number" then return 0 end
    return ns.BankItems()[itemId] or 0
end

-- Combien d'exemplaires d'un objet du plan dans tes sacs, plus ceux que tes minerais ou ton tissu donneront
-- (en exemplaires de l'objet) et la nature de ce brut : "minerai" ou "tissu".
-- Supporte la recherche par itemID (indépendante de la langue) et conserve le repli par nom normalisé.
function ns.BagCount(nameOrId, itemId)
    local targetId = type(nameOrId) == "number" and nameOrId or itemId
    local key = type(nameOrId) == "string" and ns.Normalize(nameOrId) or nil
    local have, raw, kind = 0, 0, nil
    for _, entry in ipairs(ns.Bags().items) do
        local matched = (targetId and entry.id == targetId) or (key and entry.key == key)
        if matched then
            have = have + entry.count
        else
            local rawInfo = entry.id and RAW_BY_ID[entry.id]
            if targetId and rawInfo and rawInfo.into == targetId then
                raw = raw + math.floor(entry.count / rawInfo.ratio)
                kind = rawInfo.kind
            elseif key then
                local into, ratio, rawKind = madeInto(entry.key)
                if into == key then
                    raw = raw + math.floor(entry.count / ratio)
                    kind = rawKind
                end
            end
        end
    end
    return have, raw, kind
end

-- Ce que tes métiers vont encore manger : compos des étapes restantes, métiers appris seulement
-- (sans Couture ni Secourisme, le tissu n'est réclamé par personne : il part à la vente). Une recette
-- `stock` (les rouleaux cousus d'avance) ne compte pas : les étapes suivantes réclament déjà ces rouleaux.
function ns.Needs()
    local needs = {}
    for _, objectif in ipairs(ns.plan.objectifs or {}) do
        if objectif.skill and ns.Skill(objectif.skill) then
            for _, item in ipairs(ns.RouteState(objectif)) do
                local recette = item.palier.recette
                if recette and not recette.stock and not item.status.done then
                    for _, compo in ipairs(recette.compos or {}) do
                        local key = ns.Normalize(compo.nom)
                        needs[key] = (needs[key] or 0) + (compo.qte or 1) * (recette.fois or 1)
                    end
                end
            end
        end
    end
    return needs
end

function ns.NeedsById()
    local needs = {}
    for _, objectif in ipairs(ns.plan.objectifs or {}) do
        if objectif.skill and ns.Skill(objectif.skill) then
            for _, item in ipairs(ns.RouteState(objectif)) do
                local recette = item.palier.recette
                if recette and not recette.stock and not item.status.done then
                    for _, compo in ipairs(recette.compos or {}) do
                        if type(compo.id) == "number" then
                            needs[compo.id] = (needs[compo.id] or 0) + (compo.qte or 1) * (recette.fois or 1)
                        end
                    end
                end
            end
        end
    end
    return needs
end

-- Index détaillé des besoins de métiers par itemID : sépare métiers principaux vs secondaires
-- et étape en cours (`focus`) vs étapes futures.
local function readNeedIndex()
    local byId = {}
    for _, objectif in ipairs(ns.plan.objectifs or {}) do
        if objectif.skill and ns.Skill(objectif.skill) then
            local primary = ns.IsPrimaryProfession(objectif.skill)
            for _, item in ipairs(ns.RouteState(objectif)) do
                local recette = item.palier.recette
                if recette and not recette.stock and not item.status.done then
                    local isFocus = item.status.focus == true
                    local stepLabel = item.palier.label or recette.nom or objectif.skill
                    local stepId = item.palier.id
                    for _, compo in ipairs(recette.compos or {}) do
                        if type(compo.id) == "number" then
                            local qte = (compo.qte or 1) * (recette.fois or 1)
                            local slot = byId[compo.id]
                            if not slot then
                                slot = { total = 0, now = 0, primaryTotal = 0, primaryNow = 0, bySkill = {} }
                                byId[compo.id] = slot
                            end
                            slot.total = slot.total + qte
                            if isFocus then slot.now = slot.now + qte end
                            if primary then
                                slot.primaryTotal = slot.primaryTotal + qte
                                if isFocus then slot.primaryNow = slot.primaryNow + qte end
                            end
                            local per = slot.bySkill[objectif.skill]
                            if not per then
                                per = { skill = objectif.skill, primary = primary, total = 0, now = 0, stepLabel = stepLabel, stepId = stepId, compoName = compo.nom }
                                slot.bySkill[objectif.skill] = per
                            end
                            per.total = per.total + qte
                            if isFocus then
                                per.now = per.now + qte
                                per.focusLabel = stepLabel
                                per.focusId = stepId
                            end
                        end
                    end
                end
            end
        end
    end
    return byId
end

-- Relire la route des métiers coûte cher (chaque étape relit toutes les lignes de métier) et chaque case de
-- sac la demande : on la garde jusqu'à ce qu'un métier, le niveau, l'or ou une case cochée change.
-- NEED_MAX_AGE rattrape un changement que le jeu n'aurait pas signalé.
local NEED_MAX_AGE = 5
local needIndex, needPlan, needAt

function ns.ClearNeedIndex()
    needIndex = nil
end

local function buildNeedIndex()
    local now = GetTime and GetTime() or 0
    if not needIndex or needPlan ~= ns.plan.objectifs or now - needAt > NEED_MAX_AGE or now < needAt then
        needIndex, needPlan, needAt = readNeedIndex(), ns.plan.objectifs, now
    end
    return needIndex
end

ns.Listen("STATE_CHANGED", ns.ClearNeedIndex)
for _, event in ipairs({ "SKILL_LINES_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_MONEY", "PLAYER_ENTERING_WORLD" }) do
    ns.On(event, ns.ClearNeedIndex)
end

-- Calcule la quantité possédée d'un produit (sacs + banque + conversion des bruts en sacs/banque).
local function ownedProduct(productId)
    local haveBag, haveBank, rawBag, rawBank, rawKind = 0, 0, 0, 0, nil
    for _, entry in ipairs(ns.Bags().items) do
        if entry.id == productId then
            haveBag = haveBag + entry.count
        else
            local rawInfo = entry.id and RAW_BY_ID[entry.id]
            if rawInfo and rawInfo.into == productId then
                rawBag = rawBag + math.floor(entry.count / rawInfo.ratio)
                rawKind = rawInfo.kind
            end
        end
    end
    local bank = ns.BankItems()
    for id, count in pairs(bank) do
        if id == productId then
            haveBank = haveBank + count
        else
            local rawInfo = RAW_BY_ID[id]
            if rawInfo and rawInfo.into == productId then
                rawBank = rawBank + math.floor(count / rawInfo.ratio)
                rawKind = rawKind or rawInfo.kind
            end
        end
    end
    return haveBag, haveBank, rawBag, rawBank, rawKind
end

-- Analyse l'utilité d'un objet (itemID ou entrée de sac) pour les métiers appris.
-- Renvoie nil si l'objet n'est réclamé par aucun métier, sinon une table :
-- { state = "now"|"ready"|"later"|"surplus", productId, isRaw, ratio, rawKind,
--   primary, needNow, needTotal, haveBag, haveBank, rawBag, rawBank, totalHave,
--   entries = { { skill, primary, now, total, focusLabel, stepLabel, focusId, stepId, compoName } } }
function ns.ProfessionNeed(itemIdOrEntry)
    local itemId = type(itemIdOrEntry) == "table" and itemIdOrEntry.id or itemIdOrEntry
    if type(itemId) ~= "number" then return nil end
    local index = buildNeedIndex()
    local productId, isRaw, ratio, rawKind = itemId, false, 1, nil
    local rawInfo = RAW_BY_ID[itemId]
    local slot = index[itemId]
    if not slot and rawInfo and index[rawInfo.into] then
        slot = index[rawInfo.into]
        productId, isRaw, ratio, rawKind = rawInfo.into, true, rawInfo.ratio, rawInfo.kind
    end
    if not slot then return nil end

    local haveBag, haveBank, rawBag, rawBank, ownedRawKind = ownedProduct(productId)
    local totalHave = haveBag + haveBank + rawBag + rawBank
    local entries = {}
    for _, per in pairs(slot.bySkill) do
        table.insert(entries, per)
    end
    table.sort(entries, function(a, b)
        if a.primary ~= b.primary then return a.primary end
        if (a.now > 0) ~= (b.now > 0) then return a.now > 0 end
        return a.skill < b.skill
    end)
    local main = entries[1]
    local primary = slot.primaryTotal > 0
    local needNow = primary and slot.primaryNow or slot.now
    local needTotal = primary and slot.primaryTotal or slot.total
    local state
    if totalHave >= needTotal then
        state = "surplus"
    elseif needNow > 0 then
        state = totalHave >= needNow and "ready" or "now"
    else
        state = "later"
    end
    return {
        state = state,
        itemId = itemId,
        productId = productId,
        isRaw = isRaw,
        ratio = ratio,
        rawKind = rawKind or ownedRawKind,
        primary = primary,
        main = main,
        needNow = needNow,
        needTotal = needTotal,
        haveBag = haveBag,
        haveBank = haveBank,
        rawBag = rawBag,
        rawBank = rawBank,
        totalHave = totalHave,
        entries = entries,
    }
end

-- Alerte discrète « prêt à crafter » quand un métier principal vient d'avoir tous les compos
-- d'un composant de son étape `focus` (une fois par étape + composant tant que ça ne redescend pas).
local announcedReady = {}
function ns.CheckProfessionReady()
    if not (ns.Store and ns.Store.DB and ns.Store.DB()) then return {} end
    local ui = ns.Store.UI and ns.Store.UI() or {}
    local quiet = ns.Store.IsQuiet and ns.Store.IsQuiet() or false
    local index = buildNeedIndex()
    local messages = {}
    for productId, slot in pairs(index) do
        if slot.primaryNow > 0 then
            local haveBag, haveBank, rawBag, rawBank = ownedProduct(productId)
            local totalHave = haveBag + haveBank + rawBag + rawBank
            for _, per in pairs(slot.bySkill) do
                if per.primary and per.now > 0 and per.focusId then
                    local key = per.skill .. ":" .. per.focusId .. ":" .. productId
                    if totalHave >= per.now then
                        if not announcedReady[key] then
                            announcedReady[key] = true
                            local name = per.compoName or ("objet " .. productId)
                            local msg = string.format("%s — assez de %s (%d/%d) pour « %s ».",
                                per.skill, name, math.min(totalHave, per.now), per.now, per.focusLabel or per.stepLabel)
                            table.insert(messages, msg)
                            if ui.reminders ~= false and not quiet then
                                print("|cffe2b657Chillax|r : " .. msg)
                            end
                        end
                    else
                        announcedReady[key] = nil
                    end
                end
            end
        end
    end
    return messages
end

function ns.ResetProfessionReadyAlerts()
    announcedReady = {}
end

local GEMS = { "malachite", "oeil de tigre", "agate", "gemme d'ombre", "jade", "citrine", "pierre de lune",
    "aigue-marine", "rubis", "saphir", "diamant", "emeraude", "opale", "topaze", "perle" }
local ALCHEMY_FISH = { "bouche-noire", "nagefeu" }

local function hasAny(key, words)
    for _, word in ipairs(words) do
        if key:find(word, 1, true) then return true end
    end
    return false
end

-- Un vert d'arme ou d'armure se désenchante tant que la route d'enchantement n'est pas finie, si ton rang
-- suffit pour son niveau d'objet (seuils de Classic : 1 jusqu'au niveau d'objet 20, puis 25 de plus tous
-- les 5 niveaux).
function ns.CanDisenchant(entry)
    if entry.quality ~= 2 or not (entry.classID == 2 or entry.classID == 4) then return false end
    local skill = ns.Skill("Enchantement")
    local rank = skill and skill.rank or 0
    if not skill or rank >= 300 then return false end
    local itemLevel = entry.itemLevel or 0
    local needed = itemLevel <= 20 and 1 or 25 * math.ceil((itemLevel - 20) / 5)
    return rank >= needed
end

-- Le destin d'un objet : "caisse", "garder" (tes métiers), "desenchanter", "hv" (hôtel des ventes),
-- "marchand", ou nil. `left` = besoin restant par nom, partagé entre l'objet et le brut qui le donne
-- (barres et minerais, rouleaux et étoffes) : ce qui dépasse part à la vente. Renvoie aussi, pour un brut,
-- combien il en faut par exemplaire de l'objet réclamé.
-- C'est ici que se règle la règle de la bourse : tes métiers mangent ce que tu ramasses, le reste paie.
function ns.ItemFate(entry, left, leftById)
    local key = entry.key
    if key:find("caisse", 1, true) or key:find("crate", 1, true) then return "caisse" end
    if entry.quality == 0 then return "marchand" end
    if leftById and entry.id and leftById[entry.id] then
        local keep = math.min(entry.count, leftById[entry.id])
        leftById[entry.id] = leftById[entry.id] - keep
        return "garder", keep, entry.id, 1, true
    end
    local rawInfo = entry.id and RAW_BY_ID[entry.id]
    if leftById and rawInfo and leftById[rawInfo.into] then
        local keep = math.min(entry.count, leftById[rawInfo.into] * rawInfo.ratio)
        leftById[rawInfo.into] = leftById[rawInfo.into] - math.ceil(keep / rawInfo.ratio)
        return "garder", keep, rawInfo.into, rawInfo.ratio, true
    end
    if left[key] then
        local keep = math.min(entry.count, left[key])
        left[key] = left[key] - keep
        return "garder", keep, key, 1
    end
    local into, ratio = madeInto(key)
    if into and left[into] then
        local keep = math.min(entry.count, left[into] * ratio)
        left[into] = left[into] - math.ceil(keep / ratio)
        return "garder", keep, into, ratio
    end
    local gem = (entry.classID == nil or entry.classID == 7 or entry.classID == 3) and hasAny(key, GEMS)
    if gem then return "hv" end
    if entry.classID == 7 and entry.subClassID == 7 then                  -- métal et pierre : la forge
        return ns.Skill("Forge") and "garder" or "hv"
    end
    if entry.classID == 7 and entry.subClassID == 5 then return "hv" end -- tissu
    if hasAny(key, ALCHEMY_FISH) then return "hv" end
    if ns.CanDisenchant(entry) then return "desenchanter" end
    if (entry.classID == 2 or entry.classID == 4) and (entry.quality or 0) >= 2 then
        return entry.bound and "marchand" or "hv"
    end
    return nil
end

-- Prix unitaire en cuivre : Auctionator s'il a vu l'objet, sinon le prix du marchand.
function ns.ItemPrice(entry, where)
    if where == "hv" then
        local api = _G.Auctionator and Auctionator.API and Auctionator.API.v1
        if api and api.GetAuctionPriceByItemID then
            local ok, price = pcall(api.GetAuctionPriceByItemID, "Chillax", entry.id)
            if ok and type(price) == "number" and price > 0 then return price, true end
        end
    end
    return entry.sellPrice or 0, false
end

-- Le sac trié : groupes de lignes { entry, count, unit, value, known, need }, valeurs totales.
function ns.SortBags()
    local bags = ns.Bags()
    local needs = ns.Needs()
    local needsById = ns.NeedsById()
    local left, leftById = {}, {}
    for key, quantity in pairs(needs) do left[key] = quantity end
    for id, quantity in pairs(needsById) do leftById[id] = quantity end
    -- Barres avant minerais : ce qui est déjà fondu se garde en premier, le minerai en trop se vend.
    local ordered = {}
    for _, entry in ipairs(bags.items) do table.insert(ordered, entry) end
    table.sort(ordered, function(a, b)
        local rawA = (a.id and RAW_BY_ID[a.id] ~= nil) or madeInto(a.key) ~= nil
        local rawB = (b.id and RAW_BY_ID[b.id] ~= nil) or madeInto(b.key) ~= nil
        if rawA ~= rawB then return rawB end
        return a.key < b.key
    end)
    local groups = { caisse = {}, garder = {}, desenchanter = {}, hv = {}, marchand = {} }
    local totals = { hv = 0, marchand = 0, unknown = 0 }
    local function add(group, entry, count, need, surplus)
        if count <= 0 then return end
        local unit, known = ns.ItemPrice(entry, group)
        local row = { entry = entry, count = count, unit = unit, value = unit * count, known = known, need = need, surplus = surplus }
        table.insert(groups[group], row)
        if totals[group] then totals[group] = totals[group] + row.value end
        if group == "hv" and not known then totals.unknown = totals.unknown + 1 end
    end
    for _, entry in ipairs(ordered) do
        local fate, keep, needKey, ratio, byId = ns.ItemFate(entry, left, leftById)
        if fate == "garder" and keep then
            local tableRef = byId and needsById or needs
            local need = tableRef[needKey] and tableRef[needKey] * (ratio or 1)
            add("garder", entry, keep, need)
            add("hv", entry, entry.count - keep, need, true)
        elseif fate then
            add(fate, entry, entry.count)
        end
    end
    for _, list in pairs(groups) do
        table.sort(list, function(a, b)
            if a.value ~= b.value then return a.value > b.value end
            return a.entry.key < b.entry.key
        end)
    end
    return { groups = groups, totals = totals, used = bags.used, total = bags.total, partial = bags.partial }
end

-- BAG_UPDATE tombe en rafale (un par sac touché, plusieurs par objet vendu) : le cache se vide tout de suite,
-- mais banque, badges et alertes ne se refont qu'une fois par rafale.
local BAGS_DELAY = 0.2
local bagsQueued = false
local function queueBagsChanged()
    bagCache = nil
    if bagsQueued then return end
    bagsQueued = true
    C_Timer.After(BAGS_DELAY, function()
        bagsQueued = false
        if bankOpen then ns.Safe("banque", scanBank) end
        ns.Fire("BAGS_CHANGED")
    end)
end
ns.On("BAG_UPDATE", queueBagsChanged)
ns.On("BANKFRAME_OPENED", function()
    bankOpen = true
    ns.Safe("banque", scanBank)
end)
ns.On("BANKFRAME_CLOSED", function()
    bankOpen = false
end)
ns.On("PLAYERBANKSLOTS_CHANGED", function()
    if bankOpen then ns.Safe("banque", scanBank) end
end)
ns.Listen("BAGS_CHANGED", function()
    if ns.CheckProfessionReady then ns.Safe("alerte métier", ns.CheckProfessionReady) end
end)
-- Un nom d'objet pas encore en cache arrive plus tard : on relit les sacs à ce moment-là.
ns.On("GET_ITEM_INFO_RECEIVED", function()
    if bagCache and bagCache.partial then queueBagsChanged() end
end)
