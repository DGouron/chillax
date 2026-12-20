import { describe, expect, it } from "vitest";
import { decodeChillaxState, encodeChillaxState } from "../codec";
import { parseChillaxSavedVariables } from "../luaParser";
import { bestReward, scoreReward } from "../gearAdvisor";
import { directCharacter } from "../director";
import type { CharacterState, PlanData, RewardItem } from "../../types";

const samplePriest: CharacterState = {
  key: "Vésper-Forever",
  name: "Vésper",
  class: "PRIEST",
  faction: "Alliance",
  level: 36,
  zone: "Bois de la Pénombre",
  spe: "shadow",
  profil: "route",
  updatedAt: 1735000000,
  completed: [7, 21],
  skills: [{ name: "Couture", rank: 150, max: 225 }],
  etapes: { "nord-echos": { done: true, at: 1735000000 } },
  zones: {},
  pin: "monastere",
  style: { dungeon: 1.4, gear: 1.2 },
};

describe("codec CHILLAX1", () => {
  it("round-trips UTF-8 accents, pin, and style", () => {
    const encoded = encodeChillaxState(samplePriest);
    expect(encoded.startsWith("CHILLAX1:")).toBe(true);
    const decoded = decodeChillaxState(encoded);
    expect(decoded.name).toBe("Vésper");
    expect(decoded.zone).toBe("Bois de la Pénombre");
    expect(decoded.spe).toBe("shadow");
    expect(decoded.pin).toBe("monastere");
    expect(decoded.style?.dungeon).toBe(1.4);
    expect(decoded.etapes["nord-echos"]?.done).toBe(true);
  });

  it("rejects invalid prefix", () => {
    expect(() => decodeChillaxState("INVALID:abc")).toThrow(/CHILLAX1/);
  });
});

describe("luaParser SavedVariables", () => {
  it("parses ChillaxDB chars and perso tables locally", () => {
    const lua = `
ChillaxDB = {
  ["chars"] = {
    ["Aegis-Forever"] = {
      ["name"] = "Aegis",
      ["class"] = "PALADIN",
      ["faction"] = "Alliance",
      ["level"] = 24,
      ["zone"] = "Les Paluns",
      ["updatedAt"] = 1735000100,
      ["completed"] = { 7, 21, 65 },
      ["skills"] = {
        { ["name"] = "Minage", ["rank"] = 128, ["max"] = 150 },
      },
    },
  },
  ["perso"] = {
    ["Aegis-Forever"] = {
      ["spe"] = "protection",
      ["etapes"] = {
        ["paluns-vol"] = { ["done"] = true, ["at"] = 1735000050 },
      },
    },
  },
}
`;
    const chars = parseChillaxSavedVariables(lua);
    expect(chars).toHaveLength(1);
    expect(chars[0].name).toBe("Aegis");
    expect(chars[0].class).toBe("PALADIN");
    expect(chars[0].spe).toBe("protection");
    expect(chars[0].completed).toEqual([7, 21, 65]);
    expect(chars[0].skills[0]).toEqual({ name: "Minage", rank: 128, max: 150 });
    expect(chars[0].etapes["paluns-vol"]?.done).toBe(true);
  });

  it("throws when ChillaxDB is absent", () => {
    expect(() => parseChillaxSavedVariables("OtherDB = {}")).toThrow(/ChillaxDB/);
  });
});

describe("gearAdvisor Paladin & Priest", () => {
  const rewards: RewardItem[] = [
    { nom: "Égide écarlate", type: "Bouclier", stats: { Bouclier: 1, Défense: 5, Endurance: 11 } },
    { nom: "Baguette illusoire", stats: { Intelligence: 15, Esprit: 10, "Puissance des sorts": 14 } },
    { nom: "Chapeau de Blanchetête", stats: { Intelligence: 14, Esprit: 14, Soins: 12 } },
  ];

  it("picks spell power for Shadow Priest and rejects shields", () => {
    expect(scoreReward(rewards[0], samplePriest)).toBe(0);
    expect(bestReward(rewards, samplePriest)?.nom).toBe("Baguette illusoire");
  });

  it("picks healing for Holy Priest", () => {
    const holy = { ...samplePriest, spe: "holy" };
    expect(bestReward(rewards, holy)?.nom).toBe("Chapeau de Blanchetête");
  });

  it("picks shield/defense for Protection Paladin", () => {
    const pal: CharacterState = { ...samplePriest, class: "PALADIN", spe: "protection" };
    expect(bestReward(rewards, pal)?.nom).toBe("Égide écarlate");
  });
});

