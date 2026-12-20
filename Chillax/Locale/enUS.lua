-- Chillax : traductions anglaises (langue de repli universelle).

local _, ns = ...

local EN = {
    -- Onglets
    tab_route = "Route",
    tab_metiers = "Professions",
    tab_sac = "Bags",
    tab_endgame = "Endgame",
    tab_decouvertes = "Discoveries",
    tab_livres = "Books",
    tab_talents = "Talents",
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

    -- Classes
    class_PALADIN = "Paladin",
    class_PRIEST = "Priest",
    class_WARRIOR = "Warrior",
    class_MAGE = "Mage",
    class_ROGUE = "Rogue",
    class_HUNTER = "Hunter",
    class_WARLOCK = "Warlock",
    class_DRUID = "Druid",
    class_SHAMAN = "Shaman",

    -- Sacs & métiers
    bags_group_caisse = "Crates",
    bags_group_garder = "Keep for professions",
    bags_group_desenchanter = "Disenchant",
    bags_group_hv = "Auction House",
    bags_group_marchand = "Vendor",
    bags_read_error = "Unable to read your bags: type /chill debug.",
    bags_slots_eyebrow = "Your bags  ·  %d / %d slots",
    bags_to_sell = "%s to sell",
    bags_where_sell = "Where to sell",
    bags_crates_section = "Crates to deliver",
    bags_ah_section = "Auction House  ·  %s",
    bags_ah_empty = "Nothing to list on the Auction House.",
    bags_vendor_section = "Vendor  ·  %s",
    bags_vendor_empty = "No grey junk in your bags.",
    bags_prof_section = "For your professions",
    bags_prof_empty = "Nothing needed for your professions right now.",
    metiers_farm_section = "Where to mine now",
    metiers_all_done = "All done",
    metiers_all_done_sub = "Nothing left on this route. Enjoy.",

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

    -- Découvertes
    dec_eyebrow_here = "You are here",
    dec_eyebrow_zone = "Zone",
    dec_contest_eyebrow = "Event",
    dec_where = "Where",
    dec_empty = "Discoveries will arrive with the next sync.",

    -- Livres
    livres_library_eyebrow = "Stormwind Library",
    livres_heading = "Library Books",
    livres_tiers = "Tiers",
    livres_turnin = "To turn in",
    livres_turnin_hint = "In your bag: turn in to %s (%s).",
    livres_missing_hbd = "Requires Questie or TomTom (HereBeDragons) for minimap pins.",
    livres_empty_zone = "No book in this zone.",
    livres_empty = "No books here.",

    -- Quêtes
    quests_log_btn = "Quest log  %d",
    quests_around_btn = "Around you  %d",
    quests_around_hint = "From Questie: available at your level, excluding grey quests.",
    quests_log_count = "%d of 40 quests.",
    quests_log_eyebrow = "Your quest log",
    quests_around_eyebrow = "Around you",
    quests_empty_around = "Questie has not computed available quests yet. Try again in a few seconds.",
    quests_empty_log = "Your quest log is empty. Check the \"Around you\" tab.",

    -- Rythme
    stats_level = "Level",
    stats_rested = "Rested",
    stats_played = "Time played",
    stats_pace = "Pace",
    stats_waiting = "Played time arrives a few seconds after login.",
    stats_by_level = "Level by level",
    stats_src_chillax = "Played time taken to reach each level.",
    stats_src_questie = "Real elapsed time between levels, including offline (Questie journey).",

    -- Persos
    persos_eyebrow = "Your characters",
    persos_heading = "One profile per character",
    persos_intro = "Each character keeps its own route, checked steps, and gold. Others update whenever you log into them.",
    persos_online = "online",
    persos_mule_desc = "Mule profile: no leveling route.",
    persos_done = "Route completed.",
    persos_to_mule = "Switch to mule",
    persos_to_route = "Enable route",
    persos_fast_stop = "Disable Ultra fast",
    persos_fast_start = "Ultra fast",

    -- Chrono
    chrono_task_turnin = "to turn it in",
    chrono_task_finish = "to finish and turn it in",
    chrono_arrow_first = " The guide arrow prioritizes it over everything else.",
    chrono_started = "timed quest \"%s\": %s %s%s.%s",
    chrono_failed = "\"%s\" failed (timer expired). Abandon it in your quest log and pick it up again%s.",
    chrono_from_npc = " from %s",

    -- Director adaptatif
    director_eyebrow = "Recommended right now",
    director_other_paths = "Other options:",
    director_follow = "Follow",
    director_pinned = "Pinned",
    director_unpin = "Auto",
    director_cmd_none = "No active recommendation for this profile.",

    -- Vendor & visual helpers
    merchant_sold_junk = "Sold %d grey item(s) (%s).",
    helper_autosell_state = "auto-sell grey junk: %s (/chill vente on|off).",
    helper_badges_state = "bag badges: %s (/chill badges on|off).",
    helper_tooltips_state = "enriched tooltips: %s (/chill bulles on|off).",
    state_on = "enabled",
    state_off = "disabled",

    -- Endgame & Discoveries extras
    endgame_eyebrow = "Level 60 · Raids & Dungeons",
    endgame_empty = "No endgame chain for this character.",
    dec_vendors_section = "Limited-stock vendors",
    stats_compare_title = "Compared to %s",
    stats_compare_total = "%s across %d shared level(s)",
    helper_gossip_state = "auto-skip taxi/inn gossip: %s (/chill gossip on|off).",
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
