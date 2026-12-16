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

local styled = {} -- cache: theme key .. style -> merged definition

--- Copy of `base` with the `overrides` merged in (one level deep for
--- tables such as colors and textures).
local function Merge(base, overrides)
    local merged = {}
    for k, v in pairs(base) do merged[k] = v end
    for k, v in pairs(overrides or {}) do
        if type(v) == "table" and type(base[k]) == "table" then
            local sub = {}
            for k2, v2 in pairs(base[k]) do sub[k2] = v2 end
            for k2, v2 in pairs(v) do sub[k2] = v2 end
            merged[k] = sub
        else
            merged[k] = v
        end
    end
    return merged
end

--- The theme in a style: "bronze" (the definition itself), "dark" (its
--- `dark` overrides merged in: flat, black and grey, to match flat action
--- bar addons) or "night" (`night` overrides: night blue, thin gold lines).
--- With `plain` the dark style also hides its grey borders (`darkPlain`
--- overrides), the night style its gold lines (`nightPlain`).
--- The open styles "native" (dark game interface) and "mist" (no frames)
--- merge the overrides of the same name; `open` tells the ring to drop disc,
--- dividers, gems and logo and to name the hovered totem in the center.
--- `flat`, `plain`, `night` and `grayLogo` tell ring and bar how
--- to draw frames, key labels and the logo.
---@param def table theme definition
---@param style string|nil one of Looks.STYLES
---@param plain boolean|nil dark style without visible borders
---@return table
function Themes.Styled(def, style, plain)
    if ns.Looks.IsOpen(style) and def[style] then
        local key = def.key .. ":" .. style
        if not styled[key] then
            local merged = Merge(def, def[style])
            merged.open, merged.flat, merged.plain = true, true, false
            merged.native, merged.mist = nil, nil
            styled[key] = merged
        end
        return styled[key]
    end
    if style == "night" and def.night then
        local key = def.key .. (plain and ":nightplain" or ":night")
        if not styled[key] then
            local merged = Merge(def, def.night)
            if plain then merged = Merge(merged, def.nightPlain) end
            merged.night = true
            merged.plain = plain and true or false
            merged.dark, merged.darkPlain, merged.nightPlain = nil, nil, nil
            styled[key] = merged
        end
        return styled[key]
    end
    if style ~= "dark" or not def.dark then return def end
    local key = def.key .. (plain and ":darkplain" or ":dark")
    if styled[key] then return styled[key] end
    local merged = Merge(def, def.dark)
    if plain then merged = Merge(merged, def.darkPlain) end
    merged.plain = plain and true or false
    merged.dark, merged.darkPlain = nil, nil
    styled[key] = merged
    return merged
