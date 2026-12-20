-- Chillax : traductions françaises (interface d'origine).

local _, ns = ...

local FR = {
    -- Onglets
    tab_route = "Route",
    tab_metiers = "Métiers",
    tab_sac = "Sac",
    tab_endgame = "Fin de jeu",
    tab_decouvertes = "Découvertes",
    tab_livres = "Livres",
    tab_talents = "Talents",
    tab_quetes = "Quêtes",
    tab_stats = "Rythme",
    tab_persos = "Persos",

    -- Libellés généraux
    addon_subtitle = "Feuille de route tranquille pour WoW Forever",
    panel_close = "Fermer",
    section_steps = "Étapes",
    section_gear = "Équipement conseillé",
    gear_spec_label = "Spé : %s",
    gear_best_badge = "Conseillé (%s)",
    gear_set_ok = "Spé d'équipement « %s » enregistrée pour ce perso.",
    gear_set_usage = "Spé d'équipement actuelle : « %s ». /chill spe <nom>.",

    -- Classes
    class_PALADIN = "Paladin",
    class_PRIEST = "Prêtre",
    class_WARRIOR = "Guerrier",
    class_MAGE = "Mage",
    class_ROGUE = "Voleur",
    class_HUNTER = "Chasseur",
    class_WARLOCK = "Démoniste",
    class_DRUID = "Druide",
    class_SHAMAN = "Chaman",

    -- Sacs & métiers
    bags_group_caisse = "Caisses",
    bags_group_garder = "Gardé pour tes métiers",
    bags_group_desenchanter = "À désenchanter",
    bags_group_hv = "Hôtel des ventes",
    bags_group_marchand = "Marchand",
    bags_read_error = "Impossible de lire tes sacs : tape /chill debug.",
    bags_slots_eyebrow = "Ton sac  ·  %d / %d emplacements",
    bags_to_sell = "%s à vendre",
    bags_where_sell = "Où vendre",
    bags_crates_section = "Caisses à livrer",
    bags_ah_section = "À l'hôtel des ventes  ·  %s",
    bags_ah_empty = "Rien à mettre en vente.",
    bags_vendor_section = "Au marchand  ·  %s",
    bags_vendor_empty = "Pas de gris dans tes sacs.",
    bags_prof_section = "Pour tes métiers",
    bags_prof_empty = "Rien pour tes métiers pour l'instant.",
    metiers_farm_section = "Où miner maintenant",
    metiers_all_done = "Tout est fait",
    metiers_all_done_sub = "Plus rien sur cette route. Profite.",

    -- Route
    route_fast_title = "Pour y aller",
    route_optional = "facultatif",
    route_auto_done = "validée par tes quêtes",
    route_in_log = "dans ton journal",
    route_passed_fast = "Passée en Ultra fast : tu as monté ces niveaux sur la route rapide, la route normale reprend à ton niveau. Ses étapes restent là si l'envie te prend.",
    route_left_behind = "Laissée derrière toi : tu as déjà bouclé la suite du trajet, la route n'y revient pas. Ses étapes restent là si l'envie te prend.",
    route_overleveled = "Dépassée de %s : ses quêtes ne te rapportent presque plus d'XP, la route passe à la suite. Tu peux quand même la finir pour l'histoire.",
    route_level_singular = "niveau",
    route_level_plural = "niveaux",

    -- Découvertes
    dec_eyebrow_here = "Tu y es",
    dec_eyebrow_zone = "Zone",
    dec_contest_eyebrow = "Rendez-vous",
    dec_where = "Où",
    dec_empty = "Les découvertes arriveront avec la prochaine synchro.",

    -- Livres
    livres_library_eyebrow = "Bibliothèque de Hurlevent",
    livres_heading = "Livres de bibliothèque",
    livres_tiers = "Paliers",
    livres_turnin = "À rendre",
    livres_turnin_hint = "Dans ton sac : à rendre à %s (%s).",
    livres_missing_hbd = "Il faut Questie ou TomTom (HereBeDragons) pour les repères.",
    livres_empty_zone = "Aucun livre dans cette zone.",
    livres_empty = "Aucun livre ici.",

    -- Quêtes
    quests_log_btn = "Journal  %d",
    quests_around_btn = "Autour de toi  %d",
    quests_around_hint = "D'après Questie : ce que tu peux prendre à ton niveau, sans les grises.",
    quests_log_count = "%d quêtes sur 40.",
    quests_log_eyebrow = "Ton journal",
    quests_around_eyebrow = "Autour de toi",
    quests_empty_around = "Questie n'a pas encore calculé les quêtes disponibles. Réessaie dans quelques secondes.",
    quests_empty_log = "Ton journal est vide. Va voir l'onglet « Autour de toi ».",

    -- Rythme
    stats_level = "Niveau",
    stats_rested = "Reposé",
    stats_played = "Temps de jeu",
    stats_pace = "Rythme",
    stats_waiting = "Le temps de jeu arrive quelques secondes après la connexion.",
    stats_by_level = "Niveau par niveau",
    stats_src_chillax = "Temps de jeu pour atteindre chaque niveau.",
    stats_src_questie = "Temps réel entre deux niveaux, hors ligne compris (journal de Questie).",

    -- Persos
    persos_eyebrow = "Tes persos",
    persos_heading = "Un profil par perso",
    persos_intro = "Chaque perso a sa route, ses cases cochées et son or. Les autres se mettent à jour quand tu te connectes avec eux.",
    persos_online = "connecté",
    persos_mule_desc = "Profil mule : pas de route.",
    persos_done = "Route terminée.",
    persos_to_mule = "Passer en mule",
    persos_to_route = "Lui donner une route",
    persos_fast_stop = "Couper l'Ultra fast",
    persos_fast_start = "Ultra fast",

    -- Chrono
    chrono_task_turnin = "pour la rendre",
    chrono_task_finish = "pour la finir et la rendre",
    chrono_arrow_first = " La flèche la fait passer avant tout le reste.",
    chrono_started = "quête chronométrée « %s » : %s %s%s.%s",
    chrono_failed = "« %s » a échoué (chrono écoulé). Abandonne-la dans le journal et reprends-la%s.",
    chrono_from_npc = " chez %s",

    -- Director adaptatif
    director_eyebrow = "Recommandé maintenant",
    director_other_paths = "Autres pistes :",
    director_follow = "Suivre",
    director_pinned = "Épinglé",
    director_unpin = "Auto",
    director_cmd_none = "Aucune recommandation active pour ce profil.",

    -- Marchand & helpers visuels
    merchant_sold_junk = "%d gris vendu(s) (%s).",
    helper_autosell_state = "vente auto des gris : %s (/chill vente on|off).",
    helper_badges_state = "badges de sac : %s (/chill badges on|off).",
    helper_tooltips_state = "infobulles enrichies : %s (/chill bulles on|off).",
    state_on = "activée",
    state_off = "coupée",

    -- Fin de jeu & Découvertes étendues
    endgame_eyebrow = "Cap 60 · Raids & Donjons",
    endgame_empty = "Aucune chaîne de fin de jeu pour ce personnage.",
    dec_vendors_section = "Marchands à objets limités",
    stats_compare_title = "Comparaison avec %s",
    stats_compare_total = "%s sur %d niveau(x) commun(s)",
    helper_gossip_state = "skip dialogue vol/auberge : %s (/chill gossip on|off).",
}

ns.Locales = ns.Locales or {}
ns.Locales.frFR = FR

local function currentLocale()
    if type(GetLocale) == "function" then
        local ok, loc = pcall(GetLocale)
        if ok and type(loc) == "string" and loc ~= "" then return loc end
    end
    return "frFR"
end

if currentLocale() == "frFR" and ns.SetLocale then
    ns.SetLocale("frFR")
end