describe("director adaptive GPS", () => {
  const miniPlan: PlanData = {
    phases: [
      {
        id: "carmines",
        title: "Les Carmines",
        when: "Niveau 16 à 25",
        range: [16, 25],
        zone: "Les Carmines",
        steps: [{ id: "s1", label: "Étape 1" }],
      },
      {
        id: "paluns",
        title: "Les Paluns",
        when: "Niveau 20 à 28",
        range: [20, 28],
        zone: "Les Paluns",
        steps: [{ id: "s2", label: "Étape 2" }],
      },
      {
        id: "monastere",
        title: "Monastère écarlate",
        when: "Niveau 32 à 42",
        range: [32, 42],
        zone: "Clairières de Tirisfal",
        cote: "groupe",
        steps: [{ id: "s3", label: "Bibliothèque" }],
        recompenses: [
          { nom: "Baguette illusoire", stats: { Intelligence: 15, Esprit: 10, "Puissance des sorts": 14 } },
        ],
      },
    ],
  };

  it("pivots to the player's current zone with mining synergy", () => {
    const miner: CharacterState = {
      ...samplePriest,
      class: "PALADIN",
      spe: "protection",
      level: 24,
      zone: "Les Paluns",
      pin: undefined,
      skills: [{ name: "Minage", rank: 130, max: 150 }],
    };
    const rec = directCharacter(miniPlan, miner, "fr");
    expect(rec.primary?.id).toBe("paluns");
    expect(rec.primary?.summary).toContain("déjà dans la zone");
    expect(rec.primary?.summary).toContain("Minage");
  });

  it("respects an explicit pinned goal", () => {
    const rec = directCharacter(miniPlan, { ...samplePriest, level: 24, pin: "monastere" }, "fr");
    expect(rec.primary?.id).toBe("monastere");
    expect(rec.primary?.pinned).toBe(true);
  });

  it("prioritizes matching dungeons when in a party and notes unlocked flights", () => {
    const rec = directCharacter(
      miniPlan,
      { ...samplePriest, level: 32, pin: undefined, inGroup: true, flights: ["Les Paluns"] },
      "fr"
    );
    expect(rec.primary?.id).toBe("monastere");
    expect(rec.primary?.summary).toContain("en groupe");
    const paluns = rec.alternatives.find((a) => a.id === "paluns");
    expect(paluns?.summary).toContain("vol déjà débloqué");
  });
});

describe("bidirectional codec & all-class spec weights", () => {
  it("preserves guideAlways and encodes empty pin when cleared", () => {
    const encoded = encodeChillaxState({ ...samplePriest, pin: undefined, guideAlways: true });
    const rawJson = JSON.parse(atob(encoded.slice("CHILLAX1:".length)));
    expect(rawJson.pin).toBe("");
    expect(rawJson.guideAlways).toBe(true);
    const decoded = decodeChillaxState(encoded);
    expect(decoded.pin).toBeUndefined();
    expect(decoded.guideAlways).toBe(true);
  });

  it("scores gear for newly added classes (Warlock, Druid, Shaman)", () => {
    const wl: CharacterState = { ...samplePriest, class: "WARLOCK", spe: "affliction" };
    const druid: CharacterState = { ...samplePriest, class: "DRUID", spe: "feral" };
    const shadowRobe: RewardItem = { nom: "Robe d'ombre", stats: { "Dégâts d'ombre": 20, Endurance: 10 } };
    const leatherStaff: RewardItem = { nom: "Bâton de druide", stats: { Agilité: 15, Force: 10, Endurance: 12 } };
    expect(scoreReward(shadowRobe, wl)).toBeGreaterThan(60);
    expect(scoreReward(leatherStaff, druid)).toBeGreaterThan(70);
  });
});
