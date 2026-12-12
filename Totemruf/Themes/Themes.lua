-- Themes/Themes.lua
-- Theme registry and the two built-in designs ("Rune Circle" and "Bar").
--
-- A theme only supplies looks (frame, textures, colors, highlight); layout,
-- hit testing and spell logic are shared by all themes. A further theme is
-- added with one Themes.Register call. Pure data, no game API.
local _, ns = ...

local Themes = {}
ns.Themes = Themes

local registry, order = {}, {}

local ICON_MODES = { symbol = true, spell = true }

--- True for an { r, g, b } table.
local function IsColor(c)
    return type(c) == "table" and type(c[1]) == "number" and type(c[2]) == "number" and type(c[3]) == "number"
end

--- Checks a theme definition.
---@param def table
---@return boolean ok
---@return string|nil err
function Themes.Validate(def)
    if type(def) ~= "table" then return false, "definition must be a table" end
    if type(def.key) ~= "string" or def.key == "" then return false, "key missing" end
    if type(def.labelKey) ~= "string" then return false, "labelKey missing" end
    if not ICON_MODES[def.iconMode] then return false, "iconMode must be 'symbol' or 'spell'" end
    if type(def.colors) ~= "table" then return false, "colors missing" end
    for _, name in ipairs({ "ring", "divider", "center", "highlight", "locked", "text" }) do
        if not IsColor(def.colors[name]) then return false, "colors." .. name .. " missing" end
    end
    if type(def.textures) ~= "table" then return false, "textures missing" end
    return true
end

--- Registers (or replaces) a theme; raises an error for invalid definitions.
---@param def table
---@return table def
function Themes.Register(def)
    local ok, err = Themes.Validate(def)
    if not ok then error("Totemruf theme '" .. tostring(def and def.key) .. "': " .. err, 2) end
    if not registry[def.key] then order[#order + 1] = def.key end
    registry[def.key] = def
    return def
end

--- True when a theme with this key is registered.
---@param key string|nil
---@return boolean
function Themes.Exists(key)
    return registry[key] ~= nil
end

--- Theme by key; unknown keys give the default theme.
---@param key string|nil
---@return table
function Themes.Get(key)
    return registry[key] or registry[ns.Settings.DEFAULT_THEME]
end

--- All themes in registration order.
---@return table[]
function Themes.List()
    local result = {}
    for i, key in ipairs(order) do result[i] = registry[key] end
    return result
end

local MEDIA = "Interface\\AddOns\\Totemruf\\Media\\"
Themes.MEDIA = MEDIA

-- Shared self-made artwork (tools/generate_media.py).
local RING_TEXTURES = {
    ring = MEDIA .. "Ring",
    wedgePrefix = MEDIA .. "Wedge", -- Wedge<n> for n = 1..12 segments
    lock = MEDIA .. "Lock",
    plate = MEDIA .. "Plate",
    iconRing = MEDIA .. "IconRing",
    mouse = MEDIA .. "Mouse",
    logoMask = MEDIA .. "Logo-Mask",
    gems = {
        earth = MEDIA .. "Gem-earth",
        water = MEDIA .. "Gem-water",
        air = MEDIA .. "Gem-air",
        fire = MEDIA .. "Gem-fire",
    },
    rune = MEDIA .. "Rune",
    symbols = {
        earth = MEDIA .. "Symbol-earth",
        water = MEDIA .. "Symbol-water",
        air = MEDIA .. "Symbol-air",
        fire = MEDIA .. "Symbol-fire",
    },
}

Themes.Register({
    key = "runes",
    kind = "ring",
    labelKey = "THEME_RUNES",
    iconMode = "symbol", -- glowing element symbols; round spell icons in a bronze setting (variant A)
    colors = {
        ring      = { 0.55, 0.40, 0.20, 1.0 }, -- bronze
        divider   = { 0.24, 0.16, 0.07, 1.0 },
        dividerLight = { 0.60, 0.42, 0.20, 0.8 },
        center    = { 0.12, 0.10, 0.08, 0.95 },
        segment   = { 0.16, 0.14, 0.11, 0.90 },
        highlight = { 1.00, 0.80, 0.25, 0.90 }, -- gold
        blocked   = { 1.00, 0.30, 0.25, 0.90 },
        locked    = { 0.45, 0.45, 0.45, 0.60 },
        text      = { 0.95, 0.88, 0.70, 1.0 },
    },
    textures = RING_TEXTURES,
    preview = MEDIA .. "Theme-runes",
})

-- Bar: element tiles and utility spells in a row, the totems of the chosen
-- element in a row above it. Blizzard look (spell icons, action button frames).
Themes.Register({
    key = "bar",
    kind = "bar",
    labelKey = "THEME_BAR",
    iconMode = "spell",
    colors = {
        ring      = { 0.55, 0.40, 0.20, 1.0 },
        divider   = { 0.24, 0.16, 0.07, 1.0 },
        dividerLight = { 0.60, 0.42, 0.20, 0.8 },
        center    = { 0.10, 0.10, 0.10, 0.95 },
        segment   = { 0.14, 0.14, 0.14, 0.90 },
        highlight = { 1.00, 0.82, 0.00, 1.00 },
        blocked   = { 1.00, 0.30, 0.25, 0.90 },
        locked    = { 0.40, 0.40, 0.40, 0.60 },
        text      = { 1.00, 0.82, 0.00, 1.0 },
        border    = { 0.80, 0.65, 0.35, 1.0 },
    },
    textures = RING_TEXTURES,
    -- Representative Blizzard icon per element tile: icon of this spell (rank 1).
    elementIconSpells = { earth = 8071, fire = 3599, water = 5394, air = 8512 },
    preview = MEDIA .. "Theme-bar",
})
