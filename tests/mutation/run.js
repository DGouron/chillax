// Tests de mutation de Chillax : chaque mutant est une petite faute glissée dans une copie d'un fichier de
// l'addon. Si le banc reste vert, aucune vérification ne protège ce comportement.
//
//   node tests/mutation/run.js Domain/Route.lua Domain/Chrono.lua
//   node tests/mutation/run.js --sample 80 --seed 7 Domain/GuideEngine.lua
//   node tests/mutation/run.js --changed origin/main        (lignes modifiées seulement)
//
// Options : --sample N (par fichier), --seed N, --jobs N (4 au plus par défaut), --timeout SECONDES,
//   --lines 10-80 (tranche), --lua "commande" (interpréteur), --json fichier, --min POURCENT (échoue dessous),
//   --bench DOSSIER (un autre harness.lua, pour comparer deux versions du banc).
// Interpréteur : un vrai Lua 5.1, celui du jeu : `lua5.1` (paquet Debian/Ubuntu), sinon le module Python `lupa`.
// fengari est dix fois plus lent : trop pour relancer le banc des centaines de fois.
const fs = require("fs"), os = require("os"), path = require("path");
const { spawn, spawnSync, execFileSync } = require("child_process");
const { mutantsOf } = require("./mutants.js");

const ROOT = path.join(__dirname, "..", "..");
const ADDON = path.join(ROOT, "Chillax");
const DRIVER = path.join(__dirname, "driver.lua");
// Données et textes : une constante changée n'y dit rien sur les tests.
const DATA = /(Data|Plan|SpecWeights|TalentBuilds)\.lua$|^Locale\//;

