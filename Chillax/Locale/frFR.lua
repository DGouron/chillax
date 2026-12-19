-- Chillax : traductions françaises (interface d'origine).

local _, ns = ...

local FR = {
    -- Onglets
    tab_route = "Route",
    tab_metiers = "Métiers",
    tab_sac = "Sac",
    tab_decouvertes = "Découvertes",
    tab_livres = "Livres",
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

    -- Sacs & métiers
    bags_group_caisse = "Caisses",
    bags_group_garder = "Garder pour tes métiers",
    bags_group_desenchanter = "À désenchanter",
    bags_group_hv = "Hôtel des ventes",
    bags_group_marchand = "Marchand",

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

    -- Livres
    livres_library_eyebrow = "Bibliothèque de Hurlevent",
    livres_turnin_hint = "Dans ton sac : à rendre à %s (%s).",
    livres_missing_hbd = "Il faut Questie ou TomTom (HereBeDragons) pour les repères.",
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
