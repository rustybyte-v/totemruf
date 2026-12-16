-- tests/test_settings.lua
-- Unit tests for Core/Settings.lua: defaults, repair and clamping of the saved variables.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local S = ns.Settings
local tests = {}

local CATALOG = {
    GetTotem = function(key)
        local all = {
            earth_a = { key = "earth_a", element = "earth" },
            fire_a = { key = "fire_a", element = "fire" },
        }
        return all[key]
    end,
}

function tests.fresh_account_gets_defaults()
    local db = S.PrepareAccount(nil, ns.Themes)
    T.eq(db.theme, "runes"); T.eq(db.scale, 1.0)
    T.eq(db.position.x, 0); T.eq(db.position.y, 0)
end

function tests.new_players_start_frameless()
    local db = S.PrepareAccount(nil, ns.Themes)
    T.eq(ns.Looks.CurrentPreset(db), "mist"); T.eq(db.elementIcons, "symbol")
    T.eq(db.hideBlizzardTotemBar, true); T.eq(db.callEffect, false)
    T.eq(db.showTimers, true); T.eq(db.rangeGray, true); T.eq(db.showTooltips, true)
    T.eq(db.minimap.show, true); T.eq(db.showRanks, false); T.eq(db.optionsFont, "friz")
    local profile = ns.Profiles.Setup(db, S.PrepareCharacter(nil), ns.Catalog, ns.Themes, "Thrall")
    T.eq(profile.hideBlizzardTotemBar, true, "into the standard profile"); T.eq(profile.callEffect, false)
    T.eq(profile.displayMode, "classic", "by element")
    -- loading again changes nothing the player set since
    db.style, db.elementIcons = "bronze", "auto"
    S.PrepareAccount(db, ns.Themes)
    T.eq(db.style, "bronze"); T.eq(db.elementIcons, "auto")
end

function tests.existing_players_keep_their_look()
    local db = S.PrepareAccount({ welcomed = true, optionsFont = "arial" }, ns.Themes)
    T.eq(db.style, "bronze"); T.eq(db.elementIcons, "auto"); T.eq(db.optionsFont, "arial")
    T.eq(db.hideBlizzardTotemBar, false); T.eq(db.callEffect, true)
end

function tests.missing_fields_are_added_and_existing_kept()
    local db = S.PrepareAccount({ theme = "bar", position = { x = 12 } }, ns.Themes)
    T.eq(db.theme, "bar"); T.eq(db.position.x, 12); T.eq(db.position.y, 0); T.eq(db.scale, 1.0)
end

function tests.invalid_values_are_repaired()
    local db = S.PrepareAccount({ theme = "gone", scale = 7, position = "x" }, ns.Themes)
    T.eq(db.theme, "runes"); T.eq(db.scale, S.MAX_SCALE); T.eq(db.position.x, 0)
    T.eq(S.ClampScale(0.1), S.MIN_SCALE)
    T.eq(S.ClampScale(0 / 0), 1.0)
end

function tests.classic_theme_migrates_to_bar()
    T.eq(S.PrepareAccount({ theme = "classic" }, ns.Themes).theme, "bar")
end

function tests.utility_positions_default_and_clamp()
    local db = S.PrepareAccount({ utility = { totemic_call = { angle = 400 } } }, ns.Themes)
    T.eq(db.utility.totemic_call.angle, 40); T.eq(db.utility.totemic_call.show, true)
    T.eq(db.utility.totemic_recall.angle, 135)
    T.eq(S.ClampAngle(-15), 345)
end

function tests.defaults_are_not_shared()
    local a = S.PrepareCharacter(nil)
    a.sets[1] = { name = "x" }
    local b = S.PrepareCharacter(nil)
    T.eq(b.sets[1], nil)
end

function tests.bar_size_and_gap()
    local db = S.PrepareAccount({ barScale = 9, barGap = -3 }, ns.Themes)
    T.eq(db.barScale, 2.0); T.eq(db.barGap, 0)
    -- once the size of the bar came on top of the common size
    db = S.PrepareAccount({ scale = 1.2, barScale = 0.5 }, ns.Themes)
    T.eq(db.barScale, 0.6)
    T.eq(S.PrepareAccount(db, ns.Themes).barScale, 0.6, "converted only once")
    db = S.PrepareAccount({}, ns.Themes)
    T.eq(db.barScale, 1.0); T.eq(db.barGap, 6)
    T.eq(S.ClampGap(7.6), 8)
    T.eq(S.ClampBarScale("x"), 1.0)
    T.eq(db.barOrientation, "horizontal"); T.eq(db.barRowSide, "right")
    db = S.PrepareAccount({ barOrientation = "vertical", barRowSide = "up" }, ns.Themes)
    T.eq(db.barOrientation, "vertical"); T.eq(db.barRowSide, "right")
    T.eq(db.barLayout, "rows"); T.eq(db.style, "bronze")
    db = S.PrepareAccount({ barLayout = "pages", style = "dark" }, ns.Themes)
    T.eq(db.barLayout, "pages"); T.eq(db.style, "dark")
    T.eq(S.PrepareAccount({ barLayout = "compact" }, ns.Themes).barLayout, "compact")
    T.eq(S.PrepareAccount({}, ns.Themes).elementIcons, "auto")
    T.eq(S.PrepareAccount({ elementIcons = "x" }, ns.Themes).elementIcons, "auto")
    T.eq(S.ElementIcons("auto", "ring"), "symbol"); T.eq(S.ElementIcons("auto", "bar"), "spell")
    T.eq(S.ElementIcons("spell", "ring"), "spell"); T.eq(S.ElementIcons("symbol", "bar"), "symbol")
    T.eq(S.PrepareAccount({}, ns.Themes).rangeGray, true, "grey when too far is on by default")
    T.eq(S.PrepareAccount({ rangeGray = false }, ns.Themes).rangeGray, false)
    db = S.PrepareAccount({ style = "night" }, ns.Themes)
    T.eq(db.style, "night")
    db = S.PrepareAccount({ barLayout = "x", style = "neon" }, ns.Themes)
    T.eq(db.barLayout, "rows"); T.eq(db.style, "bronze")
    db = S.PrepareAccount({ optionsScale = 3, optionsFont = "comic" }, ns.Themes)
    T.eq(db.optionsScale, 1.3); T.eq(db.optionsFont, "friz")
    T.eq(S.FontFile("friz"), S.FONTS[2].file)
    T.eq(S.FontFile("nope"), S.FONTS[1].file)
end

return tests
