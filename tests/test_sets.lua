-- tests/test_sets.lua
-- Unit tests for Core/Sets.lua: set editing, Call of the Elements marks, macros, situations, icons.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local Sets = ns.Sets
local C = ns.Catalog
local tests = {}

local NAMES = { [8071] = "Stoneskin Totem", [2484] = "Earthbind Totem", [8143] = "Tremor Totem",
    [3599] = "Searing Totem", [5394] = "Healing Stream Totem", [8512] = "Windfury Totem" }
local function Build()
    local learned = {
        ["Stoneskin Totem"] = { icon = 1, spellID = 8155, ranks = {
            { rank = "Rank 1", spellID = 8071 }, { rank = "Rank 2", spellID = 8154 }, { rank = "Rank 3", spellID = 8155 } } },
        ["Tremor Totem"] = { icon = 4, spellID = 8143, ranks = { { rank = "", spellID = 8143 } } },
        ["Searing Totem"] = { icon = 2, spellID = 3599, ranks = { { rank = "Rank 1", spellID = 3599 } } },
        ["Windfury Totem"] = { icon = 3, spellID = 8512, ranks = { { rank = "Rank 1", spellID = 8512 } } },
    }
    return (C.Build(function(id) return NAMES[id] end, function(id) return id end, learned))
end

