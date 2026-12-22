-- Chillax : unique point d'accès à ChillaxDB (migrations, profils et collections persistantes).
-- Le fichier SavedVariables n'est écrit sur disque qu'à la déconnexion ou après /reload.

local ADDON, ns = ...
local Store = {}
ns.Store = Store

local function realmKey(realm)
    return ((realm or "?"):gsub("%s", ""))
end
ns.RealmKey = realmKey

local function count(list) return type(list) == "table" and #list or 0 end

-- Deux fiches du même perso : la plus récente gagne, sans perdre ce qu'elle aurait lu vide.
local function newerChar(a, b)
    local newer, older = a, b
    if (b.updatedAt or 0) > (a.updatedAt or 0) then newer, older = b, a end
    for _, field in ipairs({ "completed", "skills" }) do
        if count(newer[field]) == 0 and count(older[field]) > 0 then newer[field] = older[field] end
    end
    return newer
end

local function mergePerso(a, b)
    local merged = { etapes = {}, richest = math.max(a.richest or 0, b.richest or 0) }
    for _, source in ipairs({ a, b }) do
        for id, state in pairs(source.etapes or {}) do
            local known = merged.etapes[id]
            if not known or (state.at or 0) > (known.at or 0) then merged.etapes[id] = state end
        end
        for key, value in pairs(source) do
            if key ~= "etapes" and key ~= "richest" and merged[key] == nil then merged[key] = value end
        end
    end
    return merged
end

local function longer(a, b) return count(a) >= count(b) and a or b end

-- Les clés sans royaume (« Gros- », « Gros-? ») rejoignent la clé complète du même perso.
-- Le royaume de repli se déduit des fiches déjà écrites avec un royaume.
function ns.MergeBlankRealms(db)
    if not db.realm then
        for key in pairs(db.chars) do
            local realm = key:match("^.-%-(.+)$")
            if realm and realm ~= "?" then db.realm = realm break end
        end
    end
    db.journal, db.perso = db.journal or {}, db.perso or {}
    local stores = { { db.chars, newerChar }, { db.journal, longer }, { db.perso, mergePerso } }
    for _, pair in ipairs(stores) do
        local store, merge = pair[1], pair[2]
        local byName = {}
        for key in pairs(store) do
            local name, realm = key:match("^(.-)%-(.*)$")
            if name then
                byName[name] = byName[name] or { full = {}, blank = {} }
                table.insert((realm == "" or realm == "?") and byName[name].blank or byName[name].full, key)
            end
        end
        for name, keys in pairs(byName) do
            local full
            if #keys.full == 1 then
                full = keys.full[1]
            elseif #keys.full == 0 and db.realm then
                full = name .. "-" .. db.realm
            end
            if full then
                for _, blank in ipairs(keys.blank) do
                    store[full] = store[full] and merge(store[blank], store[full]) or store[blank]
                    store[blank] = nil
                end
            end
        end
    end
end

-- Avant les profils, cases cochées et or le plus haut étaient communs au compte : ils
-- reviennent au perso principal (celui qui a le plus de quêtes terminées).
function ns.MigratePerso(db)
    if db.etapes == nil and db.richest == nil then return end
    local main, best = nil, -1
    for key, char in pairs(db.chars) do
        if count(char.completed) > best then main, best = key, count(char.completed) end
    end
    if main then
        db.perso[main] = mergePerso(db.perso[main] or {}, { etapes = db.etapes or {}, richest = db.richest })
        db.main = db.main or main
    end
    db.etapes, db.richest = nil, nil
end

