-- Runs the restricted snippet in plain Lua against fake frame handles.
local ns, T = ...
local S = ns.SecureSnippets
local tests = {}

local LAYOUT = ns.Geometry.NewLayout(4, 40, 120)
local SIZE = 256

local function Handle(attrs)
    local h = { attrs = attrs or {}, shown = false, mouse = nil, refs = {} }
    function h:GetAttribute(k) return self.attrs[k] end
    function h:SetAttribute(k, v) self.attrs[k] = v end
    function h:Show() self.shown = true end
    function h:Hide() self.shown = false end
    function h:SetWidth(w) self.width = w end
    function h:SetHeight(v) self.height = v end
    function h:IsShown() return self.shown end
    function h:GetFrameRef(name) return self.refs[name] end
    h.bindings = {}
    function h:SetBindingClick(_, key, target, mouseButton) self.bindings[key] = mouseButton end
    function h:ClearBindings() self.bindings = {} end
    function h:GetMousePosition()
        if not self.mouse then return nil end
        return self.mouse[1] / SIZE + 0.5, self.mouse[2] / SIZE + 0.5
    end
    return h
end

local pre = assert((loadstring or load)("local self, button, down = ...\n" .. S.SELECT_PRE))
local post = assert((loadstring or load)("local self, button, down = ...\n" .. S.SELECT_POST))

local function Setup(totems, fanOuter, sats, sets)
    local ring = Handle(S.BuildAttributes(LAYOUT, SIZE, totems, fanOuter, sats, sats and 17, sets))
    local button = Handle()
    button.refs.ring = ring
    return ring, button
end

-- Simulates one click; returns whether the action would run.
local function Click(ring, button, down, x, y, mouseButton)
    ring.mouse = x and { x, y } or nil
    local r1, r2 = pre(button, mouseButton or "LeftButton", down)
    local allowed = (r1 ~= false)
    local castType, castSpell = button:GetAttribute("type"), button:GetAttribute("spell")
    if r2 ~= nil then post(button, "LeftButton", down) end
    return allowed, castType, castSpell
end

local TOTEMS = {
    earth = {
        { spell = "Earth A", status = "ready" },
        { spell = "Earth B", status = "ready" },
        { spell = "Earth C", status = "locked" },
    },
}

function tests.full_flow_casts_once_and_clears()
    local ring, button = Setup(TOTEMS)
    T.eq(Click(ring, button, true, 0, 80), false)
    T.ok(ring.shown); T.eq(ring:GetAttribute("view"), "element")
    T.eq(Click(ring, button, false, 0, 80), false, "first release only picks the element")
    T.eq(ring:GetAttribute("view"), "totem"); T.eq(ring:GetAttribute("element"), "earth")

    -- 3 totems: segment 2 is centered at 120 deg (lower right)
    local a = math.rad(120)
    Click(ring, button, true)
    local allowed, castType, castSpell = Click(ring, button, false, math.sin(a) * 80, math.cos(a) * 80)
    T.eq(allowed, true); T.eq(castType, "spell"); T.eq(castSpell, "Earth B")
    T.eq(button:GetAttribute("type"), nil, "post clears the action")
    T.eq(ring.shown, false); T.eq(ring:GetAttribute("view"), "closed")
end

function tests.repeat_down_and_stray_up_never_cast()
    local ring, button = Setup(TOTEMS)
    Click(ring, button, true, 0, 80)
    T.eq(Click(ring, button, true, 0, 80), false, "auto-repeat")
    Click(ring, button, false, 0, 80)
    T.eq(Click(ring, button, false, 0, 80), false, "up without down")
    T.eq(ring:GetAttribute("view"), "totem")
end

function tests.center_and_outside_cancel()
    for _, pos in ipairs({ { 0, 0 }, { 0, 125 }, false }) do
        local ring, button = Setup(TOTEMS)
        Click(ring, button, true)
        local x, y = nil, nil
        if pos then x, y = pos[1], pos[2] end
        T.eq(Click(ring, button, false, x, y), false)
        T.eq(ring:GetAttribute("view"), "closed"); T.eq(ring.shown, false)
    end
end

function tests.locked_and_empty_rings_never_cast()
    local ring, button = Setup(TOTEMS)
    Click(ring, button, true); Click(ring, button, false, 0, 80)
    local a = math.rad(240)
    Click(ring, button, true)
    T.eq(Click(ring, button, false, math.sin(a) * 80, math.cos(a) * 80), false)
    T.eq(ring:GetAttribute("marked"), 3); T.eq(ring:GetAttribute("view"), "totem")

    ring, button = Setup(TOTEMS)
    Click(ring, button, true); Click(ring, button, false, 80, 0) -- water: no totems
    Click(ring, button, true)
    T.eq(Click(ring, button, false, 0, 80), false)
    T.eq(ring:GetAttribute("view"), "closed")
end

function tests.snippet_matches_geometry_hit_test()
    for _, count in ipairs({ 1, 2, 3, 4, 5, 7, 12 }) do
        local list = {}
        for i = 1, count do list[i] = { spell = "S" .. i, status = "ready" } end
        local layout = ns.Geometry.NewLayout(count, 40, 120)
        for angle = 0.5, 359.5, 3 do
            for _, r in ipairs({ 41, 80, 119 }) do
                local ring, button = Setup({ earth = list })
                Click(ring, button, true); Click(ring, button, false, 0, 80)
                local a = math.rad(angle)
                local x, y = math.sin(a) * r, math.cos(a) * r
                local _, expected = ns.Geometry.HitTest(layout, x, y)
                Click(ring, button, true)
                local _, _, spell = Click(ring, button, false, x, y)
                T.eq(spell, "S" .. expected, ("count %d angle %.1f r %d"):format(count, angle, r))
            end
        end
    end
