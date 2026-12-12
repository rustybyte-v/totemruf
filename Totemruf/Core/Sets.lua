-- Core/Sets.lua
-- Totem sets: up to Sets.MAX named sets per profile. A set is an ordered list
-- of 1..Sets.MAX_TOTEMS totems (several of one element allowed) with a
-- behavior:
--   "ring"     choose in the set ring
--   "sequence" each key press places the next totem of the list
--   "call"     enter the marked totems into the Blizzard totem bar and cast
--              Call of the Elements (all at once). The totem bar has one place
--              per element, so at most one totem per element is marked.
-- Nothing is ever placed without a key press (game rule: one hardware event,
-- one spell). Pure logic.
local _, ns = ...

local Sets = {}
ns.Sets = Sets

---@class TotemrufSetEntry
---@field key string        catalog key of the totem
---@field rank string|nil    fixed rank ("Rank 2"), nil = highest learned
---@field call true|nil      marked for Call of the Elements

---@class TotemrufSet
---@field name string
---@field behavior "ring"|"sequence"|"call"
---@field list TotemrufSetEntry[]
---@field auto table<string, true|nil> situations in which the set becomes active
---@field icon number|string|nil own icon (nil = icon of the first totem)

--- Most sets per profile.
Sets.MAX = 6
--- Most totems per set.
Sets.MAX_TOTEMS = 8
--- Valid behaviors.
Sets.BEHAVIORS = { ring = true, sequence = true, call = true }
--- "In sequence" starts over at the first totem after this many seconds
--- without a press (0 = only when combat starts or ends).
Sets.SEQUENCE_RESET = 10
--- Largest selectable reset time.
Sets.SEQUENCE_RESET_MAX = 60

--- Reset time of "in sequence" in whole seconds within [0, SEQUENCE_RESET_MAX].
---@param seconds any
---@return integer
function Sets.ClampReset(seconds)
    if type(seconds) ~= "number" or seconds ~= seconds then return Sets.SEQUENCE_RESET end
    seconds = math.floor(seconds + 0.5)
    if seconds < 0 then return 0 end
    if seconds > Sets.SEQUENCE_RESET_MAX then return Sets.SEQUENCE_RESET_MAX end
    return seconds
end

-- Blizzard totem bar (multi-cast) action slot of an element on the Call of the
-- Elements page: 132 + totem slot (fire 1, earth 2, water 3, air 4).
-- Confirmed in WoW Forever: earth 134, fire 133, water 135, air 136.
Sets.MULTICAST_BASE = 132
Sets.TOTEM_SLOT = { fire = 1, earth = 2, water = 3, air = 4 }

--- Action slot of the Blizzard totem bar (multi-cast) for an element:
--- 132 + totem slot (fire 1, earth 2, water 3, air 4) on the Call of the
--- Elements page. Confirmed in WoW Forever: earth 134, fire 133, water 135,
--- air 136.
---@param elementKey string
---@param page? integer totem bar page, default 1
---@return integer
function Sets.MultiCastAction(elementKey, page)
    return Sets.MULTICAST_BASE + ((page or 1) - 1) * 4 + Sets.TOTEM_SLOT[elementKey]
end

--- Name of the secure button that enters the totem of element `k`
--- (Elements.list order) of set `i` into the totem bar.
---@param i integer set index
---@param k integer element index
---@return string
function Sets.SlotButtonName(i, k)
    return "TotemrufSet" .. i .. "Slot" .. k
end

--- A new, empty set (behavior "ring").
---@param name string
---@return TotemrufSet
function Sets.New(name)
    return { name = name, behavior = "ring", list = {}, auto = {} }
end

--- Situations for "automatically active in".
Sets.SITUATIONS = { "world", "dungeon", "raid", "pvp" }
local INSTANCE_SITUATION = { none = "world", party = "dungeon", scenario = "dungeon", raid = "raid", pvp = "pvp", arena = "pvp" }

