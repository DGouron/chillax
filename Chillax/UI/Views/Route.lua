-- Chillax : onglet Route (phases à gauche, détail de la phase choisie à droite).

local _, ns = ...
local UI = ns.UI
local C, F = UI.C, UI.F
local ICON, CHECKMARK, MAP_ICON, FINAL_ICON = UI.ICON, UI.CHECKMARK, UI.MAP_ICON, UI.FINAL_ICON
local hex, money, plural = UI.hex, UI.money, UI.plural
local selection, choose, hasTomTom = UI.selection, UI.choose, UI.hasTomTom
local left, right = UI.left, UI.right
local use, addSpace, addText, putText, rect = UI.use, UI.addSpace, UI.addText, UI.putText, UI.rect
local addCheck, putButton = UI.addCheck, UI.putButton
local beginCard, endCard = UI.beginCard, UI.endCard
local eyebrow, heading, section = UI.eyebrow, UI.heading, UI.section
local placeRow, drawNodes = UI.placeRow, UI.drawNodes

-- Le trajet (phases sans `cote`) est numéroté et linéaire : une seule phase « Tu es ici »,
-- une seule « Ensuite ». Les phases à côté (donjons en groupe, quête de classe) ne sont pas numérotées.
local function routeContext()
    local me = ns.Me()
    local here = ns.NextStep(me)
    local ctx = { me = me, level = me.level, here = here, legs = {}, sides = {}, number = {}, fit = {}, gap = {}, behind = {},
        relayed = {}, fast = ns.FastActive(me) }
    local _, states = ns.LegStates(me)
    local passedHere = here == nil
    ctx.phases = ns.RoutePhases(me)
    for _, phase in ipairs(ctx.phases) do
        if ns.ForWho(phase, me) then
            ctx.fit[phase], ctx.gap[phase] = ns.PhaseFit(phase, me.level)
            if phase.cote then
                table.insert(ctx.sides, phase)
            else
                local state = states[phase]
                ctx.behind[phase] = state.behind
                ctx.relayed[phase] = state.relayed
                table.insert(ctx.legs, phase)
                ctx.number[phase] = #ctx.legs
                if passedHere and not ctx.upNext and phase ~= here and not state.skipped and not state.status.allDone then
                    ctx.upNext = phase
                end
                if phase == here then passedHere = true end
            end
        end
    end
    -- Le moment idéal de chaque donjon à venir : une étape du trajet, sans l'y intercaler. Seules
    -- comptent les étapes encore à faire : un moment déjà passé glisse sur la prochaine.
    ctx.moment, ctx.dungeonsAt = {}, {}
    local open = {}
    for _, leg in ipairs(ctx.legs) do
        local state = states[leg]
        if not (state.skipped or state.behind or state.status.allDone) then table.insert(open, leg) end
    end
    for _, side in ipairs(ctx.sides) do
        if side.cote == "groupe" and ctx.fit[side] ~= "depassee" and not ns.PhaseStatus(side, me).allDone then
            local leg, target = ns.DungeonMoment(side, open)
            if leg then
                ctx.moment[side] = { leg = leg, level = target }
                ctx.dungeonsAt[leg] = ctx.dungeonsAt[leg] or {}
                table.insert(ctx.dungeonsAt[leg], side)
            end
        end
    end
    return ctx
end

-- « Les Mortemines en groupe » → « Les Mortemines ».
local function dungeonName(side)
    return side.court or (side.title or "?"):gsub(" en groupe$", "")
end

local function phaseLook(phase, status, ctx)
    local fit, gap = ctx.fit[phase], ctx.gap[phase] or 0
    if status.allDone then return "Terminée", C.done end
    if phase.cote == "groupe" then
        if fit == "depassee" then return "Dépassée", C.muted end
        if fit == "tot" then return "En groupe, plus tard", C.muted end
        return "En groupe, à l'occasion", C.azure
    end
    if phase.cote then return "Quête de classe", C.azure end
    if phase == ctx.here then
        if fit == "tot" then return "Tu es ici, il te manque " .. plural(gap, "niveau", "niveaux"), C.late end
        return "Tu es ici", C.gold
    end
    if ctx.relayed[phase] then return "Passée en Ultra fast", C.muted end
    if fit == "depassee" then return "Dépassée", C.muted end
    if ctx.behind[phase] then return "Laissée", C.muted end
    if phase == ctx.upNext then return "Ensuite", C.ink end
    return "Plus tard", C.muted
end

