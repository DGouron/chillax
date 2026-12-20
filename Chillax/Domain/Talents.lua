-- Chillax : talents Forever. Lit l'arbre réel du client (C_Traits), suit un plan de build par étapes
-- et en déduit le point à dépenser maintenant, la vision au niveau 60 et le pourquoi de chaque choix.
--
-- Forever 1.60 n'expose pas les onglets Classic : l'API héritée répond « un onglet au nom de la classe,
-- 0 point ». Les talents vivent dans UN arbre C_Traits par classe ; les trois arbres classiques y sont
-- trois bandes de colonnes (posX), de gauche à droite dans l'ordre des onglets.

local _, ns = ...

-- Les trois arbres de chaque classe, de gauche à droite (clés de spé de SpecWeights).
ns.TALENT_BANDS = {
    WARRIOR = { "arms", "fury", "protection" },
    PALADIN = { "holy", "protection", "retribution" },
    HUNTER = { "beastmastery", "marksmanship", "survival" },
    ROGUE = { "assassination", "combat", "subtlety" },
    PRIEST = { "discipline", "holy", "shadow" },
    SHAMAN = { "elemental", "enhancement", "restoration" },
    MAGE = { "arcane", "fire", "frost" },
    WARLOCK = { "affliction", "demonology", "destruction" },
    DRUID = { "balance", "feral", "restoration" },
}

-- Conseils des anciens ordres « niveau → nom » (plan.json), gardés pour les classes sans build vérifié.
local TALENT_META = {
    ["Connexion spirituelle"] = { tree = "Ombre", why = "+100 % Esprit après chaque kill : zéro pause mana." },
    ["Spécialisation Baguette"] = { tree = "Discipline", why = "+5 % dégâts baguette / rang : kill rapide sans mana." },
    ["Focalisation noire"] = { tree = "Ombre", why = "+2 % toucher Ombre / rang : moins de résistances (Douleur, Cri, Attaque)." },
    ["Mot de l'ombre : Douleur amélioré"] = { tree = "Ombre", why = "+3 s de DoT / rang : rentabilise pendant que tu finis à la baguette." },
    ["Attaque mentale améliorée"] = { tree = "Ombre", why = "-0,5 s CD / rang : meilleur burst pour finir vite." },
    ["Fouet mental"] = { tree = "Ombre", why = "Canalisation Ombre efficace + ralentit la cible (survie)." },
    ["Allonge de l'Ombre"] = { tree = "Ombre", why = "+10 % portée Ombre / rang : pull plus sûr." },
    ["Tissage de l'Ombre"] = { tree = "Ombre", why = "Cumule jusqu'à +15 % dégâts Ombre sur la cible." },
    ["Silence"] = { tree = "Ombre", why = "Coupe les incantations ennemies (gros gain survie)." },
    ["Étreinte vampirique"] = { tree = "Ombre", why = "Te soigne sur tes dégâts Ombre : enchaîne sans boire." },
    ["Ténèbres"] = { tree = "Ombre", why = "+2 % dégâts d'Ombre / rang." },
    ["Forme d'Ombre"] = { tree = "Ombre", why = "+15 % dégâts Ombre et -15 % dégâts physiques subis." },
    ["Mot de pouvoir : Bouclier amélioré"] = { tree = "Discipline", why = "Bouclier plus épais : meilleure survie en pull." },
    ["Mot de pouvoir : Robuste amélioré"] = { tree = "Discipline", why = "Plus d'Endurance pour toi et ton groupe." },
    ["Agilité mentale"] = { tree = "Discipline", why = "Réduit le coût mana de tes instantanés (Douleur, Bouclier)." },
    ["Méditation"] = { tree = "Discipline", why = "Régénération mana maintenue même en combat." },
    ["Focalisation améliorée"] = { tree = "Discipline", why = "Un sort gratuit toutes les 3 min." },
    ["Force mentale"] = { tree = "Discipline", why = "+2 % mana maximum / rang." },
    ["Redoute"] = { tree = "Protection", why = "Chances de bloquer accrues après un crit subi." },
    ["Précision"] = { tree = "Protection", why = "+1 % toucher / rang : moins de ratés." },
    ["Devoir sacré"] = { tree = "Protection", why = "+3 % Endurance / rang + CD Bouclier réduit." },
    ["Spécialisation Bouclier"] = { tree = "Protection", why = "Meilleure valeur de blocage : survie au corps à corps." },
    ["Déviation"] = { tree = "Armes", why = "+1 % parade / rang." },
    ["Pourfendre amélioré"] = { tree = "Armes", why = "Augmente les dégâts de Pourfendre." },
    ["Trait de givre amélioré"] = { tree = "Givre", why = "Incantation plus rapide : plus de DPS et contrôle." },
    ["Morsure de givre"] = { tree = "Givre", why = "Chance de geler la cible sur place (survie)." },
    ["Éclats de glace"] = { tree = "Givre", why = "Critiques Givre beaucoup plus forts." },
}

