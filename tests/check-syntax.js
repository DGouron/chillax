// Vérifie la syntaxe Lua de chaque fichier de l'addon (luaparse, Lua 5.1), sous-dossiers compris.
const fs = require("fs"), path = require("path"), luaparse = require("luaparse");
const root = path.join(__dirname, "..", "Chillax");
function walk(dir) {
  const out = [];
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) out.push(...walk(full));
    else if (entry.name.endsWith(".lua")) out.push(full);
  }
  return out.sort();
}
let bad = 0;
for (const file of walk(root)) {
  const rel = path.relative(root, file);
  try { luaparse.parse(fs.readFileSync(file, "utf8"), { luaVersion: "5.1" }); }
  catch (e) { bad++; console.log(`${rel} : ${e.message}`); }
}
console.log(bad ? `${bad} fichier(s) en erreur` : "Syntaxe Lua OK");
process.exit(bad ? 1 : 0);
