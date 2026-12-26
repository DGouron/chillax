-- Fausse API WoW pour exécuter Chillax v4 hors du jeu.
local ADDON_DIR, MODE, TOC = ...
local frames, eventFrames, timers, texts = {}, {}, {}, {}
local now = 1794900000
lines = 0
local errors = {}
local calls = {}

function geterrorhandler() return function(message) table.insert(errors, tostring(message)) end end

local function widget(kind, name)
    local w = { kind = kind, scripts = {}, shown = kind ~= "Frame-panel", events = {}, checked = false, enabled = true, text = "" }
    setmetatable(w, { __index = function(t, k)
        if type(k) == "string" and k:match("^%u") then
            return function(self, ...) return nil end
        end
    end })
    function w:SetScript(s, f) self.scripts[s] = f end
    function w:GetScript(s) return self.scripts[s] end
    function w:HookScript(s, f) local old = self.scripts[s]; self.scripts[s] = function(...) if old then old(...) end f(...) end end
    function w:RegisterEvent(e) eventFrames[e] = eventFrames[e] or {}; table.insert(eventFrames[e], self) end
    function w:Show() local was = self.shown; self.shown = true; if not was and self.scripts.OnShow then self.scripts.OnShow(self) end end
    function w:Hide() local was = self.shown; self.shown = false; if was and self.scripts.OnHide then self.scripts.OnHide(self) end end
    function w:SetShown(v) if v then self:Show() else self:Hide() end end
    function w:IsShown() return self.shown end
    function w:SetChecked(v) self.checked = v and true or false end
    function w:GetChecked() return self.checked end
    function w:SetAttribute(k, v) self.attrs = self.attrs or {}; self.attrs[k] = v end
    function w:GetAttribute(k) return self.attrs and self.attrs[k] end
    function w:SetEnabled(v) self.enabled = v end
    function w:SetText(t)
        self.text = t
        if type(t) == "string" and t:find("Erreur") then table.insert(errors, t) end
        table.insert(texts, t)
    end
    function w:GetText() return self.text end
    function w:GetStringHeight() local n = #(tostring(self.text or "")) ; return 13 * math.max(1, math.ceil(n * 6 / math.max(self.w or 300, 40))) end
    function w:SetSize(width, height) self.w, self.h = width, height; if self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self) end end
    function w:SetWidth(width) self.w = width end
    function w:SetHeight(height) self.h = height end
    function w:GetWidth() return self.w or 140 end
    function w:GetHeight() return self.h or 12 end
    function w:GetVerticalScroll() return self.vs or 0 end
    function w:SetVerticalScroll(v) self.vs = v end
    function w:GetPoint() return "CENTER", nil, "CENTER", 0, 0 end
    function w:GetCenter() return 100, 100 end
    function w:GetEffectiveScale() return 1 end
    function w:CreateFontString() return widget("FontString") end
    function w:CreateTexture() return widget("Texture") end
    function w:CreateLine() lines = lines + 1; return widget("Line") end
    function w:SetStartPoint(_, _, x, y) self.from = { x, y } end
    function w:SetEndPoint(_, _, x, y) self.to = { x, y } end
    function w:SetFrameLevel(lvl) self._level = lvl end
    function w:GetFrameLevel() return self._level or 1 end
    function w:SetParent(p) self.parent = p end
    function w:GetParent() return self.parent end
    function w:GetStringWidth() return 6 * #(tostring(self.text or "")) end
    function w:SetBackdrop() end
    function w:SetTexture(path) self.texture = path end
    table.insert(frames, w)
    return w
end

function CreateFrame(kind, name, parent, template)
    local w = widget(name == "ChillaxPanel" and "Frame-panel" or kind, name)
    w.template = template
    w.parent = parent
    if name then _G[name] = w end
    return w
end
function CreateFont(name)
    local f = { name = name }
    function f:SetFont(path, size, flags) self.path, self.size = path, size end
    function f:GetFont() return self.path, self.size, "" end
    _G[name] = f
    return f
end
local function baseFont(size) return { GetFont = function() return "Fonts\\FRIZQT__.TTF", size, "" end } end

UIParent, Minimap, GameTooltip = widget("Frame"), widget("Frame"), widget("Frame")
UIParent.w, UIParent.h = 1920, 1080
BackdropTemplateMixin = {}
UISpecialFrames, SlashCmdList = {}, {}
GameFontHighlightSmall, GameFontHighlight, GameFontNormal, GameFontNormalLarge = baseFont(10), baseFont(12), baseFont(12), baseFont(16)
function time() return now end
function UnitName() return "Gros" end
function GetNormalizedRealmName() return "Royaume" end
function GetRealmName() return "Royaume" end
function UnitLevel() return 24 end
function UnitXP() return 9000 end
function UnitXPMax() return 20000 end
function GetXPExhaustion() return 4000 end
function GetRealZoneText() return "Bois de la Pénombre (Duskwood)" end
function GetSubZoneText() return "Sombre-Comté" end
function GetMoney() return 37222 end
function UnitClass() return "Paladin", "PALADIN" end
function UnitFactionGroup() return "Alliance", "Alliance" end
function UnitCharacterPoints() return 0 end
function InCombatLockdown() return false end
local skillLines = {
    { name = "Métiers", isHeader = true },
    { name = "Forge", isHeader = false, rank = 108, maxRank = 150 },
    { name = "Minage", isHeader = false, rank = 128, maxRank = 150 },
    { name = "Pêche", isHeader = false, rank = 142, maxRank = 225 },
    { name = "Minage", isHeader = false, rank = 128, maxRank = 150 },
    { name = "Cuisine", isHeader = false, rank = 60, maxRank = 150 },
}
C_SkillInfo = { GetNumSkillLines = function() return #skillLines end, GetSkillLineInfo = function(i) return skillLines[i] end }
date = function(fmt, t) return os.date(fmt, t) end
function GetCursorPosition() return 150, 120 end
function GetQuestDifficultyColor(l) return { r = 1, g = 1, b = 0 } end
function print(...) local t = {} for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end io.write("[print] ", table.concat(t, " "), "\n") end
C_AddOns = { GetAddOnMetadata = function() return "2.2.0" end }
C_Timer = { After = function(delay, fn) table.insert(timers, fn) end }
-- Carte : on enregistre chaque appel pour vérifier le bouton « Carte ».
UiMapPoint = { CreateFromCoordinates = function(map, x, y) return { map = map, x = x, y = y } end }
local currentMap = 1431
local MAP_NAMES = { [1431] = "Bois de la Pénombre (Duskwood)", [1453] = "Hurlevent (Stormwind City)", [1455] = "Forgefer", [1437] = "Les Paluns" }
C_Map = {
    GetAreaInfo = function(id) return "Zone " .. id end,
    GetMapInfo = function(id) return { name = MAP_NAMES[id] or ("Carte " .. id) } end,
    GetBestMapForUnit = function(unit) return currentMap end,
    CanSetUserWaypointOnMap = function() return true end,
    SetUserWaypoint = function(point) table.insert(calls, string.format("pin %d %.3f %.3f", point.map, point.x, point.y)) end,
}
C_SuperTrack = { SetSuperTrackedUserWaypoint = function(v) table.insert(calls, "supertrack") end }
WorldMapFrame = widget("Frame")
WorldMapFrame.shown = false
function OpenWorldMap(map) table.insert(calls, "openmap " .. map); WorldMapFrame:Show() end
TomTom = {
    AddWaypoint = function(self, map, x, y, opts) table.insert(calls, string.format("tomtom %d %.3f %.3f %s", map, x, y, opts.title or "")); return { map } end,
    RemoveWaypoint = function(self, uid) table.insert(calls, "tomtom-remove") end,
}
local log = {
    { title = "Bois de la Pénombre", isHeader = true },
    { title = "Le cimetière", level = 24, questID = 1654 },
    { title = "Les Paluns", isHeader = true },
    { title = "Tharil'zun", level = 25, questID = 19 },
}
C_QuestLog = {
    GetNumQuestLogEntries = function() return #log end,
    GetInfo = function(i) return log[i] end,
    GetQuestObjectives = function(id) return { { text = "Objet : 0/1", finished = false } } end,
    IsComplete = function(id) return id == 19 end,
    IsQuestFlaggedCompleted = function(id) return id == 142 or id == 65 end,
    GetLogIndexForQuestID = function(id) return (id == 1654 or id == 19) and 1 or nil end,
    GetAllCompletedQuestIDs = function() return { 65, 142 } end,
}
-- Sacs : un cas par règle de tri (barres avant minerais, « Œil » contre « Oeil », gris, caisse...).
-- itemDB[id] = { nom, qualité, classID, subClassID, prix marchand, bindType }
local itemDB = {
    [2841] = { "Barre de bronze", 1, 7, 7, 50 },
    [2842] = { "Barre d'argent", 1, 7, 7, 100 },
    [2775] = { "Minerai d'argent", 1, 7, 7, 75 },
    [818] = { "Œil de tigre", 2, 7, 7, 150 },
    [2592] = { "Étoffe de laine", 1, 7, 5, 33 },
    [2770] = { "Minerai de cuivre", 1, 7, 7, 5 },
    [3300] = { "Dent cassée", 0, 15, 0, 4 },
    [2850] = { "Épée courte en bronze", 2, 2, 7, 2000 },
    [256001] = { "Caisse égarée", 1, 15, 0, 0 },
    [4540] = { "Pain dur", 1, 0, 5, 1 },
    [6358] = { "Bouche-noire huileux", 1, 7, 8, 4 },
}
local bagContents = {
    [0] = { { 2841, 14 }, { 2842, 3 }, { 2775, 6 }, { 818, 10 }, { 2592, 12 }, { 2770, 20 }, { 3300, 3 }, { 2850, 1 }, { 256001, 1 }, { 4540, 5 }, { 6358, 4 } },
}
C_Container = {
    GetContainerNumSlots = function(bag) return ({ [0] = 16, [1] = 10 })[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local item = bagContents[bag] and bagContents[bag][slot]
        if not item then return nil end
        local info = itemDB[item[1]]
        return { itemID = item[1], stackCount = item[2], quality = info[2], hyperlink = "|cffffffff|Hitem:" .. item[1] .. "|h[" .. info[1] .. "]|h|r" }
    end,
}
function GetItemInfo(id)
    local info = itemDB[id]
    if not info then return nil end
    return info[1], nil, info[2], 20, 1, "", "", 20, "", "Interface\\Icons\\INV_Misc_QuestionMark", info[5], info[3], info[4], info[6] or 0
end
Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function(caller, id)
    assert(caller == "Chillax", "Auctionator veut un identifiant d'appelant")
    return ({ [2775] = 200, [818] = 900, [2592] = 120, [2850] = 5000 })[id]
end } } }
ITEM_QUALITY_COLORS = { [0] = { r = 0.6, g = 0.6, b = 0.6 }, [1] = { r = 1, g = 1, b = 1 }, [2] = { r = 0.12, g = 1, b = 0 } }
function RequestTimePlayed() for _, f in ipairs(eventFrames.TIME_PLAYED_MSG or {}) do f.scripts.OnEvent(f, "TIME_PLAYED_MSG", 360000, 5400) end end
function ChatFrame_DisplayTimePlayed() end
local fakeDB = {
    GetQuest = function(id) return { name = "Quête " .. id, questLevel = 20 + (id % 8), requiredLevel = 18, zoneOrSort = 10,
        Finisher = { NPC = { 5513 } }, Starts = { NPC = { 5392 } } } end,
    QueryNPCSingle = function(id, field)
        if field == "spawns" then
            if id == 5513 then return { [1519] = { { 50.6, 47.4 } } } end
            if id == 5392 then return { [1537] = { { 50.2, 26.2 } }, [1519] = { { 1, 2 } } } end
            return nil
        end
        return "PNJ " .. id
    end,
}
local fakeZoneDB = { GetUiMapIdByAreaId = function(self, area) return ({ [1519] = 1453, [1537] = 1455, [10] = 1431 })[area] end }
QuestieLoader = { ImportModule = function(self, name)
    if name == "QuestieDB" then return fakeDB end
    if name == "ZoneDB" then return fakeZoneDB end
    if name == "AvailableQuests" then return { __availableQuests = { [300] = true, [301] = true, [302] = true } } end
end }

local function fire(event, ...)
    for _, f in ipairs(eventFrames[event] or {}) do f.scripts.OnEvent(f, event, ...) end
end
local function runTimers()
    for _ = 1, 5 do local list = timers; timers = {}; for _, fn in ipairs(list) do fn() end end
end

local function tocFiles(tocText)
    local out = {}
    for line in (tocText .. "\n"):gmatch("([^\r\n]*)\r?\n") do
        local clean = line:match("^%s*(.-)%s*$")
        if clean ~= "" and not clean:match("^#") and clean:match("%.lua$") then
            table.insert(out, (clean:gsub("\\", "/")))
        end
    end
    return out
end

local ns = {}
for _, rel in ipairs(tocFiles(TOC)) do
    local chunk = assert(loadfile(ADDON_DIR .. "/" .. rel))
    chunk("Chillax", ns)
end

fire("ADDON_LOADED", "Chillax")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
runTimers()

local panel = _G.ChillaxPanel
local function check(cond, label) if not cond then table.insert(errors, "ÉCHEC : " .. label) end print((cond and "ok   " or "ÉCHEC") .. " " .. label) end

-- Plan réel + objectifs de test au format v4 (types, tranches, lieux).
if MODE ~= "real" then
    ns.plan.objectifs = {
        { id = "minage", titre = "Minage 300", skill = "Minage", cible = 300, pourquoi = "Pour la forge.", paliers = {
            { id = "minage-compagnon", type = "formation", label = "Apprendre Compagnon", max = 150, requis = 50, level = 10 },
            { id = "minage-etain", type = "recolte", label = "Étain et argent", de = 65, a = 125, zone = "Les Paluns",
                ou = { { zone = "Les Paluns", map = 1437, x = 50.0, y = 40.0 } } },
            { id = "minage-expert", type = "formation", label = "Apprendre Expert", max = 225, requis = 125, level = 20,
                ou = { { npc = 5513, zone = "Hurlevent", map = 1453 }, { npc = 5392, zone = "Forgefer", map = 1455 }, { zone = "Sombre-Comté", map = 1431, x = 76.4, y = 47.2, nom = "Matt Johnson" } } },
            { id = "minage-fer", type = "recolte", label = "Fer et or", de = 125, a = 175, zone = "Hautes-terres Arathies" },
            { id = "minage-artisan", type = "formation", label = "Apprendre Artisan", max = 300, requis = 200, level = 35, gold = 5 },
        } },
        { id = "forge", titre = "Forge 300", skill = "Forge", cible = 300, paliers = {
            { id = "forge-bronze", type = "artisanat", label = "Jambières en bronze", de = 105, a = 125,
                recette = { nom = "Jambières en bronze grossières", fois = 20, compos = { { nom = "Barre de bronze", qte = 3 } } } },
            { id = "forge-protecteur", type = "artisanat", label = "Cotte de protecteur", de = 108, a = 114,
                recette = { nom = "Cotte d'anneaux argentés de protecteur", fois = 1, compos = {
                    { nom = "Barre de bronze", qte = 20 }, { nom = "Barre d'argent", qte = 5 }, { nom = "Oeil de tigre", qte = 8 } } } },
        } },
        { id = "monture", titre = "Montures", paliers = { { id = "monture-40", label = "Destrier", level = 40, gold = 90 } } },
        { id = "secourisme", titre = "Secourisme (facultatif)", skill = "Secourisme", paliers = { { id = "secourisme-apprenti", type = "formation", label = "Apprenti", max = 75, level = 1,
            ou = { { zone = "Hurlevent", map = 1453, x = 52.0, y = 44.0 } } } } },
    }
    ns.plan.concours = { titre = "Concours de pêche", quand = "Dimanche 14 h", lieu = "Baie-du-Butin", detail = "Test.", map = 1434, x = 41.0, y = 69.5 }
    ns.plan.decouvertes = {
        { id = "t1", zone = "Bois de la Pénombre", type = "paysage", titre = "Le cimetière sous la lune", indice = "Indice test", lieu = "Lieu test", map = 1431, x = 20.4, y = 37.8 },
        { id = "t2", zone = "Les Paluns", type = "insolite", indice = "Indice 2", lieu = "Lieu 2" },
    }
    ns.plan.peche = { { id = "peche-bois", zone = "Bois de la Pénombre", titre = "L'étang", competence = "55-150", poissons = { { nom = "Poisson-chat", usage = "Cuisine" } }, map = 1431, x = 50, y = 50 } }
end

SlashCmdList.CHILLAX("")
check(panel:IsShown(), "panneau ouvert")
local rawKey
for _, t in ipairs(texts) do
    if type(t) == "string" and t:match("^tab_") then rawKey = t end
end
check(rawKey == nil, "onglets : aucun nom affiché en clé brute (" .. tostring(rawKey) .. ")")
for _, tab in ipairs({ "route", "metiers", "sac", "decouvertes", "livres", "talents", "quetes", "stats", "persos", "cap60", "disponibles" }) do
    ns.db.ui.tab = tab
    texts = {}
    ns.Render()
    print("Onglet " .. tab .. " → " .. ns.db.ui.tab .. " :", #texts .. " textes |", texts[1], "|", texts[2] or "", "|", texts[3] or "")
end

-- Métiers : l'étape mise en avant doit être la formation Expert (Minage 128/150, niveau 24).
if MODE ~= "real" then
    local minage = ns.plan.objectifs[1]
    local items, focus = ns.RouteState(minage)
    check(focus and items[focus].palier.id == "minage-expert", "focus Minage = Expert (" .. tostring(focus and items[focus].palier.id) .. ")")
    check(items[1].status.done and items[2].status.done, "Compagnon et Étain faits")
    check(items[4].status.current and not items[4].status.capped, "Fer et or en cours, pas encore plafonné")
    skillLines[3].rank = 150
    local items2 = ns.RouteState(minage)
    check(items2[4].status.capped, "Fer et or plafonné à 150")
    skillLines[3].rank = 128
    ns.db.ui.tab = "metiers"; texts = {}; ns.Render()
    local joined = table.concat((function() local t = {} for _, x in ipairs(texts) do if type(x) == "string" then table.insert(t, x) end end return t end)(), "\n")
    check(joined:find("Apprendre Expert", 1, true) ~= nil, "détail Expert affiché")
    check(joined:find("Maintenant", 1, true) ~= nil, "étiquette Maintenant")
    check(joined:find("50.6, 47.4", 1, true) ~= nil, "position PNJ résolue via Questie (Hurlevent 50.6, 47.4)")
    check(joined:find("50.2, 26.2", 1, true) ~= nil, "PNJ à deux villes : carte préférée Forgefer")
    -- Bouton Carte de la première ligne de lieu.
    calls = {}
    local clickedMap
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.text and f.text.text == "Carte" and f.scripts.OnClick then
            f.scripts.OnClick(f); clickedMap = true; break
        end
    end
    check(clickedMap, "bouton Carte cliquable")
    print("Appels carte :", table.concat(calls, " | "))
    check(table.concat(calls, " "):find("pin 1453 0.506 0.474", 1, true) ~= nil, "épingle Blizzard posée")
    check(table.concat(calls, " "):find("tomtom 1453", 1, true) ~= nil, "point TomTom posé")
    check(not panel:IsShown(), "Chillax s'efface quand la carte s'ouvre")
    WorldMapFrame:Hide()
    check(panel:IsShown(), "Chillax revient à la fermeture de la carte")
    -- Sélection d'une autre étape puis d'un autre métier.
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.ring and f.shown and f.scripts.OnClick then f.scripts.OnClick(f) break end
    end
    print("Étape choisie :", ns.db.ui.sel["metier-minage"])
    ns.db.ui.sel.metiers = "forge"; texts = {}; ns.Render()
    joined = table.concat((function() local t = {} for _, x in ipairs(texts) do if type(x) == "string" then table.insert(t, x) end end return t end)(), "\n")
    check(joined:find("Barre de bronze", 1, true) ~= nil, "recette de forge affichée")
end

-- Découvertes : zone actuelle choisie par défaut, Carte révèle le lieu.
ns.db.ui.tab = "decouvertes"; ns.db.ui.sel.decouvertes = nil; texts = {}; ns.Render()
for i = 1, math.min(#texts, 40) do io.write("    ", tostring(texts[i]), "\n") end
if MODE ~= "real" then
    calls = {}
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.text and f.text.text == "Voir sur la carte" and f.scripts.OnClick then f.scripts.OnClick(f) break end
    end
    check(ns.db.revealed.t1 == true, "Voir sur la carte révèle la découverte")
    check(table.concat(calls, " "):find("pin 1431 0.204 0.378", 1, true) ~= nil, "épingle de la découverte")
    WorldMapFrame:Hide()
end

-- Route linéaire : phases à côté et étapes facultatives ne bloquent pas, un seul « Tu es ici ».
if MODE ~= "real" then
    local saved = ns.plan.phases
    ns.plan.phases = {
        { id = "pa", title = "Phase A", range = { 20, 30 }, steps = { { id = "ta1", label = "a1" } } },
        { id = "pg", title = "Phase G", cote = "groupe", range = { 20, 30 }, steps = { { id = "tg1", label = "g1" } } },
        { id = "pb", title = "Phase B", range = { 20, 30 }, steps = { { id = "tb1", label = "b1", option = true }, { id = "tb2", label = "b2" } } },
        { id = "pc", title = "Phase C", range = { 20, 30 }, steps = { { id = "tc1", label = "c1" } } },
    }
    ns.SetManual("ta1", true)
    local phase, step = ns.NextStep()
    check(phase and phase.id == "pb" and step and step.id == "tb2", "route linéaire : groupe et facultatif sautés (" .. tostring(step and step.id) .. ")")
    check(ns.PhaseStatus(ns.plan.phases[3]).total == 1, "étape facultative hors du compte")
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = nil; texts = {}; ns.Render()
    local joined = table.concat(texts, "\n")
    local function count(pattern) local n = 0 for _ in joined:gmatch(pattern) do n = n + 1 end return n end
    check(count("Tu es ici") == 2 and count("Ensuite") == 1 and count("En cours") == 0,
        "un seul jalon actif (ici " .. count("Tu es ici") .. ", ensuite " .. count("Ensuite") .. ", en cours " .. count("En cours") .. ")")
    check(count("À côté de la route") == 1 and count("En groupe, à l'occasion") == 1, "phase en groupe rangée à côté")
    ns.plan.phases = saved
end

-- Sac : tri forge / vente / caisse, prix Auctionator, compteurs de recette.
local function joinTexts()
    local list = {}
    for _, t in ipairs(texts) do if type(t) == "string" then table.insert(list, t) end end
    return table.concat(list, "\n")
end
if MODE ~= "real" then
    local sorted = ns.SortBags()
    local function find(group, name)
        for _, row in ipairs(sorted.groups[group]) do if row.entry.name == name then return row end end
    end
    check(sorted.used == 11 and sorted.total == 26, "sacs : 11 / 26 emplacements (" .. sorted.used .. " / " .. sorted.total .. ")")
    local bronze = find("garder", "Barre de bronze")
    check(bronze and bronze.count == 14 and bronze.need == 80, "bronze gardé, besoin 80 (3 × 20 + 20)")
    local bars, ore, soldOre = find("garder", "Barre d'argent"), find("garder", "Minerai d'argent"), find("hv", "Minerai d'argent")
    check(bars and bars.count == 3 and ore and ore.count == 2 and soldOre and soldOre.count == 4 and soldOre.surplus,
        "argent : 5 gardés (barres d'abord), 4 minerais en surplus à vendre")
    local tigerKept, tigerSold = find("garder", "Œil de tigre"), find("hv", "Œil de tigre")
    check(tigerKept and tigerKept.count == 8 and tigerSold and tigerSold.count == 2 and tigerSold.value == 1800,
        "« Œil » du jeu = « Oeil » du plan : 8 gardés, 2 vendus au prix Auctionator")
    check(find("hv", "Étoffe de laine") ~= nil, "tissu à vendre (pas de Secourisme)")
    check(find("garder", "Minerai de cuivre") ~= nil, "cuivre gardé (métal et pierre)")
    check(find("marchand", "Dent cassée") ~= nil and sorted.totals.marchand == 12, "gris au marchand (12 pc)")
    check(find("hv", "Épée courte en bronze") ~= nil, "vert non lié à l'hôtel des ventes")
    check(find("caisse", "Caisse égarée") ~= nil, "caisse repérée")
    local fish = find("hv", "Bouche-noire huileux")
    check(fish and not fish.known and sorted.totals.unknown == 1, "poisson d'alchimie à vendre, prix HV inconnu signalé")
    check(not find("hv", "Pain dur") and not find("garder", "Pain dur") and not find("marchand", "Pain dur"), "consommable ignoré")
    local have, extra = ns.BagCount("Barre d'argent")
    check(have == 3 and extra == 6, "compteur : 3 barres d'argent + 6 minerais")
    ns.db.ui.tab = "sac"; texts = {}; ns.Render()
    local joined = joinTexts()
    check(joined:find("Caisses à livrer", 1, true) ~= nil and joined:find("Marcy", 1, true) ~= nil, "onglet Sac : caisse et Marcy")
    check(joined:find("14 / 80", 1, true) ~= nil, "onglet Sac : bronze 14 / 80")
    check(joined:find("scan Auctionator", 1, true) ~= nil, "onglet Sac : invite à scanner l'HV")
    ns.db.ui.tab = "metiers"; ns.db.ui.sel.metiers = "forge"; ns.db.ui.sel["metier-forge"] = "forge-protecteur"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("3 / 5", 1, true) ~= nil and joined:find("+6 en minerai", 1, true) ~= nil, "recette : 3 / 5 barres d'argent (+6 en minerai)")
    check(joined:find("10 / 8", 1, true) ~= nil, "recette : 10 / 8 Yeux de tigre")
    -- Un BAG_UPDATE vide le cache : un nouvel objet apparaît.
    table.insert(bagContents[0], { 2841, 6 })
    fire("BAG_UPDATE", 0)
    check(select(1, ns.BagCount("Barre de bronze")) == 20, "BAG_UPDATE relit les sacs")
    table.remove(bagContents[0])
    fire("BAG_UPDATE", 0)

    -- Couturier-enchanteur : le tissu se garde pour les rouleaux, les verts se désenchantent.
    local savedObjectifs, savedLines = ns.plan.objectifs, skillLines
    skillLines = {
        { name = "Métiers", isHeader = true },
        { name = "Couture", isHeader = false, rank = 90, maxRank = 150 },
        { name = "Enchantement", isHeader = false, rank = 60, maxRank = 75 },
    }
    ns.plan.objectifs = {
        { id = "couture", titre = "Couture 300", skill = "Couture", cible = 300, paliers = {
            { id = "c-laine", type = "artisanat", label = "Rouleaux de laine", de = 75, a = 81,
                recette = { nom = "Rouleau d'étoffe de laine", fois = 12, stock = true, compos = { { nom = "Etoffe de laine", qte = 3 } } } },
            { id = "c-cape", type = "artisanat", label = "Capes en laine", de = 81, a = 100,
                recette = { nom = "Cape en laine", fois = 27, compos = { { nom = "Rouleau d'étoffe de laine", qte = 1 } } } },
            { id = "c-soie", type = "artisanat", label = "Rouleaux de soie", de = 100, a = 110,
                recette = { nom = "Rouleau d'étoffe de soie", fois = 10, stock = true, compos = { { nom = "Etoffe de soie", qte = 4 } } } },
        } },
        { id = "enchantement", titre = "Enchantement 300", skill = "Enchantement", cible = 300, paliers = {} },
    }
    fire("BAG_UPDATE", 0)
    local needs = ns.Needs()
    check(needs["rouleau d'etoffe de laine"] == 27 and needs["etoffe de soie"] == nil,
        "couture : 27 rouleaux réclamés, les rouleaux cousus d'avance (stock) ne comptent pas")
    sorted = ns.SortBags()
    local wool = find("garder", "Étoffe de laine")
    check(wool and wool.count == 12 and wool.need == 81, "couture : la laine se garde, 81 étoffes pour 27 rouleaux")
    local woolHave, woolRaw, woolKind = ns.BagCount("Rouleau d'étoffe de laine")
    check(woolHave == 0 and woolRaw == 4 and woolKind == "tissu", "compteur : 12 étoffes = 4 rouleaux")
    check(find("desenchanter", "Épée courte en bronze") ~= nil and not find("hv", "Épée courte en bronze"),
        "enchanteur : le vert part au désenchantement, pas à l'HV")
    check(find("hv", "Minerai de cuivre") ~= nil, "sans Forge : le minerai se vend")
    ns.db.ui.tab = "sac"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("À désenchanter", 1, true) ~= nil and joined:find("La couture ton tissu", 1, true) ~= nil
        and joined:find("l'enchantement tes verts", 1, true) ~= nil, "onglet Sac : désenchantement et règle des métiers du perso")
    ns.db.ui.tab = "metiers"; ns.db.ui.sel.metiers = "couture"; ns.db.ui.sel["metier-couture"] = "c-cape"; texts = {}; ns.Render()
    check(joinTexts():find("+4 avec ton tissu", 1, true) ~= nil, "recette : rouleaux à venir avec ton tissu")
    skillLines[3].rank = 300
    check(not ns.CanDisenchant({ quality = 2, classID = 2, itemLevel = 20 }), "enchantement fini : plus de désenchantement proposé")
    skillLines[3].rank = 40
    check(not ns.CanDisenchant({ quality = 2, classID = 4, itemLevel = 28 }) and ns.CanDisenchant({ quality = 2, classID = 4, itemLevel = 24 }),
        "désenchantement : niveau d'objet 28 demande 50, 24 en demande 25")
    skillLines, ns.plan.objectifs = savedLines, savedObjectifs
    ns.db.ui.sel.metiers = nil
    fire("BAG_UPDATE", 0)
end