end

function tests.selection_and_snippet_agree()
    -- Same gesture sequence through the pure state machine and the snippet.
    local slots = { { key = "Earth A", status = "ready" }, { key = "Earth B", status = "ready" }, { key = "Earth C", status = "locked" } }
    local sel = ns.Selection.New(function(view, element) return element == "earth" and slots or {} end)
    local ring, button = Setup(TOTEMS)
    local steps = { { 1, "segment" }, { 3, "segment" }, { 2, "segment" } }
    local positions = { [1] = { 0, 80 }, [2] = { math.sin(math.rad(120)) * 80, math.cos(math.rad(120)) * 80 }, [3] = { math.sin(math.rad(240)) * 80, math.cos(math.rad(240)) * 80 } }
    for _, step in ipairs(steps) do
        local index = step[1]
        sel:Press("select"); Click(ring, button, true)
        local r = sel:Release("select", "segment", index)
        local p = positions[index]
        local allowed, _, spell = Click(ring, button, false, p[1], p[2])
        if r.kind == "cast" then
            T.eq(spell, r.key)
        else
            T.eq(allowed, false)
        end
        T.eq(ring:GetAttribute("view"), sel:GetView())
    end
end

function tests.left_click_selects_and_right_click_cancels()
    local ring, button = Setup(TOTEMS)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    T.eq(ring.bindings.BUTTON1, nil, "the game's mouse buttons are never rebound")
    T.eq(ring.bindings.BUTTON2, nil)
    local a = math.rad(120)
    Click(ring, button, true, math.sin(a) * 80, math.cos(a) * 80)
    local allowed, _, spell = Click(ring, button, false, math.sin(a) * 80, math.cos(a) * 80)
    T.eq(allowed, true); T.eq(spell, "Earth B")
    T.eq(ring.bindings.BUTTON1, nil, "bindings released after cast")

    ring, button = Setup(TOTEMS)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    T.eq(Click(ring, button, true, 0, 0, "RightButton"), false)
    T.eq(ring:GetAttribute("view"), "totem", "right down alone does nothing")
    T.eq(Click(ring, button, false, 0, 0, "RightButton"), false)
    T.eq(ring:GetAttribute("view"), "closed"); T.eq(ring.bindings.BUTTON1, nil)

    ring, button = Setup(TOTEMS)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    Click(ring, button, true, 0, 0); Click(ring, button, false, 0, 0)
    T.eq(ring.bindings.BUTTON1, nil, "bindings released after cancel")
end

function tests.always_show_returns_to_elements()
    local ring, button = Setup(TOTEMS)
    ring:SetAttribute("persistent", true)
    ring:SetAttribute("view", "element"); ring:Show()
    -- mouse click on Earth, then on "Earth B"
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    T.eq(ring:GetAttribute("view"), "totem")
    local a = math.rad(120)
    Click(ring, button, true, math.sin(a) * 80, math.cos(a) * 80)
    local allowed, _, spell = Click(ring, button, false, math.sin(a) * 80, math.cos(a) * 80)
    T.eq(allowed, true); T.eq(spell, "Earth B")
    T.eq(ring:GetAttribute("view"), "element"); T.ok(ring.shown, "ring stays visible")
    T.eq(ring.bindings.BUTTON1, nil)
    -- cancel and right click also return to the elements
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    Click(ring, button, true, 0, 0); Click(ring, button, false, 0, 0)
    T.eq(ring:GetAttribute("view"), "element"); T.ok(ring.shown)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    Click(ring, button, false, 0, 0, "RightButton")
    T.eq(ring:GetAttribute("view"), "element"); T.ok(ring.shown)
end

local RANKED = {
    earth = {
        { spell = "Stoneskin Totem", status = "ready", ranks = { { spell = "Stoneskin Totem(Rank 2)" }, { spell = "Stoneskin Totem(Rank 1)" } } },
        { spell = "Earthbind Totem", status = "ready", ranks = {} },
        { spell = "Stoneclaw Totem", status = "ready", ranks = { { spell = "Stoneclaw Totem(Rank 1)" } } },
        { spell = "Strength of Earth Totem", status = "ready" },
        { spell = "Tremor Totem", status = "locked", ranks = { { spell = "x" } } },
    },
}
local FAN = 160

local function OpenEarth(ring, button)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
end

function tests.fan_casts_the_chosen_rank()
    local ring, button = Setup(RANKED, FAN)
    OpenEarth(ring, button)
    local layout = ns.Geometry.NewLayout(5, 40, 120)
    local angles = ns.Geometry.FanAngles(layout, 1, 2)
    for k, expected in ipairs({ "Stoneskin Totem(Rank 2)", "Stoneskin Totem(Rank 1)" }) do
        local a = math.rad(angles[k])
        Click(ring, button, true)
        local allowed, _, spell = Click(ring, button, false, math.sin(a) * 140, math.cos(a) * 140)
        T.eq(allowed, true); T.eq(spell, expected)
        OpenEarth(ring, button)
    end
    -- inside the ring: highest rank by plain name
    Click(ring, button, true)
    local _, _, spell = Click(ring, button, false, 0, 80)
    T.eq(spell, "Stoneskin Totem")
end

function tests.fan_band_without_ranks_cancels()
    local ring, button = Setup(RANKED, FAN)
    OpenEarth(ring, button)
    local a = math.rad(72) -- Earthbind: single rank
    Click(ring, button, true)
    T.eq(Click(ring, button, false, math.sin(a) * 140, math.cos(a) * 140), false)
    T.eq(ring:GetAttribute("view"), "closed")
    -- locked totems never get a fan
    ring, button = Setup(RANKED, FAN)
    T.eq(ring:GetAttribute("totem-earth-ranks-5"), 0)
    -- option off: no fan at all
    ring, button = Setup(RANKED, nil)
    OpenEarth(ring, button)
    Click(ring, button, true)
    T.eq(Click(ring, button, false, 0, 140), false)
