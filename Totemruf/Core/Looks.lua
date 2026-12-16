-- Core/Looks.lua
-- How every display looks and where it sits: one style per display (ring,
-- bar, shock bar), the arrangement and place of the compact bar, the shock
-- bar and the Maelstrom display, and presets that set all of it at once.
-- Pure logic: valid settings and dock positions. Textures and colors live in
-- Themes/Themes.lua, the frames in Client/.
--
-- Styles: "bronze", "dark" and "night" draw plates and frames of their own;
-- "native" imitates the dark game interface (minimap ring, action slots, cast
-- bar), "mist" goes without any frame. The last two are the "open" styles:
-- no plates, no logo, no names - the world stays visible between the icons.
local _, ns = ...

local Looks = {}
ns.Looks = Looks

Looks.STYLES = { "bronze", "dark", "night", "native", "mist" }
--- Compact bar: in a row, in an arc beside the character, at the player frame.
Looks.COMPACT_PLACES = { "row", "arc", "player" }
--- Shock bar: in a row or in a shallow arc.
Looks.SHOCK_FORMS = { "row", "arc" }
--- Shock bar and Maelstrom display: where they sit.
Looks.PLACES = { "free", "castbar", "player" }

--- Default offsets (from the screen center) of the arcs around the character,
--- who stands above the middle of the screen with the usual camera. Every arc
--- keeps a position of its own, so switching back and forth loses nothing.
Looks.DEFAULT_BAR_ARC_POSITION = { x = -170, y = 130 }
Looks.DEFAULT_MAELSTROM_ARC_POSITION = { x = 170, y = 130 }
Looks.DEFAULT_SHOCK_ARC_POSITION = { x = 0, y = 10 }

--- True when `value` is one of `list`.
---@param value any
---@param list string[]
---@return boolean
function Looks.OneOf(value, list)
    for _, v in ipairs(list) do
        if v == value then return true end
    end
    return false
end
local OneOf = Looks.OneOf

--- True for the styles without plates, logo and names.
---@param style string|nil
---@return boolean
function Looks.IsOpen(style)
    return style == "native" or style == "mist"
end

--- True for the styles the option "no border" applies to.
---@param style string|nil
---@return boolean
function Looks.HasBorderOption(style)
    return style == "dark" or style == "night"
end

-- Presets -----------------------------------------------------------------------

-- A classic look: one style everywhere, everything in rows and freely placed.
local function Classic(style)
    return { style = style, barStyle = style, shockStyle = style, compactPlace = "row",
        shockForm = "row", shockPlace = "free", maelstromPlace = "free" }
end

--- Presets in display order: key and the settings each one writes.
--- `maelstromForm` is absent in the classic ones: they keep any classic form.
---@type { key: string, set: table<string, string> }[]
Looks.PRESETS = {
    { key = "bronze", set = Classic("bronze") },
    { key = "dark", set = Classic("dark") },
    { key = "night", set = Classic("night") },
    { key = "native", set = { style = "native", barStyle = "native", shockStyle = "native", compactPlace = "row",
        shockShape = "square", shockForm = "row", shockPlace = "castbar",
        maelstromForm = "segments", maelstromPlace = "castbar" } },
    { key = "mist", set = { style = "mist", barStyle = "mist", shockStyle = "mist", compactPlace = "arc",
        shockShape = "round", shockForm = "arc", shockPlace = "free",
        maelstromForm = "arc", maelstromPlace = "free" } },
    { key = "frame", set = { style = "native", barStyle = "native", shockStyle = "native", compactPlace = "player",
        shockShape = "square", shockForm = "row", shockPlace = "player",
        maelstromForm = "segments", maelstromPlace = "player" } },
}

--- Maelstrom forms that came with the open looks (never part of a classic one).
local function OpenForm(form)
    return form == "segments" or form == "arc"
end

--- Preset definition by key.
local function Preset(key)
    for _, p in ipairs(Looks.PRESETS) do
        if p.key == key then return p end
    end
end

--- Writes every look setting of a preset. Switches no display on or off.
---@param db table
---@param key string
---@return boolean ok false for an unknown preset
function Looks.ApplyPreset(db, key)
    local preset = Preset(key)
    if not preset then return false end
    for k, v in pairs(preset.set) do db[k] = v end
    if not preset.set.maelstromForm and OpenForm(db.maelstromForm) then db.maelstromForm = "dots" end
    return true
