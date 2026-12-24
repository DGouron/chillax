-- Bonus qui accélèrent la montée : repas, sac de couchage, repos et grands buffs (Onyxia…).
-- Lit les auras du joueur hors combat, dit quoi faire maintenant et note quand un grand buff tombe.

local _, ns = ...

local CHAT = "|cffe2b657Chillax|r : "
local MAX_LEVEL = 60
local SLEEPING_BAG = 211527

-- faim : portée (m) d'un monstre à tuer pour rappeler le repas ; sac : relance le sac sous ce reste (s) ;
-- neuf : un grand buff reçu depuis moins longtemps (s) vient de tomber ; vus : dates gardées ;
-- chasse : reste (s) sous lequel un grand buff ne change plus l'ordre des quêtes.
ns.BONUS = { faim = 120, sac = 600, neuf = 120, vus = 100, chasse = 120 }

-- Forever a ses propres sorts à côté de ceux de Classic. Un rang absent d'ici est reconnu par son nom.
local KINDS = {
    { id = "onyxia", world = true, spells = { 1304452, 22888, 355363 } },
    { id = "hurlevent", world = true, spells = { 1304678, 460939, 460940 } },
    { id = "chef", world = true, spells = { 1304594, 16609, 355366 } },
    { id = "zandalar", world = true, spells = { 24425, 355365 } },
    { id = "chantfleur", world = true, spells = { 1304690, 15366, 473477 } },
    { id = "sac", spells = { 429959 } },
    { id = "repas", spells = { 1243969, 1248406, 24870 } },
}

-- Sorts « Nutritious Food » et « Nutritious Drink » : l'objet qui les lance donne le repas à XP.
local MEALS = {}
for _, range in ipairs({ { 1248377, 1248384 }, { 1248386, 1248401 }, { 1248687, 1248687 }, { 1249500, 1249517 },
    { 1249522, 1249522 }, { 1255415, 1255415 }, { 1294006, 1294006 }, { 1302066, 1302066 }, { 1319311, 1319311 },
    { 1249906, 1249906 }, { 1249914, 1249925 } }) do
    for id = range[1], range[2] do MEALS[id] = true end
end

local CAPITALS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }

function ns.BonusOn() return ns.Store.UI().bonus ~= false end
function ns.SetBonus(on) ns.Store.UI().bonus = on and true or false end

-- Auras ---------------------------------------------------------------------------------------

local known = {} -- [id] = { id, world, stacks, expires, duration }
local readOnce = false

local bySpell, byName
local function spellName(id)
    local get = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
    local ok, name = pcall(get or tostring, id)
    return get and ok and name or nil
end
local function index()
    bySpell, byName = {}, {}
    for _, kind in ipairs(KINDS) do
        for _, id in ipairs(kind.spells) do
            bySpell[id] = kind
            local name = spellName(id)
            if name then byName[name] = kind end
        end
    end
end

-- Auras illisibles : en combat, ou quand le jeu les déclare secrètes.
local function hidden()
    if InCombatLockdown and InCombatLockdown() then return true end
    return C_Secrets ~= nil and C_Secrets.ShouldAurasBeSecret ~= nil and C_Secrets.ShouldAurasBeSecret() == true
end

local function noteSighting(kind)
    local seen = ns.Store.Bonus()
    table.insert(seen, { id = kind.id, at = time(), realm = ns.Store.LastRealm() })
    while #seen > ns.BONUS.vus do table.remove(seen, 1) end
end

-- Relit les auras. Illisibles : garde les dernières connues, leur échéance suffit à les faire expirer.
function ns.ReadBonus()
    local get = C_UnitAuras and C_UnitAuras.GetAuraDataByIndex
    if not get or hidden() then return false end
    if not bySpell then index() end
    local found, now = {}, GetTime()
    for i = 1, 60 do
        local aura = get("player", i, "HELPFUL")
        if not aura then break end
        if not ns.IsSecret(aura.spellId, aura.name, aura.applications, aura.expirationTime, aura.duration) then
            local kind = bySpell[aura.spellId] or byName[aura.name]
            if kind then
                local expires = aura.expirationTime or 0
                found[kind.id] = { id = kind.id, world = kind.world, stacks = aura.applications or 0,
                    expires = expires > 0 and expires or nil, duration = aura.duration or 0 }
            end
        end
    end
    -- La première lecture de la session voit des buffs reçus plus tôt : seules les suivantes datent.
    if readOnce then
        for id, bonus in pairs(found) do
            local before = known[id]
            local renewed = not before or (bonus.expires or 0) > (before.expires or 0) + 60
            if bonus.world and bonus.expires and renewed
                and bonus.expires - now > bonus.duration - ns.BONUS.neuf then
                noteSighting(bonus)
            end
        end
    end
    known, readOnce = found, true
    return true
end

-- Le bonus actif et les secondes qu'il lui reste (nil : sans fin), ou nil.
function ns.Bonus(id)
    local bonus = known[id]
    if not bonus then return nil end
    local left = bonus.expires and bonus.expires - GetTime()
    if left and left <= 0 then return nil end
    return bonus, left
end

-- Le grand buff actif qui dure le plus longtemps, s'il lui reste de quoi servir : { id, … }, secondes. Nil
-- avec les conseils coupés : /chill bonus off rend aussi l'ordre habituel.
function ns.WorldBuff()
    if not ns.BonusOn() then return nil end
    local best, bestLeft
    for _, kind in ipairs(KINDS) do
        local bonus, left = ns.Bonus(kind.id)
        if bonus and bonus.world and (left or math.huge) >= ns.BONUS.chasse
            and (not best or (left or math.huge) > bestLeft) then
            best, bestLeft = bonus, left or math.huge
        end
    end
    return best, bestLeft
