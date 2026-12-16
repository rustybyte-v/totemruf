-- Client/SpellBook.lua
-- Spellbook access: which totem spells (and which ranks) the player has
-- learned. Works with the modern C_SpellBook API and falls back to the
-- legacy spellbook functions. The element assignment comes from
-- Core/Catalog.lua; this module only reports what is learned.
local _, ns = ...

local SpellBook = {}
ns.SpellBook = SpellBook

--- Calls `callback` for every active (non-passive) spell of the player's
--- spellbook, lowest rank first.
---@param callback fun(name: string, subName: string|nil, spellID: integer, icon: any)
local function ForEachPlayerSpell(callback)
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local bank = Enum.SpellBookSpellBank.Player
        local spellType = Enum.SpellBookItemType.Spell
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if info then
                for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                    if item and item.itemType == spellType and not item.isPassive and item.name then
                        callback(item.name, item.subName, item.spellID, item.iconID)
                    end
                end
            end
        end
        return
    end
    -- Legacy API fallback.
    for tab = 1, GetNumSpellTabs() do
        local _, _, offset, count = GetSpellTabInfo(tab)
        for slot = offset + 1, offset + count do
            local kind, spellID = GetSpellBookItemInfo(slot, "spell")
            if kind == "SPELL" then
                local name, subName = GetSpellBookItemName(slot, "spell")
                callback(name, subName, spellID, GetSpellBookItemTexture(slot, "spell"))
            end
        end
    end
end

--- Localized names of the catalog's utility spells (they do not all
--- contain "Totem", e.g. "Call of the Elements").
---@return table<string, true>
function SpellBook.UtilityNames()
    local names = {}
    for _, entry in ipairs(ns.Catalog.utility) do
        local name = SpellBook.GetSpellName(entry.spellID)
        if name then names[name] = true end
    end
    return names
end

--- Totem spells of the spellbook: names containing "Totem" plus the
--- utility spells. One entry per spell; later (higher) ranks overwrite the
--- shown data and are collected in `ranks`.
---@return { name: string, rank: string|nil, spellID: integer, icon: any, ranks: table[] }[] totems sorted by name
function SpellBook.ScanTotems()
    local extra = SpellBook.UtilityNames()
    local byName, result = {}, {}
    ForEachPlayerSpell(function(name, subName, spellID, icon)
        if not name:lower():find("totem", 1, true) and not extra[name] then return end
        local entry = byName[name]
        if not entry then
            entry = { name = name, ranks = {} }
            byName[name] = entry
            result[#result + 1] = entry
        end
        -- Later spellbook entries are higher ranks; the shown data follows the last one.
        entry.rank, entry.spellID, entry.icon = subName, spellID, icon
        entry.ranks[#entry.ranks + 1] = { rank = subName, spellID = spellID }
    end)
    table.sort(result, function(a, b) return a.name < b.name end)
    return result
end

--- Names of every active spell the player has learned (any rank).
---@return table<string, true>
function SpellBook.LearnedNames()
    local names = {}
    ForEachPlayerSpell(function(name) names[name] = true end)
    return names
end

--- Localized spell name, nil when this client does not know the spell.
---@param spellID integer
---@return string|nil
function SpellBook.GetSpellName(spellID)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    return (GetSpellInfo(spellID))
end
