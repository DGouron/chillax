-- Chillax : export / import portable (Base64 + JSON) vers le Companion Web, sans serveur ni SavedVariables dans Git.
-- Format : CHILLAX1:<base64(json)>
-- Lua 5.1 pur (aucun opérateur bit à bit Lua 5.3, aucune dépendance externe).

local _, ns = ...

local PREFIX = "CHILLAX1:"
local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_MAP = {}
for i = 1, #B64 do
    B64_MAP[B64:sub(i, i)] = i - 1
end

-- --- Base64 (Lua 5.1 pur) -------------------------------------------------------------------

local function b64encode(data)
    local out = {}
    local len = #data
    for i = 1, len, 3 do
        local a = data:byte(i) or 0
        local b = data:byte(i + 1) or 0
        local c = data:byte(i + 2) or 0
        local n = a * 65536 + b * 256 + c
        local c1 = math.floor(n / 262144) % 64 + 1
        local c2 = math.floor(n / 4096) % 64 + 1
        local c3 = math.floor(n / 64) % 64 + 1
        local c4 = n % 64 + 1
        out[#out + 1] = B64:sub(c1, c1)
        out[#out + 1] = B64:sub(c2, c2)
        out[#out + 1] = (i + 1 <= len) and B64:sub(c3, c3) or "="
        out[#out + 1] = (i + 2 <= len) and B64:sub(c4, c4) or "="
    end
    return table.concat(out)
end

local function b64decode(input)
    local clean = (input or ""):gsub("%s+", "")
    if clean == "" or (#clean % 4) ~= 0 then return nil, "base64 invalide" end
    local out = {}
    for i = 1, #clean, 4 do
        local s1, s2, s3, s4 = clean:sub(i, i), clean:sub(i + 1, i + 1), clean:sub(i + 2, i + 2), clean:sub(i + 3, i + 3)
        local v1, v2 = B64_MAP[s1], B64_MAP[s2]
        local v3 = (s3 == "=") and 0 or B64_MAP[s3]
        local v4 = (s4 == "=") and 0 or B64_MAP[s4]
        if not (v1 and v2 and v3 and v4) then return nil, "caractère base64 invalide" end
        local n = v1 * 262144 + v2 * 4096 + v3 * 64 + v4
        out[#out + 1] = string.char(math.floor(n / 65536) % 256)
        if s3 ~= "=" then out[#out + 1] = string.char(math.floor(n / 256) % 256) end
        if s4 ~= "=" then out[#out + 1] = string.char(n % 256) end
    end
    return table.concat(out)
end

-- --- JSON minimal (Lua 5.1 pur) -------------------------------------------------------------

local function escapeJsonStr(s)
    -- « %z » et pas « \0 » : Lua 5.1 coupe le motif au premier zéro et lève une erreur.
    return (s:gsub('[\\"%z\1-\31]', function(ch)
        if ch == "\\" then return "\\\\" end
        if ch == '"' then return '\\"' end
        if ch == "\n" then return "\\n" end
        if ch == "\r" then return "\\r" end
        if ch == "\t" then return "\\t" end
        return string.format("\\u%04x", ch:byte())
    end))
end

local function isArray(tbl)
    local count = 0
    for k in pairs(tbl) do
        if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then return false end
        count = count + 1
    end
    return count == #tbl
end

local function jsonEncode(val)
    local t = type(val)
    if val == nil then return "null" end
    if t == "boolean" then return val and "true" or "false" end
    if t == "number" then
        if val ~= val or val == math.huge or val == -math.huge then return "0" end
        return tostring(val)
    end
    if t == "string" then return '"' .. escapeJsonStr(val) .. '"' end
    if t == "table" then
        if isArray(val) then
            local parts = {}
            for i = 1, #val do parts[i] = jsonEncode(val[i]) end
            return "[" .. table.concat(parts, ",") .. "]"
        end
        local keys = {}
        for k in pairs(val) do
            if type(k) == "string" or type(k) == "number" then keys[#keys + 1] = tostring(k) end
        end
        table.sort(keys)
        local parts = {}
        for _, k in ipairs(keys) do
            local v = val[k]
            if v == nil then v = val[tonumber(k)] end
            if v ~= nil then
                parts[#parts + 1] = '"' .. escapeJsonStr(k) .. '":' .. jsonEncode(v)
            end
        end
        return "{" .. table.concat(parts, ",") .. "}"
    end
    return "null"
end

local function jsonDecode(str)
    if type(str) ~= "string" then return nil, "entrée non textuelle" end
    local pos, len = 1, #str

    local function skipWs()
        while pos <= len do
            local b = str:byte(pos)
            if b == 32 or b == 9 or b == 10 or b == 13 then pos = pos + 1 else break end
        end
    end

    local parseValue

    local function parseString()
        pos = pos + 1 -- "
        local out = {}
        while pos <= len do
            local ch = str:sub(pos, pos)
            if ch == '"' then
                pos = pos + 1
                return table.concat(out)
            elseif ch == "\\" then
                local esc = str:sub(pos + 1, pos + 1)
                pos = pos + 2
                if esc == '"' or esc == "\\" or esc == "/" then out[#out + 1] = esc
                elseif esc == "n" then out[#out + 1] = "\n"
                elseif esc == "r" then out[#out + 1] = "\r"
                elseif esc == "t" then out[#out + 1] = "\t"
                elseif esc == "b" then out[#out + 1] = "\b"
                elseif esc == "f" then out[#out + 1] = "\f"
                elseif esc == "u" then
                    local hex = str:sub(pos, pos + 3)
                    local code = tonumber(hex, 16)
                    if not code then return nil, "échappement unicode invalide" end
                    pos = pos + 4
                    if code < 128 then
                        out[#out + 1] = string.char(code)
                    elseif code < 2048 then
                        out[#out + 1] = string.char(192 + math.floor(code / 64), 128 + (code % 64))
                    else
                        out[#out + 1] = string.char(
                            224 + math.floor(code / 4096),
                            128 + (math.floor(code / 64) % 64),
                            128 + (code % 64)
                        )
                    end
                else
                    return nil, "échappement json invalide"
                end
            else
                out[#out + 1] = ch
                pos = pos + 1
            end
        end
        return nil, "chaîne json non fermée"
    end

    local function parseNumber()
        local s, e = str:find("^-?%d+%.?%d*[eE]?[-+]?%d*", pos)
        if not s then return nil, "nombre invalide" end
        local n = tonumber(str:sub(s, e))
        if not n then return nil, "nombre invalide" end
        pos = e + 1
        return n
    end

    local function parseArray()
        pos = pos + 1 -- [
        local arr = {}
        skipWs()
        if str:sub(pos, pos) == "]" then pos = pos + 1; return arr end
        while pos <= len do
            local v, err = parseValue()
            if err then return nil, err end
            arr[#arr + 1] = v
            skipWs()
            local sep = str:sub(pos, pos)
            if sep == "]" then pos = pos + 1; return arr end
            if sep ~= "," then return nil, "virgule attendue dans tableau" end
            pos = pos + 1
        end
        return nil, "tableau non fermé"
    end

    local function parseObject()
        pos = pos + 1 -- {
        local obj = {}
        skipWs()
        if str:sub(pos, pos) == "}" then pos = pos + 1; return obj end
        while pos <= len do
            skipWs()
            if str:sub(pos, pos) ~= '"' then return nil, "clé string attendue" end
            local k, err = parseString()
            if err then return nil, err end
            skipWs()
            if str:sub(pos, pos) ~= ":" then return nil, "':' attendu" end
            pos = pos + 1
            local v, verr = parseValue()
            if verr then return nil, verr end
            obj[k] = v
            skipWs()
            local sep = str:sub(pos, pos)
            if sep == "}" then pos = pos + 1; return obj end
            if sep ~= "," then return nil, "virgule attendue dans objet" end
            pos = pos + 1
        end
        return nil, "objet non fermé"
    end

    parseValue = function()
        skipWs()
        local ch = str:sub(pos, pos)
        if ch == '"' then return parseString() end
        if ch == "{" then return parseObject() end
        if ch == "[" then return parseArray() end
        if str:sub(pos, pos + 3) == "true" then pos = pos + 4; return true end
        if str:sub(pos, pos + 4) == "false" then pos = pos + 5; return false end
        if str:sub(pos, pos + 3) == "null" then pos = pos + 4; return nil end
        return parseNumber()
    end

    local result, err = parseValue()
    if err then return nil, err end
    return result
end

-- --- API publique d'export / import ---------------------------------------------------------

function ns.ExportState(key)
    key = key or (ns.CharacterKey and ns.CharacterKey())
    local char = key and ns.Store.Char(key) or {}
    local perso = key and ns.Store.PeekPerso(key) or { etapes = {} }
    local me = ns.Me and ns.Me() or {}
    local payload = {
        v = 1,
        key = key,
        name = char.name or me.name,
        class = char.class or me.class,
        faction = char.faction or me.faction,
        level = char.level or me.level or 1,
        zone = char.zone or (ns.Zone and ns.Zone()),
        spe = perso.spe or (ns.GearSpec and ns.GearSpec(me)),
        profil = perso.profil or "route",
        updatedAt = char.updatedAt or time(),
        completed = char.completed or {},
        skills = char.skills or {},
        etapes = perso.etapes or {},
        zones = perso.zones or {},
        rapide = perso.rapide,
        pin = perso.pin,
        guideAlways = (ns.GuideAlways and ns.GuideAlways(me)) or false,
        inGroup = (ns.InGroup and ns.InGroup()) or false,
        flights = (ns.KnownFlightsList and ns.KnownFlightsList(key)) or nil,
        style = perso.style,
    }
    return PREFIX .. b64encode(jsonEncode(payload))
end

-- Fusionne une chaîne exportée dans ChillaxDB (la case la plus récente gagne par horodatage).
function ns.ImportState(raw, targetKey)
    if type(raw) ~= "string" then return false, "chaîne vide" end
    local trimmed = (raw:gsub("^%s+", ""):gsub("%s+$", ""))
    if trimmed:sub(1, #PREFIX) ~= PREFIX then
        return false, "format non reconnu (attendu CHILLAX1:...)"
    end
    local jsonStr, bErr = b64decode(trimmed:sub(#PREFIX + 1))
    if not jsonStr then return false, bErr end
    local payload, jErr = jsonDecode(jsonStr)
    if type(payload) ~= "table" or payload.v ~= 1 then
        return false, jErr or "version de schéma non supportée"
    end
    local key = targetKey or (ns.CharacterKey and ns.CharacterKey())
    if not key then return false, "personnage introuvable" end
    local perso = ns.Store.Perso(key)
    perso.etapes = perso.etapes or {}
    local merged = 0
    if type(payload.etapes) == "table" then
        for id, state in pairs(payload.etapes) do
            if type(state) == "table" then
                local existing = perso.etapes[id]
                local newAt = tonumber(state.at) or 0
                local oldAt = existing and (tonumber(existing.at) or 0) or -1
                if newAt >= oldAt then
                    perso.etapes[id] = { done = state.done == true, at = newAt }
                    merged = merged + 1
                end
            end
        end
    end
    if type(payload.zones) == "table" then
        perso.zones = perso.zones or {}
        for slot, zoneId in pairs(payload.zones) do
            if type(zoneId) == "string" then perso.zones[slot] = zoneId end
        end
    end
    if type(payload.spe) == "string" then perso.spe = payload.spe end
    if type(payload.profil) == "string" then perso.profil = payload.profil end
    if type(payload.rapide) == "table" then perso.rapide = payload.rapide end
    if type(payload.pin) == "string" then
        perso.pin = (payload.pin ~= "") and payload.pin or nil
    elseif payload.pin == false then
        perso.pin = nil
    end
    if type(payload.guideAlways) == "boolean" then
        perso.guideAlways = payload.guideAlways
    end
    if type(payload.style) == "table" then perso.style = payload.style end
    if ns.Fire then ns.Fire("STATE_CHANGED") end
    return true, merged
end

-- --- Fenêtre copier/coller en jeu -----------------------------------------------------------

local dialog, editBox, dialogTitle, actionBtn

local function ensureDialog()
    if dialog then return dialog end
    dialog = CreateFrame("Frame", "ChillaxSyncDialog", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
    dialog:SetSize(480, 220)
    dialog:SetPoint("CENTER")
    dialog:SetFrameStrata("DIALOG")
    dialog:EnableMouse(true)
    if dialog.SetBackdrop then
        dialog:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
        dialog:SetBackdropColor(0.06, 0.07, 0.1, 0.96)
        dialog:SetBackdropBorderColor(0.89, 0.71, 0.34, 0.8)
    end
    dialogTitle = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dialogTitle:SetPoint("TOPLEFT", 16, -14)
    local close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", -4, -4)
    editBox = CreateFrame("EditBox", nil, dialog, "InputBoxTemplate")
    editBox:SetMultiLine(true)
    editBox:SetAutoFocus(true)
    editBox:SetSize(444, 120)
    editBox:SetPoint("TOPLEFT", 18, -46)
    editBox:SetScript("OnEscapePressed", function() dialog:Hide() end)
    actionBtn = CreateFrame("Button", nil, dialog, "UIPanelButtonTemplate")
    actionBtn:SetSize(130, 26)
    actionBtn:SetPoint("BOTTOMRIGHT", -16, 14)
    dialog:Hide()
    return dialog
end

function ns.OpenExportDialog()
    local d = ensureDialog()
    local encoded = ns.ExportState()
    dialogTitle:SetText("Chillax — Export")
    editBox:SetText(encoded)
    editBox:HighlightText()
    editBox:SetFocus()
    actionBtn:SetText("Fermer")
    actionBtn:SetScript("OnClick", function() d:Hide() end)
    d:Show()
end

function ns.OpenImportDialog()
    local d = ensureDialog()
    dialogTitle:SetText("Chillax — Import (CHILLAX1:...)")
    editBox:SetText("")
    editBox:SetFocus()
    actionBtn:SetText("Importer")
    actionBtn:SetScript("OnClick", function()
        local ok, info = ns.ImportState(editBox:GetText())
        if ok then
            print("|cffe2b657Chillax|r : import réussi (" .. tostring(info) .. " étape(s) mise(s) à jour).")
            d:Hide()
        else
            print("|cffe2b657Chillax|r : échec de l'import — " .. tostring(info))
        end
    end)
    d:Show()
end