-- Journal → route : quêtes hors route rangées sur l'étape qui passe là où elles se rendent ou se jouent.
if MODE ~= "real" then
    local saved = ns.plan.phases
    ns.plan.phases = {
        { id = "jp", title = "Pénombre", maps = { 1431 }, steps = { { id = "jp1", label = "p1" } } },
        { id = "jv", title = "Hurlevent", maps = { 1453, 1455 }, steps = { { id = "jv1", label = "v1" } } },
        { id = "jg", title = "Prison", cote = "groupe", maps = { 1453 }, steps = { { id = "jg1", label = "g1" } } },
    }
    local journal = ns.JournalOnRoute()
    local pen, ville = journal.byPhase.jp, journal.byPhase.jv
    check(pen and #pen == 1 and pen[1].quest.id == 1654, "journal : en cours au Bois de la Pénombre → étape Pénombre")
    check(ville and #ville == 1 and ville[1].quest.id == 19 and ville[1].map == 1453, "journal : finie, à rendre à Hurlevent → étape Hurlevent")
    check(journal.byPhase.jg == nil, "journal : jamais rangée sur une phase à côté")
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "jv"; texts = {}; ns.Render()
    local joined = joinTexts()
    check(joined:find("Aussi dans ton journal", 1, true) ~= nil and joined:find("Rendre à PNJ 5513", 1, true) ~= nil,
        "détail : section journal avec le PNJ de rendu")
    check(joined:find("1 du journal", 1, true) ~= nil, "jalon : compte des quêtes du journal")
    check(joined:find("hors de l'étape", 1, true) == nil, "dans la zone de l'étape : pas de carte « Tu es à »")
    -- Hors de l'étape en cours : la route dit ce qu'il y a ici.
    currentMap = 1453
    ns.db.ui.sel.route = nil; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Tu es à Hurlevent, hors de l'étape en cours", 1, true) ~= nil, "position : « Tu es à Hurlevent »")
    check(joined:find("repasse à l'étape 2 : Hurlevent", 1, true) ~= nil, "position : la route y repasse à l'étape 2")
    local things = ns.ThingsHere()
    check(#things == 2 and things[1].kind == "rendre" and things[2].kind == "formation", "ici : une quête à rendre et la formation Expert")
    ns.db.ui.sel.route = "ici"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Là où tu es", 1, true) ~= nil and joined:find("Apprendre Expert", 1, true) ~= nil, "vue « Là où tu es »")
    -- Rappels en chat : une fois par session, coupables.
    local first = ns.RemindHere()
    check(#first == 2 and first[1]:find("Tharil'zun", 1, true) ~= nil, "rappels : 2 lignes (" .. #first .. ")")
    check(#ns.RemindHere() == 0, "rappels : pas de répétition")
    SlashCmdList.CHILLAX("rappels")
    check(ns.db.ui.reminders == false and #ns.RemindHere() == 0, "/chill rappels coupe les rappels")
    SlashCmdList.CHILLAX("rappels")
    check(ns.db.ui.reminders == true, "/chill rappels les remet")
    fire("ZONE_CHANGED_NEW_AREA")
    runTimers()
    currentMap = 1431
    ns.db.ui.sel.route = nil
    ns.plan.phases = saved
end

-- Journal : « Rendre à » seulement sous une quête finie (19), jamais sous une quête en cours (1654).
if MODE ~= "real" then
    local function rendreCount(zone)
        ns.db.ui.tab = "quetes"; ns.db.ui.questMode = "journal"; ns.db.ui.sel["quetes-journal"] = zone
        texts = {}; ns.Render()
        local n = 0
        for _, t in ipairs(texts) do if type(t) == "string" and t:find("^Rendre à") then n = n + 1 end end
        return n
    end
    local inProgress, finished = rendreCount("Bois de la Pénombre"), rendreCount("Les Paluns")
    check(inProgress == 0 and finished == 1, "Journal : « Rendre à » seulement si finie (en cours " .. inProgress .. ", finie " .. finished .. ")")
end

-- Gisements : la meilleure zone suit le rang, le niveau, la route et ce que tu mesures en minant.
if MODE ~= "real" then
    local data = ns.plan.gisements
    check(data ~= nil and #data.zones > 20 and #data.minerais == 9, "gisements : zones et minerais chargés depuis le plan")
    check(ns.NodeOdds(125, 128) == 1 and ns.NodeOdds(65, 128) == 0.25 and ns.NodeOdds(155, 128) == 0 and ns.NodeOdds(1, 128) == 0,
        "gisements : fer orange, étain vert, or trop dur, cuivre gris au rang 128")
    ns.db.gisements = {}
    local list = ns.BestFarm(128, 24, 1431)
    local first = list[1]
    check(first and first.main and first.main.id == "fer" and first.zone.continent == "ek" and first.zone.niveaux[1] <= 24,
        "gisements : rang 128, niveau 24 → " .. (first and (first.zone.zone .. ", surtout " .. first.main.id) or "rien"))
    local far, duskwoodRank = false, nil
    for index, option in ipairs(list) do
        if option.zone.niveaux[1] >= 45 then far = true end
        if option.zone.map == 1431 then duskwoodRank = index end
    end
    check(not far, "gisements : aucune zone 45+ proposée au niveau 24")
    check(duskwoodRank and duskwoodRank <= 3, "gisements : le Bois de la Pénombre dans les trois premiers tant qu'il n'est pas mesuré")
    -- Un filon toutes les 6 minutes au Bois de la Pénombre (là où tu es) : bondé, il sort du classement et l'écran le dit.
    local t = 1000
    for _ = 1, 6 do ns.RecordNode(1431, t); t = t + 360 end
    local rate, samples = ns.MeasuredRate(1431)
    check(rate and math.abs(rate - 1 / 6) < 0.001 and samples == 5, "gisements : mesure d'un filon toutes les 6 min (5 écarts)")
    ns.RecordNode(1431, t + 1500)
    check(select(2, ns.MeasuredRate(1431)) == 5, "gisements : un écart de plus de 10 min ne compte pas")
    list = ns.BestFarm(128, 24, 1431)
    local stillTop = false
    for index = 1, 3 do if list[index].zone.map == 1431 then stillTop = true end end
    check(not stillTop, "gisements : Bois de la Pénombre bondé → hors des trois premiers")
    -- La zone en tête, mesurée bondée à son tour, laisse sa place.
    local crowded = list[1].zone.map
    t = 50000
    for _ = 1, 6 do ns.RecordNode(crowded, t); t = t + 420 end
    list = ns.BestFarm(128, 24, 1431)
    check(list[1].zone.map ~= crowded, "gisements : zone en tête bondée → " .. list[1].zone.zone .. " passe devant")
    -- Plus haut : à 160 et niveau 34, l'or et le fer des zones 30-40 l'emportent.
    list = ns.BestFarm(160, 34, 1417)
    check(list[1].zone.niveaux[1] == 30 and list[1].zone.continent == "ek", "gisements : rang 160, niveau 34 → " .. list[1].zone.zone)
    -- Métiers : l'étape de récolte montre « Où miner maintenant », et dit pourquoi la zone où tu es a disparu.
    ns.plan.objectifs[1].paliers[4].gisement = true
    ns.db.ui.tab = "metiers"; ns.db.ui.sel.metiers = "minage"; ns.db.ui.sel["metier-minage"] = "minage-fer"
    texts = {}; ns.Render()
    local joined = joinTexts()
    check(joined:find("Où miner maintenant", 1, true) ~= nil and joined:find("le meilleur pour toi", 1, true) ~= nil,
        "métiers : carte « Où miner maintenant »")
    check(joined:find("trop disputée", 1, true) ~= nil, "métiers : la zone où tu es, bondée, est signalée")
    ns.db.ui.sel["metier-minage"] = nil
    -- Un sort de minage réussi enregistre un filon ; un autre sort non.
    ns.db.gisements = {}
    C_Spell = { GetSpellName = function(id) return id == 999001 and "Minage" or "Bouclier divin" end }
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 642)
    check(ns.db.gisements[1431] == nil, "gisements : un autre sort ne compte pas")
    fire("UNIT_SPELLCAST_SUCCEEDED", "player", "cast", 999001)
    check(ns.db.gisements[1431] ~= nil, "gisements : le sort « Minage » enregistre un filon")
    C_Spell = nil
    ns.db.gisements = nil
end

-- Quêtes : journal puis autour.
ns.db.ui.tab = "quetes"; ns.db.ui.questMode = "autour"; texts = {}; ns.Render()
print("Autour de toi :", #texts, "textes")
ns.db.ui.questMode = "journal"

-- Profils : clé de perso, doublons, cases par perso, classes, route qui suit le niveau, XP et or en direct.
if MODE ~= "real" then
    -- Royaume vide juste après la connexion : GetRealmName, puis le dernier royaume connu.
    local savedNorm, savedRealm = GetNormalizedRealmName, GetRealmName
    GetNormalizedRealmName = function() return "" end
    check(ns.CharacterKey() == "Gros-Royaume", "clé : royaume normalisé vide → GetRealmName (" .. ns.CharacterKey() .. ")")
    GetRealmName = function() return "" end
    check(ns.CharacterKey() == "Gros-Royaume", "clé : les deux vides → dernier royaume connu")
    GetNormalizedRealmName, GetRealmName = savedNorm, savedRealm

    -- Doublons « Gros- » / « Gros-Royaume » : la fiche récente gagne sans perdre ses quêtes ; reroll rattaché.
    local db = {
        chars = {
            ["Gros-Royaume"] = { name = "Gros", level = 26, updatedAt = 10, completed = { 1, 2, 3 }, skills = { { name = "Minage" } } },
            ["Gros-"] = { name = "Gros", level = 28, updatedAt = 20, completed = {}, skills = {} },
            ["Docteur-"] = { name = "Docteur", level = 6, updatedAt = 5, completed = { 47 } },
        },
        journal = { ["Gros-Royaume"] = { { level = 25 } }, ["Gros-"] = { { level = 25 }, { level = 26 } } },
        perso = {},
        etapes = { ta1 = { done = true, at = 3 } },
        richest = 50000,
    }
    ns.MergeBlankRealms(db)
    ns.MigratePerso(db)
    local merged = db.chars["Gros-Royaume"]
    check(db.chars["Gros-"] == nil and merged.level == 28 and #merged.completed == 3 and #merged.skills == 1,
        "doublon de royaume : fiche récente (niv. 28) sans perdre quêtes ni métiers")
    check(db.chars["Docteur-Royaume"] ~= nil and db.chars["Docteur-"] == nil, "reroll sans royaume rattaché au royaume connu")
    check(#db.journal["Gros-Royaume"] == 2 and db.journal["Gros-"] == nil, "journal de niveaux : le plus long gardé")
    check(db.etapes == nil and db.richest == nil and db.perso["Gros-Royaume"].etapes.ta1 ~= nil
        and db.perso["Gros-Royaume"].richest == 50000, "cases et or max du compte migrés vers le perso principal")
    check(db.main == "Gros-Royaume", "perso principal = celui qui a le plus de quêtes")

    -- Place d'une phase par rapport au niveau.
    check(ns.PhaseFit({ range = { 10, 15 } }, 24) == "depassee", "niveau 24 : phase 10-15 dépassée")
    local fit, gap = ns.PhaseFit({ range = { 28, 30 } }, 24)
    check(fit == "tot" and gap == 4, "niveau 24 : phase 28-30 trop tôt de 4 niveaux")
    check(ns.PhaseFit({ range = { 20, 30 } }, 24) == "ok", "niveau 24 : phase 20-30 à ta mesure")

    local savedPhases = ns.plan.phases
    ns.plan.phases = {
        { id = "p1", title = "Comté-du-Nord", range = { 1, 6 }, steps = {
            { id = "s1", label = "Les loups", quests = { 47 } }, { id = "s1b", label = "Les kobolds", quests = { 60 } } } },
        { id = "p2", title = "Elwynn", range = { 20, 26 }, steps = { { id = "s2", label = "Comté-de-l'Or" } } },
        { id = "p3", title = "La Pénombre", range = { 28, 30 }, steps = { { id = "s3", label = "Sombre-Comté" } } },
        { id = "pp", title = "Robe du prêtre", cote = "classe", classe = "PRIEST", range = { 5, 12 }, steps = { { id = "sp", label = "Robe" } } },
        { id = "pd", title = "Test de droiture", cote = "classe", classe = "PALADIN", steps = { { id = "sd", label = "Test" } } },
    }
    local phase = ns.NextStep()
    check(phase and phase.id == "p2", "niveau 24 : Comté-du-Nord dépassée, la route passe à Elwynn (" .. tostring(phase and phase.id) .. ")")

    -- Un reroll : sa route d'après son instantané, ses propres cases.
    ns.db.chars["Docteur-Royaume"] = { name = "Docteur", class = "PRIEST", level = 6, completed = { 47 },
        quests = { { id = 60, title = "Les kobolds" } }, money = 1234, zone = "Forêt d'Elwynn", updatedAt = now - 3600 }
    local doc = ns.Other("Docteur-Royaume")
    local docPhase, docStep = ns.NextStep(doc)
    check(docPhase and docPhase.id == "p1" and docStep.id == "s1b", "reroll prêtre niv. 6 : sa propre étape (" .. tostring(docStep and docStep.id) .. ")")
    check(ns.StepStatus(ns.plan.phases[1].steps[2], doc).progress, "reroll : la quête de son journal compte « en cours »")
    ns.SetManual("s2", true)
    check(ns.StepStatus(ns.plan.phases[2].steps[1]).done and not ns.StepStatus(ns.plan.phases[2].steps[1], doc).done,
        "cases par perso : cochée pour Gros, pas pour le reroll")

    -- La route du paladin : sa quête de classe, pas celle du prêtre ; l'étape en cours manque de niveaux.
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = nil; texts = {}; ns.Render()
    local joined = joinTexts()
    check(joined:find("Test de droiture", 1, true) ~= nil and joined:find("Robe du prêtre", 1, true) == nil,
        "route : quête de classe du paladin seulement")
    check(joined:find("Tu es ici, il te manque 4 niveaux", 1, true) ~= nil, "route : étape en cours trop haute de 4 niveaux")
    check(joined:find("Il te manque 4 niveaux pour cette étape", 1, true) ~= nil, "route : carte de rattrapage")
    check(joined:find("Dépassée", 1, true) ~= nil, "route : phase dépassée signalée")
    check(joined:find("45 % vers le niveau 25", 1, true) ~= nil, "route : XP en direct")

    -- Annonces : rien la première fois, puis phase dépassée et étape suivante quand le niveau monte.
    ns.Perso().lastStep, ns.Perso().lastLevel = nil, nil
    check(#ns.RouteNews() == 0, "annonces : rien à la première lecture")
    local savedLevel = UnitLevel
    UnitLevel = function() return 35 end
    local news = ns.RouteNews()
    UnitLevel = savedLevel
    check(#news == 2 and news[1]:find("« La Pénombre » est derrière toi", 1, true) ~= nil and news[2]:find("route terminée", 1, true) ~= nil,
        "annonces au niveau 35 : phase dépassée puis fin de route (" .. table.concat(news, " / ") .. ")")
    ns.Perso().lastStep, ns.Perso().lastLevel = nil, nil

    -- Profil mule : pas de route.
    ns.SetProfil("mule")
    check(ns.NextStep() == nil, "profil mule : pas d'étape")
    texts = {}; ns.Render()
    check(joinTexts():find("Profil mule", 1, true) ~= nil, "profil mule : l'onglet Route le dit")
    SlashCmdList.CHILLAX("profil route")
    check(ns.Perso().profil == "route", "/chill profil route rend la route")

    -- Onglet Persos : le perso connecté puis le reroll, avec son étape.
    ns.db.ui.tab = "persos"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Prêtre niveau 6", 1, true) ~= nil and joined:find("Les kobolds", 1, true) ~= nil
        and joined:find("vu il y a 1 h 00", 1, true) ~= nil, "persos : reroll, son étape et sa dernière visite")
    check(joined:find("Paladin niveau 24", 1, true) ~= nil and joined:find("connecté", 1, true) ~= nil, "persos : le perso connecté")
    ns.SetProfil("mule", "Docteur-Royaume")
    check(ns.Other("Docteur-Royaume").profil == "mule" and ns.Perso().profil == "route", "persos : profil d'un autre perso réglable")
    -- Une phase sautée avant une phase bouclée est laissée : la route ne revient pas en arrière.
    ns.plan.phases = {
        { id = "b1", title = "Bloquée", range = { 20, 30 }, steps = { { id = "bs1", label = "Dix dynamites" } } },
        { id = "b2", title = "Bouclée", range = { 20, 30 }, steps = { { id = "bs2", label = "Faite" } } },
        { id = "b3", title = "Suite", range = { 20, 30 }, steps = { { id = "bs3", label = "À faire" } } },
    }
    ns.SetManual("bs2", true)
    local behindPhase = ns.NextStep()
    local _, behindStates = ns.LegStates(ns.Me())
    check(behindPhase and behindPhase.id == "b3" and behindStates[ns.plan.phases[1]].behind,
        "phase sautée avant une phase bouclée : laissée, la route continue (" .. tostring(behindPhase and behindPhase.id) .. ")")
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "b1"; texts = {}; ns.Render()
    check(joinTexts():find("Laissée derrière toi", 1, true) ~= nil, "route : phase laissée expliquée")
    ns.db.ui.sel.route = nil

    -- Zone au choix : une alternative prend la place d'une phase, pour un seul perso.
    local savedAlternatives = ns.plan.alternatives
    ns.plan.phases = {
        { id = "z1", title = "Elwynn", range = { 20, 30 }, steps = { { id = "zs1", label = "Faite" } } },
        { id = "zp", title = "Les Paluns", court = "Les Paluns", range = { 20, 30 }, maps = { 1437 }, steps = { { id = "zsp", label = "Menethil", quests = { 900 } } } },
        { id = "z3", title = "Suite", range = { 20, 30 }, steps = { { id = "zs3", label = "Après" } } },
    }
    ns.plan.alternatives = {
        { id = "za", remplace = "zp", court = "Ashenvale", title = "Ashenvale : Astranaar", why = "La forêt elfe.", range = { 20, 30 },
            maps = { 1440 }, steps = { { id = "zsa", label = "Astranaar", quests = { 901 } } } },
        { id = "zg", remplace = "zp", title = "Réservée aux guerriers", classe = "WARRIOR", range = { 20, 30 }, steps = { { id = "zsg", label = "g" } } },
    }
    ns.SetManual("zs1", true)
    check(#ns.ZoneOptions(ns.plan.phases[2]) == 2, "zone au choix : la zone du plan et une alternative (pas celle d'une autre classe)")
    check(#ns.ZoneOptions(ns.plan.phases[1]) == 1, "zone au choix : pas de choix sans alternative")
    local zPhase = ns.NextStep()
    check(zPhase and zPhase.id == "zp", "zone au choix : la route passe par les Paluns par défaut")
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "zp"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Zone au choix", 1, true) ~= nil and joined:find("Ashenvale", 1, true) ~= nil
        and joined:find("zone au choix", 1, true) ~= nil and joined:find("Réservée aux guerriers", 1, true) == nil,
        "zone au choix : boutons dans le détail et mention sur la route")
    local clicked = false
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.text and f.text.text == "Ashenvale" and f.scripts.OnClick then
            f.scripts.OnClick(f); clicked = true; break
        end
    end
    check(clicked, "zone au choix : bouton Ashenvale cliquable")
    zPhase = ns.NextStep()
    check(zPhase and zPhase.id == "za" and ns.Perso().zones.zp == "za", "zone au choix : Ashenvale remplace les Paluns sur la route")
    check(ns.Legs(ns.Me())[2].id == "za" and #ns.Legs(ns.Me()) == 3, "zone au choix : même place sur le trajet")
    texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Ashenvale : Astranaar", 1, true) ~= nil and joined:find("Sur ta route", 1, true) ~= nil,
        "zone au choix : le détail suit la zone choisie")
    ns.db.ui.sel.route = "zp"; texts = {}; ns.Render()
    check(joinTexts():find("Ashenvale : Astranaar", 1, true) ~= nil, "zone au choix : la sélection suit le créneau")
    ns.db.chars["Docteur-Royaume"] = ns.db.chars["Docteur-Royaume"] or { name = "Docteur", class = "PRIEST", level = 24, completed = {}, quests = {} }
    local docLeg = ns.Legs(ns.Other("Docteur-Royaume"))[2]
    check(docLeg and docLeg.id == "zp", "zone au choix : le reroll garde sa propre route (" .. tostring(docLeg and docLeg.id) .. ")")
    ns.SetZone("zp", "zg")
    check(ns.NextStep().id == "zp", "zone au choix : une alternative d'une autre classe est ignorée")
    ns.SetZone("zp", "za")
    ns.SetZone("zp", "zp")
    check(ns.Perso().zones.zp == nil and ns.NextStep().id == "zp", "zone au choix : retour à la zone du plan")
    ns.Perso().zones = { zp = "disparue" }
    check(ns.NextStep().id == "zp", "zone au choix : une alternative retirée du plan rend la zone d'origine")
    ns.Perso().zones = nil
    ns.db.ui.sel.route = nil

    -- Une zone peut remplacer plusieurs phases : elle prend la place de la première et retire ailleurs
    -- les étapes ou les quêtes qui dépendaient des phases remplacées.
    ns.plan.phases = {
        { id = "m1", title = "Début", range = { 20, 30 }, steps = { { id = "ms1", label = "Faite" } } },
        { id = "m2", title = "Ville", range = { 20, 30 }, steps = { { id = "ms2", label = "Ville" } } },
        { id = "m3", title = "Comté", range = { 20, 30 }, steps = { { id = "ms3", label = "Comté" } } },
        { id = "m4", title = "Pénombre", range = { 20, 30 }, steps = { { id = "ms4", label = "Pénombre" } } },
        { id = "m5", title = "Retour", range = { 20, 30 }, steps = { { id = "ms5", label = "Retour" } } },
        { id = "m6", title = "Suite", range = { 24, 28 }, maps = { 1436 }, steps = {
            { id = "ms6a", label = "Suite défias", quests = { 910 } },
            { id = "ms6b", label = "Mélange", quests = { 911, 912 } },
            { id = "ms6c", label = "Filons du coin", metier = "Minage" },
            { id = "ms6d", label = "Réservée paladin", classe = "PALADIN" },
        } },
        { id = "mg", cote = "groupe", title = "Les Mortemines en groupe", range = { 24, 28 }, maps = { 1436 }, steps = { { id = "msg", label = "VanCleef" } } },
        { id = "mg2", cote = "groupe", title = "Le Monastère en groupe", range = { 32, 42 }, steps = { { id = "msg2", label = "Hérode" } } },
    }
    ns.plan.alternatives = {
        { id = "mo", remplace = { "m2", "m3", "m5" }, retire = { "ms6a", 912 }, court = "Sombrivage", title = "Sombrivage : Auberdine",
            range = { 20, 30 }, steps = { { id = "mso", label = "Auberdine" } } },
        { id = "mx", remplace = { "m5", "m6" }, court = "Ailleurs", title = "Ailleurs : la côte", range = { 20, 30 }, steps = { { id = "msx", label = "Côte" } } },
    }
    ns.SetManual("ms1", true)
    check(#ns.ZoneOptions(ns.plan.phases[3]) == 2 and #ns.ZoneOptions(ns.plan.phases[5]) == 3,
        "plusieurs phases : l'alternative est proposée sur chaque phase qu'elle remplace")
    local function legIds(who)
        local ids = {}
        for _, leg in ipairs(ns.Legs(who or ns.Me())) do table.insert(ids, leg.id) end
        return table.concat(ids, ",")
    end
    check(legIds() == "m1,m2,m3,m4,m5,m6", "plusieurs phases : route du plan par défaut")
    ns.SetZone("m3", "mo")
    check(ns.Perso().zones.m2 == "mo" and legIds() == "m1,mo,m4,m6",
        "plusieurs phases : Sombrivage à la place de la première, les autres sortent (" .. legIds() .. ")")
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "m5"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Sombrivage : Auberdine", 1, true) ~= nil and joined:find("Route du plan", 1, true) ~= nil
        and joined:find("Sur ta route à la place de", 1, true) ~= nil,
        "plusieurs phases : une phase remplacée ouvre la zone choisie, avec un retour « Route du plan »")
    -- Retraits : l'étape défias disparaît, la quête 912 sort de son étape ; métier et classe filtrent.
    local suite = ns.plan.phases[6]
    local status = ns.PhaseStatus(suite, ns.Me())
    check(status.statuses[1].hidden and not status.statuses[2].hidden and status.total == 3,
        "retire : étape retirée masquée, non comptée (" .. tostring(status.total) .. ")")
    local mixed = ns.StepQuests(suite.steps[2])
    check(#mixed == 1 and mixed[1] == 911, "retire : une quête retirée sort de son étape")
    local docStatus = ns.PhaseStatus(suite, ns.Other("Docteur-Royaume"))
    check(not docStatus.statuses[1].hidden and docStatus.statuses[3].hidden and docStatus.statuses[4].hidden and docStatus.total == 2,
        "étapes de métier et de classe : masquées pour un prêtre sans Minage, le reroll garde la suite défias")
    ns.db.ui.sel.route = "m6"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Suite défias", 1, true) == nil and joined:find("Filons du coin", 1, true) ~= nil
        and joined:find("Réservée paladin", 1, true) ~= nil, "retire : le détail n'affiche plus l'étape retirée")
    -- Donjons : pas dans le trajet, mais le moment idéal est dit des deux côtés.
    local moment, target = ns.DungeonMoment(ns.plan.phases[7], ns.Legs(ns.Me()))
    check(moment and moment.id == "m6" and target == 26, "donjon : les Mortemines tombent pendant la Suite, vers le niveau 26")
    check(joined:find("Bon moment pour un donjon", 1, true) ~= nil and joined:find("Les Mortemines", 1, true) ~= nil,
        "donjon : l'étape annonce le donjon du moment")
    ns.db.ui.sel.route = "mg"; texts = {}; ns.Render()
    joined = joinTexts()
    check(joined:find("Moment idéal : vers le niveau 26", 1, true) ~= nil, "donjon : le détail du donjon dit son moment idéal")
    check(joined:find("donjon : Les Mortemines", 1, true) ~= nil, "donjon : mention sur l'étape dans la route")
    -- Une alternative qui chevauche la première la remplace, sans laisser de phase en double.
    ns.SetZone("m5", "mx")
    check(ns.Perso().zones.m2 == nil and ns.Perso().zones.m5 == "mx" and legIds() == "m1,m2,m3,m4,mx",
        "plusieurs phases : une zone qui chevauche efface l'autre (" .. legIds() .. ")")
    ns.SetZone("m3", "mo")
    local planButton = false
    ns.db.ui.sel.route = "mo"; texts = {}; ns.Render()
    for _, f in ipairs(frames) do
        if f.kind == "Button" and f.shown and f.text and f.text.text == "Route du plan" and f.scripts.OnClick then
            f.scripts.OnClick(f); planButton = true; break
        end
    end
    check(planButton and next(ns.Perso().zones or {}) == nil and legIds() == "m1,m2,m3,m4,m5,m6",
        "plusieurs phases : « Route du plan » rend toutes les phases (" .. legIds() .. ")")
    ns.Perso().zones = nil
    ns.db.ui.sel.route = nil
    ns.plan.alternatives = savedAlternatives

    ns.db.perso["Docteur-Royaume"] = nil
    ns.db.chars["Docteur-Royaume"] = nil
    ns.plan.phases = savedPhases

    -- Métiers et talents du perso : ni ceux d'une autre classe, ni ceux qu'il n'a pas appris.
    table.insert(ns.plan.objectifs, { id = "priere", titre = "Prière", classe = "PRIEST", paliers = {} })
    local shown, notLearned = ns.Objectifs()
    local ids = {}
    for _, objectif in ipairs(shown) do ids[objectif.id] = true end
    check(not ids.priere and ids.minage and ids.monture, "objectifs : pas ceux d'une autre classe")
    check(#notLearned == 1 and notLearned[1].id == "secourisme", "objectifs : Secourisme pas appris, mis de côté")
    table.remove(ns.plan.objectifs)
    local savedTalentClass, savedTalentOrders = ns.plan.talentClasse, ns.plan.talentOrders
    local savedPaladinBuild = ns.TALENT_BUILDS.PALADIN
    ns.plan.talentOrders, ns.TALENT_BUILDS.PALADIN = nil, nil
    ns.plan.talentClasse = "PRIEST"
    check(ns.NextTalent() == nil, "talents : l'ordre d'une autre classe ne s'affiche pas")
    ns.plan.talentClasse, ns.plan.talentOrders, ns.TALENT_BUILDS.PALADIN = savedTalentClass, savedTalentOrders, savedPaladinBuild
    check(ns.NextTalentFor({ key = "Warlock-R", class = "WARLOCK", level = 24 }) == nil,
        "talents : aucune suggestion pour une classe sans ordre")

    -- XP à rendre (API du jeu) et prochain cap d'or.
    GetQuestLogRewardXP = function(id) return id == 19 and 1450 or 800 end
    local xpState = ns.XPState()
    check(xpState.ready == 1450 and xpState.readyCount == 1 and xpState.pending == 800, "XP : 1450 à rendre, 800 en cours")
    GetQuestLogRewardXP = nil
    table.insert(ns.plan.objectifs, { id = "bourse", titre = "Bourse", cibleOr = 150, paliers = {
        { id = "bourse-1", type = "or", label = "1 po", po = 1 }, { id = "bourse-10", type = "or", label = "10 po", po = 10 } } })
    local gold = ns.GoldState()
    check(gold.goal and gold.goal.label == "10 po" and gold.session == 0, "or : prochain cap 10 po (1 po déjà eu)")
    table.remove(ns.plan.objectifs)
end

-- Redimensionnement puis déconnexion.
panel:SetSize(1200, 800)
runTimers()
SlashCmdList.CHILLAX("reset")
fire("PLAYER_LOGOUT")
local snap = ns.db.chars["Gros-Royaume"]
print("Instantané :", snap and snap.level, snap and #snap.skills, "métiers")
-- Au login, les API répondent vide un instant : l'instantané garde les métiers et quêtes connus.
if MODE ~= "real" then
    local knownSkills, knownDone = #snap.skills, #snap.completed
    local savedLines = skillLines
    skillLines = {}
    C_QuestLog.GetAllCompletedQuestIDs, C_QuestLog.savedAll = function() return {} end, C_QuestLog.GetAllCompletedQuestIDs
    ns.Snapshot()
    local after = ns.db.chars["Gros-Royaume"]
    check(knownSkills > 0 and #after.skills == knownSkills, "instantané : métiers vides au login → on garde les " .. knownSkills .. " connus")
    check(knownDone > 0 and #after.completed == knownDone, "instantané : quêtes terminées vides → on garde les " .. knownDone .. " connues")
    skillLines = savedLines
    C_QuestLog.GetAllCompletedQuestIDs = C_QuestLog.savedAll
    -- À la déconnexion, Forever répond 0 pour l'XP max et l'or : on garde les valeurs vues en jouant.
    local savedMax, savedMoney = UnitXPMax, GetMoney
    UnitXPMax, GetMoney = function() return 0 end, function() return 0 end
    fire("PLAYER_LOGOUT")
    local out = ns.db.chars["Gros-Royaume"]
    check(out.xpMax == 20000 and out.xp == 9000 and out.money == 37222,
        "déconnexion : XP et or gardés (" .. tostring(out.xp) .. "/" .. tostring(out.xpMax) .. ", " .. tostring(out.money) .. ")")
    UnitXPMax, GetMoney = savedMax, savedMoney
end
-- Ultra fast : une seconde route, réglée par perso, qui rend la main à la route normale à sa cible.
if MODE ~= "real" then
    local savedPhases, savedRapide, savedLevel = ns.plan.phases, ns.plan.rapide, UnitLevel
    local savedFlag, savedSel = C_QuestLog.IsQuestFlaggedCompleted, ns.db.ui.sel.route
    local done = {}
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
    local level = 24
    UnitLevel = function() return level end
    ns.plan.phases = {
        { id = "n1", title = "Normale un", range = { 20, 24 }, steps = { { id = "ns1", label = "Normale un" } } },
        { id = "n2", title = "Normale deux", range = { 24, 27 }, steps = { { id = "ns2", label = "Normale deux" } } },
        { id = "n3", title = "Normale trois", range = { 27, 30 }, steps = { { id = "ns3", label = "Normale trois" } } },
        { id = "nc", cote = "classe", classe = "PALADIN", title = "Quête de classe", steps = { { id = "nsc", label = "Classe" } } },
    }
    ns.plan.rapide = {
        { id = "r1", rapide = true, title = "Rapide un", range = { 20, 24 }, trajet = "Bateau du port pour Auberdine.", steps = {
            { id = "rs1", label = "Hub : 5 quêtes", quests = { 801, 802, 803, 804, 805 }, marge = 1 } } },
        { id = "r2", rapide = true, title = "Rapide deux", range = { 24, 30 }, steps = { { id = "rs2", label = "Hub deux" } } },
    }
    ns.Perso().rapide = nil
    local function legIds(who)
        local ids = {}
        for _, leg in ipairs(ns.Legs(who or ns.Me())) do table.insert(ids, leg.id) end
        return table.concat(ids, ",")
    end
    check(not ns.FastActive() and legIds() == "n1,n2,n3" and ns.FastHandoff() == nil, "ultra fast : décoché, la route normale")
    ns.SetFast(true)
    check(ns.FastActive() and legIds() == "r1,r2", "ultra fast : coché, la route rapide prend le trajet (" .. legIds() .. ")")
    local sides = 0
    for _, phase in ipairs(ns.RoutePhases()) do if phase.cote then sides = sides + 1 end end
    check(sides == 1, "ultra fast : les quêtes de classe restent à côté")
    check(ns.NextStep().id == "r1", "ultra fast : la prochaine étape est sur la route rapide")
    -- Marge : quatre quêtes sur cinq valident le hub, trois non.
    done = { [801] = true, [802] = true, [803] = true }
    check(not ns.StepStatus(ns.plan.rapide[1].steps[1]).done, "ultra fast : 3 quêtes sur 5, le hub reste à faire")
    done[804] = true
    local hub = ns.StepStatus(ns.plan.rapide[1].steps[1])
    check(hub.done and hub.auto and ns.NextStep().id == "r2", "ultra fast : 4 sur 5 suffisent (marge 1), la route avance")
    done = {}
    -- Tranches : la route rapide quitte une zone deux niveaux après sa tranche, la normale quatre.
    check(ns.PhaseFit(ns.plan.rapide[1], 27) == "depassee" and ns.PhaseFit(ns.plan.phases[1], 27) == "ok",
        "ultra fast : une zone rapide est dépassée plus tôt")
    -- Rendu : la case, le trajet de la zone, le sous-titre.
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "n2"; texts = {}; ns.Render()
    local joined = joinTexts()
    check(joined:find("Ultra fast", 1, true) ~= nil and joined:find("Jusqu'au niveau 60", 1, true) ~= nil,
        "ultra fast : la case et sa cible dans la route")
    check(joined:find("Pour y aller", 1, true) ~= nil and joined:find("Bateau du port pour Auberdine", 1, true) ~= nil,
        "ultra fast : une sélection de l'autre route retombe sur l'étape en cours, avec son trajet")
    -- Cible : au niveau 25, le mode s'arrête et la route normale reprend là, sans revenir en arrière.
    ns.SetFastTarget(25)
    check(ns.FastActive() and ns.FastSettings().cible == 25, "ultra fast : cible au niveau 25")
    level = 25
    check(not ns.FastActive() and ns.FastHandoff() == 25 and legIds() == "n1,n2,n3", "ultra fast : cible atteinte, route normale")
    local _, states = ns.LegStates(ns.Me())
    check(states[ns.plan.phases[1]].relayed and not states[ns.plan.phases[2]].relayed and ns.NextStep().id == "n2",
        "ultra fast : les phases sous la cible sont passées, la route reprend à la suivante")
    ns.Perso().lastStep, ns.Perso().lastLevel = "r1/rs1", 24
    local news = ns.RouteNews()
    local announced = false
    for _, line in ipairs(news) do if line:find("fin de l'Ultra fast", 1, true) then announced = true end end
    check(announced, "ultra fast : la fin est annoncée dans le chat")
    announced = false
    for _, line in ipairs(ns.RouteNews()) do if line:find("fin de l'Ultra fast", 1, true) then announced = true end end
    check(not announced, "ultra fast : annoncée une seule fois")
    ns.db.ui.sel.route = "n1"; texts = {}; ns.Render()
    check(joinTexts():find("Passée en Ultra fast", 1, true) ~= nil, "ultra fast : la phase sautée le dit")
    -- Décocher en route : la route normale reprend au niveau où tu l'as quitté.
    ns.SetFastTarget(nil)
    check(ns.FastActive(), "ultra fast : sans cible, le mode reprend")
    level = 28
    ns.SetFast(false)
    check(not ns.FastActive() and ns.FastHandoff() == 28 and ns.NextStep().id == "n3", "ultra fast : décoché au niveau 28, reprise à la phase 27-30")
    -- Commande et autre perso.
    SlashCmdList.CHILLAX("rapide 30")
    check(ns.FastActive() and ns.FastSettings().cible == 30, "/chill rapide 30 : coché jusqu'au niveau 30")
    SlashCmdList.CHILLAX("rapide off")
    check(not ns.FastActive(), "/chill rapide off : route normale")
    ns.db.chars["Docteur-Royaume"] = { name = "Docteur", class = "PRIEST", level = 12, completed = {}, quests = {} }
    ns.SetFast(true, "Docteur-Royaume")
    local doc = ns.Other("Docteur-Royaume")
    check(ns.FastActive(doc) and not ns.FastActive() and legIds(doc) == "r1,r2", "ultra fast : réglé pour le reroll seulement")
    ns.db.ui.tab = "persos"; texts = {}; ns.Render()
    check(joinTexts():find("jusqu'à 60", 1, true) ~= nil, "ultra fast : l'onglet Persos le montre")
    ns.db.chars["Docteur-Royaume"], ns.db.perso["Docteur-Royaume"] = nil, nil
    ns.Perso().rapide, ns.Perso().lastStep, ns.Perso().lastLevel = nil, nil, nil
    ns.plan.phases, ns.plan.rapide, UnitLevel = savedPhases, savedRapide, savedLevel
    C_QuestLog.IsQuestFlaggedCompleted, ns.db.ui.sel.route, ns.db.ui.tab = savedFlag, savedSel, "route"
end
-- Guidage Ultra fast : prendre / faire / rendre dans l'ordre le plus court, flèche, suivi Questie caché.
if MODE ~= "real" then
    local saved = {
        phases = ns.plan.phases, rapide = ns.plan.rapide, level = UnitLevel, sel = ns.db.ui.sel.route,
        getQuest = fakeDB.GetQuest, npc = fakeDB.QueryNPCSingle, import = QuestieLoader.ImportModule,
        flag = C_QuestLog.IsQuestFlaggedCompleted, num = C_QuestLog.GetNumQuestLogEntries, info = C_QuestLog.GetInfo,
        objectives = C_QuestLog.GetQuestObjectives, complete = C_QuestLog.IsComplete, index = C_QuestLog.GetLogIndexForQuestID,
        position = C_Map.GetPlayerMapPosition, size = C_Map.GetMapWorldSize, facing = GetPlayerFacing,
    }
    UnitLevel = function() return 24 end
    C_QuestLog.IsQuestFlaggedCompleted = function() return false end
    -- Le hub : 901 finie (à rendre), 902 en cours (loups), 903 à prendre, 904 pas encore prenable.
    local QUESTS = {
        [901] = { npc = 9001, objectives = {} },
        [902] = { npc = 9001, objectives = { { Type = "monster", Id = 9100 } } },
        [903] = { npc = 9002, objectives = { { Type = "item", Id = 9300 } } },
        [904] = { npc = 9002, objectives = {} },
    }
    fakeDB.GetQuest = function(id)
        local q = QUESTS[id]
        if not q then return saved.getQuest(id) end
        return { name = "Quête " .. id, questLevel = 22, requiredLevel = 20, zoneOrSort = 10,
            Starts = { NPC = q.npc and { q.npc } or nil, GameObject = q.object and { q.object } or nil },
            Finisher = { NPC = { q.npc or 9001 } }, ObjectiveData = q.objectives }
    end
    local SPAWNS = {
        [9001] = { [10] = { { 51, 50 } } }, [9002] = { [10] = { { 49, 51 } } },
        [9100] = { [10] = { { 70, 20 }, { 55, 55 } } }, [9400] = { [10] = { { 30, 80 } } },
    }
    fakeDB.QueryNPCSingle = function(id, field)
        if not SPAWNS[id] then return saved.npc(id, field) end
        return field == "spawns" and SPAWNS[id] or ("PNJ " .. id)
    end
    fakeDB.QueryItemSingle = function(id, field) if id == 9300 and field == "npcDrops" then return { 9400 } end end
    fakeDB.QueryObjectSingle = function() return nil end
    local questieFrame = CreateFrame("Frame", "Questie_BaseFrame")
    local trackerUpdates = 0
    QuestieLoader.ImportModule = function(self, name)
        if name == "AvailableQuests" then return { __availableQuests = { [903] = true } } end
        if name == "QuestieTracker" then
            return { Update = function() trackerUpdates = trackerUpdates + 1; questieFrame:Show() end }
        end
        return saved.import(self, name)
    end
    local fastLog = {
        { title = "Bois", isHeader = true },
        { title = "Quête 901", questID = 901, level = 22 },
        { title = "Quête 902", questID = 902, level = 22 },
    }
    local wolvesDone = false
    C_QuestLog.GetNumQuestLogEntries = function() return #fastLog end
    C_QuestLog.GetInfo = function(i) return fastLog[i] end
    C_QuestLog.GetQuestObjectives = function(id)
        if id == 902 then return { { text = "Loup tué : 3/8", finished = wolvesDone } } end
        return {}
    end
    C_QuestLog.IsComplete = function(id) return id == 901 end
    C_QuestLog.GetLogIndexForQuestID = function(id) return (id == 901 or id == 902) and 1 or nil end
    -- Tu es au camp (50, 50), face au nord, sur une carte de 3000 x 2000 mètres.
    local spot = { x = 50, y = 50 }
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return spot.x / 100, spot.y / 100 end } end
    C_Map.GetMapWorldSize = function() return 3000, 2000 end
    GetPlayerFacing = function() return 0 end
    ns.plan.phases = { { id = "n1", title = "Normale", range = { 20, 30 }, steps = { { id = "ns1", label = "Normale" } } } }
    ns.plan.rapide = { { id = "g1", rapide = true, title = "Guidage", range = { 20, 30 }, maps = { 1431 }, steps = {
        { id = "gs1", label = "Camp : 4 quêtes", quests = { 901, 902, 903, 904 },
            ou = { { zone = "Bois", map = 1431, x = 50, y = 50, nom = "Camp" } } } } } }
    ns.Perso().rapide = nil
    ns.SetFast(true)

    local hub = ns.HubGestures()
    local kinds = {}
    for _, gesture in ipairs(hub and hub.gestures or {}) do table.insert(kinds, gesture.kind .. gesture.quest) end
    check(hub and #hub.gestures == 3 and #hub.current == 2,
        "guidage : rendre 901, faire 902, prendre 903 ; 904 pas encore prenable (" .. table.concat(kinds, ",") .. ")")
    local first = ns.PickGesture(hub.gestures, ns.PlayerSpot())
    check(first and first.kind == "prendre" and first.quest == 903, "guidage : on prend d'abord ce qui est à portée")
    local order = {}
    for _, item in ipairs(ns.GestureTour(hub, ns.PlayerSpot())) do table.insert(order, item.gesture.kind .. item.gesture.quest) end
    local tour = table.concat(order, ",")
    check(tour == "prendre903,rendre901,faire902,rendre902,faire903,rendre903",
        "guidage : prendre, rendre au camp, objectif le plus proche, retour, puis le plus loin (" .. tour .. ")")
    check(#ns.Questie.ObjectivePoints(903, 1431) == 1, "guidage : un objet à ramasser pointe vers le PNJ qui le lâche")
    -- Lieu à atteindre (« event ») et escorte : Questie donne des coordonnées, ou la fin attend chez le finisseur.
    QUESTS[905] = { npc = 9002, objectives = { { Type = "event", Text = "Explore the tower", Coordinates = { [10] = { { 40, 60 } } } } } }
    QUESTS[906] = { npc = 9001, objectives = { { Type = "event", Text = "Escort Kerlonian Evershade to Maestra's Post",
        Coordinates = { [331] = { { 27.2, 35.4 } } } } } }
    QUESTS[907] = { npc = 9001, objectives = { { Type = "event", Text = "Explore the far ruins", Coordinates = { [331] = { { 10, 10 } } } } } }
    local towerPoints = ns.Questie.ObjectivePoints(905, 1431)
    local escortPoints = ns.Questie.ObjectivePoints(906, 1431)
    check(#towerPoints == 1 and towerPoints[1].x == 40 and towerPoints[1].y == 60, "guidage : un lieu à atteindre pointe sur ses coordonnées")
    check(#escortPoints == 1 and escortPoints[1].x == 51 and escortPoints[1].y == 50,
        "guidage : escorte sans arrivée sur la carte → la flèche vise celui qui la termine")
    check(#ns.Questie.ObjectivePoints(907, 1431) == 0, "guidage : un lieu d'une autre carte ne vise pas le finisseur")
    QUESTS[905], QUESTS[906], QUESTS[907] = nil, nil, nil
    wolvesDone = true
    check(#ns.Questie.ObjectivePoints(902, 1431) == 0, "guidage : un objectif rempli ne pointe plus")
    wolvesDone = false
    -- Flèche : face au nord, une cible à l'est est à droite (-pi/2) ; face à l'ouest, le nord aussi.
    check(math.abs(ns.ArrowAngle(15, 0, 0) + math.pi / 2) < 1e-6 and math.abs(ns.ArrowAngle(0, -10, math.pi / 2) + math.pi / 2) < 1e-6
        and math.abs(ns.ArrowAngle(0, -10, 0)) < 1e-6, "guidage : la flèche tourne avec toi")
    -- Le cadre : le geste, la distance en mètres, le hub ; le suivi Questie disparaît.
    texts = {}
    ns.GuideRefresh()
    local guideJoined = joinTexts()
    check(_G.ChillaxGuide and _G.ChillaxGuide:IsShown() and guideJoined:find("PRENDRE", 1, true) ~= nil
        and guideJoined:find("Quête 903", 1, true) ~= nil and guideJoined:find("35 m", 1, true) ~= nil
        and guideJoined:find("hub 0/4", 1, true) ~= nil, "guidage : le cadre dit quoi, où et à combien")
    check(guideJoined:find("à rendre", 1, true) ~= nil and guideJoined:find("3/8", 1, true) ~= nil,
        "guidage : les quêtes en cours du hub, comme un suivi")
    do
        local active, hint, scene = ns.ActiveBonus, ns.BonusHint, nil
        local offerOf, accept, dismiss, stop = ns.DetourOffer, ns.AcceptDetour, ns.DismissDetour, ns.StopDetour
        local offered, acted = nil, {}
        ns.DetourOffer = function() return offered end
        ns.AcceptDetour = function(o) acted[#acted + 1] = "oui:" .. o.kind end
        ns.DismissDetour = function(o) acted[#acted + 1] = "non:" .. o.kind end
        ns.StopDetour = function() acted[#acted + 1] = "fin" end
        ns.ActiveBonus = function() return { { id = "onyxia", label = "Onyxia", left = 6120 }, { id = "repas", label = "Repas", left = 540 } } end
        texts = {}; ns.GuidePick()
        check(joinTexts():find("Onyxia 1 h 42 · Repas 9 min", 1, true) ~= nil, "guidage : les bonus actifs au bas du cadre")
        ns.BonusHint = function(s) scene = s return "Mange avant : Plat" end
        texts = {}; ns.GuidePick()
        local shown = joinTexts()
        check(shown:find("Mange avant : Plat", 1, true) ~= nil and shown:find("Onyxia 1 h 42", 1, true) == nil and scene.travel == false,
            "guidage : le conseil du moment prend la ligne")
        ns.SetBonus(false); texts = {}; ns.GuidePick()
        check(joinTexts():find("Mange avant", 1, true) == nil, "guidage : /chill bonus off vide la ligne")
        local lineButton = _G.ChillaxGuideDetour
        check(not lineButton:IsShown(), "détour : sans proposition, la ligne ne se clique pas")
        offered = { kind = "quete", text = "Détour ? Robe · Serres", details = { "Robe, mieux que Vieille robe" } }
        texts = {}; ns.GuidePick()
        check(lineButton:IsShown() and joinTexts():find("Détour ? Robe · Serres", 1, true) ~= nil, "détour : proposé au bas du cadre")
        lineButton:GetScript("OnClick")(lineButton, "LeftButton")
        lineButton:GetScript("OnClick")(lineButton, "RightButton")
        texts = {}; lineButton:GetScript("OnEnter")(lineButton)
        ns.SetBonus(true); ns.BonusHint = function() return nil end
        offered = { kind = "equipement", text = "Équipement faible : baguette", details = {} }
        texts = {}; ns.GuidePick()
        check(not lineButton:IsShown() and joinTexts():find("Onyxia 1 h 42", 1, true) ~= nil, "équipement : ne cache pas les bonus actifs")
        -- En détour : la raison prend la ligne, le titre dit DÉTOUR, le clic droit rend la route.
        local gestures = ns.HubGestures
        ns.HubGestures = function(...)
            local hub = gestures(...)
            hub.detour, hub.gestures = true, { hub.gestures[1] }
            hub.gestures[1].why = "Robe, mieux que Vieille robe"
            return hub
        end
        texts = {}; ns.GuideRefresh()
        local onDetour = joinTexts()
        check(onDetour:find("Pourquoi : ", 1, true) ~= nil and onDetour:find("mieux que Vieille robe", 1, true) ~= nil
            and onDetour:find("DÉTOUR · ", 1, true) ~= nil and onDetour:find("Onyxia", 1, true) == nil,
            "détour : le cadre dit que c'en est un, et pourquoi")
        lineButton:GetScript("OnClick")(lineButton, "RightButton")
        check(table.concat(acted, " ") == "oui:quete non:quete fin", "détour : clic y va, clic droit écarte ou reprend la route")
        ns.HubGestures = gestures
        ns.DetourOffer, ns.AcceptDetour, ns.DismissDetour, ns.StopDetour = offerOf, accept, dismiss, stop
        ns.BonusHint = hint; ns.SetBonus(false); ns.GuideRefresh()
        ns.SetBonus(true)
        ns.ActiveBonus, ns.BonusHint = active, hint
    end
    check(not questieFrame:IsShown() and ns.QuestieHidden(), "guidage : le suivi Questie est caché")
    questieFrame:Show()
    check(not questieFrame:IsShown(), "guidage : Questie qui se remontre est recaché")
    -- Valeurs secrètes de Forever (combat, instance) : de type « number », mais tout calcul lève une erreur.
    local refuse = function() error("attempt to perform arithmetic on a secret number value") end
    local SECRET = setmetatable({}, { __lt = refuse, __le = refuse, __sub = refuse, __add = refuse, __mul = refuse,
        __div = refuse, __unm = refuse })
    local realType, savedIsSecret, savedFacing, savedPosition = type, issecretvalue, GetPlayerFacing, C_Map.GetPlayerMapPosition
    issecretvalue = function(value) return value == SECRET end
    type = function(value) if value == SECRET then return "number" end return realType(value) end
    GetPlayerFacing = function() return SECRET end
    texts = {}
    local okFacing = pcall(ns.GuideArrow)
    local facingJoined = joinTexts()
    C_Map.GetPlayerMapPosition = function() return { GetXY = function() return SECRET, SECRET end } end
    texts = {}
    local okSpot = pcall(ns.GuideArrow)
    local spotJoined = joinTexts()
    type, issecretvalue, GetPlayerFacing, C_Map.GetPlayerMapPosition = realType, savedIsSecret, savedFacing, savedPosition
    check(okFacing and facingJoined:find("35 m", 1, true) ~= nil,
        "guidage : orientation secrète → flèche cachée sans erreur, distance gardée")
    check(okSpot and spotJoined:find("position masquée", 1, true) ~= nil,
        "guidage : position secrète → le cadre le dit au lieu d'une erreur à chaque image")
    -- Objets de quête à utiliser : le suivi Questie est caché, les boutons viennent contre le cadre.
    itemDB[13536] = { "Corne de l'éveil", 1, 12, 0, 0 }
    itemDB[9500] = { "Totem de piste", 1, 0, 0, 0 }
    itemDB[9300] = { "Croc de loup", 1, 12, 0, 0 }
    local bag0 = bagContents[0]
    table.insert(bag0, { 9300, 3 }); table.insert(bag0, { 13536, 1 }); table.insert(bag0, { 9500, 2 })
    local savedIndex = C_QuestLog.GetLogIndexForQuestID
    C_QuestLog.GetLogIndexForQuestID = function(id) return ({ [901] = 1, [902] = 2 })[id] end
    GetQuestLogSpecialItemInfo = function(index) if index == 2 then return "|Hitem:9500|h[Totem de piste]|h" end end
    GetItemSpell = function(id) return ({ [13536] = "Réveil", [9500] = "Pister" })[id] end
    fire("BAG_UPDATE", 0); runTimers()
    local shownItems = {}
    for _, item in ipairs(ns.QuestItemsShown()) do table.insert(shownItems, item.id .. "/" .. tostring(item.quest)) end
    local first = _G.ChillaxQuestItem1
    check(table.concat(shownItems, ",") == "9500/902,13536/nil" and first and first.template == "SecureActionButtonTemplate"
        and first:GetAttribute("type") == "item" and first:GetAttribute("item") == "item:9500" and first.parent == UIParent,
        "objets de quête : celui de la quête d'abord, puis le cor du sac ; pas le croc sans effet (" .. table.concat(shownItems, ",") .. ")")
    -- En combat, le jeu interdit de toucher aux boutons : le changement attend la fin du combat.
    InCombatLockdown = function() return true end
    _G.ChillaxGuide:Hide()
    ns.QuestItemsUpdate(nil, _G.ChillaxGuide)
    local duringFight = #ns.QuestItemsShown()
    InCombatLockdown = function() return false end
    fire("PLAYER_REGEN_ENABLED")
    check(duringFight == 2 and #ns.QuestItemsShown() == 0, "objets de quête : rien ne bouge en combat, rangés après")
    _G.ChillaxGuide:Show()
    table.remove(bag0); table.remove(bag0); table.remove(bag0)
    C_QuestLog.GetLogIndexForQuestID, GetQuestLogSpecialItemInfo, GetItemSpell = savedIndex, nil, nil
    fire("BAG_UPDATE", 0)
    -- Onglet Route : la tournée et les réglages.
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = nil; texts = {}; ns.Render()
    local routeJoined = joinTexts()
    check(routeJoined:find("Dans l'ordre", 1, true) ~= nil and routeJoined:find("1. Prendre", 1, true) ~= nil
        and routeJoined:find("Flèche de guidage", 1, true) ~= nil, "guidage : la tournée et ses réglages dans l'onglet Route")
    -- Parti du camp vers les loups : plus rien à portée à prendre ou rendre, la flèche suit l'objectif proche.
    spot.x, spot.y = 60, 52
    texts = {}
    ns.GuidePick()
    local walking = joinTexts()
    check(walking:find("FAIRE", 1, true) ~= nil and walking:find("Quête 902", 1, true) ~= nil,
        "guidage : le geste se recalcule depuis ta position (" .. walking:sub(1, 60) .. ")")
    check(walking:find("Loup tué : 3/8", 1, true) ~= nil, "guidage : le cadre dit quel objectif la flèche vise")
    -- Sur place, l'icône du geste remplace la flèche ; en repartant, la flèche revient.
    local function guideIcons()
        local arrowShown, here
        for _, w in ipairs(frames) do
            local path = w.kind == "Texture" and type(w.texture) == "string" and w.texture or ""
            if path:find("Media\\fleche", 1, true) then arrowShown = w:IsShown() end
            if path:find("Media\\ici-", 1, true) and w:IsShown() then here = path:match("ici%-(%a+)$") end
        end
        return arrowShown, here
    end
    local farArrow, farIcon = guideIcons()
    spot.x, spot.y = 55.7, 55.7 -- sur le loup, hors de portée du camp
    ns.GuidePick()
    local wolfArrow, wolfIcon = guideIcons()
    spot.x, spot.y = 49, 51
    ns.GuidePick()
    local giverArrow, giverIcon = guideIcons()
    spot.x, spot.y = 60, 52
    ns.GuidePick()
    local backArrow, backIcon = guideIcons()
    check(farArrow and not farIcon and backArrow and not backIcon, "guidage : loin de la cible, la flèche seule")
    check(not wolfArrow and wolfIcon == "tuer", "guidage : sur les loups, les épées à la place de la flèche (" .. tostring(wolfIcon) .. ")")
    check(not giverArrow and giverIcon == "prendre", "guidage : devant le donneur, le point d'exclamation (" .. tostring(giverIcon) .. ")")
    check(towerPoints[1].action == "lieu" and ns.HereIcon({ kind = "faire" }, nil, towerPoints[1]) == "lieu"
        and ns.HereIcon({ kind = "faire" }, nil, { action = "ramasser" }) == "ramasser"
        and ns.HereIcon({ kind = "rendre" }, nil, { entree = "Mine" }) == "entree"
        and ns.HereIcon(nil, { type = "marche" }, { passage = true }) == "entree"
        and ns.HereIcon(nil, { type = "bateau" }, { passage = true }) == "bateau",
        "guidage : une icône par geste, l'entrée de grotte et le passage d'abord")
    -- Chaque icône a son fichier : une texture absente s'afficherait en vert vif.
    local missing = {}
    for _, name in ipairs({ "prendre", "rendre", "tuer", "ramasser", "parler", "lieu", "vol", "foyer", "entree", "bateau", "tram" }) do
        local _, err = loadfile(ADDON_DIR .. "/Media/ici-" .. name .. ".tga")
        if tostring(err):find("cannot open", 1, true) then table.insert(missing, name) end
    end
    check(#missing == 0, "guidage : toutes les icônes existent (" .. table.concat(missing, ",") .. ")")
    -- Milice du peuple : 15 malandrins, 5 éclaireurs, 5 truands. La flèche vise un truand : le texte aussi.
    local militia = { kind = "faire", note = "Malandrin défias tué : 0/15",
        texts = { [1] = "Malandrin défias tué : 0/15", [2] = "Eclaireur défias tué : 0/5", [3] = "Truand défias tué : 0/5" } }
    check(ns.GestureWhere(militia, { objective = 3 }) == "Truand défias tué : 0/5"
        and ns.GestureWhere(militia, nil) == "Malandrin défias tué : 0/15", "guidage : le texte suit l'objectif visé, pas le premier")
    -- Un monstre égaré tout près, un camp un peu plus loin : la flèche va au camp.
    militia.points = {
        { map = 1431, x = 62, y = 52, crowd = 0, objective = 1 },
        { map = 1431, x = 70, y = 52, crowd = 3, objective = 3 },
    }
    local _, campPoint = ns.PickGesture({ militia }, { map = 1431, x = 60, y = 52 })
    check(campPoint and campPoint.x == 70, "guidage : un camp plutôt qu'une apparition isolée")
    -- Circuit de chasse : deux camps ; arrivé au premier puis reparti, la flèche passe au second, et le
    -- premier redevient une cible quand ses monstres ont eu le temps de revenir.
    local savedClock, circuitClock = GetTime, 1000
    GetTime = function() return circuitClock end
    ns.CircuitReset()
    local hunt = { kind = "faire", quest = 950, name = "Chasse", points = {
        { map = 1431, x = 70, y = 52, crowd = 3 }, { map = 1431, x = 71, y = 53, crowd = 3 },
        { map = 1431, x = 85, y = 52, crowd = 3 } } }
    local _, firstCamp = ns.PickGesture({ hunt }, { map = 1431, x = 63, y = 52 })
    ns.CircuitTick(hunt, firstCamp, { map = 1431, x = 70, y = 52 })
    ns.CircuitTick(hunt, firstCamp, { map = 1431, x = 63, y = 52 })
    local _, nextCamp = ns.PickGesture({ hunt }, { map = 1431, x = 63, y = 52 })
    check(firstCamp and firstCamp.x == 70 and nextCamp and nextCamp.x == 85,
        "circuit : camp quitté, la flèche passe au camp suivant (" .. tostring(nextCamp and nextCamp.x) .. ")")
    ns.CircuitTick(hunt, nextCamp, { map = 1431, x = 85, y = 52 })
    ns.CircuitTick(hunt, nextCamp, { map = 1431, x = 63, y = 52 })
    local _, allSeen = ns.PickGesture({ hunt }, { map = 1431, x = 63, y = 52 })
    check(allSeen and allSeen.x == 70, "circuit : tous les camps faits, on reprend le plus proche")
    circuitClock = circuitClock + ns.GUIDE.revisite + 1
    ns.CircuitTick(hunt, firstCamp, { map = 1431, x = 63, y = 52 })
    local _, respawned = ns.PickGesture({ hunt }, { map = 1431, x = 63, y = 52 })
    check(respawned and respawned.x == 70, "circuit : après le temps de réapparition, le camp redevient la cible")
    ns.CircuitReset()
    GetTime = savedClock
    -- En chemin : un objectif près du trajet, devant toi ; pas celui qui est loin du trajet ni derrière.
    local turnIn = { kind = "rendre", quest = 960, map = 1431, x = 80, y = 50 }
    local wayPoints = function(quest, x, y) return { kind = "faire", quest = quest, points = { { map = 1431, x = x, y = y } } } end
    local way = ns.OnTheWay({ turnIn, wayPoints(951, 70, 51), wayPoints(952, 70, 70), wayPoints(953, 40, 50) }, turnIn,
        { map = 1431, x = 50, y = 50 }, turnIn)
    check(way[951] and not way[952] and not way[953], "en chemin : seulement l'objectif sur le trajet, devant toi")
    check(next(ns.OnTheWay({ turnIn, wayPoints(951, 51, 50) }, turnIn, { map = 1431, x = 50, y = 50 },
        { map = 1431, x = 52, y = 50 })) == nil, "en chemin : rien pour un trajet de quelques pas")
    -- Hub suivant : sa quête se prend en passant (rayon d'un camp), jamais en allant la chercher.
    local savedSteps = ns.plan.rapide[1].steps
    ns.plan.rapide[1].steps = {
        { id = "gs1", label = "Camp : 3 quêtes", quests = { 901, 902, 904 }, ou = savedSteps[1].ou },
        { id = "gs2", label = "Ferme : 1 quête", quests = { 903 } },
    }
    local aheadHub = ns.HubGestures()
    local aheadPick
    for _, item in ipairs(aheadHub.gestures) do if item.quest == 903 then aheadPick = item end end
    check(aheadPick and aheadPick.kind == "prendre" and aheadPick.ahead, "hub suivant : sa quête à prendre est proposée")
    local passing = ns.PickGesture(aheadHub.gestures, { map = 1431, x = 50, y = 50 })
    local nearby = ns.PickGesture(aheadHub.gestures, { map = 1431, x = 53.5, y = 50.5 })
    check(passing == aheadPick and nearby and nearby.kind == "rendre",
        "hub suivant : prise en passant, pas en faisant un détour (" .. tostring(nearby and nearby.kind) .. ")")
    check(ns.PickGesture({ aheadPick }, { map = 1431, x = 60, y = 50 }) == nil, "hub suivant : jamais un but à lui seul")
    ns.plan.rapide[1].steps = savedSteps
    do
    -- L'ordre planifié : un objectif isolé tout près dans l'autre sens se fait d'abord, au lieu d'y revenir à la fin.
    local function goal(id, x)
        return { kind = "faire", quest = id, name = "Q" .. id, state = "0", points = { { map = 1431, x = x, y = 50, crowd = 3 } } }
    end
    local lineHub = { step = { id = "plan" }, gestures = { goal(1, 62), goal(2, 34), goal(3, 74), goal(4, 86), goal(5, 98) } }
    local start = { map = 1431, x = 49, y = 50 }
    local function questsOf(order)
        local out, length, here = {}, 0, start
        for _, item in ipairs(ns.GestureTour(lineHub, start, nil, order)) do
            out[#out + 1] = item.gesture.quest
            length = length + ns.Gap(here, 1431, item.point.x, item.point.y)
            here = item.point
        end
        return table.concat(out, ","), length
    end
    ns.PlanReset()
    local nearestOrder, nearestLength = questsOf(false)
    local plannedOrder, plannedLength = questsOf()
    check(nearestOrder == "1,3,4,5,2" and plannedOrder == "2,1,3,4,5" and plannedLength < nearestLength * 0.8,
        string.format("tournée : ordre planifié %s (%.0f au lieu de %.0f)", plannedOrder, plannedLength, nearestLength))
    local picked = ns.PickGesture(lineHub.gestures, start, nil, ns.PlanHub(lineHub, start))
    local onSpot = ns.PickGesture(lineHub.gestures, { map = 1431, x = 73, y = 50 }, nil, ns.PlanHub(lineHub, start))
    check(picked.quest == 2 and onSpot.quest == 3, "tournée : la flèche suit le plan, sauf si tu es déjà dans un autre camp")
    -- Calcul étalé : avec un chronomètre, il rend la main à chaque tranche et l'ordre arrive ensuite, le même.
    local tick, frames = 0, 0
    debugprofilestop = function() tick = tick + 2 return tick end
    ns.PlanReset()
    runTimers()
    local early = ns.PlanHub(lineHub, start)
    while #timers > 0 and frames < 5000 do
        local list = timers; timers = {}; frames = frames + 1
        for _, fn in ipairs(list) do fn() end
    end
    debugprofilestop = nil
    local late = ns.PlanHub(lineHub, start)
    check(early == nil and frames > 5 and late and late[2] == 1, "tournée : calcul étalé sur " .. frames .. " images")
    ns.PlanReset()
    end
    -- Tournée sur la carte : un repère par lieu, numéroté au premier passage, trait dans l'ordre.
    local tourPins, tourPath = ns.TourPins({
        { gesture = { kind = "prendre" }, point = { map = 1431, x = 50, y = 50 } },
        { gesture = { kind = "rendre" }, point = { map = 1431, x = 50.5, y = 50 } },
        { gesture = { kind = "faire" }, point = { map = 1431, x = 70, y = 50 } },
        { gesture = { kind = "rendre" }, point = { map = 1431, x = 50.2, y = 50.1 } },
        { gesture = { kind = "faire" } },
    })
    check(#tourPins == 2 and #tourPins[1].entries == 3 and tourPins[2].entries[1].number == 3
        and table.concat(tourPath, ",") == "1,2,1", "carte : gestes voisins réunis, ordre de la tournée gardé")
    local worldIcons, miniIcons, floats, removed = {}, {}, {}, 0
    local fakeHBD = {
        AddWorldMapIconMap = function(self, ref, icon, map, x, y) table.insert(worldIcons, icon) end,
        AddMinimapIconMap = function(self, ref, icon, map, x, y, parent, float) table.insert(miniIcons, icon); table.insert(floats, float and 1 or 0) end,
        RemoveAllWorldMapIcons = function(self, ref) if ref == "ChillaxTournee" then removed = removed + 1 end end,
        RemoveAllMinimapIcons = function() end,
    }
    LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-Pins-2.0" then return fakeHBD end end })
    local canvas = CreateFrame("Frame")
    canvas.w, canvas.h = 1000, 667
    WorldMapFrame.GetCanvas = function() return canvas end
    WorldMapFrame.GetMapID = function() return 1431 end
    WorldMapFrame:Show()
    spot.x, spot.y = 50, 50
    ns.GuideRefresh()
    local pinsShown = ns.GuideMapShown()
    check(#worldIcons >= 2 and #worldIcons == #pinsShown and #miniIcons == math.min(#pinsShown, ns.GUIDE.mini)
        and floats[1] == 1 and floats[2] == 0 and pinsShown[1].label:match("^1"),
        "carte : la tournée numérotée sur la carte du monde, ses premiers repères sur la minicarte")
    check(ns.GuideMapLines() >= 1, "carte : un trait relie les repères dans l'ordre")
    local ml = ns.GuideMapLayer and ns.GuideMapLayer()
    check(ml ~= nil and (not ml.GetFrameLevel or ml:GetFrameLevel() >= 2010),
        "carte : calque du trait placé au-dessus des tuiles (niveau 2015, sous Questie 2016+)")
    -- Compatibilité OpenMap : si PIN_FRAME_LEVEL_OPENMAP_STITCH (+80) et PIN_FRAME_LEVEL_AREA_POI sont relevés,
    -- le trait monte au-dessus des tuiles continues tout en restant juste sous les pastilles numérotées.
    local savedMgr = WorldMapFrame.GetPinFrameLevelsManager
    WorldMapFrame.GetPinFrameLevelsManager = function()
        return {
            GetValidFrameLevel = function(_, key)
                if key == "PIN_FRAME_LEVEL_OPENMAP_STITCH" then return 2010 end
                if key == "PIN_FRAME_LEVEL_AREA_POI" then return 2120 end
                return nil
            end,
        }
    end
    ns.GuideMapLines()
    check(ml ~= nil and ml:GetFrameLevel() == 2119,
        "carte : calque du trait relevé au-dessus d'OpenMap (2091+) et sous AREA_POI (2120)")
    local ms = ns.GuideMapStats and ns.GuideMapStats()
    check(ms ~= nil and ms.legs >= 1 and ms.strokes >= ms.legs and ms.strokes <= 60,
        "carte : trait continu, peu de morceaux (" .. ms.strokes .. " pour " .. ms.legs .. " tronçons)")
    do
    -- La forme : les virages s'arrondissent sans quitter la route, les lignes droites restent droites.
    local bend = { { x = 10, y = 10 }, { x = 50, y = 10 }, { x = 50, y = 60 } }
    local curve = ns.RouteLine.Curve(bend, 1000, 667)
    local sharpest, astray = 0, 0
    for i = 2, #curve - 1 do
        local a, b, c = curve[i - 1], curve[i], curve[i + 1]
        local turn = math.abs((math.atan2 or math.atan)(c.y - b.y, c.x - b.x) - (math.atan2 or math.atan)(b.y - a.y, b.x - a.x))
        sharpest = math.max(sharpest, turn)
    end
    local sharp = { { x = 100, y = 66.7, at = 0 }, { x = 500, y = 66.7, at = 400 }, { x = 500, y = 400.2, at = 733 } }
    for _, p in ipairs(curve) do astray = math.max(astray, (select(3, ns.RouteLine.Locate(sharp, p.x, p.y)))) end
    check(#curve >= 6 and sharpest < 0.35 and astray < 20 and curve[1].x == 100 and curve[#curve].x == 500,
        string.format("trait : virage arrondi (%.2f rad au plus par morceau, %.0f unités d'écart)", sharpest, astray))
    check(#ns.RouteLine.Curve({ bend[1], bend[2] }, 1000, 667) == 2, "trait : une ligne droite reste un seul morceau")
    end
    -- Vérification du tracé joueur -> repère 1 quand le joueur est éloigné sur la même carte.
    local oldSpot = ns.PlayerSpot
    ns.PlayerSpot = function() return { map = 1431, x = 10, y = 62 } end
    ns.GuideMapLines()
    local msP = ns.GuideMapStats and ns.GuideMapStats()
    check(msP ~= nil and msP.playerLeg == true,
        "carte : segment prioritaire affiché du joueur vers le repère 1")
    do
    -- Le joueur avance sur la route : la tête suit sans nouveau chemin. Il s'en écarte : un seul nouveau chemin.
    local paths, findPath = 0, ns.RoadGraph.FindPath
    ns.RoadGraph.FindPath = function(...) paths = paths + 1 return findPath(...) end
    ns.GuideMapLines()
    paths = 0
    local firstPin = ns.GuideMapShown()[1]
    local layerTick = ns.GuideMapLayer().scripts.OnUpdate
    local route = findPath(1431, 10, 62, firstPin.x, firstPin.y)
    local walked = { map = 1431, x = 10, y = 62 }
    ns.PlayerSpot = function() return walked end
    for part = 1, 10 do
        walked = { map = 1431, x = 10 + (route[2].x - 10) * part / 12, y = 62 + (route[2].y - 62) * part / 12 }
        layerTick(nil, 0.06)
    end
    check(paths == 0 and ns.GuideMapStats().playerLeg, "trait : la tête suit le joueur sans recalculer la route")
    walked = { map = 1431, x = walked.x, y = walked.y - 12 }
    for _ = 1, 20 do layerTick(nil, 0.06) end
    check(paths == 1 and ns.GuideMapStats().playerLeg, "trait : hors de la route, un seul nouveau chemin (" .. paths .. ")")
    ns.RoadGraph.FindPath = findPath
    end
    ns.PlayerSpot = oldSpot
    WorldMapFrame.GetPinFrameLevelsManager = savedMgr
    ns.GuideMapLines()
    -- RoadGraph : réseau routier + contournement des obstacles (A*).
    local rgZones, rgNodes = ns.RoadGraph.Count()
    check(rgZones >= 16 and rgNodes >= 100, "routes : graphe chargé (" .. rgZones .. " zones, " .. rgNodes .. " nœuds)")
    local dsPath = ns.RoadGraph.FindPath(1439, 37.7, 43.4, 43.5, 76.3)
    check(#dsPath >= 4, "routes : Sombrivage suit la route d'Auberdine au Bosquet (" .. #dsPath .. " pts)")
    local rrPath = ns.RoadGraph.FindPath(1433, 45, 47, 55, 65)
    check(#rrPath >= 3, "routes : Les Carmines contourne le lac par le pont (" .. #rrPath .. " pts)")
    local lmPath = ns.RoadGraph.FindPath(1432, 35, 48, 64, 48)
    check(#lmPath >= 4, "routes : Loch Modan contourne le loch (" .. #lmPath .. " pts)")
    local sgPath = ns.RoadGraph.FindPath(1427, 38, 31, 64, 61)
    check(#sgPath >= 3, "routes : Gorge des Vents brûlants contourne le Chaudron (" .. #sgPath .. " pts)")
    local shortPath = ns.RoadGraph.FindPath(1439, 37.7, 43.4, 38.5, 44.0)
    check(#shortPath == 2, "routes : court trajet sans obstacle reste direct")
    local unkPath = ns.RoadGraph.FindPath(9999, 10, 10, 50, 50)
    check(#unkPath == 2, "routes : zone inconnue revient à un segment direct")
    do
    -- La route se rejoint au plus court, au milieu d'un tronçon s'il le faut : jamais de demi-tour vers un nœud.
    local joinPath = ns.RoadGraph.FindPath(1434, 38.5, 24, 30, 75)
    local lowest = 100
    for _, p in ipairs(joinPath) do lowest = math.min(lowest, p.y) end
    check(#joinPath >= 4 and lowest >= 23.9, "routes : on rejoint la route sans revenir en arrière (" .. lowest .. ")")
    check(ns.RoadGraph.Walk(1432, 35, 48, 64, 48) > 1.2 * ns.Gap({ map = 1432, x = 35, y = 48 }, 1432, 64, 48),
        "routes : la distance à pied compte le détour du loch")
    end
    do
    local graph = ns.RoadGraph
    -- Chaque trajet entre deux points dégagés contourne tous les obstacles, dans les 23 zones.
    local function crossesWall(map, path)
        local function side(ax, ay, bx, by, cx, cy) return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax) end
        for i = 1, #path - 1 do
            local a, b = path[i], path[i + 1]
            for _, w in ipairs(ns.ROADS[map].blocks or {}) do
                if side(a.x, a.y, b.x, b.y, w[1], w[2]) * side(a.x, a.y, b.x, b.y, w[3], w[4]) < 0
                    and side(w[1], w[2], w[3], w[4], a.x, a.y) * side(w[1], w[2], w[3], w[4], b.x, b.y) < 0 then return true end
            end
        end
        return false
    end
    local missing = {}
    for _, phase in ipairs(ns.plan.rapide) do
        for _, map in ipairs(phase.maps or {}) do if not graph.HasZone(map) then missing[#missing + 1] = map end end
    end
    check(#missing == 0, "routes : toutes les zones de la route rapide sont relevées (" .. table.concat(missing, ",") .. ")")
    local trips, through, where = 0, 0, ""
    for map, zone in pairs(ns.ROADS) do
        for i = 1, #zone.nodes, 5 do
            for j = i + 7, #zone.nodes, 9 do
                local a, b = zone.nodes[i], zone.nodes[j]
                trips = trips + 1
                if crossesWall(map, graph.FindPath(map, a[1], a[2], b[1], b[2])) then
                    through = through + 1
                    where = where .. " " .. map .. ":" .. i .. "-" .. j
                end
            end
        end
    end
    check(trips > 200 and through == 0, "routes : aucun trajet ne coupe un obstacle (" .. through .. " sur " .. trips .. where .. ")")
    -- Un col : franchi dans un sens, rien (un saut) ; dans les deux, la crête s'ouvre là et nulle part ailleurs.
    ns.db.cols = nil; graph.Reset()
    local wall = ns.ROADS[1431].blocks[3]
    local mx, my = (wall[1] + wall[3]) / 2, (wall[2] + wall[4]) / 2
    local out, into = { mx - 0.5, my }, { mx + 0.5, my }
    local before = graph.Walk(1431, mx - 4, my, mx + 4, my)
    local once = graph.Learn(1431, out[1], out[2], into[1], into[2])
    local still = graph.Walk(1431, mx - 4, my, mx + 4, my)
    local far = graph.Learn(1431, mx - 5, my, mx + 5, my)
    local twice = graph.Learn(1431, into[1], into[2], out[1], out[2])
    local after = graph.Walk(1431, mx - 4, my, mx + 4, my)
    check(not once and still == before and not far and twice and #ns.db.cols[1431] == 1 and after < before / 2,
        string.format("cols : franchi à pied dans les deux sens, la crête s'ouvre (%.0f au lieu de %.0f)", after, before))
    local other = ns.ROADS[1431].blocks[8]
    local ox, oy = (other[1] + other[3]) / 2, (other[2] + other[4]) / 2
    local elsewhere = graph.Walk(1431, ox + 4, oy, ox - 4, oy)
    check(elsewhere > 13, "cols : le reste de la crête reste fermé")
    for i = 1, 40 do
        local w = ns.ROADS[2482].blocks[i % #ns.ROADS[2482].blocks + 1]
        local t = 0.1 + 0.8 * (i % 7) / 7
        local x, y = w[1] + (w[3] - w[1]) * t, w[2] + (w[4] - w[2]) * t
        graph.Learn(2482, x - 0.4, y - 0.4, x + 0.4, y + 0.4)
    end
    check(#ns.db.cols[2482] <= 20, "cols : liste bornée (" .. #ns.db.cols[2482] .. ")")
    ns.db.cols = nil; graph.Reset()
    -- La seconde d'apprentissage : à la nage, rien ; à pied, retenu.
    local spot, spotWas, swim = nil, ns.PlayerSpot, true
    local isSwimming = IsSwimming
    ns.PlayerSpot = function() return spot end
    IsSwimming = function() return swim end
    local function step(p) spot = { map = 1431, x = p[1], y = p[2] } ns.LearnPassages() end
    spot = nil; ns.LearnPassages()
    step(out); step(into); step(out)
    local swum = ns.db.cols and ns.db.cols[1431]
    swim = false
    step(into); step(out)
    check(not swum and ns.db.cols[1431][1].aller and ns.db.cols[1431][1].retour, "cols : appris en marchant, pas à la nage")
    spot = nil; ns.LearnPassages()
    ns.PlayerSpot, IsSwimming, ns.db.cols = spotWas, isSwimming, nil
    graph.Reset()
    end
    local beforeSame = #worldIcons
    ns.GuidePick()
    check(#worldIcons == beforeSame, "carte : même geste, même cible, la tournée ne se recalcule pas")
    do
    -- Le journal bouge (un monstre tué) : le hub est refait, mais ni la tournée ni les repères.
    local tours, gestureTour = 0, ns.GestureTour
    ns.GestureTour = function(...) tours = tours + 1 return gestureTour(...) end
    ns.GuideRefresh(); ns.GuideRefresh()
    check(tours == 0 and #worldIcons == beforeSame, "carte : un monstre tué ne refait ni la tournée ni les repères (" .. tours .. ")")
    ns.GestureTour = gestureTour
    end
    ns.SetGuideOption("carte", false)
    ns.GuideRefresh()
    check(removed > 0 and #ns.GuideMapShown() == 0 and ns.GuideMapLines() == 0, "carte : réglage coupé, repères et trait retirés")
    ns.SetGuideOption("carte", true)
    WorldMapFrame:Hide()
    WorldMapFrame.GetCanvas, WorldMapFrame.GetMapID, LibStub = nil, nil, nil
    ns.GuideRefresh()
    -- Grottes : Chillax apprend l'entrée quand tu passes de dehors à dedans, et l'intérieur en y marchant.
    local indoors, subzone = false, ""
    local savedIndoors, savedSub = IsIndoors, GetSubZoneText
    IsIndoors = function() return indoors end
    GetSubZoneText = function() return subzone end
    ns.db.entrees = nil
    local function at(x, y, isIn, name) spot.x, spot.y, indoors, subzone = x, y, isIn, name or ""; ns.LearnCaves() end
    at(50, 50, false)
    at(52, 52, true, "Mine de Jango")
    at(55, 55, true, "Mine de Jango")
    at(57, 57, true, "Mine de Jango")
    at(50, 50, false)
    at(52, 52, true, "Mine de Jango")
    at(50, 50, false)
    at(30, 30, false)
    at(31, 30, true, "Ferme des Molsen")
    at(30, 30, false)
    local learned = ns.db.entrees and ns.db.entrees[1431] or {}
    local mine = learned[1] or {}
    check(#learned == 2 and mine.nom == "Mine de Jango" and mine.x == 51 and mine.y == 51 and mine.minX == 52 and mine.maxX == 57,
        "grottes : entrée apprise une fois, intérieur noté, une maison à part (" .. #learned .. " lieux)")
    local deep = ns.ThroughEntrance({ map = 1431, x = 56, y = 56 }, { map = 1431, x = 60, y = 52 })
    local open = ns.ThroughEntrance({ map = 1431, x = 70, y = 20 }, { map = 1431, x = 60, y = 52 })
    check(deep.entree == "Mine de Jango" and deep.x == 51 and open.x == 70 and not open.entree,
        "grottes : un objectif dans la mine fait passer par l'entrée, pas un objectif dehors")
    indoors, subzone = true, "Mine de Jango"
    check(ns.ThroughEntrance({ map = 1431, x = 56, y = 56 }).x == 56, "grottes : une fois dedans, la flèche va droit à l'objectif")
    -- Le cadre : les loups sont au fond de la mine, la flèche passe par l'entrée et le dit.
    indoors, subzone = false, ""
    spot.x, spot.y = 60, 52
    texts = {}
    ns.GuidePick()
    check(joinTexts():find("par l'entrée : Mine de Jango", 1, true) ~= nil, "grottes : le cadre dit de passer par l'entrée")
    IsIndoors, GetSubZoneText, ns.db.entrees = savedIndoors, savedSub, nil
    ns.LearnCaves()
    spot.x, spot.y = 50, 50
    -- Quêtes lancées par un objet (bonus) : elles ne bloquent pas le hub et ne se « prennent » pas.
    local bonusDone, bonusLog = { [961] = true }, {}
    local someone = {
        done = function(id) return bonusDone[id] == true end,
        inLog = function(id) return bonusLog[id] == true end,
        manual = function() return nil end,
    }
    local deedHub = { id = "bonus-hub", quests = { 961, 962, 963 }, bonus = { 963 } }
    check(not ns.StepStatus(deedHub, someone, {}).done, "bonus : le hub attend ses quêtes normales")
    bonusDone[962] = true
    check(ns.StepStatus(deedHub, someone, {}).done, "bonus : l'acte de propriété jamais tombé ne bloque pas le hub")
    bonusDone[962], bonusLog[963] = nil, true
    bonusDone[962] = true
    check(not ns.StepStatus(deedHub, someone, {}).done, "bonus : un bonus pris compte, il faut le rendre")
    check(ns.StepStatus({ id = "only-bonus", quests = { 964 }, bonus = { 964 } }, someone, {}).done,
        "bonus : un hub fait seulement de bonus non tombés est fait")
    ns.plan.rapide[1].steps[1].bonus = { 903 }
    local noDeed = ns.HubGestures()
    local pickUps = 0
    for _, gesture in ipairs(noDeed.gestures) do if gesture.kind == "prendre" then pickUps = pickUps + 1 end end
    check(pickUps == 0, "bonus : le cadre ne dit pas d'aller prendre une quête lancée par un objet")
    ns.plan.rapide[1].steps[1].bonus = nil
    -- Une quête lancée par un objet du décor (avis de recherche, caisse) : se prend à l'objet, pas au centre du hub.
    local hubStep = ns.plan.rapide[1].steps[1]
    local hubQuests = hubStep.quests
    QUESTS[905] = { object = 9600, objectives = {} }
    hubStep.quests = { 905 }
    fakeDB.QueryObjectSingle = function(id, field)
        if id ~= 9600 then return nil end
        return field == "spawns" and { [10] = { { 46, 43 } } } or "Boîte à outils abandonnée"
    end
    QuestieLoader.ImportModule = function(self, name)
        if name == "AvailableQuests" then return { __availableQuests = { [905] = true } } end
        return saved.import(self, name)
    end
    local toolbox
    for _, item in ipairs(ns.HubGestures().gestures) do if item.quest == 905 then toolbox = item end end
    check(toolbox ~= nil and toolbox.kind == "prendre" and toolbox.x == 46 and toolbox.y == 43
        and toolbox.npc == "objet : Boîte à outils abandonnée",
        "guidage : une quête lancée par un objet se prend à l'objet, pas au centre du hub")
    hubStep.quests, QUESTS[905] = hubQuests, nil
    fakeDB.QueryObjectSingle = function() return nil end
    QuestieLoader.ImportModule = function(self, name)
        if name == "AvailableQuests" then return { __availableQuests = { [903] = true } } end
        if name == "QuestieTracker" then
            return { Update = function() trackerUpdates = trackerUpdates + 1; questieFrame:Show() end }
        end
        return saved.import(self, name)
    end
    -- Hub vide : rien de prenable, rien dans le journal. Passé tout seul après 10 s, Questie prêt.
    local clock = 100
    local savedGetTime, savedLog = GetTime, fastLog
    GetTime = function() return clock end
    QuestieLoader.ImportModule = function(self, name)
        if name == "AvailableQuests" then return { __availableQuests = { [999] = true } } end
        return saved.import(self, name)
    end
    fastLog = { { title = "Bois", isHeader = true } }
    C_QuestLog.GetLogIndexForQuestID = function() return nil end
    local said = {}
    local savedPrint = print
    print = function(line) table.insert(said, tostring(line)); savedPrint(line) end
    ns.GuideRefresh()
    clock = 105
    ns.GuideRefresh()
    check(not (ns.ManualState("gs1") or {}).done, "hub vide : pas passé avant 10 s (une suite de quête peut arriver)")
    clock = 111
    ns.GuideRefresh()
    print = savedPrint
    local skipped = false
    for _, line in ipairs(said) do if line:find("passé, rien à y prendre", 1, true) then skipped = true end end
    check((ns.ManualState("gs1") or {}).done and skipped, "hub vide : passé après 10 s, et le chat le dit")
    ns.Perso().etapes.gs1 = nil
    GetTime, fastLog = savedGetTime, savedLog
    C_QuestLog.GetLogIndexForQuestID = function(id) return (id == 901 or id == 902) and 1 or nil end
    QuestieLoader.ImportModule = function(self, name)
        if name == "AvailableQuests" then return { __availableQuests = { [903] = true } } end
        if name == "QuestieTracker" then
            return { Update = function() trackerUpdates = trackerUpdates + 1; questieFrame:Show() end }
        end
        return saved.import(self, name)
    end
    ns.GuideRefresh()
    -- Trajet : des cartes posées dans le monde, 3000 x 2000 m chacune ({ continent, nord du bord haut,
    -- ouest du bord gauche }). Le hub est sur 1431 ; Dun Morogh (1426) juste au nord, Hurlevent plus haut.
    local WORLD = {
        [1431] = { 0, 0, 0 }, [1426] = { 0, 2000, 0 }, [1453] = { 0, 4000, 0 }, [1455] = { 0, 2000, -3000 },
        [1436] = { 0, 0, 3000 }, [1439] = { 1, 0, 0 },
    }
    local travelSaved = { world = C_Map.GetWorldPosFromMapPos, vector = CreateVector2D, taxi = UnitOnTaxi,
        bind = GetBindLocation, area = fakeZoneDB.GetUiMapIdByAreaId }
    CreateVector2D = function(x, y) return { x = x, y = y } end
    C_Map.GetWorldPosFromMapPos = function(map, point)
        local place = WORLD[map]
        if not place then return nil end
        local north, west = place[2] - 2000 * point.y, place[3] - 3000 * point.x
        return place[1], { GetXY = function() return north, west end }
    end
    fakeZoneDB.GetUiMapIdByAreaId = function(self, area)
        if area == 40 then return 1436 end
        return travelSaved.area(self, area)
    end
    SPAWNS[9500], SPAWNS[9501], SPAWNS[9504] = { [1519] = { { 70, 70 } } }, { [10] = { { 52, 48 } } }, { [40] = { { 56, 52 } } }
    ns.plan.vols = { { map = 1453, pnj = 9500 }, { map = 1431, pnj = 9501 }, { map = 1436, pnj = 9504 } }
    ns.plan.rapide[1].voyage = {
        { type = "vol", vers = 1453, lieu = "Hurlevent", texte = "Vol pour Hurlevent" },
        { type = "pv", sur = 1453, pnj = 9500, texte = "Point de vol : Hurlevent" },
        { type = "tram", sur = 1453, vers = 1455, texte = "Tram pour Forgefer", note = "quartier des Nains" },
        { type = "marche", sur = 1455, par = { 1426 }, vers = 1431, pnj = 9501, texte = "À pied : le camp",
            note = "au sud par la vallée" },
        { type = "pv", sur = 1431, pnj = 9501, texte = "Point de vol : le camp" },
    }
    ns.Perso().pv, ns.db.passages = nil, nil
    check(ns.WorldGap({ map = 1431, x = 50, y = 50 }, 1439, 50, 50) == nil, "trajet : pas de flèche vers un autre continent")
    -- Marche de l'Ouest (aucune étape n'en part) : le vol, depuis le maître le plus proche.
    currentMap, spot.x, spot.y = 1436, 50, 50
    texts = {}
    ns.GuideRefresh()
    local flying = joinTexts()
    check(_G.ChillaxGuide:IsShown() and flying:find("VOL", 1, true) ~= nil and flying:find("trajet 1/5", 1, true) ~= nil
        and flying:find("PNJ 9504", 1, true) ~= nil and flying:find("1. Vol pour Hurlevent", 1, true) ~= nil,
        "trajet : hors de la zone, l'étape en cours, la liste et le maître de vol le plus proche (" .. flying:sub(1, 80) .. ")")
    -- Hurlevent : le vol est fait, prendre le point de vol ; la carte des vols ouverte, le tram.
    currentMap, spot.x, spot.y = 1453, 60, 60
    texts = {}
    ns.GuidePick()
    local city = joinTexts()
    check(city:find("trajet 2/5", 1, true) ~= nil and city:find("Point de vol : Hurlevent", 1, true) ~= nil
        and city:find("fait", 1, true) ~= nil, "trajet : arrivé à Hurlevent, son point de vol (le vol coché)")
    fire("TAXIMAP_OPENED")
    texts = {}
    ns.GuideRefresh()
    local tram = joinTexts()
    check((ns.Perso().pv or {})[1453] ~= nil and tram:find("trajet 3/5", 1, true) ~= nil
        and tram:find("quartier des Nains", 1, true) ~= nil, "trajet : point de vol pris à la carte des vols, puis le tram (sans repère : le texte)")
    -- Dun Morogh, carte de passage : à pied vers l'arrivée, à vol d'oiseau, au sud-est.
    currentMap, spot.x, spot.y = 1426, 40, 50
    texts = {}
    ns.GuidePick()
    local valley = joinTexts()
    local _, eastward, southward = ns.Aim({ map = 1426, x = 40, y = 50 }, { map = 1431, x = 52, y = 48 })
    check(valley:find("trajet 4/5", 1, true) ~= nil and valley:find("km", 1, true) ~= nil and eastward > 0 and southward > 0,
        "trajet : sur une carte de passage, la flèche vise l'arrivée sur l'autre carte (" .. valley:sub(1, 80) .. ")")
    -- Passages : appris en marchant d'une carte à l'autre, pas sur un saut (bateau, tram, foyer).
    currentMap, spot.x, spot.y = 1426, 40, 99.5
    ns.LearnPassages()
    currentMap, spot.x, spot.y = 1431, 40, 0.5
    ns.LearnPassages()
    currentMap, spot.x, spot.y = 1453, 50, 50
    ns.LearnPassages()
    local door = ns.db.passages and ns.db.passages[1426] and ns.db.passages[1426][1431]
    check(door ~= nil and door.x == 40 and door.y == 99.5 and not (ns.db.passages[1431] or {})[1453],
        "trajet : un passage appris en marchant, aucun sur un saut")
    currentMap, spot.x, spot.y = 1426, 40, 50
    texts = {}
    ns.GuidePick()
    check(joinTexts():find("passage appris", 1, true) ~= nil, "trajet : la flèche passe par le passage appris")
    -- En vol : pas de flèche ; décoller et atterrir font connaître les points de vol.
    UnitOnTaxi = function() return true end
    currentMap, spot.x, spot.y = 1455, 50, 50
    ns.LearnPassages()
    texts = {}
    ns.GuidePick()
    check(joinTexts():find("en vol", 1, true) ~= nil, "trajet : en vol, le cadre le dit sans flèche")
    UnitOnTaxi = function() return false end
    currentMap = 1426
    ns.LearnPassages()
    check((ns.Perso().pv or {})[1455] ~= nil and (ns.Perso().pv or {})[1426] ~= nil, "trajet : décoller et atterrir font connaître le point de vol")
    -- Onglet Route : les étapes numérotées, le point de vol de Hurlevent coché.
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "g1"; texts = {}; ns.Render()
    local card = joinTexts()
    check(card:find("Pour y aller", 1, true) ~= nil and card:find("3. Tram pour Forgefer", 1, true) ~= nil
        and card:find("ReadyCheck%-Ready:12|t Point de vol : Hurlevent") ~= nil, "trajet : les étapes dans l'onglet Route, cochées si faites")
    -- Arrivé : le point de vol du camp, à portée, passe avant les quêtes ; pris, le hub reprend.
    currentMap, spot.x, spot.y = 1431, 50, 50
    texts = {}
    ns.GuideRefresh()
    check(joinTexts():find("POINT DE VOL", 1, true) ~= nil, "trajet : arrivé, le point de vol à portée en premier")
    fire("TAXIMAP_OPENED")
    texts = {}
    ns.GuideRefresh()
    local resumed = joinTexts()
    check(resumed:find("POINT DE VOL", 1, true) == nil and resumed:find("hub ", 1, true) ~= nil, "trajet : point de vol pris, le hub reprend")
    -- Foyer : le nom que rend le jeu, apostrophe courbe ou droite.
    GetBindLocation = function() return "Comté-de-l’Or" end
    check(ns.LegDone({ type = "foyer", lieu = "Comté-de-l'Or" }) and not ns.LegDone({ type = "foyer", lieu = "Auberdine" }),
        "trajet : la pierre de foyer liée au bon endroit")
    ns.plan.rapide[1].voyage, ns.plan.vols = nil, nil
    ns.Perso().pv, ns.db.passages = nil, nil
    C_Map.GetWorldPosFromMapPos, CreateVector2D, UnitOnTaxi = travelSaved.world, travelSaved.vector, travelSaved.taxi
    GetBindLocation, fakeZoneDB.GetUiMapIdByAreaId = travelSaved.bind, travelSaved.area
    SPAWNS[9500], SPAWNS[9501], SPAWNS[9504] = nil, nil, nil
    currentMap, spot.x, spot.y = 1431, 50, 50
    ns.GuideRefresh()
    -- Niveau réel : une quête grise (presque plus d'XP, monstres à 0) ou trop haute (rouge, niveau requis
    -- pas atteint : une suite qui monte trop vite) ne bloque pas le hub. Ici au niveau 17 (gris jusqu'à 11).
    local levelDone, levelLog = { [972] = true }, {}
    local at17 = {
        level = 17,
        done = function(id) return levelDone[id] == true end,
        inLog = function(id) return levelLog[id] == true end,
        manual = function() return nil end,
    }
    local mixed = { id = "niveaux-hub", quests = { 971, 972, 973, 974, 975 }, niveaux = { 10, 17, 25, 18, 20 },
        requis = { 5, 14, 20, 19, 13 } }
    check(ns.QuestBand(10, 5, at17) == "grise" and ns.QuestBand(25, 20, at17) == "haute"
        and ns.QuestBand(18, 19, at17) == "haute" and ns.QuestBand(20, 13, at17) == nil,
        "niveau réel : grise sous le seuil gris, haute si rouge ou niveau requis pas atteint")
    check(not ns.StepStatus(mixed, at17, {}).done, "niveau réel : le hub attend ses quêtes à ton niveau")
    levelDone[975], levelLog[971] = true, true
    check(ns.StepStatus(mixed, at17, {}).done, "niveau réel : la grise (même prise) et les trop hautes ne bloquent pas")
    check(ns.StepStatus({ id = "tout-gris", quests = { 977 }, niveaux = { 8 }, requis = { 4 } }, at17, {}).done,
        "niveau réel : un hub tout gris est passé")
    check(not ns.StepStatus({ id = "trop-haut", quests = { 978 }, niveaux = { 30 }, requis = { 28 } }, at17, {}).done,
        "niveau réel : un hub tout trop haut attend ton niveau (pas fait)")
    -- Le cadre : ni prendre une grise, ni faire une grise déjà prise ; la rendre si elle est finie.
    local plainStep = ns.plan.rapide[1].steps[1]
    local levelled = {}
    for key, value in pairs(plainStep) do levelled[key] = value end
    levelled.niveaux, levelled.requis = { 22, 15, 15, 22 }, { 20, 10, 10, 20 }
    ns.plan.rapide[1].steps[1] = levelled
    fastLog[3].level = 15
    local greyKinds = {}
    for _, item in ipairs(ns.HubGestures().gestures) do greyKinds[item.kind .. (item.quest or "")] = true end
    check(greyKinds.rendre901 and not greyKinds.faire902 and not greyKinds.prendre903,
        "niveau réel : le cadre ne propose ni de prendre ni de faire une quête grise")
    ns.plan.rapide[1].steps[1], fastLog[3].level = plainStep, 22
    -- La route rapide ne revient pas en arrière : le hub quitté est coché en passant au suivant.
    local onlyStep = ns.plan.rapide[1].steps[1]
    ns.plan.rapide[1].steps[2] = { id = "gs2", label = "Suite : 1 quête", quests = { 906 } }
    ns.GuideRefresh()
    local savedFlag = C_QuestLog.IsQuestFlaggedCompleted
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return id >= 901 and id <= 904 end
    ns.GuideRefresh()
    check(ns.Perso().rapide.hub == "gs2" and (ns.ManualState("gs1") or {}).done == true,
        "niveau réel : le hub quitté reste passé, même si une suite y redevient faisable")
    C_QuestLog.IsQuestFlaggedCompleted = savedFlag
    ns.plan.rapide[1].steps[2], ns.Perso().etapes.gs1, ns.Perso().rapide.hub = nil, nil, nil
    check(ns.plan.rapide[1].steps[1] == onlyStep, "niveau réel : banc remis en état")
    ns.GuideRefresh()
    -- Quêtes chronométrées : seul le jeu connaît le chrono (C_QuestLog.GetQuestTimers), pas Questie.
    local savedClock, chronoClock = GetTime, 1000
    GetTime = function() return chronoClock end
    local running, failedIds = { [902] = 899.6 }, {}
    C_QuestLog.GetQuestTimers = function()
        local list = {}
        for id, left in pairs(running) do list[#list + 1] = { questID = id, questTimer = left } end
        return list
    end
    C_QuestLog.IsFailed = function(id) return failedIds[id] == true end
    check(ns.QuestTimers()[902] == 899.6, "chrono : lu dans le jeu")
    local function tourOf(hubNow)
        local list = {}
        for _, item in ipairs(ns.GestureTour(hubNow, ns.PlayerSpot())) do table.insert(list, item.gesture.kind .. item.gesture.quest) end
        return table.concat(list, ",")
    end
    -- Estimation, carte de 3000 x 2000 m à 7 m/s : loups à 26 s, 5 loups × 25 s, retour 22 s, rendre 10 s
    -- = 183 s ; prendre 903 en passant coûte 17 s. (183 + 17) × 1,3 + 30 = 290 s.
    check(ns.GestureSeconds({ kind = "faire", texts = { "Loup tué : 3/8" } }) == 125
        and ns.GestureSeconds({ kind = "faire", texts = { "Explorer la tour" } }) == 60
        and ns.GestureSeconds({ kind = "rendre" }) == 10, "chrono : temps sur place estimé (5 loups, objectif sans compte, PNJ)")
    local timedHub = ns.HubGestures()
    -- Valeur secrète du client : de type « number », mais toute comparaison lève une erreur.
    local refuse = function() error("attempt to compare a secret number value") end
    local SECRET_SPEED = setmetatable({}, { __lt = refuse, __le = refuse })
    local savedSpeed, savedSecret, realType = GetUnitSpeed, issecretvalue, type
    GetUnitSpeed, issecretvalue = function() return 0, SECRET_SPEED end, function(value) return value == SECRET_SPEED end
    type = function(value) if value == SECRET_SPEED then return "number" end return realType(value) end
    local okSecret = pcall(ns.GestureTour, timedHub, ns.PlayerSpot())
    type, GetUnitSpeed, issecretvalue = realType, savedSpeed, savedSecret
    check(okSecret, "guidage : vitesse de course secrète (Forever) ignorée sans erreur")
    local roomy, _, _, roomyDetour = ns.PickGesture(timedHub.gestures, ns.PlayerSpot())
    check(roomy and roomy.quest == 903 and roomy.kind == "prendre" and roomyDetour and roomyDetour > 10 and roomyDetour < 25
        and timedHub.current[1].quest == 902,
        "chrono : 15 min de marge, la quête à prendre juste à côté passe avant (détour " .. tostring(roomyDetour) .. " s)")
    local roomyTour = tourOf(timedHub)
    check(roomyTour:find("^prendre903,rendre901,faire902,rendre902") ~= nil,
        "chrono : avec de la marge, la tournée glisse les PNJ à portée puis fait la quête (" .. roomyTour .. ")")
    texts = {}
    ns.GuideRefresh()
    local chronoFrame = joinTexts()
    check(chronoFrame:find("14:59", 1, true) ~= nil and chronoFrame:find("le chrono tient", 1, true) ~= nil,
        "chrono : le cadre montre le décompte et dit que le détour tient")
    running[902] = 250
    timedHub = ns.HubGestures()
    local tight = ns.PickGesture(timedHub.gestures, ns.PlayerSpot())
    check(tight and tight.quest == 902 and tight.timed, "chrono : 4 min 10, le détour ne tient plus : la quête chronométrée d'abord")
    local tightTour = tourOf(timedHub)
    -- Au PNJ de rendu, l'autre quête qu'il reprend (901) passe dans la foulée : 0 s de détour.
    check(tightTour:find("^faire902,") ~= nil and tightTour:find("rendre902", 1, true) < tightTour:find("prendre903", 1, true),
        "chrono : la tournée la finit et la rend avant le reste (" .. tightTour .. ")")
    running[902] = 899.6
    ns.GuideRefresh()
    chronoClock = 1800
    texts = {}
    ns.GuidePick()
    local lateFrame = joinTexts()
    check(lateFrame:find("1:39", 1, true) ~= nil and lateFrame:find("CHRONO", 1, true) ~= nil,
        "chrono : le décompte suit l'horloge, et sous la marge la quête repasse devant")
    chronoClock = 1000
    -- Prise hors de la route (autre zone, quête libre), finie : on la rend avant tout.
    QUESTS[950] = { npc = 9001, objectives = {} }
    table.insert(fastLog, { title = "Quête 950", questID = 950, level = 40 })
    C_QuestLog.IsComplete = function(id) return id == 901 or id == 950 end
    running = { [950] = 60 }
    local outside = ns.PickGesture(ns.HubGestures().gestures, ns.PlayerSpot())
    check(outside and outside.quest == 950 and outside.kind == "rendre",
        "chrono : une quête chronométrée hors de la route (et trop haute) se rend quand même en premier")
    -- Sans position (instance, chargement), on ne sait pas estimer : aucun détour.
    running = { [950] = 600 }
    local roomyOutside = ns.PickGesture(ns.HubGestures().gestures, ns.PlayerSpot())
    local blind = ns.PickGesture(ns.HubGestures().gestures, nil)
    check(roomyOutside and roomyOutside.quest == 903 and blind and blind.quest == 950,
        "chrono : 10 min pour rendre à côté, le PNJ d'abord ; sans position, pas de détour")
    table.remove(fastLog)
    QUESTS[950], C_QuestLog.IsComplete = nil, function(id) return id == 901 end
    -- Le module : annonce à l'acceptation, durée apprise, rappels, échec.
    local chronoSaid, printBefore = {}, print
    print = function(line)
        if tostring(line):find("Chillax|r :", 1, true) then table.insert(chronoSaid, tostring(line)) end
        printBefore(line)
    end
    local function heard(text)
        for _, line in ipairs(chronoSaid) do if line:find(text, 1, true) then return true end end
        return false
    end
    ns.db.chronos = nil
    running = { [902] = 899.6 }
    fire("QUEST_ACCEPTED", 902)
    ns.ChronoTick()
    check(heard("quête chronométrée « Quête 902 » : 14:59 pour la finir et la rendre à PNJ 9001"),
        "chrono : annoncé à l'acceptation, avec la durée et à qui le rendre")
    check(ns.ChronoKnown(902) == 900, "chrono : la durée est apprise (" .. tostring(ns.ChronoKnown(902)) .. ")")
    check(#ns.ChronoRunning() == 1 and ns.ChronoRunning()[1].title == "Quête 902", "chrono : suivi pour le bouton de la minicarte")
    chronoClock, running[902] = 1600, 299.6
    ns.ChronoTick()
    check(heard("« Quête 902 » : plus que 4:59 !"), "chrono : rappel à 5 min")
    chronoSaid = {}
    chronoClock, running[902] = 1610, 290
    ns.ChronoTick()
    chronoClock, running[902] = 1850, 59
    ns.ChronoTick()
    local reminders = 0
    for _, line in ipairs(chronoSaid) do if line:find("plus que", 1, true) then reminders = reminders + 1 end end
    check(reminders == 1 and heard("plus que 0:59"), "chrono : un seul rappel quand deux seuils passent d'un coup")
    running, failedIds[902] = {}, true
    ns.ChronoTick()
    check(heard("« Quête 902 » a échoué") and heard("reprends-la chez PNJ 9001"), "chrono : l'échec est dit, avec où la reprendre")
    -- Ratée : plus d'objectif à faire, la reprendre chez son donneur.
    local failedHub = ns.HubGestures()
    local retake, stillDoing = nil, false
    for _, item in ipairs(failedHub.gestures) do
        if item.quest == 902 and item.kind == "reprendre" then retake = item end
        if item.quest == 902 and item.kind == "faire" then stillDoing = true end
    end
    check(retake ~= nil and not stillDoing and retake.npc:find("abandonne-la", 1, true) ~= nil,
        "chrono : une quête ratée devient « reprendre », plus « faire »")
    texts = {}
    ns.GuideRefresh()
    check(joinTexts():find("ratée", 1, true) ~= nil, "chrono : le suivi du cadre la marque ratée")
    failedIds[902] = nil
    -- Avant d'accepter : une durée apprise (ici sur un autre perso) se dit dans la fenêtre du donneur.
    GetQuestID, GetTitleText = function() return 902 end, function() return "Quête 902" end
    chronoSaid = {}
    fire("QUEST_DETAIL")
    check(heard("« Quête 902 » est chronométrée : 15 min une fois acceptée"), "chrono : prévenu avant d'accepter")
    ns.db.chronos[903] = 600
    texts = {}
    ns.GuideRefresh()
    check(joinTexts():find("chrono 10 min", 1, true) ~= nil, "chrono : le geste « prendre » dit la durée connue")
    print, GetQuestID, GetTitleText, ns.db.chronos = printBefore, nil, nil, nil
    ns.ChronoTick()
    GetTime, C_QuestLog.GetQuestTimers, C_QuestLog.IsFailed = savedClock, nil, nil
    ns.GuideRefresh()
    -- Couper la flèche : le cadre part, Questie revient.
    SlashCmdList.CHILLAX("guide off")
    ns.GuideRefresh()
    check(not _G.ChillaxGuide:IsShown() and questieFrame:IsShown() and trackerUpdates > 0 and not ns.QuestieHidden(),
        "/chill guide off : plus de cadre, le suivi Questie revient")
    SlashCmdList.CHILLAX("guide")
    ns.SetGuideOption("questie", false)
    ns.GuideRefresh()
    check(_G.ChillaxGuide:IsShown() and questieFrame:IsShown(), "guidage : flèche avec le suivi Questie gardé")
    ns.SetGuideOption("questie", true)
    ns.GuideRefresh()
    ns.SetFast(false)
    ns.GuideRefresh()
    check(not _G.ChillaxGuide:IsShown() and questieFrame:IsShown(), "guidage : Ultra fast décoché, tout redevient normal")

    ns.Perso().rapide = nil
    ns.plan.phases, ns.plan.rapide, UnitLevel, ns.db.ui.sel.route = saved.phases, saved.rapide, saved.level, saved.sel
    fakeDB.GetQuest, fakeDB.QueryNPCSingle, QuestieLoader.ImportModule = saved.getQuest, saved.npc, saved.import
    fakeDB.QueryItemSingle, fakeDB.QueryObjectSingle = nil, nil
    C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo = saved.flag, saved.num, saved.info
    C_QuestLog.GetQuestObjectives, C_QuestLog.IsComplete, C_QuestLog.GetLogIndexForQuestID = saved.objectives, saved.complete, saved.index
    C_Map.GetPlayerMapPosition, C_Map.GetMapWorldSize, GetPlayerFacing = saved.position, saved.size, saved.facing
    _G.Questie_BaseFrame = nil
end
-- Livres de bibliothèque : compte, paliers, XP, conseil, repères de minicarte, annonce, onglet.
if MODE ~= "real" then
    local data = ns.LivresData()
    check(#data.livres == 40 and #data.paliers == 4, "livres : 40 livres et 4 paliers dans le plan (" .. #data.livres .. ")")
    local byQuest, paliers = {}, {}
    for _, book in ipairs(data.livres) do byQuest[book.quete] = book end
    for _, palier in ipairs(data.paliers) do paliers[palier.livres] = palier end
    local function joinTexts(list)
        local out = {}
        for _, x in ipairs(list) do if type(x) == "string" then table.insert(out, x) end end
        return table.concat(out, "\n")
    end
    local savedFlag, savedBest = C_QuestLog.IsQuestFlaggedCompleted, C_Map.GetBestMapForUnit
    local done, bag = {}, {}
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
    GetItemCount = function(id) return bag[id] or 0 end

    -- 8 livres rendus et l'Almanach de Nar'thalas dans le sac : le prochain livre trouvé est le 10e.
    local n = 0
    for _, book in ipairs(data.livres) do
        if n < 8 and book.quete ~= 78124 and book.quete ~= 78147 then done[book.quete] = true; n = n + 1 end
    end
    bag[209843] = 1
    local bilan = ns.LivresBilan()
    check(bilan.rendus == 8 and bilan.sac == 1 and bilan.sacPar.garion == 1, "livres : 8 rendus, 1 dans le sac pour Garion")
    check(bilan.prochain and bilan.prochain.palier.livres == 10 and bilan.prochain.etat == "livres" and bilan.prochain.manque == 2,
        "livres : palier 10 en vue, encore 2 livres à rendre")
    local lines = {}
    for _, line in ipairs(ns.LivreLignes(byQuest[78147], bilan)) do table.insert(lines, line.text) end
    local said = table.concat(lines, "\n")
    check(said:find("Rapporte ≈ 155 XP", 1, true) ~= nil, "livres : XP mesurée d'un livre de niveau 20 au niveau 24 (155)")
    check(said:find("le 10e, il débloque le palier 10 !", 1, true) ~= nil and said:find("Pendentif d’érudition", 1, true) ~= nil,
        "livres : le 10e livre débloque le palier 10, récompenses listées")
    check(said:find("★ Amulette de l’érudit", 1, true) ~= nil, "livres : conseil paladin au palier 10, l'Amulette")
    check(ns.LivreXP(byQuest[78147], 26) == 125 and ns.LivreXP(byQuest[78147], 35) == 15 and ns.LivreXP(byQuest[78147], 60) == nil,
        "livres : XP réduite au-delà de 5 niveaux d'écart, rien au niveau 60")
    check(ns.LivreConseil(paliers[35], "PALADIN").id == 281637, "livres : paladin, palier 35 → Rempart antique")
    check(ns.LivreConseil(paliers[25], "PALADIN").id == 277258, "livres : paladin, palier 25 → Écu d'élucidation")
    check(ns.LivreConseil(paliers[25], "PRIEST").id == 277260, "livres : prêtre, palier 25 → Lueur nocturne (ni bouclier ni arc)")
    check(ns.LivreConseil(paliers[20], "PRIEST").id == 281635, "livres : prêtre, palier 20 → Anneau de philanthrope")

    -- 20 livres rendus sans le palier 10 : le 10 est prêt, le 20 attend le précédent, puis le niveau 20.
    for k in pairs(done) do done[k] = nil end
    bag[209843] = nil
    n = 0
    for _, book in ipairs(data.livres) do
        if n < 20 then done[book.quete] = true; n = n + 1 end
    end
    bilan = ns.LivresBilan(24)
    check(bilan.paliers[1].etat == "pret" and bilan.paliers[2].etat == "avant" and bilan.paliers[3].manque == 5,
        "livres : palier 10 prêt, palier 20 après le 10, palier 25 à 5 livres")
    done[78150] = true
    bilan = ns.LivresBilan(18)
    check(bilan.paliers[1].etat == "fait" and bilan.paliers[2].etat == "niveau" and bilan.prochain == bilan.paliers[2],
        "livres : palier 20 bloqué par le niveau 20")
    check(ns.LivresBilan(24).paliers[2].etat == "pret", "livres : palier 20 prêt au niveau 24")

    -- Repères : un par lieu de livre à trouver, collé au bord dans ta zone ; le bibliothécaire si un livre attend.
    for k in pairs(done) do done[k] = nil end
    bag[209843] = 1
    check(ns.LivresPins() == 0, "livres : sans HereBeDragons, aucun repère et pas d'erreur")
    local pinCalls, removes = {}, 0
    local fakePins = {
        AddMinimapIconMap = function(self, ref, icon, map, x, y, parent, float)
            table.insert(pinCalls, { icon = icon, map = map, x = x, y = y, float = float })
            return true
        end,
        RemoveAllMinimapIcons = function(self, ref) removes = removes + 1 end,
    }
    LibStub = setmetatable({}, { __call = function(_, name) if name == "HereBeDragons-Pins-2.0" then return fakePins end end })
    local expected = 1
    for _, book in ipairs(data.livres) do
        if book.quete ~= 78124 then expected = expected + #ns.LivreLieux(book) end
    end
    local placed = ns.LivresPins()
    check(placed == expected and #pinCalls == expected and removes == 1,
        "livres : un repère par lieu de livre à trouver + Garion (" .. placed .. " / " .. expected .. ")")
    local duskwood, librarian, edge = nil, nil, 0
    for _, call in ipairs(pinCalls) do
        if call.icon.book and call.icon.book.quete == 78147 then duskwood = call end
        if call.icon.pnj then librarian = call end
        if call.float then edge = edge + 1 end
    end
    check(duskwood and duskwood.map == 1431 and math.abs(duskwood.x - 0.167) < 0.001 and duskwood.float,
        "livres : repère du Bois de la Pénombre, collé au bord de la minicarte")
    check(edge == 1, "livres : seul le livre de ta zone colle au bord (" .. edge .. ")")
    check(librarian and librarian.map == 1453 and librarian.icon.pnj.nom == "Garion Wendell", "livres : Garion en repère, un livre attend")
    local tipLines = {}
    GameTooltip.AddLine = function(self, text) table.insert(tipLines, text) end
    duskwood.icon.scripts.OnEnter(duskwood.icon)
    GameTooltip.AddLine = nil
    local tip = table.concat(tipLines, "\n")
    check(tip:find("Crimes contre l’anatomie", 1, true) ~= nil and tip:find("2 / 10 vers le palier 10", 1, true) ~= nil
        and tip:find("Pendentif d’érudition", 1, true) ~= nil, "livres : infobulle du repère, progression et récompenses possibles")
    texts = {}
    duskwood.icon.scripts.OnClick(duskwood.icon)
    check(panel:IsShown() and ns.db.ui.tab == "livres" and ns.db.ui.sel.livre == 78147
        and joinTexts(texts):find("Livre · À trouver", 1, true) ~= nil, "livres : clic sur un repère, onglet Livres sur ce livre")
    ns.LivresReglages().pins = false
    check(ns.LivresPins() == 0 and removes == 2, "livres : repères coupés")
    ns.LivresReglages().pins = nil

    -- Annonce : une fois par livre et par session ; les livres du sac là où est le bibliothécaire.
    C_Map.GetBestMapForUnit = function() return 1432 end
    local spoken = ns.LivresAnnonce()
    check(#spoken == 2 and spoken[1]:find("repère sur la minicarte", 1, true) ~= nil, "livres : annonce des deux livres du Loch Modan")
    check(#ns.LivresAnnonce() == 0, "livres : annonce une seule fois par session")
    C_Map.GetBestMapForUnit = function() return 1453 end
    spoken = ns.LivresAnnonce()
    check(#spoken == 1 and spoken[1]:find("1 livre à rendre à Garion Wendell", 1, true) ~= nil, "livres : annonce des livres à rendre à Hurlevent")
    C_Map.GetBestMapForUnit = savedBest

    -- Onglet : en-tête, à rendre, palier en vue avec le conseil, tableau ; autre palier ; filtre de zone.
    ns.db.ui.sel.livre, ns.db.ui.sel.livres, ns.db.ui.sel.livresPalier = nil, nil, nil
    ns.db.ui.tab = "livres"; texts = {}; ns.Render()
    local page = joinTexts(texts)
    check(page:find("Livres de bibliothèque", 1, true) ~= nil and page:find("1 dans ton sac", 1, true) ~= nil
        and page:find("Garion Wendell", 1, true) ~= nil and page:find("★ Amulette de l’érudit", 1, true) ~= nil
        and page:find("Livres de niveau 60", 1, true) ~= nil, "onglet Livres : en-tête, à rendre, palier 10 conseillé, tableau")
    ns.db.ui.sel.livresPalier = 84394; texts = {}; ns.Render()
    page = joinTexts(texts)
    check(page:find("★ Rempart antique", 1, true) ~= nil and page:find("conseillé pour toi", 1, true) ~= nil, "onglet Livres : palier 35, Rempart antique conseillé")
    ns.db.ui.sel.livres = "ici"; texts = {}; ns.Render()
    page = joinTexts(texts)
    check(page:find("Crimes contre l’anatomie", 1, true) ~= nil and page:find("Runes des rois-sorciers", 1, true) == nil,
        "onglet Livres : filtre « Dans cette zone »")

    C_QuestLog.IsQuestFlaggedCompleted, GetItemCount, LibStub = savedFlag, nil, nil
    ns.db.ui.sel.livre, ns.db.ui.sel.livres, ns.db.ui.sel.livresPalier, ns.db.ui.tab = nil, nil, nil, "route"
end
if MODE == "real" then
    local bilan = ns.LivresBilan()
    print(string.format("LIVRES : %d / %d rendus, %d dans le sac, prochain palier %s", bilan.rendus, bilan.total, bilan.sac,
        bilan.prochain and (bilan.prochain.palier.livres .. " (" .. bilan.prochain.etat .. ")") or "aucun"))
end
-- Plan réel : chaque alternative remplace une phase qui existe, sans réutiliser un id d'étape.
if MODE == "real" then
    local phaseIds, stepIds, duplicates = {}, {}, {}
    local function addSteps(phase)
        for _, step in ipairs(phase.steps or {}) do
            if stepIds[step.id] then table.insert(duplicates, step.id) end
            stepIds[step.id] = true
        end
    end
    local questIds = {}
    for _, phase in ipairs(ns.plan.phases) do
        phaseIds[phase.id] = phase; addSteps(phase)
        for _, step in ipairs(phase.steps or {}) do
            for _, questID in ipairs(step.quests or {}) do questIds[questID] = true end
        end
    end
    local planSteps = {}
    for id in pairs(stepIds) do planSteps[id] = true end
    local orphans = {}
    for _, alt in ipairs(ns.plan.alternatives or {}) do
        local replaced = ns.Replaced(alt)
        if #replaced == 0 then table.insert(orphans, alt.id) end
        for _, id in ipairs(replaced) do
            if not phaseIds[id] then table.insert(orphans, alt.id .. ">" .. id) end
        end
        for _, id in ipairs(alt.retire or {}) do
            local known = type(id) == "number" and questIds[id] or planSteps[id]
            if not known then table.insert(orphans, alt.id .. " retire " .. tostring(id)) end
        end
        addSteps(alt)
    end
    check(#orphans == 0, "plan réel : chaque alternative remplace et retire ce qui existe (" .. table.concat(orphans, ", ") .. ")")
    -- Route Ultra fast : des phases rapides, chaque étape cochée par ses quêtes, tranches de 1 à 60.
    local fastBad, fastQuests, top = {}, 0, 0
    for _, phase in ipairs(ns.plan.rapide or {}) do
        if phaseIds[phase.id] then table.insert(fastBad, "id " .. phase.id) end
        phaseIds[phase.id] = phase; addSteps(phase)
        if not phase.rapide or type(phase.range) ~= "table" or not phase.trajet and phase.id ~= "r-nord" then
            table.insert(fastBad, phase.id)
        end
        top = math.max(top, phase.range and phase.range[2] or 0)
        for _, step in ipairs(phase.steps or {}) do
            if #(step.quests or {}) == 0 then table.insert(fastBad, step.id .. " sans quête") end
            fastQuests = fastQuests + #(step.quests or {})
        end
    end
    print("ULTRA FAST : " .. #(ns.plan.rapide or {}) .. " zones, " .. fastQuests .. " quêtes, jusqu'au niveau " .. top)
    check(#(ns.plan.rapide or {}) >= 20 and #fastBad == 0 and top == 60 and ns.plan.rapide[1].range[1] == 1,
        "plan réel : route Ultra fast complète de 1 à 60 (" .. table.concat(fastBad, ", ") .. ")")
    -- Hubs bloqués : les quêtes lancées par un objet sont en bonus, dans leur hub. Le cas de Docteur :
    -- ferme des Froncebouille, 36, 64 et 151 rendues, l'acte de propriété (184) jamais tombé.
    local bonusBad, bonusCount = {}, 0
    for _, phase in ipairs(ns.plan.rapide or {}) do
        for _, step in ipairs(phase.steps) do
            for _, questID in ipairs(step.bonus or {}) do
                bonusCount = bonusCount + 1
                local inStep = false
                for _, other in ipairs(step.quests) do if other == questID then inStep = true end end
                if not inStep then table.insert(bonusBad, step.id .. ":" .. questID) end
            end
        end
    end
    check(bonusCount > 0 and #bonusBad == 0, "plan réel : " .. bonusCount .. " quêtes lancées par un objet, en bonus dans leur hub")
    local furlbrow
    for _, step in ipairs((ns.plan.rapide[3] or {}).steps or {}) do
        for _, questID in ipairs(step.quests) do if questID == 184 then furlbrow = step end end
    end
    local docteurDone = { [36] = true, [64] = true, [151] = true }
    local docteur = { done = function(id) return docteurDone[id] == true end, inLog = function() return false end,
        manual = function() return nil end }
    check(furlbrow and ns.StepStatus(furlbrow, docteur, {}).done,
        "plan réel : ferme des Froncebouille faite sans l'acte de propriété (le blocage de Docteur)")
    -- Trajets : chaque zone dit comment la rejoindre ; chaque vol part vers un point de vol pris plus tôt
    -- sur la route (sinon une note dit quoi faire) ; chaque point de vol est un vrai maître de cette carte ;
    -- le dernier déplacement arrive sur une carte de la zone.
    local legBad, legCount, knownFlight, masters = {}, 0, {}, {}
    for _, entry in ipairs(ns.plan.vols or {}) do masters[entry.pnj .. ":" .. entry.map] = true end
    for index, phase in ipairs(ns.plan.rapide or {}) do
        local legs = phase.voyage or {}
        if index > 1 and #legs == 0 then table.insert(legBad, phase.id .. " sans trajet") end
        local lastMove
        for _, leg in ipairs(legs) do
            legCount = legCount + 1
            if not ns.LEG_LOOK[leg.type] or not leg.texte or #leg.texte:gsub("[\128-\191]", "") > 30 then table.insert(legBad, phase.id .. " texte") end
            if leg.type == "vol" and not knownFlight[leg.vers] and not leg.note then
                table.insert(legBad, phase.id .. " vol " .. leg.vers .. " inconnu")
            end
            if leg.type == "pv" then
                if not masters[leg.pnj .. ":" .. leg.sur] then table.insert(legBad, phase.id .. " maître " .. leg.pnj) end
                knownFlight[leg.sur] = true
            end
            if leg.type == "foyer" and not leg.lieu then table.insert(legBad, phase.id .. " foyer") end
            if leg.vers then lastMove = leg.vers end
        end
        if lastMove and not ns.PhaseHasMap(phase, lastMove) then table.insert(legBad, phase.id .. " arrivée") end
    end
    -- Niveau réel : chaque étape rapide connaît le niveau et le niveau requis de ses quêtes ; à 17, les
    -- quêtes grises de Thelsamar (rats, boudins) ne comptent plus.
    local levelBad = {}
    for _, phase in ipairs(ns.plan.rapide or {}) do
        for _, step in ipairs(phase.steps) do
            if #(step.niveaux or {}) ~= #step.quests or #(step.requis or {}) ~= #step.quests then
                table.insert(levelBad, step.id)
            end
        end
    end
    local thelsamar = ns.plan.rapide[4].steps[1]
    local nobody = { done = function() return false end, inLog = function() return false end, manual = function() return nil end }
    nobody.level = 16
    local _, _, needed16 = ns.StepCounts(thelsamar, nobody, {})
    nobody.level = 17
    local _, _, needed17 = ns.StepCounts(thelsamar, nobody, {})
    check(#levelBad == 0 and thelsamar.id == "r-loch-1" and needed17 < needed16,
        "plan réel : niveaux connus, Thelsamar demande moins à 17 qu'à 16 (" .. tostring(needed16) .. " → "
        .. tostring(needed17) .. ", " .. table.concat(levelBad, ", ") .. ")")
    check(legCount > 40 and #legBad == 0, "plan réel : " .. legCount .. " étapes de trajet, vols vers des points déjà pris ("
        .. table.concat(legBad, ", ") .. ")")
    -- Ordre des hubs (feuille-de-route/rapide/ordre.py) : le plus court chemin, mais un hub ne passe devant
    -- un autre que si sa quête la plus basse a au plus 1 niveau de plus ; le premier reste le plus bas ;
    -- chaque identifiant r-<zone>-N reste unique (les cases cochées restent attachées à leur hub).
    local orderBad, moved, seenIds = {}, 0, {}
    for _, phase in ipairs(ns.plan.rapide or {}) do
        local lows = {}
        for index, step in ipairs(phase.steps) do
            local low = math.huge
            for _, level in ipairs(step.niveaux or {}) do low = math.min(low, level) end
            lows[index] = low
            if seenIds[step.id] then table.insert(orderBad, step.id .. " en double") end
            seenIds[step.id] = true
            if step.id ~= phase.id .. "-" .. index then moved = moved + 1 end
        end
        for index = 1, #lows do
            local rest = math.huge
            for later = index, #lows do rest = math.min(rest, lows[later]) end
            if lows[index] > rest + 1 then table.insert(orderBad, phase.steps[index].id) end
        end
        if phase.steps[1] and phase.steps[1].id ~= phase.id .. "-1" then table.insert(orderBad, phase.id .. " tête") end
    end
    check(#orderBad == 0 and moved > 0, "plan réel : hubs par le plus court chemin sans sauter de niveau, ids gardés ("
        .. moved .. " déplacés ; " .. table.concat(orderBad, ", ") .. ")")
    local lakeNames = {}
    for _, option in ipairs(ns.ZoneOptions(phaseIds["comte-lac"])) do table.insert(lakeNames, option.court or option.title) end
    print("ZONES comte-lac : " .. table.concat(lakeNames, " | "))
    check(#lakeNames == 2 and lakeNames[2] == "Sombrivage", "plan réel : Sombrivage au choix pour Comté-du-Lac")
    check(#duplicates == 0, "plan réel : ids d'étapes uniques (" .. table.concat(duplicates, ", ") .. ")")
    local names = {}
    for _, option in ipairs(ns.ZoneOptions(phaseIds.paluns)) do table.insert(names, option.court or option.title) end
    print("ZONES paluns : " .. table.concat(names, " | "))
    check(#names == 3, "plan réel : trois zones au choix pour les Paluns")
    local savedZones = ns.Perso().zones
    ns.SetZone("paluns", "orneval")
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = "paluns"; texts = {}; ns.Render()
    check(joinTexts():find("Orneval : Astranaar et la forêt", 1, true) ~= nil, "plan réel : le détail montre Orneval une fois choisie")
    ns.SetZone("comte-lac", "sombrivage")
    local route = {}
    for _, leg in ipairs(ns.Legs(ns.Me())) do
        if #route < 8 then table.insert(route, leg.id) end
    end
    print("ROUTE sombrivage : " .. table.concat(route, " > "))
    check(table.concat(route, ","):find("sentinelles,sombrivage,sombre-comte", 1, true) ~= nil,
        "plan réel : Sombrivage après la Colline des sentinelles, puis la Pénombre")
    for _, id in ipairs({ "littoral", "ouest", "hurlevent-si7" }) do
        check(not ("," .. table.concat(route, ",") .. ","):find("," .. id .. ",", 1, true), "plan réel : plus de " .. id .. " avec Sombrivage")
    end
    local moment = ns.DungeonMoment(phaseIds.defias, ns.Legs(ns.Me()))
    print("DONJON defias : " .. tostring(moment and moment.id))
    -- Le prêtre : Couture 75/150 et Enchantement 47/75. Tranches contiguës, et la bonne étape en avant.
    local savedSkillLines = skillLines
    skillLines = {
        { name = "Métiers", isHeader = true },
        { name = "Couture", isHeader = false, rank = 75, maxRank = 150 },
        { name = "Enchantement", isHeader = false, rank = 47, maxRank = 75 },
    }
    local focusOf = {}
    for _, id in ipairs({ "couture", "enchantement" }) do
        local objectif
        for _, o in ipairs(ns.plan.objectifs) do if o.id == id then objectif = o end end
        -- Un bâtonnet runique (palier objet avec recette) entre deux tranches donne le point qui manque.
        local last, holes, bridge = nil, {}, false
        for _, palier in ipairs(objectif and objectif.paliers or {}) do
            if palier.de then
                local ok = (last == nil and palier.de <= 2) or palier.de == last or (bridge and palier.de == last + 1)
                if not ok then table.insert(holes, tostring(last) .. "→" .. palier.de) end
                last, bridge = palier.a, false
            elseif palier.type == "objet" and palier.recette then
                bridge = true
            end
        end
        check(objectif ~= nil and last == 300 and #holes == 0,
            "plan réel : " .. id .. " monte jusqu'à 300 sans trou (" .. table.concat(holes, ", ") .. ")")
        local items, chosen = ns.RouteState(objectif)
        focusOf[id] = chosen and items[chosen].palier.id
    end
    print("PRÊTRE couture → " .. tostring(focusOf.couture) .. " · enchantement → " .. tostring(focusOf.enchantement))
    check(focusOf.couture == "couture-laine", "prêtre : la couture reprend aux rouleaux de laine")
    check(focusOf.enchantement == "ench-plastron-mediocre", "prêtre : l'enchantement en est au plastron (Endurance médiocre)")
    skillLines[3].rank = 50
    local items, chosen = ns.RouteState((function() for _, o in ipairs(ns.plan.objectifs) do if o.id == "enchantement" then return o end end end)())
    check(chosen and items[chosen].palier.id == "ench-compagnon", "prêtre : à 50, apprendre Compagnon passe devant")
    skillLines = savedSkillLines
    check(moment ~= nil and moment.cote == nil, "plan réel : les Mortemines ont un moment sur le trajet")
    -- Un reroll de niveau 1 en Ultra fast commence à Comté-du-Nord ; au niveau 24, une zone à sa mesure.
    local savedLevel = UnitLevel
    UnitLevel = function() return 1 end
    ns.SetFast(true)
    local fastPhase = ns.NextStep()
    check(fastPhase and fastPhase.id == "r-nord", "plan réel : Ultra fast au niveau 1, Comté-du-Nord")
    UnitLevel = savedLevel
    fastPhase = ns.NextStep()
    print("ULTRA FAST niveau 24 : " .. tostring(fastPhase and fastPhase.id))
    check(fastPhase and fastPhase.rapide and ns.PhaseFit(fastPhase, 24) == "ok", "plan réel : Ultra fast au niveau 24, une zone à sa mesure")
    -- Guidage sur le plan réel : le hub en cours donne des gestes et une tournée, sans erreur.
    -- Les quêtes prenables du banc sont factices : Questie « ne sait pas », le guidage les propose.
    local savedImport = QuestieLoader.ImportModule
    QuestieLoader.ImportModule = function(self, name)
        if name == "AvailableQuests" then return nil end
        return savedImport(self, name)
    end
    local realHub = ns.HubGestures()
    local realTour = realHub and ns.GestureTour(realHub, ns.PlayerSpot()) or {}
    print("GUIDAGE niveau 24 : " .. tostring(realHub and realHub.step.id) .. ", " .. #(realHub and realHub.gestures or {})
        .. " gestes, tournée de " .. #realTour)
    check(realHub and #realHub.gestures > 0 and #realTour > 0, "plan réel : le guidage trouve le hub en cours et sa tournée")
    ns.GuideRefresh()
    check(_G.ChillaxGuide and _G.ChillaxGuide:IsShown(), "plan réel : le cadre de guidage s'affiche en Ultra fast")
    QuestieLoader.ImportModule = savedImport
    ns.SetFastTarget(40)
    UnitLevel = function() return 40 end
    local normal = ns.NextStep()
    print("APRÈS ULTRA FAST (40) : " .. tostring(normal and normal.id))
    check(normal and not normal.rapide and normal.range[2] >= 40, "plan réel : à la cible, la route normale reprend à ton niveau")
    UnitLevel = savedLevel
    ns.Perso().rapide = nil
    ns.Perso().zones = savedZones
    ns.db.ui.sel.route = nil
end
-- Route rapide qui suit le joueur : quêtes impossibles, zone laissée avec ses restes, hub trop haut, livraison
-- lointaine. Le cas de départ : au niveau 22 en Orneval, la route renvoyait en Sombrivage pour des quêtes
-- dont celle d'avant, grise, n'était pas faite.
if MODE ~= "real" then
    local saved = { rapide = ns.plan.rapide, level = UnitLevel, flag = C_QuestLog.IsQuestFlaggedCompleted, map = currentMap,
        index = C_QuestLog.GetLogIndexForQuestID, entries = C_QuestLog.GetNumQuestLogEntries, info = C_QuestLog.GetInfo,
        complete = C_QuestLog.IsComplete, objectives = C_QuestLog.GetQuestObjectives, taxi = UnitOnTaxi, bridge = ns.Questie,
        fast = ns.Perso().rapide, etapes = ns.Perso().etapes, passages = ns.db.passages, pv = ns.Perso().pv, print = print }
    local level, done, log, complete, info, links, npcs = 22, {}, {}, {}, {}, {}, {}
    UnitLevel = function() return level end
    C_QuestLog.IsQuestFlaggedCompleted = function(id) return done[id] == true end
    C_QuestLog.GetLogIndexForQuestID = function(id) for i, q in ipairs(log) do if q.questID == id then return i end end end
    C_QuestLog.GetNumQuestLogEntries = function() return #log end
    C_QuestLog.GetInfo = function(i) return log[i] end
    C_QuestLog.IsComplete = function(id) return complete[id] == true end
    C_QuestLog.GetQuestObjectives = function(id) return (info[id] or {}).texts or {} end
    UnitOnTaxi = function() return false end
    local available = {}
    ns.Questie = setmetatable({
        QuestInfo = function(id) return info[id] or { name = "Quête " .. id, level = 20, requiredLevel = 10 } end,
        QuestLinks = function(id) return links[id] end,
        IsAvailable = function(id) return available[id] ~= false end,
        AvailableReady = function() return true end,
        NpcPosition = function(id) return npcs[id] end,
        NpcName = function(id) return "PNJ " .. id end,
        ObjectivePoints = function() return {} end,
    }, { __index = saved.bridge })
    local function step(id, quests, level_, extra)
        local out = { id = id, label = id, quests = quests, niveaux = {}, requis = {}, ou = { { zone = "Zone", map = 1439, x = 50, y = 50 } } }
        for i = 1, #quests do out.niveaux[i], out.requis[i] = level_, 10 end
        for key, value in pairs(extra or {}) do out[key] = value end
        return out
    end
    local first = { id = "za", rapide = true, title = "Zone A", range = { 12, 20 }, maps = { 1439 }, steps = {
        step("za1", { 7001, 7002, 7003, 7004, 7005, 7006, 7007, 7008 }, 20), step("za2", { 7011, 7012 }, 20), step("za3", { 7021, 7022 }, 20) } }
    local second = { id = "zb", rapide = true, title = "Zone B", range = { 19, 29 }, maps = { 1440 },
        steps = { step("zb1", { 7101, 7102 }, 21), step("zb2", { 7111 }, 21) } }
    local third = { id = "zc", rapide = true, title = "Zone C", range = { 23, 31 }, maps = { 1437 }, steps = { step("zc1", { 7201 }, 25) } }
    ns.plan.rapide = { first, second, third }
    local function reset()
        level, done, log, complete, info, links, npcs, available = 22, {}, {}, {}, {}, {}, {}, {}
        ns.Perso().rapide, ns.Perso().etapes = nil, {}
        ns.SetFast(true)
        for id = 7001, 7008 do done[id] = true end
    end
    local function nextId() local _, found = ns.NextStep(); return found and found.id end

    -- Quêtes impossibles.
    reset(); currentMap = 1439
    links[7011], links[7012] = { single = { 7090 } }, { single = { 7090 } }
    links[7090] = { level = 14 }
    check(nextId() == "za3", "route vivante : la quête d'avant est grise et pas faite → sa suite ne retient pas le hub (" .. tostring(nextId()) .. ")")
    links[7090].level = 18
    check(nextId() == "za2", "route vivante : une quête d'avant encore à ton niveau garde sa suite")
    links[7090].level, done[7090] = 14, true
    check(nextId() == "za2", "route vivante : la quête d'avant faite, même grise, garde sa suite")
    done[7090], log = nil, { { title = "Avant", questID = 7090, level = 14 } }
    check(nextId() == "za2", "route vivante : la quête d'avant dans le journal garde sa suite")
    log, links = {}, { [7011] = { exclusive = { 7091 } }, [7012] = { group = { 7092, 7093 } }, [7092] = { level = 18 }, [7093] = { level = 14 } }
    done[7091] = true
    check(not ns.QuestReachable(7011, ns.Me()), "route vivante : l'autre version de la quête est faite → impossible")
    check(not ns.QuestReachable(7012, ns.Me()), "route vivante : il faut toutes les quêtes d'avant, une grise suffit à bloquer")
    done[7093] = true
    check(ns.QuestReachable(7012, ns.Me()), "route vivante : la quête grise du groupe faite, la suite est possible")
    done[7093], links[7093].exclusive, done[7094] = nil, { 7094 }, true
    check(ns.QuestReachable(7012, ns.Me()), "route vivante : l'autre version de la quête d'avant ouvre aussi la suite")
    links = { [7011] = { single = { 7012 }, level = 20 }, [7012] = { single = { 7011 }, level = 20 } }
    check(ns.QuestReachable(7011, ns.Me()), "route vivante : une boucle dans les données ne fige rien")
    links = { [7011] = { single = { 7095, 7096 } }, [7095] = { level = 14 }, [7096] = { level = 20 } }
    check(ns.QuestReachable(7011, ns.Me()), "route vivante : une seule des quêtes d'avant suffit")

    links = { [7011] = { single = { 7095, 7096 } }, [7095] = { single = { 7097 }, level = 20 },
        [7096] = { single = { 7097 }, level = 20 }, [7097] = { level = 14 } }
    check(not ns.QuestReachable(7011, ns.Me()), "route vivante : deux chemins vers la même quête grise, tous deux fermés")
    -- L'adapter : lu dans Questie champ par champ, une seule fois ; une quête inconnue sera redemandée.
    local asked, known, savedQuery = 0, false, fakeDB.QueryQuestSingle
    fakeDB.QueryQuestSingle = function(id, name)
        asked = asked + 1
        return known and ({ questLevel = 17, preQuestSingle = { 7098 }, preQuestGroup = {} })[name] or nil
    end
    check(saved.bridge.QuestLinks(7099) == nil, "questie : quête inconnue, pas de liens")
    known = true
    local read = saved.bridge.QuestLinks(7099)
    local before = asked
    check(read.level == 17 and read.single[1] == 7098 and read.group == nil and read.exclusive == nil
        and saved.bridge.QuestLinks(7099) == read and asked == before, "questie : les liens d'une quête, lus une seule fois")
    fakeDB.QueryQuestSingle = savedQuery

    -- Restes d'une zone : 8 quêtes faites sur 12, il en reste 4 (un tiers), puis 3 (un quart).
    reset(); currentMap = 1440
    check(nextId() == "za2", "restes : en zone B avec un tiers de la zone A à faire, on finit la zone A")
    done[7011] = true
    check(nextId() == "zb1", "restes : en zone B avec un quart ou moins à faire en A, la route continue en B")
    check(select(2, ns.LegStates())[first].left and select(2, ns.LegStates())[first].skipped, "restes : la zone A est marquée laissée")
    currentMap = 1439
    check(nextId() == "za2", "restes : encore dans la zone A, on finit ses quêtes")
    UnitOnTaxi, currentMap = function() return true end, 1440
    check(nextId() == "za2", "restes : survoler la zone B ne fait pas quitter la zone A")
    UnitOnTaxi, level = function() return false end, 16
    check(nextId() == "za2", "restes : la zone B encore trop haute, on reste sur la zone A")
    level, currentMap = 19, 1453
    check(nextId() == "za2", "restes : ailleurs, sous le niveau de sortie, on revient finir la zone A")
    level = 20
    check(nextId() == "zb1", "restes : ailleurs, au niveau de sortie avec trois quêtes ou moins, on passe à la suite")
    log, info[7012] = { { title = "En cours", questID = 7012, level = 20 } },
        { name = "En cours", level = 20, requiredLevel = 10, finisherId = 91, texts = { { text = "Ours : 0/5", finished = false } } }
    npcs[91] = { map = 1439, x = 40, y = 40 }
    check(nextId() == "za2", "restes : une quête en cours dans la zone A y ramène")
    complete[7012], npcs[91] = true, { map = 1457, x = 40, y = 40 }
    check(nextId() == "zb1", "restes : finie et à rendre dans une autre zone, elle n'y ramène pas")
    log, complete, ns.Perso().etapes = {}, {}, { za3 = { done = false, at = 1 } }
    currentMap = 1440
    check(nextId() == "za2", "restes : un hub décoché à la main garde la zone ouverte")

    -- Le guidage coche la zone laissée : repasser par la zone A (le bateau) ne la rouvre pas.
    reset(); currentMap, done[7011] = 1440, true
    local said = {}
    print = function(text) said[#said + 1] = tostring(text) end
    ns.GuideRefresh()
    print = saved.print
    local told = 0
    for _, line in ipairs(said) do if line:find("Zone A laissé derrière", 1, true) then told = told + 1 end end
    check((ns.ManualState("za2") or {}).done and (ns.ManualState("za3") or {}).done and not ns.ManualState("zb1") and told == 1,
        "restes : les hubs laissés sont cochés et le chat le dit une fois (" .. told .. ")")
    currentMap = 1439
    check(nextId() == "zb1", "restes : de passage en zone A ensuite, la route reste sur la zone B")

    -- Hub trop haut : les autres hubs de la zone d'abord ; plus rien à faire, la zone suivante si l'attente est longue.
    reset(); currentMap = 1440
    for _, id in ipairs({ 7011, 7012, 7021, 7022 }) do done[id] = true end
    second.steps[1], level = step("zb1", { 7101, 7102 }, 28), 22
    check(nextId() == "zb2", "attente : un hub trop haut cède la place au hub suivant de la zone")
    done[7111] = true
    check(nextId() == "zc1", "attente : plus que du trop haut (deux niveaux d'écart), on passe à la zone suivante")
    level = 23
    check(nextId() == "zb1", "attente : à un niveau près, on attend dans la zone")
    level = 24
    check(nextId() == "zb1" and not ns.StepWaits(second.steps[1], ns.Me()), "attente : au bon niveau, le hub redevient à faire")
    level, third.range = 22, { 30, 35 }
    check(nextId() == "zb1", "attente : la zone suivante trop haute aussi, on reste")
    third.range, second.steps[1] = { 23, 31 }, step("zb1", { 7101, 7102 }, 21)

    -- Livraison lointaine : rendue, pas « à faire », et le hub vide se passe quand même.
    reset(); currentMap = 1439
    log = { { title = "Livraison", questID = 7012, level = 20 } }
    info[7012] = { name = "Livraison", level = 20, requiredLevel = 10, finisherId = 92, delivery = true }
    npcs[92], available[7011] = { map = 1457, x = 30, y = 30 }, false
    local hub = ns.HubGestures()
    local far, others = nil, 0
    for _, gesture in ipairs(hub.gestures) do
        if gesture.quest == 7012 then far = gesture elseif not gesture.ahead then others = others + 1 end
    end
    check(hub.step.id == "za2" and far and far.kind == "rendre" and far.ailleurs and others == 0,
        "livraison : sans objectif, elle est à rendre, et se rend hors de la zone")
    local now, savedTime = 5000, GetTime
    GetTime = function() return now end
    ns.GuideEngine.skipEmptyHub(hub)
    now = now + ns.GUIDE.vide + 1
    print = function() end
    local passed = ns.GuideEngine.skipEmptyHub(hub)
    print, GetTime = saved.print, savedTime
    check(passed and (ns.ManualState("za2") or {}).done, "livraison : elle ne retient pas un hub où il n'y a plus rien")
    local near = { kind = "prendre", quest = 1, map = 1439, x = 90, y = 90 }
    check(ns.PickGesture({ far, near }, { map = 1439, x = 10, y = 10 }) == near, "livraison : ce qui se fait dans la zone passe avant")
    check(ns.PickGesture({ far }, { map = 1439, x = 10, y = 10 }) == nil, "livraison : seule, la flèche ne part pas hors de la route")
    far.enPassant = nil
    check(ns.PickGesture({ far }, { map = 1439, x = 10, y = 10 }) == far, "livraison : hors de l'Ultra fast, elle reste proposée")
    -- Une escorte de la zone A qui se termine en zone B se rend en passant.
    reset(); currentMap = 1440
    for _, id in ipairs({ 7011, 7012, 7021 }) do done[id] = true end
    log, complete[7022] = { { title = "Escorte", questID = 7022, level = 18 } }, true
    info[7022], npcs[93] = { name = "Escorte", level = 18, requiredLevel = 10, finisherId = 93 }, { map = 1440, x = 22, y = 53 }
    local turnIn
    hub = ns.HubGestures()
    for _, gesture in ipairs(hub.gestures) do if gesture.quest == 7022 then turnIn = gesture end end
    check(hub.step.id == "zb1" and turnIn and turnIn.kind == "rendre" and not turnIn.ailleurs,
        "route vivante : une quête d'une autre zone, finie et rendue ici, est proposée")

    -- Trajet depuis une carte qu'aucune étape ne prévoit.
    reset()
    first.voyage = { { type = "marche", sur = 1432, vers = 1437, texte = "À pied : Menethil" },
        { type = "bateau", sur = 1437, vers = 1439, texte = "Bateau pour Auberdine" },
        { type = "pv", sur = 1439, pnj = 94, texte = "Point de vol : Auberdine" } }
    local fake = { phase = first, step = first.steps[2], gestures = {} }
    ns.db.passages, ns.Perso().pv = nil, nil
    check(ns.Travel(fake, { map = 1440, x = 30, y = 30 }).leg.texte == "À pied : Menethil", "trajet : sans rien de mieux, le trajet du plan")
    ns.db.passages = { [1440] = { [1439] = { x = 30, y = 1 } } }
    local walkLeg = ns.Travel(fake, { map = 1440, x = 30, y = 30 })
    check(walkLeg.leg.type == "marche" and walkLeg.leg.vers == 1439 and walkLeg.target.x == 30 and #walkLeg.legs == 1,
        "trajet : de la zone voisine, à pied par le passage connu, pas par Menethil")
    check(ns.Travel(fake, { map = 1432, x = 30, y = 30 }).leg.vers == 1437, "trajet : sur une carte du trajet, le plan ne change pas")
    first.voyage = nil

    ns.plan.rapide, UnitLevel, currentMap, UnitOnTaxi, ns.Questie = saved.rapide, saved.level, saved.map, saved.taxi, saved.bridge
    C_QuestLog.IsQuestFlaggedCompleted, C_QuestLog.GetLogIndexForQuestID = saved.flag, saved.index
    C_QuestLog.GetNumQuestLogEntries, C_QuestLog.GetInfo = saved.entries, saved.info
    C_QuestLog.IsComplete, C_QuestLog.GetQuestObjectives = saved.complete, saved.objectives
    ns.Perso().rapide, ns.Perso().etapes, ns.Perso().pv, ns.db.passages = saved.fast, saved.etapes, saved.pv, saved.passages
    ns.GuideRefresh()
end
if MODE ~= "real" then
    -- Phase 3 : Locale (enUS fallback + frFR), Item IDs, GearAdvisor (Paladin & Prêtre), Talents, PackRegistry.
    ns.SetLocale("enUS")
    check(ns.T("tab_sac") == "Bags" and ns.T("section_gear") == "Recommended gear" and ns.T("cle_inconnue") == "cle_inconnue",
        "locale : enUS et repli sur clé brute")
    check(ns.T("persos_heading") == "One profile per character" and ns.T("class_PRIEST") == "Priest"
        and ns.T("bags_prof_section") == "For your professions" and ns.T("livres_heading") == "Library Books",
        "locale : vues Sac, Persos, Livres traduites en enUS")
    ns.SetLocale("frFR")
    check(ns.T("tab_sac") == "Sac" and ns.T("section_gear") == "Équipement conseillé",
        "locale : frFR restauré")

    -- Item IDs indépendants de la langue (client enUS : Iron Ore / Wool Cloth).
    check(ns.RAW_BY_ID[2772] and ns.RAW_BY_ID[2772].into == 3575 and ns.RAW_BY_ID[2592].into == 2997,
        "itemID : table de conversion minerais et tissus")
    local enEntry = { id = 2772, key = "iron ore", count = 6, quality = 1 }
    local fate, keep, targetId, ratio, byId = ns.ItemFate(enEntry, {}, { [3575] = 4 })
    check(fate == "garder" and keep == 4 and targetId == 3575 and ratio == 1 and byId == true,
        "itemID : Iron Ore (2772) gardé pour un besoin de Iron Bar (3575) en anglais")

    local savedBags = ns.Bags
    ns.Bags = function()
        return { used = 2, total = 16, partial = false, items = {
            { id = 2592, key = "wool cloth", name = "Wool Cloth", count = 12, quality = 1 },
            { id = 2997, key = "bolt of wool cloth", name = "Bolt of Wool Cloth", count = 2, quality = 1 },
        } }
    end
    local haveBolts, rawBolts, rawKind = ns.BagCount("Rouleau d'étoffe de laine", 2997)
    check(haveBolts == 2 and rawBolts == 4 and rawKind == "tissu",
        "itemID : Wool Cloth (12) compté comme 4 rouleaux de laine même sous nom anglais")
    ns.Bags = savedBags

    -- GearAdvisor : Prêtre Ombre (puissance des sorts, pas de bouclier) vs Sacré vs Paladin Protection.
    local priestShadow = { key = "TestPriest-R", class = "PRIEST", faction = "Alliance", level = 24 }
    local priestHoly = { key = "TestHoly-R", class = "PRIEST", faction = "Alliance", level = 24 }
    ns.SetGearSpec("ombre", priestShadow.key)
    ns.SetGearSpec("sacre", priestHoly.key)
    local rewards = {
        { nom = "Bouclier lourd", type = "Bouclier", stats = { ["Défense"] = 10, Endurance = 8, Bouclier = 1 } },
        { nom = "Bâton de l'ombre", stats = { ["Puissance des sorts"] = 18, ["Dégâts d'ombre"] = 12, Intelligence = 6 } },
        { nom = "Masse de soins", stats = { Soins = 22, MP5 = 8, Esprit = 10 } },
    }
    local bestShadow = ns.BestReward(rewards, priestShadow)
    local bestHoly = ns.BestReward(rewards, priestHoly)
    local bestProt = ns.BestReward(rewards, { key = "TestPal-R", class = "PALADIN", faction = "Alliance", level = 24 })
    check(bestShadow and bestShadow.nom == "Bâton de l'ombre", "gear : prêtre ombre vise puissance des sorts (jamais bouclier)")
    check(bestHoly and bestHoly.nom == "Masse de soins", "gear : prêtre sacré vise soins et MP5")
    check(bestProt and bestProt.nom == "Bouclier lourd", "gear : paladin protection vise défense et bouclier")

    local testPhase = { id = "p-gear", title = "Donjon test", steps = {
        { id = "s-gear", label = "Boss test", recompenses = rewards },
    } }
    local priestHints = ns.RouteGearHints(testPhase, priestShadow)
    check(#priestHints == 1 and priestHints[1].item.nom == "Bâton de l'ombre",
        "gear route : conseil d'équipement remonté pour le prêtre")

    -- Build Ombre vérifié (TalentBuilds.lua) : niv. 15 → Connexion spirituelle, niv. 20 → Fouet mental.
    local tLevel, tName = ns.NextTalentFor({ key = "TestPriest-R", class = "PRIEST", level = 14 })
    local tLevel2, tName2 = ns.NextTalentFor({ key = "TestPriest-R", class = "PRIEST", level = 19 })
    check(tLevel == 15 and tName == "Connexion spirituelle" and tLevel2 == 20 and tName2 == "Fouet mental",
        "talents : build Ombre Forever (Connexion spirituelle au 15, Fouet mental au 20)")
    local priestPlan = ns.TalentBuild("PRIEST", "shadow")
    local points = 0
    for _, step in ipairs(priestPlan.steps) do points = points + step.points end
    check(priestPlan.source == "build" and points == 51 and priestPlan.steps[#priestPlan.steps].level == 60,
        "talents : build Ombre vérifié de 51 points, du 10 au 60")
    check(ns.TalentBuild("PRIEST", "holy") == nil and ns.TalentBuild("MAGE", "frost") ~= nil,
        "talents : anciens ordres ignorés pour une classe aux builds vérifiés, gardés ailleurs")

    -- Récompenses réelles du plan (Monastère écarlate) : Prêtre Ombre vs Sacré vs Paladin Protection.
    local smPhase
    for _, ph in ipairs(ns.plan.phases or {}) do
        if ph.id == "monastere" then smPhase = ph break end
    end
    local smShadow = smPhase and ns.RouteGearHints(smPhase, priestShadow) or {}
    local smHoly = smPhase and ns.RouteGearHints(smPhase, priestHoly) or {}
    local smProt = smPhase and ns.RouteGearHints(smPhase, { key = "TestPal-R", class = "PALADIN", faction = "Alliance", level = 38 }) or {}
    check(#smShadow == 1 and smShadow[1].item.nom == "Baguette illusoire",
        "plan réel : Monastère conseille Baguette illusoire au Prêtre Ombre")
    check(#smHoly == 1 and smHoly[1].item.nom == "Chapeau de Blanchetête",
        "plan réel : Monastère conseille Chapeau de Blanchetête au Prêtre Sacré")
    check(#smProt == 1 and smProt[1].item.nom == "Égide du commandant écarlate",
        "plan réel : Monastère conseille Égide du commandant écarlate au Paladin Protection")

    -- PackRegistry : pack Horde enregistré sans écraser le pack Alliance intégré.
    local okPack = ns.RegisterPack({ id = "test-horde", name = "Test Horde", version = "1.0.0", faction = "Horde", classes = { "SHAMAN" } }, {})
    local allPacks = ns.PacksFor("Alliance", "PRIEST")
    local hordePacks = ns.PacksFor("Horde", "SHAMAN")
    local hasBuiltin, hasHordeInAlliance = false, false
    for _, m in ipairs(allPacks) do
        if m.id == "chillax-builtin-alliance" then hasBuiltin = true end
        if m.id == "test-horde" then hasHordeInAlliance = true end
    end
    check(okPack and hasBuiltin and not hasHordeInAlliance and #hordePacks == 1,
        "packs : filtrage faction Alliance vs Horde")

    -- Phase 4 : export / import portable CHILLAX1 (Base64 + JSON Lua 5.1 pur).
    local srcKey = "ExportSrc-R"
    local dstKey = "ImportDst-R"
    ns.Store.Perso(srcKey).etapes["step-a"] = { done = true, at = 200 }
    ns.Store.Perso(srcKey).etapes["step-b"] = { done = false, at = 50 }
    ns.Store.Perso(srcKey).spe = "shadow"
    ns.Store.SetChar(srcKey, { name = "Vésper", class = "PRIEST", faction = "Alliance", level = 28, zone = "Bois de la Pénombre", updatedAt = 200, completed = { 7, 21 } })
    local exported = ns.ExportState(srcKey)
    check(type(exported) == "string" and exported:sub(1, 9) == "CHILLAX1:",
        "sync : export génère une chaîne CHILLAX1")

    local badOk = ns.ImportState("INVALIDE:abc", dstKey)
    check(badOk == false, "sync : import refuse un format inconnu")

    ns.Store.Perso(dstKey).etapes["step-b"] = { done = true, at = 150 }
    local impOk, impCount = ns.ImportState(exported, dstKey)
    check(impOk == true and impCount == 1
        and ns.Store.Perso(dstKey).etapes["step-a"].done == true
        and ns.Store.Perso(dstKey).etapes["step-b"].done == true
        and ns.Store.Perso(dstKey).spe == "shadow",
        "sync : import fusionne par horodatage (récent gagne, plus ancien ignoré)")

    -- Phase adaptative : Equipment (+Δ réel) & Director (GPS multi-signaux, inertie, pin, style).
    local savedGetInv, savedGetStats, savedMap, savedLog = GetInventoryItemLink, GetItemStats, ns.CurrentMap, ns.QuestLog
    GetInventoryItemLink = function(_, slot)
        if slot == 16 then return "|Hitem:1001::::::::24:::::|h[Bâton usé]|h" end
        return nil
    end
    GetItemStats = function(link)
        if link and link:find("Bâton usé") then return { ITEM_MOD_INTELLECT_SHORT = 3 } end
        if link and link:find("Bâton du Néant") then
            return { ITEM_MOD_INTELLECT_SHORT = 25, ITEM_MOD_SPIRIT_SHORT = 20, ITEM_MOD_SPELL_POWER_SHORT = 35 }
        end
        return {}
    end
    ns.ClearEquipmentCache()
    local livePriest = { key = "TestPriest-R", current = true, class = "PRIEST", faction = "Alliance", level = 36 }
    local weakHints = smPhase and ns.RouteGearHints(smPhase, livePriest) or {}
    check(#weakHints == 1 and weakHints[1].item.nom == "Baguette illusoire" and weakHints[1].equippedName == "Bâton usé" and weakHints[1].delta > 30,
        "equipment : +Δ positif face à un vieux bâton équipé")

    GetInventoryItemLink = function(_, slot)
        if slot == 16 then return "|Hitem:9999::::::::60:::::|h[Bâton du Néant]|h" end
        return nil
    end
    ns.ClearEquipmentCache()
    local strongHints = smPhase and ns.RouteGearHints(smPhase, livePriest) or {}
    check(#strongHints == 0 or strongHints[1].item.nom ~= "Baguette illusoire",
        "equipment : un objet inférieur au slot déjà porté n'est plus conseillé")

    -- Director : si le joueur dévie aux Paluns (1437) avec des quêtes en cours, le GPS pivote sur Les Paluns.
    GetInventoryItemLink, GetItemStats = savedGetInv, savedGetStats
    ns.ClearEquipmentCache()
    ns.CurrentMap = function() return 1437 end
    ns.QuestLog = function()
        return {
            { id = 99001, title = "Quête Paluns 1", zone = "Les Paluns", complete = true },
            { id = 99002, title = "Quête Paluns 2", zone = "Les Paluns", complete = false },
        }
    end
    local rec = ns.Direct()
    check(rec and rec.primary and rec.primary.here == true and rec.primary.readyQuests >= 1,
        "director : pivote automatiquement sur la zone où le joueur joue réellement")
    check(#rec.alternatives >= 1, "director : propose des pistes alternatives contextualisées")

    -- Pin manuel + désépinglage + apprentissage du style.
    ns.PinGoal("monastere")
    local pinnedRec = ns.Direct()
    check(pinnedRec.primary and pinnedRec.primary.id == "monastere" and pinnedRec.primary.pinned == true,
        "director : un objectif épinglé passe en tête")
    ns.ClearPinnedGoal()
    ns.RecordStyle("dungeon", 0.3)
    check(ns.PlayerStyle().dungeon > 1.2, "director : le style observé évolue avec les actions du joueur")
    SlashCmdList.CHILLAX("now")
    SlashCmdList.CHILLAX("auto")
    -- Director -> GuideHUD : flèche adaptative en route normale sur objectif épinglé ou /chill guide normal.
    ns.SetFast(false)
    ns.SetGuideOption("guide", true)
    ns.PinGoal("monastere")
    ns.GuideRefresh()
    check(ns.GuideOn() == true and ns.GuideTarget() ~= nil and ns.GuideTarget().id == "monastere",
        "guide adaptatif : un objectif épinglé en route normale active la flèche sur la cible Director")
    check(ns.QuestieHidden() == false, "guide adaptatif : en route normale, le suivi Questie reste visible")
    ns.ClearPinnedGoal()
    SlashCmdList.CHILLAX("guide normal")
    check(ns.GuideAlways() == true and ns.GuideOn() == true, "guide adaptatif : /chill guide normal active le guidage hors Ultra fast")
    SlashCmdList.CHILLAX("guide normal")
    check(ns.GuideAlways() == false and ns.GuideOn() == false, "guide adaptatif : /chill guide normal coupe le guidage hors Ultra fast")
    ns.GuideRefresh()
    ns.CurrentMap, ns.QuestLog = savedMap, savedLog

    -- Option A : SpecWeights généré couvre les 9 classes (ex. Démoniste, Druide, Chaman).
    local warlockItem = { nom = "Robe d'ombre", stats = { ["Dégâts d'ombre"] = 20, Endurance = 10 } }
    local wlScore, wlOk = ns.ScoreItem(warlockItem, "WARLOCK", "affliction", "Horde")
    local drOk = ns.SetGearSpec("farouche", "TestDruid-R")
    check(wlOk and wlScore > 60 and ns.STAT_WEIGHTS.DRUID ~= nil and ns.STAT_WEIGHTS.SHAMAN ~= nil and ns.STAT_WEIGHTS.HUNTER ~= nil and ns.STAT_WEIGHTS.ROGUE ~= nil,
        "specs : SpecWeights généré couvre les 9 classes avec alias FR")
    check(ns.GEAR_SPEC_ALIAS and ns.GEAR_SPEC_ALIAS.farouche == "feral",
        "specs : alias FR de spécialisation générés depuis weights.json")
    local _ = drOk

    -- Option B : API publique _G.ChillaxAPI pour addons LoadOnDemand externes.
    local apiOk = _G.ChillaxAPI and _G.ChillaxAPI.RegisterPack and _G.ChillaxAPI.Packs
    local extOk = apiOk and _G.ChillaxAPI.RegisterPack({
        id = "test-ext-lod",
        name = "Test LoadOnDemand",
        version = "1.0.0",
        faction = "Horde",
        classes = { "SHAMAN" },
    }, { phases = {} })
    check(apiOk and extOk, "packs : _G.ChillaxAPI permet aux packs LoadOnDemand de s'enregistrer")

    -- Option C : sync bidirectionnel CHILLAX1 (guideAlways + désépinglage explicite via pin == "").
    ns.PinGoal("monastere")
    ns.SetGuideAlways(true)
    local biEncoded = ns.ExportState()
    check(biEncoded:find("^CHILLAX1:") ~= nil, "sync : export bidirectionnel inclut guideAlways")
    local biOk = ns.ImportState(biEncoded, dstKey)
    check(biOk and ns.Store.Perso(dstKey).guideAlways == true and ns.Store.Perso(dstKey).pin == "monastere",
        "sync : import bidirectionnel restaure pin et guideAlways")
    ns.SetGuideAlways(false)
    ns.ClearPinnedGoal()
    -- Simule un export web avec pin="" pour désépingler côté jeu.
    local clearRaw = "CHILLAX1:eyJ2IjoxLCJwaW4iOiIiLCJndWlkZUFsd2F5cyI6ZmFsc2V9"
    ns.ImportState(clearRaw, dstKey)
    check(ns.Store.Perso(dstKey).pin == nil and ns.Store.Perso(dstKey).guideAlways == false,
        "sync : import bidirectionnel avec pin='' désépingle explicitement en jeu")

    -- Option D : contexte de groupe (boost donjon) + point de vol débloqué.
    local savedInGroup = IsInGroup
    IsInGroup = function() return true end
    local savedLevel = level
    level = 36
    local grpRec = ns.Direct()
    check(grpRec and grpRec.primary and grpRec.primary.phase and grpRec.primary.phase.cote == "groupe"
        and grpRec.primary.summary:find("en groupe"),
        "director : en groupe, un donjon de la tranche devient prioritaire")
    IsInGroup = savedInGroup
    local myPerso = ns.Store.Perso()
    myPerso.pv = myPerso.pv or {}
    myPerso.pv[1437] = 1735000000
    check(ns.HasFlightOnMap(1437) == true and ns.KnownFlightsList() ~= nil,
        "director : détecte les points de vol déjà débloqués")
    level = savedLevel

    -- Bandeau talent persistant (ex. Prêtre niv. 21 avec 1 ou 2 points libres).
    local savedPoints = UnitCharacterPoints
    UnitCharacterPoints = function() return 1 end
    local priest21 = { key = "TestPriest21-R", current = true, class = "PRIEST", faction = "Alliance", level = 21 }
    local p1 = ns.PendingTalent(priest21, 21)
    check(p1 and p1.name == "Fouet mental amélioré" and p1.rank == 1 and p1.maxRank == 2 and p1.why ~= nil,
        "talents (arbre illisible) : Prêtre niv. 21, 1 pt libre → Fouet mental amélioré (1/2)")
    UnitCharacterPoints = function() return 2 end
    local p2 = ns.PendingTalent(priest21, 21)
    check(p2 and p2.name == "Fouet mental" and p2.rank == 1 and p2.maxRank == 1 and p2.count == 2,
        "talents (arbre illisible) : Prêtre niv. 21, 2 pts libres → premier point manquant Fouet mental")
    local savedClass = class
    class = "PRIEST"
    local savedLvl = level
    level = 21
    UnitCharacterPoints = function() return 1 end
    ns.TalentBannerRefresh(21, true)
    check(ns.TalentBannerShown() == true, "bandeau talent : affiché tant que des points sont libres")
    SlashCmdList.CHILLAX("talent")
    UnitCharacterPoints = function() return 0 end
    ns.TalentBannerRefresh(21)
    check(ns.TalentBannerShown() == false, "bandeau talent : masqué dès que tous les points sont dépensés")
    UnitCharacterPoints, class, level = savedPoints, savedClass, savedLvl
end
-- Talents Forever : arbre C_Traits réel (3 bandes de colonnes), plan par étapes, bandeau et onglet.
if MODE ~= "real" then
    local SECRET = {}
    local traitNodes = {
        [1] = { x = 200, y = 100, max = 5, rank = 0, spell = 14524, name = "Spécialisation Baguette" },
        [2] = { x = 300, y = 100, max = 5, rank = 2, spell = 9001, name = "Esprit intérieur" },
        [3] = { x = 1400, y = 100, max = 5, rank = 5, spell = 15270, name = "Connexion spirituelle" },
        [4] = { x = 1400, y = 200, max = 5, rank = 0, spell = 15260, name = "Focalisation de l'ombre", edges = { { targetNode = 5 } } },
        [5] = { x = 1400, y = 300, max = 1, rank = 0, spell = 15407, name = "Fouet mental" },
        [6] = { x = 700, y = 100, max = 5, rank = SECRET, spell = 9002, name = "Concentration sacrée" },
    }
    local currency = 5
    local saved = { C_Traits = C_Traits, C_SpecializationInfo = C_SpecializationInfo, C_Spell = C_Spell,
        issecretvalue = issecretvalue, UnitClass = UnitClass, UnitLevel = UnitLevel, build = ns.TALENT_BUILDS.PRIEST }
    issecretvalue = function(value) return value == SECRET end
    C_SpecializationInfo = { GetActiveSpecGroup = function() return 1 end, GetCombatConfigIDForSpecGroup = function() return 77 end }
    C_Spell = { GetSpellInfo = function(id)
        for _, n in pairs(traitNodes) do if n.spell == id then return { name = n.name, iconID = 1000 + id } end end
    end }
    C_Traits = {
        GetConfigInfo = function() return { treeIDs = { 900 } } end,
        GetTreeNodes = function() return { 1, 2, 3, 4, 5, 6 } end,
        GetNodeInfo = function(_, id)
            local n = traitNodes[id]
            return { ID = id, posX = n.x, posY = n.y, maxRanks = n.max, ranksPurchased = n.rank, currentRank = n.rank,
                entryIDs = { id * 10 }, visibleEdges = n.edges or {}, isAvailable = not n.locked, meetsEdgeRequirements = true, isVisible = true }
        end,
        GetEntryInfo = function(_, entryID) return { definitionID = entryID } end,
        GetDefinitionInfo = function(definitionID) return { spellID = traitNodes[math.floor(definitionID / 10)].spell } end,
        GetTreeCurrencyInfo = function() if currency then return { { quantity = currency, traitCurrencyID = 1 } } end return {} end,
    }
    UnitClass = function() return "Prêtre", "PRIEST" end
    UnitLevel = function() return 21 end
    local perso = ns.Store.Perso(ns.CharacterKey())
    local savedSpe = perso.spe
    perso.spe = "shadow"
    ns.TALENT_BUILDS.PRIEST = { shadow = { titre = "Ombre test", resume = "Vision test.", etapes = {
        { spell = 15270, nom = "Connexion spirituelle", rang = 5, pourquoi = "Mana gratuit." },
        { spell = 14524, nom = "Spécialisation Baguette", rang = 5, pourquoi = "Baguette." },
        { spell = 15260, nom = "Focalisation de l'ombre", rang = 3, pourquoi = "Toucher." },
        { spell = 15407, nom = "Fouet mental", rang = 1, pourquoi = "Canalisation.", cle = true },
        { nom = "Talent fantôme", rang = 1, pourquoi = "N'existe pas." },
    } } }
    ns.TalentTreeInvalidate()
    local tree = ns.TalentTree()
    check(tree and #tree.bands == 3 and tree.byID[1].band == 1 and tree.byID[6].band == 2 and tree.byID[3].band == 3,
        "talents forever : trois arbres déduits des bandes de colonnes")
    check(tree and tree.byID[1].col == 1 and tree.byID[2].col == 2 and tree.byID[5].row == 3 and tree.byID[4].req[1] == nil and tree.byID[5].req[1] == 4,
        "talents forever : colonnes, rangées et prérequis (flèche 4 → 5)")
    check(tree and tree.byID[6].rank == 0 and tree.spent == 7 and tree.bands[3].spent == 5,
        "talents forever : rang secret ignoré, points dépensés comptés par arbre")
    check(tree and tree.byID[3].name == "Connexion spirituelle" and tree.byID[3].icon == 16270, "talents forever : nom et icône du sort")
    local me = ns.Me()
    local p = ns.PendingTalent(me, 21)
    check(p and p.count == 5 and p.name == "Spécialisation Baguette" and p.rank == 1 and p.maxRank == 5 and p.tree == "Discipline",
        "talents forever : Connexion déjà à 5/5 → le prochain point va à Spécialisation Baguette 1/5 (" .. tostring(p and p.name) .. ")")
    traitNodes[3].rank = 3
    ns.TalentTreeInvalidate()
    p = ns.PendingTalent(me, 21)
    check(p and p.name == "Connexion spirituelle" and p.rank == 4, "talents forever : Connexion 3/5 → rang 4 d'abord")
    local plan = ns.TalentPlan(me, 21)
    check(plan.missing == 1 and plan.steps[5].state == "absent", "talents forever : talent du plan absent de l'arbre signalé")
    check(#plan.offPlan == 1 and plan.offPlan[1].node.id == 2 and plan.offPlan[1].extra == 2, "talents forever : points hors plan repérés")
    check(plan.bandFinal[1] == 5 and plan.bandFinal[3] == 9, "talents forever : vision au 60 par arbre")
    currency = nil
    ns.TalentTreeInvalidate()
    check(ns.UnspentTalentPoints(21) == 12 - 5, "talents forever : sans monnaie lisible, niveau − 9 − points placés")
    currency = 0
    ns.TalentTreeInvalidate()
    check(ns.PendingTalent(me, 21) == nil, "talents forever : aucun point libre, pas de bandeau")
    currency = 2
    traitNodes[3].rank, traitNodes[1].rank = 5, 5
    traitNodes[4].locked, traitNodes[5].locked = true, true
    ns.TalentTreeInvalidate()
    p = ns.PendingTalent(me, 21)
    check(p and p.name == "Focalisation de l'ombre" and p.locked == true, "talents forever : talent bloqué annoncé comme pas encore accessible")
    traitNodes[4].locked, traitNodes[5].locked = false, false
    traitNodes[1].rank = 0
    ns.TalentTreeInvalidate()
    texts = {}
    ns.TalentBannerRefresh(21, true)
    local seen = table.concat(texts, " | ")
    check(ns.TalentBannerShown() and seen:find("Spécialisation Baguette", 1, true) and seen:find("rang 1/5", 1, true),
        "bandeau talent : talent réel de l'arbre et rang lu en jeu")
    local trees = ns.Store.DB().talentTrees
    check(trees and trees.PRIEST and #trees.PRIEST.nodes == 6 and perso.talents and perso.talents.ranks[15270] == 5,
        "talents forever : instantané de l'arbre et des rangs dans les SavedVariables")
    ns.db.ui.tab = "talents"
    ns.db.ui.sel.talentVue = nil
    texts = {}
    ns.Render()
    seen = table.concat(texts, " | ")
    check(seen:find("PROCHAIN POINT", 1, true) and seen:find("Vision au 60", 1, true) and seen:find("Discipline", 1, true)
        and seen:find("introuvable", 1, true), "onglet talents : plan, prochain point, vision et étape absente")
    local nodeButton
    for _, f in ipairs(frames) do if f.rankBg and f.scripts.OnEnter then nodeButton = f end end
    check(nodeButton ~= nil, "onglet talents : arbre dessiné avec des cases cliquables")
    if nodeButton then nodeButton.scripts.OnEnter(nodeButton); nodeButton.scripts.OnClick(nodeButton) end
    ns.db.ui.sel.talentVue = "vision"
    texts = {}
    ns.Render()
    seen = table.concat(texts, " | ")
    check(seen:find("VISION AU NIVEAU 60", 1, true) and seen:find("pts au 60", 1, true), "onglet talents : mode vision 60")
    local debugLines = table.concat(ns.TalentPointsDebug(), " | ")
    check(debugLines:find("3 arbres", 1, true) and debugLines:find("Talent fantôme", 1, true), "talents forever : /chill talent debug lisible")
    C_Traits, C_SpecializationInfo, C_Spell, issecretvalue = saved.C_Traits, saved.C_SpecializationInfo, saved.C_Spell, saved.issecretvalue
    UnitClass, UnitLevel, ns.TALENT_BUILDS.PRIEST, perso.spe = saved.UnitClass, saved.UnitLevel, saved.build, savedSpe
    ns.TalentTreeInvalidate()
    ns.db.ui.tab = "route"
end
do
    -- Helpers métiers principaux, mémoire banque, infobulles (#8), badges, vente auto (#9), récompenses quête (#1).
    local saved = {
        bags = C_Container and C_Container.GetContainerItemInfo,
        slots = C_Container and C_Container.GetContainerNumSlots,
        use = C_Container and C_Container.UseContainerItem,
        itemInfo = GetItemInfo,
        itemStats = GetItemStats,
        itemInstant = GetItemInfoInstant,
        invLink = GetInventoryItemLink,
        cItem = C_Item,
        objectifs = ns.plan.objectifs,
        skill = ns.Skill,
        qLink = GetQuestItemLink,
        qNum = GetNumQuestChoices,
        mNum = GetMerchantNumItems,
        mLink = GetMerchantItemLink,
        persoBank = ns.Store.Perso().bank,
        autoSell = ns.db.ui.autoSell,
        bagBadges = ns.db.ui.bagBadges,
        tooltips = ns.db.ui.tooltips,
    }
    check(ns.IsPrimaryProfession("Forge") == true and ns.IsPrimaryProfession("Couture") == true,
        "métiers : Forge et Couture reconnus comme principaux")
    check(ns.IsPrimaryProfession("Cuisine") == false and ns.IsPrimaryProfession("Secourisme") == false
        and ns.IsPrimaryProfession("Pêche") == false,
        "métiers : Cuisine, Secourisme, Pêche reconnus comme secondaires")

    ns.plan.objectifs = {
        {
            id = "forge", skill = "Forge",
            paliers = {
                { id = "f1", label = "Barres de cuivre", de = 1, a = 30,
                  recette = { compos = { { id = 2840, nom = "Barre de cuivre", qte = 10 } }, fois = 1 } },
                { id = "f2", label = "Barres de bronze", de = 30, a = 60,
                  recette = { compos = { { id = 2841, nom = "Barre de bronze", qte = 6 } }, fois = 1 } },
            },
        },
        {
            id = "cuisine", skill = "Cuisine",
            paliers = {
                { id = "c1", label = "Pain épicé", de = 1, a = 40,
                  recette = { compos = { { id = 2678, nom = "Épices douces", qte = 5 } }, fois = 1 } },
            },
        },
    }
    ns.Skill = function(name)
        if name == "Forge" then return { name = "Forge", rank = 10, max = 75 } end
        if name == "Cuisine" then return { name = "Cuisine", rank = 5, max = 75 } end
        if name == "Enchantement" then return { name = "Enchantement", rank = 25, max = 75 } end
        return nil
    end
    local itemsMeta = {
        [2840] = { "Barre de cuivre", nil, 1, 1, nil, nil, nil, nil, nil, nil, 10, 7, 7 },
        [2770] = { "Minerai de cuivre", nil, 1, 1, nil, nil, nil, nil, nil, nil, 5, 7, 7 },
        [2841] = { "Barre de bronze", nil, 1, 1, nil, nil, nil, nil, nil, nil, 20, 7, 7 },
        [2678] = { "Épices douces", nil, 1, 1, nil, nil, nil, nil, nil, nil, 2, 7, 8 },
        [7777] = { "Os cassé", nil, 0, 1, nil, nil, nil, nil, nil, nil, 35, 15, 0 },
        [7778] = { "Épée verte", nil, 2, 20, nil, nil, nil, nil, "INVTYPE_WEAPON", nil, 500, 2, 7 },
        [7779] = { "Bouclier faible", nil, 2, 10, nil, nil, nil, nil, "INVTYPE_SHIELD", nil, 200, 4, 6 },
        [7780] = { "Bouclier fort", nil, 2, 22, nil, nil, nil, nil, "INVTYPE_SHIELD", nil, 800, 4, 6 },
        [7781] = { "Cape chère", nil, 1, 12, nil, nil, nil, nil, "INVTYPE_CLOAK", nil, 1500, 4, 1 },
    }
    local bagData = {
        [0] = {
            { itemID = 2840, stackCount = 4, quality = 1, hyperlink = "|Hitem:2840::::::::20|h[Barre de cuivre]|h" },
            { itemID = 2770, stackCount = 2, quality = 1, hyperlink = "|Hitem:2770::::::::20|h[Minerai de cuivre]|h" },
            { itemID = 7777, stackCount = 3, quality = 0, hyperlink = "|Hitem:7777::::::::20|h[Os cassé]|h" },
            { itemID = 7778, stackCount = 1, quality = 2, hyperlink = "|Hitem:7778::::::::20|h[Épée verte]|h" },
        },
        [-1] = {
            { itemID = 2840, stackCount = 2, quality = 1, hyperlink = "|Hitem:2840::::::::20|h[Barre de cuivre]|h" },
        },
    }
    local sold = {}
    C_Container.GetContainerNumSlots = function(bag) return bagData[bag] and #bagData[bag] or 0 end
    C_Container.GetContainerItemInfo = function(bag, slot) return bagData[bag] and bagData[bag][slot] or nil end
    C_Container.UseContainerItem = function(bag, slot) table.insert(sold, bag .. ":" .. slot) end
    GetItemInfo = function(item)
        local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
        local m = id and itemsMeta[id]
        if m then return m[1], m[2], m[3], m[4], m[5], m[6], m[7], m[8], m[9], m[10], m[11], m[12], m[13] end
    end
    GetItemInfoInstant = function(item)
        local id = type(item) == "number" and item or tonumber(tostring(item):match("item:(%d+)"))
        local m = id and itemsMeta[id]
        if m then return id, nil, nil, m[9], nil, m[12], m[13] end
    end
    GetItemStats = function(link)
        local id = tonumber(tostring(link):match("item:(%d+)"))
        if id == 7779 then return { ITEM_MOD_STAMINA_SHORT = 2, ITEM_MOD_BLOCK_VALUE_SHORT = 5 } end
        if id == 7780 then return { ITEM_MOD_STAMINA_SHORT = 8, ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = 4, ITEM_MOD_BLOCK_VALUE_SHORT = 12 } end
        return {}
    end
    GetInventoryItemLink = function(_, slot)
        if slot == 17 then return "|Hitem:7779::::::::20|h[Bouclier faible]|h" end
        return nil
    end
    C_Item = { GetItemInfo = GetItemInfo, GetItemInfoInstant = GetItemInfoInstant, GetItemStats = GetItemStats }
    if ns.ClearEquipmentCache then ns.ClearEquipmentCache() end
    fire("BANKFRAME_OPENED")
    fire("BAG_UPDATE")
    check(ns.BankCount(2840) == 2, "banque : contenu mémorisé à l'ouverture")
    local copperNeed = ns.ProfessionNeed(2840)
    check(copperNeed ~= nil and copperNeed.primary == true and copperNeed.state == "now"
        and copperNeed.haveBag == 4 and copperNeed.haveBank == 2 and copperNeed.rawBag == 2 and copperNeed.totalHave == 8,
        "métiers : besoin Forge en cours avec sacs + banque + minerai brut")
    local oreNeed = ns.ProfessionNeed(2770)
    check(oreNeed ~= nil and oreNeed.isRaw == true and oreNeed.state == "now",
        "métiers : minerai de cuivre relié à Barre de cuivre")
    local bronzeNeed = ns.ProfessionNeed(2841)
    check(bronzeNeed ~= nil and bronzeNeed.state == "later",
        "métiers : étape future marquée 'later'")
    local spiceNeed = ns.ProfessionNeed(2678)
    check(spiceNeed ~= nil and spiceNeed.primary == false,
        "métiers : composant Cuisine marqué secondaire")
    ns.ResetProfessionReadyAlerts()
    bagData[0][1].stackCount = 6 -- 6 sac + 2 banque + 2 bruts = 10/10
    fire("BAG_UPDATE")
    check(ns.ProfessionNeed(2840).state == "surplus",
        "métiers : quand sac + banque + bruts atteignent le besoin total -> surplus")
    bagData[0][1].stackCount = 4
    fire("BAG_UPDATE")

    -- Badges de sac
    check(ns.ItemBadgeKind({ id = 2840, quality = 1 }) == "now", "badges : compo principal en cours -> now")
    check(ns.ItemBadgeKind({ id = 2841, quality = 1 }) == "later", "badges : compo principal futur -> later")
    check(ns.ItemBadgeKind({ id = 2678, quality = 1 }) == "secondary", "badges : compo secondaire -> secondary")
    check(ns.ItemBadgeKind({ id = 7777, quality = 0 }) == "junk", "badges : gris -> junk")
    check(ns.ItemBadgeKind({ id = 7778, quality = 2, classID = 2, itemLevel = 20 }) == "disenchant",
        "badges : vert désenchantable -> disenchant")

    -- Vente auto gris + garde-fou
    check(ns.ShouldAutoSell({ id = 7777, quality = 0, sellPrice = 35 }) == true, "vente : gris vendable -> true")
    check(ns.ShouldAutoSell({ id = 2840, quality = 0, sellPrice = 10 }) == false,
        "vente : garde-fou bloque un objet réclamé par un métier")
    check(ns.ShouldAutoSell({ id = 7778, quality = 2, sellPrice = 500 }) == false, "vente : vert jamais vendu")
    local countSold, copperSold = ns.SellJunk(true)
    check(countSold == 3 and copperSold == 105 and #sold == 1 and sold[1] == "0:3",
        "vente : vend uniquement la pile de gris (3 × 35 pc = 105 pc)")

    -- Vente par lots : cinq gris d'un coup, la suite plus tard, et plus rien une fois le marchand fermé
    -- (« utiliser » un objet l'équiperait) ni dans une case qui a changé entre-temps.
    local junkBag, savedBag0 = {}, bagData[0]
    local function fillJunk()
        for slot = 1, 12 do
            junkBag[slot] = { itemID = 7777, stackCount = 1, quality = 0, hyperlink = "|Hitem:7777::::::::20|h[Os cassé]|h" }
        end
    end
    fillJunk(); bagData[0] = junkBag; runTimers(); sold = {}
    fire("MERCHANT_SHOW")
    local firstBatch = #sold
    junkBag[8] = { itemID = 7778, stackCount = 1, quality = 2, hyperlink = "|Hitem:7778::::::::20|h[Épée verte]|h" }
    runTimers()
    check(firstBatch == 5 and #sold == 11 and not table.concat(sold, ","):find("0:8", 1, true),
        "vente : par lots de cinq, sans toucher une case qui a changé (" .. firstBatch .. ", " .. #sold .. ")")
    fillJunk(); sold = {}
    fire("MERCHANT_SHOW"); fire("MERCHANT_CLOSED"); runTimers()
    check(#sold == 5, "vente : s'arrête dès que le marchand est fermé (" .. #sold .. ")")
    bagData[0] = savedBag0

    -- Coût : la route des métiers se lit une fois pour tout le sac, une rafale ne prévient qu'une fois.
    local routeReads, bagSignals, savedRouteState = 0, 0, ns.RouteState
    ns.RouteState = function(objectif) routeReads = routeReads + 1 return savedRouteState(objectif) end
    ns.Listen("BAGS_CHANGED", function() bagSignals = bagSignals + 1 end)
    ns.ClearNeedIndex()
    for id = 1, 80 do ns.ItemBadgeKind({ id = 90000 + id, quality = 1 }) end
    check(routeReads == #ns.plan.objectifs, "sacs : 80 cases, une seule lecture de la route des métiers (" .. routeReads .. ")")
    for bag = 0, 4 do fire("BAG_UPDATE", bag) end
    runTimers()
    check(bagSignals == 1, "sacs : une rafale de BAG_UPDATE ne prévient qu'une fois (" .. bagSignals .. ")")
    local savedSkill = ns.Skill
    ns.Skill = function(name) if name == "Forge" then return { name = "Forge", rank = 30, max = 75 } end end
    fire("SKILL_LINES_CHANGED")
    check(ns.ProfessionNeed(2840) == nil and ns.ProfessionNeed(2841).state == "now",
        "sacs : un métier qui monte met les besoins à jour tout de suite")
    ns.Skill, ns.RouteState = savedSkill, savedRouteState
    fire("SKILL_LINES_CHANGED"); fire("BAG_UPDATE"); runTimers()

    -- Marchand : repère des besoins métier
    GetMerchantNumItems = function() return 2 end
    GetMerchantItemLink = function(i)
        if i == 1 then return "|Hitem:2840::::::::20|h[Barre de cuivre]|h" end
        return "|Hitem:7777::::::::20|h[Os cassé]|h"
    end
    local mNeeds = ns.MerchantNeeds()
    check(mNeeds[1] ~= nil and mNeeds[2] == nil, "marchand : repère le composant manquant")

    -- Évaluation lien (#8) et choix de récompense quête (#1)
    local evalUp = ns.EvaluateItemLink("|Hitem:7780::::::::20|h[Bouclier fort]|h")
    check(evalUp ~= nil and evalUp.isUpgrade == true and evalUp.delta > 0,
        "équipement : EvaluateItemLink détecte une amélioration bouclier")
    local tipLines = ns.TooltipLinesForItem("|Hitem:7780::::::::20|h[Bouclier fort]|h", 7780, 2)
    check(#tipLines >= 1 and tipLines[1].text:find("+", 1, true) ~= nil,
        "infobulle : ligne d'amélioration +Δ présente")
    local matTip = ns.TooltipLinesForItem("|Hitem:2840::::::::20|h[Barre de cuivre]|h", 2840, 1)
    check(#matTip >= 1 and matTip[1].text:find("Forge", 1, true) ~= nil and matTip[1].text:find("banque", 1, true) ~= nil,
        "infobulle : ligne métier avec mention banque")
    local junkTip = ns.TooltipLinesForItem("|Hitem:7777::::::::20|h[Os cassé]|h", 7777, 0)
    check(#junkTip >= 1 and junkTip[1].text:find("Camelote", 1, true) ~= nil,
        "infobulle : ligne camelote")

    GetNumQuestChoices = function() return 2 end
    GetQuestItemLink = function(_, i)
        if i == 1 then return "|Hitem:7779::::::::20|h[Bouclier faible]|h" end
        return "|Hitem:7780::::::::20|h[Bouclier fort]|h"
    end
    local qr1 = ns.EvaluateQuestChoices(2, false)
    check(qr1.bestUpgrade == 2, "récompenses quête : choisit l'amélioration (#2)")
    GetQuestItemLink = function(_, i)
        if i == 1 then return "|Hitem:7779::::::::20|h[Bouclier faible]|h" end
        return "|Hitem:7781::::::::20|h[Cape chère]|h"
    end
    local qr2 = ns.EvaluateQuestChoices(2, false)
    check(qr2.bestUpgrade == nil and qr2.bestSell == 2 and qr2.bestSellPrice == 1500,
        "récompenses quête : repli sur le meilleur prix de revente (#2)")

    -- Commandes slash
    SlashCmdList.CHILLAX("vente off"); check(ns.AutoSellEnabled() == false, "commande : /chill vente off")
    SlashCmdList.CHILLAX("vente on");  check(ns.AutoSellEnabled() == true, "commande : /chill vente on")
    SlashCmdList.CHILLAX("badges off"); check(ns.BagBadgesEnabled() == false, "commande : /chill badges off")
    SlashCmdList.CHILLAX("badges on");  check(ns.BagBadgesEnabled() == true, "commande : /chill badges on")
    SlashCmdList.CHILLAX("bulles off"); check(ns.db.ui.tooltips == false, "commande : /chill bulles off")
    SlashCmdList.CHILLAX("bulles on");  check(ns.db.ui.tooltips == true, "commande : /chill bulles on")

    -- Restauration propre de l'environnement de test
    C_Container.GetContainerItemInfo = saved.bags
    C_Container.GetContainerNumSlots = saved.slots
    C_Container.UseContainerItem = saved.use
    GetItemInfo, GetItemStats, GetItemInfoInstant = saved.itemInfo, saved.itemStats, saved.itemInstant
    GetInventoryItemLink, C_Item = saved.invLink, saved.cItem
    ns.plan.objectifs, ns.Skill = saved.objectifs, saved.skill
    GetQuestItemLink, GetNumQuestChoices = saved.qLink, saved.qNum
    GetMerchantNumItems, GetMerchantItemLink = saved.mNum, saved.mLink
    ns.Store.Perso().bank = saved.persoBank
    ns.db.ui.autoSell, ns.db.ui.bagBadges, ns.db.ui.tooltips = saved.autoSell, saved.bagBadges, saved.tooltips
    if ns.ClearEquipmentCache then ns.ClearEquipmentCache() end
    fire("BANKFRAME_CLOSED")
    fire("BAG_UPDATE")
end
do
    -- Lot 2 : formateur (#3), durée des vols (#5), pierre de foyer (#7), quêtes orphelines.
    local saved = {
        spellBook = C_SpellBook,
        cSpell = C_Spell,
        getCD = C_Container and C_Container.GetItemCooldown,
        qLog = ns.QuestLog,
        inCombat = InCombatLockdown,
        timers = ns.QuestTimers,
        flights = ns.db.flights,
        getTime = GetTime,
        onTaxi = UnitOnTaxi,
    }
    -- 1. Formateur (#3)
    C_SpellBook = { IsSpellKnown = function(id) return id == 635 end }
    C_Spell = { GetSpellInfo = function(id) return { name = "Sort #" .. tostring(id) } end }
    local due = ns.TrainerSpellsDue({ class = "PALADIN", level = 6 }, 6, false)
    check(#due > 0, "formateur : détecte des sorts Paladin non appris jusqu'au niv. 6")
    local has635 = false
    for _, s in ipairs(due) do if s.id == 635 then has635 = true end end
    check(not has635, "formateur : n'inclut pas un sort déjà connu (635)")
    local nextLvl, nextCount = ns.NextTrainerLevel({ class = "PALADIN", level = 6 })
    check(nextLvl ~= nil and nextLvl > 6 and nextCount > 0, "formateur : calcule le prochain niveau d'apprentissage")
    local alert = ns.TrainerLevelAlert(6, { class = "PALADIN", level = 6 })
    check(alert ~= nil and alert:find("formateur", 1, true) ~= nil, "formateur : message d'alerte au niveau 6")

    -- 2. Durée des vols (#5)
    local tNow = 1000
    GetTime = function() return tNow end
    ns.db.flights = {}
    local foreverDur, srcForever = ns.FlightDuration("Hurlevent, Elwynn", "Forgefer, Dun Morogh", "Alliance")
    check(foreverDur ~= nil and foreverDur > 0 and srcForever == "forever",
        "vols : trouve une durée dans la base Forever en FR (Hurlevent -> Forgefer)")
    check(ns.RecordFlightDuration("Stormwind, Elwynn", "Ironforge, Dun Morogh", 185, "Alliance") == true,
        "vols : enregistre une durée mesurée")
    local learnedDur, srcLearned = ns.FlightDuration("Stormwind, Elwynn", "Ironforge, Dun Morogh", "Alliance")
    check(learnedDur == 185 and srcLearned == "appris", "vols : la durée apprise prime sur la base Forever")
    ns.PrepareFlight("Stormwind, Elwynn", "Ironforge, Dun Morogh")
    ns.StartFlight()
    tNow = 1045
    local af = ns.ActiveFlight()
    check(af ~= nil and af.elapsed == 45 and af.remaining == 140,
        "vols : compte à rebours en vol exact (45 s écoulées, 140 s restantes)")
    ns.EndFlight()
    check(ns.ActiveFlight() == nil, "vols : fin de vol nettoie le suivi")

    -- 3. Pierre de foyer (#7)
    tNow = 1000
    C_Container.GetItemCooldown = function() return 0, 0, true end
    check(ns.HearthCooldown() == 0, "foyer : recharge 0 quand prête")
    check(ns.HearthAdvice(300).action == "use", "foyer : conseille d'utiliser pour un long trajet (>= 3 min)")
    check(ns.HearthAdvice(60).action == "save", "foyer : conseille de garder pour un trajet court")
    C_Container.GetItemCooldown = function() return 900, 300, true end -- 1000 <= 1200 -> 200 s left
    check(ns.HearthCooldown() == 200, "foyer : calcule la recharge restante (200 s)")
    check(ns.HearthAdvice(300).action == "wait", "foyer : indique qu'elle sera prête pendant le trajet")
    check(ns.HearthAdvice(60).action == "cooldown", "foyer : signale la recharge en cours")

    -- 4. Détecteur de quêtes orphelines
    ns.QuestTimers = function() return { [999002] = 120 } end
    ns.QuestLog = function()
        return {
            { id = 999001, title = "Vieille quête oubliée", level = 5, zone = "Elwynn", complete = false },
            { id = 999002, title = "Quête chrono en cours", level = 10, zone = "Elwynn", complete = false },
            { id = 999003, title = "Quête prête à rendre", level = 8, zone = "Elwynn", complete = true },
        }
    end
    local orphans = ns.OrphanQuests()
    check(#orphans == 1 and orphans[1].id == 999001,
        "orphelines : repère la quête hors route, protège chrono et prête à rendre")
    InCombatLockdown = function() return true end
    local okAbandon, whyAbandon = ns.AbandonOrphan(999001)
    check(okAbandon == false and whyAbandon == "combat", "orphelines : abandon bloqué en combat")

    -- Commandes slash
    SlashCmdList.CHILLAX("sorts")
    SlashCmdList.CHILLAX("orphelines")

    -- Restauration
    C_SpellBook, C_Spell = saved.spellBook, saved.cSpell
    C_Container.GetItemCooldown = saved.getCD
    ns.QuestLog, InCombatLockdown, ns.QuestTimers = saved.qLog, saved.inCombat, saved.timers
    ns.db.flights, GetTime, UnitOnTaxi = saved.flights, saved.getTime, saved.onTaxi
end
do
    -- Lot 3 : onglet Fin de jeu (#2), élites/patrouilles (#6), rares à proximité, marchands à objets limités (#12).
    local saved = {
        unitName = UnitName,
        unitGuid = UnitGUID,
        unitCls = UnitClassification,
        unitLvl = UnitLevel,
        unitDead = UnitIsDead,
        curMap = ns.CurrentMap,
        tab = ns.db.ui.tab,
    }
    -- 1. Fin de jeu (#2)
    local palChains = ns.EndgameChains({ faction = "Alliance", class = "PALADIN" })
    local warChains = ns.EndgameChains({ faction = "Alliance", class = "WARRIOR" })
    local hasSoulforge, hasOnyA, hasOnyH, hasDFC = false, false, false, false
    for _, ch in ipairs(palChains) do
        if ch.kind == "t05" then hasSoulforge = true end
        if ch.id == "onyxia-attunement-a" then hasOnyA = true end
        if ch.id == "onyxia-attunement-h" then hasOnyH = true end
        if ch.id == "demon-fall-canyon-attunement" then hasDFC = true end
    end
    check(hasSoulforge and hasOnyA and not hasOnyH and hasDFC,
        "fin de jeu : Paladin Alliance voit Soulforge, Onyxia A et Demon Fall Canyon (pas Onyxia H)")
    local warHasT05 = false
    for _, ch in ipairs(warChains) do if ch.kind == "t05" then warHasT05 = true end end
    check(not warHasT05, "fin de jeu : Guerrier ne voit pas le T0.5 Soulforge Paladin")
    ns.db.ui.tab = "endgame"
    texts = {}
    ns.Render()
    local seenEg = table.concat(texts, " | ")
    check(seenEg:find("Fin de jeu", 1, true) ~= nil or seenEg:find("Soulforge", 1, true) ~= nil or seenEg:find("Onyxia", 1, true) ~= nil,
        "onglet Fin de jeu : rendu sans erreur avec chaînes affichées")

    -- 2. Élites et patrouilles Forever (#6, QuestieDB par npcID — marche en FR et EN)
    local elwynnDangers = ns.DangerousInZone(1429)
    check(#elwynnDangers > 0, "dangers : liste non vide pour la forêt d'Elwynn (1429)")
    local hogger = ns.MatchDangerousNpc(448, "Lardeur", 1429)
    check(hogger ~= nil and hogger.cls == "Elite" and hogger.id == 448,
        "dangers : Lardeur (FR) reconnu par npcID 448")

    -- 3. Alertes rares & dangers (sans TargetUnit, par UnitGUID)
    ns.CurrentMap = function() return 1429 end
    ns.ResetUnitAlerts()
    UnitIsDead = function() return false end
    UnitName = function() return "Lardeur" end
    UnitGUID = function() return "Creature-0-1234-0-1-448-000001" end
    UnitClassification = function() return "elite" end
    UnitLevel = function() return 11 end
    local dangerAlert = ns.CheckUnitAlert("mouseover")
    check(dangerAlert ~= nil and dangerAlert.kind == "danger" and dangerAlert.id == 448,
        "alertes : prévient au survol de Lardeur (npcID 448)")
    check(ns.CheckUnitAlert("mouseover") == nil, "alertes : pas de doublon sur la même zone")
    UnitName = function() return "Vultros" end
    UnitGUID = function() return "Creature-0-1234-0-1-462-000002" end
    UnitClassification = function() return "rare" end
    local rareAlert = ns.CheckUnitAlert("nameplate1")
    check(rareAlert ~= nil and rareAlert.kind == "rare" and rareAlert.name == "Vultros",
        "alertes : détecte un rare via plaque de nom")

    -- 4. Marchands à objets limités (#12 — découverts localement en jeu)
    ns.db.limitedVendors = nil
    check(ns.RecordLimitedVendor(1413, "Lizzarik", 59.0, 38.2, { 4778, 858 }, "Neutre") == true,
        "marchands limités : enregistrement local d'un marchand découvert")
    local barrensVendors = ns.LimitedVendorsInZone(1413, "Alliance")
    check(#barrensVendors == 1 and barrensVendors[1].nom == "Lizzarik",
        "marchands limités : restitué dans la zone courante pour Alliance")

    -- Commandes slash
    SlashCmdList.CHILLAX("dangers")
    SlashCmdList.CHILLAX("marchands")
    SlashCmdList.CHILLAX("aide")

    -- Restauration
    UnitName, UnitGUID, UnitClassification, UnitLevel, UnitIsDead = saved.unitName, saved.unitGuid, saved.unitCls, saved.unitLvl, saved.unitDead
    ns.CurrentMap = saved.curMap
    ns.db.ui.tab = saved.tab
    ns.ResetUnitAlerts()
end
do
    -- Lot 4 : farm jusqu'au niveau X (#4), splits rerolls (#10), macro ciblage (#11), survie/gossip, scanner HV.
    local saved = {
        journal = ns.db.journal,
        inCombat = InCombatLockdown,
        getMacro = GetMacroInfo,
        createMacro = CreateMacro,
        editMacro = EditMacro,
        deleteMacro = DeleteMacro,
        evalLink = ns.EvaluateItemLink,
    }
    -- 1. Farm (#4)
    local grind = ns.GrindTarget({ phase = { title = "Strangleronce", niveaux = { 32, 36 } }, step = { id = "s1" }, gestures = {} }, { level = 29 })
    check(grind ~= nil and grind.targetLevel == 32 and grind.missing == 3,
        "farm #4 : conseille de farmer jusqu'au niveau 32 (+3)")
    local noGrind = ns.GrindTarget({ phase = { title = "Elwynn", niveaux = { 5, 10 } }, step = { id = "s2" }, gestures = {} }, { level = 8 })
    check(noGrind == nil, "farm #4 : aucun conseil quand le niveau suffit")

    -- 2. Splits rerolls (#10)
    ns.db.journal = {
        ["RerollA-Test"] = {
            { level = 1, played = 0 },
            { level = 2, played = 300 },
            { level = 3, played = 900 },
        },
        ["RerollB-Test"] = {
            { level = 1, played = 0 },
            { level = 2, played = 420 },
            { level = 3, played = 1200 },
        },
    }
    local cmp = ns.CompareLevelSplits("RerollA-Test", "RerollB-Test")
    check(cmp ~= nil and #cmp.rows == 2 and cmp.totalDelta == -300 and cmp.refName == "RerollB",
        "splits #10 : RerollA est 5 min plus rapide que RerollB sur 2 niveaux")

    -- 3. Macro de ciblage (#11)
    local body = ns.BuildTargetMacroBody({ "Loup gris", "Hogger" }, 8)
    check(body == "/cleartarget\n/targetexact Loup gris\n/targetexact Hogger\n/tm !8",
        "macro #11 : corps valide avec préfixe Forever /tm !8")
    local createdName, createdBody
    GetMacroInfo = function() return nil end
    CreateMacro = function(name, _, text) createdName, createdBody = name, text end
    InCombatLockdown = function() return true end
    local okC, errC = ns.UpdateTargetMacro({ "Hogger" }, 8)
    check(okC == false and errC == "combat", "macro #11 : création bloquée en combat")
    InCombatLockdown = function() return false end
    local okM, stM = ns.UpdateTargetMacro({ "Hogger" }, 8)
    check(okM == true and stM == "created" and createdName == "ChillaxCible" and createdBody:find("/tm !8", 1, true) ~= nil,
        "macro #11 : créée hors combat")

    -- 4. Survie (noyade) & skip gossip
    check(ns.CheckBreath(15000, 60000) == true, "survie : alerte noyade sous 35 % de souffle")
    check(ns.CheckBreath(12000, 60000) == false, "survie : pas de répétition tant que le souffle reste bas")
    check(ns.CheckBreath(50000, 60000) == false, "survie : réarme l'alerte quand le souffle remonte")
    local taxiPick = ns.PickAutoGossipOption({ { gossipOptionID = 42, type = "taxi" } })
    check(taxiPick ~= nil and taxiPick.gossipOptionID == 42, "gossip : sélectionne automatiquement le vol unique")
    check(ns.PickAutoGossipOption({ { gossipOptionID = 99, type = "gossip" } }) == nil,
        "gossip : ignore les dialogues ordinaires")

    -- 5. Scanner HV (Forever)
    ns.EvaluateItemLink = function(link)
        if link == "item:1" then return { delta = 4.5, isUpgrade = true, spec = "protection", slot = "shield" } end
        if link == "item:2" then return { delta = 9.0, isUpgrade = true, spec = "protection", slot = "head" } end
        return { delta = -2.0, isUpgrade = false }
    end
    local bestAH = ns.PickBestAHUpgrades({
        { link = "item:1", buyout = 50000, minLevel = 20 },
        { link = "item:2", buyout = 120000, minLevel = 20 },
        { link = "item:3", buyout = 10000, minLevel = 20 },
        { link = "item:2", buyout = 1000, minLevel = 60 },
    }, 2, 25)
    check(#bestAH == 2 and bestAH[1].link == "item:2" and bestAH[2].link == "item:1",
        "scan HV : classe les meilleures améliorations et filtre le niveau")

    SlashCmdList.CHILLAX("gossip off"); check(ns.SkipGossipEnabled() == false, "commande : /chill gossip off")
    SlashCmdList.CHILLAX("gossip on");  check(ns.SkipGossipEnabled() == true, "commande : /chill gossip on")

    -- Restauration
    ns.db.journal = saved.journal
    InCombatLockdown = saved.inCombat
    GetMacroInfo, CreateMacro, EditMacro, DeleteMacro = saved.getMacro, saved.createMacro, saved.editMacro, saved.deleteMacro
    ns.EvaluateItemLink = saved.evalLink
end
do
    -- Vérification de la parité FR/EN et du rendu en anglais (enUS).
    local missingEn, missingFr = 0, 0
    for k in pairs(ns.Locales.frFR or {}) do
        if ns.Locales.enUS[k] == nil then missingEn = missingEn + 1 end
    end
    for k in pairs(ns.Locales.enUS or {}) do
        if type(k) == "string" and k ~= "__index" and ns.Locales.frFR[k] == nil then missingFr = missingFr + 1 end
    end
    check(missingEn == 0 and missingFr == 0, "i18n : parité totale des clés frFR et enUS")
    local savedL = ns.L
    ns.L = ns.Locales.enUS
    check(ns.T("tip_prof_now") == "in progress" and ns.T("hud_grind_badge") == "GRIND"
        and ns.T("qr_best_upgrade") == "Chillax — best upgrade"
        and ns.T("alert_patrol") == "patrol"
        and ns.T("eg_kind_acces") == "Raid Attunement",
        "i18n : les nouveaux libellés s'affichent bien en anglais (enUS)")
    ns.L = savedL
end
-- Retours multiples : « local a, b = f and f() » ne gardait que la première valeur.
do
    local saved = { print = print, trainerDue = ns.TrainerSpellsDue, trainerNext = ns.NextTrainerLevel, banner = ns.TalentBannerRefresh,
        talent = ns.NextTalent, names = ns.CurrentGuideTargetNames, macro = ns.UpdateTargetMacro, scan = ns.ScanAHUpgrades,
        target = ns.GuideTarget }
    local said
    local function chill(command)
        said = ""
        print = function(...) said = said .. table.concat({ ... }, " ") .. "\n" end
        SlashCmdList.CHILLAX(command)
        print = saved.print
        return said
    end
    ns.TrainerSpellsDue = function() return {} end
    ns.NextTrainerLevel = function() return 26, 3 end
    check(chill("sorts"):find(ns.T("trainer_uptodate_next", 26, 3), 1, true), "/chill sorts : niveau et nombre des prochains sorts")
    ns.TalentBannerRefresh = function() return nil end
    ns.NextTalent = function() return 25, "Rédemption" end
    check(chill("talent"):find("(niv. 25) : Rédemption", 1, true), "/chill talent : annonce le prochain talent")
    ns.CurrentGuideTargetNames = function() return { "Hogger" } end
    ns.UpdateTargetMacro = function() return true, "created" end
    check(chill("cible"):find(ns.T("cmd_macro_created"), 1, true), "/chill cible : distingue macro créée et mise à jour")
    ns.UpdateTargetMacro = function() return false, "combat" end
    check(chill("cible"):find(ns.T("cmd_macro_combat"), 1, true), "/chill cible : dit que le combat bloque la macro")
    ns.ScanAHUpgrades = function() return false, "cooldown" end
    check(chill("hv"):find(ns.T("cmd_ah_cd"), 1, true), "/chill hv : dit que le scan est en recharge")
    -- Étape sans quêtes : la flèche vise son premier lieu.
    local step = { id = "test-lieu", label = "Le phare", ou = { { map = 1431, x = 40, y = 60 } } }
    ns.GuideTarget = function() return { id = "test-phase", title = "Test", steps = { step } }, step end
    local gesture = ns.HubGestures().gestures[1]
    local point = gesture and gesture.points[1]
    check(point and gesture.name == "Le phare" and point.map == 1431 and point.x == 40 and point.y == 60,
        "guidage : une étape sans quêtes vise son lieu")
    ns.TrainerSpellsDue, ns.NextTrainerLevel, ns.TalentBannerRefresh, ns.NextTalent = saved.trainerDue, saved.trainerNext, saved.banner, saved.talent
    ns.CurrentGuideTargetNames, ns.UpdateTargetMacro, ns.ScanAHUpgrades, ns.GuideTarget = saved.names, saved.macro, saved.scan, saved.target
end
-- Commandes : l'état annoncé est le nouveau, un code d'import garde ses majuscules, la version vient du .toc.
do
    local savedPrint, savedImport, savedFast, said, received = print, ns.ImportState, ns.Perso().rapide, "", nil
    ns.Perso().rapide = nil
    local answers = {}
    for turn = 1, 3 do
        said = ""
        print = function(text) said = said .. tostring(text) end
        SlashCmdList.CHILLAX("guide carte")
        print = savedPrint
        answers[turn] = said:find("masquée", 1, true) and "masquée" or said:find("affichée", 1, true) and "affichée" or "?"
    end
    check(table.concat(answers, ",") == "masquée,affichée,masquée", "/chill guide carte : dit le nouvel état (" .. table.concat(answers, ",") .. ")")
    ns.ImportState = function(raw) received = raw; return true, 0 end
    print = function() end
    SlashCmdList.CHILLAX("Import CHILLAX1:AbCd")
    print, ns.ImportState, ns.Perso().rapide = savedPrint, savedImport, savedFast
    check(received == "CHILLAX1:AbCd", "/chill import : le code garde ses majuscules (" .. tostring(received) .. ")")
    check(ChillaxAPI.Version == C_AddOns.GetAddOnMetadata(), "version : celle du .toc, pas une copie")
end
-- Bus d'événements : un écouteur en erreur est signalé et n'arrête pas les suivants.
do
    local savedErrors, savedLog, got = errors, ns.db.errors, {}
    errors, ns.db.errors = {}, {}
    ns.On("TEST_BUS", function() error("panne") end)
    ns.On("TEST_BUS", function(a, b) got.event = a .. b end)
    ns.Listen("TEST_BUS", function() error("panne") end)
    ns.Listen("TEST_BUS", function() got.signal = true end)
    fire("TEST_BUS", "a", "b")
    ns.Fire("TEST_BUS")
    local reported, logged = #errors, #ns.db.errors
    errors, ns.db.errors = savedErrors, savedLog
    check(got.event == "ab" and got.signal and reported == 2 and logged == 2,
        "bus : une erreur est signalée et les écouteurs suivants tournent")
end
-- Vérifications par domaine : chaque cas de specs/ part d'un état neuf (voir specs/kit.lua).
if MODE ~= "real" then
    local folder = debug.getinfo(1, "S").source:match("^@(.*)harness%.lua$") .. "specs/"
    runTimers()
    local kit = assert(loadfile(folder .. "kit.lua"))(ns, check)
    for _, name in ipairs({ "route", "guidage", "tournee", "routes", "chrono", "sac", "marchand", "director", "bonus", "duvet", "detours", "minicarte" }) do
        assert(loadfile(folder .. name .. ".lua"))(ns, kit)
    end
end
SlashCmdList.CHILLAX("debug")
print("Erreurs :", #errors)
for _, e in ipairs(errors) do print("  " .. e) end
if MODE == "real" then
    local phase, step = ns.NextStep()
    print("NextStep :", phase and phase.id, step and step.id, step and step.label)
    ns.db.ui.tab = "route"; ns.db.ui.sel.route = nil; texts = {}; ns.Render()
    for i = 1, #texts do io.write("    R ", tostring(texts[i]), "\n") end
    ns.db.ui.tab = "metiers"; ns.db.ui.sel.metiers = "bourse"; texts = {}; ns.Render()
    for i = 1, #texts do io.write("    B ", tostring(texts[i]), "\n") end
    local sorted = ns.SortBags()
    for _, group in ipairs({ "caisse", "garder", "hv", "marchand" }) do
        for _, row in ipairs(sorted.groups[group]) do
            print(string.format("SAC %-8s %-24s ×%-3d %6d pc %s", group, row.entry.name, row.count, row.value, row.need and ("besoin " .. row.need) or ""))
        end
    end
end
if MODE == "real" then
    for _, o in ipairs(Chillax_Plan.objectifs or {}) do
        local items, chosen = ns.RouteState(o)
        local it = chosen and items[chosen]
        local st = it and it.status or {}
        local flags = (st.now and "now " or "") .. (st.current and "current " or "") .. (st.capped and "capped " or "") .. (st.ready and "ready" or "")
        print(string.format("METIER %-11s %2d étapes · focus %s [%s] %s", o.id, #items, it and it.palier.id or "-", flags, it and it.palier.label or ""))
    end
    for _, probe in ipairs({ { 128, 26, 1431 }, { 160, 32, 1417 }, { 200, 42, 1446 }, { 260, 52, 1449 }, { 285, 57, 1428 } }) do
        local list = ns.BestFarm(probe[1], probe[2], probe[3])
        local parts = {}
        for i = 1, math.min(3, #list) do
            local o = list[i]
            table.insert(parts, string.format("%s %.1f,%.1f n%d %d%% %s %.1f", o.zone.zone, o.amas.x, o.amas.y, o.amas.n,
                math.floor(o.share * 100 + 0.5), o.main and o.main.id or "-", o.score))
        end
        print(string.format("FARM rang %d niv %d carte %d : %s", probe[1], probe[2], probe[3], table.concat(parts, " | ")))
    end
end
