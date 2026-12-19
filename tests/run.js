// Banc Lua de Chillax : charge l'addon dans fengari avec les API WoW simulées par harness.lua.
// Usage : node tests/run.js [test|real]   (addon par défaut : ../Chillax)
const fs = require("fs");
const path = require("path");
const { lua, lauxlib, lualib, to_luastring } = require("fengari");
const L = lauxlib.luaL_newstate();
lualib.luaL_openlibs(L);
const mode = process.argv[2] || "test";
const addonDir = process.argv[3] || path.join(__dirname, "..", "Chillax");
const harness = process.env.HARNESS || path.join(__dirname, "harness.lua");
const toc = fs.readFileSync(path.join(addonDir, "Chillax.toc"), "utf8");
if (lauxlib.luaL_loadfile(L, to_luastring(harness)) !== lua.LUA_OK) { console.log("LOAD", lua.lua_tojsstring(L, -1)); process.exit(1); }
lua.lua_pushstring(L, to_luastring(addonDir));
lua.lua_pushstring(L, to_luastring(mode));
lua.lua_pushstring(L, to_luastring(toc));
if (lua.lua_pcall(L, 3, 0, 0) !== lua.LUA_OK) { console.log("ERREUR LUA :", lua.lua_tojsstring(L, -1)); process.exit(1); }
console.log("Harness terminé sans erreur.");
