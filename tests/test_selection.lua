-- tests/test_selection.lua
-- Unit tests for tests/support/SelectionModel.lua: rules of the ring gesture.
-- Run with tests/run.lua; ns = the loaded addon namespace, T = assertions.
local ns, T = ...
local tests = {}

-- Example data for tests only. The real catalog comes from the client.
local SAMPLE = {
    earth = {
        { key = "earth_a", status = "ready" },
        { key = "earth_b", status = "ready" },
        { key = "earth_c", status = "locked" },
    },
}
local FAVORITES = {
    { key = "earth_a", status = "ready" },
    { key = nil, status = "empty" },
    { key = "air_a", status = "locked" },
    { key = "fire_a", status = "ready" },
}

local function New(options)
    return ns.Selection.New(function(view, element)
        if view == "quick" then return FAVORITES end
        return SAMPLE[element] or {}
    end, options)
end

function tests.full_two_gesture_flow()
    local s = New()
    T.eq(s:Press("select").kind, "opened")
    T.eq(s:GetView(), "element")
    local r = s:Release("select", "segment", 1)
    T.eq(r.kind, "element"); T.eq(r.element, "earth")
    T.eq(s:GetView(), "totem", "first release only chooses the element")
    T.eq(#s:GetSlots(), 3)
    s:Press("select")
    r = s:Release("select", "segment", 2)
    T.eq(r.kind, "cast"); T.eq(r.key, "earth_b")
    T.eq(s:GetView(), "closed")
end

function tests.key_repeat_is_not_a_confirmation()
    local s = New()
    s:Press("select")
    T.eq(s:Press("select").kind, "ignored")
    s:Release("select", "segment", 1)
    s:Press("select")
    T.eq(s:Press("select").kind, "ignored")
    T.eq(s:Release("select", "segment", 1).kind, "cast")
    T.eq(s:Release("select", "segment", 1).kind, "ignored", "stray key-up after cast")
end

function tests.release_without_press_on_totem_ring_does_nothing()
    local s = New()
    s:Press("select"); s:Release("select", "segment", 1)
    T.eq(s:Release("select", "segment", 1).kind, "ignored")
    T.eq(s:GetView(), "totem")
end

function tests.center_or_outside_cancels_every_ring()
    for _, zone in ipairs({ "center", "outside" }) do
        local s = New()
        s:Press("select")
        T.eq(s:Release("select", zone).kind, "canceled")
        T.eq(s:GetView(), "closed")

        s:Press("select"); s:Release("select", "segment", 1)
        s:Press("select")
        T.eq(s:Release("select", zone).kind, "canceled")
        T.eq(s:GetView(), "closed")

        s:Press("quick")
        T.eq(s:Release("quick", zone).kind, "canceled")
        T.eq(s:GetView(), "closed")
    end
end

function tests.locked_totem_blocks_and_marks()
    local s = New()
    s:Press("select"); s:Release("select", "segment", 1)
    s:Press("select")
    local r = s:Release("select", "segment", 3)
    T.eq(r.kind, "blocked"); T.eq(r.status, "locked")
    T.eq(s:GetView(), "totem", "ring stays open")
    T.eq(s:GetMarked().index, 3)
    s:Press("select")
    T.eq(s:GetMarked(), nil, "mark cleared on retry")
    T.eq(s:Release("select", "segment", 1).kind, "cast")
end

function tests.quick_access_casts_and_blocks()
    local s = New()
    s:Press("quick")
    T.eq(s:GetView(), "quick")
    T.eq(s:Release("quick", "segment", 4).key, "fire_a")

    s:Press("quick")
    T.eq(s:Release("quick", "segment", 2).status, "empty")
    s:Press("quick")
    T.eq(s:Release("quick", "segment", 3).status, "locked")
    s:Press("quick")
    T.eq(s:Release("quick", "segment", 1).kind, "cast")
end

function tests.bindings_do_not_cross()
    local s = New()
    s:Press("select")
    T.eq(s:Press("quick").kind, "ignored")
    T.eq(s:Release("quick", "segment", 1).kind, "ignored")
    T.eq(s:GetView(), "element")
    s:Release("select", "segment", 1)
    T.eq(s:Press("quick").kind, "ignored", "quick does not take over the totem ring")
end

function tests.empty_element_ring_cancels_safely()
    local s = New()
    s:Press("select"); s:Release("select", "segment", 2) -- water: no sample totems
    s:Press("select")
    T.eq(s:Release("select", "segment", 1).kind, "canceled")
end

function tests.hover_tracks_segment()
    local s = New()
    T.eq(s:Hover("segment", 1).kind, "ignored")
    s:Press("select")
    s:Hover("segment", 3); T.eq(s:GetHovered(), 3)
    s:Hover("center");     T.eq(s:GetHovered(), nil)
end

function tests.always_show_rests_on_element_ring()
    local s = New({ persistent = true })
    T.eq(s:GetView(), "element", "visible without input")
    s:Press("select"); s:Release("select", "segment", 1)
    T.eq(s:GetView(), "totem")
    s:Press("select")
    T.eq(s:Release("select", "segment", 2).kind, "cast")
    T.eq(s:GetView(), "element", "after placing a totem: back to the elements")
    s:Press("select"); s:Release("select", "segment", 1)
    s:Press("select")
    T.eq(s:Release("select", "center").kind, "canceled")
    T.eq(s:GetView(), "element", "cancel returns to the elements, ring stays")
    T.eq(s:Cancel().kind, "ignored")
end

return tests
