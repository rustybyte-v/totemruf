-- Core/Combat.lua
-- Combat displays next to the totems: the shock bar (Earth, Flame and Frost
-- Shock, Stormstrike as click buttons with cooldown / range / mana state)
-- and the Maelstrom Weapon display (stacks up to 5). Pure logic: which
-- spells, which state wins, valid settings. The frames live in
-- Client/Combat.lua.
local _, ns = ...

local Combat = {}
ns.Combat = Combat

---@class TotemrufShockEntry
---@field key string stable key
---@field spellID integer rank-1 spell (name and icon come from the client)
---@field element string element whose color the button rim takes

--- Spells of the shock bar, in bar order. Unlearned ones are left out.
---@type TotemrufShockEntry[]
Combat.SHOCKS = {
    { key = "earth_shock", spellID = 8042, element = "earth" },
    { key = "flame_shock", spellID = 8050, element = "fire" },
    { key = "frost_shock", spellID = 8056, element = "water" },
    { key = "stormstrike", spellID = 17364, element = "air" },
}

--- Maelstrom Weapon buff IDs of the clients this addon may meet (Wrath
--- talent, Season of Discovery rune, later talent). The buff is also found
--- by the localized name of any of them.
Combat.MAELSTROM_SPELLS = { 53817, 408505, 344179, 187881 }
--- Stacks at which Lightning Bolt is instant.
Combat.MAELSTROM_MAX = 5
--- Lightning Bolt: its cast time shows the stacks (readable in combat).
Combat.LIGHTNING_BOLT = 403
--- Share of the cast time each stack takes off.
Combat.MAELSTROM_STEP = 0.2

--- Word parts of the buff name in the supported languages; a client with
--- its own buff ID is still found by the name.
Combat.MAELSTROM_WORDS = { "maelstrom", "mahlstrom" }

--- True when an aura name is Maelstrom Weapon (any client, any rank).
---@param name any
---@return boolean
function Combat.IsMaelstromName(name)
    if type(name) ~= "string" then return false end
    local lower = name:lower()
    for _, word in ipairs(Combat.MAELSTROM_WORDS) do
        if lower:find(word, 1, true) then return true end
    end
    return false
end

Combat.SHAPES = { "round", "square" }
Combat.FORMS = { "dots", "ring", "bar", "segments", "arc" }

--- Tint state of a shock button (the cooldown shows as a swipe on top);
--- the first that applies wins: no mana, out of range, not usable, ready.
--- nil fields are unknown (e.g. no target, secret in combat) and never tint.
---@param s { noMana: boolean|nil, inRange: boolean|nil, usable: boolean|nil }
---@return string "mana" | "range" | "unusable" | "ready"
function Combat.ShockState(s)
    if s.noMana then return "mana" end
    if s.inRange == false then return "range" end
    if s.usable == false then return "unusable" end
    return "ready"
end

--- Cast time of Lightning Bolt without stacks, from a cast time with a
--- known stack count; nil when it cannot tell (full stacks: instant).
---@param castTime number current cast time (ms)
---@param stacks integer known stacks at that moment
---@return number|nil
function Combat.BaseCastTime(castTime, stacks)
    if type(castTime) ~= "number" or type(stacks) ~= "number" then return nil end
    local share = 1 - Combat.MAELSTROM_STEP * stacks
    if share <= 0 or castTime <= 0 then return nil end
    return castTime / share
end

--- Stacks from the current Lightning Bolt cast time: each stack takes
--- MAELSTROM_STEP of the base cast time off. nil when unknown.
---@param castTime number|nil current cast time (ms)
---@param base number|nil cast time without stacks (ms)
---@return integer|nil
function Combat.StacksFromCastTime(castTime, base)
    if type(castTime) ~= "number" or type(base) ~= "number" or base <= 0 then return nil end
    local stacks = math.floor((1 - castTime / base) / Combat.MAELSTROM_STEP + 0.5)
    return math.max(0, math.min(Combat.MAELSTROM_MAX, stacks))
end

--- Stacks clamped to 0..MAELSTROM_MAX (nil or nonsense = 0).
---@param stacks any
---@return integer
function Combat.ClampStacks(stacks)
    if type(stacks) ~= "number" then return 0 end
    return math.max(0, math.min(Combat.MAELSTROM_MAX, math.floor(stacks)))
end

--- True when `value` is one of `list`.
local function OneOf(value, list)
    for _, v in ipairs(list) do
        if v == value then return true end
    end
    return false
end

--- Default screen offsets (from the screen center) of the two displays.
Combat.DEFAULT_SHOCK_POSITION = { x = 0, y = -200 }
Combat.DEFAULT_MAELSTROM_POSITION = { x = 0, y = -150 }

--- Valid position table (offset from the screen center).
---@param pos any
---@param default { x: number, y: number }
---@return { x: number, y: number }
function Combat.ClampPosition(pos, default)
    if type(pos) ~= "table" or type(pos.x) ~= "number" or type(pos.y) ~= "number" then
        return { x = default.x, y = default.y }
    end
    return pos
end

--- Color of the Maelstrom display at full stacks, "RRGGBB": the default and
--- the suggestions of the settings window (key = part of the locale key).
Combat.DEFAULT_FULL_COLOR = "FFD173"
Combat.FULL_COLORS = {
    { key = "GOLD", hex = Combat.DEFAULT_FULL_COLOR },
    { key = "ORANGE", hex = "FF8C1A" },
    { key = "RED", hex = "FF4D4D" },
    { key = "GREEN", hex = "5CF26B" },
    { key = "VIOLET", hex = "C780FF" },
    { key = "WHITE", hex = "FFFFFF" },
}

--- Red, green and blue (0-1) of an "RRGGBB" color; the default for anything else.
---@param hex any
---@return number r
---@return number g
---@return number b
function Combat.ColorRGB(hex)
    if type(hex) ~= "string" or not hex:match("^%x%x%x%x%x%x$") then hex = Combat.DEFAULT_FULL_COLOR end
    local function Part(from) return tonumber(hex:sub(from, from + 1), 16) / 255 end
    return Part(1), Part(3), Part(5)
end

--- "RRGGBB" of red, green and blue (0-1).
---@return string
function Combat.ColorHex(r, g, b)
    local function Part(v) return math.floor(math.min(1, math.max(0, v)) * 255 + 0.5) end
    return ("%02X%02X%02X"):format(Part(r), Part(g), Part(b))
end

--- Puts every combat display setting of TotemrufDB into its valid range.
---@param db table
function Combat.Prepare(db)
    db.shockBar = db.shockBar == true
    if not OneOf(db.shockShape, Combat.SHAPES) then db.shockShape = "round" end
    db.shockCombatOnly = db.shockCombatOnly == true
    db.shockPosition = Combat.ClampPosition(db.shockPosition, Combat.DEFAULT_SHOCK_POSITION)
    db.maelstrom = db.maelstrom == true
    if not OneOf(db.maelstromForm, Combat.FORMS) then db.maelstromForm = "dots" end
    db.maelstromCombatOnly = db.maelstromCombatOnly == true
    db.maelstromColor = Combat.ColorHex(Combat.ColorRGB(db.maelstromColor))
    db.maelstromPosition = Combat.ClampPosition(db.maelstromPosition, Combat.DEFAULT_MAELSTROM_POSITION)
end
