-- tests/test_timers.lua
-- Unit tests for Core/Timers.lua: time texts, duration arc, combat-safe totem tracker.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Timers = ns.Timers
local tests = {}

function tests.format()
    T.eq(Timers.Format(105), "1:45")
    T.eq(Timers.Format(60), "1:00")
    T.eq(Timers.Format(59.6), "1:00", "rounded")
    T.eq(Timers.Format(45.2), "45")
    T.eq(Timers.Format(0), "")
    T.eq(Timers.Format(nil), "")
    T.eq(Timers.Format(300), "5:00")
end

function tests.base_name_strips_ranks()
    T.eq(Timers.BaseName("Searing Totem IV"), "Searing Totem")
    T.eq(Timers.BaseName("Stoneskin Totem"), "Stoneskin Totem")
    T.eq(Timers.BaseName("Stoneskin Totem(Rank 2)"), "Stoneskin Totem")
    T.eq(Timers.BaseName("Totem der Steinhaut III"), "Totem der Steinhaut")
    T.eq(Timers.BaseName(nil), nil)
end

function tests.remaining()
    T.eq(Timers.Remaining(100, 120, 150), 70)
    T.eq(Timers.Remaining(100, 120, 230), nil, "expired")
    T.eq(Timers.Remaining(100, 0, 150), nil, "no duration")
    T.eq(Timers.Remaining(nil, 120, 150), nil)
end

function tests.is_active()
    local active = { fire = { name = "Searing Totem II", start = 1, duration = 30 } }
    T.ok(Timers.IsActive(active, "fire", "Searing Totem"))
    T.ok(not Timers.IsActive(active, "fire", "Magma Totem"))
    T.ok(not Timers.IsActive(active, "earth", "Searing Totem"))
    T.ok(not Timers.IsActive(nil, "fire", "Searing Totem"))
end

function tests.slot_mapping_covers_all_elements()
    local seen = {}
    for _, key in pairs(Timers.SLOT_ELEMENT) do seen[key] = true end
    for _, e in ipairs(ns.Elements.list) do T.ok(seen[e.key], e.key) end
end

function tests.arc_dots()
    local dots = ns.Timers.ArcDots(0, 80, 5, 0.6)
    T.eq(#dots, 5)
    T.eq(dots[1].angle, 320, "counter-clockwise end first")
    T.eq(dots[3].angle, 0)
    T.eq(dots[5].angle, 40)
    T.ok(dots[3].lit and not dots[4].lit, "60 % of 5 dots lit")
    local none = ns.Timers.ArcDots(90, 80, 4, 0)
    for _, d in ipairs(none) do T.ok(not d.lit) end
    local all = ns.Timers.ArcDots(90, 80, 4, 1.5)
    for _, d in ipairs(all) do T.ok(d.lit) end
end

function tests.tracker_learns_durations_and_follows_casts()
    local tr = Timers.NewTracker()
    -- out of combat: readable values teach the duration
    Timers.Observe(tr, 2, "Stoneskin Totem III", 100, 120, "icon")
    T.eq(tr.durations["Stoneskin Totem"], 120)
    T.eq(Timers.Active(tr, 150).earth.name, "Stoneskin Totem III")
    -- in combat: a cast of a known totem starts a new timer
    Timers.Placed(tr, 2, "Stoneskin Totem", "icon", 300)
    local a = Timers.Active(tr, 310).earth
    T.eq(a.start, 300); T.eq(a.duration, 120)
    T.eq(Timers.Active(tr, 421).earth, nil, "expired")
    -- unknown duration: the slot is cleared instead of showing a wrong time
    Timers.Placed(tr, 1, "Magma Totem", "icon", 300)
    T.eq(Timers.Active(tr, 301).fire, nil)
    -- empty slot / recall
    Timers.Observe(tr, 2, nil)
    T.eq(Timers.Active(tr, 301).earth, nil)
    Timers.Placed(tr, 2, "Stoneskin Totem", "icon", 400)
    Timers.Clear(tr)
    T.eq(next(Timers.Active(tr, 401)), nil)
end

return tests
