-- Guidage Ultra fast. Quand tu coches l'Ultra fast, le but est d'aller au plus vite : le hub en cours
-- devient une suite de gestes (prendre, faire, rendre) dans l'ordre qui évite les allers-retours, avec
-- une flèche vers le prochain. Le cadre remplace le suivi de Questie, qu'on cache sans toucher à ses
-- réglages : il revient dès que le mode s'arrête.

local _, ns = ...

-- proche   : rayon (en % de la hauteur de la carte) où l'on prend et rend tout avant de partir ;
-- arrive   : sous cette distance, tu y es ;
-- camp     : une apparition d'objectif compte comme un camp si au moins `voisins` autres sont à moins
--            de `camp` : la flèche préfère un camp à une apparition isolée ;
-- liste    : quêtes en cours montrées sous le geste ;
-- tournee  : gestes listés dans l'onglet Route.
-- vide     : secondes sans rien à prendre ni à faire dans un hub avant de le passer.
ns.GUIDE = { proche = 8, arrive = 1.5, camp = 5, voisins = 2, liste = 5, tournee = 8, vide = 10 }

local HUGE = math.huge
local ASPECT = 1.5 -- largeur / hauteur d'une carte de zone, quand le jeu ne donne pas sa taille
local atan2 = math.atan2 or math.atan
local unpack = unpack or table.unpack

-- Position et distances ------------------------------------------------------------------

local sizes = {}
-- Taille d'une carte en mètres (yards) : { w, h }, ou nil si le client ne sait pas la donner.
function ns.MapYards(map)
    if sizes[map] ~= nil then return sizes[map] or nil end
    local w, h
    if C_Map and C_Map.GetMapWorldSize then
        local ok, a, b = pcall(C_Map.GetMapWorldSize, map)
        if ok and type(a) == "number" and a > 0 and type(b) == "number" and b > 0 then w, h = a, b end
    end
    if not w and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D then
        -- Coin nord-ouest et coin sud-est : dans le monde, x va vers le nord et y vers l'ouest.
        local ok1, _, p1 = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(0, 0))
        local ok2, _, p2 = pcall(C_Map.GetWorldPosFromMapPos, map, CreateVector2D(1, 1))
        if ok1 and ok2 and p1 and p2 and p1.GetXY then
            local x1, y1 = p1:GetXY()
            local x2, y2 = p2:GetXY()
            if x1 and x2 and math.abs(y2 - y1) > 0 then w, h = math.abs(y2 - y1), math.abs(x2 - x1) end
        end
    end
    sizes[map] = w and { w = w, h = h } or false
    return sizes[map] or nil
end

-- Où tu es : { map, x, y } en 0-100, ou nil (instance, écran de chargement).
function ns.PlayerSpot()
    local map = ns.CurrentMap()
    if not map or not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
    local ok, point = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or type(point) ~= "table" or not point.GetXY then return nil end
    local x, y = point:GetXY()
    if not x or not y or (x == 0 and y == 0) then return nil end
    return { map = map, x = x * 100, y = y * 100 }
end

-- Écart entre toi et un point de la même carte, en % de sa hauteur (nil sur une autre carte).
-- dx vers l'est, dy vers le sud, à la même échelle.
function ns.Gap(pos, map, x, y)
    if not pos or not map or map ~= pos.map or not x or not y then return nil end
    local size = ns.MapYards(map)
    local aspect = size and size.w / size.h or ASPECT
    local dx, dy = (x - pos.x) * aspect, y - pos.y
    return math.sqrt(dx * dx + dy * dy), dx, dy
end

