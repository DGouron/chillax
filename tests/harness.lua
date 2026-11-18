-- Fausse API WoW pour exécuter Chillax v4 hors du jeu.
local ADDON_DIR, MODE = ...
local frames, eventFrames, timers, texts = {}, {}, {}, {}
local now = 1794900000
lines = 0
local errors = {}
local calls = {}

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
    function w:GetFrameLevel() return 1 end
    function w:GetStringWidth() return 6 * #(tostring(self.text or "")) end
    function w:SetBackdrop() end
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
C_Map = {
    GetAreaInfo = function(id) return "Zone " .. id end,
    GetMapInfo = function(id) return { name = "Carte " .. id } end,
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

local ns = {}
for _, file in ipairs({ "Plan", "Core", "QuestieBridge", "Journal", "UI" }) do
    local chunk = assert(loadfile(ADDON_DIR .. "/" .. file .. ".lua"))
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
        } },
        { id = "monture", titre = "Montures", paliers = { { id = "monture-40", label = "Destrier", level = 40, gold = 90 } } },
        { id = "secourisme", titre = "Secourisme (facultatif)", skill = "Secourisme", paliers = { { id = "secourisme-apprenti", type = "formation", label = "Apprenti", max = 75, level = 1 } } },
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
for _, tab in ipairs({ "route", "metiers", "decouvertes", "quetes", "stats", "cap60", "disponibles" }) do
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

-- Quêtes : journal puis autour.
ns.db.ui.tab = "quetes"; ns.db.ui.questMode = "autour"; texts = {}; ns.Render()
print("Autour de toi :", #texts, "textes")
ns.db.ui.questMode = "journal"

-- Redimensionnement puis déconnexion.
panel:SetSize(1200, 800)
runTimers()
SlashCmdList.CHILLAX("reset")
fire("PLAYER_LOGOUT")
local snap = ns.db.chars["Gros-Royaume"]
print("Instantané :", snap and snap.level, snap and #snap.skills, "métiers")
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
end
if MODE == "real" then
    for _, o in ipairs(Chillax_Plan.objectifs or {}) do
        local items, chosen = ns.RouteState(o)
        local it = chosen and items[chosen]
        local st = it and it.status or {}
        local flags = (st.now and "now " or "") .. (st.current and "current " or "") .. (st.capped and "capped " or "") .. (st.ready and "ready" or "")
        print(string.format("METIER %-11s %2d étapes · focus %s [%s] %s", o.id, #items, it and it.palier.id or "-", flags, it and it.palier.label or ""))
    end
end
