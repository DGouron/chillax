-- Adapter MapPins : accès encapsulé à HereBeDragons-Pins-2.0 (fourni par Questie ou TomTom).

local _, ns = ...
local MapPins = {}
ns.MapPins = MapPins

function MapPins.GetLib()
    local stub = _G.LibStub
    if not stub then return nil end
    local ok, lib = pcall(stub, "HereBeDragons-Pins-2.0", true)
    return ok and lib or nil
end

function MapPins.RemoveAll(owner)
    local lib = MapPins.GetLib()
    if lib and lib.RemoveAllMinimapIcons then
        pcall(lib.RemoveAllMinimapIcons, lib, owner)
    end
end

function MapPins.AddMinimapIcon(owner, icon, uiMapId, x, y, showInParentZone, floatOnEdge)
    local lib = MapPins.GetLib()
    if not lib or not lib.AddMinimapIconMap then return false end
    local ok, added = pcall(lib.AddMinimapIconMap, lib, owner, icon, uiMapId, x, y, showInParentZone, floatOnEdge)
    return ok and (added ~= false)
end