function ns.TalentMeta(name)
    if not name then return nil end
    return TALENT_META[name]
end

function ns.TalentBandLabel(class, band)
    local spec = class and ns.TALENT_BANDS[class] and ns.TALENT_BANDS[class][band]
    return spec and ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[spec] or (band and ("Arbre " .. band)) or nil
end

-- Lecture prudente : Forever peut renvoyer des « valeurs secrètes » qu'on ne peut ni comparer ni afficher.
local function readable(value)
    return value ~= nil and not (issecretvalue and issecretvalue(value))
end
local function num(value)
    if readable(value) and type(value) == "number" then return value end
    return nil
end
local function isFalse(value)
    return readable(value) and value == false
end
local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    return nil
end

-- Noms comparables d'une langue à l'autre de la saisie : minuscules, sans accents ni ponctuation.
local ACCENTS = {
    ["à"] = "a", ["â"] = "a", ["ä"] = "a", ["À"] = "a", ["Â"] = "a",
    ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e", ["É"] = "e", ["È"] = "e", ["Ê"] = "e",
    ["î"] = "i", ["ï"] = "i", ["Î"] = "i", ["ô"] = "o", ["ö"] = "o", ["Ô"] = "o",
    ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["Ç"] = "c", ["œ"] = "oe", ["’"] = "",
}
function ns.TalentNameKey(name)
    if type(name) ~= "string" then return nil end
    local key = name:lower()
    for accent, plain in pairs(ACCENTS) do key = key:gsub(accent, plain) end
    return (key:gsub("[%s%p]", ""))
end

-- Arbre réel ---------------------------------------------------------------------------

-- Forever : config de combat du groupe de spé actif ; ailleurs, la config active.
function ns.TalentConfigID()
    local spec = C_SpecializationInfo
    if spec and spec.GetCombatConfigIDForSpecGroup then
        local group = num(call(spec.GetActiveSpecGroup)) or 1
        local id = num(call(spec.GetCombatConfigIDForSpecGroup, group))
        if id then return id end
    end
    if C_ClassTalents and C_ClassTalents.GetActiveConfigID then
        return num(call(C_ClassTalents.GetActiveConfigID))
    end
    return nil
end

local function spellNameIcon(spellID)
    if not spellID then return nil end
    if C_Spell and C_Spell.GetSpellInfo then
        local info = call(C_Spell.GetSpellInfo, spellID)
        if type(info) == "table" and readable(info.name) and type(info.name) == "string" then
            return info.name, info.iconID or info.originalIconID
        end
    end
    if GetSpellInfo then
        local name, _, icon = call(GetSpellInfo, spellID)
        if readable(name) and type(name) == "string" then return name, icon end
    end
    return nil
end

