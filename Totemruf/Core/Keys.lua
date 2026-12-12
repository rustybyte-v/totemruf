-- Core/Keys.lua
-- Key binding helpers: binding actions of the field keys and short key texts
-- for the small key caps on ring segments and bar buttons, in the style of
-- Blizzard's action bars ("SHIFT-1" -> "S1"). Pure logic.
local _, ns = ...

local Keys = {}
ns.Keys = Keys

--- Number of field keys ("field 1" .. "field 8").
Keys.FIELDS = 8

--- Binding action of field key `k` (see Bindings.xml).
---@param k integer 1..Keys.FIELDS
---@return string
function Keys.FieldAction(k)
    return "CLICK TotemrufField" .. k .. "Button:LeftButton"
end

-- Abbreviations, applied in order (modifiers first).
local REPLACE = {
    { "SHIFT%-", "S" }, { "CTRL%-", "C" }, { "ALT%-", "A" }, { "META%-", "M" },
    { "MOUSEWHEELUP", "MwU" }, { "MOUSEWHEELDOWN", "MwD" },
    { "BUTTON", "M" }, { "NUMPAD", "N" },
    { "PAGEUP", "PU" }, { "PAGEDOWN", "PD" }, { "SPACE", "Spc" }, { "INSERT", "Ins" },
    { "DELETE", "Del" }, { "HOME", "Hm" }, { "END", "End" },
}

--- Short text of a binding key, e.g. "SHIFT-1" -> "S1", "BUTTON3" -> "M3".
---@param key string|nil key as returned by GetBindingKey
---@return string text "" when no key is set
function Keys.Short(key)
    if not key or key == "" then return "" end
    local text = key
    for _, r in ipairs(REPLACE) do text = text:gsub(r[1], r[2]) end
    return text
end
