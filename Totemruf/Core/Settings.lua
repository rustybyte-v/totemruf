-- Core/Settings.lua
-- Saved variables: defaults, repair of missing or invalid fields, value
-- clamping. Pure logic.
--
-- TotemrufDB (account wide) holds what belongs to the computer: position,
-- scales, bar layout, window size/font, language, minimap icon, learned totem
-- durations and the profiles (Core/Profiles.lua). TotemrufCharDB (per
-- character) holds the chosen profile. The profile fields still listed in the
-- account/character defaults are read once to build the first profiles
-- (Profiles.FromLegacy); afterwards Client/Init.lua routes them to the
-- active profile.
local _, ns = ...

local Settings = {}
ns.Settings = Settings

Settings.MIN_SCALE = 0.5
Settings.MAX_SCALE = 2.0
Settings.DEFAULT_THEME = "runes"

--- Defaults of TotemrufDB (account wide).
Settings.ACCOUNT_DEFAULTS = {
    version = 1,
    theme = Settings.DEFAULT_THEME,
    position = { x = 0, y = 0 }, -- offset of the ring center from the screen center
    scale = 1.0,
    optionsScale = 1.0, -- size of the settings window
    optionsFont = "friz", -- font of the settings window (Settings.FONTS; headings stay Friz Quadrata)
    barScale = 1.0, -- size of the bar (per computer, like the position)
    ownBarScale = false, -- barScale once came on top of "scale"; true = converted
    barGap = 6, -- space between the icons of the bar (pixels)
    barOrientation = "horizontal", -- "horizontal" | "vertical"
    barLayout = "rows", -- "rows" (tiles, rows open beside) | "pages" (one row, paged) | "compact"
    style = "bronze", -- look of the ring; barStyle and shockStyle are added by Looks.Prepare
    plainDark = false, -- dark and night style without visible borders
    barRowSide = "right", -- vertical bar: totem rows open to the "right" | "left"
    debug = false,
    welcomed = false, -- the welcome message was shown once
    language = "auto", -- "auto" | "deDE" | "enUS"
    alwaysShow = true, -- ring always visible (default: new players see it right away)
    minimap = { show = true, angle = 220 },
    showRanks = false, -- rank fan (ring) / rank columns (bar)
    callEffect = true, -- "call" animation (mask + sound waves) when a totem is placed
    showTimers = true, -- remaining time of placed totems (ring and bar)
    rangeGray = true, -- standing totems turn grey while the player is out of their reach
    -- element pictures in the first ring and on the bar tiles: "auto" (ring:
    -- drawn symbols, bar: game icons) | "symbol" | "spell" (Settings.ElementIcons)
    elementIcons = "auto",
    -- combat displays (Core/Combat.lua, positions are added by Combat.Prepare)
    shockBar = false, -- shock bar (Earth/Flame/Frost Shock, Stormstrike)
    shockShape = "round", -- "round" | "square"
    shockCombatOnly = false,
    maelstrom = false, -- Maelstrom Weapon display
    maelstromForm = "dots", -- Combat.FORMS
    maelstromCombatOnly = false,
    maelstromColor = "FFD173", -- color at full stacks, "RRGGBB"
    maelstromSpell = 0, -- ID of the buff on this client, learned out of combat (0 = not seen yet)
    hideBlizzardTotemBar = false, -- hide Blizzard's totem bar (it keeps working)
    showTooltips = true, -- Blizzard spell tooltip when hovering a totem
    totemDurations = {}, -- learned totem durations (seconds) by name, for timers in combat
    sequenceReset = 10, -- "in sequence": seconds without a press before it starts over (0 = combat only)
    afterCast = "return", -- after placing a totem: "return" to the choice | "stay" in the ring
    -- Utility spells as satellites around the element ring: angle 0 = up, clockwise.
    utility = {
        -- show: satellite at the ring, bar: button in the bar
        totemic_call = { show = true, bar = true, angle = 225 },
        totemic_recall = { show = true, bar = true, angle = 135 },
        call_of_the_elements = { show = true, bar = true, angle = 315 },
    },
}