-- Il manque des niveaux pour l'étape en cours : ce qui peut combler, d'après ton journal et tes sorties.
local function renderCatchUp(phase, gap, ctx)
    local xpState = ns.Safe("XP", ns.XPState)
    local cur = UI.cur
    local top = beginCard()
    addText("Il te manque " .. plural(gap, "niveau", "niveaux") .. " pour cette étape.", F.heading, C.ink, 16, 4, cur.width - 32)
    if xpState and xpState.readyCount > 0 then
        addText(hex(C.gold) .. "Rends " .. plural(xpState.readyCount, "quête finie", "quêtes finies") .. "|r : +"
            .. xpState.ready .. " XP" .. (xpState.levelUpReady and ", de quoi passer un niveau." or "."),
            F.small, C.ink, 16, 3, cur.width - 32)
    end
    local elsewhere = ctx.journal and #ctx.journal.elsewhere or 0
    if elsewhere > 0 then
        addText("Ton journal a " .. plural(elsewhere, "quête", "quêtes") .. " hors de la route : c'est le bon moment.",
            F.small, C.ink, 16, 3, cur.width - 32)
    end
    for _, side in ipairs(ctx.sides) do
        if side.cote == "groupe" and ctx.fit[side] == "ok" and not ns.PhaseStatus(side, ctx.me).allDone then
            addText("En groupe à ton niveau : " .. side.title .. ".", F.small, C.ink, 16, 3, cur.width - 32)
            break
        end
    end
    addText("Sinon, l'onglet Quêtes liste ce que Questie voit autour de toi.", F.small, C.muted, 16, 2, cur.width - 32)
    endCard(top, C.late)
end

-- Quête finie dans le journal : à qui la rendre. Pas encore prise : qui la donne.
-- En cours : rien, Questie montre déjà les objectifs sur la carte.
local function questPlaces(step)
    local places = {}
    if not (ns.Questie and ns.Questie.QuestInfo) then return places end
    for _, questID in ipairs(ns.StepQuests(step)) do
        if not ns.QuestDone(questID) then
            local info = ns.Safe("quête Questie", function() return ns.Questie.QuestInfo(questID) end)
            if info then
                local inLog = ns.QuestInLog(questID)
                local complete = inLog and C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID)
                local npc = complete and info.finisherId or (not inLog and info.starterId) or nil
                if npc then
                    local who = ns.Questie.NpcName and ns.Safe("nom PNJ", function() return ns.Questie.NpcName(npc) end)
                    table.insert(places, {
                        npc = npc,
                        nom = (complete and "Rendre à " or "Prendre chez ") .. (who or "?"),
                        note = info.name,
                    })
                end
            end
        end
    end
    return places
end

-- Donjons : sur un donjon, l'étape du trajet où il tombe bien ; sur une étape, les donjons de ce moment-là.
local function renderDungeonMoment(phase, ctx)
    local cur = UI.cur
    local moment = ctx.moment and ctx.moment[phase]
    if moment then
        addSpace(4)
        local top = beginCard()
        local leg = moment.leg
        local when = leg == ctx.here and "pendant ton étape actuelle"
            or ("pendant l'étape " .. (ctx.number[leg] or "?") .. " de ta route")
        addText("Moment idéal : vers le niveau " .. moment.level .. ", " .. when .. ".", F.small, C.azure, 16, 3, cur.width - 32)
        addText(leg.title .. hex(C.muted) .. "  ·  " .. (leg.when or "") .. "|r", F.body, C.ink, 16, 4, cur.width - 32)
        putButton("Voir l'étape", function() choose("route", leg.id) end, 16, cur.y)
        cur.y = cur.y + 26
        endCard(top, C.azure)
        return
    end
    local dungeons = ctx.dungeonsAt and ctx.dungeonsAt[phase]
    if not dungeons then return end
    addSpace(4)
    local top = beginCard()
    addText("Bon moment pour un donjon, si un groupe se monte :", F.small, C.azure, 16, 4, cur.width - 32)
    for _, side in ipairs(dungeons) do
        local rowTop = cur.y
        local range = side.range and ("niveaux " .. side.range[1] .. " à " .. side.range[2]) or ""
        putText(dungeonName(side) .. hex(C.muted) .. "  ·  " .. range .. "|r", F.body, C.ink, 16, rowTop + 4, cur.width - 110)
        putButton("Voir", function() choose("route", side.id) end, cur.width - 80, rowTop, { width = 64 })
        cur.y = rowTop + 26
    end
    endCard(top, C.azure)
end

-- Titres des phases du plan qu'une alternative remplace.
local function replacedTitles(alt)
    local titles = {}
    for _, id in ipairs(ns.Replaced(alt)) do
        for _, phase in ipairs(ns.plan.phases or {}) do
            if phase.id == id then table.insert(titles, phase.title) break end
        end
    end
    return titles
end