-- Le client range les points d'un nœud dans plusieurs champs ; un talent à moitié rempli
-- n'apparaissait pas dans tous (constaté par ForeverAuras) : on garde le plus haut.
local function nodeRank(node)
    local rank = 0
    for _, field in ipairs({ "ranksPurchased", "currentRank", "activeRank" }) do
        local value = num(node[field])
        if value and value > rank then rank = value end
    end
    if type(node.activeEntry) == "table" then
        local value = num(node.activeEntry.rank)
        if value and value > rank then rank = value end
    end
    return rank
end

local function readNode(configID, nodeID)
    local node = call(C_Traits.GetNodeInfo, configID, nodeID)
    if type(node) ~= "table" or not num(node.ID) or node.ID == 0 then return nil end
    if not (num(node.posX) and num(node.posY)) or isFalse(node.isVisible) then return nil end
    local entryID = type(node.activeEntry) == "table" and num(node.activeEntry.entryID)
        or (type(node.entryIDs) == "table" and num(node.entryIDs[1]))
    local entry = entryID and C_Traits.GetEntryInfo and call(C_Traits.GetEntryInfo, configID, entryID)
    local definitionID = type(entry) == "table" and num(entry.definitionID)
    local definition = definitionID and C_Traits.GetDefinitionInfo and call(C_Traits.GetDefinitionInfo, definitionID)
    local spellID = type(definition) == "table" and (num(definition.spellID) or num(definition.overriddenSpellID)) or nil
    local name, icon = spellNameIcon(spellID)
    if type(definition) == "table" and readable(definition.overrideName) and type(definition.overrideName) == "string"
        and definition.overrideName ~= "" then
        name = definition.overrideName
    end
    if not (spellID or name) then return nil end
    local item = {
        id = nodeID, spell = spellID, name = name or ("Talent " .. nodeID), icon = icon,
        x = node.posX, y = node.posY, rank = nodeRank(node), max = num(node.maxRanks) or 1,
        locked = isFalse(node.isAvailable) or isFalse(node.meetsEdgeRequirements),
        next = {}, req = {},
    }
    for _, edge in ipairs(type(node.visibleEdges) == "table" and node.visibleEdges or {}) do
        local target = type(edge) == "table" and num(edge.targetNode)
        if target then table.insert(item.next, target) end
    end
    return item
end

-- Positions → bandes (arbres), colonnes et rangées. Un écart de plus de deux pas entre deux
-- colonnes ouvre l'arbre suivant (même règle que ForeverAuras).
local function minGap(values)
    local step
    for i = 2, #values do
        local gap = values[i] - values[i - 1]
        if gap > 0 and (not step or gap < step) then step = gap end
    end
    return step or 1
end