--- What a new player starts with where it differs from ACCOUNT_DEFAULTS. Those
--- also fill the gaps of older saved variables and therefore keep the former
--- look; a new install takes the preset NEW_PLAYER_LOOK (Core/Looks.lua) and
--- these values. The profile fields go on into the standard profile.
Settings.NEW_PLAYER_LOOK = "mist"
Settings.NEW_PLAYER = {
    elementIcons = "symbol",
    hideBlizzardTotemBar = true,
    callEffect = false,
}

--- Defaults of TotemrufCharDB (per character).
Settings.CHARACTER_DEFAULTS = {
    version = 1,
    sets = {},      -- totem sets, see Core/Sets.lua
    displayMode = "classic", -- "classic" (element -> totem) | "sets"
    activeSet = 0, -- index of the active set (key "active set"), 0 = none
    autoSwitch = true, -- switch the active set automatically by situation
}

--- Deep copy of a value (tables recursively).
local function Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for k, v in pairs(value) do result[k] = Copy(v) end
    return result
end

--- Fills missing fields recursively and replaces fields of the wrong type.
--- Default tables are copied, never shared.
---@param target table|nil saved table (nil creates a new one)
---@param defaults table
---@return table target
function Settings.ApplyDefaults(target, defaults)
    if type(target) ~= "table" then target = {} end
    for key, default in pairs(defaults) do
        local current = target[key]
        if type(default) == "table" then
            target[key] = Settings.ApplyDefaults(current, default)
        elseif type(current) ~= type(default) then
            target[key] = Copy(default)
        end
    end
    return target
end

--- Angle in whole degrees within [0, 360).
---@param angle any
---@return integer
function Settings.ClampAngle(angle)
    if type(angle) ~= "number" or angle ~= angle then return 0 end
    angle = math.floor(angle + 0.5) % 360
    return angle
end

--- Global scale of ring and bar within [MIN_SCALE, MAX_SCALE].
---@param scale any
---@return number
function Settings.ClampScale(scale)
    if type(scale) ~= "number" or scale ~= scale then return 1.0 end
    if scale < Settings.MIN_SCALE then return Settings.MIN_SCALE end
    if scale > Settings.MAX_SCALE then return Settings.MAX_SCALE end
    return scale
end

Settings.MIN_BAR_SCALE, Settings.MAX_BAR_SCALE = 0.5, 2.0
Settings.MIN_OPTIONS_SCALE, Settings.MAX_OPTIONS_SCALE = 0.7, 1.3
--- Fonts of the WoW client usable in the settings window.
Settings.FONTS = {
    { key = "arial", file = "Fonts\\ARIALN.TTF", label = "Arial Narrow" },
    { key = "friz", file = "Fonts\\FRIZQT__.TTF", label = "Friz Quadrata" },
    { key = "morpheus", file = "Fonts\\MORPHEUS.TTF", label = "Morpheus" },
    { key = "skurri", file = "Fonts\\SKURRI.TTF", label = "Skurri" },
}

--- Font file of a font key (falls back to the first font).
---@param key string|nil
---@return string
function Settings.FontFile(key)
    for _, f in ipairs(Settings.FONTS) do
        if f.key == key then return f.file end
    end
    return Settings.FONTS[1].file
end

--- Size of the settings window within [MIN_OPTIONS_SCALE, MAX_OPTIONS_SCALE].
---@param value any
---@return number
function Settings.ClampOptionsScale(value)
    if type(value) ~= "number" or value ~= value then return 1.0 end
    return math.max(Settings.MIN_OPTIONS_SCALE, math.min(Settings.MAX_OPTIONS_SCALE, value))
end
Settings.MIN_GAP, Settings.MAX_GAP = 0, 16

