-- Chillax : macro de ciblage (#11) des monstres/PNJ de l'étape en cours.
-- 100 % autorisé par WoW Forever (macro créée/éditée hors combat, syntaxe `/tm !8` non basculante).

local _, ns = ...

local MACRO_NAME = "ChillaxCible"
local MACRO_ICON = "Ability_Hunter_SniperShot"

function ns.BuildTargetMacroBody(names, markerIndex)
    local lines = { "/cleartarget" }
    local added = 0
    for _, name in ipairs(names or {}) do
        if type(name) == "string" and name ~= "" and added < 4 then
            table.insert(lines, "/targetexact " .. name)
            added = added + 1
        end
    end
    if added == 0 then return nil end
    if markerIndex then
        -- Sur Forever, le préfixe `!` évite de retirer un marqueur déjà posé.
        table.insert(lines, "/tm !" .. tostring(markerIndex))
    end
    return table.concat(lines, "\n")
end

function ns.UpdateTargetMacro(names, markerIndex)
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if type(GetMacroInfo) ~= "function" then return false, "api" end
    local body = ns.BuildTargetMacroBody(names, markerIndex or 8)
    if not body then return false, "empty" end
    if #body > 255 then body = body:sub(1, 255) end
    local existing = GetMacroInfo(MACRO_NAME)
    if existing then
        if type(EditMacro) == "function" then
            EditMacro(MACRO_NAME, MACRO_NAME, MACRO_ICON, body)
            return true, "updated", body
        end
        return false, "api"
    end
    if type(CreateMacro) == "function" then
        CreateMacro(MACRO_NAME, MACRO_ICON, body, true)
        return true, "created", body
    end
    return false, "api"
end

function ns.DeleteTargetMacro()
    if InCombatLockdown and InCombatLockdown() then return false, "combat" end
    if type(GetMacroInfo) == "function" and type(DeleteMacro) == "function" and GetMacroInfo(MACRO_NAME) then
        DeleteMacro(MACRO_NAME)
        return true
    end
    return false
end

-- Récupère le ou les noms cibles pertinents depuis le hub / la cible active du guide.
function ns.CurrentGuideTargetNames()
    local names, seen = {}, {}
    local function add(name)
        if type(name) == "string" and name ~= "" and not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end
    local hub = ns.GuideTarget and ns.Safe("cible", function()
        local _, step = ns.GuideTarget()
        return step
    end)
    if hub and hub.ou then
        for _, place in ipairs(hub.ou) do
            add(place.nom)
            if #names >= 4 then break end
        end
    end
    if #names == 0 and type(UnitName) == "function" then
        local ok, name = pcall(UnitName, "target")
        if ok and name and not (ns.IsSecret and ns.IsSecret(name)) then add(name) end
    end
    return names
end
