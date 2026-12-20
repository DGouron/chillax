-- Chillax : chaînes de Fin de jeu Forever (#2) — rédaction française originale.
-- Contient uniquement des IDs factuels de quêtes/objets et des intitulés concis en français.

local _, ns = ...

ns.ENDGAME_CHAINS = {
    -- Accès raids (Alliance & Horde)
    { id = "onyxia-attunement-a", kind = "acces", faction = "Alliance", title = "Accès Onyxia (Alliance)", steps = {
        { id = "ony-a-1", label = "Menace des dragonnets — Steppes ardentes", quetes = { 4182 } },
        { id = "ony-a-2", label = "Les vrais maîtres (chaîne Carmines / Hurlevent)", quetes = { 4183, 4184, 4185, 4186, 4223, 4224 } },
        { id = "ony-a-3", label = "La note froissée (BRD)", quetes = { 4241, 4242, 4264, 4282 } },
        { id = "ony-a-4", label = "Sauver le maréchal Windsor (BRD)", quetes = { 4322, 6402, 6403 } },
        { id = "ony-a-5", label = "Le sang du grand dragon (UBRS)", quetes = { 6501, 6502 }, items = { { id = 16309, qte = 1, nom = "Amulette drakefeu" } } },
    } },
    { id = "onyxia-attunement-h", kind = "acces", faction = "Horde", title = "Accès Onyxia (Horde)", steps = {
        { id = "ony-h-1", label = "Ordres du chef de guerre (LBRS)", quetes = { 4903 } },
        { id = "ony-h-2", label = "La mission d'Eitrigg et la volonté de Thrall", quetes = { 4941, 4974 } },
        { id = "ony-h-3", label = "Pour la Horde ! (tuer Rend Main-noire à UBRS)", quetes = { 4975, 6566, 6567 } },
        { id = "ony-h-4", label = "L'épreuve des crânes (4 dragons mondiaux)", quetes = { 6568, 6569, 6570, 6582, 6583, 6584, 6585 } },
        { id = "ony-h-5", label = "Sang de champion noir (UBRS)", quetes = { 6601, 6602 }, items = { { id = 16309, qte = 1, nom = "Amulette drakefeu" } } },
    } },
    { id = "molten-core-attunement", kind = "acces", title = "Accès Cœur du Magma", steps = {
        { id = "mc-1", label = "Prendre la quête auprès de Lothos (Mont Rochenoire)", quetes = { 7848 } },
        { id = "mc-2", label = "Récupérer un Fragment du noyau près du portail dans BRD", items = { { id = 18412, qte = 1, nom = "Fragment du noyau" } } },
        { id = "mc-3", label = "Rendre le fragment à Lothos pour débloquer le téléporteur", quetes = { 7848 } },
    } },
    { id = "blackwing-lair-attunement", kind = "acces", title = "Accès Repaire de l'Aile noire", steps = {
        { id = "bwl-1", label = "Looter la Lettre de l'intendant (Mont Rochenoire)", items = { { id = 18987, qte = 1, nom = "Ordres de Main-noire" } } },
        { id = "bwl-2", label = "Toucher l'Orbe de commandement après Drakkisath (UBRS)", quetes = { 7761 } },
    } },
    { id = "naxxramas-attunement", kind = "acces", title = "Accès Naxxramas", steps = {
        { id = "naxx-1", label = "La citadelle de l'effroi (Chapelle de l'Espoir)", quetes = { 9121, 9122, 9123 } },
        { id = "naxx-2", label = "Rassembler cristaux des arcanes, barreaux de thorium et or selon la réputation", items = { { id = 12363, qte = 5, nom = "Cristal des arcanes" }, { id = 12359, qte = 10, nom = "Barre de thorium" } } },
    } },
    { id = "demon-fall-canyon-attunement", kind = "acces", title = "Accès Canyon de la Malechute (Forever)", steps = {
        { id = "dfc-1", label = "Accomplir la quête d'accès du Canyon de la Malechute", quetes = { 84426 } },
    } },

    -- Clés de donjon
    { id = "upper-blackrock-spire-key", kind = "cle", title = "Clé Pic Rochenoire supérieur (UBRS)", steps = {
        { id = "ubrs-1", label = "Obtenir le Sceau d'ascension non scellé (LBRS)", items = { { id = 12336, qte = 1, nom = "Gemme d'Omokk" }, { id = 12335, qte = 1, nom = "Gemme de Vosh'gajin" }, { id = 12337, qte = 1, nom = "Gemme de Voone" } } },
        { id = "ubrs-2", label = "Forger le Sceau auprès de Vaelan (LBRS)", quetes = { 4742, 4743 } },
        { id = "ubrs-3", label = "Utiliser l'Orbe de contrôle draconique sur Emberstrife", items = { { id = 12344, qte = 1, nom = "Sceau d'ascension" } } },
    } },
    { id = "scholomance-key-a", kind = "cle", faction = "Alliance", title = "Clé de Scholomance (Alliance)", steps = {
        { id = "scholo-a-1", label = "L'appel aux armes : les Maleterres (Camp du Noroît)", quetes = { 5092, 5097 } },
        { id = "scholo-a-2", label = "Chaîne de Caer Darrow et Scholomance", quetes = { 5533, 5537, 5538, 5801, 5803, 5505 } },
        { id = "scholo-a-3", label = "Forger la Clé squelette à la terrasse d'Un'Goro", quetes = { 5511 }, items = { { id = 13704, qte = 1, nom = "Clé squelette" } } },
    } },
    { id = "scholomance-key-h", kind = "cle", faction = "Horde", title = "Clé de Scholomance (Horde)", steps = {
        { id = "scholo-h-1", label = "L'appel aux armes : les Maleterres (Le Rempart)", quetes = { 5096, 5098 } },
        { id = "scholo-h-2", label = "Chaîne d'Andorhal et Scholomance", quetes = { 5533, 5537, 5538, 5802, 5804, 5511 } },
        { id = "scholo-h-3", label = "Obtenir la Clé squelette", items = { { id = 13704, qte = 1, nom = "Clé squelette" } } },
    } },
    { id = "blackrock-depths-key", kind = "cle", title = "Clé des Profondeurs de Rochenoire (BRD)", steps = {
        { id = "brd-1", label = "En fantôme devant l'entrée : prendre la quête chez Franclorn", quetes = { 3801, 3802 } },
        { id = "brd-2", label = "Tuer Fineous Sombrevire et forger la Clé ombrefer à l'Enclume sombre", items = { { id = 11000, qte = 1, nom = "Clé ombrefer" } } },
    } },
    { id = "dire-maul-key", kind = "cle", title = "Clé de Hache-Tripes (Clé en croissant)", steps = {
        { id = "dm-1", label = "Poursuivre Pusillin dans Hache-Tripes Est et looter la clé", items = { { id = 18249, qte = 1, nom = "Clé en croissant" } } },
    } },

    -- Set T0.5 Soulforge (Paladin Alliance)
    { id = "t05-part-1-bracers", kind = "t05", faction = "Alliance", classe = "PALADIN", title = "T0.5 Soulforge · Partie 1 : Brassards", steps = {
        { id = "sf-1-1", label = "Obtenir les Brassards de Lumeforge (Stratholme / HV)", items = { { id = 16722, qte = 1, nom = "Brassards de Lumeforge" } } },
        { id = "sf-1-2", label = "S'équiper et lancer l'amélioration auprès de Deliana (Forgefer)", quetes = { 8905, 8906, 8907, 8908, 8909, 8910, 8911, 8912 } },
    } },
    { id = "t05-part-2-belt-gloves", kind = "t05", faction = "Alliance", classe = "PALADIN", title = "T0.5 Soulforge · Partie 2 : Ceinture & Gants", steps = {
        { id = "sf-2-1", label = "Obtenir la Ceinture et les Gantelets de Lumeforge", items = { { id = 16723, qte = 1, nom = "Ceinture de Lumeforge" }, { id = 16724, qte = 1, nom = "Gantelets de Lumeforge" } } },
        { id = "sf-2-2", label = "Chaîne des composants et esprits (Silithus / Hache-Tripes / LBRS)", quetes = { 8921, 8922, 8923, 8924, 8925, 8926, 8927, 8928 } },
    } },
    { id = "t05-part-3-pants-shoulders-boots", kind = "t05", faction = "Alliance", classe = "PALADIN", title = "T0.5 Soulforge · Partie 3 : Jambières, Épaules & Bottes", steps = {
        { id = "sf-3-1", label = "Obtenir Cuissards, Spallières et Bottes de Lumeforge", items = { { id = 16728, qte = 1, nom = "Cuissards de Lumeforge" }, { id = 16729, qte = 1, nom = "Spallières de Lumeforge" }, { id = 16725, qte = 1, nom = "Bottes de Lumeforge" } } },
        { id = "sf-3-2", label = "Défi chronométré de Stratholme (45 min) et quêtes associées", quetes = { 8945, 8946, 8947, 8948, 8949, 8950 } },
    } },
    { id = "t05-part-4-helm-chest", kind = "t05", faction = "Alliance", classe = "PALADIN", title = "T0.5 Soulforge · Partie 4 : Casque & Torse", steps = {
        { id = "sf-4-1", label = "Obtenir le Heaume et la Cuirasse de Lumeforge", items = { { id = 16727, qte = 1, nom = "Heaume de Lumeforge" }, { id = 16726, qte = 1, nom = "Cuirasse de Lumeforge" } } },
        { id = "sf-4-2", label = "Invoquer et vaincre le Seigneur Valthalak (UBRS)", quetes = { 8960, 8961, 8962, 8963, 8964, 8965, 8966 } },
    } },
}