end

function tests.fan_snippet_matches_geometry()
    local layout = ns.Geometry.NewLayout(5, 40, 120)
    local pips = function(i) return ({ 2, 0, 1, 0, 0 })[i] end
    for angle = 0.5, 359.5, 2 do
        for _, r in ipairs({ 125, 140, 158 }) do
            local a = math.rad(angle)
            local x, y = math.sin(a) * r, math.cos(a) * r
            local zone, index, pip = ns.Geometry.HitTestWithFan(layout, x, y, FAN, pips)
            local ring, button = Setup(RANKED, FAN)
            OpenEarth(ring, button)
            Click(ring, button, true)
            local allowed, _, spell = Click(ring, button, false, x, y)
            if zone == "fan" then
                T.eq(spell, RANKED.earth[index].ranks[pip].spell, ("angle %.1f r %d"):format(angle, r))
            else
                T.eq(allowed, false, ("angle %.1f r %d (zone %s)"):format(angle, r, zone))
            end
        end
    end
end

local function Sats()
    local list = {}
    for i, spec in ipairs({ { 225, "Totemic Call" }, { 135, "Totemic Recall" } }) do
        local x, y = ns.Geometry.SatellitePosition(spec[1], 150)
        list[i] = { x = x, y = y, spell = spec[2] }
    end
    return list
end

function tests.satellite_casts_from_element_ring()
    local ring, button = Setup(TOTEMS, nil, Sats())
    local x, y = ns.Geometry.SatellitePosition(225, 150)
    Click(ring, button, true, x, y)
    local allowed, _, spell = Click(ring, button, false, x, y)
    T.eq(allowed, true); T.eq(spell, "Totemic Call")
    T.eq(ring:GetAttribute("view"), "closed")
    -- persistent: back to the element choice
    ring, button = Setup(TOTEMS, nil, Sats())
    ring:SetAttribute("persistent", true); ring:SetAttribute("view", "element")
    x, y = ns.Geometry.SatellitePosition(135, 150)
    Click(ring, button, true, x, y)
    local _, _, spell2 = Click(ring, button, false, x, y)
    T.eq(spell2, "Totemic Recall"); T.eq(ring:GetAttribute("view"), "element")
end

function tests.satellite_snippet_matches_geometry()
    local sats = Sats()
    for gx = -180, 180, 7 do
        for gy = -180, 180, 7 do
            if gx * gx + gy * gy > 121 * 121 then
                local expected = ns.Geometry.HitSatellite(gx, gy, sats, 17)
                local ring, button = Setup(TOTEMS, nil, sats)
                Click(ring, button, true)
                local allowed, _, spell = Click(ring, button, false, gx, gy)
                if expected then
                    T.eq(spell, sats[expected].spell, ("at %d/%d"):format(gx, gy))
                else
                    T.eq(allowed, false, ("at %d/%d"):format(gx, gy))
                end
            end
        end
    end
end

-- Sets: two sets, slots in element order (earth, water, air, fire).
local SETS = {
    { slots = { { spell = "Stoneskin Totem", status = "ready" }, { spell = "Healing Stream Totem", status = "locked" },
                { status = "empty" }, { spell = "Searing Totem", status = "ready" } } },
    { slots = { { spell = "Earthbind Totem", status = "ready" }, { status = "empty" },
                { spell = "Grounding Totem", status = "ready" }, { status = "empty" } } },
}

local function SetsRing()
    local ring, button = Setup(TOTEMS, nil, nil, SETS)
    ring:SetAttribute("start-view", "setchoice")
    return ring, button
end

function tests.sets_mode_choose_set_then_totem()
    local ring, button = SetsRing()
    Click(ring, button, true)
    T.eq(ring:GetAttribute("view"), "setchoice", "binding opens the set choice")
    -- 2 sets: set 1 up, set 2 down
    Click(ring, button, false, 0, -80)
    T.eq(ring:GetAttribute("view"), "set"); T.eq(ring:GetAttribute("set"), 2)
    T.eq(ring.bindings.BUTTON1, nil, "no global mouse binding in the set ring")
    Click(ring, button, true)
    local allowed, _, spell = Click(ring, button, false, 0, -80) -- air direction
    T.eq(allowed, true); T.eq(spell, "Grounding Totem")
    T.eq(ring:GetAttribute("view"), "closed")
end

function tests.set_ring_blocks_empty_and_locked()
    local ring, button = SetsRing()
    Click(ring, button, true); Click(ring, button, false, 0, 80) -- set 1
    Click(ring, button, true)
    T.eq(Click(ring, button, false, 80, 0), false, "water: locked")
    T.eq(ring:GetAttribute("marked"), 2)
    Click(ring, button, true)
    T.eq(Click(ring, button, false, 0, -80), false, "air: empty")
    Click(ring, button, true)
    local _, _, spell = Click(ring, button, false, -80, 0)
    T.eq(spell, "Searing Totem")
end

function tests.set_key_opens_its_set_directly()
    local ring, button = SetsRing()
    local setKey = Handle()
    setKey.refs.ring = ring
    setKey:SetAttribute("open-set", 1)
    Click(ring, setKey, true)
    T.eq(ring:GetAttribute("view"), "set"); T.eq(ring:GetAttribute("set"), 1)
    local _, castType, spell = Click(ring, setKey, false, 0, 80)
    T.eq(castType, "spell"); T.eq(spell, "Stoneskin Totem")
    -- works in classic mode too (start view element)
    ring, button = Setup(TOTEMS, nil, nil, SETS)
    setKey.refs.ring = ring
    Click(ring, setKey, true)
    T.eq(ring:GetAttribute("view"), "set")
