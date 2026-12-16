-- Core/Range.lua
-- Is the player still within reach of a standing totem? Pure logic, no game
-- API: the client passes positions and aura facts in (Client/Range.lua).
--
-- Two sources, in this order:
-- 1. Distance from the spot where the totem was placed (the client's map
--    position of the player). Exact, but the client hides positions in
--    instances (and possibly in combat): then it is unknown.
-- 2. Totems that give the player a buff: buff missing = too far. Only for
--    the totems listed in BUFF; others never turn "far" by this rule.
-- Unknown stays unknown: the display then keeps the totem in color, it
-- never greys a totem it cannot judge.
local _, ns = ...

local Range = {}
ns.Range = Range

--- Default reach of a totem in yards.
Range.DEFAULT_RADIUS = 20

--- Reach per totem key where it differs from the default; false = no
--- reach at all (nothing to judge, e.g. Sentry).
Range.RADIUS = {
    earthbind = 10,
    fire_nova = 10,
    magma = 8,
    tremor = 30,
    sentry = false,
}

--- Totems whose effect shows as a buff on the player (same icon as the totem).
Range.BUFF = {
    stoneskin = true,
    strength_of_earth = true,
    frost_resistance = true,
    fire_resistance = true,
    nature_resistance = true,
    mana_spring = true,
    grace_of_air = true,
    tranquil_air = true,
    windwall = true,
}

--- Reach of a totem in yards, or nil when it has none.
---@param key string|nil totem key (Catalog)
---@return number|nil
function Range.Radius(key)
    local r = key and Range.RADIUS[key]
    if r == false then return nil end
    return r or Range.DEFAULT_RADIUS
end

--- Distance in yards between two map positions (nil if one is unknown).
---@return number|nil
function Range.Distance(x1, y1, x2, y2)
    if not (x1 and y1 and x2 and y2) then return nil end
    local dx, dy = x1 - x2, y1 - y2
    return math.sqrt(dx * dx + dy * dy)
end

--- Judges one standing totem.
---@param key string|nil totem key
---@param placed { x: number, y: number, map: any }|nil player position when it was placed
---@param now { x: number, y: number, map: any }|nil player position now
---@param hasBuff boolean|nil buff of the totem on the player (nil = not readable)
---@return string|nil "near" | "far" | nil (unknown)
function Range.Status(key, placed, now, hasBuff)
    local radius = Range.Radius(key)
    if not radius then return nil end
    if placed and now and placed.map == now.map then
        local d = Range.Distance(placed.x, placed.y, now.x, now.y)
        if d then return d > radius and "far" or "near" end
    end
    if key and Range.BUFF[key] and hasBuff ~= nil then
        return hasBuff and "near" or "far"
    end
    return nil
end