--- Situation of an instance type (IsInInstance / GetInstanceInfo).
---@param instanceType string|nil "none" | "party" | "raid" | "pvp" | "arena" | "scenario"
---@return string situation
function Sets.SituationFor(instanceType)
    return INSTANCE_SITUATION[instanceType or "none"] or "world"
end

--- First set that is automatically active in `situation`.
---@param list TotemrufSet[]
---@param situation string
---@return integer|nil index
function Sets.ForSituation(list, situation)
    for i, set in ipairs(list) do
        if set.auto and set.auto[situation] then return i end
    end
end

--- Marks or unmarks `situation` for set `index`. Each situation belongs to
--- at most one set: marking it takes it away from another set.
---@param list TotemrufSet[]
---@param index integer
---@param situation string
---@param on boolean
---@return integer|nil previous index of the set that lost the situation (to tell the player)
function Sets.SetAuto(list, index, situation, on)
    local previous
    if on then
        for i, set in ipairs(list) do
            if i ~= index and set.auto and set.auto[situation] then
                set.auto[situation] = nil
                previous = i
            end
        end
    end
    list[index].auto = list[index].auto or {}
    list[index].auto[situation] = on and true or nil
    return previous
end

--- Next (+1) or previous (-1) set after `active`, wrapping around.
---@param list TotemrufSet[]
---@param active integer current index, 0 = none
---@param delta integer +1 | -1
---@return integer index 0 when there are no sets
function Sets.Cycle(list, active, delta)
    local n = #list
    if n == 0 then return 0 end
    local current = (type(active) == "number" and list[active]) and active or (delta > 0 and 0 or 1)
    return (current - 1 + delta) % n + 1
end

--- Keeps the active set index valid after sets were added or removed.
---@param list TotemrufSet[]
---@param active any
---@return integer|nil index nil when it points to no set
function Sets.ValidActive(list, active)
    if type(active) == "number" and list[active] then return active end
    return nil
end

--- Element key of a catalog totem (nil for unknown keys).
local function ElementOf(catalog, key)
    local totem = catalog.GetTotem(key)
    return totem and totem.element
end

--- Keeps at most one totem per element marked for Call of the Elements.
--- With `autoMark`, the first totem of an element without a mark gets one.
---@param list TotemrufSetEntry[]
---@param catalog table Core/Catalog.lua
---@param autoMark boolean
function Sets.FixCallMarks(list, catalog, autoMark)
    local marked = {}
    for _, entry in ipairs(list) do
        local element = ElementOf(catalog, entry.key)
        if entry.call and element and not marked[element] then
            marked[element] = true
        else
            entry.call = nil
        end
    end
    if autoMark then
        for _, entry in ipairs(list) do
            local element = ElementOf(catalog, entry.key)
            if element and not marked[element] then
                marked[element] = true
                entry.call = true
            end
        end
    end
end

--- Marks `index` for Call of the Elements and unmarks the other totem of
--- the same element (like a radio button); marked = false just unmarks it.
---@param list TotemrufSetEntry[]
---@param index integer
---@param marked boolean
---@param catalog table Core/Catalog.lua
function Sets.SetCallMark(list, index, marked, catalog)
    local entry = list[index]
    if not entry then return end
    if marked then
        local element = ElementOf(catalog, entry.key)
        for i, other in ipairs(list) do
            if i ~= index and ElementOf(catalog, other.key) == element then other.call = nil end
        end
        entry.call = true
    else
        entry.call = nil
    end
end

