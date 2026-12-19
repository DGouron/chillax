-- Chillax : traductions anglaises (langue de repli universelle).

local _, ns = ...

local EN = {
    -- Onglets
    tab_route = "Route",
    tab_metiers = "Professions",
    tab_sac = "Bags",
    tab_decouvertes = "Discoveries",
    tab_livres = "Books",
    tab_quetes = "Quests",
    tab_stats = "Pace",
    tab_persos = "Chars",

    -- Libellés généraux
    addon_subtitle = "A quiet WoW Forever leveling roadmap",
    panel_close = "Close",
    section_steps = "Steps",
    section_gear = "Recommended gear",
    gear_spec_label = "Spec: %s",
    gear_best_badge = "Best for %s",
    gear_set_ok = "Gear spec set to \"%s\" for this character.",
    gear_set_usage = "Current gear spec: \"%s\". Usage: /chill spe <name>.",

    -- Sacs & métiers
    bags_group_caisse = "Crates",
    bags_group_garder = "Keep for professions",
    bags_group_desenchanter = "Disenchant",
    bags_group_hv = "Auction House",
    bags_group_marchand = "Vendor",

    -- Route
    route_fast_title = "How to get there",
    route_optional = "optional",
    route_auto_done = "completed via quests",
    route_in_log = "in your quest log",
    route_passed_fast = "Skipped via Ultra fast: you leveled past these steps on the fast route. They remain available if you want to explore them.",
    route_left_behind = "Left behind: you already completed later steps on the route. These remain available if you want to revisit them.",
    route_overleveled = "Outleveled by %s: these quests barely grant XP anymore, so the route moves on.",
    route_level_singular = "level",
    route_level_plural = "levels",

    -- Livres
    livres_library_eyebrow = "Stormwind Library",
    livres_turnin_hint = "In your bag: turn in to %s (%s).",
    livres_missing_hbd = "Requires Questie or TomTom (HereBeDragons) for minimap pins.",
}

ns.Locales = ns.Locales or {}
ns.Locales.enUS = EN

local function resolveLocale()
    if type(GetLocale) == "function" then
        local ok, loc = pcall(GetLocale)
        if ok and type(loc) == "string" and loc ~= "" then return loc end
    end
    return "frFR"
end

function ns.SetLocale(loc)
    local dict = (ns.Locales and ns.Locales[loc]) or EN
    local mt = {
        __index = function(_, key)
            return rawget(EN, key) or key
        end,
    }
    ns.locale = loc
    ns.L = setmetatable(dict, mt)
    return ns.L
end

function ns.T(key, ...)
    local tpl = (ns.L and ns.L[key]) or rawget(EN, key) or key
    if select("#", ...) > 0 then
        local ok, formatted = pcall(string.format, tpl, ...)
        return ok and formatted or tpl
    end
    return tpl
end

-- Initialise immédiatement sur la langue du client (repli enUS).
ns.SetLocale(resolveLocale())
