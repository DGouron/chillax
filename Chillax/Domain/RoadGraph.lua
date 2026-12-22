-- Graphe léger de routes, ponts et cols par zone (coordonnées WoW Forever vérifiées sur QuestieDB).
-- Utilisé par GuideMap.lua pour tracer un chemin réaliste le long des axes principaux et contourner
-- les grands obstacles (lacs, crêtes montagneuses, gouffres) au lieu d'un trait droit à travers tout.

local _, ns = ...
local RoadGraph = {}
ns.RoadGraph = RoadGraph

-- Une route est jugée ~35 % moins coûteuse que le hors-piste (vitesse, moins de détours/monstres).
local ROAD_FACTOR = 0.65
-- En dessous de cette distance (en % de hauteur de carte) et sans obstacle, on va en ligne droite.
local MIN_ROAD_DIST = 7
-- La route doit coûter au moins 10 % de moins que la ligne droite : sinon, un crochet pour presque rien.
local ROAD_GAIN = 0.9
local DEFAULT_ASPECT = 1.5
local HUGE = math.huge

-- Format d'une zone :
--   nodes  : { { x, y }, ... }            (coordonnées 0-100 dans le repère WoW Forever)
--   edges  : { { i, j [, w] }, ... }      (liaisons bidirectionnelles entre indices de nodes)
--   blocks : { { x1, y1, x2, y2 }, ... }  (barrières optionnelles : lacs, crêtes, gouffres)
local GRAPHS = {
    -- Sombrivage (1439) : axe côtier Auberdine -> Ameth'Aran -> Bosquet des Anciens -> Orneval,
    -- antenne nord-est vers les Ruines de Mathystra / Balthule, crête montagneuse à l'est.
    [1439] = {
        nodes = {
            { 50.8, 17.5 }, -- 1  Nord / plage des Haut-nés
            { 54.9, 24.9 }, -- 2  Ruines nord-est (Balthule)
            { 47.0, 29.0 }, -- 3  Route nord vers Auberdine
            { 39.2, 41.8 }, -- 4  Entrée nord Auberdine
            { 37.7, 43.4 }, -- 5  Auberdine centre
            { 39.3, 45.0 }, -- 6  Sortie sud Auberdine
            { 40.3, 52.0 }, -- 7  Route sud (Bosquet / plage)
            { 40.4, 59.7 }, -- 8  Sentinelle Tysha (Ameth'Aran)
            { 42.6, 67.5 }, -- 9  Carrefour sud
            { 43.5, 76.3 }, -- 10 Bosquet des Anciens (Onu)
            { 44.5, 83.5 }, -- 11 Sortie sud vers Orneval
            { 45.9, 90.3 }, -- 12 Frontière d'Orneval (Aynasha)
            { 38.0, 86.0 }, -- 13 Piste du Glaive du Maître
        },
        edges = {
            { 1, 2 }, { 1, 3 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 },
            { 6, 7 }, { 7, 8 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 11, 12 },
            { 10, 13 }, { 11, 13 },
        },
        blocks = {
            -- Crête est entre Sombrivage et Gangrebois / chutes
            { 52.0, 35.0, 56.0, 85.0 },
        },
    },

    -- Forêt d'Elwynn (1429) : Grand Route (patrouille Antonio Perelli) + branche Comté-du-Nord.
    [1429] = {
        nodes = {
            { 28.1, 77.9 }, -- 1  Pont vers Marche de l'Ouest
            { 35.7, 75.9 }, -- 2  Route ouest
            { 38.1, 67.5 }, -- 3  Carrefour ouest
            { 42.6, 67.0 }, -- 4  Comté-de-l'Or
            { 43.9, 65.9 }, -- 5  Auberge / sortie est
            { 46.6, 69.5 }, -- 6  Route vers Comté-du-Nord
            { 48.0, 54.0 }, -- 7  Chemin de Comté-du-Nord
            { 48.5, 42.0 }, -- 8  Abbaye de Comté-du-Nord
            { 49.6, 71.0 }, -- 9  Ferme / carrefour sud
            { 57.8, 71.3 }, -- 10 Tour d'Azora
            { 64.6, 73.8 }, -- 11 Route est
            { 70.9, 71.1 }, -- 12 Camp de bûcherons d'Eastvale
            { 78.1, 73.0 }, -- 13 Frontière des Carmines
            { 42.0, 89.0 }, -- 14 Gué vers Bois de la Pénombre
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 9 },
            { 9, 10 }, { 10, 11 }, { 11, 12 }, { 12, 13 },
            { 4, 7 }, { 7, 8 },
            { 3, 14 }, { 9, 14 },
        },
    },

    -- Marche de l'Ouest (1436) : axe nord-sud Antonio Perelli + boucle Ruisselune / Colline des Sentinelles.
    [1436] = {
        nodes = {
            { 62.3, 17.3 }, -- 1  Pont d'Elwynn
            { 58.0, 22.1 }, -- 2  Route nord
            { 57.4, 29.1 }, -- 3  Nord de la Colline
            { 57.8, 36.4 }, -- 4  Approche Sentinelles
            { 57.8, 42.9 }, -- 5  Carrefour Sentinelles
            { 56.3, 47.5 }, -- 6  Colline des Sentinelles
            { 58.2, 50.0 }, -- 7  Route sud Sentinelles
            { 57.1, 58.0 }, -- 8  Carrefour vers l'est
            { 58.5, 66.0 }, -- 9  Route du sud-est
            { 61.9, 65.4 }, -- 10 Vers le pont de la Pénombre
            { 67.1, 62.9 }, -- 11 Frontière Bois de la Pénombre
            { 44.4, 26.9 }, -- 12 Piste nord-ouest
            { 41.2, 49.3 }, -- 13 Chemin vers Ruisselune
            { 43.0, 54.0 }, -- 14 Nord Ruisselune
            { 45.1, 69.3 }, -- 15 Ruisselune
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 },
            { 7, 8 }, { 8, 9 }, { 9, 10 }, { 10, 11 },
            { 6, 13 }, { 13, 14 }, { 14, 15 }, { 13, 12 }, { 12, 2 },
            { 8, 15 },
        },
    },

    -- Bois de la Pénombre (1431) : Grand Route ouest-est (Antonio Perelli / Stitches) jusqu'à Sombre-Comté.
    [1431] = {
        nodes = {
            { 7.6, 63.8 },  -- 1  Pont Marche de l'Ouest
            { 18.0, 56.0 }, -- 2  La colline des Corbeaux
            { 21.3, 60.2 }, -- 3  Route de la colline
            { 33.4, 60.4 }, -- 4  Sortie ouest du bois
            { 39.6, 63.0 }, -- 5  Carrefour vers le nord
            { 48.0, 66.2 }, -- 6  Route du sud
            { 60.0, 63.2 }, -- 7  Route vers Sombre-Comté
            { 71.4, 59.3 }, -- 8  Virage nord
            { 73.8, 45.6 }, -- 9  Sombre-Comté
            { 73.7, 29.1 }, -- 10 Route nord vers Elwynn
            { 81.6, 20.0 }, -- 11 Croisement est
            { 93.2, 12.3 }, -- 12 Frontière des Carmines
            { 32.3, 38.6 }, -- 13 Piste nord (cimetière)
            { 33.6, 47.9 }, -- 14 Jonction centrale ouest
        },
        edges = {
            { 1, 3 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 },
            { 7, 8 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 11, 12 },
            { 4, 14 }, { 14, 13 }, { 13, 9 },
        },
    },

    -- Les Carmines (1433, repère WoW Forever) : contournement du lac de Comté-du-Lac par le pont.
    [1433] = {
        nodes = {
            { 1.4, 91.3 },  -- 1  Entrée Bois de la Pénombre
            { 7.6, 80.7 },  -- 2  Route sud-ouest
            { 12.1, 69.9 }, -- 3  Les Trois-Chemins
            { 20.0, 71.5 }, -- 4  Approche sud du pont
            { 25.5, 59.4 }, -- 5  Auberge / maître de vol (Forever)
            { 26.8, 62.2 }, -- 6  Tête sud du pont
            { 26.4, 48.1 }, -- 7  Comté-du-Lac (nord du pont)
            { 24.9, 44.5 }, -- 8  Mairie de Comté-du-Lac
            { 36.0, 48.0 }, -- 9  Route est du lac
            { 50.0, 50.0 }, -- 10 Vers le donjon / colline est
            { 64.0, 56.0 }, -- 11 Route des montagnes
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 6 }, { 6, 5 }, { 6, 7 },
            { 7, 8 }, { 7, 9 }, { 9, 10 }, { 10, 11 },
        },
        blocks = {
            -- Lac de Comté-du-Lac (à l'est du pont) : oblige à repasser par le pont (26.4, 48.1 / 62.2).
            { 29.0, 52.0, 68.0, 58.0 },
        },
    },

    -- Loch Modan (1432) : route ouest (Greishan Ironstove) et route est (Thragomm), lac au centre.
    [1432] = {
        nodes = {
            { 25.6, 10.5 }, -- 1  Sortie nord (Dun Morogh)
            { 28.9, 28.9 }, -- 2  Route nord-ouest
            { 31.4, 45.3 }, -- 3  Entrée Thelsamar
            { 35.0, 48.0 }, -- 4  Thelsamar
            { 32.0, 52.8 }, -- 5  Sortie sud Thelsamar
            { 25.6, 67.4 }, -- 6  Route sud-ouest
            { 22.4, 77.3 }, -- 7  Sud-ouest / Terres ingrates
            { 46.5, 13.5 }, -- 8  Barrage de Pierre-de-Loch (nord)
            { 58.3, 17.6 }, -- 9  Nord-est du lac
            { 60.3, 26.4 }, -- 10 Route est haute
            { 64.4, 36.6 }, -- 11 Route est centre
            { 64.5, 47.7 }, -- 12 Camp des chasseurs (est)
            { 61.3, 59.9 }, -- 13 Route sud-est
            { 55.8, 66.7 }, -- 14 Sud du lac
            { 42.0, 72.0 }, -- 15 Jonction sud du lac
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 },
            { 1, 8 }, { 8, 9 }, { 9, 10 }, { 10, 11 }, { 11, 12 },
            { 12, 13 }, { 13, 14 }, { 14, 15 }, { 15, 6 },
        },
        blocks = {
            -- Le Loch : empêche de tracer à travers l'eau entre Thelsamar et la rive est.
            { 40.0, 26.0, 57.0, 59.0 },
        },
    },

    -- Les Paluns (1437) : axe Menethil -> carrefour -> Dun Algaz / Viaduc de Thandol.
    [1437] = {
        nodes = {
            { 9.5, 59.7 },  -- 1  Port de Menethil (vol)
            { 11.8, 58.0 }, -- 2  Porte de Menethil
            { 20.0, 56.0 }, -- 3  Route des marais
            { 31.0, 53.0 }, -- 4  Croisement central
            { 38.8, 52.4 }, -- 5  Site d'excavation Whelgar
            { 49.0, 48.0 }, -- 6  Pont vers le nord
            { 56.4, 40.4 }, -- 7  Route de l'est (Gardevert)
            { 50.0, 66.0 }, -- 8  Route sud (Dun Algaz)
            { 51.0, 78.0 }, -- 9  Tunnel de Dun Algaz
            { 50.5, 22.0 }, -- 10 Approche viaduc de Thandol
            { 50.0, 10.0 }, -- 11 Viaduc de Thandol (Arathi)
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 },
            { 6, 10 }, { 10, 11 }, { 4, 8 }, { 8, 9 },
        },
    },

    -- Orneval (1440) : grande route ouest-est jusqu'à Bois-Brisé + bifurcation vers Sombrivage.
    [1440] = {
        nodes = {
            { 17.9, 60.0 }, -- 1  Grève de Zoram / sud-ouest
            { 21.7, 53.3 }, -- 2  Route ouest
            { 27.0, 39.0 }, -- 3  Poste de Maestra
            { 29.0, 18.0 }, -- 4  Route nord vers Sombrivage
            { 34.4, 48.0 }, -- 5  Astranaar (vol)
            { 36.6, 49.6 }, -- 6  Sortie est Astranaar
            { 46.3, 64.9 }, -- 7  Route centrale sud
            { 53.0, 60.4 }, -- 8  Croisement est
            { 65.0, 56.0 }, -- 9  Approche Poste de Bois-Brisé
            { 73.0, 61.0 }, -- 10 Poste de Bois-Brisé
            { 81.7, 53.7 }, -- 11 Route de Satyrnaar
            { 88.2, 49.5 }, -- 12 Vers Azshara
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 3, 5 }, { 5, 6 }, { 6, 7 },
            { 7, 8 }, { 8, 9 }, { 9, 10 }, { 9, 11 }, { 11, 12 },
        },
    },

    -- Contreforts de Hautebrande (1424) : axes Southshore / Moulin-de-Tarren / Arathi (courrier Réprouvé & Zixil).
    [1424] = {
        nodes = {
            { 50.4, 55.4 }, -- 1  Austrivage (Southshore)
            { 51.0, 44.3 }, -- 2  Route nord d'Austrivage
            { 54.4, 34.7 }, -- 3  Carrefour Champs de Hautebrande
            { 56.5, 31.8 }, -- 4  Route vers Moulin-de-Tarren
            { 56.4, 19.7 }, -- 5  Moulin-de-Tarren
            { 62.0, 20.4 }, -- 6  Sortie nord-est
            { 63.3, 41.8 }, -- 7  Route est
            { 73.5, 49.2 }, -- 8  Vers les Hautes-terres Arathies
            { 82.6, 57.6 }, -- 9  Frontière Arathi
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 },
            { 3, 7 }, { 4, 7 }, { 7, 8 }, { 8, 9 },
        },
    },

    -- Vallée de Strangleronce (1434) : grande artère nord-sud (patrouille Samantha Swifthoof).
    [1434] = {
        nodes = {
            { 41.1, 4.1 },  -- 1  Frontière Bois de la Pénombre
            { 38.0, 10.0 }, -- 2  Camp des Rebelles
            { 35.9, 18.0 }, -- 3  Expédition de Nesingwary
            { 37.2, 21.9 }, -- 4  Route des collines
            { 41.1, 31.0 }, -- 5  Route centrale nord
            { 38.5, 42.5 }, -- 6  Approche Grom'gol
            { 37.5, 47.8 }, -- 7  Carrefour sud Grom'gol
            { 32.9, 59.0 }, -- 8  Arène de Gurubashi
            { 30.8, 72.0 }, -- 9  Route de Baie-du-Butin
            { 27.5, 76.5 }, -- 10 Entrée de Baie-du-Butin
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 },
            { 6, 7 }, { 7, 8 }, { 8, 9 }, { 9, 10 },
        },
    },

    -- Hautes-terres Arathies (1417) : axe Hautebrande -> Refuge -> Viaduc / Trépas-d'Orgrim.
    [1417] = {
        nodes = {
            { 20.0, 29.4 }, -- 1  Entrée Hautebrande
            { 22.9, 39.4 }, -- 2  Route ouest
            { 26.6, 49.2 }, -- 3  Carrefour Donjon de Stromgarde
            { 35.6, 52.5 }, -- 4  Route centrale
            { 43.8, 56.4 }, -- 5  Carrefour du Refuge de la Pointe
            { 46.0, 47.0 }, -- 6  Refuge de la Pointe
            { 51.2, 60.5 }, -- 7  Route vers le Viaduc
            { 58.7, 63.1 }, -- 8  Carrefour est
            { 45.5, 82.0 }, -- 9  Route du Viaduc de Thandol
            { 65.0, 34.0 }, -- 10 Route nord-est (Trépas-d'Orgrim)
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 },
            { 5, 7 }, { 7, 8 }, { 5, 9 }, { 6, 10 }, { 8, 10 },
        },
    },

    -- Hinterlands (1425) : Nid-de-l'Aigle -> plateau central -> côte / Jintha'Alor.
    [1425] = {
        nodes = {
            { 9.8, 44.5 },  -- 1  Nid-de-l'Aigle (vol)
            { 14.8, 44.6 }, -- 2  Sortie Nid-de-l'Aigle
            { 26.9, 48.6 }, -- 3  Camp central (Rhapsody)
            { 38.2, 50.0 }, -- 4  Carrefour central
            { 47.9, 54.0 }, -- 5  Approche Jintha'Alor
            { 53.4, 67.1 }, -- 6  Sud Jintha'Alor
            { 64.0, 56.0 }, -- 7  Descente vers la côte
            { 77.0, 76.0 }, -- 8  Village des Vengebroche / côte
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 },
            { 5, 7 }, { 7, 8 }, { 6, 8 },
        },
    },

    -- Gorge des Vents brûlants (1427) : contournement du Chaudron (gouffre central).
    [1427] = {
        nodes = {
            { 38.0, 30.8 }, -- 1  Halte du Thorium
            { 28.0, 42.0 }, -- 2  Bord ouest
            { 27.0, 62.0 }, -- 3  Sud-ouest (route Rochenoire)
            { 48.6, 63.3 }, -- 4  Sud du Chaudron
            { 63.9, 61.0 }, -- 5  Sud-est (Dorius)
            { 66.4, 39.0 }, -- 6  Bord est
            { 54.0, 30.0 }, -- 7  Bord nord
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 1 },
        },
        blocks = {
            -- Le Chaudron : gouffre central infranchissable en ligne droite.
            { 35.0, 42.0, 58.0, 56.0 },
        },
    },

    -- Tanaris (1446) : étoile autour de Gadgetzan vers la côte est et le désert sud.
    [1446] = {
        nodes = {
            { 51.6, 27.8 }, -- 1  Gadgetzan
            { 52.5, 36.0 }, -- 2  Sortie sud Gadgetzan
            { 51.5, 48.0 }, -- 3  Route centrale du désert
            { 41.0, 55.0 }, -- 4  Route ouest (Zul'Farrak / Un'Goro)
            { 28.0, 54.0 }, -- 5  Entrée du Cratère d'Un'Goro
            { 64.0, 45.0 }, -- 6  Piste de Port Gentepression
            { 67.0, 23.0 }, -- 7  Port Gentepression
            { 52.0, 68.0 }, -- 8  Route sud (Sandsorrow / Uldum)
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 },
            { 1, 6 }, { 6, 7 }, { 3, 6 }, { 3, 8 },
        },
    },

    -- Cratère d'Un'Goro (1449) : anneau autour de la Crête de la Fournaise.
    [1449] = {
        nodes = {
            { 44.0, 8.0 },  -- 1  Refuge de Marshal
            { 34.5, 41.1 }, -- 2  Route ouest
            { 38.2, 57.5 }, -- 3  Sud-ouest
            { 44.7, 85.0 }, -- 4  Sud
            { 58.0, 72.0 }, -- 5  Sud-est
            { 64.0, 48.0 }, -- 6  Est
            { 60.0, 22.0 }, -- 7  Nord-est
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 7 }, { 7, 1 },
        },
        blocks = {
            -- Pic de la Fournaise au centre.
            { 45.0, 42.0, 56.0, 58.0 },
        },
    },

    -- Maleterres de l'Est (1423) : axe est-ouest (patrouille Demetria / Gish).
    [1423] = {
        nodes = {
            { 28.7, 22.1 }, -- 1  Nord-ouest (route Stratholme)
            { 48.2, 28.0 }, -- 2  Nord central
            { 51.6, 30.9 }, -- 3  Croisement Stratholme
            { 54.9, 53.6 }, -- 4  Croisement de Corin
            { 65.9, 69.2 }, -- 5  Route vers la Chapelle
            { 75.5, 53.5 }, -- 6  Chapelle de l'Espoir de Lumière
            { 47.4, 40.4 }, -- 7  Route ouest de Corin
        },
        edges = {
            { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 },
            { 4, 7 }, { 7, 2 },
        },
    },
}