end

-- Les bonus actifs, les grands buffs d'abord : { { id, label, left } }.
function ns.ActiveBonus()
    local list = {}
    for _, kind in ipairs(KINDS) do
        local bonus, left = ns.Bonus(kind.id)
        if bonus then
            local label = ns.T("bonus_" .. kind.id)
            if kind.id == "sac" then label = label .. " " .. math.max(1, bonus.stacks) .. " %" end
            table.insert(list, { id = kind.id, label = label, left = left })
        end
    end
    return list
end

function ns.BonusLine(bonus)
    return bonus.label .. (bonus.left and (" " .. ns.Duration(math.max(60, bonus.left))) or "")
end

-- Sac à dos ------------------------------------------------------------------------------------

local meal, mealKnown

local function itemSpell(id)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not get then return nil end
    return (select(2, get(id)))
end

-- Un plat à XP dans les sacs, mangeable à ce niveau : { id, name } ou nil. Relu quand les sacs changent.
function ns.XPMeal()
    if mealKnown then return meal end
    meal, mealKnown = nil, true
    local slots = C_Container and C_Container.GetContainerNumSlots
    if not (slots and C_Container.GetContainerItemID) then return nil end
    local info = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    for bag = 0, 4 do
        for slot = 1, slots(bag) or 0 do
            local id = C_Container.GetContainerItemID(bag, slot)
            if id and MEALS[itemSpell(id) or 0] then
                local name, _, _, _, level
                if info then name, _, _, _, level = info(id) end
                -- Nom pas encore reçu du serveur : on redemandera.
                if not name then mealKnown = false end
                if name and (level or 0) <= UnitLevel("player") then
                    meal = { id = id, name = name }
                    return meal
                end
            end
        end
    end
    return meal
end

local function bagReady()
    local get = (C_Item and C_Item.GetItemCount) or GetItemCount
    return get ~= nil and (get(SLEEPING_BAG) or 0) > 0 and ns.ItemCooldown(SLEEPING_BAG) <= 0
end

-- Conseils ---------------------------------------------------------------------------------------

-- Ce qui vaut le coup maintenant, en une ligne, ou nil. `scene` : { travel, hunting, distance }.
function ns.BonusHint(scene)
    if not ns.BonusOn() or InCombatLockdown and InCombatLockdown() then return nil end
    if UnitIsDeadOrGhost and UnitIsDeadOrGhost("player") then return nil end
    if CAPITALS[ns.CurrentMap() or 0] and not ns.Bonus("onyxia") then return ns.T("bonus_hint_onyxia") end
    if UnitLevel("player") >= MAX_LEVEL or scene.travel then return nil end
    if scene.hunting and (scene.distance or 0) <= ns.BONUS.faim and not ns.Bonus("repas") then
        local food = ns.XPMeal()
        if food then return ns.T("bonus_hint_repas", food.name) end
    end
    if IsResting and IsResting() then return nil end
    local sleep, left = ns.Bonus("sac")
    if (not sleep or (left and left < ns.BONUS.sac)) and bagReady() then
        return ns.T(sleep and "bonus_hint_sac_relance" or "bonus_hint_sac")
    end
    return nil
end

-- Déconnexion hors d'une auberge : le compte à rebours laisse le temps d'annuler.
function ns.LogoutAdvice()
    if not ns.BonusOn() or UnitLevel("player") >= MAX_LEVEL or not IsResting or IsResting() then return nil end
    local live = ns.live
    if live.rested and live.xpMax and live.rested >= live.xpMax * 1.5 then return nil end
    if bagReady() then return ns.T("bonus_quit_sac") end
    if ns.HearthCooldown() <= 0 then return ns.T("bonus_quit_foyer") end
    return ns.T("bonus_quit")
end

-- Heures où un grand buff a été reçu sur ce royaume, les plus fréquentes d'abord : { { hour, count } }.
function ns.BonusHours(id)
    local counts, list = {}, {}
    for _, seen in ipairs(ns.Store.Bonus()) do
        if seen.id == id and seen.realm == ns.Store.LastRealm() then
            local hour = tonumber(date("%H", seen.at))
            counts[hour] = (counts[hour] or 0) + 1
        end
    end
    for hour, count in pairs(counts) do table.insert(list, { hour = hour, count = count }) end
    table.sort(list, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        return a.hour < b.hour
    end)
    return list
end

-- Événements -----------------------------------------------------------------------------------------

local queued = false
local function queue()
    if queued then return end
    queued = true
    C_Timer.After(1, function()
        queued = false
        if ns.Store.DB() then ns.Safe("bonus", ns.ReadBonus) end
    end)
end
ns.On("UNIT_AURA", function(unit) if unit == "player" then queue() end end)
ns.On("PLAYER_REGEN_ENABLED", queue)
ns.On("PLAYER_ENTERING_WORLD", queue)
for _, event in ipairs({ "BAG_UPDATE_DELAYED", "PLAYER_LEVEL_UP" }) do
    ns.On(event, function() mealKnown = false end)
end
ns.On("PLAYER_CAMPING", function()
    if not ns.Store.DB() or ns.Store.IsQuiet() then return end
    local advice = ns.Safe("bonus", ns.LogoutAdvice)
    if advice then print(CHAT .. advice) end
end)
