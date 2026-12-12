-- Core/Timers.lua
-- Remaining time of placed totems: formatting, the duration arc of the ring
-- and a tracker that keeps the standing totems known in combat. Pure logic.
--
-- In combat the client returns "secret" values from GetTotemInfo that addon
-- code may not compare. The tracker therefore stores readable values while
-- they are available (out of combat) and, in combat, follows the totems the
-- player places (cast events) using the duration learned earlier.
local _, ns = ...

local Timers = {}
ns.Timers = Timers

--- Element of each client totem slot (FIRE_TOTEM_SLOT = 1, EARTH = 2, WATER = 3, AIR = 4).
---@type table<integer, string>
Timers.SLOT_ELEMENT = { [1] = "fire", [2] = "earth", [3] = "water", [4] = "air" }

--- Short time text: "1:45" from one minute up, "45" below, "" when nothing is left.
---@param seconds number|nil
---@return string
function Timers.Format(seconds)
    if not seconds or seconds <= 0 then return "" end
    seconds = math.floor(seconds + 0.5)
    if seconds >= 60 then
        return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
    end
    return tostring(seconds)
end

--- Spell name of a totem unit name. Totem units may carry the rank as a
--- Roman numeral ("Searing Totem IV") or in brackets.
---@param name string|nil
---@return string|nil
function Timers.BaseName(name)
    if not name then return nil end
    name = name:gsub("%s*%(.-%)$", "")
    name = name:gsub("%s+[IVXLC]+$", "")
    return name
end

--- Seconds left of a totem (start + duration - now).
---@param start number|nil
---@param duration number|nil
---@param now number
---@return number|nil left nil when the totem has no duration or has expired
function Timers.Remaining(start, duration, now)
    if not start or not duration or duration <= 0 then return nil end
    local left = start + duration - now
    if left <= 0 then return nil end
    return left
end

--- Dots of the duration arc (design T-B): `count` dots along `span` degrees
--- centered on `center`; the first `fraction` of them, counted from the
--- counter-clockwise end, are lit.
---@param center number degrees
---@param span number degrees
---@param count integer
---@param fraction number|nil 0..1
---@return { angle: number, lit: boolean }[]
function Timers.ArcDots(center, span, count, fraction)
    local dots = {}
    local lit = math.floor(math.max(0, math.min(1, fraction or 0)) * count + 0.5)
    for k = 1, count do
        local t = (count == 1) and 0.5 or (k - 1) / (count - 1)
        dots[k] = { angle = (center - span / 2 + t * span) % 360, lit = k <= lit }
    end
    return dots
end

---@class TotemrufTotemInfo
---@field name string
---@field start number
---@field duration number
---@field icon any

---@class TotemrufTracker
---@field slots table<integer, TotemrufTotemInfo> standing totem per client slot
---@field durations table<string, number> learned duration per totem base name (saved)

--- Creates a tracker for the standing totems.
---@param durations? table<string, number> learned durations, shared with the saved variables
---@return TotemrufTracker
function Timers.NewTracker(durations)
    return { slots = {}, durations = durations or {} }
end

--- Takes readable client info of a slot and learns the totem's duration.
---@param tracker TotemrufTracker
---@param slot integer client totem slot
---@param name string|nil nil or "" = empty slot
---@param start number|nil
---@param duration number|nil
---@param icon any
function Timers.Observe(tracker, slot, name, start, duration, icon)
    if name and name ~= "" and duration and duration > 0 then
        local base = Timers.BaseName(name)
        tracker.durations[base] = duration
        tracker.slots[slot] = { name = name, start = start, duration = duration, icon = icon }
    else
        tracker.slots[slot] = nil
    end
end

--- A totem was placed (cast event, also in combat). Without a learned
--- duration the slot is cleared: the new totem replaced the old one, but its
--- time is unknown.
---@param tracker TotemrufTracker
---@param slot integer client totem slot
---@param name string totem spell name
---@param icon any
---@param now number GetTime()
function Timers.Placed(tracker, slot, name, icon, now)
    local duration = tracker.durations[Timers.BaseName(name)]
    if duration then
        tracker.slots[slot] = { name = name, start = now, duration = duration, icon = icon }
    else
        tracker.slots[slot] = nil
    end
end

--- Forgets all standing totems (e.g. after Totemic Recall).
---@param tracker TotemrufTracker
function Timers.Clear(tracker)
    tracker.slots = {}
end

--- Totems still standing, by element.
---@param tracker TotemrufTracker
---@param now number GetTime()
---@return table<string, TotemrufTotemInfo> active
function Timers.Active(tracker, now)
    local active = {}
    for slot, info in pairs(tracker.slots) do
        local element = Timers.SLOT_ELEMENT[slot]
        if element and Timers.Remaining(info.start, info.duration, now) then active[element] = info end
    end
    return active
end

--- True when the given totem is the one standing in its element.
---@param active table<string, TotemrufTotemInfo>|nil result of Timers.Active
---@param elementKey string
---@param slotName string totem spell name
---@return boolean
function Timers.IsActive(active, elementKey, slotName)
    local a = active and active[elementKey]
    return a ~= nil and Timers.BaseName(a.name) == slotName
end
