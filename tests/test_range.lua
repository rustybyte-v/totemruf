-- tests/test_range.lua
-- Unit tests for Core/Range.lua: reach of standing totems (distance, buff).
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Range = ns.Range
local tests = {}

function tests.radius_defaults_and_overrides()
    T.eq(Range.Radius("stoneskin"), Range.DEFAULT_RADIUS)
    T.eq(Range.Radius("tremor"), 30)
    T.eq(Range.Radius("sentry"), nil, "sentry has no reach to judge")
    T.eq(Range.Radius(nil), Range.DEFAULT_RADIUS)
end

function tests.distance()
    T.near(Range.Distance(0, 0, 3, 4), 5)
    T.eq(Range.Distance(nil, 0, 3, 4), nil)
end

function tests.status_by_distance()
    local placed = { x = 100, y = 100, map = 1 }
    T.eq(Range.Status("searing", placed, { x = 110, y = 100, map = 1 }), "near")
    T.eq(Range.Status("searing", placed, { x = 125, y = 100, map = 1 }), "far")
    T.eq(Range.Status("magma", placed, { x = 110, y = 100, map = 1 }), "far", "magma reaches only 8 yards")
end

function tests.distance_wins_over_buff()
    local placed = { x = 0, y = 0, map = 1 }
    T.eq(Range.Status("stoneskin", placed, { x = 5, y = 0, map = 1 }, false), "near")
end

function tests.status_by_buff_without_positions()
    T.eq(Range.Status("stoneskin", nil, nil, true), "near")
    T.eq(Range.Status("stoneskin", nil, nil, false), "far")
    T.eq(Range.Status("stoneskin", nil, nil, nil), nil, "unreadable buff stays unknown")
    T.eq(Range.Status("searing", nil, nil, false), nil, "no buff totem: unknown without positions")
end

function tests.other_map_is_unknown()
    local placed = { x = 0, y = 0, map = 1 }
    T.eq(Range.Status("searing", placed, { x = 500, y = 0, map = 2 }), nil)
end

function tests.sentry_never_far()
    T.eq(Range.Status("sentry", { x = 0, y = 0, map = 1 }, { x = 900, y = 0, map = 1 }), nil)
end

return tests
