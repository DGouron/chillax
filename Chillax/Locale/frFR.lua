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

    -- Infobulles & récompenses
    tip_empty_slot = "emplacement vide",
    tip_prof_now = "en cours",
    tip_prof_ready = "prêt !",
    tip_prof_later = "plus tard",
    tip_prof_surplus = "surplus",
    tip_prof_sellable = "vendable",
    tip_prof_secondary = " [secondaire]",
    tip_prof_bank = ", %d banque",
    tip_prof_raw = ", +%d bruts",
    tip_disenchant = "Enchantement : à désenchanter",
    tip_junk = "Camelote : vente auto chez le marchand",
    qr_best_upgrade = "Chillax — meilleure amélioration",
    qr_best_sell = "Chillax — meilleure revente",
    qr_best_sell_sub = "%s au marchand (aucune amélioration détectée).",

    -- Guidage, vols, foyer, farm, alertes
    hud_grind_badge = "FARMER",
    hud_grind_title = "Farme jusqu'au niv. %d (+%d)",
    hud_hub_empty = "Rien de prenable pour l'instant : un niveau ou la quête d'avant manque.",
    hud_in_flight = "en vol",
    hud_to_dest = " vers %s",
    hud_leg_done = "fait",
    hud_leg_skipped = "passé",
    hud_leg_active = "en cours",
    hud_quest_turnin = "à rendre",
    hud_quest_ontheway = "en chemin",
    hud_quest_failed = "ratée",
    hud_entrance = "par l'entrée : %s",
    hud_tip_title = "Ultra fast · prochain geste",
    hud_tip_click = "Clic : sur la carte (et flèche TomTom)",
    hud_tip_right = "Clic droit : la tournée du hub dans Chillax",
    hud_tip_drag = "Glisser : déplacer · /chill guide : couper",
    hs_use = "foyer prêt : bon moment pour le trajet",
    hs_save = "garde le foyer pour le grand retour",
    hs_ready = "foyer prêt",
    hs_wait = "foyer prêt pendant le trajet",
    hs_cd = "foyer en recharge (%d min)",
    grind_tip_mining = "farm XP + Minage à %s",
    grind_tip_zone = "farme à %s ou fais un donjon de la tranche",
    trainer_alert = "formateur de classe (niv. %d) : %d sort(s) à apprendre (%s).",
    trainer_uptodate = "tous tes sorts sont à jour.",
    trainer_uptodate_next = "tous tes sorts sont à jour (prochains au niveau %d : %d).",
    trainer_missing = "%d sort(s) non appris :",
    trainer_racial = " (racial)",
    trainer_more = "  … et %d autre(s).",
    alert_rare = "rare à proximité : %s%s !",
    alert_danger = "danger : %s (%s).",
    alert_patrol = "patrouille",
    cls_elite = "Élite",
    cls_rare = "Rare",
    cls_rare_elite = "Rare élite",
    breath_alert = "attention, souffle bas (noyade imminente) !",
    ah_none = "aucune amélioration abordable trouvée à l'HV.",
    ah_top = "top %d amélioration(s) HV :",

    -- Vues (Fin de jeu, Rythme, Sac)
    eg_kind_t05 = "Set T0.5",
    eg_kind_acces = "Accès raid",
    eg_kind_cle = "Clé donjon",
    eg_done_suffix = "  ·  Terminé !",
    eg_progress = "%d / %d étape(s) validée(s)%s",
    stats_to_next = "%d %% vers le suivant",
    stats_rested_sub = "d'un niveau en bonus",
    stats_level_played = "dont %s sur ce niveau",
    stats_eta = "niveau suivant dans %s",
    stats_lvl_prefix = "niv. %d",
    bags_bank_part = ", %d en banque",
    bags_no_ah_price = "pas encore de prix HV : prix marchand",
    bags_per_unit = "%s pièce",
    bags_bound_vendor = "lié : seulement au marchand",
    bags_ah_scan_hint = "%d objet(s) sans prix HV : lance un scan Auctionator à l'hôtel des ventes.",
    bags_no_auctionator = "Auctionator absent : prix du marchand à la place des prix HV.",
    bags_keep_reason = "Ne le vends pas : tes métiers en ont besoin.",

    -- Commandes slash
    help_header = "Chillax — commandes disponibles :",
    help_line_1 = "  /chill : ouvrir/fermer · /chill sync : instantané · /chill debug : erreurs",
    help_line_2 = "  /chill spe <nom> : spé équipement · /chill vente on|off · /chill badges on|off",
    help_line_3 = "  /chill bulles on|off · /chill gossip on|off : skip vol/auberge",
    help_line_4 = "  /chill sorts : sorts manqués · /chill orphelines · /chill hv : scan HV",
    help_line_5 = "  /chill cible [off] : macro de ciblage · /chill dangers · /chill marchands",
    help_line_6 = "  /chill rapide [niveau|off] · /chill guide [normal|off] · /chill rappels on|off",
    cmd_no_errors = "aucune erreur enregistrée.",
    cmd_orphans_none = "aucune quête orpheline dans ton journal.",
    cmd_orphans_count = "%d quête(s) hors route :",
    cmd_dangers_none = "aucun élite ou patrouille répertorié dans cette zone.",
    cmd_dangers_count = "%d danger(s) connu(s) ici :",
    cmd_vendors_none = "aucun marchand à objets limités connu dans cette zone.",
    cmd_vendors_count = "%d marchand(s) à objets limités ici :",
    cmd_macro_deleted = "macro ChillaxCible supprimée.",
    cmd_macro_missing = "macro absente ou combat en cours.",
    cmd_macro_created = "créée",
    cmd_macro_updated = "mise à jour",
    cmd_macro_ok = "macro ChillaxCible %s (%s).",
    cmd_macro_combat = "impossible de modifier la macro en combat.",
    cmd_macro_empty = "aucune cible détectée pour la macro (sélectionne une cible ou active un hub).",
    cmd_ah_started = "scan HV lancé, résultat affiché dès réception.",
    cmd_ah_cd = "scan complet HV en recharge, réessaie plus tard.",
    cmd_ah_open = "ouvre d'abord l'Hôtel des Ventes pour scanner les améliorations.",
    cmd_unpin = "suivi adaptatif automatique réactivé.",
    ui_render_err = "Erreur d'affichage : %s",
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
