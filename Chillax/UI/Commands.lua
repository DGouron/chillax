-- Chillax : commandes /chill, /chillax et /fdr.
-- Une commande est un mot exact (`command`) ou un mot suivi d'un argument (`commandWithArg`).

local _, ns = ...
local UI = ns.UI

local MAX_LINES = 8

local function say(text) print("|cffe2b657Chillax|r : " .. text) end

-- Affiche au plus MAX_LINES éléments sous l'annonce, une ligne par élément.
local function sayList(list, format)
    for i = 1, math.min(MAX_LINES, #list) do print("  • " .. format(list[i])) end
end

local exact, withArg = {}, {}

local function command(names, run)
    for _, name in ipairs(names) do exact[name] = run end
end

-- `argument` : motif Lua de ce qui suit le mot (« %a* » : lettres, facultatif).
local function commandWithArg(name, argument, run)
    table.insert(withArg, { pattern = "^" .. name .. "%s*(" .. argument .. ")$", run = run })
end

-- Réglage oui / non : /chill <nom> on, /chill <nom> off ; sans argument, dit seulement l'état.
local function commandSwitch(name, labelKey, set, isOn)
    commandWithArg(name, "%a*", function(value)
        if value == "on" then
            set(true)
        elseif value == "off" then
            set(false)
        end
        say(ns.T(labelKey, ns.T(isOn() and "state_on" or "state_off")))
    end)
end

SLASH_CHILLAX1 = "/chill"
SLASH_CHILLAX2 = "/chillax"
SLASH_CHILLAX3 = "/fdr"
SlashCmdList.CHILLAX = function(message)
    local typed = message or ""
    message = typed:lower()
    local run = exact[message]
    if run then return run() end
    for _, entry in ipairs(withArg) do
        local argument = message:match(entry.pattern)
        -- Second argument : tel que tapé, majuscules comprises (un code d'import y est sensible).
        if argument then return entry.run(argument, typed:sub(#typed - #argument + 1)) end
    end
    ns.TogglePanel()
end

-- Aide et diagnostic ----------------------------------------------------------------------

command({ "aide", "help" }, function()
    print("|cffe2b657" .. ns.T("help_header") .. "|r")
    for i = 1, 6 do print(ns.T("help_line_" .. i)) end
end)

command({ "sync" }, function()
    ns.Safe("instantané", ns.Snapshot)
    local data = ns.Store.Char(ns.CharacterKey())
    if not data then return say("instantané impossible, tape /chill debug.") end
    say(string.format("%d quêtes en cours, %d terminées, %d métiers. Fais /reload pour l'écrire sur disque.",
        #(data.quests or {}), #(data.completed or {}), #(data.skills or {})))
end)

command({ "debug" }, function()
    local list = ns.Store.Errors()
    if #list == 0 then say(ns.T("cmd_no_errors")) end
    for _, entry in ipairs(list) do
        print(string.format("|cffe2b657Chillax|r [%s] %s : %s", date("%H:%M", entry.at), entry.label, entry.message))
    end
end)

command({ "packs" }, function()
    local packs = ns.Packs()
    say(#packs .. " pack(s) actif(s) :")
    for _, m in ipairs(packs) do
        local kind = m.builtin and "intégré" or "LoadOnDemand"
        print("  · " .. tostring(m.name or m.id) .. " v" .. tostring(m.version or "?") .. " [" .. tostring(m.faction or "Neutral") .. ", " .. kind .. "]")
    end
end)

-- Fenêtre -----------------------------------------------------------------------------------

for _, tab in ipairs({ "sac", "livres" }) do
    command({ tab }, function() ns.OpenTab(tab) end)
end

command({ "reset" }, function()
    local panel = UI.panel
    ns.Store.UI().geometry = nil
    panel:ClearAllPoints()
    panel:SetPoint("CENTER")
    panel:SetSize(UI.DEFAULT_W, UI.DEFAULT_H)
    panel:Show()
    UI.render()
    say("fenêtre remise au centre, taille d'origine.")
end)

-- Synchronisation avec le Companion Web -------------------------------------------------------

command({ "export" }, function() ns.OpenExportDialog() end)
command({ "import" }, function() ns.OpenImportDialog() end)

commandWithArg("import%s", ".*", function(_, raw)
    if raw == "" then return ns.OpenImportDialog() end
    local ok, info = ns.ImportState(raw)
    if ok then
        say("import réussi (" .. tostring(info) .. " étape(s) mise(s) à jour).")
    else
        say("échec de l'import — " .. tostring(info))
    end
end)

-- Route et guidage ----------------------------------------------------------------------------

command({ "now", "quoi" }, function()
    local rec = ns.Safe("director", ns.Direct)
    if not rec or not rec.primary then return say(ns.T("director_cmd_none")) end
    say(rec.primary.title .. " (" .. (rec.primary.summary or "") .. ").")
    for i = 1, math.min(2, #rec.alternatives) do
        local alt = rec.alternatives[i]
        print("  • " .. alt.title .. " — " .. (alt.summary or ""))
    end
end)

command({ "unpin", "auto" }, function()
    ns.ClearPinnedGoal()
    say(ns.T("cmd_unpin"))
end)

commandWithArg("profil", "%a*", function(profil)
    if profil ~= "" and ns.SetProfil(profil) then
        say("profil « " .. profil .. " » pour ce perso.")
    else
        say("profil actuel « " .. (ns.Store.Perso().profil or "route") .. " ». /chill profil route ou /chill profil mule.")
    end
end)

-- /chill rapide : bascule ; /chill rapide 40 : jusqu'au niveau 40 ; /chill rapide 60 : sans arrêt ;
-- /chill rapide off : retour à la route normale.
local function fast(argument)
    local level = tonumber(argument)
    if argument == "off" or argument == "non" then
        ns.SetFast(false)
    elseif level then
        ns.SetFastTarget(level)
        ns.SetFast(true)
    elseif argument == "" then
        ns.SetFast(not ns.FastSettings().on)
    else
        return say("/chill rapide, /chill rapide 40 (s'arrête au niveau 40), /chill rapide off.")
    end
    if not ns.FastActive() then return say("route normale.") end
    local target = ns.FastSettings().cible
    say("Ultra fast " .. (target and ("jusqu'au niveau " .. target) or "jusqu'à 60")
        .. ". /chill rapide off pour revenir à la route normale.")
end
commandWithArg("rapide", "%w*", fast)
commandWithArg("ultra", "%w*", fast)

-- /chill guide : flèche oui / non ; /chill guide questie : suivi Questie ; /chill guide normal : flèche adaptative hors Ultra fast.
-- /chill guide carte : la tournée numérotée sur la carte du monde et la minicarte.
commandWithArg("guide", "%a*", function(argument)
    local settings = ns.FastSettings()
    if argument == "carte" then
        ns.SetGuideOption("carte", settings.carte == false)
        return say("tournée sur la carte " .. (ns.FastSettings().carte ~= false and "affichée." or "masquée."))
    elseif argument == "normal" or argument == "always" or argument == "adaptatif" then
        ns.SetGuideAlways(not ns.GuideAlways())
        return say("guidage adaptatif en route normale " .. (ns.GuideAlways() and "activé." or "coupé."))
    elseif argument == "questie" then
        ns.SetGuideOption("questie", settings.questie == false)
    elseif argument == "on" or argument == "off" or argument == "" then
        ns.SetGuideOption("guide", argument == "on" or (argument == "" and settings.guide == false))
    else
        return say("/chill guide [on|off|normal|questie|carte].")
    end
    settings = ns.FastSettings()
    local arrow = settings.guide ~= false
    local state = arrow and "flèche de guidage activée" or "flèche de guidage coupée"
    local questie = (arrow and settings.questie ~= false) and "suivi Questie caché" or "suivi Questie visible"
    local hint = ns.GuideOn() and "" or " (active en Ultra fast, sur objectif épinglé ou /chill guide normal)"
    say(state .. ", " .. questie .. hint .. ".")
end)

command({ "duvet", "couchage" }, function()
    if ns.DuvetGuided() then
        ns.SetDuvet(false)
        return say(ns.T("duvet_off"))
    end
    local halte, rank = ns.DuvetHalte()
    if not halte then return say(ns.T("duvet_none")) end
    ns.SetDuvet(true)
    say(ns.T("duvet_on", rank, halte.lieu, halte.route))
    if ns.FastSettings().guide == false then say(ns.T("duvet_no_arrow")) end
end)

command({ "detour", "détour", "detours" }, function()
    ns.SetDetours(not ns.DetoursOn())
    say(ns.T(ns.DetoursOn() and "detour_on" or "detour_off"))
end)

commandWithArg("bonus", "%a*", function(value)
    if value == "on" or value == "off" then
        ns.SetBonus(value == "on")
        ns.Fire("STATE_CHANGED")
    end
    say(ns.T("bonus_state", ns.T(ns.BonusOn() and "state_on" or "state_off")))
    ns.ReadBonus()
    for _, bonus in ipairs(ns.ActiveBonus()) do print("  • " .. ns.BonusLine(bonus)) end
    local hours = {}
    for index, seen in ipairs(ns.BonusHours("onyxia")) do
        if index <= 3 then table.insert(hours, ns.T("bonus_hour", seen.hour, seen.count)) end
    end
    if #hours > 0 then print("  " .. ns.T("bonus_hours", table.concat(hours, ", "))) end
end)

command({ "rappels" }, function()
    local ui = ns.Store.UI()
    ui.reminders = ui.reminders == false
    say("rappels de passage " .. (ui.reminders and "activés." or "coupés (/chill rappels pour les remettre)."))
end)

-- Personnage : équipement, sorts, talents -------------------------------------------------------

commandWithArg("spe", "%S*", function(spec)
    local changed = spec ~= "" and ns.SetGearSpec(spec)
    local current = ns.GearSpec()
    say(ns.T(changed and "gear_set_ok" or "gear_set_usage", ns.GEAR_SPEC_LABEL[current] or current))
end)

command({ "sorts", "formateur" }, function()
    local missing = ns.TrainerSpellsDue(nil, nil, true)
    if #missing == 0 then
        local nextLevel, count = ns.NextTrainerLevel()
        if nextLevel then
            say(ns.T("trainer_uptodate_next", nextLevel, count))
        else
            say(ns.T("trainer_uptodate"))
        end
        return
    end
    say(ns.T("trainer_missing", #missing))
    sayList(missing, function(s)
        return string.format("%s : %s%s", ns.T("stats_lvl_prefix", s.level), s.name, s.race and ns.T("trainer_racial") or "")
    end)
    if #missing > MAX_LINES then print(ns.T("trainer_more", #missing - MAX_LINES)) end
end)

command({ "talent debug", "talents debug" }, function()
    say("diagnostic des talents :")
    for _, line in ipairs(ns.TalentPointsDebug()) do print("  · " .. line) end
end)

command({ "talent", "talents" }, function()
    local info = ns.TalentBannerRefresh(nil, true)
    if info and info.name then
        local rank = (info.rank and info.maxRank and info.maxRank > 1) and (" (rang " .. info.rank .. "/" .. info.maxRank .. ")") or ""
        local tree = info.tree and (" [" .. info.tree .. "]") or ""
        say(info.count .. " point(s) libre(s) → " .. info.name .. rank .. tree .. (info.why and (" — " .. info.why) or ""))
    elseif info then
        say(info.count .. " point(s) libre(s), aucun talent du plan trouvé dans ton arbre (onglet Talents, /chill talent debug).")
    else
        local level, name = ns.NextTalent()
        if level and name then
            say("aucun point libre. Prochain (niv. " .. level .. ") : " .. name .. ".")
        else
            say("aucun point de talent à dépenser.")
        end
    end
end)

-- Ce qui est autour de toi -----------------------------------------------------------------------

command({ "orphelines", "orphans" }, function()
    local orphans = ns.OrphanQuests()
    if #orphans == 0 then return say(ns.T("cmd_orphans_none")) end
    say(ns.T("cmd_orphans_count", #orphans))
    sayList(orphans, function(q)
        return string.format("[%d] %s%s", q.level or 0, q.title, q.zone and (" (" .. q.zone .. ")") or "")
    end)
end)

command({ "dangers" }, function()
    local list = ns.DangerousInZone()
    if #list == 0 then return say(ns.T("cmd_dangers_none")) end
    say(ns.T("cmd_dangers_count", #list))
    sayList(list, function(m)
        local level = m.min and (m.max and m.max ~= m.min and (m.min .. "-" .. m.max) or tostring(m.min)) or "?"
        local levelText = (ns.T("stats_lvl_prefix", m.min or 0):gsub(tostring(m.min or 0) .. "$", level))
        return string.format("%s (%s · %s%s)", m.nom, levelText, m.cls or "Normal", m.patrol and (" · " .. ns.T("alert_patrol")) or "")
    end)
end)

command({ "marchands", "vendors" }, function()
    local list = ns.LimitedVendorsInZone()
    if #list == 0 then return say(ns.T("cmd_vendors_none")) end
    say(ns.T("cmd_vendors_count", #list))
    sayList(list, function(v) return string.format("%s (%.1f, %.1f — %s)", v.nom, v.x, v.y, v.kind) end)
end)

command({ "cible" }, function()
    local names = ns.CurrentGuideTargetNames()
    local ok, status = ns.UpdateTargetMacro(names, 8)
    if ok then
        say(ns.T("cmd_macro_ok", ns.T(status == "created" and "cmd_macro_created" or "cmd_macro_updated"), table.concat(names, ", ")))
    else
        say(ns.T(status == "combat" and "cmd_macro_combat" or "cmd_macro_empty"))
    end
end)

command({ "cible off" }, function()
    say(ns.T(ns.DeleteTargetMacro() and "cmd_macro_deleted" or "cmd_macro_missing"))
end)

command({ "hv" }, function()
    local ok, err = ns.ScanAHUpgrades()
    if ok then
        say(ns.T("cmd_ah_started"))
    else
        say(ns.T(err == "cooldown" and "cmd_ah_cd" or "cmd_ah_open"))
    end
end)

-- Réglages oui / non -------------------------------------------------------------------------------

commandSwitch("vente", "helper_autosell_state", ns.SetAutoSell, ns.AutoSellEnabled)
commandSwitch("gossip", "helper_gossip_state", ns.SetSkipGossip, ns.SkipGossipEnabled)
commandSwitch("bulles", "helper_tooltips_state",
    function(on) ns.Store.UI().tooltips = on end,
    function() return ns.Store.UI().tooltips ~= false end)
-- BagBadges.lua se charge après ce fichier : ses fonctions se lisent à l'appel.
commandSwitch("badges", "helper_badges_state",
    function(on) ns.SetBagBadges(on) end,
    function() return ns.BagBadgesEnabled() end)
