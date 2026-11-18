// Vérifie la syntaxe Lua de chaque fichier de l'addon (luaparse, Lua 5.1).
const fs = require("fs"), path = require("path"), luaparse = require("luaparse");
const dir = path.join(__dirname, "..", "Chillax");
let bad = 0;
for (const f of fs.readdirSync(dir).filter((n) => n.endsWith(".lua"))) {
  try { luaparse.parse(fs.readFileSync(path.join(dir, f), "utf8"), { luaVersion: "5.1" }); }
  catch (e) { bad++; console.log(`${f} : ${e.message}`); }
}
console.log(bad ? `${bad} fichier(s) en erreur` : "Syntaxe Lua OK");
process.exit(bad ? 1 : 0);