end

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
    keycap = MEDIA .. "KeyCap",
    symbols = {
        earth = MEDIA .. "Symbol-earth",
        water = MEDIA .. "Symbol-water",
        air = MEDIA .. "Symbol-air",
        fire = MEDIA .. "Symbol-fire",
    },
    -- the same symbols painted on a ground, cut out by masks like spell icons
    elementIcons = {
        earth = MEDIA .. "Element-earth",
        water = MEDIA .. "Element-water",
        air = MEDIA .. "Element-air",
        fire = MEDIA .. "Element-fire",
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
    -- style "dark": flat black disc, round icons in thin light grey rings
    dark = {
        flat = true,
        grayLogo = true,
        colors = {
            ring         = { 0.25, 0.25, 0.25, 1.0 },
            divider      = { 0.00, 0.00, 0.00, 1.0 },
            dividerLight = { 0.24, 0.24, 0.24, 0.7 },
            center       = { 0.05, 0.05, 0.05, 0.95 },
            segment      = { 0.08, 0.08, 0.08, 0.90 },
            highlight    = { 1.00, 1.00, 1.00, 0.35 },
            text         = { 0.92, 0.92, 0.92, 1.0 },
        },
        textures = {
            ring = MEDIA .. "Ring-Dark",
            iconRing = MEDIA .. "IconRing-Dark",
            plate = MEDIA .. "Plate-Dark",
        },
    },
    -- dark style, option "no border": rims and icon rings dark as well
    darkPlain = {
        colors = { dividerLight = { 0.10, 0.10, 0.10, 0.7 } },
        textures = {
            ring = MEDIA .. "Ring-DarkPlain",
            iconRing = MEDIA .. "IconRing-DarkPlain",
        },
    },
    -- style "night": night blue disc, thin gold rims and icon rings
    night = {
        colors = {
            ring         = { 0.47, 0.38, 0.27, 1.0 },
            divider      = { 0.02, 0.03, 0.05, 1.0 },
            dividerLight = { 0.47, 0.38, 0.27, 0.55 },
            center       = { 0.07, 0.09, 0.14, 0.95 },
            segment      = { 0.07, 0.09, 0.14, 0.90 },
            highlight    = { 1.00, 0.85, 0.55, 0.80 },
            text         = { 1.00, 0.86, 0.55, 1.0 },
        },
        textures = {
            ring = MEDIA .. "Ring-Night",
            iconRing = MEDIA .. "IconRing-Night",
            plate = MEDIA .. "Plate-Night",
            keycap = MEDIA .. "KeyCap-Night",
        },
    },
    -- night style, option "no border": rims and icon rings without gold
    nightPlain = {
        colors = { dividerLight = { 0.10, 0.12, 0.18, 0.7 } },
        textures = {
            ring = MEDIA .. "Ring-NightPlain",
            iconRing = MEDIA .. "IconRing-NightPlain",
        },
    },
    -- style "native": a black ring like the minimap, the icons sit on it like
    -- minimap buttons; the hovered part of the ring lights up
    native = {
        radius = 94, -- distance of the icons from the center
        colors = {
            highlight = { 1.00, 0.82, 0.00, 1.00 },
            text      = { 1.00, 0.82, 0.00, 1.0 },
        },
        textures = {
            ring = MEDIA .. "Ring-Native",
            iconRing = MEDIA .. "IconRing-Native",
            wedgePrefix = MEDIA .. "ArcNative",
        },
    },
    -- style "mist": only soft shade, thin arcs and icons with feathered edges
    mist = {
        radius = 86,
        soft = true,
        segments = MEDIA .. "ArcMist", -- faint arc per segment, always visible
        colors = {
            highlight = { 1.00, 0.95, 0.84, 1.00 },
            text      = { 1.00, 0.95, 0.84, 1.0 },
        },
        textures = {
            ring = MEDIA .. "Ring-Mist",
            iconRing = MEDIA .. "IconRing-Mist",
            wedgePrefix = MEDIA .. "ArcMist",
        },
    },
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
    preview = MEDIA .. "Theme-bar",
    -- style "dark": black plate with a thin grey edge, icons with 1 px frames
    dark = {
        flat = true,
        grayLogo = true,
        colors = {
            text   = { 0.92, 0.92, 0.92, 1.0 },
            border = { 0.25, 0.25, 0.25, 1.0 },
        },
        textures = {
            iconRing = MEDIA .. "IconRing-Dark",
            plate = MEDIA .. "Plate-Dark",
        },
    },
    -- style "night": rounded night blue plate with a gold line (Skin.NightFrame)
    night = {
        colors = {
            text   = { 1.00, 0.86, 0.55, 1.0 },
            border = { 0.47, 0.38, 0.27, 1.0 },
        },
        textures = {
            iconRing = MEDIA .. "IconRing-Night",
            plate = MEDIA .. "Plate-Night",
            keycap = MEDIA .. "KeyCap-Night",
        },
    },
    nightPlain = {
        colors = { border = { 0.07, 0.09, 0.14, 1.0 } },
        textures = { iconRing = MEDIA .. "IconRing-NightPlain" },
    },
    -- styles "native" and "mist": no plate at all (Client/Bar.lua)
    native = {
        colors = { text = { 1.00, 0.82, 0.00, 1.0 } },
        textures = { iconRing = MEDIA .. "IconRing-Native" },
    },
    mist = {
        soft = true,
        colors = { text = { 1.00, 0.95, 0.84, 1.0 } },
        textures = { iconRing = MEDIA .. "IconRing-Mist" },
    },
})
