-- Chillax Data — Pack externe LoadOnDemand Horde (exemple fonctionnel).
-- S'enregistre proprement auprès de Chillax via l'API publique _G.ChillaxAPI.

if not (_G.ChillaxAPI and _G.ChillaxAPI.RegisterPack) then return end

_G.ChillaxAPI.RegisterPack({
    id = "chillax-data-horde-starter",
    name = "Chillax Horde — Durotar (LoadOnDemand)",
    version = "1.0.0",
    faction = "Horde",
    classes = { "WARRIOR", "PRIEST", "MAGE", "SHAMAN", "HUNTER", "ROGUE", "WARLOCK" },
    locales = { "frFR", "enUS" },
}, {
    phases = {
        {
            id = "horde-vallee-epreuves",
            title = "Vallée des Épreuves",
            when = "Niveau 1 à 5",
            range = { 1, 5 },
            zone = "Durotar · Vallée des Épreuves",
            faction = "Horde",
            maps = { 1411 },
            why = "Pack externe LoadOnDemand Horde : point de départ communautaire pour Durotar.",
            steps = {
                {
                    id = "durotar-sangliers",
                    label = "Votre place dans le monde & sangliers",
                    quests = { 4641, 788 },
                },
                {
                    id = "durotar-diablotins",
                    label = "Scorpies et diablotins de la caverne",
                    quests = { 789, 790 },
                },
            },
        },
        {
            id = "horde-tranchecolline",
            title = "Tranchecolline",
            when = "Niveau 5 à 12",
            range = { 5, 12 },
            zone = "Durotar · Tranchecolline",
            faction = "Horde",
            maps = { 1411 },
            why = "Suite directe de Durotar avant de rejoindre les Tarides.",
            steps = {
                {
                    id = "durotar-peons",
                    label = "Les péons paresseux & la route de Tranchecolline",
                    quests = { 5441, 2161 },
                },
            },
        },
    },
})
