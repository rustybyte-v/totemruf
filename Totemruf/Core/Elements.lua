-- Core/Elements.lua
-- The four elements and their fixed direction in every ring.
--
-- The list order is clockwise starting at the top and matches the segment
-- indices of Core/Geometry.lua (1 = up/earth, 2 = right/water, ...).
-- Pure data, no game API.
local _, ns = ...

---@class TotemrufElement
---@field key string        stable key: "earth" | "water" | "air" | "fire"
---@field index integer     position in the ring, 1..4 clockwise from the top
---@field direction string  "up" | "right" | "down" | "left"
---@field labelKey string   locale key of the display name
---@field symbol string     name of the element symbol texture
---@field color number[]    RGB of tiles and backgrounds
---@field glow number[]     RGB of bright accents (duration arc, gems, timers)
---@field iconSpell integer totem spell (rank 1) whose game icon stands for the element

local Elements = {}
ns.Elements = Elements

---@type TotemrufElement[]
Elements.list = {
    { key = "earth", index = 1, direction = "up",    labelKey = "ELEMENT_EARTH", symbol = "mountain", color = { 0.80, 0.60, 0.20 }, glow = { 1.00, 0.78, 0.31 }, iconSpell = 8071 },
    { key = "water", index = 2, direction = "right", labelKey = "ELEMENT_WATER", symbol = "drop",     color = { 0.20, 0.55, 0.95 }, glow = { 0.35, 0.70, 1.00 }, iconSpell = 5394 },
    { key = "air",   index = 3, direction = "down",  labelKey = "ELEMENT_AIR",   symbol = "wind",     color = { 0.25, 0.85, 0.85 }, glow = { 0.35, 0.94, 0.90 }, iconSpell = 8512 },
    { key = "fire",  index = 4, direction = "left",  labelKey = "ELEMENT_FIRE",  symbol = "flame",    color = { 1.00, 0.50, 0.10 }, glow = { 1.00, 0.51, 0.16 }, iconSpell = 3599 },
}

Elements.count = #Elements.list

local byKey = {}
for _, element in ipairs(Elements.list) do
    byKey[element.key] = element
end

--- Element by its stable key.
---@param key string
---@return TotemrufElement|nil
function Elements.Get(key)
    return byKey[key]
end

--- Element by its ring position (1..4, clockwise from the top).
---@param index integer
---@return TotemrufElement|nil
function Elements.ByIndex(index)
    return Elements.list[index]
end