-- Adjacence précalculée par zone.
local adjCache = {}

local function getAspect(mapID)
    local size = ns.MapYards and ns.MapYards(mapID)
    return (size and size.h and size.h > 0 and size.w / size.h) or DEFAULT_ASPECT
end

local function dist(ax, ay, bx, by, aspect)
    local dx, dy = (bx - ax) * aspect, by - ay
    return math.sqrt(dx * dx + dy * dy)
end

local function orient(ax, ay, bx, by, cx, cy)
    return (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
end

local function crosses(ax, ay, bx, by, cx, cy, dx, dy)
    local o1 = orient(ax, ay, bx, by, cx, cy)
    local o2 = orient(ax, ay, bx, by, dx, dy)
    local o3 = orient(cx, cy, dx, dy, ax, ay)
    local o4 = orient(cx, cy, dx, dy, bx, by)
    return (o1 > 0 and o2 < 0 or o1 < 0 and o2 > 0) and (o3 > 0 and o4 < 0 or o3 < 0 and o4 > 0)
end

local function isBlocked(zone, ax, ay, bx, by)
    local blocks = zone.blocks
    if not blocks then return false end
    for i = 1, #blocks do
        local b = blocks[i]
        if crosses(ax, ay, bx, by, b[1], b[2], b[3], b[4]) then return true end
    end
    return false
end

local function getAdj(mapID, zone)
    if adjCache[mapID] then return adjCache[mapID] end
    local adj = {}
    for i = 1, #zone.nodes do adj[i] = {} end
    for i = 1, #zone.edges do
        local e = zone.edges[i]
        local a, b, w = e[1], e[2], e[3] or 1
        if zone.nodes[a] and zone.nodes[b] then
            table.insert(adj[a], { to = b, w = w })
            table.insert(adj[b], { to = a, w = w })
        end
    end
    adjCache[mapID] = adj
    return adj
end

-- Où quitter le hors-piste pour la route (et l'inverse) : pour chaque nœud, le moins cher entre y aller tout
-- droit et rejoindre d'abord une de ses routes au point le plus proche. Rend cost[nœud], via[nœud] (ce point,
-- ou nil) et la liste des entrées { edge, x, y, d } pour les trajets qui restent sur un seul tronçon.
local function ramps(zone, x, y, aspect)
    local nodes, cost, via, entries = zone.nodes, {}, {}, {}
    for i = 1, #nodes do
        local n = nodes[i]
        cost[i] = isBlocked(zone, x, y, n[1], n[2]) and HUGE or dist(x, y, n[1], n[2], aspect)
    end
    for i = 1, #zone.edges do
        local edge = zone.edges[i]
        local a, b, w = nodes[edge[1]], nodes[edge[2]], (edge[3] or 1) * ROAD_FACTOR
        local ex, ey = (b[1] - a[1]) * aspect, b[2] - a[2]
        local t = (((x - a[1]) * aspect) * ex + (y - a[2]) * ey) / math.max(ex * ex + ey * ey, 1e-6)
        if t > 0 and t < 1 then
            local px, py = a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
            if not isBlocked(zone, x, y, px, py) then
                local d = dist(x, y, px, py, aspect)
                local entry = { edge = i, x = px, y = py, d = d }
                entries[#entries + 1] = entry
                for side = 1, 2 do
                    local node = edge[side]
                    local total = d + dist(px, py, nodes[node][1], nodes[node][2], aspect) * w
                    if total < cost[node] then cost[node], via[node] = total, entry end
                end
            end
        end
    end
    return cost, via, entries
end

-- Le moins cher par la route : coût et points intermédiaires (Dijkstra depuis toutes les entrées à la fois ;
-- une zone a une quinzaine de nœuds). Rend HUGE si aucune entrée n'est accessible.
local function byRoad(mapID, zone, fromX, fromY, toX, toY, aspect)
    local nodes, adj = zone.nodes, getAdj(mapID, zone)
    local cost, viaIn, entriesIn = ramps(zone, fromX, fromY, aspect)
    local exit, viaOut, entriesOut = ramps(zone, toX, toY, aspect)
    local best, bestNode, points = HUGE, nil, nil
    for _, a in ipairs(entriesIn) do
        for _, b in ipairs(entriesOut) do
            if a.edge == b.edge then
                local total = a.d + b.d + dist(a.x, a.y, b.x, b.y, aspect) * (zone.edges[a.edge][3] or 1) * ROAD_FACTOR
                if total < best then best, points = total, { a, b } end
            end
        end
    end
    local came, closed = {}, {}
    while true do
        local cur, curCost = nil, best
        for i = 1, #nodes do
            if not closed[i] and cost[i] < curCost then cur, curCost = i, cost[i] end
        end
        if not cur then break end
        closed[cur] = true
        if curCost + exit[cur] < best then best, bestNode = curCost + exit[cur], cur end
        for _, edge in ipairs(adj[cur]) do
            local a, b = nodes[cur], nodes[edge.to]
            local total = curCost + dist(a[1], a[2], b[1], b[2], aspect) * ROAD_FACTOR * edge.w
            if total < cost[edge.to] then cost[edge.to], came[edge.to], viaIn[edge.to] = total, cur, nil end
        end
    end
    if not bestNode then return best, points end
    points = {}
    if viaOut[bestNode] then points[1] = viaOut[bestNode] end
    local node = bestNode
    while node do
        table.insert(points, 1, { x = nodes[node][1], y = nodes[node][2] })
        if not came[node] and viaIn[node] then table.insert(points, 1, viaIn[node]) end
        node = came[node]
    end
    return best, points
end

function RoadGraph.HasZone(mapID)
    return GRAPHS[mapID] ~= nil
end

function RoadGraph.Count()
    local zones, nodes = 0, 0
    for _, z in pairs(GRAPHS) do
        zones = zones + 1
        nodes = nodes + #z.nodes
    end
    return zones, nodes
end

-- Renvoie une polyligne { { x, y }, ... } de (fromX, fromY) à (toX, toY) sur la carte mapID.
-- Suit le réseau routier quand il est avantageux ou qu'un obstacle coupe le segment direct.
function RoadGraph.FindPath(mapID, fromX, fromY, toX, toY)
    local direct = { { x = fromX, y = fromY }, { x = toX, y = toY } }
    local zone = mapID and GRAPHS[mapID]
    if not zone or not fromX or not fromY or not toX or not toY then return direct end
    local aspect = getAspect(mapID)
    local dDirect = dist(fromX, fromY, toX, toY, aspect)
    local blocked = isBlocked(zone, fromX, fromY, toX, toY)
    if not blocked and dDirect < MIN_ROAD_DIST then return direct end
    local cost, points = byRoad(mapID, zone, fromX, fromY, toX, toY, aspect)
    if not points or (not blocked and cost >= dDirect * ROAD_GAIN) then return direct end
    local pts = { { x = fromX, y = fromY } }
    for _, p in ipairs(points) do
        local prev = pts[#pts]
        if dist(prev.x, prev.y, p.x, p.y, aspect) > 0.5 then pts[#pts + 1] = { x = p.x, y = p.y } end
    end
    local prev = pts[#pts]
    if #pts > 1 and dist(prev.x, prev.y, toX, toY, aspect) <= 0.5 then
        prev.x, prev.y = toX, toY
    else
        pts[#pts + 1] = { x = toX, y = toY }
    end
    return pts
end

-- Ce qu'il faut vraiment marcher entre deux points d'une carte (même unité que ns.Gap) : la ligne droite,
-- ou le détour quand un lac ou une crête la coupe.
function RoadGraph.Walk(mapID, fromX, fromY, toX, toY)
    local zone = GRAPHS[mapID]
    if zone and isBlocked(zone, fromX, fromY, toX, toY) then
        return RoadGraph.Length(RoadGraph.FindPath(mapID, fromX, fromY, toX, toY), mapID)
    end
    return dist(fromX, fromY, toX, toY, getAspect(mapID))
end

-- Longueur d'une polyligne en unités % hauteur de carte (pratique pour les tests).
function RoadGraph.Length(pts, mapID)
    local aspect = getAspect(mapID)
    local total = 0
    for i = 1, #pts - 1 do
        total = total + dist(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, aspect)
    end
    return total
end
