// Relevé de la vue Route avec les vraies données : statuts, numéros, rubrique à côté.
const fs = require("fs");
const { JSDOM } = require("jsdom");
const dir = require("path").join(__dirname, "..", "..", "feuille-de-route") + "/";
const html = fs.readFileSync(dir + "feuille-de-route.html", "utf8");
const plan = JSON.parse(fs.readFileSync(dir + "plan-db.json", "utf8"));
const perso = JSON.parse(fs.readFileSync(dir + "perso.json", "utf8"));
const etapes = JSON.parse(fs.readFileSync(dir + "etapes-vers-page.json", "utf8"));
const errors = [];
const dom = new JSDOM(html, { runScripts: "dangerously", pretendToBeVisual: true, url: "https://example.test/#route",
  beforeParse(w) {
    w.addEventListener("error", (e) => errors.push(e.message));
    w.matchMedia = () => ({ matches: false, addEventListener() {} });
    w.requestAnimationFrame = (f) => setTimeout(f, 0);
    w.Element.prototype.scrollIntoView = function () {};
    const snap = (data) => ({ exists: !!data, data: () => data, metadata: { fromCache: false } });
    const docs = Object.entries(etapes).map(([id, d]) => ({ id, data: () => d }));
    const db = {
      doc(path) { return { onSnapshot(cb) { setTimeout(() => cb(snap(path === "plan/actuel" ? plan : perso)), 5); return () => {}; } }; },
      collection() { return { onSnapshot(cb) { setTimeout(() => cb({ docs }), 5); return () => {}; }, doc() { return { set: async () => {} }; } }; },
    };
    w.claude = { use: async (n) => (n === "db" ? db : null) };
  } });
setTimeout(() => {
  const d = dom.window.document;
  for (const m of d.querySelectorAll("#view-route .mile")) {
    console.log((m.querySelector(".pin")?.textContent ?? "").padStart(3), "|", m.querySelector(".mtitle")?.textContent, "|", m.querySelector(".mstatus")?.textContent ?? "");
  }
  console.log("à côté :", d.querySelector(".side-head h3")?.textContent, "| prochaine :", d.querySelector("#next strong")?.textContent);
  const open = d.querySelector("#view-route .open:not([hidden])");
  console.log("ouvert :", open?.textContent.replace(/\s+/g, " ").trim().slice(0, 300));
  console.log("erreurs:", errors.length, errors.slice(0, 3));
  process.exit(0);
}, 250);
