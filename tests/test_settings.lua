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
    T.eq(db.barScale, 1.5); T.eq(db.barGap, 0)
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
    db = S.PrepareAccount({ barLayout = "x", style = "neon" }, ns.Themes)
    T.eq(db.barLayout, "rows"); T.eq(db.style, "bronze")
    db = S.PrepareAccount({ optionsScale = 3, optionsFont = "comic" }, ns.Themes)
    T.eq(db.optionsScale, 1.3); T.eq(db.optionsFont, "friz")
    T.eq(S.FontFile("arial"), S.FONTS[2].file)
    T.eq(S.FontFile("nope"), S.FONTS[1].file)
end

return tests
