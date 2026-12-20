-- Objets de quête à utiliser (cor, fiole, totem…). La flèche cache le suivi de Questie, qui les montrait :
-- on les retrouve ici, ceux des quêtes suivies d'abord, puis tout objet de quête du sac qui a un effet
-- « Utilise » (le cor de Kerlonian n'est rattaché à sa quête ni par le jeu ni par Questie).

local _, ns = ...

ns.QUEST_ITEMS_MAX = 4
local QUEST_CLASS = 12 -- Enum.ItemClass.Questitem

-- Le sort lancé à l'usage : sans lui, l'objet ne s'utilise pas (une simple pièce à rapporter).
local function useSpell(id)
    local get = (C_Item and C_Item.GetItemSpell) or GetItemSpell
    if not get then return nil end
    local ok, name = pcall(get, id)
    return ok and name or nil
end

-- L'objet que le jeu attache à une quête du journal, même absent de la base Questie.
local function nativeItem(questID)
    if not (GetQuestLogSpecialItemInfo and C_QuestLog and C_QuestLog.GetLogIndexForQuestID) then return nil end
    local okIndex, index = pcall(C_QuestLog.GetLogIndexForQuestID, questID)
    if not okIndex or type(index) ~= "number" or index <= 0 then return nil end
    local ok, link = pcall(GetQuestLogSpecialItemInfo, index)
    return ok and type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- Liste ordonnée de { id, quest, name, icon, count } : les objets possédés et utilisables des quêtes
-- données (dans leur ordre), puis les autres objets de quête utilisables du sac (quest = nil).
function ns.QuestUseItems(questIDs, limit)
    limit = limit or ns.QUEST_ITEMS_MAX
    local bags = ns.Bags().items
    local owned = {}
    for _, entry in ipairs(bags) do owned[entry.id] = entry end
    local list, seen = {}, {}
    local function add(id, quest)
        local entry = id and owned[id]
        if not entry or seen[id] or #list >= limit or not useSpell(id) then return end
        seen[id] = true
        table.insert(list, { id = id, quest = quest, name = entry.name, icon = entry.texture, count = entry.count })
    end
    for _, quest in ipairs(questIDs or {}) do
        add(nativeItem(quest), quest)
        local fromDB = ns.Questie and ns.Questie.QuestItemIds and ns.Questie.QuestItemIds(quest) or {}
        for _, id in ipairs(fromDB) do add(id, quest) end
    end
    for _, entry in ipairs(bags) do
        if entry.classID == QUEST_CLASS then add(entry.id, nil) end
    end
    return list
end