--- Repairs a saved list: drops broken entries and unknown totems, keeps at
--- most MAX sets / MAX_TOTEMS totems, keeps each situation with one set and
--- converts the old format (one totem per element in `totems`) into the list
--- (earth, water, air, fire).
---@param list any saved sets
---@param catalog table Core/Catalog.lua
---@return TotemrufSet[]
function Sets.Normalize(list, catalog)
    local result = {}
    if type(list) ~= "table" then return result end
    for _, set in ipairs(list) do
        if type(set) == "table" and #result < Sets.MAX then
            local clean = Sets.New(type(set.name) == "string" and set.name ~= "" and set.name or ("Set " .. (#result + 1)))
            clean.behavior = Sets.BEHAVIORS[set.behavior] and set.behavior or "ring"
            clean.icon = Sets.CleanIcon(set.icon)
            if type(set.auto) == "table" then
                for _, situation in ipairs(Sets.SITUATIONS) do
                    clean.auto[situation] = set.auto[situation] and true or nil
                end
            end
            local source = set.list
            local legacy = not source and type(set.totems) == "table"
            if legacy then
                source = {}
                for _, element in ipairs(ns.Elements.list) do
                    local entry = set.totems[element.key]
                    if type(entry) == "table" then
                        local totem = type(entry.key) == "string" and catalog.GetTotem(entry.key)
                        if totem and totem.element == element.key then source[#source + 1] = entry end
                    end
                end
            end
            for _, entry in ipairs(type(source) == "table" and source or {}) do
                if type(entry) == "table" and type(entry.key) == "string" and catalog.GetTotem(entry.key)
                    and #clean.list < Sets.MAX_TOTEMS then
                    clean.list[#clean.list + 1] = {
                        key = entry.key,
                        rank = type(entry.rank) == "string" and entry.rank or nil,
                        call = (legacy or entry.call) and true or nil,
                    }
                end
            end
            Sets.FixCallMarks(clean.list, catalog, false)
            result[#result + 1] = clean
        end
    end
    local owner = {}
    for _, set in ipairs(result) do
        for _, situation in ipairs(Sets.SITUATIONS) do
            if set.auto[situation] then
                if owner[situation] then set.auto[situation] = nil else owner[situation] = true end
            end
        end
    end
    return result
end

--- Own icon of a set: a texture file ID or a texture path; anything else is
--- dropped (nil = automatic, the icon of the first totem).
---@param icon any
---@return number|string|nil
function Sets.CleanIcon(icon)
    if type(icon) == "number" then
        if icon > 0 and icon == math.floor(icon) and icon < 2 ^ 31 then return icon end
    elseif type(icon) == "string" then
        if #icon <= 200 and icon:match("^[%w_%-%. /\\]+$") then return icon end
    end
    return nil
end

--- Icon shown for a set: its own icon, else the icon of its first totem.
---@param set TotemrufSet|nil
---@param slots TotemrufSlot[]|nil resolved slots (Sets.Resolve)
---@return any icon
function Sets.Icon(set, slots)
    if set and set.icon then return set.icon end
    for _, slot in ipairs(slots or {}) do
        if slot.status ~= "empty" and slot.icon then return slot.icon end
    end
    return nil
end

--- Adds a new set.
---@param list TotemrufSet[]
---@param name? string
---@return integer|nil index nil when the list is full
function Sets.Add(list, name)
    if #list >= Sets.MAX then return nil end
    list[#list + 1] = Sets.New(name or ("Set " .. (#list + 1)))
    return #list
end

--- Removes a set.
---@param list TotemrufSet[]
---@param index integer
function Sets.Remove(list, index)
    if list[index] then table.remove(list, index) end
end

--- Adds a totem to a set; it is marked for Call of the Elements when it is
--- the first of its element.
---@param set TotemrufSet
---@param key string catalog key
---@param rank string|nil fixed rank
---@param catalog table Core/Catalog.lua
---@return integer|nil position nil when the set is full
function Sets.AddTotem(set, key, rank, catalog)
    if #set.list >= Sets.MAX_TOTEMS then return nil end
    set.list[#set.list + 1] = { key = key, rank = rank }
    Sets.FixCallMarks(set.list, catalog, true)
    return #set.list
end

--- Removes a totem and moves the Call of the Elements mark to another
--- totem of the same element if needed.
---@param set TotemrufSet
---@param index integer
---@param catalog table Core/Catalog.lua
function Sets.RemoveTotem(set, index, catalog)
    if not set.list[index] then return end
    table.remove(set.list, index)
    Sets.FixCallMarks(set.list, catalog, true)
end

--- Moves a totem one place up (-1) or down (+1).
---@param set TotemrufSet
---@param index integer
---@param delta integer
function Sets.MoveTotem(set, index, delta)
    local target = index + delta
    if not set.list[index] or not set.list[target] then return false end
    set.list[index], set.list[target] = set.list[target], set.list[index]
    return true
end

--- Resolves a set against the built catalog slots (Catalog.Build) into one
--- slot per totem. A fixed rank is used only if it is learned.
---@param set TotemrufSet|nil
---@param byElement table<string, TotemrufSlot[]>
---@return table[] slots { element, key, name, icon, spell, spellID, status, rankLabel, call }
function Sets.Resolve(set, byElement)
    local slots = {}
    for _, entry in ipairs(set and set.list or {}) do
        local slot
        for _, element in ipairs(ns.Elements.list) do
            for _, s in ipairs(byElement[element.key] or {}) do
                if s.key == entry.key then
                    slot = { element = element.key, key = s.key, name = s.name, icon = s.icon, spellID = s.spellID,
                        status = s.status, spell = s.name, rankLabel = s.rankLabel, call = entry.call }
                    if entry.rank and s.status == "ready" then
                        local wanted = s.name .. "(" .. entry.rank .. ")"
                        for _, r in ipairs(s.ranks or {}) do
                            if r.spell == wanted then
                                slot.spell, slot.rankLabel, slot.spellID = wanted, r.label, r.spellID or s.spellID
                            end
                        end
                    end
                end
            end
        end
        if slot then slots[#slots + 1] = slot end
    end
    return slots
end

--- "/castsequence" macro over the ready slots in list order.
---@param slots table[] resolved slots
---@param resetSeconds integer|nil see SEQUENCE_RESET
---@return string|nil macro nil when no slot is ready
function Sets.SequenceMacro(slots, resetSeconds)
    local spells = {}
    for _, slot in ipairs(slots) do
        if slot.status == "ready" and slot.spell then spells[#spells + 1] = slot.spell end
    end
    if #spells == 0 then return nil end
    local seconds = Sets.ClampReset(resetSeconds or Sets.SEQUENCE_RESET)
    local reset = seconds > 0 and (seconds .. "/combat") or "combat"
    return ("/castsequence reset=%s %s"):format(reset, table.concat(spells, ", "))
end

--- The marked, ready slot of each element.
---@param slots table[] resolved slots
---@return table<string, table> callSlots by element key
function Sets.CallSlots(slots)
    local result = {}
    for _, slot in ipairs(slots) do
        if slot.call and slot.status == "ready" and slot.spellID and not result[slot.element] then
            result[slot.element] = slot
        end
    end
    return result
end

--- Macro of the "call" behavior: enter the marked totems into the totem
--- bar, then cast Call of the Elements. Elements without a mark keep the
--- bar's totem.
---@param i integer set index
---@param slots table[] resolved slots
---@param callSpell string|nil name of Call of the Elements, nil = not learned
---@return string|nil macro nil when nothing is marked or the spell is unknown
function Sets.CallMacro(i, slots, callSpell)
    if not callSpell then return nil end
    local callSlots = Sets.CallSlots(slots)
    local lines = {}
    for k, element in ipairs(ns.Elements.list) do
        if callSlots[element.key] then
            lines[#lines + 1] = "/click " .. Sets.SlotButtonName(i, k)
        end
    end
    if #lines == 0 then return nil end
    lines[#lines + 1] = "/cast " .. callSpell
    return table.concat(lines, "\n")
end