-- Zone au choix : la zone du plan et ses alternatives du même créneau, un bouton par zone.
-- Le choix ne vaut que pour ce perso : un reroll peut voir autre chose que le main.
local function renderZoneChoice(phase, ctx)
    if phase.cote then return end
    local options = ns.ZoneOptions(phase, ctx.me)
    if #options < 2 then return end
    local cur = UI.cur
    local slot = ns.SlotOf(phase.id)
    section("Zone au choix")
    addText("Déjà vue avec un autre perso, ou envie d'ailleurs : une autre zone du même niveau prend cette place sur ta route.",
        F.small, C.muted, 0, 8)
    local instead = replacedTitles(phase)
    if #instead > 1 then
        addText(hex(C.gold) .. "Sur ta route à la place de :|r " .. table.concat(instead, ", ") .. ".", F.small, C.ink, 0, 8)
    end
    local buttonW = math.min(190, math.floor(cur.width * 0.5))
    for _, option in ipairs(options) do
        local active = option == phase
        local top = cur.y
        local optionInstead = replacedTitles(option)
        local label, title, why = option.court or option.title, option.title, option.why
        local note = (option.when or "") .. (option.zone and ("  ·  " .. option.zone) or "")
        if #optionInstead > 1 then
            why = (why and (why .. "\n\n") or "") .. "À la place de : " .. table.concat(optionInstead, ", ") .. "."
            note = note .. "  ·  à la place de " .. #optionInstead .. " étapes"
        end
        -- Sur une zone qui remplace plusieurs étapes, revenir en arrière rend toutes ces étapes, pas
        -- seulement la première : le bouton le dit.
        local planSteps = #optionInstead == 0 and replacedTitles(phase) or {}
        if #planSteps > 1 then
            label, title = "Route du plan", "Route du plan"
            why = "Reprendre les étapes du plan : " .. table.concat(planSteps, ", ") .. "."
            note = "reprend " .. #planSteps .. " étapes du plan"
        end
        putButton(label, function()
            ns.SetZone(slot, option.id)
            choose("route", option.id)
        end, 0, top, {
            active = active,
            color = active and C.gold or C.ink,
            width = buttonW,
            tooltip = { title, why },
        })
        if active then note = hex(C.gold) .. "Sur ta route|r" .. hex(C.muted) .. "  ·  " .. note .. "|r" end
        putText(note, F.small, C.muted, buttonW + 10, top + 5, cur.width - buttonW - 10)
        cur.y = top + 28
    end
    addSpace(2)
end

