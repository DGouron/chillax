const fs = require("fs");
const path = require("path");
const { JSDOM } = require("jsdom");
const html = fs.readFileSync(path.join(__dirname, "..", "..", "feuille-de-route", "feuille-de-route.html"), "utf8");
const dataDir = (process.env.CHILLAX_DATA_DIR || path.join(__dirname, "..", "fixtures")) + "/";
const plan = JSON.parse(fs.readFileSync(dataDir + "plan-db.json", "utf8"));
const perso = JSON.parse(fs.readFileSync(dataDir + "perso.json", "utf8"));
// Données de test pour les nouvelles vues
// plan réel

plan.objectifs = [{ id: "peche", titre: "Pêche 300", skill: "Pêche", cible: 300, paliers: [{ id: "p1", label: "125", rang: 125 }, { id: "p2", label: "Expert", max: 225, level: 10, gold: 1 }] },
  { id: "monture", titre: "Montures", paliers: [{ id: "m40", label: "Destrier", level: 40, gold: 90 }] }];
plan.or = [{ level: 40, gold: 90, pour: "monture" }];
perso.skills = [{ name: "Pêche", rank: 130, max: 225 }];
perso.available = [{ id: 1, name: "Quête dispo", level: 24, zone: "Les Paluns" }];
perso.money = 123456; perso.zone = "Les Paluns";
const errors = [];
const dom = new JSDOM(html, { runScripts: "dangerously", pretendToBeVisual: true, url: "https://example.test/#route",
  beforeParse(window) {
    window.addEventListener("error", (e) => errors.push(e.message));
    window.matchMedia = () => ({ matches: false, addEventListener() {} });
    window.requestAnimationFrame = (f) => setTimeout(f, 0);
    window.Element.prototype.scrollIntoView = function () {};
    const writes = [];
    window.__writes = writes;
    const snap = (data) => ({ exists: !!data, data: () => data, metadata: { fromCache: false } });
    const db = {
      doc(path) { return { onSnapshot(cb) { setTimeout(() => cb(snap(path === "plan/actuel" ? plan : perso)), 5); return () => {}; } }; },
      collection(name) { return { onSnapshot(cb) { setTimeout(() => cb({ docs: [] }), 5); return () => {}; },
        doc(id) { return { set: async (v) => { writes.push([name, id, v]); } }; } }; },
    };
    window.claude = { use: async (n) => (n === "db" ? db : null) };
  } });
const w = dom.window;
setTimeout(async () => {
  const views = ["route", "cap60", "decouvertes", "quetes", "disponibles", "talents", "stats"];
  for (const v of views) {
    w.location.hash = v;
    await new Promise((r) => setTimeout(r, 20));
    const el = w.document.getElementById("view-" + v);
    console.log(v.padEnd(12), el.hidden ? "caché" : "visible", "|", el.textContent.replace(/\s+/g, " ").trim().slice(0, 150));
  }
  console.log("jalons:", w.document.querySelectorAll(".mile").length, "routes svg:", w.document.querySelectorAll(".road").length, "ici:", w.document.querySelectorAll(".pin.here").length);
  // révéler + cocher trouvé + clic jalon
  w.document.querySelector("[data-reveal]").click();
  console.log("révélé:", w.document.querySelector(".lieu")?.textContent);
  const box = w.document.querySelector('[data-step^="dec-"]');
  box.checked = true; box.dispatchEvent(new w.Event("change", { bubbles: true }));
  await new Promise((r) => setTimeout(r, 20));
  console.log("écritures:", JSON.stringify(w.__writes));
  w.document.querySelector(".pin[data-toggle]").click();
  console.log("erreurs:", errors.length, errors.slice(0, 3));
  process.exit(0);
}, 200);
