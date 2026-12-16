-- tests/test_combat.lua
-- Unit tests for Core/Combat.lua: shock state, Maelstrom stacks, settings.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Combat = ns.Combat
local tests = {}

function tests.shock_list()
    T.eq(#Combat.SHOCKS, 4)
    T.eq(Combat.SHOCKS[4].key, "stormstrike")
end

function tests.shock_state_order()
    T.eq(Combat.ShockState({}), "ready", "unknown never tints")
    T.eq(Combat.ShockState({ usable = true, inRange = true }), "ready")
    T.eq(Combat.ShockState({ inRange = false }), "range")
    T.eq(Combat.ShockState({ usable = false }), "unusable")
    T.eq(Combat.ShockState({ noMana = true, inRange = false, usable = false }), "mana", "mana wins")
    T.eq(Combat.ShockState({ inRange = false, usable = false }), "range", "range before unusable")
end

function tests.maelstrom_name()
    T.ok(Combat.IsMaelstromName("Maelstrom Weapon"))
    T.ok(Combat.IsMaelstromName("Waffe des Mahlstroms"))
    T.ok(not Combat.IsMaelstromName("Lightning Shield"))
    T.ok(not Combat.IsMaelstromName(nil))
end

function tests.stacks_from_cast_time()
    local base = Combat.BaseCastTime(1500, 2) -- 2 stacks: 60 % of 2500 ms
    T.near(base, 2500)
    T.eq(Combat.StacksFromCastTime(2500, base), 0)
    T.eq(Combat.StacksFromCastTime(2000, base), 1)
    T.eq(Combat.StacksFromCastTime(500, base), 4)
    T.eq(Combat.StacksFromCastTime(0, base), 5, "instant = full")
    T.eq(Combat.StacksFromCastTime(1480, base), 2, "rounded")
    T.eq(Combat.StacksFromCastTime(1500, nil), nil, "no base yet")
    T.eq(Combat.BaseCastTime(0, 5), nil, "full stacks tell nothing")
end

function tests.clamp_stacks()
    T.eq(Combat.ClampStacks(3), 3)
    T.eq(Combat.ClampStacks(9), 5)
    T.eq(Combat.ClampStacks(-1), 0)
    T.eq(Combat.ClampStacks(nil), 0)
    T.eq(Combat.ClampStacks("x"), 0)
end

function tests.prepare_defaults()
    local db = {}
    Combat.Prepare(db)
    T.eq(db.shockBar, false); T.eq(db.shockShape, "round"); T.eq(db.shockCombatOnly, false)
    T.eq(db.maelstrom, false); T.eq(db.maelstromForm, "dots"); T.eq(db.maelstromCombatOnly, false)
    T.eq(db.shockPosition.y, Combat.DEFAULT_SHOCK_POSITION.y)
    T.ok(db.shockPosition ~= Combat.DEFAULT_SHOCK_POSITION, "a copy, not the shared default")
end

function tests.prepare_keeps_valid_and_fixes_invalid()
    local db = { shockBar = true, shockShape = "square", maelstrom = true, maelstromForm = "ring",
        shockPosition = { x = 10, y = 20 }, maelstromPosition = { x = "a" } }
    Combat.Prepare(db)
    T.eq(db.shockBar, true); T.eq(db.shockShape, "square")
    T.eq(db.maelstromForm, "ring")
    T.eq(db.shockPosition.x, 10)
    T.eq(db.maelstromPosition.x, Combat.DEFAULT_MAELSTROM_POSITION.x, "broken position reset")
    db.shockShape, db.maelstromForm = "hex", "wave"
    Combat.Prepare(db)
    T.eq(db.shockShape, "round"); T.eq(db.maelstromForm, "dots")
end

function tests.full_color()
    local db = {}
    Combat.Prepare(db)
    T.eq(db.maelstromColor, Combat.DEFAULT_FULL_COLOR)
    db.maelstromColor = "00ff80"
    Combat.Prepare(db)
    T.eq(db.maelstromColor, "00FF80", "kept, in capitals")
    for _, bad in ipairs({ "red", "12345", "GGGGGG", 7, {} }) do
        db.maelstromColor = bad
        Combat.Prepare(db)
        T.eq(db.maelstromColor, Combat.DEFAULT_FULL_COLOR)
    end
    T.eq(Combat.ColorHex(2, -1, 0.5), "FF0080", "clamped")
    for _, c in ipairs(Combat.FULL_COLORS) do T.eq(Combat.ColorHex(Combat.ColorRGB(c.hex)), c.hex) end
end

return tests