end

function tests.tapping_a_set_key_keeps_its_ring_open()
    local ring = SetsRing()
    local setKey = Handle()
    setKey.refs.ring = ring
    setKey:SetAttribute("open-set", 2)
    Click(ring, setKey, true, 0, 0); Click(ring, setKey, false, 0, 0) -- quick tap, pointer in the center
    T.eq(ring:GetAttribute("view"), "set", "tap: set ring stays open")
    T.eq(ring:GetAttribute("set"), 2)
    -- now a click on a totem (via the ring's click area) places it
    Click(ring, setKey, true, 0, -80)
    local allowed, _, spell = Click(ring, setKey, false, 0, -80)
    T.eq(allowed, true); T.eq(spell, "Grounding Totem")
    T.eq(ring:GetAttribute("view"), "closed")
    -- a second tap on the same, already open ring closes it
    Click(ring, setKey, true, 0, 0); Click(ring, setKey, false, 0, 0)
    T.eq(ring:GetAttribute("view"), "set")
    Click(ring, setKey, true, 0, 0); Click(ring, setKey, false, 0, 0)
    T.eq(ring:GetAttribute("view"), "closed", "second tap closes")
end

function tests.sequence_set_key_is_left_alone()
    local ring = SetsRing()
    local setKey = Handle()
    setKey.refs.ring = ring
    setKey:SetAttribute("sequence", true)
    setKey:SetAttribute("type", "macro")
    local r1, r2 = pre(setKey, "LeftButton", false)
    T.eq(r1, nil); T.eq(r2, nil, "no post handler: the macro attributes stay")
    T.eq(ring:GetAttribute("view"), nil, "ring untouched")
    T.eq(setKey:GetAttribute("type"), "macro")
end

function tests.always_show_rests_on_the_set_choice()
    local ring, button = SetsRing()
    ring:SetAttribute("persistent", true)
    ring:SetAttribute("view", "setchoice")
    Click(ring, button, true); Click(ring, button, false, 0, 80)
    Click(ring, button, true)
    Click(ring, button, false, 0, 80)
    T.eq(ring:GetAttribute("view"), "setchoice", "after a cast back to the set choice")
    Click(ring, button, true); Click(ring, button, false, 0, 80)
    Click(ring, button, false, 0, 0, "RightButton")
    T.eq(ring:GetAttribute("view"), "setchoice")
end

function tests.bar_mode_set_key_opens_its_row()
    local ring, button = Setup(TOTEMS)
    ring:SetAttribute("mode", "bar")
    local bar = Handle()
    local rows = {}
    for i = 1, 6 do rows[i] = Handle(); bar.refs["row" .. i] = rows[i] end
    rows[1]:Show()
    local setKey = Handle()
    setKey.refs.ring, setKey.refs.bar = ring, bar
    setKey:SetAttribute("open-set", 2)
    Click(ring, setKey, true)
    T.ok(bar.shown); T.ok(rows[2].shown); T.eq(rows[1].shown, false)
    T.eq(bar:GetAttribute("open"), "set2")
end

function tests.bar_mode_set_key_unfolds_a_collapsed_bar()
    local ring = Setup(TOTEMS)
    ring:SetAttribute("mode", "bar")
    local bar, content = Handle(), Handle()
    bar.refs.content = content
    bar:SetAttribute("full-width", 400)
    bar:SetAttribute("full-height", 60)
    for i = 1, 6 do bar.refs["row" .. i] = Handle() end
    bar:Show(); content:Hide() -- collapsed to the handle
    local setKey = Handle()
    setKey.refs.ring, setKey.refs.bar = ring, bar
    setKey:SetAttribute("open-set", 1)
    Click(ring, setKey, true)
    T.ok(content.shown, "content unfolded")
    T.eq(bar.width, 400); T.eq(bar.height, 60)
end

function tests.stay_in_ring_after_cast_and_right_click_goes_back()
    local ring, button = Setup(TOTEMS)
    ring:SetAttribute("stay", true)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80) -- earth ring
    local a = math.rad(120)
    Click(ring, button, true, math.sin(a) * 80, math.cos(a) * 80)
    local _, _, spell = Click(ring, button, false, math.sin(a) * 80, math.cos(a) * 80)
    T.eq(spell, "Earth B")
    T.eq(ring:GetAttribute("view"), "totem", "stays in the totem ring")
    T.eq(ring:GetAttribute("element"), "earth")
    T.eq(ring.bindings.BUTTON2, nil, "right click stays the game's own")
    -- cast again without reopening
    Click(ring, button, true, 0, 80)
    local _, _, again = Click(ring, button, false, 0, 80)
    T.eq(again, "Earth A")
    -- right click: one level back
    Click(ring, button, false, 0, 0, "RightButton")
    T.eq(ring:GetAttribute("view"), "element", "back to the element choice")
    T.ok(ring.shown)
    -- right click in the first ring: close
    Click(ring, button, false, 0, 0, "RightButton")
    T.eq(ring:GetAttribute("view"), "closed")
end

function tests.stay_in_set_ring_goes_back_to_set_choice()
    local ring, button = Setup(TOTEMS, nil, nil, SETS)
    ring:SetAttribute("start-view", "setchoice")
    ring:SetAttribute("stay", true)
    Click(ring, button, true); Click(ring, button, false, 0, 80) -- set 1
    Click(ring, button, true)
    local _, _, spell = Click(ring, button, false, 0, 80)
    T.eq(spell, "Stoneskin Totem"); T.eq(ring:GetAttribute("view"), "set")
    Click(ring, button, false, 0, 0, "RightButton")
    T.eq(ring:GetAttribute("view"), "setchoice")
end