end

--- The preset the settings match exactly; nil = the player's own mix.
---@param db table
---@return string|nil key
function Looks.CurrentPreset(db)
    for _, preset in ipairs(Looks.PRESETS) do
        local same = preset.set.maelstromForm ~= nil or not OpenForm(db.maelstromForm)
        for k, v in pairs(preset.set) do
            if db[k] ~= v then same = false end
        end
        if same then return preset.key end
    end
    return nil
end

-- Settings ----------------------------------------------------------------------

--- Puts every look setting of TotemrufDB into its valid range. Bar and shock
--- bar of older versions shared the style of the ring: they take it over.
---@param db table
function Looks.Prepare(db)
    if not OneOf(db.style, Looks.STYLES) then db.style = "bronze" end
    if not OneOf(db.barStyle, Looks.STYLES) then db.barStyle = db.style end
    if not OneOf(db.shockStyle, Looks.STYLES) then db.shockStyle = db.style end
    db.plainDark = db.plainDark == true
    if not OneOf(db.compactPlace, Looks.COMPACT_PLACES) then db.compactPlace = "row" end
    if not OneOf(db.shockForm, Looks.SHOCK_FORMS) then db.shockForm = "row" end
    if not OneOf(db.shockPlace, Looks.PLACES) then db.shockPlace = "free" end
    if not OneOf(db.maelstromPlace, Looks.PLACES) then db.maelstromPlace = "free" end
    local Clamp, none = ns.Combat.ClampPosition, { x = 0, y = 0 }
    db.barArcPosition = Clamp(db.barArcPosition, Looks.DEFAULT_BAR_ARC_POSITION)
    db.shockArcPosition = Clamp(db.shockArcPosition, Looks.DEFAULT_SHOCK_ARC_POSITION)
    db.maelstromArcPosition = Clamp(db.maelstromArcPosition, Looks.DEFAULT_MAELSTROM_ARC_POSITION)
    -- docked displays: what the player dragged them away from the dock
    db.barDockOffset = Clamp(db.barDockOffset, none)
    db.shockDockOffset = Clamp(db.shockDockOffset, none)
    db.maelstromDockOffset = Clamp(db.maelstromDockOffset, none)
end

--- Place of the bar: only the compact layout has one beside "row".
---@param db table
---@return string "row" | "arc" | "player"
function Looks.BarPlace(db)
    if db.barLayout ~= "compact" then return "row" end
    return db.compactPlace or "row"
end

--- Place of the Maelstrom display; the arc always stands free beside the character.
---@param db table
---@return string "free" | "castbar" | "player"
function Looks.MaelstromPlace(db)
    if db.maelstromForm == "arc" then return "free" end
    return db.maelstromPlace or "free"
end

-- Docking -----------------------------------------------------------------------

---@class TotemrufRect
---@field left number
---@field right number
---@field top number
---@field bottom number

local DOCK_GAP = 8 -- space to the docked frame (its border lies in it)

--- Center of a docked display on the screen.
---@param what string "shock" | "maelstrom" | "bar"
---@param place string "castbar" (cast bar) | "player" (health and mana bar of the player)
---@param rect TotemrufRect the dock
---@param width number size of the display
---@param height number
---@param used? number room already taken below the player's bars
---@param avoid? TotemrufRect|nil cast bar: shocks beside the player frame go below it when it is in the way
---@return number x
---@return number y
function Looks.DockCenter(what, place, rect, width, height, used, avoid)
    local middle = (rect.left + rect.right) / 2
    if place == "castbar" then
        -- Maelstrom above the cast bar, the shocks below it
        if what == "maelstrom" then return middle, rect.top + DOCK_GAP + height / 2 end
        return middle, rect.bottom - DOCK_GAP - height / 2
    end
    -- player frame: the shocks beside the bars, everything else below them
    if what == "shock" then
        local x, y = rect.right + DOCK_GAP + 4 + width / 2, (rect.top + rect.bottom) / 2
        if avoid and avoid.left < x + width / 2 and avoid.right > x - width / 2
            and avoid.bottom < y + height / 2 and avoid.top > y - height / 2 then
            y = avoid.bottom - DOCK_GAP - height / 2
        end
        return x, y
    end
    return rect.left + width / 2, rect.bottom - DOCK_GAP - (used or 0) - height / 2
end
