-- Chillax : builds de talents vérifiés pour Forever (prioritaires sur les anciens ordres de plan.json).
--
-- Format : ns.TALENT_BUILDS[CLASSE][spé] = {
--     titre = "…", resume = "la vision d'ensemble et le pourquoi du build", sources = "…",
--     etapes = {  -- dans l'ordre d'achat ; chaque étape monte un talent JUSQU'AU rang indiqué
--         { spell = 12345, nom = "Nom FR", rang = 5, pourquoi = "…", cle = true },  -- cle : palier marquant (★)
--     },
-- }
-- `spell` relie l'étape au talent du client sans dépendre de la langue. Forever donne UN seul ID à un
-- talent passif, quel que soit son rang ; un talent actif apprend un sort à rangs : `spells` liste
-- alors tous les rangs. `nom` (nom FR du client) sert de secours et d'affichage hors jeu.
-- Le niveau de chaque étape se calcule tout seul : un point par niveau dès le 10.
--
-- Arbres : export talentsforever.com (client 1.60.1, CC BY 4.0), noms FR du client, IDs vérifiés
-- sur Wowhead Forever. Ordres : guides cités dans `sources`, contrôlés rangée par rangée
-- (5 points par rangée dans l'arbre) et prérequis compris.

local _, ns = ...

ns.TALENT_BUILDS = ns.TALENT_BUILDS or {}

local MIND_FLAY = { 15407, 17311, 17312, 17313, 17314, 18807 }
local PENANCE = { 402174, 1240720, 1240721, 1316995 }
local HOLY_SHIELD = { 20925, 20927, 20928, 1239570 }

ns.TALENT_BUILDS.PRIEST = {
    shadow = {
        titre = "Ombre, du 10 au 60",
        resume = "Ombre dès le 10, 17 / 0 / 34 au 60. Connexion spirituelle supprime les pauses mana, "
            .. "Fouet mental (20) et son amélioration deviennent ton sort de base, Étreinte vampirique (25) "
            .. "te soigne sur tes dégâts, Tissage et Ténèbres font monter les dégâts jusqu'à Forme d'Ombre au 40. "
            .. "Ensuite, la Discipline pour le mana (Méditation, Sagacité) et les instantanés (Disciplines jumelles).",
        sources = "ordre timesaver.gg (Forever 1.60.1, 20/12/2026) · arbres talentsforever.com",
        etapes = {
            { spell = 15260, nom = "Focalisation de l'ombre", rang = 3,
                pourquoi = "+3 % de toucher Ombre : Douleur et Attaque mentale ratent moins sur les mobs de ton niveau." },
            { spell = 15270, nom = "Connexion spirituelle", rang = 5,
                pourquoi = "Après chaque kill : +100 % d'Esprit 15 s et 50 % de régén en incantant. Tu enchaînes sans boire." },
            { spell = 15275, nom = "Mot de l'ombre : Douleur amélioré", rang = 2,
                pourquoi = "+6 s de Douleur : le DoT travaille pendant que tu finis à la baguette." },
            { spells = MIND_FLAY, nom = "Fouet mental", rang = 1, cle = true,
                pourquoi = "Canalisation qui ralentit de 50 % : les mobs arrivent moins vite au contact. Ton sort de remplissage." },
            { spell = 1225139, nom = "Fouet mental amélioré", rang = 2,
                pourquoi = "Chaque tick du Fouet frappe 35 % plus fort que le précédent : le Fouet devient ton finisseur." },
            { spell = 17322, nom = "Allonge de l'Ombre", rang = 2,
                pourquoi = "+20 % de portée : tu ouvres de plus loin, le mob met plus longtemps à arriver." },
            { spell = 15286, nom = "Etreinte vampirique", rang = 1, cle = true,
                pourquoi = "Te soigne sur tes dégâts d'Ombre (soins doublés sur toi) pendant 30 s : de la vie gratuite en solo." },
            { spell = 15257, nom = "Tissage de l'ombre", rang = 3,
                pourquoi = "Tes sorts d'Ombre empilent +3 % de dégâts sur la cible, jusqu'à 5 fois : +15 % sur chaque mob." },
            { spell = 1326159, nom = "Sombre inspiration", rang = 2,
                pourquoi = "Attaque mentale et Fouet complet donnent de l'Esprit au groupe : moins de pauses mana." },
            { spell = 1309950, nom = "Contagion dévorante", rang = 2,
                pourquoi = "Peste dévorante 50 % moins chère, et elle saute sur 2 mobs quand sa cible meurt : idéal en pulls groupés." },
            { spell = 1326159, nom = "Sombre inspiration", rang = 3, pourquoi = "Un rang de plus d'Esprit partagé." },
            { spell = 15487, nom = "Silence", rang = 1,
                pourquoi = "Coupe un incantateur 5 s : plus de soins ni de peur adverses en plein combat." },
            { spell = 15259, nom = "Ténèbres", rang = 5, pourquoi = "+10 % de dégâts d'Ombre sur tout ce que tu lances." },
            { spell = 15473, nom = "Forme d'Ombre", rang = 1, cle = true,
                pourquoi = "Le cœur du build : +10 % de dégâts d'Ombre, sorts d'Ombre à moitié prix, critiques doublés, "
                    .. "-15 % de dégâts physiques subis. Pas de soins dans la forme." },
            { spell = 14524, nom = "Spécialisation Baguette", rang = 2, pourquoi = "+25 % de dégâts de baguette : tu finis sans mana." },
            { spell = 1225132, nom = "Disciplines jumelles", rang = 5,
                pourquoi = "+5 % de dégâts et soins de tes instantanés (Douleur, Peste, Bouclier, Rénovation)." },
            { spell = 18551, nom = "Force mentale", rang = 3, pourquoi = "+6 % d'Intelligence : une barre de mana plus grande." },
            { spell = 14751, nom = "Focalisation améliorée", rang = 1, pourquoi = "Un sort gratuit avec +25 % de critique, toutes les 3 min." },
            { spell = 14521, nom = "Méditation", rang = 3, pourquoi = "50 % de ta régénération de mana continue pendant que tu incantes." },
            { spell = 14520, nom = "Sagacité", rang = 3, pourquoi = "-10 % de coût sur Châtiment, Flammes sacrées et tes instantanés." },
            { spell = 1326159, nom = "Sombre inspiration", rang = 5, pourquoi = "Finit l'Esprit partagé à +15 %." },
            { spell = 15260, nom = "Focalisation de l'ombre", rang = 4, pourquoi = "Le dernier point : encore +1 % de toucher Ombre." },
        },
    },
    discipline = {
        titre = "Baguette et Discipline, du 10 au 39",
        resume = "Alternative tranquille jusqu'au 39 (23 / 0 / 7) : la baguette tue sans mana, Connexion spirituelle "
            .. "et Méditation gardent la barre pleine, Pénitence arrive au 35. Au 40, respé chez ton maître de classe "
            .. "et passe sur la spé Ombre dans cet onglet : le plan s'arrête au 39, d'où une vision à 30 points.",
        sources = "ordre timesaver.gg (Forever 1.60.1, 04/12/2026) · arbres talentsforever.com",
        etapes = {
            { spell = 14524, nom = "Spécialisation Baguette", rang = 2, cle = true,
                pourquoi = "+25 % de dégâts de baguette : à bas niveau, la baguette fait l'essentiel des kills, sans mana." },
            { spell = 15270, nom = "Connexion spirituelle", rang = 5,
                pourquoi = "Après chaque kill : +100 % d'Esprit 15 s. Tu enchaînes sans boire." },
            { spell = 1225132, nom = "Disciplines jumelles", rang = 3, pourquoi = "+3 % de dégâts et soins de tes instantanés." },
            { spell = 1309957, nom = "Précision sacrée", rang = 1, pourquoi = "+6 % de toucher Sacré : Châtiment rate moins." },
            { spell = 1225132, nom = "Disciplines jumelles", rang = 5, pourquoi = "Finit le bonus des instantanés à +5 %." },
            { spell = 18551, nom = "Force mentale", rang = 2, pourquoi = "+4 % d'Intelligence : plus de mana." },
            { spell = 14751, nom = "Focalisation améliorée", rang = 1, pourquoi = "Un sort gratuit avec +25 % de critique, toutes les 3 min." },
            { spell = 14521, nom = "Méditation", rang = 3, pourquoi = "50 % de ta régénération de mana continue en incantant." },
            { spell = 14520, nom = "Sagacité", rang = 3, pourquoi = "-10 % de coût sur Châtiment, Flammes sacrées et tes instantanés." },
            { spell = 14748, nom = "Mot de pouvoir : Bouclier amélioré", rang = 3, pourquoi = "Bouclier 20 % plus épais : tu encaisses le pull." },
            { spells = PENANCE, nom = "Pénitence", rang = 1, cle = true,
                pourquoi = "Rafale de lumière sacrée : dégâts sur un mob ou gros soin sur toi, en 2 s, toutes les 12 s." },
            { spell = 15275, nom = "Mot de l'ombre : Douleur amélioré", rang = 2, pourquoi = "+6 s de Douleur : plus de dégâts pour le même mana." },
            { spell = 402000, nom = "Protection de l’âme", rang = 1,
                pourquoi = "Bouclier 4 s plus tôt et 60 % moins cher : un bouclier à chaque pull." },
            { spell = 425280, nom = "Regain d’espoir", rang = 1, pourquoi = "Plus de critiques de soin sous Âme affaiblie, et l'Âme affaiblie raccourcit." },
        },
    },
}

ns.TALENT_BUILDS.PALADIN = {
    protection = {
        titre = "Tank Protection, du 10 au 60",
        resume = "Protection dès le 10, 0 / 35 / 16 au 60. On empile la survie (Redoute, Spécialisation Bouclier "
            .. "qui rend du mana sur blocage, Rempart de templier, Fureur vertueuse améliorée), puis le cœur de "
            .. "menace : Bouclier sacré au 31 et Serment du bouclier au 40. Les 16 derniers points vont en Vindicte : "
            .. "parade, critique, Jugements plus fréquents et plus de mana.",
        sources = "ordre talentsforever.com (statistiques des joueurs, 0/35/16 ; Serment du bouclier avancé au 40) · "
            .. "arbres talentsforever.com · alternative experte : timesaver.gg 0/32/19",
        etapes = {
            { spell = 20127, nom = "Redoute", rang = 5,
                pourquoi = "Un coup reçu peut monter ton blocage de 30 % : moins de dégâts au corps à corps dès le 10." },
            { spell = 20189, nom = "Précision", rang = 3, pourquoi = "+3 % de toucher : tes coups et Jugements ratent moins, la menace tient." },
            { spell = 1224697, nom = "Devoir sacré", rang = 2,
                pourquoi = "Bouclier divin, Protection divine et Rempart de templier 1 min plus tôt ; Longanimité plus courte." },
            { spell = 20150, nom = "Spécialisation Bouclier", rang = 2,
                pourquoi = "Bouclier plus absorbant, et chaque blocage peut rendre 4 % de ton mana : ta source de mana en combat." },
            { spell = 1311015, nom = "Rempart de templier", rang = 1, cle = true,
                pourquoi = "Bouton panique : un bouclier égal à 100 % de ta vie pendant 8 s (5 min de recharge)." },
            { spell = 20143, nom = "Résistance", rang = 2, pourquoi = "+4 % d'armure des objets : moins de dégâts physiques." },
            { spell = 20468, nom = "Fureur vertueuse améliorée", rang = 3,
                pourquoi = "Sous Fureur vertueuse, -12 % sur tous les dégâts subis : ta grosse réduction permanente." },
            { spell = 1310994, nom = "Jugement rapide", rang = 1,
                pourquoi = "Un second Jugement (1 min) qui garde ton Sceau : plus de dégâts et de menace à l'ouverture." },
            { spell = 20096, nom = "Anticipation", rang = 2, pourquoi = "+8 de Défense : moins de critiques subis, plus d'esquive et de blocage." },
            { spells = HOLY_SHIELD, nom = "Bouclier sacré", rang = 1, cle = true,
                pourquoi = "+30 % de blocage 10 s et dégâts Sacré à chaque blocage : ta menace sur plusieurs mobs." },
            { spell = 20177, nom = "Rétribution", rang = 5,
                pourquoi = "Après un blocage ou un critique subi, des attaques en plus (jusqu'à 4 en réserve) : tes blocages frappent." },
            { spell = 1311034, nom = "Credo de fer", rang = 3,
                pourquoi = "Frappe sacrée +30 % de menace et, sous Fureur vertueuse, -6 % de dégâts subis pendant 6 s." },
            { spell = 1328544, nom = "Serment du bouclier", rang = 1, cle = true,
                pourquoi = "Le palier final : Frappe sacrée 4 s plus tôt, déclenche Bouclier sacré et Spécialisation Bouclier "
                    .. "sans charge, et bloque les sorts 6 s." },
            { spell = 20060, nom = "Déviation", rang = 5, pourquoi = "+5 % de parade : encore moins de coups qui passent." },
            { spell = 25956, nom = "Jugement amélioré", rang = 2, pourquoi = "Jugement 2 s plus tôt : plus de dégâts et de menace." },
            { spell = 20117, nom = "Conviction", rang = 2, pourquoi = "+4 % de critique sur tout : plus de dégâts et de procs." },
            { spell = 20143, nom = "Résistance", rang = 3, pourquoi = "+6 % d'armure des objets." },
            { spell = 20096, nom = "Anticipation", rang = 5, pourquoi = "+20 de Défense en tout : le tank encaisse les élites." },
            { spell = 20117, nom = "Conviction", rang = 3, pourquoi = "+6 % de critique." },
            { spell = 1311074, nom = "Jugement sanctifié", rang = 3, pourquoi = "Chaque Jugement rend 60 % du coût du Sceau : du mana en plus." },
            { spell = 26022, nom = "Poursuite de la justice", rang = 2, pourquoi = "+15 % de vitesse, monture comprise : tu voyages plus vite." },
            { spell = 1311087, nom = "Sentence sacrée", rang = 1, pourquoi = "Frappe sacrée +20 % et rafraîchit tes Jugements sur la cible." },
        },
    },
}
