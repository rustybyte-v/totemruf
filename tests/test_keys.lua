-- tests/test_keys.lua
-- Unit tests for Core/Keys.lua: short key texts and field binding actions.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Keys = ns.Keys
local tests = {}

function tests.short_key_texts()
    T.eq(Keys.Short("SHIFT-1"), "S1")
    T.eq(Keys.Short("CTRL-SHIFT-F5"), "CSF5")
    T.eq(Keys.Short("BUTTON4"), "M4")
    T.eq(Keys.Short("ALT-NUMPAD3"), "AN3")
    T.eq(Keys.Short("F12"), "F12")
    T.eq(Keys.Short(nil), "")
end

function tests.field_actions()
    T.eq(Keys.FieldAction(3), "CLICK TotemrufField3Button:LeftButton")
    T.eq(Keys.FIELDS, 8)
end

return tests
