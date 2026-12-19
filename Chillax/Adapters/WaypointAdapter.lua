-- Adapter Waypoint : épingle Blizzard suivie + TomTom s'il est installé.

local _, ns = ...
local Waypoint = {}
ns.Waypoint = Waypoint

local tomtomPoint

function Waypoint.HasTomTom()
    return _G.TomTom ~= nil
end

-- Un lieu = { map, x, y } en 0-100, ou { npc } résolu en jeu par Questie (position réelle de Forever).
function ns.ResolvePlace(place)
    if type(place) ~= "table" then return nil end
    if place.npc and ns.Questie and ns.Questie.NpcPosition then
        local found = ns.Safe("position PNJ", function() return ns.Questie.NpcPosition(place.npc, place.map) end)
        if found then return found.map, found.x, found.y end
    end
    if place.map and place.x and place.y then return place.map, place.x, place.y end
end

function ns.ShowOnMap(place, title)
    local map, x, y = ns.ResolvePlace(place)
    if not map then
        print("|cffe2b657Chillax|r : pas de position connue pour « " .. (title or "?") .. " ».")
        return false
    end
    local nx, ny = x / 100, y / 100
    local tomtom = _G.TomTom
    if tomtom and tomtom.AddWaypoint then
        if tomtomPoint and tomtom.RemoveWaypoint then pcall(tomtom.RemoveWaypoint, tomtom, tomtomPoint) end
        local ok, point = pcall(tomtom.AddWaypoint, tomtom, map, nx, ny, { title = title, from = "Chillax", persistent = false, crazy = true })
        tomtomPoint = ok and point or nil
    end
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
        and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(map)) then
        if pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(map, nx, ny))
            and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
        end
    end
    -- Ouvrir la carte est interdit en combat : l'épingle et la flèche suffisent.
    if not (InCombatLockdown and InCombatLockdown()) then
        if OpenWorldMap then
            pcall(OpenWorldMap, map)
        elseif WorldMapFrame then
            pcall(ShowUIPanel, WorldMapFrame)
            if WorldMapFrame.SetMapID then pcall(WorldMapFrame.SetMapID, WorldMapFrame, map) end
        end
    end
    local info = C_Map and C_Map.GetMapInfo and ns.Safe("carte", function() return C_Map.GetMapInfo(map) end)
    print(string.format("|cffe2b657Chillax|r : %s, %s %.1f, %.1f", title or "lieu", info and info.name or ("carte " .. map), x, y))
    return true
end