--- Size of the bar within [MIN_BAR_SCALE, MAX_BAR_SCALE].
---@param value any
---@return number
function Settings.ClampBarScale(value)
    if type(value) ~= "number" or value ~= value then return 1.0 end
    return math.max(Settings.MIN_BAR_SCALE, math.min(Settings.MAX_BAR_SCALE, value))
end

--- Space between the bar icons in whole pixels within [MIN_GAP, MAX_GAP].
---@param value any
---@return integer
function Settings.ClampGap(value)
    if type(value) ~= "number" or value ~= value then return 6 end
    return math.max(Settings.MIN_GAP, math.min(Settings.MAX_GAP, math.floor(value + 0.5)))
end

--- Themes that were renamed or replaced: old key -> new key.
Settings.RENAMED_THEMES = { classic = "bar" } -- "Klassisch" was replaced by the bar

--- Which element picture a design shows: the drawn symbol or the game
--- icon of a totem of that element. "auto" keeps the classic look: drawn
--- symbols in the ring, game icons on the bar and in the open ring styles.
---@param setting string|nil "auto" | "symbol" | "spell"
---@param kind string "ring" | "bar"
---@param style? string style of the ring
---@return string "symbol" | "spell"
function Settings.ElementIcons(setting, kind, style)
    if setting == "symbol" or setting == "spell" then return setting end
    return (kind == "bar" or ns.Looks.IsOpen(style)) and "spell" or "symbol"
end

--- Loads TotemrufDB: fills defaults, migrates renamed themes and clamps
--- every value into its valid range.
---@param db table|nil saved variables
---@param themes? { Exists: fun(key: string): boolean }
---@return table db
function Settings.PrepareAccount(db, themes)
    local isNew = db == nil
    db = Settings.ApplyDefaults(db, Settings.ACCOUNT_DEFAULTS)
    if isNew then
        for key, value in pairs(Settings.NEW_PLAYER) do db[key] = value end
        ns.Looks.ApplyPreset(db, Settings.NEW_PLAYER_LOOK)
    end
    db.theme = Settings.RENAMED_THEMES[db.theme] or db.theme
    db.scale = Settings.ClampScale(db.scale)
    if not db.ownBarScale then
        db.barScale = (tonumber(db.barScale) or 1) * db.scale
        db.ownBarScale = true
    end
    db.barScale = Settings.ClampBarScale(db.barScale)
    db.optionsScale = Settings.ClampOptionsScale(db.optionsScale)
    local fontOk = false
    for _, f in ipairs(Settings.FONTS) do
        if f.key == db.optionsFont then fontOk = true end
    end
    if not fontOk then db.optionsFont = Settings.ACCOUNT_DEFAULTS.optionsFont end
    db.barGap = Settings.ClampGap(db.barGap)
    if db.barOrientation ~= "vertical" then db.barOrientation = "horizontal" end
    if db.barLayout ~= "pages" and db.barLayout ~= "compact" then db.barLayout = "rows" end
    db.rangeGray = db.rangeGray ~= false
    if db.elementIcons ~= "symbol" and db.elementIcons ~= "spell" then db.elementIcons = "auto" end
    ns.Combat.Prepare(db)
    ns.Looks.Prepare(db)
    if db.barRowSide ~= "left" then db.barRowSide = "right" end
    if db.afterCast ~= "stay" then db.afterCast = "return" end
    db.sequenceReset = ns.Sets.ClampReset(db.sequenceReset)
    for _, u in pairs(db.utility) do
        if type(u) == "table" then u.angle = Settings.ClampAngle(u.angle) end
    end
    if themes and not themes.Exists(db.theme) then
        db.theme = Settings.DEFAULT_THEME
    end
    return db
end

--- Loads TotemrufCharDB: fills defaults.
---@param db table|nil saved variables
---@return table db
function Settings.PrepareCharacter(db)
    return Settings.ApplyDefaults(db, Settings.CHARACTER_DEFAULTS)
end
