// FICHIER GÉNÉRÉ par tools/sync_specs.py depuis data/specs/weights.json.
// Ne pas éditer à la main : modifier data/specs/weights.json puis relancer tools/sync_specs.py.

export interface SpecWeightsData {
  defaultSpec: Record<string, string>;
  specLabels: Record<string, { fr: string; en: string }>;
  specAliases: Record<string, string>;
  gearPort: Record<string, string[]>;
  statAliases: Record<string, string>;
  weights: Record<string, Record<string, Record<string, number>>>;
}

export const SPEC_WEIGHTS: SpecWeightsData = {
  "defaultSpec": {
    "PALADIN": "protection",
    "PRIEST": "shadow",
    "WARRIOR": "arms",
    "MAGE": "frost",
    "HUNTER": "beastmastery",
    "ROGUE": "combat",
    "WARLOCK": "affliction",
    "DRUID": "feral",
    "SHAMAN": "enhancement"
  },
  "specLabels": {
    "protection": {
      "fr": "Protection",
      "en": "Protection"
    },
    "retribution": {
      "fr": "Vindicte",
      "en": "Retribution"
    },
    "holy": {
      "fr": "Sacré",
      "en": "Holy"
    },
    "shadow": {
      "fr": "Ombre",
      "en": "Shadow"
    },
    "discipline": {
      "fr": "Discipline",
      "en": "Discipline"
    },
    "frost": {
      "fr": "Givre",
      "en": "Frost"
    },
    "fire": {
      "fr": "Feu",
      "en": "Fire"
    },
    "arcane": {
      "fr": "Arcanes",
      "en": "Arcane"
    },
    "arms": {
      "fr": "Armes",
      "en": "Arms"
    },
    "fury": {
      "fr": "Fureur",
      "en": "Fury"
    },
    "beastmastery": {
      "fr": "Maîtrise des bêtes",
      "en": "Beast Mastery"
    },
    "marksmanship": {
      "fr": "Précision",
      "en": "Marksmanship"
    },
    "survival": {
      "fr": "Survie",
      "en": "Survival"
    },
    "combat": {
      "fr": "Combat",
      "en": "Combat"
    },
    "assassination": {
      "fr": "Assassinat",
      "en": "Assassination"
    },
    "subtlety": {
      "fr": "Finesse",
      "en": "Subtlety"
    },
    "affliction": {
      "fr": "Affliction",
      "en": "Affliction"
    },
    "demonology": {
      "fr": "Démonologie",
      "en": "Demonology"
    },
    "destruction": {
      "fr": "Destruction",
      "en": "Destruction"
    },
    "feral": {
      "fr": "Farouche",
      "en": "Feral"
    },
    "balance": {
      "fr": "Équilibre",
      "en": "Balance"
    },
    "restoration": {
      "fr": "Restauration",
      "en": "Restoration"
    },
    "enhancement": {
      "fr": "Amélioration",
      "en": "Enhancement"
    },
    "elemental": {
      "fr": "Élémentaire",
      "en": "Elemental"
    }
  },
  "specAliases": {
    "prot": "protection",
    "tank": "protection",
    "vindicte": "retribution",
    "ret": "retribution",
    "sacre": "holy",
    "sacré": "holy",
    "heal": "holy",
    "soins": "holy",
    "ombre": "shadow",
    "sp": "shadow",
    "disc": "discipline",
    "givre": "frost",
    "feu": "fire",
    "arcanes": "arcane",
    "armes": "arms",
    "fureur": "fury",
    "bm": "beastmastery",
    "betes": "beastmastery",
    "bêtes": "beastmastery",
    "mm": "marksmanship",
    "precision": "marksmanship",
    "précision": "marksmanship",
    "survie": "survival",
    "assa": "assassination",
    "assassinat": "assassination",
    "finesse": "subtlety",
    "sub": "subtlety",
    "affli": "affliction",
    "demo": "demonology",
    "démono": "demonology",
    "destru": "destruction",
    "farouche": "feral",
    "equilibre": "balance",
    "équilibre": "balance",
    "resto": "restoration",
    "restauration": "restoration",
    "amelio": "enhancement",
    "amélioration": "enhancement",
    "elem": "elemental",
    "élémentaire": "elemental"
  },
  "gearPort": {
    "Bouclier": [
      "PALADIN",
      "WARRIOR",
      "SHAMAN"
    ],
    "Shield": [
      "PALADIN",
      "WARRIOR",
      "SHAMAN"
    ],
    "Arc": [
      "WARRIOR",
      "HUNTER",
      "ROGUE"
    ],
    "Bow": [
      "WARRIOR",
      "HUNTER",
      "ROGUE"
    ],
    "Plaque": [
      "PALADIN",
      "WARRIOR"
    ],
    "Plate": [
      "PALADIN",
      "WARRIOR"
    ],
    "Mailles": [
      "PALADIN",
      "WARRIOR",
      "HUNTER",
      "SHAMAN"
    ],
    "Mail": [
      "PALADIN",
      "WARRIOR",
      "HUNTER",
      "SHAMAN"
    ],
    "Cuir": [
      "DRUID",
      "ROGUE",
      "HUNTER",
      "SHAMAN",
      "PALADIN",
      "WARRIOR"
    ],
    "Leather": [
      "DRUID",
      "ROGUE",
      "HUNTER",
      "SHAMAN",
      "PALADIN",
      "WARRIOR"
    ]
  },
  "statAliases": {
    "défense": "defense",
    "defense": "defense",
    "endurance": "stamina",
    "stamina": "stamina",
    "bouclier": "shield",
    "shield": "shield",
    "bloquer": "block",
    "block": "block",
    "block value": "block",
    "force": "strength",
    "strength": "strength",
    "agilité": "agility",
    "agilite": "agility",
    "agility": "agility",
    "armure": "armor",
    "armor": "armor",
    "intelligence": "intellect",
    "intellect": "intellect",
    "esprit": "spirit",
    "spirit": "spirit",
    "soins": "healing",
    "healing": "healing",
    "puissance des sorts": "spell_power",
    "spell power": "spell_power",
    "dégâts des sorts": "spell_power",
    "degats des sorts": "spell_power",
    "spell damage": "spell_power",
    "dégâts d'ombre": "shadow_power",
    "degats d'ombre": "shadow_power",
    "shadow damage": "shadow_power",
    "shadow power": "shadow_power",
    "dégâts du sacré": "holy_power",
    "degats du sacre": "holy_power",
    "holy damage": "holy_power",
    "dégâts de feu": "fire_power",
    "degats de feu": "fire_power",
    "fire damage": "fire_power",
    "dégâts de givre": "frost_power",
    "degats de givre": "frost_power",
    "frost damage": "frost_power",
    "dégâts de nature": "nature_power",
    "degats de nature": "nature_power",
    "nature damage": "nature_power",
    "toucher des sorts": "spell_hit",
    "spell hit": "spell_hit",
    "critique des sorts": "spell_crit",
    "spell crit": "spell_crit",
    "toucher": "hit",
    "hit": "hit",
    "critique": "crit",
    "crit": "crit",
    "mp5": "mp5",
    "mana": "mp5",
    "dps": "dps"
  },
  "weights": {
    "PALADIN": {
      "protection": {
        "defense": 3,
        "stamina": 2,
        "shield": 20,
        "strength": 1.5,
        "block": 0.3,
        "agility": 0.5,
        "armor": 0.01
      },
      "retribution": {
        "strength": 2.5,
        "agility": 1.5,
        "crit": 18,
        "hit": 16,
        "stamina": 1.2,
        "intellect": 0.6,
        "spell_power": 0.6,
        "dps": 2
      },
      "holy": {
        "intellect": 2,
        "healing": 1.8,
        "mp5": 2.5,
        "spirit": 1.4,
        "spell_crit": 14,
        "stamina": 0.8,
        "shield": 6
      }
    },
    "PRIEST": {
      "shadow": {
        "spell_power": 2.4,
        "shadow_power": 2.6,
        "intellect": 2.0,
        "spirit": 1.8,
        "stamina": 1.0,
        "spell_hit": 14,
        "spell_crit": 10,
        "healing": 0.6,
        "mp5": 1.5
      },
      "holy": {
        "healing": 2.2,
        "intellect": 2.0,
        "spirit": 2.0,
        "mp5": 2.5,
        "spell_power": 1.0,
        "stamina": 0.8,
        "spell_crit": 12
      },
      "discipline": {
        "intellect": 2.2,
        "spirit": 2.0,
        "healing": 1.8,
        "spell_power": 1.5,
        "mp5": 2.2,
        "stamina": 1.0,
        "spell_hit": 8
      }
    },
    "WARRIOR": {
      "arms": {
        "strength": 2.6,
        "agility": 1.4,
        "stamina": 1.5,
        "crit": 18,
        "hit": 16,
        "dps": 2.2
      },
      "fury": {
        "strength": 2.4,
        "agility": 1.6,
        "stamina": 1.2,
        "crit": 20,
        "hit": 18,
        "dps": 2.4
      },
      "protection": {
        "defense": 3,
        "stamina": 2.2,
        "shield": 18,
        "strength": 1.5,
        "block": 0.4,
        "agility": 0.8,
        "armor": 0.01
      }
    },
    "MAGE": {
      "frost": {
        "spell_power": 2.3,
        "frost_power": 2.5,
        "intellect": 2.0,
        "spirit": 1.2,
        "stamina": 0.9,
        "spell_hit": 14,
        "spell_crit": 12
      },
      "fire": {
        "spell_power": 2.2,
        "fire_power": 2.5,
        "intellect": 2.0,
        "spirit": 1.0,
        "stamina": 0.8,
        "spell_hit": 14,
        "spell_crit": 16
      },
      "arcane": {
        "spell_power": 2.2,
        "intellect": 2.4,
        "spirit": 1.4,
        "mp5": 1.8,
        "stamina": 0.8,
        "spell_hit": 12,
        "spell_crit": 14
      }
    },
    "HUNTER": {
      "beastmastery": {
        "agility": 2.5,
        "stamina": 1.3,
        "intellect": 0.9,
        "crit": 16,
        "hit": 14,
        "dps": 2.4
      },
      "marksmanship": {
        "agility": 2.6,
        "stamina": 1.1,
        "intellect": 1.0,
        "crit": 18,
        "hit": 16,
        "dps": 2.6
      },
      "survival": {
        "agility": 2.4,
        "stamina": 1.6,
        "intellect": 0.8,
        "crit": 15,
        "hit": 14,
        "dps": 2.1
      }
    },
    "ROGUE": {
      "combat": {
        "agility": 2.5,
        "strength": 1.3,
        "stamina": 1.2,
        "crit": 18,
        "hit": 20,
        "dps": 2.5
      },
      "assassination": {
        "agility": 2.6,
        "strength": 1.1,
        "stamina": 1.1,
        "crit": 20,
        "hit": 18,
        "dps": 2.3
      },
      "subtlety": {
        "agility": 2.5,
        "strength": 1.2,
        "stamina": 1.3,
        "crit": 18,
        "hit": 16,
        "dps": 2.2
      }
    },
    "WARLOCK": {
      "affliction": {
        "spell_power": 2.4,
        "shadow_power": 2.6,
        "stamina": 1.8,
        "intellect": 1.8,
        "spirit": 1.2,
        "spell_hit": 15,
        "spell_crit": 10
      },
      "demonology": {
        "spell_power": 2.1,
        "shadow_power": 2.0,
        "stamina": 2.2,
        "intellect": 1.8,
        "spirit": 1.3,
        "spell_hit": 12,
        "spell_crit": 10
      },
      "destruction": {
        "spell_power": 2.4,
        "fire_power": 2.4,
        "shadow_power": 2.2,
        "stamina": 1.5,
        "intellect": 1.9,
        "spell_hit": 16,
        "spell_crit": 16
      }
    },
    "DRUID": {
      "feral": {
        "agility": 2.4,
        "strength": 2.0,
        "stamina": 1.8,
        "crit": 16,
        "hit": 14,
        "armor": 0.01,
        "dps": 1.8
      },
      "balance": {
        "spell_power": 2.3,
        "intellect": 2.2,
        "spirit": 1.4,
        "stamina": 1.0,
        "mp5": 1.6,
        "spell_hit": 14,
        "spell_crit": 14
      },
      "restoration": {
        "healing": 2.3,
        "intellect": 2.0,
        "spirit": 2.0,
        "mp5": 2.5,
        "stamina": 0.9,
        "spell_crit": 12
      }
    },
    "SHAMAN": {
      "enhancement": {
        "strength": 2.3,
        "agility": 1.8,
        "stamina": 1.5,
        "intellect": 1.0,
        "crit": 16,
        "hit": 15,
        "shield": 10,
        "dps": 2.2
      },
      "elemental": {
        "spell_power": 2.4,
        "nature_power": 2.5,
        "intellect": 2.1,
        "spirit": 1.2,
        "mp5": 1.8,
        "stamina": 1.0,
        "spell_hit": 14,
        "spell_crit": 15
      },
      "restoration": {
        "healing": 2.3,
        "intellect": 2.0,
        "mp5": 2.6,
        "spirit": 1.5,
        "stamina": 0.9,
        "shield": 6,
        "spell_crit": 12
      }
    }
  }
};