function tests.satellites_in_every_ring()
    local ring, button = Setup(TOTEMS, nil, Sats())
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80) -- totem ring
    local x, y = ns.Geometry.SatellitePosition(225, 150)
    Click(ring, button, true, x, y)
    local allowed, _, spell = Click(ring, button, false, x, y)
    T.eq(allowed, true); T.eq(spell, "Totemic Call", "satellite cast from the totem ring")
    -- set ring as well
    ring, button = Setup(TOTEMS, nil, Sats(), SETS)
    ring:SetAttribute("start-view", "setchoice")
    Click(ring, button, true); Click(ring, button, false, 0, 80) -- set 1
    x, y = ns.Geometry.SatellitePosition(135, 150)
    Click(ring, button, true, x, y)
    local _, _, spell2 = Click(ring, button, false, x, y)
    T.eq(spell2, "Totemic Recall", "satellite cast from the set ring")
    -- missed satellite: cancel as before
    ring, button = Setup(TOTEMS, nil, Sats())
    Click(ring, button, true)
    T.eq(Click(ring, button, false, 0, 150), false)
    T.eq(ring:GetAttribute("view"), "closed")
end

function tests.rank_fan_and_satellites_do_not_overlap()
    -- with the rank fan the satellites sit further out (Ring: OUTER + 62 = 182)
    local sats = {}
    for i, spec in ipairs({ { 0, "Totemic Call" } }) do
        local x, y = ns.Geometry.SatellitePosition(spec[1], 182)
        sats[i] = { x = x, y = y, spell = spec[2] }
    end
    local ring, button = Setup(RANKED, FAN, sats)
    OpenEarth(ring, button)
    -- rank pip of Stoneskin (top segment) still selects the rank
    local a = math.rad(ns.Geometry.FanAngles(ns.Geometry.NewLayout(5, 40, 120), 1, 2)[1])
    Click(ring, button, true)
    local _, _, spell = Click(ring, button, false, math.sin(a) * 140, math.cos(a) * 140)
    T.eq(spell, "Stoneskin Totem(Rank 2)")
    -- the satellite straight above, beyond the fan, casts its spell
    OpenEarth(ring, button)
    Click(ring, button, true)
    local _, _, sat = Click(ring, button, false, 0, 182)
    T.eq(sat, "Totemic Call")
end

local cycle = assert((loadstring or load)("local self, button, down = ...\n" .. S.CYCLE_SET))

local function CycleSetup(count, active)
    local ring = Handle({ ["set-count"] = count, ["active-set"] = active })
    local activeKey = Handle()
    local key = Handle()
    key.refs.ring, key.refs.active = ring, activeKey
    for i = 1, 6 do
        local b = Handle()
        b:SetAttribute("open-set", i) -- set i: ring behavior
        if i == 2 then
            b:SetAttribute("sequence", true)
            b:SetAttribute("open-set", nil)
            b:SetAttribute("type", "macro")
            b:SetAttribute("macrotext", "/castsequence reset=10/combat A, B")
        end
        key.refs["set" .. i] = b
    end
    return ring, key, activeKey
end

function tests.next_set_key_switches_active_set_in_secure_code()
    local ring, key, activeKey = CycleSetup(3, 1)
    key:SetAttribute("delta", 1)
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 2)
    T.eq(activeKey:GetAttribute("type"), "macro", "active key takes over set 2 (in sequence)")
    T.eq(activeKey:GetAttribute("macrotext"), "/castsequence reset=10/combat A, B")
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 3)
    T.eq(activeKey:GetAttribute("open-set"), 3, "set 3: ring behavior")
    T.eq(activeKey:GetAttribute("type"), nil)
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 1, "wraps")
    key:SetAttribute("delta", -1)
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 3, "previous wraps")
    -- no active set yet: next starts at 1, previous at the last
    ring, key = CycleSetup(4, 0)
    key:SetAttribute("delta", -1)
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 4)
    -- no sets: nothing changes
    ring, key = CycleSetup(0, 0)
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 0)
end

function tests.next_set_key_switches_the_open_set_ring()
    local ring, key = CycleSetup(3, 1)
    key:SetAttribute("delta", 1)
    ring:SetAttribute("view", "set"); ring:SetAttribute("set", 1); ring:SetAttribute("marked", 2)
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("view"), "set"); T.eq(ring:GetAttribute("set"), 2); T.eq(ring:GetAttribute("marked"), nil)
    ring:SetAttribute("view", "setchoice")
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("view"), "set", "from the set choice into the new set"); T.eq(ring:GetAttribute("set"), 3)
    -- a closed ring stays closed
    ring:SetAttribute("view", "closed")
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("view"), "closed")
end

function tests.next_set_key_opens_the_new_row_in_the_bar()
    local ring, key = CycleSetup(3, 1)
    key:SetAttribute("delta", 1)
    ring:SetAttribute("mode", "bar"); ring:SetAttribute("start-view", "setchoice")
    local bar = Handle()
    local rows = {}
    for i = 1, 6 do rows[i] = Handle(); bar.refs["row" .. i] = rows[i] end
    key.refs.bar = bar
    bar:Show(); rows[1]:Show()
    cycle(key, "LeftButton", false)
    T.ok(rows[2].shown and not rows[1].shown, "row of the new set")
    T.eq(bar:GetAttribute("open"), "set2")
    -- classic display: the bar rows are elements, nothing is opened
    ring:SetAttribute("start-view", "element")
    rows[2]:Hide()
    cycle(key, "LeftButton", false)
    T.ok(not rows[3].shown)
end

-- Display "classic": the cycle keys switch the element.
local function ClassicRing()
    local ring = Handle({ ["start-view"] = "element", ["element-n"] = 4,
        ["element-key-1"] = "earth", ["element-key-2"] = "fire", ["element-key-3"] = "water", ["element-key-4"] = "air" })
    local key = Handle({ delta = 1 })
    key.refs.ring = ring
    return ring, key
