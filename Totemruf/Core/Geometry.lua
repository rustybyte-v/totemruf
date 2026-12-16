-- Core/Geometry.lua
-- Ring geometry shared by drawing (Client/Ring.lua) and hit testing (the
-- secure snippet mirrors the same math). Pure logic.
--
-- Conventions:
--   * Coordinates are relative to the ring center, x to the right, y upwards,
--     in unscaled ring units (the user scale is applied via the frame scale).
--   * Angles are in degrees, 0 = up, increasing clockwise.
--   * Segment 1 is centered on `rotation` (default 0 = up), further segments
--     follow clockwise. With 4 segments: 1 up, 2 right, 3 down, 4 left.
local _, ns = ...

---@class TotemrufLayout
---@field count integer       number of segments
---@field innerRadius number  radius of the neutral center
---@field outerRadius number  outer edge of the segment band
---@field rotation number     center angle of segment 1
---@field step number         angle per segment (360 / count)

local Geometry = {}
ns.Geometry = Geometry

local floor, sqrt, sin, cos, rad, deg = math.floor, math.sqrt, math.sin, math.cos, math.rad, math.deg
local atan2 = math.atan2 or math.atan -- Lua 5.1 (client) / 5.3+ (tests)

--- Creates a ring layout.
---@param count integer number of segments (>= 1)
---@param innerRadius number radius of the neutral center (>= 0)
---@param outerRadius number outer edge of the segments (> innerRadius)
---@param rotation? number center angle of segment 1, default 0 (up)
---@return TotemrufLayout
function Geometry.NewLayout(count, innerRadius, outerRadius, rotation)
    assert(type(count) == "number" and count >= 1 and floor(count) == count, "count must be a positive integer")
    assert(type(innerRadius) == "number" and innerRadius >= 0, "innerRadius must be >= 0")
    assert(type(outerRadius) == "number" and outerRadius > innerRadius, "outerRadius must be > innerRadius")
    return {
        count = count,
        innerRadius = innerRadius,
        outerRadius = outerRadius,
        rotation = rotation or 0,
        step = 360 / count,
    }
end

--- Wraps an angle into [0, 360).
---@param angle number
---@return number
local function Normalize(angle)
    angle = angle % 360
    if angle < 0 then angle = angle + 360 end
    return angle
end
Geometry.NormalizeAngle = Normalize

--- Angle of a point relative to the center (0 = up, clockwise).
---@param dx number
---@param dy number
---@return number angle in [0, 360)
function Geometry.AngleOf(dx, dy)
    return Normalize(deg(atan2(dx, dy)))
end

--- Angles of a segment. The start may exceed the end after normalization
--- (segment crossing 0 degrees).
---@param layout TotemrufLayout
---@param index integer segment index
---@return number startAngle
---@return number endAngle
---@return number centerAngle
function Geometry.SegmentArc(layout, index)
    local center = Normalize(layout.rotation + (index - 1) * layout.step)
    local half = layout.step / 2
    return Normalize(center - half), Normalize(center + half), center
end

--- Anchor point of a segment (icon center).
---@param layout TotemrufLayout
---@param index integer segment index
---@param radius? number distance from the center, default the middle of the band
---@return number x
---@return number y
function Geometry.SegmentCenter(layout, index, radius)
    radius = radius or (layout.innerRadius + layout.outerRadius) / 2
    local _, _, center = Geometry.SegmentArc(layout, index)
    local a = rad(center)
    return sin(a) * radius, cos(a) * radius
end

local MAX_ARC = rad(150) -- an arc beside the character never closes to a circle

--- Icons on an arc around the character: "left" of it (top to bottom) or
--- "down", below it (left to right). Many icons widen the circle.
---@param count integer
---@param spacing number distance between neighboring centers
---@param radius number distance from the character
---@param side string "left" | "down"
---@return { x: number, y: number }[] points centers, relative to the middle of their bounding box
---@return number width of the bounding box
---@return number height
function Geometry.ArcPoints(count, spacing, radius, side)
    if count > 1 then radius = math.max(radius, spacing / (2 * sin(MAX_ARC / (count - 1) / 2))) end
    local step = 2 * math.asin(math.min(1, spacing / (2 * radius)))
    local points = {}
    local minX, maxX, minY, maxY
    for i = 1, count do
        local a = (i - (count + 1) / 2) * step
        local x, y
        if side == "down" then x, y = sin(a) * radius, -cos(a) * radius else x, y = -cos(a) * radius, -sin(a) * radius end
        points[i] = { x = x, y = y }
        minX, maxX = math.min(minX or x, x), math.max(maxX or x, x)
        minY, maxY = math.min(minY or y, y), math.max(maxY or y, y)
    end
    if count < 1 then return points, 0, 0 end
    for _, p in ipairs(points) do
        p.x, p.y = p.x - (minX + maxX) / 2, p.y - (minY + maxY) / 2
    end
    return points, maxX - minX, maxY - minY