-- Rotation de la flèche (radians, sens inverse des aiguilles d'une montre, 0 = droit devant).
-- GetPlayerFacing : 0 au nord, pi/2 à l'ouest.
function ns.ArrowAngle(dx, dy, facing)
    return atan2(-dx, -dy) - (facing or 0)
end

local function yards(map, gap)
    local size = map and ns.MapYards(map)
    if not size or not gap then return nil end
    return gap / 100 * size.h
end

-- Les gestes d'un hub -----------------------------------------------------------------------

local points = {}
local function clearPoints() points = {} end

local function questInfo(questID)
    if not ns.Questie then return nil end
    return ns.Safe("quête", function() return ns.Questie.QuestInfo(questID) end)
end

local function npcSpot(npcId, prefer)
    if not npcId or not ns.Questie then return nil end
    local found = ns.Safe("position PNJ", function() return ns.Questie.NpcPosition(npcId, prefer) end)
    if not found then return nil end
    return found, ns.Safe("nom PNJ", function() return ns.Questie.NpcName(npcId) end)
end

-- Où se fait ce qui reste d'une quête, sur les cartes de la zone. La clé suit l'état des objectifs :
-- un objectif rempli retire ses points sans vider tout le cache à chaque monstre tué.
-- Chaque point garde son objectif et compte ses voisins (`crowd`) : un camp plutôt qu'un monstre égaré.
local function objectivePoints(questID, maps, signature)
    local key = questID .. ":" .. (signature or "")
    if points[key] then return points[key] end
    local list = {}
    if ns.Questie and ns.Questie.ObjectivePoints then
        for _, map in ipairs(maps) do
            local found = ns.Safe("objectifs", function() return ns.Questie.ObjectivePoints(questID, map) end, {}) or {}
            for _, point in ipairs(found) do
                list[#list + 1] = { map = map, x = point.x, y = point.y, objective = point.objective }
            end
        end
    end
    for _, point in ipairs(list) do
        local crowd = 0
        for _, other in ipairs(list) do
            if other ~= point then
                local gap = ns.Gap(point, other.map, other.x, other.y)
                if gap and gap <= ns.GUIDE.camp then crowd = crowd + 1 end
            end
        end
        point.crowd = crowd
    end
    points[key] = list
    return list
end

-- Ce qu'il reste à faire d'une quête du journal : le premier objectif pas rempli (« Loup : 3/8 »).
local function nextObjective(entry)
    for _, objective in ipairs(entry and entry.objectives or {}) do
        if not objective.done and objective.text then return objective.text end
    end
end

-- Texte de chaque objectif encore ouvert, par rang (« Truand défias tué : 0/5 »).
local function objectiveTexts(entry)
    local texts = {}
    for index, objective in ipairs(entry and entry.objectives or {}) do
        if not objective.done and objective.text then texts[index] = objective.text end
    end
    return texts
end

local function signature(entry)
    local parts = {}
    for _, objective in ipairs(entry and entry.objectives or {}) do parts[#parts + 1] = objective.done and "1" or "0" end
    return table.concat(parts)
end

local makeTurnIn, makeObjectives

-- Rendre : le PNJ qui la reprend, de préférence sur la carte où tu es.
function makeTurnIn(hub, questID, entry)
    local info = questInfo(questID) or {}
    local spot, npc = npcSpot((entry and entry.finisherId) or info.finisherId, hub.prefer)
    return {
        kind = "rendre", quest = questID, name = (entry and entry.title) or info.name or ("Quête " .. questID),
        npc = npc or (entry and entry.finisher), map = spot and spot.map, x = spot and spot.x, y = spot and spot.y,
    }
end

-- Faire : les points des objectifs qui restent. Sans point connu (escorte, exploration), le geste
-- reste dans la liste sans flèche.
function makeObjectives(hub, questID, entry)
    local info = questInfo(questID) or {}
    return {
        kind = "faire", quest = questID, name = (entry and entry.title) or info.name or ("Quête " .. questID),
        note = nextObjective(entry), texts = objectiveTexts(entry),
        points = objectivePoints(questID, hub.maps, entry and signature(entry)),
        follow = function() return makeTurnIn(hub, questID, nil) end,
    }
end

-- Prendre : le donneur d'après Questie, sinon le lieu du hub.
local function makePickUp(hub, questID)
    local info = questInfo(questID) or {}
    local spot, npc = npcSpot(info.starterId, hub.prefer)
    if not spot then
        local ou = hub.step.ou and hub.step.ou[1]
        if ou and ou.map then spot, npc = { map = ou.map, x = ou.x, y = ou.y }, ou.nom end
    end
    return {
        kind = "prendre", quest = questID, name = info.name or ("Quête " .. questID), npc = npc,
        map = spot and spot.map, x = spot and spot.x, y = spot and spot.y,
        follow = function()
            local doing = makeObjectives(hub, questID, nil)
            if #doing.points == 0 then return makeTurnIn(hub, questID, nil) end
            return doing
        end,
    }
end

local function contains(list, value)
    for _, item in ipairs(list) do if item == value then return true end end
    return false
end

-- Le hub en cours de la route rapide et ses gestes possibles maintenant. Nil hors Ultra fast.
-- Les quêtes du journal prises ailleurs dans la zone comptent aussi : on ne les laisse pas en plan.
function ns.HubGestures(who)
    who = who or ns.Me()
    if not ns.FastActive(who) then return nil end
    local phase, step = ns.NextStep(who)
    if not phase or not phase.rapide then return nil end
    local here = ns.CurrentMap()
    local maps = {}
    if here and ns.PhaseHasMap(phase, here) then maps[1] = here end
    for _, map in ipairs(phase.maps or {}) do
        if not contains(maps, map) then maps[#maps + 1] = map end
    end
    local hub = { phase = phase, step = step, maps = maps, prefer = maps[1], gestures = {}, current = {} }

    local log = {}
    for _, entry in ipairs(ns.Safe("journal", ns.QuestLog, {}) or {}) do log[entry.id] = entry end

    local stepQuests = ns.StepQuests(step, who)
    local seen = {}
    local bonus = {}
    for _, questID in ipairs(step.bonus or {}) do bonus[questID] = true end
    local function add(questID, mayPickUp)
        if seen[questID] then return end
        seen[questID] = true
        if who.done(questID) then return end
        local entry = log[questID]
        if entry then
            local gesture = entry.complete and makeTurnIn(hub, questID, entry) or makeObjectives(hub, questID, entry)
            table.insert(hub.gestures, gesture)
            table.insert(hub.current, { quest = questID, name = gesture.name, complete = entry.complete, note = gesture.note })
        elseif mayPickUp and not bonus[questID] then
            -- Questie sait si elle est prenable (niveau, quête d'avant) ; sans Questie, on la propose.
            local available = ns.Questie and ns.Questie.IsAvailable and ns.Safe("disponible", function()
                return ns.Questie.IsAvailable(questID)
            end)
            if available ~= false then table.insert(hub.gestures, makePickUp(hub, questID)) end
        end
    end
    for _, questID in ipairs(stepQuests) do
        add(questID, true)
    end
    for _, other in ipairs(phase.steps or {}) do
        if other ~= step then
            for _, questID in ipairs(ns.StepQuests(other, who)) do
                if log[questID] then add(questID, false) end
            end
        end
    end
    local _, doneCount, needed = ns.StepCounts(step, who)
    hub.done, hub.needed = doneCount, needed
    return hub
end

-- L'ordre ---------------------------------------------------------------------------------

-- Le point d'un geste le plus proche de toi : le PNJ, ou le plus proche des points d'objectif.
-- Pour des objectifs : le camp le plus proche (un point entouré d'autres), et une apparition isolée
-- seulement s'il n'y a pas de camp sur la carte.
local function reach(gesture, pos)
    if gesture.points then
        local best, bestPoint, lone, lonePoint
        for _, point in ipairs(gesture.points) do
            local gap = ns.Gap(pos, point.map, point.x, point.y)
            if gap then
                if (point.crowd or 0) >= ns.GUIDE.voisins then
                    if not best or gap < best then best, bestPoint = gap, point end
                elseif not lone or gap < lone then
                    lone, lonePoint = gap, point
                end
            end
        end
        if best then return best, bestPoint end
        return lone, lonePoint or gesture.points[1]
    end
    if gesture.map then
        return ns.Gap(pos, gesture.map, gesture.x, gesture.y), gesture
    end
end

-- Ce que le cadre écrit sous le geste : le PNJ, ou l'objectif que vise la flèche (« Truand défias tué :
-- 0/5 » quand elle pointe un truand), pas forcément le premier de la quête.
function ns.GestureWhere(gesture, point)
    if gesture.npc then return gesture.npc end
    if point and point.objective and gesture.texts and gesture.texts[point.objective] then
        return gesture.texts[point.objective]
    end
    return gesture.note
end

-- La règle de vitesse, dans cet ordre :
--   1. prendre ce qui est à portée (on vide le hub avant de partir),
--   2. rendre ce qui est à portée (l'XP tout de suite, et la suite de la quête se débloque),
--   3. faire l'objectif le plus proche (les objectifs proches s'enchaînent sans retour),
--   4. rendre le reste, 5. prendre le reste.
ns.GUIDE_ORDER = {
    { kind = "prendre", near = true },
    { kind = "rendre", near = true },
    { kind = "faire" },
    { kind = "rendre" },
    { kind = "prendre" },
}

-- Le prochain geste depuis `pos` : le geste, son point visé ({ map, x, y } ou nil) et la distance.
function ns.PickGesture(gestures, pos)
    for _, rule in ipairs(ns.GUIDE_ORDER) do
        local best, bestGap, bestPoint
        for _, gesture in ipairs(gestures) do
            if gesture.kind == rule.kind then
                local gap, point = reach(gesture, pos)
                local near = gap ~= nil and gap <= ns.GUIDE.proche
                if (not rule.near or near) and (not best or (gap or HUGE) < bestGap) then
                    best, bestGap, bestPoint = gesture, gap or HUGE, point
                end
            end
        end
        if best then return best, bestPoint, bestGap < HUGE and bestGap or nil end
    end
end

-- La tournée du hub : on rejoue la règle en supposant chaque geste fait (une quête prise passe à ses
-- objectifs, des objectifs faits au rendu), depuis l'endroit du geste d'avant.
function ns.GestureTour(hub, pos, limit)
    local pool, tour, here = {}, {}, pos
    for _, gesture in ipairs(hub and hub.gestures or {}) do pool[#pool + 1] = gesture end
    while #tour < (limit or ns.GUIDE.tournee) do
        local gesture, point = ns.PickGesture(pool, here)
        if not gesture then break end
        tour[#tour + 1] = { gesture = gesture, point = point }
        for index, other in ipairs(pool) do
            if other == gesture then table.remove(pool, index) break end
        end
        local follow = gesture.follow and gesture.follow()
        if follow then pool[#pool + 1] = follow end
        if point and point.map then here = { map = point.map, x = point.x, y = point.y } end
    end
    return tour
end

ns.GESTURE_LOOK = {
    prendre = { "Prendre", "gold" },
    faire = { "Faire", "azure" },
    rendre = { "Rendre", "done" },
}

-- Réglages : flèche et suivi Questie caché, par perso, actifs par défaut avec l'Ultra fast.
function ns.GuideOn(who)
    who = who or ns.Me()
    return ns.FastActive(who) and ns.FastSettings(who).guide ~= false
end

function ns.SetGuideOption(name, value, key)
    local perso = ns.Perso(key)
    perso.rapide = perso.rapide or {}
    perso.rapide[name] = value and true or false
    ns.Fire("STATE_CHANGED")
end

-- Grottes et mines -------------------------------------------------------------------------

-- La carte est plate : un objectif au fond d'une mine se rejoint par son entrée. Chillax l'apprend en te
-- regardant jouer, avec n'importe quel perso : quand tu passes de dehors à dedans (IsIndoors) dans un
-- sous-lieu nommé (« Mine de Jango »), le milieu entre ta dernière position dehors et la première dedans
-- est une entrée ; tant que tu restes dedans, il note l'étendue de l'intérieur. Une maison du village
-- s'apprend pareil, avec son propre intérieur : sa porte ne sert qu'aux objectifs qui sont dedans.
-- ChillaxDB.entrees[carte] = { { nom, x, y, minX, maxX, minY, maxY }, ... }
--   ecart  : deux entrées plus proches que ça sont la même ;
--   marge  : un objectif à moins de ça de l'intérieur appris compte comme dedans ;
--   max    : lieux gardés par carte.
ns.CAVE = { ecart = 3, marge = 1, max = 40 }

local outside, indoorsBefore, inside

local function round1(value) return math.floor(value * 10 + 0.5) / 10 end

local function cavesOn(map)
    ns.db.entrees = ns.db.entrees or {}
    ns.db.entrees[map] = ns.db.entrees[map] or {}
    return ns.db.entrees[map]
end

-- Un pas d'apprentissage, une fois par seconde.
function ns.LearnCaves()
    if not ns.db then return end
    local pos = ns.PlayerSpot()
    if not pos then outside, indoorsBefore, inside = nil, nil, nil return end
    local indoors = IsIndoors and IsIndoors() or false
    if not indoors then
        outside, indoorsBefore, inside = pos, false, nil
        return
    end
    local name = GetSubZoneText and GetSubZoneText() or ""
    if indoorsBefore == false and outside and outside.map == pos.map and name ~= "" then
        local door = { x = round1((outside.x + pos.x) / 2), y = round1((outside.y + pos.y) / 2) }
        local list = cavesOn(pos.map)
        inside = nil
        for _, cave in ipairs(list) do
            local gap = ns.Gap({ map = pos.map, x = cave.x, y = cave.y }, pos.map, door.x, door.y)
            if cave.nom == name and gap and gap <= ns.CAVE.ecart then inside = cave break end
        end
        if not inside and #list < ns.CAVE.max then
            inside = { nom = name, x = door.x, y = door.y }
            table.insert(list, inside)
        end
    end
    if inside and inside.nom == name then
        inside.minX = round1(math.min(inside.minX or pos.x, pos.x))
        inside.maxX = round1(math.max(inside.maxX or pos.x, pos.x))
        inside.minY = round1(math.min(inside.minY or pos.y, pos.y))
        inside.maxY = round1(math.max(inside.maxY or pos.y, pos.y))
    end
    indoorsBefore = true
end

-- Tu es dans ce lieu : entré sous nos yeux, ou déjà dedans à la connexion (couvert, même sous-lieu).
local function within(cave)
    if inside and inside.nom == cave.nom then return true end
    return (IsIndoors and IsIndoors() and GetSubZoneText and GetSubZoneText() == cave.nom) and true or false
end

-- Le point où envoyer la flèche : l'entrée apprise si la cible est dans un intérieur et toi dehors.
function ns.ThroughEntrance(point, pos)
    if not point or not point.map or not ns.db or not ns.db.entrees then return point end
    local list = ns.db.entrees[point.map]
    if not list then return point end
    local margin = ns.CAVE.marge
    for _, cave in ipairs(list) do
        if cave.minX and point.x >= cave.minX - margin and point.x <= cave.maxX + margin
            and point.y >= cave.minY - margin and point.y <= cave.maxY + margin then
            if within(cave) then return point end
            return { map = point.map, x = cave.x, y = cave.y, entree = cave.nom }
        end
    end
    return point
end

ns.On("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.NewTicker then
        C_Timer.NewTicker(1, function() ns.Safe("entrées", ns.LearnCaves) end)
    end
end)

-- Le suivi de Questie -----------------------------------------------------------------------

-- On cache son cadre tant que le guidage tourne ; Questie le remontre à sa prochaine mise à jour.
-- Ses boutons d'objets de quête sont protégés : jamais pendant un combat.
local questieWanted, questieHidden, questieHooked = false, false, false

local function applyQuestie()
    local frame = _G.Questie_BaseFrame
    if InCombatLockdown and InCombatLockdown() then return end
    if questieWanted and frame and not questieHooked then
        questieHooked = true
        frame:HookScript("OnShow", function(self)
            if questieHidden and not (InCombatLockdown and InCombatLockdown()) then self:Hide() end
        end)
    end
    if questieWanted and frame then
        questieHidden = true
        frame:Hide()
    elseif not questieWanted and questieHidden then
        questieHidden = false
        if ns.Questie and ns.Questie.RefreshTracker then ns.Safe("suivi Questie", ns.Questie.RefreshTracker) end
    end
end

local function setQuestie(hide)
    questieWanted = hide and true or false
    applyQuestie()
    -- Questie monte son cadre quelques secondes après la connexion : on repasse plus tard.
    if questieWanted and not questieHidden then C_Timer.After(5, applyQuestie) end
end
ns.On("PLAYER_REGEN_ENABLED", applyQuestie)

function ns.QuestieHidden() return questieHidden end

-- Le cadre ---------------------------------------------------------------------------------

local frame, arrow, kindText, countText, nameText, subText, line, rows
local hub, gesture, aim, target
local ROW_H, TOP_H, WIDTH = 15, 62, 280

local function color(name)
    local C = ns.C or {}
    return C[name] or { 1, 1, 1 }
end

local function hexColor(c)
    local function byte(v) return math.floor(v * 255 + 0.5) end
    return string.format("|cff%02x%02x%02x", byte(c[1]), byte(c[2]), byte(c[3]))
end

local function fontOf(name, fallback)
    return (ns.F and ns.F[name]) or fallback
end

local function savePosition(self)
    local point, _, relative, x, y = self:GetPoint()
    ns.db.ui.guide = { point = point, relative = relative, x = x, y = y }
end

local function build()
    if frame then return end
    frame = CreateFrame("Button", "ChillaxGuide", UIParent)
    frame:SetSize(WIDTH, TOP_H)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local saved = ns.db.ui.guide
    if saved and saved.point then
        frame:SetPoint(saved.point, UIParent, saved.relative or saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -60, -240)
    end
    local bg = color("bg")
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(bg[1], bg[2], bg[3], 0.88)
    local edge = frame:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetWidth(3)
    frame.edge = edge

    arrow = frame:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture("Interface\\AddOns\\Chillax\\Media\\fleche")
    arrow:SetSize(38, 38)
    arrow:SetPoint("TOPLEFT", 12, -12)

    local function text(fontName, fallback, anchor, x, y, width, justify)
        local fs = frame:CreateFontString(nil, "OVERLAY")
        fs:SetFontObject(fontOf(fontName, fallback))
        fs:SetPoint(anchor, x, y)
        if width then fs:SetWidth(width) end
        fs:SetJustifyH(justify or "LEFT")
        fs:SetWordWrap(false)
        return fs
    end
    kindText = text("tiny", GameFontHighlightSmall, "TOPLEFT", 60, -9, 150)
    countText = text("tiny", GameFontHighlightSmall, "TOPRIGHT", -10, -9, 90, "RIGHT")
    nameText = text("heading", GameFontNormal, "TOPLEFT", 60, -22, WIDTH - 70)
    subText = text("small", GameFontHighlightSmall, "TOPLEFT", 60, -40, WIDTH - 70)
    line = frame:CreateTexture(nil, "BORDER")
    line:SetPoint("TOPLEFT", 10, -TOP_H)
    line:SetPoint("TOPRIGHT", -10, -TOP_H)
    line:SetHeight(1)
    local hair = color("hairline")
    line:SetColorTexture(hair[1], hair[2], hair[3], hair[4] or 0.09)
    rows = {}
    for index = 1, ns.GUIDE.liste do
        local top = -TOP_H - 6 - (index - 1) * ROW_H
        rows[index] = {
            left = text("small", GameFontHighlightSmall, "TOPLEFT", 14, top, WIDTH - 100),
            right = text("small", GameFontHighlightSmall, "TOPRIGHT", -10, top, 80, "RIGHT"),
        }
    end

    frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition(self)
        self.movedAt = GetTime and GetTime() or 0
    end)
    frame:SetScript("OnClick", function(self, button)
        -- Le bouton relâché au bout d'un glisser n'est pas un clic.
        if self.movedAt and GetTime and GetTime() - self.movedAt < 0.3 then return end
        if button == "RightButton" then
            if ns.OpenRoute then ns.OpenRoute() end
        elseif target and gesture then
            ns.ShowOnMap(target, gesture.name)
        end
    end)
    frame:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Ultra fast · prochain geste")
        GameTooltip:AddLine("Clic : sur la carte (et flèche TomTom)", 1, 1, 1)
        GameTooltip:AddLine("Clic droit : la tournée du hub dans Chillax", 1, 1, 1)
        GameTooltip:AddLine("Glisser : déplacer · /chill guide : couper", 0.6, 0.6, 0.64)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)

    local elapsedSum, ticks = 0, 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        elapsedSum = elapsedSum + (elapsed or 0)
        if elapsedSum < 0.05 then return end
        elapsedSum = 0
        ticks = ticks + 1
        -- Toutes les secondes : en marchant, l'objectif le plus proche change.
        if ticks % 20 == 0 then ns.GuidePick() end
        ns.GuideArrow()
    end)
end

-- Remplit le haut du cadre : le geste, son lieu ; la flèche se règle à part, en continu.
local function fillGesture(pos)
    local look = gesture and ns.GESTURE_LOOK[gesture.kind]
    local count = string.format("hub %d/%d", math.min(hub.done, hub.needed), hub.needed)
    countText:SetText(hexColor(color("muted")) .. count .. "|r")
    if not gesture then
        kindText:SetText(hexColor(color("muted")) .. "HUB|r")
        nameText:SetText(hub.step.label or "Hub")
        nameText:SetTextColor(unpack(color("ink")))
        subText:SetText("Rien de prenable pour l'instant : un niveau ou la quête d'avant manque.")
        subText:SetTextColor(unpack(color("muted")))
        frame.edge:SetColorTexture(unpack(color("hairline")))
        return
    end
    local tint = color(look[2])
    kindText:SetText(hexColor(tint) .. string.upper(look[1]) .. "|r")
    nameText:SetText(gesture.name)
    nameText:SetTextColor(unpack(color("ink")))
    frame.edge:SetColorTexture(tint[1], tint[2], tint[3], 0.9)
    subText:SetTextColor(unpack(color("muted")))
    ns.GuideArrow(pos)
end

-- Le bas : les quêtes du journal pour ce hub, comme le suivi de Questie, en plus sobre.
local function fillRows()
    local shown = 0
    for index, row in ipairs(rows) do
        local quest = hub.current[index]
        if quest then
            shown = index
            local mark = quest.complete and hexColor(color("done")) or hexColor(color("ink"))
            row.left:SetText(mark .. quest.name .. "|r")
            local progress = quest.complete and "à rendre" or (quest.note and quest.note:match("(%d+%s*/%s*%d+)%s*$")) or ""
            row.right:SetText((quest.complete and hexColor(color("done")) or hexColor(color("muted"))) .. progress .. "|r")
            row.left:Show()
            row.right:Show()
        else
            row.left:Hide()
            row.right:Hide()
        end
    end
    if shown > 0 then line:Show() else line:Hide() end
    frame:SetHeight(TOP_H + (shown > 0 and (12 + shown * ROW_H) or 0))
end

-- Choisit le geste depuis ta position (appelé à chaque changement et toutes les secondes).
function ns.GuidePick()
    if not hub or not frame then return end
    local pos = ns.PlayerSpot()
    gesture, aim = ns.PickGesture(hub.gestures, pos)
    target = ns.ThroughEntrance(aim, pos)
    fillGesture(pos)
end

-- Oriente la flèche et écrit la distance.
function ns.GuideArrow(pos)
    if not frame or not hub then return end
    if not gesture then arrow:Hide() return end
    pos = pos or ns.PlayerSpot()
    local muted = hexColor(color("muted"))
    local who = ns.GestureWhere(gesture, aim)
    if target and target.entree then
        who = (who and (who .. " · ") or "") .. "par l'entrée : " .. target.entree
    end
    local gap, dx, dy
    if target then gap, dx, dy = ns.Gap(pos, target.map, target.x, target.y) end
    if not target then
        arrow:Hide()
        subText:SetText(muted .. (who or "Pas de position connue : lis le journal.") .. "|r")
        return
    end
    if not gap then
        arrow:Hide()
        subText:SetText(muted .. (who and (who .. " · ") or "") .. "sur " .. (ns.MapName(target.map) or "une autre carte") .. "|r")
        return
    end
    local facing = GetPlayerFacing and GetPlayerFacing()
    local here = gap <= ns.GUIDE.arrive
    if here then
        arrow:SetRotation(0)
        arrow:SetVertexColor(unpack(color("done")))
    elseif facing then
        arrow:SetRotation(ns.ArrowAngle(dx, dy, facing))
        arrow:SetVertexColor(unpack(color("gold")))
    end
    arrow:SetShown(here or facing ~= nil)
    local distance = yards(target.map, gap)
    local where = here and (hexColor(color("done")) .. "tu y es|r")
        or (distance and string.format("%d m", math.floor(distance / 5 + 0.5) * 5))
        or string.format("%.0f, %.0f", target.x, target.y)
    subText:SetText(muted .. (who and (who .. " · ") or "") .. "|r" .. (here and where or (muted .. where .. "|r")))
end

local queue

-- Un hub où il ne reste rien à prendre ni rien dans ton journal (niveau trop bas, quête d'avant faite
-- ailleurs, quête que Questie ne propose pas) ne doit pas figer la route. Il est passé tout seul après
-- `vide` secondes, le temps que Questie montre une éventuelle suite de quête, et seulement une fois que
-- Questie a calculé les quêtes prenables. Coché comme à la main : décochable dans l'onglet Route.
local emptyStep, emptySince

local function skipEmptyHub(found)
    if not found or #found.gestures > 0 then
        emptyStep = nil
        return false
    end
    local ready = ns.Questie and ns.Questie.AvailableReady and ns.Safe("Questie prêt", ns.Questie.AvailableReady)
    if not ready then return false end
    local now = GetTime and GetTime() or 0
    if emptyStep ~= found.step.id then
        emptyStep, emptySince = found.step.id, now
        C_Timer.After(ns.GUIDE.vide + 0.5, function() if queue then queue() end end)
        return false
    end
    if now - emptySince < ns.GUIDE.vide then return false end
    emptyStep = nil
    local left = 0
    for _, questID in ipairs(ns.StepQuests(found.step)) do
        if not ns.QuestDone(questID) then left = left + 1 end
    end
    print(string.format("|cffe2b657Chillax|r : hub « %s » passé, rien à y prendre pour l'instant (%d quête%s non faite%s). "
        .. "Décoche-le dans l'onglet Route pour y revenir.", found.step.label or found.step.id, left,
        left > 1 and "s" or "", left > 1 and "s" or ""))
    ns.SetManual(found.step.id, true)
    return true
end

-- Recalcule tout : appelé sur les événements de quête, de zone et de réglage.
function ns.GuideRefresh()
    local me = ns.Me()
    local on = ns.GuideOn(me)
    setQuestie(on and ns.FastSettings(me).questie ~= false)
    local found = ns.FastActive(me) and ns.Safe("guidage", ns.HubGestures) or nil
    -- Hub passé : SetManual relance le calcul (STATE_CHANGED) sur le hub suivant.
    if skipEmptyHub(found) then return end
    hub = on and found or nil
    if not hub then
        gesture, aim, target = nil, nil, nil
        if frame then frame:Hide() end
        return
    end
    build()
    fillRows()
    ns.GuidePick()
    frame:Show()
end

local queued = false
function queue()
    if queued then return end
    queued = true
    C_Timer.After(0.4, function()
        queued = false
        ns.Safe("guidage", ns.GuideRefresh)
    end)
end
for _, event in ipairs({ "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_TURNED_IN", "QUEST_REMOVED",
    "PLAYER_LEVEL_UP", "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD" }) do
    ns.On(event, queue)
end
ns.Listen("STATE_CHANGED", queue)
ns.On("ZONE_CHANGED_NEW_AREA", clearPoints)