end

function tests.classic_cycle_opens_the_next_element_in_the_ring()
    local ring, key = ClassicRing()
    cycle(key, "LeftButton", false)
    T.ok(ring.shown); T.eq(ring:GetAttribute("view"), "totem"); T.eq(ring:GetAttribute("element"), "earth")
    cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("element"), "fire")
    key:SetAttribute("delta", -1)
    cycle(key, "LeftButton", false); cycle(key, "LeftButton", false)
    T.eq(ring:GetAttribute("element"), "air", "wraps around backwards")
    T.eq(ring:GetAttribute("active-set"), nil, "no set is touched")
end

function tests.classic_cycle_switches_the_bar_row()
    local ring, key = ClassicRing()
    ring:SetAttribute("mode", "bar")
    local bar = Handle({ ["page-n"] = 4 })
    local rows = {}
    for i = 1, 4 do
        rows[i] = Handle(); bar.refs["row" .. i] = rows[i]
        bar.refs["tile" .. i] = Handle({ group = "e" .. i, prefix = "totem-e" .. i .. "-" })
    end
    key.refs.bar = bar
    cycle(key, "LeftButton", false)
    T.ok(bar.shown, "the bar is shown"); T.ok(rows[1].shown); T.eq(bar:GetAttribute("open"), "e1")
    cycle(key, "LeftButton", false)
    T.ok(rows[2].shown and not rows[1].shown); T.eq(bar:GetAttribute("open-prefix"), "totem-e2-")
    -- one-row bar: the page moves
    bar:SetAttribute("pager", true); bar:SetAttribute("page", 4)
    cycle(key, "LeftButton", false)
    T.eq(bar:GetAttribute("page"), 1, "wraps to the first page")
end

local page = assert((loadstring or load)("local self, button, down = ...\n" .. S.BAR_PAGE))
local fieldPre = assert((loadstring or load)("local self, button, down = ...\n" .. S.FIELD_PRE))

-- One-row bar with n pages: refs row1.., tile1.. on the bar; tiles carry
-- "group" / "prefix" like Bar.lua sets them.
local function PagedBar(n, sets)
    local bar = Handle({ pager = true, ["page-n"] = n, ["page-sets"] = sets or nil, page = 1 })
    local rows, tiles = {}, {}
    for i = 1, n do
        rows[i] = Handle(); bar.refs["row" .. i] = rows[i]
        local key = sets and ("set" .. i) or ("element" .. i)
        tiles[i] = Handle({ group = key, prefix = key .. "-" }); bar.refs["tile" .. i] = tiles[i]
    end
    rows[1]:Show(); tiles[1]:Show()
    bar:SetAttribute("open", tiles[1]:GetAttribute("group"))
    bar:SetAttribute("open-prefix", tiles[1]:GetAttribute("prefix"))
    bar:Show()
    return bar, rows, tiles
end

function tests.bar_page_elements_wrap_both_ways()
    local bar, rows, tiles = PagedBar(4)
    local arrow = Handle({ delta = 1 }); arrow.refs.bar = bar
    page(arrow, "LeftButton", false)
    T.eq(bar:GetAttribute("page"), 2)
    T.ok(rows[2].shown and tiles[2].shown); T.eq(rows[1].shown, false); T.eq(tiles[1].shown, false)
    T.eq(bar:GetAttribute("open"), "element2"); T.eq(bar:GetAttribute("open-prefix"), "element2-")
    -- the page tile: right click goes back, and wraps around
    local tile = Handle({ delta = 1 }); tile.refs.bar = bar
    page(tile, "RightButton", false); page(tile, "RightButton", false)
    T.eq(bar:GetAttribute("page"), 4, "1 - 1 wraps to the last page")
    T.ok(rows[4].shown)
    local down = Handle({ delta = -1 }); down.refs.bar = bar
    page(down, "LeftButton", false)
    T.eq(bar:GetAttribute("page"), 3)
end

function tests.bar_page_sets_switch_the_active_set()
    local ring, key, activeKey = CycleSetup(3, 1)
    ring:SetAttribute("mode", "bar"); ring:SetAttribute("start-view", "setchoice")
    local bar, rows, tiles = PagedBar(3, true)
    key.refs.bar = bar
    key:SetAttribute("delta", 1)
    page(key, "LeftButton", false)
    T.eq(ring:GetAttribute("active-set"), 2, "the page is the active set")
    T.eq(activeKey:GetAttribute("sequence"), true, "active key took set 2's setup")
    T.eq(bar:GetAttribute("page"), 2); T.ok(rows[2].shown and tiles[2].shown)
    T.eq(bar:GetAttribute("open"), "set2")
    -- the keys "next/previous set" page the bar too, even while it is hidden
    bar:Hide()
    key:SetAttribute("delta", -1)
    cycle(key, "LeftButton", false)
    T.eq(bar:GetAttribute("page"), 1); T.ok(rows[1].shown and tiles[1].shown)
end

function tests.bar_page_does_nothing_in_the_tile_layout()
    local bar = Handle({ ["page-n"] = 4, page = 1 })
    local arrow = Handle({ delta = 1 }); arrow.refs.bar = bar
    page(arrow, "LeftButton", false)
    T.eq(bar:GetAttribute("page"), 1)
end