end

--- Zone under a point. The inner edge belongs to the ring, the outer edge is
--- still inside.
---@param layout TotemrufLayout
---@param dx number
---@param dy number
---@return "center"|"segment"|"outside" zone
---@return integer|nil index segment index, only for "segment"
function Geometry.HitTest(layout, dx, dy)
    local distance = sqrt(dx * dx + dy * dy)
    if distance < layout.innerRadius then
        return "center"
    elseif distance > layout.outerRadius then
        return "outside"
    end
    local angle = Normalize(Geometry.AngleOf(dx, dy) - layout.rotation + layout.step / 2)
    local index = floor(angle / layout.step) % layout.count + 1
    return "segment", index
end

-- Rank fan (option "show all ranks") ---------------------------------------
-- m small pips on an arc just outside the ring, centered on the segment.
-- Pip 1 is the counter-clockwise end.

--- Largest angle between two pips.
Geometry.FAN_MAX_STEP = 22

--- Angles of the m pips of a segment's rank fan.
---@param layout TotemrufLayout
---@param index integer segment index
---@param m integer number of pips
---@return number[] angles
function Geometry.FanAngles(layout, index, m)
    local _, _, center = Geometry.SegmentArc(layout, index)
    local step = math.min(Geometry.FAN_MAX_STEP, (layout.step - 6) / m)
    local angles = {}
    for k = 1, m do
        angles[k] = Normalize(center + (k - (m + 1) / 2) * step)
    end
    return angles
end

--- Like HitTest, plus the fan band (outerRadius, fanOuter].
---@param layout TotemrufLayout
---@param dx number
---@param dy number
---@param fanOuter number|nil outer radius of the fan band; nil = no fans
---@param pipsOf fun(index: integer): integer|nil number of pips of a segment
---@return "center"|"segment"|"fan"|"outside" zone
---@return integer|nil index segment index ("segment" and "fan")
---@return integer|nil pip pip number (only "fan")
function Geometry.HitTestWithFan(layout, dx, dy, fanOuter, pipsOf)
    local zone, index = Geometry.HitTest(layout, dx, dy)
    if zone ~= "outside" or not fanOuter then return zone, index end
    if sqrt(dx * dx + dy * dy) > fanOuter then return "outside" end
    local angle = Geometry.AngleOf(dx, dy)
    index = floor(Normalize(angle - layout.rotation + layout.step / 2) / layout.step) % layout.count + 1
    local m = pipsOf(index) or 0
    if m < 1 then return "outside" end
    local best, pip
    for k, a in ipairs(Geometry.FanAngles(layout, index, m)) do
        local diff = math.abs(Normalize(angle - a + 180) - 180)
        if not best or diff < best then best, pip = diff, k end
    end
    return "fan", index, pip
end

-- Satellites (utility spells) -----------------------------------------------
-- Small round buttons outside the ring at a free angle.

--- Center offset of a satellite.
---@param angle number degrees, 0 = up, clockwise
---@param distance number distance from the ring center
---@return number x
---@return number y
function Geometry.SatellitePosition(angle, distance)
    local a = rad(angle)
    return sin(a) * distance, cos(a) * distance
end

--- Satellite under a point; the last match wins (same rule as the secure
--- snippet).
---@param dx number
---@param dy number
---@param sats { x: number, y: number }[]
---@param hitRadius number
---@return integer|nil index
function Geometry.HitSatellite(dx, dy, sats, hitRadius)
    local found
    for i, s in ipairs(sats) do
        local ox, oy = dx - s.x, dy - s.y
        if ox * ox + oy * oy <= hitRadius * hitRadius then found = i end
    end
    return found
end

-- Screen helpers ------------------------------------------------------------

--- Converts a cursor position (GetCursorPosition) into ring-local units.
---@param cursorX number
---@param cursorY number
---@param effectiveScale number ringFrame:GetEffectiveScale()
---@param centerX number ringFrame:GetCenter() x
---@param centerY number ringFrame:GetCenter() y
---@return number dx
---@return number dy
function Geometry.CursorToLocal(cursorX, cursorY, effectiveScale, centerX, centerY)
    return cursorX / effectiveScale - centerX, cursorY / effectiveScale - centerY
end

--- Keeps a ring center (offset from the screen center, in parent units) on
--- screen.
---@param x number
---@param y number
---@param extent number scaled outer radius
---@param width number parent width
---@param height number parent height
---@return number x
---@return number y
function Geometry.ClampOffset(x, y, extent, width, height)
    local maxX = width / 2 - extent
    local maxY = height / 2 - extent
    if maxX < 0 then maxX = 0 end
    if maxY < 0 then maxY = 0 end
    if x > maxX then x = maxX elseif x < -maxX then x = -maxX end
    if y > maxY then y = maxY elseif y < -maxY then y = -maxY end
    return x, y
end