function options(argv) {
  const out = { files: [], sample: 0, seed: 1, jobs: 4, timeout: 0, lua: "", json: "", min: 0, changed: "", lines: "", bench: path.join(__dirname, "..") };
  for (let i = 0; i < argv.length; i++) {
    const name = argv[i].startsWith("--") && argv[i].slice(2);
    if (!name) { out.files.push(argv[i].replace(/^(\.\/)?Chillax\//, "")); continue; }
    if (!(name in out) || name === "files" || argv[i + 1] === undefined) { console.error("Option inconnue ou sans valeur : " + argv[i]); process.exit(2); }
    out[name] = typeof out[name] === "number" ? Number(argv[++i]) : argv[++i];
  }
  return out;
}

function interpreter(wanted) {
  if (wanted) return wanted.split(" ");
  if (spawnSync("lua5.1", ["-v"]).status === 0) return ["lua5.1"];
  if (spawnSync("python3", ["-c", "from lupa import lua51"]).status === 0) return ["python3", path.join(__dirname, "lupa_run.py")];
  console.error("Il faut un Lua 5.1 : installe le paquet « lua5.1 », ou « pip install lupa ».");
  process.exit(2);
}

// Tirage reproductible (mulberry32).
function draw(list, count, seed) {
  if (!count || list.length <= count) return list;
  let state = seed >>> 0;
  const random = () => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = state;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const pool = list.slice();
  for (let i = 0; i < count; i++) {
    const j = i + Math.floor(random() * (pool.length - i));
    [pool[i], pool[j]] = [pool[j], pool[i]];
  }
  return pool.slice(0, count).sort((a, b) => a.from - b.from);
}

function bench(command, harness, target, mutant, coverage, timeout) {
  return new Promise((resolve) => {
    const child = spawn(command[0], [...command.slice(1), DRIVER, harness, ADDON, target, mutant, coverage], { stdio: ["ignore", "pipe", "pipe"] });
    let output = "", late = false;
    const timer = timeout && setTimeout(() => { late = true; child.kill("SIGKILL"); }, timeout);
    child.stdout.on("data", (chunk) => { output += chunk; });
    child.stderr.on("data", (chunk) => { output += chunk; });
    child.on("error", (error) => { clearTimeout(timer); resolve({ code: 2, verdict: error.message }); });
    child.on("close", (code) => { clearTimeout(timer); resolve({ code: late ? 1 : code, verdict: late ? "DÉLAI dépassé" : output.trim().split("\n")[0] || "" }); });
  });
}

// Lignes ajoutées ou modifiées depuis une révision, par fichier de l'addon.
function changedLines(base) {
  const diff = execFileSync("git", ["diff", "-U0", "--no-color", "--diff-filter=AM", base + "...HEAD", "--", "Chillax"], { cwd: ROOT, encoding: "utf8", maxBuffer: 1 << 28 });
  const files = {};
  let current;
  for (const row of diff.split("\n")) {
    const file = row.match(/^\+\+\+ b\/Chillax\/(.*\.lua)$/), hunk = row.match(/^@@ -\S+ \+(\d+)(?:,(\d+))? @@/);
    if (row.startsWith("+++ ")) current = file && !DATA.test(file[1]) ? (files[file[1]] = new Set()) : null;
    else if (hunk && current) for (let i = 0; i < Number(hunk[2] ?? 1); i++) current.add(Number(hunk[1]) + i);
  }
  return files;
}

async function main() {
  const opts = options(process.argv.slice(2));
  const touched = opts.changed ? changedLines(opts.changed) : null;
  const files = opts.files.length ? opts.files : Object.keys(touched || {});
  if (!files.length) { console.log("Aucun fichier de logique à muter."); return 0; }
  const command = interpreter(opts.lua);
  const [first, last] = (opts.lines || "1-1000000").split("-").map(Number);
  // Les mutants jugés équivalents (aucun comportement différent) : reconnus par le texte, pas par le numéro de ligne.
  const known = JSON.parse(fs.readFileSync(path.join(__dirname, "equivalents.json"), "utf8"));
  const work = fs.mkdtempSync(path.join(os.tmpdir(), "chillax-mutants-"));
  const report = [];
  try {
    // Le banc est copié au départ : on peut écrire des tests pendant une campagne.
    const harness = path.join(work, "harness.lua");
    fs.copyFileSync(path.join(opts.bench, "harness.lua"), harness);
    if (fs.existsSync(path.join(opts.bench, "specs"))) fs.cpSync(path.join(opts.bench, "specs"), path.join(work, "specs"), { recursive: true });
    for (const file of files) {
      const target = path.join(ADDON, file), source = fs.readFileSync(target, "utf8");
      const covered = path.join(work, "coverage");
      const began = Date.now();
      const reference = await bench(command, harness, target, "-", "-", 0);
      const duration = Date.now() - began;
      if (reference.code !== 0) { console.error(`Banc rouge avant toute mutation : ${reference.verdict}`); return 2; }
      const traced = await bench(command, harness, target, "-", covered, 0);
      if (traced.code !== 0) { console.error(`Banc rouge avec la couverture : ${traced.verdict}`); return 2; }
      const lines = new Set(fs.readFileSync(covered, "utf8").split("\n").filter(Boolean).map(Number));
      const timeout = opts.timeout ? opts.timeout * 1000 : Math.max(5000, duration * 8);

      let all = mutantsOf(source).filter((m) => m.line >= first && m.line <= last);
      if (touched) all = all.filter((m) => touched[file] && touched[file].has(m.line));
      const equivalent = (known[file] || []).map((item) => item.avant + " → " + item.apres);
      const chosen = draw(all, opts.sample, opts.seed);
      const tried = chosen.filter((m) => !equivalent.includes(m.before + " → " + m.after));
      const result = { file, total: all.length, sample: chosen.length, equivalents: chosen.length - tried.length, killed: 0, invalid: 0, survivors: [], uncovered: [], kills: {} };

      let next = 0;
      const worker = async (id) => {
        while (next < tried.length) {
          const mutant = tried[next++];
          const place = { line: mutant.line, kind: mutant.kind, before: mutant.before, after: mutant.after };
          // Une ligne jamais exécutée ne peut pas tuer son mutant : inutile de lancer le banc.
          let run = false;
          for (let line = mutant.span[0]; line <= mutant.span[1] && !run; line++) run = lines.has(line);
          if (!run) { result.uncovered.push(place); continue; }
          const copy = path.join(work, `mutant-${id}.lua`);
          fs.writeFileSync(copy, mutant.source);
          const { code, verdict } = await bench(command, harness, target, copy, "-", timeout);
          if (code === 4) result.invalid++;
          else if (code === 1) { result.killed++; result.kills[verdict] = (result.kills[verdict] || 0) + 1; }
          else if (code === 0) result.survivors.push(place);
          else throw new Error(`Interpréteur en panne (code ${code}) : ${verdict}`);
        }
      };
      await Promise.all(Array.from({ length: Math.max(1, opts.jobs) }, (_, id) => worker(id)));
      const judged = result.killed + result.survivors.length + result.uncovered.length;
      result.score = judged ? (100 * result.killed) / judged : 100;
      report.push(result);

      console.log(`\n${file} : ${result.score.toFixed(1)} % (${result.killed} tués sur ${judged} ; ${result.sample} tirés sur ${result.total}, `
        + `${result.equivalents} équivalents écartés, ${result.invalid} invalides)`);
      const show = (title, list) => {
        if (!list.length) return;
        console.log(`  ${title} : ${list.length}`);
        for (const m of list.sort((a, b) => a.line - b.line)) console.log(`    Chillax/${file}:${m.line} [${m.kind}]\n      - ${m.before}\n      + ${m.after}`);
      };
      show("Survivants", result.survivors);
      show("Jamais exécutés", result.uncovered);
    }
  } finally {
    fs.rmSync(work, { recursive: true, force: true });
  }
  if (opts.json) fs.writeFileSync(opts.json, JSON.stringify(report, null, 1));
  return report.some((r) => r.score < opts.min) ? 1 : 0;
}

main().then((code) => process.exit(code), (error) => { console.error(error); process.exit(2); });
