-- Core/Catalog.lua
-- Totem catalog: element assignment, stable keys and order of every totem.
--
-- spellID is the rank-1 spell; the client resolves the localized name and the
-- icon from it, and the spellbook decides whether (and which rank) is learned.
-- Entries the client does not know are skipped, never guessed. Pure logic:
-- the client functions are passed in (see Catalog.Build).
local _, ns = ...

local Catalog = {}
ns.Catalog = Catalog

---@class TotemrufCatalogEntry
---@field key string       stable key, e.g. "stoneskin"
---@field spellID integer  rank-1 spell
---@field element string   element key (added on load)
---@field order integer    position within the element (added on load)

--- Totems per element, in ring order.
---@type table<string, TotemrufCatalogEntry[]>
Catalog.list = {
    earth = {
        { key = "stoneskin",        spellID = 8071 },
        { key = "earthbind",        spellID = 2484 },
        { key = "stoneclaw",        spellID = 5730 },
        { key = "strength_of_earth", spellID = 8075 },
        { key = "tremor",           spellID = 8143 },
    },
    fire = {
        { key = "searing",          spellID = 3599 },
        { key = "fire_nova",        spellID = 1535 },
        { key = "frost_resistance", spellID = 8181 },
        { key = "magma",            spellID = 8190 },
        { key = "flametongue",      spellID = 8227 },
    },
    water = {
        { key = "healing_stream",   spellID = 5394 },
        { key = "poison_cleansing", spellID = 8166 },
        { key = "mana_spring",      spellID = 5675 },
        { key = "fire_resistance",  spellID = 8184 },
        { key = "disease_cleansing", spellID = 8170 },
        { key = "mana_tide",        spellID = 16190 },
    },
    air = {
        { key = "grounding",        spellID = 8177 },
        { key = "nature_resistance", spellID = 10595 },
        { key = "windfury",         spellID = 8512 },
        { key = "sentry",           spellID = 6495 },
        { key = "windwall",         spellID = 15107 },
        { key = "grace_of_air",     spellID = 8835 },
        { key = "tranquil_air",     spellID = 25908 },
    },
}

--- Totem spells without an element (seen in the WoW Forever spellbook).
--- Call of the Elements uses the ID from later clients and only appears if
--- this client knows it.
Catalog.utility = {
    { key = "totemic_call",         spellID = 437009 },
    { key = "totemic_recall",       spellID = 36936 },
    { key = "call_of_the_elements", spellID = 66842 },
}

local byKey, bySpellID = {}, {}
for elementKey, list in pairs(Catalog.list) do
    for order, entry in ipairs(list) do
        entry.element, entry.order = elementKey, order
        assert(not byKey[entry.key], "duplicate totem key " .. entry.key)
        byKey[entry.key] = entry
        bySpellID[entry.spellID] = entry
    end
end

--- Catalog entry by stable key.
---@param key string
---@return TotemrufCatalogEntry|nil
function Catalog.GetTotem(key)
    return byKey[key]
end

--- Catalog entry by its rank-1 spell ID.
---@param spellID integer
---@return TotemrufCatalogEntry|nil
function Catalog.BySpellID(spellID)
    return bySpellID[spellID]
end

--- Entries of one element in ring order.
---@param elementKey string
---@return TotemrufCatalogEntry[]
function Catalog.ForElement(elementKey)
    return Catalog.list[elementKey] or {}
end

--- Number of a spellbook rank text ("Rank 3" -> "3").
---@param rank string|nil
---@return string|nil
function Catalog.RankNumber(rank)
    return rank and (rank:match("%d+") or rank) or nil
end

--- All learned ranks except the highest, highest first: the rank fan of a
--- totem. `spell` uses the client's "Name(Rank N)" form, which casts exactly
--- that rank.
---@param name string spell name
---@param ranks { rank: string, spellID: integer }[]|nil learned ranks, lowest first
---@return { spell: string, label: string, spellID: integer }[]
function Catalog.LowerRanks(name, ranks)
    local result = {}
    if not ranks or #ranks < 2 then return result end
    for i = #ranks - 1, 1, -1 do
        local r = ranks[i]
        if r.rank and r.rank ~= "" then
            result[#result + 1] = { spell = name .. "(" .. r.rank .. ")", label = Catalog.RankNumber(r.rank), spellID = r.spellID }
        end
    end
    return result
end

---@class TotemrufSlot
---@field key string
---@field element string|nil
---@field name string        localized spell name
---@field icon any
---@field spellID integer    highest learned rank (or rank 1)
---@field status string      "ready" | "locked"
---@field ranks table[]|nil  lower ranks (Catalog.LowerRanks)
---@field rankLabel string|nil number of the highest learned rank

--- Builds the ring content from the catalog and the spellbook.
---@param resolveName fun(spellID: integer): string|nil localized name, nil = unknown to this client
---@param resolveIcon fun(spellID: integer): any
---@param learned table<string, table> spellbook entries by name ({ icon, spellID, ranks })
---@return table<string, TotemrufSlot[]> byElement
---@return string[] unmatched learned totem spells without a catalog entry
---@return TotemrufSlot[] utility the utility spells
function Catalog.Build(resolveName, resolveIcon, learned)
    local byElement, matched = {}, {}
    for _, element in ipairs(ns.Elements.list) do
        local slots = {}
        for _, entry in ipairs(Catalog.ForElement(element.key)) do
            local name = resolveName(entry.spellID)
            if name then
                local known = learned[name]
                if known then matched[name] = true end
                slots[#slots + 1] = {
                    key = entry.key,
                    element = element.key,
                    name = name,
                    icon = (known and known.icon) or resolveIcon(entry.spellID),
                    spellID = (known and known.spellID) or entry.spellID,
                    status = known and "ready" or "locked",
                    ranks = known and Catalog.LowerRanks(name, known.ranks) or {},
                    rankLabel = known and known.ranks and #known.ranks > 1 and Catalog.RankNumber(known.ranks[#known.ranks].rank) or nil,
                }
            end
        end
        byElement[element.key] = slots
    end
    local utility = {}
    for _, entry in ipairs(Catalog.utility) do
        local name = resolveName(entry.spellID)
        if name then
            local known = learned[name]
            if known then matched[name] = true end
            utility[#utility + 1] = {
                key = entry.key, name = name,
                icon = (known and known.icon) or resolveIcon(entry.spellID),
                spellID = (known and known.spellID) or entry.spellID,
                status = known and "ready" or "locked",
            }
        end
    end
    local unmatched = {}
    for name in pairs(learned) do
        if not matched[name] then unmatched[#unmatched + 1] = name end
    end
    table.sort(unmatched)
    return byElement, unmatched, utility
end