local function renderPhaseDetail(phase, ctx)
    local cur = UI.cur
    local status = ns.PhaseStatus(phase)
    local statusText, color = phaseLook(phase, status, ctx)
    eyebrow(hex(color) .. statusText .. "|r" .. hex(C.muted) .. "  ·  " .. (phase.when or "") .. "  ·  " .. (phase.zone or "") .. "|r")
    heading(ctx.number[phase] and (ctx.number[phase] .. ". " .. phase.title) or phase.title)
    local total = status.total
    local barTop = cur.y + 2
    rect(0, barTop, 160, 4, C.road, 1, "BORDER")
    if status.doneCount > 0 then rect(0, barTop, 160 * status.doneCount / math.max(total, 1), 4, C.done, 1, "ARTWORK") end
    putText(status.doneCount .. " sur " .. total, F.small, C.muted, 172, barTop - 5, 100)
    cur.y = barTop + 16
    if phase.why then addText(phase.why, F.body, C.muted, 0, 6) end
    local fit, gap = ctx.fit[phase], ctx.gap[phase] or 0
    if not status.allDone and ctx.relayed[phase] then
        addSpace(4)
        local top = beginCard()
        addText(ns.T and ns.T("route_passed_fast") or ("Passée en Ultra fast : tu as monté ces niveaux sur la route rapide, la route normale reprend à ton niveau. "
            .. "Ses étapes restent là si l'envie te prend."), F.small, C.muted, 16, 2, cur.width - 32)
        endCard(top, C.hairline)
    elseif not status.allDone and fit ~= "depassee" and ctx.behind[phase] then
        addSpace(4)
        local top = beginCard()
        addText("Laissée derrière toi : tu as déjà bouclé la suite du trajet, la route n'y revient pas. "
            .. "Ses étapes restent là si l'envie te prend.", F.small, C.muted, 16, 2, cur.width - 32)
        endCard(top, C.hairline)
    elseif not status.allDone and fit == "depassee" then
        addSpace(4)
        local top = beginCard()
        addText("Dépassée de " .. plural(gap, "niveau", "niveaux") .. " : ses quêtes ne te rapportent presque plus d'XP, "
            .. "la route passe à la suite. Tu peux quand même la finir pour l'histoire.", F.small, C.muted, 16, 2, cur.width - 32)
        endCard(top, C.hairline)
    elseif ctx.here == phase and fit == "tot" then
        addSpace(4)
        renderCatchUp(phase, gap, ctx)
    end
    -- Route rapide : comment rejoindre la zone, tant qu'aucune quête n'y est rendue.
    -- Les étapes du trajet (`voyage`) numérotées, celles déjà faites cochées (point de vol, foyer).
    if (phase.trajet or phase.voyage) and status.doneCount == 0 and not status.allDone then
        addSpace(4)
        local top = beginCard()
        addText(hex(C.gold) .. "Pour y aller|r", F.small, C.ink, 16, 3, cur.width - 32)
        if phase.trajet then addText(phase.trajet, F.small, C.muted, 16, 4, cur.width - 32) end
        for index, leg in ipairs(phase.voyage or {}) do
            local done = ns.LegDone and ns.LegDone(leg)
            local mark = done and ("|T" .. CHECKMARK .. ":12|t ") or (index .. ". ")
            addText(mark .. leg.texte .. (leg.note and (hex(C.muted) .. " · " .. leg.note .. "|r") or ""),
                F.small, done and C.muted or C.ink, 22, 2, cur.width - 38)
        end
        endCard(top, C.gold)
    end
    renderDungeonMoment(phase, ctx)
    renderZoneChoice(phase, ctx)
    local gearHints = ns.RouteGearHints and ns.RouteGearHints(phase) or {}
    if #gearHints > 0 then
        addSpace(4)
        local top = beginCard()
        local specKey = ns.GearSpec and ns.GearSpec() or "default"
        local specLabel = (ns.GEAR_SPEC_LABEL and ns.GEAR_SPEC_LABEL[specKey]) or specKey
        addText(hex(C.gold) .. (ns.T and ns.T("section_gear") or "Équipement conseillé") .. "|r"
            .. hex(C.muted) .. "  ·  " .. (ns.T and ns.T("gear_spec_label", specLabel) or ("Spé : " .. specLabel)) .. "|r",
            F.small, C.ink, 16, 3, cur.width - 32)
        for _, hint in ipairs(gearHints) do
            local vs = hint.equippedName and (hex(C.done) .. " (vs " .. hint.equippedName .. ")|r") or ""
            local line = (hint.item.nom or "?") .. vs .. (hint.source and (hex(C.muted) .. " · " .. hint.source .. "|r") or "")
            addText("• " .. line, F.small, C.ink, 20, 2, cur.width - 36)
        end
        endCard(top, C.azure)
    end
    section(ns.T and ns.T("section_steps") or "Étapes")
    local detailShown = false
    for stepIndex, step in ipairs(phase.steps) do
        local s = status.statuses[stepIndex]
        if not s.hidden then
            local label = step.label
            if s.auto then
                label = label .. hex(C.done) .. "  validée par tes quêtes|r"
            elseif s.progress then
                label = label .. hex(C.azure) .. "  dans ton journal|r"
            elseif step.option and not s.done then
                label = label .. hex(C.muted) .. "  facultatif|r"
            end
            addCheck(label, s.done, not s.auto, function(checked)
                ns.SetManual(step.id, checked)
            end, nil, 0)
            -- Seul le détail de la prochaine étape obligatoire s'affiche ; une étape facultative garde le sien.
            if not s.done and (step.option or not detailShown) then
                if step.detail then addText(step.detail, F.body, C.muted, 26, 6, cur.width - 26) end
                for _, place in ipairs(step.ou or {}) do
                    cur.y = cur.y + 2
                    placeRow(place, step.label)
                end
                -- Les PNJ des quêtes de l'étape, d'après Questie : qui la donne, ou à qui la rendre.
                for _, place in ipairs(questPlaces(step)) do
                    cur.y = cur.y + 2
                    placeRow(place, step.label)
                end
                if not step.option then detailShown = true end
                addSpace(4)
            end
        end
    end
    -- Les quêtes du journal que la route ne cite pas mais qui se rendent ou se jouent ici.
    local extra = ctx.journal and ctx.journal.byPhase[phase.id]
    if extra and #extra > 0 then
        section("Aussi dans ton journal")
        for _, item in ipairs(extra) do
            local quest = item.quest
            if quest.complete and quest.finisherId then
                cur.y = cur.y + 2
                placeRow({ npc = quest.finisherId, map = item.map, zone = ns.MapName(item.map),
                    nom = "Rendre à " .. (quest.finisher or "?"), note = quest.title }, quest.title)
            else
                local state = quest.complete and (hex(C.done) .. "finie|r") or (hex(C.muted) .. "en cours|r")
                addText(quest.title .. "  " .. state, F.body, C.ink, 14, 5, cur.width - 14)
            end
        end
    end
    if ctx.here == phase then
        local talentLevel, talent = ns.NextTalent()
        if talent then
            addSpace(10)
            local top = beginCard()
            addText("Prochain talent, au niveau " .. talentLevel, F.small, C.azure, 16, 3)
            addText(talent, F.heading, C.ink, 16, 2)
            endCard(top, C.azure)
        end
    end