-- Initialise et migre ChillaxDB. La v1 rangeait un instantané par personnage à la racine.
function Store.Init()
    ChillaxDB = ChillaxDB or {}
    local db = ChillaxDB
    db.chars = db.chars or {}
    for key, value in pairs(db) do
        if type(value) == "table" and value.quests and value.completed then
            db.chars[key] = value
            db[key] = nil
        end
    end
    -- Fusionne les doublons de la v2 (royaume avec et sans espaces) : on garde le plus récent.
    for _, store in ipairs({ db.chars, db.journal or {} }) do
        local keys = {}
        for key in pairs(store) do table.insert(keys, key) end
        for _, key in ipairs(keys) do
            local value = store[key]
            local name, realm = key:match("^(.-)%-(.*)$")
            local clean = name and (name .. "-" .. realmKey(realm))
            if clean and clean ~= key then
                local other = store[clean]
                if not other or ((value.updatedAt or #value) > (other.updatedAt or #other)) then store[clean] = value end
                store[key] = nil
            end
        end
    end
    db.revealed = db.revealed or {}
    db.journal = db.journal or {}
    db.perso = db.perso or {}
    db.minimap = db.minimap or { angle = 200 }
    db.ui = db.ui or { tab = "route" }
    ns.MergeBlankRealms(db)
    ns.MigratePerso(db)
    ns.db = db
    return db
end

function Store.DB() return ns.db end

function Store.LastRealm() return ns.db and ns.db.realm end
function Store.SetLastRealm(realm) if ns.db then ns.db.realm = realm end end

function Store.Chars()
    if not ns.db then return {} end
    ns.db.chars = ns.db.chars or {}
    return ns.db.chars
end

function Store.Char(key)
    return ns.db and ns.db.chars and ns.db.chars[key] or nil
end

function Store.SetChar(key, data)
    if not ns.db then return end
    ns.db.chars = ns.db.chars or {}
    ns.db.chars[key] = data
end

function Store.AllPerso()
    if not ns.db then return {} end
    ns.db.perso = ns.db.perso or {}
    return ns.db.perso
end

-- Ce qui appartient à un perso et survit aux instantanés : cases cochées, or le plus haut, profil.
function Store.Perso(key)
    key = key or ns.CharacterKey()
    local perso = ns.db.perso[key]
    if not perso then
        perso = { etapes = {} }
        ns.db.perso[key] = perso
    end
    perso.etapes = perso.etapes or {}
    return perso
end
ns.Perso = Store.Perso

function Store.PeekPerso(key)
    key = key or ns.CharacterKey()
    return ns.db and ns.db.perso and ns.db.perso[key] or nil
end

function Store.Journal(key)
    if not ns.db then return {} end
    ns.db.journal = ns.db.journal or {}
    ns.db.journal[key] = ns.db.journal[key] or {}
    return ns.db.journal[key]
end

function Store.UI()
    if not ns.db then return {} end
    ns.db.ui = ns.db.ui or { tab = "route" }
    return ns.db.ui
end

function Store.Minimap()
    if not ns.db then return { angle = 200 } end
    ns.db.minimap = ns.db.minimap or { angle = 200 }
    return ns.db.minimap
end

function Store.Revealed()
    if not ns.db then return {} end
    ns.db.revealed = ns.db.revealed or {}
    return ns.db.revealed
end

function Store.Entrees()
    if not ns.db then return {} end
    ns.db.entrees = ns.db.entrees or {}
    return ns.db.entrees
end

-- Cols appris à pied : ChillaxDB.cols[carte] = { { x, y, aller, retour }, ... } (RoadGraph.Learn).
function Store.Cols()
    if not ns.db then return {} end
    ns.db.cols = ns.db.cols or {}
    return ns.db.cols
end

function Store.Passages()
    if not ns.db then return {} end
    ns.db.passages = ns.db.passages or {}
    return ns.db.passages
end

function Store.Chronos()
    if not ns.db then return {} end
    ns.db.chronos = ns.db.chronos or {}
    return ns.db.chronos
end

function Store.Livres()
    if not ns.db then return {} end
    ns.db.livres = ns.db.livres or {}
    return ns.db.livres
end

function Store.Nodes()
    if not ns.db then return {} end
    ns.db.gisements = ns.db.gisements or {}
    return ns.db.gisements
end

function Store.Errors()
    return ns.db and ns.db.errors or {}
end

function Store.LogError(label, message)
    if not ns.db then return end
    ns.db.errors = ns.db.errors or {}
    local list = ns.db.errors
    if #list >= 10 then table.remove(list, 1) end
    table.insert(list, { label = label, message = tostring(message), at = time() })
end

function Store.MainKey() return ns.db and ns.db.main end
function Store.SyncName() return ns.sync and ns.sync.name end

function Store.IsQuiet()
    local ui = ns.db and ns.db.ui
    return (ui and ui.reminders == false) or (ns.db and ns.db.quiet == true) or false
end

function Store.SetQuiet(quiet)
    if not ns.db then return end
    ns.db.ui = ns.db.ui or { tab = "route" }
    ns.db.ui.reminders = not (quiet and true or false)
    ns.db.quiet = nil
end

ns.On("ADDON_LOADED", function(name)
    if name == ADDON then
        Store.Init()
    end
end)
