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

function tests.dark_style_merges_overrides_and_keeps_the_rest()
    local runes = ns.Themes.Get("runes")
    T.eq(ns.Themes.Styled(runes, "bronze"), runes, "bronze = the definition itself")
    T.eq(ns.Themes.Styled(runes, nil), runes)
    local dark = ns.Themes.Styled(runes, "dark")
    T.ok(dark ~= runes)
    T.eq(dark.iconMode, "symbol", "round icons also in the dark ring")
    T.eq(dark.flat, true); T.eq(dark.grayLogo, true); T.eq(dark.plain, false)
    T.ok(dark.textures.ring:find("Ring%-Dark"), "dark ring texture")
    T.eq(dark.textures.lock, runes.textures.lock, "textures without override stay")
    T.eq(dark.colors.blocked, runes.colors.blocked, "colors without override stay")
    T.eq(dark.dark, nil)
    T.eq(runes.textures.ring:find("Dark"), nil, "the definition itself is untouched")
    T.eq(ns.Themes.Styled(runes, "dark"), dark, "cached")
    T.eq(ns.Themes.Styled(ns.Themes.Get("bar"), "dark").flat, true)
    -- "no border": dark rims and icon rings, everything else stays dark
    local plain = ns.Themes.Styled(runes, "dark", true)
    T.ok(plain ~= dark); T.eq(plain.plain, true); T.eq(plain.flat, true)
    T.ok(plain.textures.ring:find("Ring%-DarkPlain")); T.ok(plain.textures.iconRing:find("IconRing%-DarkPlain"))
    T.eq(plain.textures.plate, dark.textures.plate)
    T.eq(ns.Themes.Styled(runes, "bronze", true), runes, "no effect on bronze")
end

function tests.night_style()
    local runes = ns.Themes.Get("runes")
    local night = ns.Themes.Styled(runes, "night")
    T.eq(night.night, true); T.eq(night.plain, false)
    T.ok(not night.flat, "key plates stay"); T.ok(not night.grayLogo)
    T.ok(night.textures.ring:find("Ring%-Night")); T.ok(night.textures.keycap:find("KeyCap%-Night"))
    T.eq(night.textures.rune, runes.textures.rune, "untouched textures kept")
    T.eq(ns.Themes.Styled(runes, "night"), night, "cached")
    local bar = ns.Themes.Styled(ns.Themes.Get("bar"), "night")
    T.ok(bar.textures.iconRing:find("IconRing%-Night")); T.eq(bar.night, true)
    -- "no border" also for night: rims without gold, everything else stays
    local plain = ns.Themes.Styled(runes, "night", true)
    T.ok(plain ~= night); T.eq(plain.plain, true); T.eq(plain.night, true)
    T.ok(plain.textures.ring:find("Ring%-NightPlain")); T.ok(plain.textures.iconRing:find("IconRing%-NightPlain"))
    T.eq(plain.textures.keycap, night.textures.keycap)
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
