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

    -- Tooltips & quest rewards
    tip_empty_slot = "empty slot",
    tip_prof_now = "in progress",
    tip_prof_ready = "ready!",
    tip_prof_later = "later",
    tip_prof_surplus = "surplus",
    tip_prof_sellable = "sellable",
    tip_prof_secondary = " [secondary]",
    tip_prof_bank = ", %d bank",
    tip_prof_raw = ", +%d raw",
    tip_disenchant = "Enchanting: disenchant",
    tip_junk = "Junk: auto-sell at vendor",
    qr_best_upgrade = "Chillax — best upgrade",
    qr_best_sell = "Chillax — best sell value",
    qr_best_sell_sub = "%s at vendor (no upgrade detected).",

    -- Guidance, flights, hearthstone, grind, alerts
    hud_grind_badge = "GRIND",
    hud_grind_title = "Grind to lvl %d (+%d)",
    hud_hub_empty = "Nothing available right now: a level or prerequisite quest is missing.",
    hud_in_flight = "in flight",
    hud_to_dest = " to %s",
    hud_leg_done = "done",
    hud_leg_skipped = "skipped",
    hud_leg_active = "active",
    hud_quest_turnin = "turn in",
    hud_quest_ontheway = "on the way",
    hud_quest_failed = "failed",
    hud_entrance = "via entrance: %s",
    hud_tip_title = "Ultra fast · next step",
    hud_tip_click = "Click: show on map (and TomTom arrow)",
    hud_tip_right = "Right-click: hub tour in Chillax",
    hud_tip_drag = "Drag: move · /chill guide: toggle",
    bonus_onyxia = "Onyxia",
    bonus_hurlevent = "Stormwind",
    bonus_chef = "Warchief",
    bonus_zandalar = "Zandalar",
    bonus_chantfleur = "Songflower",
    bonus_sac = "Bag",
    bonus_repas = "Meal",
    bonus_hint_onyxia = "No Onyxia buff: it can drop here",
    bonus_hint_repas = "Eat first: %s",
    bonus_hint_sac = "Taking a break? Sleeping bag ready (3 min)",
    bonus_hint_sac_relance = "Sleeping bag: 1 min renews the bonus",
    bonus_chasse = "kills first",
    why_label = "Why: ",
    why_passage = "turned in here, on your way",
    why_avance = "next hub's quest, right next to you",
    why_suite = "follow-up unlocked, right next to you",
    duvet_why = "sleeping bag, an XP bonus",
    detour_badge = "DETOUR",
    detour_propose = "Detour? %s · %s",
    detour_mieux = "%s, better than %s",
    detour_vide = "%s, fills an empty slot",
    detour_rendre = "Turn in \"%s\" to %s (%s)",
    detour_loin = "%s away, as the crow flies",
    detour_trajet = "Heading to: %s",
    detour_faible = "Weak gear: %s",
    detour_ilvl = "item level %d",
    detour_marchand = "%s sells a better wand, here",
    detour_tip = "A possible detour",
    detour_tip_faible = "Gear lagging behind your level",
    detour_tip_encours = "Detour in progress",
    detour_tip_oui = "Click: go there",
    detour_tip_carte = "Click: show the vendor on the map",
    detour_tip_non = "Right-click: dismiss",
    detour_tip_fin = "Right-click: back to the route",
    detour_on = "detour suggestions on; dismissed ones are back.",
    detour_off = "detour suggestions off (/chill detour to turn them back on).",
    slot_baguette = "wand",
    slot_arme = "weapon",
    slot_torse = "chest",
    slot_jambes = "legs",
    slot_pieds = "feet",
    slot_mains = "hands",
    slot_taille = "waist",
    slot_poignets = "wrists",
    slot_dos = "back",
    duvet_label = "Sleeping bag",
    duvet_title = "Sleeping bag, stop %d/%d",
    duvet_propose = "sleeping bag, stop %d/%d is close (%s). /chill duvet to go there.",
    duvet_on = "heading for the sleeping bag, stop %d: %s; %s. /chill duvet to resume the route.",
    duvet_off = "sleeping bag set aside, back to the route.",
    duvet_none = "sleeping bag: chain done, or not for this character (Alliance, level 14).",
    duvet_no_arrow = "the arrow is off: /chill guide on.",
    bonus_quit_sac = "no rest here: unroll your sleeping bag before logging out.",
    bonus_quit_foyer = "no rest here: your hearthstone is ready, the inn would give some.",
    bonus_quit = "no rest here: an inn or a capital city would give some.",
    bonus_state = "bonuses: %s (/chill bonus on|off).",
    bonus_hours = "Onyxia mostly received around %s.",
    bonus_hour = "%d:00 (%d×)",
    hs_use = "hearth ready: good time for the trip",
    hs_save = "save hearth for the long trip back",
    hs_ready = "hearth ready",
    hs_wait = "hearth ready during travel",
    hs_cd = "hearth on cooldown (%d min)",
    grind_tip_mining = "grind XP + Mining in %s",
    grind_tip_zone = "grind in %s or run a dungeon in range",
    trainer_alert = "class trainer (lvl %d): %d spell(s) to learn (%s).",
    trainer_uptodate = "all your spells are up to date.",
    trainer_uptodate_next = "all your spells are up to date (next at level %d: %d).",
    trainer_missing = "%d unlearned spell(s):",
    trainer_racial = " (racial)",
    trainer_more = "  … and %d more.",
    alert_rare = "rare nearby: %s%s!",
    alert_danger = "danger: %s (%s).",
    alert_patrol = "patrol",
    cls_elite = "Elite",
    cls_rare = "Rare",
    cls_rare_elite = "Rare Elite",
    breath_alert = "warning: low breath (drowning imminent)!",
    ah_none = "no affordable upgrade found on the AH.",
    ah_top = "top %d AH upgrade(s):",

    -- Views (Endgame, Pace, Bags)
    eg_kind_t05 = "T0.5 Set",
    eg_kind_acces = "Raid Attunement",
    eg_kind_cle = "Dungeon Key",
    eg_done_suffix = "  ·  Completed!",
    eg_progress = "%d / %d step(s) completed%s",
    stats_to_next = "%d%% to next",
    stats_rested_sub = "of a level rested",
    stats_level_played = "incl. %s this level",
    stats_eta = "next level in %s",
    stats_lvl_prefix = "lvl %d",
    bags_bank_part = ", %d in bank",
    bags_no_ah_price = "no AH price yet: vendor price",
    bags_per_unit = "%s each",
    bags_bound_vendor = "soulbound: vendor only",
    bags_ah_scan_hint = "%d item(s) missing AH price: run an Auctionator scan.",
    bags_no_auctionator = "Auctionator missing: showing vendor prices.",
    bags_keep_reason = "Keep this: needed by your professions.",

    -- Slash commands
    help_header = "Chillax — available commands:",
    help_line_1 = "  /chill: toggle panel · /chill sync: snapshot · /chill debug: errors",
    help_line_2 = "  /chill spe <name>: gear spec · /chill vente on|off · /chill badges on|off",
    help_line_3 = "  /chill bulles on|off · /chill gossip on|off: skip taxi/inn gossip",
    help_line_4 = "  /chill sorts: missing spells · /chill orphelines · /chill hv: AH scan",
    help_line_5 = "  /chill cible [off]: target macro · /chill dangers · /chill marchands",
    help_line_6 = "  /chill rapide [level|off] · /chill guide [normal|off] · /chill rappels on|off",
    cmd_no_errors = "no errors recorded.",
    cmd_orphans_none = "no orphan quests in your log.",
    cmd_orphans_count = "%d off-route quest(s):",
    cmd_dangers_none = "no known elites or patrols in this zone.",
    cmd_dangers_count = "%d known danger(s) here:",
    cmd_vendors_none = "no known limited-stock vendors in this zone.",
    cmd_vendors_count = "%d limited-stock vendor(s) here:",
    cmd_macro_deleted = "ChillaxCible macro deleted.",
    cmd_macro_missing = "macro missing or in combat.",
    cmd_macro_created = "created",
    cmd_macro_updated = "updated",
    cmd_macro_ok = "ChillaxCible macro %s (%s).",
    cmd_macro_combat = "cannot modify macro during combat.",
    cmd_macro_empty = "no target found for macro (select a target or activate a hub).",
    cmd_ah_started = "AH scan started; results will print when ready.",
    cmd_ah_cd = "full AH scan on cooldown, try again later.",
    cmd_ah_open = "open the Auction House first to scan upgrades.",
    cmd_unpin = "automatic adaptive tracking re-enabled.",
    ui_render_err = "Render error: %s",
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
