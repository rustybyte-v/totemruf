-- tests/test_themes.lua
-- Unit tests for Themes/Themes.lua: theme validation and registry.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local tests = {}

function tests.builtin_themes_registered_in_order()
    local list = ns.Themes.List()
    T.eq(list[1].key, "runes"); T.eq(list[2].key, "bar")
    T.eq(list[1].kind, "ring"); T.eq(list[2].kind, "bar")
    T.eq(#list, 2, "classic was replaced by the bar")
end

function tests.unknown_theme_falls_back_to_default()
    T.eq(ns.Themes.Get("nope").key, "runes")
end

function tests.new_theme_can_be_added()
    local base = ns.Themes.Get("bar")
    ns.Themes.Register({ key = "dark", labelKey = "THEME_DARK", iconMode = "spell", colors = base.colors, textures = {} })
    T.ok(ns.Themes.Exists("dark"))
    T.eq(#ns.Themes.List(), 3)
end

function tests.invalid_theme_rejected()
    T.errors(function() ns.Themes.Register({ key = "x", labelKey = "X", iconMode = "fancy", colors = {}, textures = {} }) end)
    T.errors(function() ns.Themes.Register({ key = "y", labelKey = "Y", iconMode = "spell", colors = { ring = { 1, 1, 1 } }, textures = {} }) end)
end

function tests.locale_fallback()
    local L = ns.BuildLocale("frFR")
    T.eq(L.ELEMENT_EARTH, "Earth")
    T.eq(ns.BuildLocale("deDE").ELEMENT_EARTH, "Erde")
    T.eq(L.SOMETHING_NEW, "SOMETHING_NEW")
end

return tests
