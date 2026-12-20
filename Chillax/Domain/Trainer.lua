-- Chillax : rappels de formateur (#3) et détection des sorts/rangs manqués (Forever).
-- Utilise ns.TRAINER_SPELLS (Domain/TrainerData.lua) et l'API C_SpellBook / IsSpellKnown.

local _, ns = ...

local function spellKnown(spellId)
    if C_SpellBook and C_SpellBook.IsSpellKnown then
        local ok, known = pcall(C_SpellBook.IsSpellKnown, spellId)
        if ok and known then return true end
    end
    if type(IsSpellKnown) == "function" then
        local ok, known = pcall(IsSpellKnown, spellId)
        if ok and known then return true end
    end
    if type(IsPlayerSpell) == "function" then
        local ok, known = pcall(IsPlayerSpell, spellId)
        if ok and known then return true end
    end
    return false
end

local function spellName(spellId)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, spellId)
        if ok and type(info) == "table" and info.name then return info.name end
    end
    if type(GetSpellInfo) == "function" then
        local ok, name = pcall(GetSpellInfo, spellId)
        if ok and type(name) == "string" then return name end
    end
    return "Sort " .. tostring(spellId)
end

local function playerRace()
    if type(UnitRace) == "function" then
        local ok, _, race = pcall(UnitRace, "player")
        if ok and type(race) == "string" then return race end
    end
    return nil
end

-- Renvoie la liste triée des sorts/rangs attendus jusqu'à `maxLevel` et non encore appris.
-- Inclut les sorts de classe (et, si `includeRace`, les sorts raciaux Cuisine/Secourisme/Monte).
function ns.TrainerSpellsDue(who, maxLevel, includeRace)
    who = who or (ns.Me and ns.Me()) or {}
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local level = maxLevel or who.level or (UnitLevel and UnitLevel("player")) or 1
    local missing = {}
    local seen = {}
    local function collect(tbl, isRace)
        if type(tbl) ~= "table" then return end
        local levels = {}
        for lvl in pairs(tbl) do
            if type(lvl) == "number" and lvl <= level then
                table.insert(levels, lvl)
            end
        end
        table.sort(levels)
        for _, lvl in ipairs(levels) do
            for _, spellId in ipairs(tbl[lvl] or {}) do
                if not seen[spellId] and not spellKnown(spellId) then
                    seen[spellId] = true
                    table.insert(missing, {
                        id = spellId,
                        level = lvl,
                        name = spellName(spellId),
                        race = isRace and true or false,
                    })
                end
            end
        end
    end
    local data = ns.TRAINER_SPELLS or {}
    if class and data[class] then collect(data[class], false) end
    if includeRace then
        local race = who.race or playerRace()
        if race and data[race] then collect(data[race], true) end
    end
    return missing
end

-- Prochain niveau où la classe débloque de nouveaux sorts, ou nil au-delà.
function ns.NextTrainerLevel(who)
    who = who or (ns.Me and ns.Me()) or {}
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local level = who.level or (UnitLevel and UnitLevel("player")) or 1
    local tbl = class and ns.TRAINER_SPELLS and ns.TRAINER_SPELLS[class]
    if not tbl then return nil, 0 end
    local nextLvl
    for lvl in pairs(tbl) do
        if type(lvl) == "number" and lvl > level and (not nextLvl or lvl < nextLvl) then
            nextLvl = lvl
        end
    end
    if not nextLvl then return nil, 0 end
    return nextLvl, #(tbl[nextLvl] or {})
end

-- Résumé court pour le niveau qui vient d'être atteint.
function ns.TrainerLevelAlert(newLevel, who)
    who = who or (ns.Me and ns.Me()) or {}
    local class = who.class or (UnitClass and select(2, UnitClass("player")))
    local tbl = class and ns.TRAINER_SPELLS and ns.TRAINER_SPELLS[class]
    local list = tbl and newLevel and tbl[newLevel]
    if not list or #list == 0 then return nil end
    local names = {}
    for _, id in ipairs(list) do
        if not spellKnown(id) then
            table.insert(names, spellName(id))
        end
    end
    if #names == 0 then return nil end
    local preview = table.concat(names, ", ", 1, math.min(3, #names))
    if #names > 3 then preview = preview .. "…" end
    return string.format("formateur de classe (niv. %d) : %d sort(s) à apprendre (%s).", newLevel, #names, preview)
end

ns.On("PLAYER_LEVEL_UP", function(newLevel)
    local ui = ns.Store and ns.Store.UI and ns.Store.UI()
    local quiet = ns.Store and ns.Store.IsQuiet and ns.Store.IsQuiet() or false
    if (ui and ui.reminders == false) or quiet then return end
    local msg = ns.TrainerLevelAlert(newLevel)
    if msg then print("|cffe2b657Chillax|r : " .. msg) end
end)