end

local function renderCapSummary()
    local cur = UI.cur
    local level = UnitLevel("player")
    eyebrow("Niveau " .. level .. " sur 60")
    heading("Cap sur 60")
    addText("Métiers montés, monture, et tout le reste du monde à voir. Pas de course.", F.body, C.muted, 0, 12)
    local objectifs, notLearned = ns.Objectifs()
    for _, objectif in ipairs(objectifs) do
        local items, focus = ns.RouteState(objectif)
        local skill = objectif.skill and ns.Skill(objectif.skill)
        local nextItem = focus and items[focus]
        local top = beginCard()
        addText(objectif.titre, F.heading, C.ink, 16, 3, cur.width - 140)
        if skill then putText((skill.rank or 0) .. " / " .. (skill.max or 0), F.small, C.muted, cur.width - 120, top + 14, 104, "RIGHT") end
        if nextItem then
            local tag = nextItem.status.now and (hex(C.gold) .. "Maintenant : |r") or (hex(C.muted) .. "Ensuite : |r")
            local hint = nextItem.palier.gisement and ns.Safe("gisements", function() return ns.FarmHint(objectif) end)
            addText(tag .. nextItem.palier.label .. (hint and (hex(C.muted) .. "  ·  " .. hint.zone.zone .. "|r") or ""),
                F.body, C.ink, 16, 2, cur.width - 32)
        else
            addText("Tout est fait.", F.body, C.done, 16, 2)
        end
        endCard(top, nextItem and nextItem.status.now and C.gold or C.hairline)
    end
    if #notLearned > 0 then
        local names = {}
        for _, objectif in ipairs(notLearned) do table.insert(names, objectif.skill) end
        addText("Pas appris sur ce perso : " .. table.concat(names, ", ") .. ".", F.small, C.muted, 0, 10)
    end
    putButton("Ouvrir les métiers", function() UI.goTab("metiers") end, 0, cur.y)
    addSpace(30)
end

