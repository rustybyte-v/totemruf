-- tests/test_looks.lua
-- Unit tests for Core/Looks.lua (styles, presets, places, docking) and the
-- arcs of Core/Geometry.lua.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Looks, S = ns.Looks, ns.Settings
local tests = {}

function tests.defaults_look_like_before()
    local db = S.PrepareAccount({}, ns.Themes)
    T.eq(db.style, "bronze"); T.eq(db.barStyle, "bronze"); T.eq(db.shockStyle, "bronze")
    T.eq(db.compactPlace, "row"); T.eq(db.shockForm, "row")
    T.eq(db.shockPlace, "free"); T.eq(db.maelstromPlace, "free")
    T.eq(db.barDockOffset.x, 0); T.eq(db.barArcPosition.x, Looks.DEFAULT_BAR_ARC_POSITION.x)
    T.ok(db.barArcPosition ~= Looks.DEFAULT_BAR_ARC_POSITION, "a copy, not the shared default")
    T.eq(Looks.CurrentPreset(db), "bronze")
end

function tests.old_common_style_is_taken_over()
    local db = S.PrepareAccount({ style = "night" }, ns.Themes)
    T.eq(db.barStyle, "night"); T.eq(db.shockStyle, "night")
    -- later each display keeps its own
    db.style = "mist"
    S.PrepareAccount(db, ns.Themes)
    T.eq(db.style, "mist"); T.eq(db.barStyle, "night")
end

function tests.invalid_looks_are_repaired()
    local db = S.PrepareAccount({ style = "dark", barStyle = "neon", shockPlace = "moon", maelstromPlace = 3,
        compactPlace = "x", shockForm = "x", barDockOffset = "x" }, ns.Themes)
    T.eq(db.barStyle, "dark"); T.eq(db.shockPlace, "free"); T.eq(db.maelstromPlace, "free")
    T.eq(db.compactPlace, "row"); T.eq(db.shockForm, "row"); T.eq(db.barDockOffset.y, 0)
end

function tests.presets_set_and_recognize()
    local db = S.PrepareAccount({ shockBar = false }, ns.Themes)
    for _, preset in ipairs(Looks.PRESETS) do
        T.ok(Looks.ApplyPreset(db, preset.key))
        T.eq(Looks.CurrentPreset(db), preset.key)
        S.PrepareAccount(db, ns.Themes)
        T.eq(Looks.CurrentPreset(db), preset.key, "every value of a preset is valid")
    end
    T.eq(db.shockBar, false, "a preset switches nothing on")
    db.barStyle = "mist"
    T.eq(Looks.CurrentPreset(db), nil, "own mix")
    T.eq(Looks.ApplyPreset(db, "nope"), false)
end

function tests.classic_presets_keep_a_classic_form()
    local db = S.PrepareAccount({ maelstromForm = "ring" }, ns.Themes)
    Looks.ApplyPreset(db, "dark")
    T.eq(db.maelstromForm, "ring")
    Looks.ApplyPreset(db, "mist")
    T.eq(db.maelstromForm, "arc")
    Looks.ApplyPreset(db, "night")
    T.eq(db.maelstromForm, "dots")
end

function tests.places()
    T.eq(Looks.BarPlace({ barLayout = "rows", compactPlace = "player" }), "row", "only the compact bar")
    T.eq(Looks.BarPlace({ barLayout = "compact", compactPlace = "player" }), "player")
    T.eq(Looks.MaelstromPlace({ maelstromForm = "arc", maelstromPlace = "player" }), "free")
    T.eq(Looks.MaelstromPlace({ maelstromForm = "dots", maelstromPlace = "player" }), "player")
end

function tests.dock_centers()
    local rect = { left = 100, right = 300, top = 60, bottom = 20 }
    local x, y = Looks.DockCenter("maelstrom", "castbar", rect, 200, 14)
    T.eq(x, 200); T.ok(y - 7 > 60, "above the cast bar")
    x, y = Looks.DockCenter("shock", "castbar", rect, 160, 36)
    T.eq(x, 200); T.ok(y + 18 < 20, "below the cast bar")
    x, y = Looks.DockCenter("shock", "player", rect, 160, 36)
    T.ok(x - 80 > 300, "right of the bars"); T.eq(y, 40)
    local _, away = Looks.DockCenter("shock", "player", rect, 160, 36, 0, { left = 310, right = 500, top = 60, bottom = 40 })
    T.ok(away + 18 < 40, "below a cast bar that is in the way")
    local _, stay = Looks.DockCenter("shock", "player", rect, 160, 36, 0, { left = 600, right = 800, top = 60, bottom = 40 })
    T.eq(stay, 40)
    x, y = Looks.DockCenter("maelstrom", "player", rect, 200, 14)
    T.eq(x - 100, 100, "lines up with the mana bar"); T.ok(y + 7 < 20)
    local _, lower = Looks.DockCenter("bar", "player", rect, 200, 40, 20)
    local _, upper = Looks.DockCenter("bar", "player", rect, 200, 40)
    T.eq(upper - lower, 20, "room for the Maelstrom display")
end

function tests.open_styles_of_the_themes()
    for _, key in ipairs({ "runes", "bar" }) do
        for _, style in ipairs({ "native", "mist" }) do
            local def = ns.Themes.Styled(ns.Themes.Get(key), style)
            T.eq(def.open, true); T.eq(def.flat, true)
            T.eq(def, ns.Themes.Styled(ns.Themes.Get(key), style, true), "no border option")
        end
    end
    T.eq(S.ElementIcons("auto", "ring", "native"), "spell")
    T.eq(S.ElementIcons("auto", "ring", "night"), "symbol")
    T.eq(S.ElementIcons("symbol", "ring", "mist"), "symbol")
end

function tests.arc_left_of_the_character()
    local p, w, h = ns.Geometry.ArcPoints(4, 50, 150, "left")
    T.eq(#p, 4)
    T.ok(p[1].y > p[2].y and p[3].y > p[4].y, "top to bottom")
    T.ok(p[2].x < p[1].x and p[3].x < p[4].x, "bulges away from the character")
    T.near(math.sqrt((p[1].x - p[2].x) ^ 2 + (p[1].y - p[2].y) ^ 2), 50, "even spacing")
    T.near(p[1].y - p[4].y, h); T.near(p[1].x - p[2].x, w)
    -- many icons widen the circle instead of closing it
    local many = ns.Geometry.ArcPoints(10, 50, 150, "left")
    T.near(math.sqrt((many[1].x - many[2].x) ^ 2 + (many[1].y - many[2].y) ^ 2), 50)
    T.ok(many[1].y > many[2].y, "never turns back")
end

function tests.arc_below_the_character()
    local p = ns.Geometry.ArcPoints(3, 50, 130, "down")
    T.ok(p[1].x < p[2].x and p[2].x < p[3].x, "left to right")
    T.ok(p[2].y < p[1].y, "the middle hangs lowest")
    T.eq(#ns.Geometry.ArcPoints(0, 50, 130, "down"), 0)
    local one = ns.Geometry.ArcPoints(1, 50, 130, "down")
    T.near(one[1].x, 0); T.near(one[1].y, 0)
end

return tests