local function layoutTree(tree)
    local xs, ys, seenX, seenY = {}, {}, {}, {}
    for _, node in ipairs(tree.nodes) do
        if not seenX[node.x] then seenX[node.x] = true; table.insert(xs, node.x) end
        if not seenY[node.y] then seenY[node.y] = true; table.insert(ys, node.y) end
    end
    table.sort(xs)
    table.sort(ys)
    local stepX, stepY = minGap(xs), minGap(ys)
    local bands, bandOfX = { { minX = xs[1], maxX = xs[1] } }, { [xs[1]] = 1 }
    for i = 2, #xs do
        if xs[i] - xs[i - 1] > stepX * 2 then table.insert(bands, { minX = xs[i], maxX = xs[i] }) end
        bands[#bands].maxX = xs[i]
        bandOfX[xs[i]] = #bands
    end
    tree.rows = 1
    for index, band in ipairs(bands) do
        band.index = index
        band.cols = math.floor((band.maxX - band.minX) / stepX + 0.5) + 1
        band.spent = 0
        band.nodes = {}
    end
    for _, node in ipairs(tree.nodes) do
        local band = bands[bandOfX[node.x]]
        node.band = band.index
        node.col = math.floor((node.x - band.minX) / stepX + 0.5) + 1
        node.row = math.floor((node.y - ys[1]) / stepY + 0.5) + 1
        if node.row > tree.rows then tree.rows = node.row end
        band.spent = band.spent + node.rank
        table.insert(band.nodes, node)
    end
    for _, band in ipairs(bands) do
        table.sort(band.nodes, function(a, b)
            if a.row ~= b.row then return a.row < b.row end
            return a.col < b.col
        end)
    end
    tree.bands = bands
end

local function readTree()
    if not (C_Traits and C_Traits.GetConfigInfo and C_Traits.GetTreeNodes and C_Traits.GetNodeInfo) then
        return nil, "pas d'API C_Traits"
    end
    local configID = ns.TalentConfigID()
    if not configID then return nil, "aucune config de talents" end
    local info = call(C_Traits.GetConfigInfo, configID)
    local treeID = type(info) == "table" and type(info.treeIDs) == "table" and num(info.treeIDs[1]) or nil
    if not treeID then return nil, "aucun arbre dans la config " .. configID end
    local nodeIDs = call(C_Traits.GetTreeNodes, treeID)
    if type(nodeIDs) ~= "table" or #nodeIDs == 0 then return nil, "arbre " .. treeID .. " vide" end
    local tree = { configID = configID, treeID = treeID, nodes = {}, byID = {}, bySpell = {}, byName = {}, spent = 0 }
    for _, nodeID in ipairs(nodeIDs) do
        local node = readNode(configID, nodeID)
        if node then
            table.insert(tree.nodes, node)
            tree.byID[nodeID] = node
            if node.spell then tree.bySpell[node.spell] = node end
            local key = ns.TalentNameKey(node.name)
            if key then tree.byName[key] = node end
            tree.spent = tree.spent + node.rank
        end
    end
    if #tree.nodes == 0 then return nil, "aucun talent lisible (" .. #nodeIDs .. " nœuds)" end
    for _, node in ipairs(tree.nodes) do
        for _, target in ipairs(node.next) do
            local child = tree.byID[target]
            if child then table.insert(child.req, node.id) end
        end
    end
    layoutTree(tree)
    if C_Traits.GetTreeCurrencyInfo then
        local list = call(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
        for _, currency in ipairs(type(list) == "table" and list or {}) do
            local quantity = type(currency) == "table" and num(currency.quantity)
            if quantity then tree.available = (tree.available or 0) + quantity end
        end
    end
    return tree
end

-- Instantané de l'arbre (structure par classe) et des rangs (par perso) : sert à écrire des builds
-- avec les vrais noms du client et à montrer les talents d'un perso déconnecté.
local function snapshot(tree)
    local db = ns.Store and ns.Store.DB and ns.Store.DB()
    local class = UnitClass and select(2, UnitClass("player"))
    if not (db and class) then return end
    local now = time and time() or 0
    local nodes, ranks = {}, {}
    for _, node in ipairs(tree.nodes) do
        local req = {}
        for _, parent in ipairs(node.req) do
            local from = tree.byID[parent]
            if from then table.insert(req, from.spell or from.name) end
        end
        table.insert(nodes, { spell = node.spell, name = node.name, icon = node.icon, max = node.max,
            band = node.band, row = node.row, col = node.col, req = #req > 0 and req or nil })
        if node.rank > 0 then ranks[node.spell or node.name] = node.rank end
    end
    db.talentTrees = db.talentTrees or {}
    db.talentTrees[class] = { at = now, locale = GetLocale and GetLocale() or nil, nodes = nodes }
    local spent = {}
    for index, band in ipairs(tree.bands) do spent[index] = band.spent end
    local perso = ns.Store.Perso and ns.CharacterKey and ns.Store.Perso(ns.CharacterKey())
    if perso then perso.talents = { at = now, spent = spent, ranks = ranks } end
end

local treeCache, treeDirty, treeReadAt, treeError = nil, true, 0, nil
local TREE_TTL = 10

function ns.TalentTreeInvalidate()
    treeDirty = true
end

-- Arbre du perso connecté, relu après un événement de talent ou au bout de TREE_TTL secondes.
function ns.TalentTree()
    local now = GetTime and GetTime() or 0
    if treeDirty or now - treeReadAt > TREE_TTL then
        local tree, reason = readTree()
        treeCache, treeError, treeDirty, treeReadAt = tree, reason, false, now
        if tree then ns.Safe("instantané talents", function() snapshot(tree) end) end
    end
    return treeCache, treeError
end

-- Points libres -------------------------------------------------------------------------

local function legacyUnspent()
    if UnitCharacterPoints then
        local ok, pts = pcall(UnitCharacterPoints, "player")
        if ok and num(pts) and pts >= 0 then return pts end
    end
    if GetUnspentTalentPoints then
        local ok, pts = pcall(GetUnspentTalentPoints)
        if ok and num(pts) and pts >= 0 then return pts end
    end
    return 0
end

-- Monnaie de l'arbre si lisible, sinon un point par niveau dès 10 moins les rangs déjà pris ;
-- API héritée seulement quand l'arbre est illisible.
function ns.UnspentTalentPoints(levelOverride)
    local tree = ns.TalentTree()
    if tree then
        if tree.available then return tree.available end
        local level = levelOverride or (UnitLevel and UnitLevel("player")) or 1
        return math.max(0, (level - 9) - tree.spent)
    end
    return legacyUnspent()
end

-- Plan de build -------------------------------------------------------------------------

function ns.TalentOrderFor(class, spec)
    local plan = ns.plan or {}
    if type(plan.talentOrders) == "table" and class and plan.talentOrders[class] then
        local bySpec = plan.talentOrders[class]
        if spec and bySpec[spec] then return bySpec[spec] end
        if bySpec.default then return bySpec.default end
    end
    if class and plan.talentClasse == class and type(plan.talentOrder) == "table" then
        return plan.talentOrder
    end
    return nil
end

-- Ancien format « niveau → nom » : les niveaux consécutifs d'un même talent forment une étape.
local function legacySteps(order)
    local steps, ranks, lastName = {}, {}, nil
    for level = 10, 60 do
        local name = order[tostring(level)]
        if name then
            ranks[name] = (ranks[name] or 0) + 1
            local last = steps[#steps]
            if name == lastName and last then
                last.rank, last.points, last.level = ranks[name], last.points + 1, level
            else
                local meta = TALENT_META[name]
                table.insert(steps, { name = name, rank = ranks[name], points = 1, from = level, level = level,
                    why = meta and meta.why, treeLabel = meta and meta.tree })
            end
        end
        lastName = name
    end
    return steps
end

-- Build vérifié (Domain/TalentBuilds.lua) : étapes « talent jusqu'au rang N », dans l'ordre d'achat.
local function buildSteps(entries)
    local steps, reached, spent = {}, {}, 0
    for _, entry in ipairs(entries) do
        local key = entry.spell or (entry.spells and entry.spells[1]) or entry.nom
        local points = (entry.rang or 1) - (reached[key] or 0)
        if points > 0 then
            reached[key] = entry.rang or 1
            table.insert(steps, { spell = entry.spell, spells = entry.spells, name = entry.nom, rank = entry.rang or 1,
                points = points, from = 10 + spent, level = 9 + spent + points, why = entry.pourquoi, key = entry.cle })
            spent = spent + points
        end
    end
    return steps
end

function ns.TalentBuild(class, spec)
    local byClass = class and ns.TALENT_BUILDS and ns.TALENT_BUILDS[class]
    local build = byClass and spec and byClass[spec]
    if build then
        return { source = "build", spec = spec, title = build.titre, summary = build.resume, sources = build.sources,
            steps = buildSteps(build.etapes or {}) }
    end
    -- Une classe qui a des builds vérifiés n'utilise plus les anciens ordres (écrits pour Classic).
    if byClass then return nil end
    local order = ns.TalentOrderFor(class, spec)
    if order then
        return { source = "ordre", spec = spec, title = "Ordre du plan (non vérifié sur Forever)", steps = legacySteps(order) }
    end
    return nil
end

function ns.TalentBuildSpecs(class)
    local list = {}
    for _, spec in ipairs(class and ns.TALENT_BANDS[class] or {}) do
        if ns.TalentBuild(class, spec) then table.insert(list, spec) end
    end
    return list
end

local function matchNode(tree, step)
    if not tree then return nil end
    if step.spell and tree.bySpell[step.spell] then return tree.bySpell[step.spell] end
    for _, spellID in ipairs(step.spells or {}) do
        if tree.bySpell[spellID] then return tree.bySpell[spellID] end
    end
    local key = ns.TalentNameKey(step.name)
    return key and tree.byName[key] or nil
end

local function isMe(who)
    return who.current or (ns.CharacterKey and who.key == ns.CharacterKey())
end

-- État du plan pour un perso : chaque étape faite / à faire / bloquée / absente de l'arbre réel,
-- le prochain point, la répartition finale par arbre et les points mis hors plan.
-- Sans arbre lisible, le prochain point se déduit du rang dans l'ordre (ancien comportement).
function ns.TalentPlan(who, levelOverride)
    who = who or (ns.Me and ns.Me()) or {}
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local spec = ns.GearSpec and ns.GearSpec(who) or nil
    local level = levelOverride or who.level or (UnitLevel and UnitLevel("player")) or 1
    local tree = isMe(who) and ns.TalentTree() or nil
    local plan = {
        class = class, spec = spec, level = level, tree = tree,
        specLabel = (spec and ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[spec]) or spec or "",
        build = ns.TalentBuild(class, spec), steps = {}, final = {}, bandFinal = {}, offPlan = {}, missing = 0,
    }
    if not plan.build then return plan end
    for index, step in ipairs(plan.build.steps) do
        local node = matchNode(tree, step)
        local item = { index = index, step = step, node = node, name = node and node.name or step.name,
            icon = node and node.icon, band = node and node.band }
        if tree then
            if not node then
                item.state = "absent"
                plan.missing = plan.missing + 1
            elseif node.rank >= step.rank then
                item.state = "fait"
            else
                item.state = node.locked and "bloque" or "afaire"
            end
            if node then plan.final[node.id] = math.max(plan.final[node.id] or 0, step.rank) end
        end
        item.treeLabel = item.band and ns.TalentBandLabel(class, item.band) or step.treeLabel
        table.insert(plan.steps, item)
    end
    if tree then
        for _, wanted in ipairs({ "afaire", "bloque" }) do
            for _, item in ipairs(plan.steps) do
                if not plan.next and item.state == wanted then plan.next = item end
            end
        end
        for nodeID, rank in pairs(plan.final) do
            local band = tree.byID[nodeID].band
            plan.bandFinal[band] = (plan.bandFinal[band] or 0) + rank
        end
        for _, node in ipairs(tree.nodes) do
            local extra = node.rank - (plan.final[node.id] or 0)
            if extra > 0 then table.insert(plan.offPlan, { node = node, extra = extra }) end
        end
    else
        local unspent = isMe(who) and legacyUnspent() or 0
        local spent, before = math.max(0, (level - 9) - unspent), 0
        for _, item in ipairs(plan.steps) do
            if before + item.step.points > spent then
                item.state = "afaire"
                if not plan.next then
                    plan.next = item
                    item.nextRank = item.step.rank - item.step.points + (spent - before) + 1
                end
            else
                item.state = "fait"
            end
            before = before + item.step.points
        end
    end
    return plan
end

-- Le talent exact à dépenser MAINTENANT tant que le joueur a au moins 1 point libre.
function ns.PendingTalent(who, levelOverride)
    who = who or (ns.Me and ns.Me()) or {}
    local level = levelOverride or (UnitLevel and UnitLevel("player")) or who.level or 1
    if level < 10 then return nil end
    local unspent = ns.UnspentTalentPoints(level)
    if unspent <= 0 then return nil end
    local plan = ns.TalentPlan(who, level)
    local info = {
        count = unspent, playerLevel = level, spec = plan.spec, specLabel = plan.specLabel, class = plan.class,
        hasTree = plan.tree ~= nil, missing = plan.missing, source = plan.build and plan.build.source,
    }
    local item = plan.next
    if item then
        info.name, info.icon, info.tree = item.name, item.icon, item.treeLabel
        info.level, info.why, info.target = item.step.level, item.step.why, item.step.rank
        info.locked = item.state == "bloque"
        if item.node then
            info.rank, info.maxRank, info.spell = item.node.rank + 1, item.node.max, item.node.spell
        else
            local maxRank = 0
            for _, other in ipairs(plan.steps) do
                if other.step.name == item.step.name then maxRank = math.max(maxRank, other.step.rank) end
            end
            info.rank, info.maxRank = item.nextRank or item.step.rank, maxRank
        end
    end
    return info
end

-- Prochain talent du plan et le niveau où il tombe (onglet Route, /chill talent).
function ns.NextTalentFor(who)
    who = who or (ns.Me and ns.Me()) or {}
    local plan = ns.TalentPlan(who)
    local item = plan.next
    if not item then return nil end
    local level = who.level or (UnitLevel and UnitLevel("player")) or 1
    local at = math.max(level + 1, item.step.from or (level + 1))
    if plan.tree and ns.UnspentTalentPoints(level) > 0 then at = level end
    return at, item.name
end

-- /chill talent debug : ce que le client répond, pour diagnostiquer un arbre illisible.
function ns.TalentPointsDebug()
    local lines = {}
    local function add(label, value) table.insert(lines, label .. " = " .. tostring(value)) end
    ns.TalentTreeInvalidate()
    local tree, reason = ns.TalentTree()
    add("config", ns.TalentConfigID())
    if tree then
        local bands = {}
        for _, band in ipairs(tree.bands) do table.insert(bands, #band.nodes .. " talents/" .. band.spent .. " pts") end
        add("arbre", tree.treeID .. " · " .. #tree.nodes .. " talents · " .. #tree.bands .. " arbres (" .. table.concat(bands, ", ") .. ")")
        add("points dépensés", tree.spent)
        add("monnaie libre", tree.available)
    else
        add("arbre illisible", reason)
        add("API héritée", legacyUnspent())
    end
    local plan = ns.TalentPlan()
    add("build", plan.build and (plan.build.source .. " · " .. tostring(plan.spec) .. " · " .. #plan.steps .. " étapes") or "aucun")
    if plan.missing > 0 then
        local names = {}
        for _, item in ipairs(plan.steps) do
            if item.state == "absent" then table.insert(names, item.step.name or tostring(item.step.spell)) end
        end
        add("absents de l'arbre", table.concat(names, ", "))
    end
    add("points libres retenus", ns.UnspentTalentPoints())
    return lines
end

-- Un talent bouge : relire l'arbre, puis prévenir le bandeau et l'onglet (une fois par rafale).
local pending = false
local function talentsChanged()
    ns.TalentTreeInvalidate()
    if pending or not (C_Timer and C_Timer.After) then return end
    pending = true
    C_Timer.After(0.3, function()
        pending = false
        if ns.Fire then ns.Fire("TALENTS_CHANGED") end
    end)
end
for _, event in ipairs({ "TRAIT_CONFIG_UPDATED", "TRAIT_NODE_CHANGED", "TRAIT_TREE_CURRENCY_INFO_UPDATED",
    "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_LEVEL_UP",
    "PLAYER_ENTERING_WORLD" }) do
    ns.On(event, talentsChanged)
end
