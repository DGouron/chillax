-- Outils des vérifications par domaine (specs/*.lua). Chaque cas part d'un état neuf : base vide, horloge
-- neuve, minuteries à la main, chat écouté. Tout ce qu'il change (API du jeu, plan, base, fonctions de
-- l'addon) est remis en place après lui, même s'il plante : l'ordre des cas ne compte pas.
local ns, check = ...
local kit = {}
local started = 0

local realPrint = print

local function copy(source)
    local out = {}
    for key, value in pairs(source) do out[key] = value end
    return out
end

local function restore(target, before)
    for key in pairs(target) do if before[key] == nil then target[key] = nil end end
    for key, value in pairs(before) do target[key] = value end
end

-- Vérifier par comparaison : l'échec dit ce qui était attendu et ce qui est arrivé.
function kit.equal(actual, expected, label)
    local same = actual == expected
    local heard = print
    print = realPrint
    check(same, same and label or string.format("%s (attendu %s, obtenu %s)", label, tostring(expected), tostring(actual)))
    print = heard
end

-- Plusieurs valeurs en un texte, « 50 51 true » : un nombre rond s'écrit pareil en Lua 5.1 et dans fengari.
function kit.text(...)
    local out = {}
    for index = 1, select("#", ...) do
        local value = (select(index, ...))
        out[index] = type(value) == "number" and string.format("%.10g", value) or tostring(value)
    end
    return table.concat(out, " ")
end

function kit.case(name, body)
    local tables = { _G, ns, ns.plan, C_QuestLog, C_Map, C_Container, ns.GuideEngine, ns.RoadGraph }
    local before = {}
    for index, item in ipairs(tables) do before[index] = copy(item) end
    local tuning = { "FIT", "FAST", "GUIDE", "RESTES", "CHRONO", "PLAN", "CAVE", "TRAJET" }
    local settings = {}
    for _, key in ipairs(tuning) do settings[key] = copy(ns[key]) end

    local panel, shown = ChillaxPanel, ChillaxPanel:IsShown()
    panel:Hide() -- les plans inventés n'ont pas tout ce que les onglets affichent

    ns.db = { chars = {}, perso = {}, ui = { tab = "route" }, realm = "Royaume", main = "Gros-Royaume" }
    -- Loin de l'heure des cas précédents : un module qui retient une heure ne la croit pas récente.
    started = started + 1
    kit.now, kit.queue, kit.said = 100000 * started, {}, {}
    GetTime = function() return kit.now end
    C_Timer = { After = function(delay, fn) table.insert(kit.queue, { at = kit.now + delay, fn = fn }) end }
    print = function(...) table.insert(kit.said, table.concat({ ... }, " ")) end

    local ok, message = pcall(body)
    kit.advance(60) -- une minuterie en attente bloquerait un module (« déjà prévu ») dans le cas suivant
    for index, item in ipairs(tables) do restore(item, before[index]) end
    for _, key in ipairs(tuning) do restore(ns[key], settings[key]) end
    if shown then panel:Show() end
    if not ok then check(false, name .. " : " .. tostring(message)) end
end

-- Le temps passe : chaque minuterie part à son heure, dans l'ordre.
function kit.advance(seconds)
    local target = kit.now + seconds
    while true do
        local first
        for index, timer in ipairs(kit.queue) do
            if timer.at <= target and (not first or timer.at < kit.queue[first].at) then first = index end
        end
        if not first then break end
        local timer = table.remove(kit.queue, first)
        kit.now = timer.at
        timer.fn()
    end
    kit.now = target
end

-- Un événement du jeu, reçu par l'addon seulement.
function kit.fire(event, ...)
    for _, handler in ipairs(ns.handlers[event] or {}) do handler(...) end
end

-- Combien de lignes du chat contiennent ce texte.
function kit.heard(text)
    local count = 0
    for _, line in ipairs(kit.said) do if line:find(text, 1, true) then count = count + 1 end end
    return count
end

local function set(list)
    local out = {}
    for _, id in ipairs(list or {}) do out[id] = true end
    return out
end

-- Un perso inventé : niveau, quêtes faites, quêtes prises. `manual` : cases cochées ou décochées à la main.
function kit.who(level, done, log, extra)
    done, log = set(done), set(log)
    local who = {
        key = "Test-Royaume", level = level, class = "PALADIN", faction = "Alliance", profil = "route",
        done = function(id) return done[id] == true end,
        inLog = function(id) return log[id] == true end,
        manual = function() return nil end,
        skill = function() return nil end,
    }
    for key, value in pairs(extra or {}) do who[key] = value end
    return who
end

return kit
