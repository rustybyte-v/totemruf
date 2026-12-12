-- tests/test_geometry.lua
-- Unit tests for Core/Geometry.lua: segment layout, hit testing, rank fans, satellites.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local G = ns.Geometry
local tests = {}

local four = G.NewLayout(4, 40, 120)

function tests.four_directions_match_elements()
    local zone, index = G.HitTest(four, 0, 80)
    T.eq(zone, "segment"); T.eq(ns.Elements.ByIndex(index).key, "earth")
    zone, index = G.HitTest(four, 80, 0)
    T.eq(ns.Elements.ByIndex(index).key, "water")
    zone, index = G.HitTest(four, 0, -80)
    T.eq(ns.Elements.ByIndex(index).key, "air")
    zone, index = G.HitTest(four, -80, 0)
    T.eq(ns.Elements.ByIndex(index).key, "fire")
end

function tests.center_and_outside()
    T.eq(G.HitTest(four, 0, 0), "center")
    T.eq(G.HitTest(four, 39.9, 0), "center")
    T.eq(G.HitTest(four, 40, 0), "segment", "inner edge belongs to ring")
    T.eq(G.HitTest(four, 120, 0), "segment", "outer edge still inside")
    T.eq(G.HitTest(four, 120.1, 0), "outside")
end

function tests.segment_boundaries_near_diagonals()
    -- just right of the up/right boundary (45 deg) -> right segment
    local a = math.rad(45.5)
    local _, index = G.HitTest(four, math.sin(a) * 100, math.cos(a) * 100)
    T.eq(index, 2)
    a = math.rad(44.5)
    _, index = G.HitTest(four, math.sin(a) * 100, math.cos(a) * 100)
    T.eq(index, 1)
    -- just left of up (359 deg) still segment 1
    a = math.rad(-1)
    _, index = G.HitTest(four, math.sin(a) * 100, math.cos(a) * 100)
    T.eq(index, 1)
end

function tests.draw_and_hit_use_same_geometry()
    for _, count in ipairs({ 1, 3, 4, 5, 6, 7, 9 }) do
        local layout = G.NewLayout(count, 30, 110)
        for i = 1, count do
            local x, y = G.SegmentCenter(layout, i)
            local zone, index = G.HitTest(layout, x, y)
            T.eq(zone, "segment", "count " .. count)
            T.eq(index, i, "count " .. count .. " segment center")
        end
    end
end

function tests.every_segment_reachable_with_many_totems()
    local layout = G.NewLayout(7, 30, 110)
    local seen = {}
    for angle = 0, 359 do
        local a = math.rad(angle)
        local _, index = G.HitTest(layout, math.sin(a) * 70, math.cos(a) * 70)
        seen[index] = true
    end
    for i = 1, 7 do T.ok(seen[i], "segment " .. i .. " reachable") end
end

function tests.cursor_to_local_respects_effective_scale()
    -- frame center at (500, 400) in frame units, effective scale 1.25
    local dx, dy = G.CursorToLocal(650, 550, 1.25, 500, 400)
    T.near(dx, 20); T.near(dy, 40)
end

function tests.clamp_offset_keeps_ring_on_screen()
    local x, y = G.ClampOffset(900, -900, 120, 1920, 1080)
    T.eq(x, 960 - 120); T.eq(y, -(540 - 120))
    x, y = G.ClampOffset(10, 20, 120, 1920, 1080)
    T.eq(x, 10); T.eq(y, 20)
end

function tests.invalid_layout_rejected()
    T.errors(function() G.NewLayout(0, 10, 20) end)
    T.errors(function() G.NewLayout(4, 30, 20) end)
end

return tests
