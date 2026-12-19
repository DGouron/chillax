import { cpSync, existsSync, mkdirSync } from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(here, "../..");
const outDir = path.resolve(here, "../public/data");

mkdirSync(outDir, { recursive: true });

const planSrc = path.join(root, "feuille-de-route/plan.json");
if (!existsSync(planSrc)) {
  throw new Error(`plan.json introuvable : ${planSrc}`);
}
cpSync(planSrc, path.join(outDir, "plan.json"));

const specsSrc = path.join(root, "data/specs/alliance-paladin-priest.json");
if (existsSync(specsSrc)) {
  cpSync(specsSrc, path.join(outDir, "specs.json"));
}

console.log(`Données synchronisées dans ${outDir}`);
