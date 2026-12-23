-- Lance le banc (harness.lua) avec un fichier de l'addon remplacé par un mutant, sans toucher aux sources.
-- Appelé par run.js, dans Lua 5.1 (`lua5.1` ou le module Python lupa) :
--   driver.lua <harness> <addon> <fichier visé> <mutant ou -> <couverture ou ->
-- Une seule ligne sur la sortie standard : « OK », « ÉCHEC <vérification> », « ERREUR <message> » ou « INVALIDE ».
-- Codes de sortie : 0 le mutant survit, 1 il est tué, 4 il ne compile pas.
local harness, addon, target, mutant, coverage = ...
local write, exit, readFile, compile = io.write, os.exit, loadfile, loadstring
local getinfo, sethook = debug.getinfo, debug.sethook

local function slurp(path)
    local file = assert(io.open(path, "rb"))
    local text = file:read("*a")
    file:close()
    return text
end

local function finish(code, verdict)
    write(verdict, "\n")
    io.stdout:flush()
    exit(code)
end

-- Lua 5.1 lit un motif comme une chaîne C : « \0 » dans une classe y est une erreur, alors que fengari
-- (Lua 5.3) l'accepte. Le banc complet dans un vrai Lua 5.1 signale ces motifs ; ici on veut seulement
-- que la référence passe, on traduit donc « \0 » en « %z ».
local plainFind = string.find
for _, name in ipairs({ "gsub", "find", "match", "gmatch" }) do
    local original = string[name]
    string[name] = function(text, pattern, ...)
        if type(pattern) == "string" and plainFind(pattern, "\0", 1, true) then
            local clean = {}
            for i = 1, #pattern do
                local range = pattern:sub(i + 1, i + 1) == "-" and "\1" or ""
                clean[i] = pattern:byte(i) == 0 and "%z" .. range or pattern:sub(i, i)
            end
            pattern = table.concat(clean)
        end
        return original(text, pattern, ...)
    end
end

-- Le xpcall de WoW transmet ses arguments à la fonction, pas celui de Lua 5.1.
local protect = xpcall
function xpcall(body, handler, ...)
    local count, args = select("#", ...), { ... }
    return protect(function() return body(unpack(args, 1, count)) end, handler)
end

local source = slurp(mutant ~= "-" and mutant or target)
if not compile(source, "@" .. target) then finish(4, "INVALIDE") end
loadfile = function(path, ...)
    if path == target then return compile(source, "@" .. target) end
    return readFile(path, ...)
end

-- Lignes exécutées du fichier visé (chaque coroutine a son propre crochet en Lua 5.1).
local lines = {}
if coverage ~= "-" then
    -- Seulement les lignes de code pas encore vues : getinfo à chaque ligne du banc serait très lent.
    local pending, number = {}, 0
    for row in (source .. "\n"):gmatch("(.-)\n") do
        number = number + 1
        pending[number] = row:match("^%s*[^%s]") ~= nil and not row:match("^%s*%-%-") or nil
    end
    local function hook(_, line)
        if pending[line] and getinfo(2, "S").source == "@" .. target then lines[line], pending[line] = true, nil end
    end
    sethook(hook, "l")
    local create = coroutine.create
    coroutine.create = function(body)
        return create(function(...) sethook(hook, "l") return body(...) end)
    end
end

-- Le banc écrit tout par io.write : on ne garde que le premier échec, qui suffit à tuer le mutant.
local failures
io.write = function(head, text, ...)
    text = tostring(text or "")
    if head == "[print] " then
        if text:sub(1, 6) == "ÉCHEC" then finish(1, text) end
        local count = text:match("^Erreurs : (%d+)")
        if count then failures = tonumber(count) end
    end
end

local toc = slurp(addon .. "/Chillax.toc")
local ok, message = pcall(function() return assert(readFile(harness))(addon, "test", toc) end)
if coverage ~= "-" then
    sethook()
    local file = assert(io.open(coverage, "w"))
    for line in pairs(lines) do file:write(line, "\n") end
    file:close()
end
if not ok then finish(1, "ERREUR " .. (tostring(message):gsub("\n.*", ""))) end
if failures ~= 0 then finish(1, "ERREUR le banc a compté " .. tostring(failures) .. " erreur(s)") end
finish(0, "OK")