local function phaseNode(phase, ctx, selected)
    local status = ns.PhaseStatus(phase)
    local statusText, color = phaseLook(phase, status, ctx)
    local extra = ctx.journal and ctx.journal.byPhase[phase.id]
    local journalTag = (extra and #extra > 0) and (" · " .. #extra .. " du journal") or ""
    -- Le choix de zone ne se signale que sur une phase encore devant soi.
    local ahead = not status.allDone and statusText ~= "Dépassée" and statusText ~= "Laissée"
    local choiceTag = (ahead and not phase.cote and #ns.ZoneOptions(phase, ctx.me) > 1) and " · zone au choix" or ""
    local dungeonTag = ""
    local moment = ctx.moment and ctx.moment[phase]
    if moment and ctx.number[moment.leg] then
        dungeonTag = " · idéal à l'étape " .. ctx.number[moment.leg]
    end
    local dungeons = ctx.dungeonsAt and ctx.dungeonsAt[phase]
    if dungeons then
        local names = {}
        for _, side in ipairs(dungeons) do table.insert(names, dungeonName(side)) end
        dungeonTag = hex(C.azure) .. " · donjon : " .. table.concat(names, ", ") .. "|r"
    end
    return {
        title = phase.title,
        meta = hex(color) .. statusText .. "|r · " .. (phase.when or "") .. journalTag .. choiceTag .. dungeonTag,
        icon = phase.icon and (ICON .. phase.icon),
        color = color,
        number = ctx.number[phase] and tostring(ctx.number[phase]) or nil,
        done = status.allDone,
        here = ctx.here == phase,
        dim = statusText == "Plus tard" or statusText == "Dépassée" or statusText == "Laissée",
        -- La sélection suit le créneau : changer de zone garde la phase ouverte.
        selected = ns.Covers(phase, selected) or ns.Covers(phase, ns.SlotOf(selected)),
        onClick = function() choose("route", phase.id) end,
    }
end

-- Là où tu es, quand ce n'est pas l'étape en cours : quêtes à rendre et formations dues ici.
local function renderHere(map)
    local things = ns.ThingsHere(map)
    eyebrow("Là où tu es")
    heading(ns.MapName(map) or ns.Zone() or "Ici")
    if #things == 0 then
        addText("Rien à rendre ni à apprendre ici.", F.body, C.muted)
        return
    end
    for _, thing in ipairs(things) do
        local name = thing.kind == "rendre" and ("Rendre à " .. (thing.who or "?")) or thing.label
        local note = thing.kind == "rendre" and thing.label or (thing.who and ("chez " .. thing.who) or nil)
        local place = thing.place
        placeRow({ npc = place.npc, map = place.map, x = place.x, y = place.y, zone = ns.MapName(map), nom = name, note = note }, name)
    end
end

local function renderLive(ctx)
    local cur = UI.cur
    local xpState = ns.Safe("XP", ns.XPState)
    local gold = ns.Safe("or", ns.GoldState)
    local width = cur.width - 32
    local top = beginCard()
    if xpState and xpState.xpMax > 0 and ctx.level < 60 then
        local barTop = cur.y + 2
        local fill = math.min(xpState.xp / xpState.xpMax, 1)
        local withReady = math.min((xpState.xp + xpState.ready) / xpState.xpMax, 1)
        rect(16, barTop, width, 6, C.road, 1, "BORDER")
        if withReady > fill then rect(16, barTop, width * withReady, 6, C.gold, 0.35, "ARTWORK", 0) end
        rect(16, barTop, math.max(width * fill, 1), 6, C.gold, 1, "ARTWORK", 1)
        cur.y = barTop + 13
        local line = math.floor(fill * 100) .. " % vers le niveau " .. (ctx.level + 1)
        if xpState.readyCount > 0 then line = line .. hex(C.gold) .. "  ·  +" .. xpState.ready .. " XP à rendre|r" end
        addText(line, F.small, C.ink, 16, 3, width)
        if xpState.levelUpReady then
            addText("Rends tes quêtes finies : tu passes niveau " .. (ctx.level + 1) .. ".", F.small, C.gold, 16, 3, width)
        end
    end
    if gold then
        local line = "Or : " .. money(gold.money)
        if gold.session and gold.session ~= 0 then
            line = line .. hex(C.muted) .. "  ·  " .. (gold.session > 0 and "+" or "-") .. money(math.abs(gold.session)) .. " cette session|r"
        end
        addText(line, F.small, C.ink, 16, 3, width)
        if gold.goal then
            local eta = gold.eta and (", dans " .. ns.Duration(gold.eta) .. " à ce rythme") or ""
            addText("Prochain cap : " .. gold.goal.label .. eta, F.small, C.muted, 16, 2, width)
        end
    end
    endCard(top, C.hairline)
end

-- Ultra fast : une case pour passer sur la route rapide, et le niveau où elle rend la main à la route
-- normale. Le réglage vaut pour ce perso seulement.
local function renderFastToggle(ctx)
    if #(ns.plan.rapide or {}) == 0 then return end
    local cur = UI.cur
    local settings = ns.FastSettings(ctx.me)
    local width = cur.width - 32
    local top = beginCard()
    addCheck("Ultra fast", settings.on, true, function(checked) ns.SetFast(checked) end,
        ctx.fast and C.gold or C.ink, 12, width)
    if not settings.on then
        addText("Une route pour monter vite : les zones qui paient le plus d'XP de quêtes dans Forever, sans détour "
            .. "ni élite. Pratique pour un reroll ; décoche quand tu veux.", F.small, C.muted, 16, 4, width)
    else
        local target = settings.cible
        local line
        if ctx.fast then
            line = target and ("S'arrête au niveau " .. target .. ", puis la route normale reprend.")
                or "Jusqu'au niveau 60."
        else
            line = "Fini au niveau " .. target .. " : la route normale a repris à ton niveau."
        end
        addText(line, F.small, ctx.fast and C.ink or C.muted, 16, 4, width)
        local rowTop = cur.y + 2
        local lowest = math.min(ctx.level + 1, 59)
        local x = 16
        x = x + putButton("-", function() ns.SetFastTarget(math.max(lowest, (target or 60) - 1)) end, x, rowTop,
            { width = 28, tooltip = { "Niveau cible", "Un niveau de moins avant de repasser en route normale." } }) + 6
        x = x + putButton("+", function() ns.SetFastTarget(target and target + 1 or nil) end, x, rowTop,
            { width = 28, tooltip = { "Niveau cible", "Un niveau de plus." } }) + 6
        putButton("Jusqu'à 60", function() ns.SetFastTarget(nil) end, x, rowTop,
            { active = target == nil, color = target == nil and C.gold or C.ink })
        cur.y = rowTop + 30
        if ctx.fast then
            local guide = settings.guide ~= false
            addCheck("Flèche de guidage", guide, true, function(checked) ns.SetGuideOption("guide", checked) end,
                guide and C.ink or C.muted, 12, width)
            addCheck("Cacher le suivi Questie (il revient à l'arrêt)", settings.questie ~= false, guide,
                function(checked) ns.SetGuideOption("questie", checked) end, C.muted, 12, width)
            addCheck("Tournée numérotée sur la carte et la minicarte", settings.carte ~= false, guide,
                function(checked) ns.SetGuideOption("carte", checked) end, C.muted, 12, width)
        end
    end
    endCard(top, ctx.fast and C.gold or C.hairline)
end

-- Ultra fast : la tournée du hub en cours, geste par geste, dans l'ordre le plus court.
local function renderGestureTour(ctx)
    if not ctx.fast or not ns.HubGestures then return end
    local hub = ns.Safe("guidage", ns.HubGestures)
    if not hub then return end
    local cur = UI.cur
    local width = cur.width - 32
    local top = beginCard()
    addText(hex(C.gold) .. "Dans l'ordre|r · " .. (hub.step.label or "hub"), F.heading, C.ink, 16, 6, width)
    local tour = ns.GestureTour(hub, ns.PlayerSpot())
    if #tour == 0 then
        addText("Rien de prenable pour l'instant : un niveau ou la quête d'avant manque.", F.small, C.muted, 16, 4, width)
    end
    for index, item in ipairs(tour) do
        local gesture = item.gesture
        local look = ns.GESTURE_LOOK[gesture.kind]
        local where = ns.GestureWhere(gesture, item.point)
        if gesture.timed then
            where = (where and (where .. " · ") or "") .. hex(C.alert) .. "chrono " .. ns.ChronoText(ns.ChronoLeft(gesture)) .. "|r"
        elseif item.detour then
            where = (where and (where .. " · ") or "") .. hex(C.done) .. ns.DetourText(item.detour) .. "|r"
        end
        addText(string.format("%s%d. %s|r  %s%s", hex(C[look[2]]), index, look[1], gesture.name,
            where and (hex(C.muted) .. " · " .. where .. "|r") or ""), F.small, index == 1 and C.ink or C.muted, 16, 3, width)
    end
    local first = tour[1]
    if first and first.point and first.point.map then
        cur.y = cur.y + 4
        putButton("Carte", function() ns.ShowOnMap(first.point, first.gesture.name) end, 16, cur.y,
            { icon = MAP_ICON, width = 74, tooltip = { "Premier geste", "Épingle sur ta carte" .. (hasTomTom() and " et flèche TomTom." or ".") } })
        cur.y = cur.y + 28
    end
    endCard(top, C.azure)
end

local function renderDirectorCard()
    if not ns.Direct then return end
    local rec = ns.Safe("director", function() return ns.Direct() end)
    if not rec or not rec.primary then return end
    local cur = UI.cur
    local p = rec.primary
    local top = beginCard()
    local tag = p.pinned and (" · " .. hex(C.gold) .. ns.T("director_pinned") .. "|r") or ""
    local mainRowY = cur.y
    local btnRight = cur.width - 14
    local mainBtnW = 0
    if rec.pinned then
        local w = putButton(ns.T("director_unpin"), function()
            ns.ClearPinnedGoal()
            UI.render()
        end, btnRight - 64, mainRowY + 4, { color = C.muted, height = 24 })
        btnRight = btnRight - w - 6
        mainBtnW = mainBtnW + w + 6
    end
    if p.phase or p.tab then
        local w = putButton(ns.T("director_follow"), function()
            ns.FollowCandidate(p, true)
            UI.render()
        end, btnRight - 72, mainRowY + 4, { active = p.pinned, color = C.gold, height = 24 })
        mainBtnW = mainBtnW + w + 12
    end
    addText(hex(C.gold) .. ns.T("director_eyebrow") .. "|r" .. tag, F.small, C.ink, 16, 2, cur.width - 32 - mainBtnW)
    addText(p.title, F.heading, C.ink, 16, 2, cur.width - 32 - mainBtnW)
    if p.summary and p.summary ~= "" then
        addText(p.summary, F.small, C.muted, 16, 6, cur.width - 32)
    end
    if #rec.alternatives > 0 then
        rect(16, cur.y, cur.width - 32, 1, C.hairline, 1, "BORDER")
        cur.y = cur.y + 6
        addText(ns.T("director_other_paths"), F.small, C.muted, 16, 4, cur.width - 32)
        for _, alt in ipairs(rec.alternatives) do
            local label = alt.title .. (alt.summary and (hex(C.muted) .. " · " .. alt.summary .. "|r") or "")
            local rowY = cur.y
            local btnW = 72
            putButton(ns.T("director_follow"), function()
                ns.FollowCandidate(alt, true)
                UI.render()
            end, cur.width - 14 - btnW, rowY, { color = C.azure, height = 22 })
            putText(label, F.small, C.ink, 16, rowY + 4, cur.width - 32 - btnW - 10)
            cur.y = rowY + 26
        end
    end
    endCard(top, C.gold)
    addSpace(8)
end

local function renderRoute()
    local ctx = routeContext()
    if ctx.me.profil == "mule" then
        use(left)
        eyebrow("Profil mule")
        addText("Pas de route pour ce perso : les sacs, l'or et les métiers suffisent.", F.body, C.muted, 0, 10)
        putButton("Lui donner une route", function() ns.SetProfil("route") end, 0, UI.cur.y)
        UI.cur.y = UI.cur.y + 32
        renderLive(ctx)
        use(right)
        renderCapSummary()
        return
    end
    ctx.journal = ns.Safe("journal → route", ns.JournalOnRoute)
    local level = UnitLevel("player")
    local map = ns.CurrentMap()
    local offRoute = ctx.here ~= nil and map ~= nil and ctx.here.maps ~= nil and not ns.PhaseHasMap(ctx.here, map)
    local selected = selection("route")
    -- Une phase choisie sur l'autre route (Ultra fast coché ou décoché depuis) n'est plus là.
    local known = selected == "cap60" or selected == "ici"
    for _, phase in ipairs(ctx.phases) do
        if selected and (ns.Covers(phase, selected) or ns.Covers(phase, ns.SlotOf(selected))) then known = true break end
    end
    if not selected or not known or (selected == "ici" and not offRoute) then
        selected = ctx.here and ctx.here.id or "cap60"
    end

    use(left)
    local cur = UI.cur
    eyebrow(ctx.fast and "Ta route · Ultra fast" or "Ta route")
    addText("Niveau " .. level .. " · " .. (ns.Zone() or "?"), F.small, C.muted, 0, 10)
    renderFastToggle(ctx)
    renderGestureTour(ctx)
    renderLive(ctx)
    -- Hors de l'étape en cours : la route ne t'oublie pas, elle dit ce qu'il y a ici.
    if offRoute then
        local things = ns.Safe("autour de toi", function() return ns.ThingsHere(map) end, {}) or {}
        local top = beginCard()
        addText("Tu es à " .. (ns.MapName(map) or ns.Zone() or "?") .. ", hors de l'étape en cours.", F.small, C.ink, 16, 4, cur.width - 32)
        for _, leg in ipairs(ctx.legs) do
            if leg ~= ctx.here and ctx.fit[leg] ~= "depassee" and not ctx.behind[leg] and ns.PhaseHasMap(leg, map)
                and not ns.PhaseStatus(leg).allDone then
                addText("Ta route y repasse à l'étape " .. ctx.number[leg] .. " : " .. leg.title .. ".", F.small, C.muted, 16, 4, cur.width - 32)
                break
            end
        end
        if #things > 0 then
            addText(hex(C.gold) .. #things .. " chose" .. (#things > 1 and "s" or "") .. " à faire ici|r", F.heading, C.ink, 16, 6, cur.width - 32)
            putButton("Voir", function() choose("route", "ici") end, 16, cur.y)
            cur.y = cur.y + 28
        else
            addText("Rien à rendre ni à apprendre ici : profite du paysage.", F.small, C.muted, 16, 2, cur.width - 32)
        end
        endCard(top, #things > 0 and C.gold or C.hairline)
    end
    local nodes = {}
    for _, phase in ipairs(ctx.legs) do
        table.insert(nodes, phaseNode(phase, ctx, selected))
    end
    table.insert(nodes, {
        title = "Cap sur 60",
        meta = "Métiers, destrier, le monde",
        icon = FINAL_ICON,
        color = level >= 60 and C.done or C.gold,
        number = "60",
        done = level >= 60,
        selected = selected == "cap60",
        onClick = function() choose("route", "cap60") end,
    })
    drawNodes(nodes)

    if #ctx.sides > 0 then
        addSpace(8)
        eyebrow("À côté de la route")
        addText("Pas des étapes du trajet : des sorties en groupe et tes quêtes de classe, quand l'occasion vient.",
            F.small, C.muted, 0, 10)
        local sideNodes = {}
        for _, phase in ipairs(ctx.sides) do
            table.insert(sideNodes, phaseNode(phase, ctx, selected))
        end
        drawNodes(sideNodes, true)
    end

    use(right)
    renderDirectorCard()
    if selected == "cap60" then
        renderCapSummary()
        return
    end
    if selected == "ici" then
        renderHere(map)
        return
    end
    local selectedSlot = ns.SlotOf(selected)
    for _, phase in ipairs(ctx.phases) do
        if (ns.Covers(phase, selected) or ns.Covers(phase, selectedSlot)) and ns.ForWho(phase, ctx.me) then
            renderPhaseDetail(phase, ctx)
            return
        end
    end
    renderCapSummary()
end

UI.RegisterTab({
    key = "route",
    label = "Route",
    order = 10,
    split = true,
    render = renderRoute,
})