function tests.paged_bar_keeps_its_page_after_placing()
    local ring, button = Setup(TOTEMS)
    ring:SetAttribute("mode", "bar")
    local bar, rows = PagedBar(2)
    button.refs.bar = bar
    local ready = Handle({ spell = "Earth A" }); ready:Show()
    rows[1].refs.cast1 = ready; rows[1]:SetAttribute("cast-n", 1)
    bar:Hide()
    Click(ring, button, true)
    ready.mouse = { 0, 0 }
    T.eq(Click(ring, button, false), true, "gesture release places the totem")
    T.ok(rows[1].shown, "the page stays"); T.eq(bar:GetAttribute("open"), "element1")
    T.eq(bar.shown, false, "close mode without always show: the bar hides")
    -- field key in the paged bar: same
    bar:Show(); bar:SetAttribute("open-prefix", "totem-earth-")
    ring:SetAttribute("totem-earth-n", 1)
    ring:SetAttribute("totem-earth-status-1", "ready"); ring:SetAttribute("totem-earth-spell-1", "Earth A")
    local f = Handle(); f.refs.ring, f.refs.bar = ring, bar; f:SetAttribute("field", 1)
    T.eq(select(1, fieldPre(f, "LeftButton", false)), nil, "field key casts")
    T.ok(rows[1].shown); T.eq(bar:GetAttribute("open-prefix"), "totem-earth-")
end

function tests.set_key_opens_its_page_in_the_paged_bar()
    local ring = Setup(TOTEMS)
    ring:SetAttribute("mode", "bar")
    local bar, rows, tiles = PagedBar(3, true)
    bar:Hide()
    local setKey = Handle({ ["open-set"] = 3 })
    setKey.refs.ring, setKey.refs.bar = ring, bar
    Click(ring, setKey, true)
    T.ok(bar.shown); T.ok(rows[3].shown and tiles[3].shown); T.eq(tiles[1].shown, false)
    T.eq(bar:GetAttribute("page"), 3)
end

local field = assert((loadstring or load)("local self, button, down = ...\n" .. S.FIELD_PRE))

local function FieldKey(ring, k, bar)
    local f = Handle()
    f.refs.ring, f.refs.bar = ring, bar or Handle()
    f:SetAttribute("field", k)
    return f
end

local function Press(f)
    T.eq(field(f, "LeftButton", true), false, "nothing on key down")
    local r1, r2 = field(f, "LeftButton", false)
    local spell = f:GetAttribute("spell")
    if r2 ~= nil then post(f, "LeftButton", false) end
    return r1 ~= false, spell
end

function tests.field_keys_place_totem_k_of_the_open_ring()
    local ring, button = Setup(TOTEMS)
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80) -- earth ring
    local ok, spell = Press(FieldKey(ring, 2))
    T.eq(ok, true); T.eq(spell, "Earth B")
    T.eq(ring:GetAttribute("view"), "closed", "closes like a click")
    -- locked totem: marked, nothing cast
    Click(ring, button, true, 0, 80); Click(ring, button, false, 0, 80)
    ok = Press(FieldKey(ring, 3))
    T.eq(ok, false); T.eq(ring:GetAttribute("marked"), 3)
    -- beyond the ring: ignored
    T.eq((Press(FieldKey(ring, 7))), false)
end

function tests.field_keys_navigate_the_first_ring()
    local ring, button = Setup(TOTEMS)
    Click(ring, button, true); Click(ring, button, false) -- element ring stays? (release outside closes)
    ring:SetAttribute("view", "element"); ring:Show()
    Press(FieldKey(ring, 1))
    T.eq(ring:GetAttribute("view"), "totem"); T.eq(ring:GetAttribute("element"), "earth")
    ring, button = Setup(TOTEMS, nil, nil, SETS)
    ring:SetAttribute("view", "setchoice")
    Press(FieldKey(ring, 2))
    T.eq(ring:GetAttribute("view"), "set"); T.eq(ring:GetAttribute("set"), 2)
    local _, spell = Press(FieldKey(ring, 3))
    T.eq(spell, "Grounding Totem")
end

function tests.field_keys_use_the_active_set_when_nothing_is_open()
    local ring = Setup(TOTEMS, nil, nil, SETS)
    ring:SetAttribute("active-set", 1)
    local ok, spell = Press(FieldKey(ring, 4))
    T.eq(ok, true); T.eq(spell, "Searing Totem")
    T.eq(ring:GetAttribute("view"), nil, "the ring is not opened")
    ring:SetAttribute("active-set", 0)
    T.eq((Press(FieldKey(ring, 1))), false, "no active set: nothing")
end

function tests.field_keys_act_on_the_open_bar_row()
    local ring = Setup(TOTEMS, nil, nil, SETS)
    ring:SetAttribute("mode", "bar")
    ring:SetAttribute("active-set", 2)
    local bar = Handle()
    local rows = {}
    for i = 1, 6 do rows[i] = Handle(); bar.refs["row" .. i] = rows[i] end
    bar:Show(); rows[1]:Show()
    bar:SetAttribute("open", "earth"); bar:SetAttribute("open-prefix", "totem-earth-")
    local ok, spell = Press(FieldKey(ring, 1, bar))
    T.eq(spell, "Earth A")
    T.ok(not rows[1].shown and not bar.shown, "row and bar close after placing")
    T.eq(bar:GetAttribute("open-prefix"), nil)
    -- bar closed: the active set
    local _, spell2 = Press(FieldKey(ring, 1, bar))
    T.eq(spell2, "Earthbind Totem")
end

function tests.field_keys_keep_the_row_open_with_keep_row()
    local ring = Setup(TOTEMS, nil, nil, SETS)
    ring:SetAttribute("mode", "bar")
    local bar = Handle()
    local rows = {}
    for i = 1, 6 do rows[i] = Handle(); bar.refs["row" .. i] = rows[i] end
    bar:Show(); rows[1]:Show()
    bar:SetAttribute("keep-row", true)
    bar:SetAttribute("open", "earth"); bar:SetAttribute("open-prefix", "totem-earth-")
    local _, spell = Press(FieldKey(ring, 1, bar))
    T.eq(spell, "Earth A")
    T.ok(rows[1].shown and bar.shown, "keep open: row and bar stay")
    T.eq(bar:GetAttribute("open-prefix"), "totem-earth-")
    local _, again = Press(FieldKey(ring, 2, bar))
    T.eq(again, "Earth B", "next field key still acts on the open row")
