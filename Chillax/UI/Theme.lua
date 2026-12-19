-- Chillax : palette, polices, constantes de mise en page et aides de présentation partagées.
-- Tout est dessiné avec des aplats, des disques et des lignes : aucune texture propre à une extension.

local _, ns = ...

local UI = ns.UI or {}
ns.UI = UI

UI.DEFAULT_W, UI.DEFAULT_H = 900, 640
UI.MIN_W, UI.MIN_H, UI.MAX_W, UI.MAX_H = 760, 500, 1500, 1100
UI.PAD = 20
UI.LEFT_W = 310          -- colonne de gauche, marge du panneau comprise
UI.TOP = 80              -- sous les onglets
UI.BAND_H = 66           -- bandeau des métiers
UI.GUTTER = 14           -- place de la barre de défilement

local C = {
    bg = { 0.055, 0.066, 0.094 },
    card = { 1, 1, 1, 0.045 },
    select = { 1, 1, 1, 0.07 },
    hairline = { 1, 1, 1, 0.09 },
    road = { 0.20, 0.21, 0.26 },
    gold = { 0.89, 0.71, 0.34 },
    ink = { 0.93, 0.91, 0.85 },
    muted = { 0.60, 0.59, 0.64 },
    done = { 0.42, 0.78, 0.54 },
    azure = { 0.52, 0.71, 0.92 },
    late = { 0.95, 0.60, 0.35 },
    alert = { 1, 0.45, 0.42 },
    violet = { 0.78, 0.62, 0.95 },
    teal = { 0.45, 0.80, 0.85 },
}

UI.OLD_TABS = { cap60 = "metiers", disponibles = "quetes" }

UI.KIND = {
    paysage = { "Paysage", C.azure },
    insolite = { "Insolite", C.violet },
    secret = { "Secret", C.gold },
    peche = { "Pêche", C.teal },
    quete = { "Quête", C.done },
}

UI.STEP_KIND = {
    formation = "Formation",
    recolte = "Récolte",
    artisanat = "Artisanat",
    objet = "Objet",
    plan = "Plan",
    quete = "Quête",
    specialisation = "Spécialisation",
    ["or"] = "Bourse",
}

local ICON = "Interface\\Icons\\"
UI.ICON = ICON
UI.OBJ_ICON = {
    minage = "Trade_Mining",
    forge = "Trade_BlackSmithing",
    peche = "Trade_Fishing",
    monture = "Ability_Mount_Charger",
    cuisine = "INV_Misc_Food_15",
    secourisme = "Spell_Holy_SealOfSacrifice",
    bourse = "INV_Misc_Coin_02",
}
UI.STEP_ICON = {
    ["or"] = "INV_Misc_Coin_01",
    formation = "INV_Misc_Book_11",
    objet = "INV_Misc_Bag_10",
    plan = "INV_Scroll_03",
    quete = "INV_Misc_Note_01",
    specialisation = "INV_Hammer_20",
}

UI.TIERS = { { 75, "Apprenti" }, { 150, "Compagnon" }, { 225, "Expert" }, { 300, "Artisan" } }

UI.CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
UI.WHITE8 = "Interface\\Buttons\\WHITE8X8"
UI.CHECKMARK = "Interface\\RaidFrame\\ReadyCheck-Ready"
UI.MAP_ICON = ICON .. "INV_Misc_Map_01"
UI.FINAL_ICON = ICON .. "Ability_Mount_Charger"
UI.DEFAULT_ICON = ICON .. "INV_Misc_Map_01"

local function rgb(color) return color[1], color[2], color[3] end
local function hex(color)
    return string.format("|cff%02x%02x%02x", math.floor(color[1] * 255), math.floor(color[2] * 255), math.floor(color[3] * 255))
end
local function clamp(value, low, high) return math.max(low, math.min(high, value)) end

-- Polices : la police du jeu, à des tailles un peu plus généreuses que les modèles Blizzard.
local function font(name, base, size)
    local object = CreateFont and CreateFont(name)
    local path, flags
    if base and base.GetFont then
        local basePath, _, baseFlags = base:GetFont()
        path, flags = basePath, baseFlags
    end
    if object and object.SetFont and path then
        object:SetFont(path, size, flags or "")
        return object
    end
    return base
end

local F = {
    title = font("ChillaxFontTitle", GameFontNormalLarge, 19),
    heading = font("ChillaxFontHeading", GameFontNormal, 14),
    body = font("ChillaxFontBody", GameFontHighlight, 13),
    small = font("ChillaxFontSmall", GameFontHighlightSmall, 11),
    tiny = font("ChillaxFontTiny", GameFontHighlightSmall, 10),
}

-- Le cadre de guidage (Guide.lua) reprend la même palette et les mêmes polices.
UI.C, UI.F = C, F
ns.C, ns.F = C, F
UI.rgb, UI.hex, UI.clamp, UI.font = rgb, hex, clamp, font

-- Aides de présentation partagées -------------------------------------------------------

function UI.difficultyColor(level)
    if level and GetQuestDifficultyColor then
        local c = GetQuestDifficultyColor(level)
        if c then return { c.r, c.g, c.b } end
    end
    return C.muted
end

function UI.money(copper)
    copper = copper or 0
    local gold, silver = math.floor(copper / 10000), math.floor((copper % 10000) / 100)
    if gold > 0 then return silver > 0 and (gold .. " po " .. silver .. " pa") or (gold .. " po") end
    if silver == 0 and copper > 0 then return math.floor(copper) .. " pc" end
    return silver .. " pa"
end

function UI.plural(count, word, words)
    return count .. " " .. (count > 1 and (words or (word .. "s")) or word)
end

-- « Les Paluns » est ici ; « Hurlevent / Forgefer » aussi quand on est à Hurlevent.
function UI.isHere(zone, here)
    return here ~= nil and zone ~= nil and (zone == here or zone:find(here, 1, true) ~= nil)
end

function UI.sameZone(a, b)
    return a ~= nil and b ~= nil and (a == b or a:find(b, 1, true) ~= nil or b:find(a, 1, true) ~= nil)
end

-- Sélections mémorisées par onglet.
function UI.selection(key)
    local ui = ns.Store.UI()
    return ui.sel and ui.sel[key]
end

function UI.choose(key, value)
    local ui = ns.Store.UI()
    ui.sel = ui.sel or {}
    ui.sel[key] = value
    if UI.scrollTo and UI.right then UI.scrollTo(UI.right, 0) end
    if UI.render then UI.render() end
end

function UI.hasPlace(place)
    return type(place) == "table" and (place.npc ~= nil or (place.map ~= nil and place.x ~= nil))
end

function UI.hasTomTom()
    return ns.Waypoint and ns.Waypoint.HasTomTom and ns.Waypoint.HasTomTom() or false
end