function tests.legacy_sets_become_lists()
    local list = Sets.Normalize({
        { name = "Dungeon", behavior = "sequence",
          totems = { fire = { key = "searing" }, earth = { key = "stoneskin", rank = "Rank 2" }, water = { key = "earthbind" } } },
    }, C)
    local set = list[1]
    T.eq(#set.list, 2, "wrong-element entry dropped")
    T.eq(set.list[1].key, "stoneskin", "element order: earth first")
    T.eq(set.list[1].rank, "Rank 2")
    T.eq(set.list[2].key, "searing")
    T.ok(set.list[1].call and set.list[2].call, "old sets: all marked for Call of the Elements")
end

function tests.normalize_repairs_lists()
    local raw = { { name = "", behavior = "weird", list = { { key = "stoneskin" }, "x", { key = "gone" } } }, "broken" }
    for i = 1, 10 do raw[1].list[#raw[1].list + 1] = { key = "tremor" } end
    local list = Sets.Normalize(raw, C)
    T.eq(#list, 1)
    T.eq(list[1].name, "Set 1"); T.eq(list[1].behavior, "ring")
    T.eq(#list[1].list, Sets.MAX_TOTEMS, "at most 8 totems")
    T.eq(list[1].list[1].key, "stoneskin")
end

function tests.add_and_remove_sets_respect_the_limit()
    local list = {}
    for i = 1, Sets.MAX do T.eq(Sets.Add(list), i) end
    T.eq(Sets.Add(list), nil, "full")
    Sets.Remove(list, 1)
    T.eq(#list, Sets.MAX - 1)
    T.eq(list[1].name, "Set 2")
end

function tests.totems_add_move_remove()
    local set = Sets.New("S")
    T.eq(Sets.AddTotem(set, "stoneskin", nil, C), 1)
    T.eq(Sets.AddTotem(set, "tremor", nil, C), 2)
    T.eq(Sets.AddTotem(set, "searing", nil, C), 3)
    T.ok(set.list[1].call, "first earth totem marked")
    T.ok(not set.list[2].call, "second earth totem not marked")
    T.ok(set.list[3].call, "first fire totem marked")
    T.ok(Sets.MoveTotem(set, 2, -1))
    T.eq(set.list[1].key, "tremor")
    T.ok(not Sets.MoveTotem(set, 1, -1), "already first")
    Sets.RemoveTotem(set, 2, C) -- stoneskin (the marked earth totem)
    T.eq(#set.list, 2)
    T.ok(set.list[1].call, "tremor takes over the earth mark")
    for i = 1, 10 do Sets.AddTotem(set, "earthbind", nil, C) end
    T.eq(#set.list, Sets.MAX_TOTEMS)
end

function tests.call_marks_are_one_per_element()
    local set = Sets.New("S")
    Sets.AddTotem(set, "stoneskin", nil, C)
    Sets.AddTotem(set, "tremor", nil, C)
    Sets.SetCallMark(set.list, 2, true, C)
    T.ok(not set.list[1].call and set.list[2].call, "radio: the other earth totem is unmarked")
    Sets.SetCallMark(set.list, 2, false, C)
    T.ok(not set.list[2].call)
end

function tests.resolve_list_with_status_and_rank()
    local set = { list = { { key = "stoneskin", rank = "Rank 2" }, { key = "healing_stream" }, { key = "searing" }, { key = "tremor" } } }
    local slots = Sets.Resolve(set, Build())
    T.eq(#slots, 4)
    T.eq(slots[1].element, "earth"); T.eq(slots[1].spell, "Stoneskin Totem(Rank 2)"); T.eq(slots[1].spellID, 8154)
    T.eq(slots[2].status, "locked")
    T.eq(slots[3].element, "fire"); T.eq(slots[3].status, "ready")
    T.eq(slots[4].element, "earth", "two earth totems in one set")
end

function tests.unlearned_fixed_rank_falls_back_to_highest()
    local slots = Sets.Resolve({ list = { { key = "stoneskin", rank = "Rank 9" } } }, Build())
    T.eq(slots[1].spell, "Stoneskin Totem")
end

function tests.sequence_macro_in_list_order()
    local set = { list = { { key = "tremor" }, { key = "healing_stream" }, { key = "windfury" }, { key = "stoneskin" } } }
    T.eq(Sets.SequenceMacro(Sets.Resolve(set, Build())),
        "/castsequence reset=10/combat Tremor Totem, Windfury Totem, Stoneskin Totem")
    T.eq(Sets.SequenceMacro({}), nil)
    local slots = Sets.Resolve({ list = { { key = "tremor" } } }, Build())
    T.eq(Sets.SequenceMacro(slots, 25), "/castsequence reset=25/combat Tremor Totem", "configurable pause")
    T.eq(Sets.SequenceMacro(slots, 0), "/castsequence reset=combat Tremor Totem", "0: only combat start/end")
    T.eq(Sets.ClampReset(99), Sets.SEQUENCE_RESET_MAX)
    T.eq(Sets.ClampReset(-3), 0)
end

function tests.multicast_actions_match_forever()
    T.eq(Sets.MultiCastAction("earth"), 134)
    T.eq(Sets.MultiCastAction("fire"), 133)
    T.eq(Sets.MultiCastAction("water"), 135)
    T.eq(Sets.MultiCastAction("air"), 136)
    T.eq(Sets.MultiCastAction("earth", 2), 138, "page 2 (MultiCastActionButton5)")
end

function tests.call_macro_uses_the_marked_totem_per_element()
    local set = Sets.New("S")
    Sets.AddTotem(set, "stoneskin", "Rank 2", C)
    Sets.AddTotem(set, "tremor", nil, C)
    Sets.AddTotem(set, "searing", nil, C)
    Sets.SetCallMark(set.list, 2, true, C) -- tremor instead of stoneskin
    local slots = Sets.Resolve(set, Build())
    local call = Sets.CallSlots(slots)
    T.eq(call.earth.key, "tremor"); T.eq(call.fire.key, "searing"); T.eq(call.water, nil)
    -- slot buttons are per element (Elements.list order: earth 1, water 2, air 3, fire 4)
    T.eq(Sets.CallMacro(3, slots, "Call of the Elements"), "/click TotemrufSet3Slot1\n/click TotemrufSet3Slot4\n/cast Call of the Elements")
    T.eq(Sets.CallMacro(3, slots, nil), nil, "spell not learned")
    T.eq(Sets.CallMacro(3, {}, "Call of the Elements"), nil)
end

function tests.call_behavior_survives_normalize()
    local list = Sets.Normalize({ { name = "X", behavior = "call" } }, C)
    T.eq(list[1].behavior, "call")
end

function tests.situations_and_active_set()
    T.eq(Sets.SituationFor("none"), "world")
    T.eq(Sets.SituationFor("party"), "dungeon")
    T.eq(Sets.SituationFor("raid"), "raid")
    T.eq(Sets.SituationFor("pvp"), "pvp")
    T.eq(Sets.SituationFor("arena"), "pvp")
    T.eq(Sets.SituationFor(nil), "world")
    local list = Sets.Normalize({
        { name = "Solo", auto = { world = true } },
        { name = "Dungeon", auto = { dungeon = true, raid = true, bogus = true } },
        { name = "PvP", auto = { pvp = 1 } },
    }, C)
    T.eq(list[2].auto.bogus, nil, "unknown situations dropped")
    T.eq(Sets.ForSituation(list, "world"), 1)
    T.eq(Sets.ForSituation(list, "raid"), 2)
    T.eq(Sets.ForSituation(list, "pvp"), 3)
    T.eq(Sets.ForSituation({ Sets.New("x") }, "world"), nil)
    T.eq(Sets.ValidActive(list, 3), 3)
    T.eq(Sets.ValidActive(list, 4), nil, "removed set")
end

function tests.each_situation_belongs_to_one_set()
    local list = { Sets.New("A"), Sets.New("B"), Sets.New("C") }
    T.eq(Sets.SetAuto(list, 1, "dungeon", true), nil)
    T.eq(Sets.SetAuto(list, 2, "dungeon", true), 1, "dungeon moves from A to B")
    T.eq(list[1].auto.dungeon, nil); T.eq(list[2].auto.dungeon, true)
    T.eq(Sets.ForSituation(list, "dungeon"), 2)
    Sets.SetAuto(list, 2, "dungeon", false)
    T.eq(Sets.ForSituation(list, "dungeon"), nil)
    -- older saves with duplicates keep the first owner
    local fixed = Sets.Normalize({ { name = "A", auto = { pvp = true } }, { name = "B", auto = { pvp = true } } }, C)
    T.eq(fixed[1].auto.pvp, true); T.eq(fixed[2].auto.pvp, nil)
end

function tests.cycle_through_sets()
    local list = { Sets.New("A"), Sets.New("B"), Sets.New("C") }
    T.eq(Sets.Cycle(list, 0, 1), 1, "none -> first")
    T.eq(Sets.Cycle(list, 1, 1), 2)
    T.eq(Sets.Cycle(list, 3, 1), 1, "wraps")
    T.eq(Sets.Cycle(list, 1, -1), 3, "previous wraps")
    T.eq(Sets.Cycle(list, 0, -1), 3, "none -> last")
    T.eq(Sets.Cycle({}, 0, 1), 0)
end

function tests.own_set_icon()
    local list = Sets.Normalize({ { name = "A", icon = 136052, list = { { key = "searing" } } },
        { name = "B", icon = "Interface\\Icons\\Spell_Fire_Fire", list = {} },
        { name = "C", icon = "|cffff0000evil", list = {} }, { name = "D", icon = 1.5, list = {} } }, ns.Catalog)
    T.eq(list[1].icon, 136052)
    T.eq(list[2].icon, "Interface\\Icons\\Spell_Fire_Fire")
    T.eq(list[3].icon, nil, "escape codes dropped")
    T.eq(list[4].icon, nil, "no fractions")
    T.eq(Sets.Icon(list[1], { { status = "ready", icon = 5 } }), 136052, "own icon wins")
    T.eq(Sets.Icon(list[3], { { status = "empty" }, { status = "ready", icon = 5 } }), 5, "else first totem")
    T.eq(Sets.Icon(list[3], {}), nil)
end

return tests
