-- Chillax : builds de talents vérifiés pour Forever (prioritaires sur les anciens ordres de plan.json).
--
-- Format : ns.TALENT_BUILDS[CLASSE][spé] = {
--     titre = "…", resume = "la vision d'ensemble et le pourquoi du build", sources = "…",
--     etapes = {  -- dans l'ordre d'achat ; chaque étape monte un talent JUSQU'AU rang indiqué
--         { spell = 12345, nom = "Nom FR", rang = 5, pourquoi = "…", cle = true },  -- cle : palier marquant (★)
--     },
-- }
-- `spell` (ID du sort du rang 1, ou `spells` = { rang1, rang2, … }) relie l'étape au talent du client sans
-- dépendre de la langue ; `nom` sert de secours et d'affichage hors jeu. Le niveau de chaque étape se
-- calcule tout seul : un point par niveau dès le 10.

local _, ns = ...

ns.TALENT_BUILDS = ns.TALENT_BUILDS or {}