end

function tests.bar_mode_binding_toggles_bar_only()
    local ring, button = Setup(TOTEMS)
    local bar = Handle()
    button.refs.bar = bar
    ring:SetAttribute("mode", "bar")
    T.eq(Click(ring, button, true), false); T.ok(bar.shown)
    T.eq(Click(ring, button, false), false); T.ok(bar.shown, "release keeps it open")
    Click(ring, button, true); T.eq(bar.shown, false)
    bar:SetAttribute("persistent", true)
    Click(ring, button, true); Click(ring, button, true)
    T.ok(bar.shown, "always show: never hidden by the binding")
    T.eq(ring.shown, false, "ring stays hidden in bar mode")
end

-- Bar with two rows; row 1 holds a ready totem and a locked one.
local function BarSetup()
    local ring, button = Setup(TOTEMS)
    ring:SetAttribute("mode", "bar")
    local bar = Handle()
    button.refs.bar = bar
    local rows = {}
    for i = 1, 2 do
        rows[i] = Handle()
        bar.refs["row" .. i] = rows[i]
    end
    local ready = Handle({ spell = "Earth A" }); ready:Show()
    local locked = Handle(); locked:Show()
    rows[1].refs.cast1, rows[1].refs.cast2 = ready, locked
    rows[1]:SetAttribute("cast-n", 2)
    return ring, button, bar, rows, ready, locked
end

local tileEnter = assert((loadstring or load)("local self = ...\n" .. S.BAR_TILE_ENTER))

-- A tile as Bar.lua sets it up (refs bar, row1.., own; attributes group, prefix).
local function Tile(bar, rows, i)
    local tile = Handle({ group = "earth", prefix = "totem-earth-" })
    tile.refs.bar, tile.refs.own = bar, rows[i]
    for j, row in ipairs(rows) do tile.refs["row" .. j] = row end
    return tile
end

function tests.bar_gesture_hover_tile_then_release_over_totem_casts()
    local ring, button, bar, rows, ready = BarSetup()
    local tile = Tile(bar, rows, 1)
    tileEnter(tile)
    T.eq(rows[1].shown, false, "hovering a tile without the key does nothing")
    Click(ring, button, true)
    T.ok(bar.shown); T.ok(bar:GetAttribute("gesture"))
    tileEnter(tile)
    T.ok(rows[1].shown, "hovering a tile while holding opens its row")
    T.eq(bar:GetAttribute("open"), "earth")
    ready.mouse = { 0, 0 }
    local allowed, castType, castSpell = Click(ring, button, false)
    T.eq(allowed, true); T.eq(castType, "spell"); T.eq(castSpell, "Earth A")
    T.eq(button:GetAttribute("type"), nil, "post clears the action")
    T.eq(rows[1].shown, false, "the row closes after placing (close mode)")
    T.eq(bar.shown, false, "and the bar hides without always show")
    T.eq(bar:GetAttribute("gesture"), nil)
end

function tests.bar_compact_hover_opens_row_without_key()
    local _, _, bar, rows = BarSetup()
    bar:SetAttribute("hover-open", true)
    tileEnter(Tile(bar, rows, 1))
    T.ok(rows[1].shown, "compact: hovering a tile opens its row")
    T.eq(bar:GetAttribute("open"), "earth")
    bar:SetAttribute("pager", true)
    bar:SetAttribute("open", nil); rows[1]:Hide()
    tileEnter(Tile(bar, rows, 1))
    T.eq(rows[1].shown, false, "never in the one-row bar")
end

function tests.bar_gesture_keep_row_and_always_show_stay_open()
    local ring, button, bar, rows, ready = BarSetup()
    bar:SetAttribute("keep-row", true); bar:SetAttribute("persistent", true)
    Click(ring, button, true)
    tileEnter(Tile(bar, rows, 1))
    ready.mouse = { 0, 0 }
    T.eq(Click(ring, button, false), true)
    T.ok(rows[1].shown); T.ok(bar.shown)
end

function tests.bar_gesture_release_elsewhere_or_on_locked_never_casts()
    local ring, button, bar, rows, ready, locked = BarSetup()
    Click(ring, button, true)
    tileEnter(Tile(bar, rows, 1))
    T.eq(Click(ring, button, false), false, "released over no totem")
    T.ok(bar.shown); T.ok(rows[1].shown, "a tap leaves the bar open for clicking")
    T.eq(bar:GetAttribute("gesture"), nil, "hovering no longer opens rows")
    Click(ring, button, true)
    T.eq(bar.shown, false, "the next press closes it")
    Click(ring, button, false)
    -- a locked totem (no spell) is never cast
    Click(ring, button, true)
    tileEnter(Tile(bar, rows, 1))
    locked.mouse = { 0, 0 }
    T.eq(Click(ring, button, false), false)
    -- a stray release without a press never casts either
    ready.mouse = { 0, 0 }
    T.eq(Click(ring, button, false), false)
end

function tests.bar_gesture_set_key_opens_row_and_casts_on_release()
    local ring, _, bar, rows, ready = BarSetup()
    local setKey = Handle({ ["open-set"] = 1 })
    setKey.refs.ring, setKey.refs.bar = ring, bar
    Click(ring, setKey, true)
    T.ok(rows[1].shown); T.eq(bar:GetAttribute("open"), "set1")
    ready.mouse = { 0, 0 }
    local allowed, _, castSpell = Click(ring, setKey, false)
    T.eq(allowed, true); T.eq(castSpell, "Earth A")
end

return tests
