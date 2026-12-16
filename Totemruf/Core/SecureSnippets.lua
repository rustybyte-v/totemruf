-- Core/SecureSnippets.lua
-- Restricted-environment code (secure snippets) and the attribute table it
-- reads. Kept here as plain strings so the tests run exactly the code the
-- client runs (tests/test_secure.lua).
--
-- Why secure code: casting a spell from an addon button is only allowed
-- through Blizzard's secure templates, and in combat only secure code may
-- show/hide those frames or change their attributes. The display
-- (Client/Ring.lua) therefore never decides anything; it follows the
-- attributes these snippets write ("view", "element", "set", "marked", ...).
--
-- SELECT_PRE (pre-click of the select button, the ring's key):
--   down: open the first ring (element or set choice), or start the second
--         gesture on an open totem/set ring
--   up:   center/outside -> close; element/set -> its totem ring;
--         ready totem -> cast (sets type/spell and lets the click through);
--         locked/empty -> mark the field only.
-- Bar design: the same key shows the bar; while it is held, hovering a tile
-- opens its row (BAR_TILE_ENTER) and releasing over a totem places it.
-- With the attribute "persistent" (always show / mouseover) the resting
-- state is the first ring instead of "closed"; every cast or cancel returns
-- to it. tests/support/SelectionModel.lua is the plain-Lua reference model of
-- this gesture.
--
-- Hit testing uses the same inner/outer radii as Core/Geometry.lua; the
-- segment is the one whose center direction has the largest dot product with
-- the cursor vector, which equals Geometry.HitTest for equal-width segments.
local _, ns = ...

local Snippets = {}
ns.SecureSnippets = Snippets

--- Most segments of one ring (attribute slots reserved per view).
Snippets.MAX_SEGMENTS = 12
--- Most rank pips per totem (rank fan / rank column).
Snippets.MAX_PIPS = 6

--- One-row bar ("pages"): shows page `page` - its row and its page tile -
--- and hides the others. Restricted code fragment; expects the locals `bar`
--- and `page`.
local SHOW_PAGE = [=[
for i = 1, 6 do
    local row = bar:GetFrameRef("row" .. i)
    if row then row:Hide() end
    local tile = bar:GetFrameRef("tile" .. i)
    if tile then tile:Hide() end
end
local ownRow = bar:GetFrameRef("row" .. page)
if ownRow then ownRow:Show() end
local ownTile = bar:GetFrameRef("tile" .. page)
if ownTile then
    ownTile:Show()
    bar:SetAttribute("open", ownTile:GetAttribute("group"))
    bar:SetAttribute("open-prefix", ownTile:GetAttribute("prefix"))
end
bar:SetAttribute("page", page)
]=]
Snippets.SHOW_PAGE = SHOW_PAGE

--- Pre-click of the select button (see the file header).
Snippets.SELECT_PRE = [=[
-- "Sequence" set buttons cast their /castsequence macro; nothing to decide here.
if self:GetAttribute("sequence") then
    return
end

local ring = self:GetFrameRef("ring")
local view = ring:GetAttribute("view") or "closed"
local rest = ring:GetAttribute("start-view") or "element"
ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)

-- Bar theme: pressing shows the bar (a set key with that set's row); while
-- the key is held, hovering a tile opens its row (BAR_TILE_ENTER), and
-- releasing over a totem places it. A tap leaves the bar open for clicking;
-- the next press closes it again (unless "always show").
if ring:GetAttribute("mode") == "bar" then
    if button == "RightButton" then return false end
    local bar = self:GetFrameRef("bar")
    if down then
        local setIndex = self:GetAttribute("open-set")
        if setIndex and bar:GetAttribute("pager") then
            bar:Show()
            local page = setIndex
]=] .. SHOW_PAGE .. [=[
            bar:SetAttribute("gesture", true)
        elseif setIndex then
            bar:Show()
            for i = 1, 6 do
                local row = bar:GetFrameRef("row" .. i)
                if row then row:Hide() end
            end
            local own = bar:GetFrameRef("row" .. setIndex)
            if own then own:Show() end
            -- a collapsed bar unfolds with the row
            local content = bar:GetFrameRef("content")
            if content and not content:IsShown() and bar:GetAttribute("full-width") then
                content:Show()
                bar:SetWidth(bar:GetAttribute("full-width"))
                bar:SetHeight(bar:GetAttribute("full-height"))
            end
            bar:SetAttribute("open", "set" .. setIndex)
            bar:SetAttribute("open-prefix", "set-" .. setIndex .. "-")
            bar:SetAttribute("gesture", true)
        elseif bar:IsShown() and not bar:GetAttribute("persistent") then
            -- a bar left open by a tap: the next press closes it
            bar:Hide()
            ring:SetAttribute("result", "bar-closed")
            return false
        else
            bar:Show()
            bar:SetAttribute("gesture", true)
        end
        ring:SetAttribute("result", "bar-opened")
        return false
    end
    -- release: place the totem under the mouse (row buttons, rank buttons,
    -- utility spells); elsewhere the bar stays open for clicking
    if not bar:GetAttribute("gesture") then return false end
    bar:SetAttribute("gesture", nil)
    local spell
    for i = 0, 6 do
        local holder = bar
        if i > 0 then holder = bar:GetFrameRef("row" .. i) end
        if holder and holder:IsShown() then
            for k = 1, holder:GetAttribute("cast-n") or 0 do
                local b = holder:GetFrameRef("cast" .. k)
                if b and b:IsShown() and b:GetMousePosition() then
                    spell = b:GetAttribute("spell") -- nil for a locked totem
                end
            end
        end
    end
    if not spell then
        ring:SetAttribute("result", "bar-tap")
        return false
    end
    self:SetAttribute("type", "spell")
    self:SetAttribute("spell", spell)
    self:SetAttribute("*type*", "spell")
    self:SetAttribute("*spell*", spell)
    -- like a click in the bar: the row closes unless "keep open" / "fade"
    -- (the one-row bar keeps its page and only hides)
    if not bar:GetAttribute("keep-row") then
        if not bar:GetAttribute("pager") then
            for i = 1, 6 do
                local row = bar:GetFrameRef("row" .. i)
                if row then row:Hide() end
            end
            bar:SetAttribute("open", nil)
            bar:SetAttribute("open-prefix", nil)
        end
        if not bar:GetAttribute("persistent") then bar:Hide() end
    end
    ring:SetAttribute("result", "cast:" .. spell)
    ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
    return nil, true
end

-- Right mouse button (only from the click area over the visible ring; the
-- game's own right click is never rebound): cancel, or with the option "stay
-- in the ring" go one level back (totem/set ring -> first ring).
if button == "RightButton" then
    if not down and ring:GetAttribute("stay") and (view == "totem" or view == "set") then
        ring:SetAttribute("holding", nil)
        ring:SetAttribute("element", nil)
        ring:SetAttribute("set", nil)
        ring:SetAttribute("marked", nil)
        ring:SetAttribute("view", rest)
        ring:SetAttribute("result", "back")
        return false
    end
    if not down then
        ring:ClearBindings()
        ring:SetAttribute("holding", nil)
        ring:SetAttribute("element", nil)
        ring:SetAttribute("set", nil)
        ring:SetAttribute("marked", nil)
        if ring:GetAttribute("persistent") then
            ring:SetAttribute("view", rest)
        else
            ring:SetAttribute("view", "closed")
            ring:Hide()
        end
        ring:SetAttribute("result", "canceled:right")
    end
    return false
end

if down then
    if ring:GetAttribute("holding") then
        ring:SetAttribute("result", "repeat")
        return false
    end
    local openSet = self:GetAttribute("open-set")
    ring:SetAttribute("fresh", nil)
    if openSet then
        -- set key: open this set's ring directly. "fresh": a quick tap (release
        -- without pointing at a totem) keeps the ring open for clicking.
        if view ~= "set" or ring:GetAttribute("set") ~= openSet then
            ring:SetAttribute("fresh", true)
        end
        ring:SetAttribute("element", nil)
        ring:SetAttribute("set", openSet)
        ring:SetAttribute("view", "set")
        ring:Show()
        view = "set"
    elseif view == "closed" then
        ring:SetAttribute("element", nil)
        ring:SetAttribute("set", nil)
        ring:SetAttribute("view", rest)
        ring:Show()
    end
    ring:SetAttribute("marked", nil)
    ring:SetAttribute("holding", true)
    ring:SetAttribute("result", "opened")
    return false
end

if not ring:GetAttribute("holding") then
    ring:SetAttribute("result", "up-without-down")
    return false
end
ring:SetAttribute("holding", nil)

-- Segments of the current view
local element = ring:GetAttribute("element")
local prefix, count
if view == "totem" then
    prefix = "totem-" .. tostring(element) .. "-"
    count = ring:GetAttribute(prefix .. "n") or 0
elseif view == "set" then
    prefix = "set-" .. tostring(ring:GetAttribute("set")) .. "-"
    count = ring:GetAttribute(prefix .. "n") or 0
elseif view == "setchoice" then
    prefix = "setc-"
    count = ring:GetAttribute("setc-n") or 0
else
    prefix = "element-"
    count = ring:GetAttribute("element-n") or 0
end

local zone, index, pip = "outside", nil, nil
local dx, dy
local mx, my = ring:GetMousePosition()
if mx and my then
    local size = ring:GetAttribute("size")
    local inner = ring:GetAttribute("inner")
    local outer = ring:GetAttribute("outer")
    local fanOuter = ring:GetAttribute("fan-outer")
    dx = (mx - 0.5) * size
    dy = (my - 0.5) * size
    local d2 = dx * dx + dy * dy
    if d2 < inner * inner then
        zone = "center"
    else
        local best
        for i = 1, count do
            local dot = dx * ring:GetAttribute("vx-" .. count .. "-" .. i) + dy * ring:GetAttribute("vy-" .. count .. "-" .. i)
            if best == nil or dot > best then
                best = dot
                index = i
            end
        end
        if d2 <= outer * outer then
            zone = "segment"
        elseif view == "totem" and fanOuter and index and d2 <= fanOuter * fanOuter then
            -- rank fan of this totem: nearest pip by direction
            local m = ring:GetAttribute(prefix .. "ranks-" .. index) or 0
            if m > 0 then
                zone = "fan"
                local bestPip
                for k = 1, m do
                    local dot = dx * ring:GetAttribute(prefix .. "pvx-" .. index .. "-" .. k) + dy * ring:GetAttribute(prefix .. "pvy-" .. index .. "-" .. k)
                    if bestPip == nil or dot > bestPip then
                        bestPip = dot
                        pip = k
                    end
                end
            end
        end
    end
end

-- Utility spells (Totemic Call/Recall ...) as satellites outside every ring
-- (beyond the rank fan, so both never overlap).
local sat
if zone == "outside" and dx then
    local n = ring:GetAttribute("sat-n") or 0
    local r = ring:GetAttribute("sat-r") or 0
    for i = 1, n do
        local ox = dx - ring:GetAttribute("sat-x-" .. i)
        local oy = dy - ring:GetAttribute("sat-y-" .. i)
        if ox * ox + oy * oy <= r * r then
            sat = i
        end
    end
end

local spell, status
if sat then
    spell, status = ring:GetAttribute("sat-spell-" .. sat), "ready"
elseif ((zone ~= "segment" and zone ~= "fan") or not index) and ring:GetAttribute("fresh") then
    -- the set key was only tapped: leave the set ring open for clicking
    ring:SetAttribute("fresh", nil)
    ring:SetAttribute("result", "kept-open")
    return false
elseif (zone ~= "segment" and zone ~= "fan") or not index then
    ring:ClearBindings()
    ring:SetAttribute("element", nil)
    ring:SetAttribute("set", nil)
    ring:SetAttribute("marked", nil)
    if ring:GetAttribute("persistent") then
        ring:SetAttribute("view", rest)
    else
        ring:SetAttribute("view", "closed")
        ring:Hide()
    end
    ring:SetAttribute("result", "canceled:" .. zone .. (mx and "" or ":no-mouse"))
    return false
elseif view == "element" or view == "setchoice" then
    -- first ring: open the totem ring of the element / the ring of the set
    if view == "element" then
        ring:SetAttribute("element", ring:GetAttribute("element-key-" .. index))
        ring:SetAttribute("view", "totem")
    else
        ring:SetAttribute("set", ring:GetAttribute("setc-key-" .. index))
        ring:SetAttribute("view", "set")
    end
    ring:SetAttribute("result", view == "element" and "element" or "set")
    return false
else
    status = ring:GetAttribute(prefix .. "status-" .. index)
    spell = ring:GetAttribute(prefix .. "spell-" .. index)
    if zone == "fan" then
        spell = ring:GetAttribute(prefix .. "rank-" .. index .. "-" .. pip)
    end
end

if status == "ready" and spell then
    -- Plain and wildcard names, so a modifier key (e.g. SHIFT-#) still finds them.
    self:SetAttribute("type", "spell")
    self:SetAttribute("spell", spell)
    self:SetAttribute("*type*", "spell")
    self:SetAttribute("*spell*", spell)
    if ring:GetAttribute("stay") then
        -- option "stay in the ring": keep this ring open
        ring:SetAttribute("marked", nil)
        ring:SetAttribute("result", "cast:" .. spell)
        return nil, true
    end
    ring:ClearBindings()
    ring:SetAttribute("element", nil)
    ring:SetAttribute("set", nil)
    ring:SetAttribute("marked", nil)
    if ring:GetAttribute("persistent") then
        ring:SetAttribute("view", rest) -- "always show": back to the first ring
    else
        ring:SetAttribute("view", "closed")
        ring:Hide()
    end
    ring:SetAttribute("result", "cast:" .. spell)
    return nil, true
end

ring:SetAttribute("marked", index)
ring:SetAttribute("result", "blocked:" .. tostring(status or "empty"))
return false
]=]

-- Keys "next set" / "previous set" (_onclick of a secure click handler, so it
-- also works in combat): makes the next/previous set active by copying that
-- set key's setup onto the "active set" key, switches an open set ring to the
-- new set and, in the bar with display "sets", opens the new set's row.
-- Attributes: self "delta" (+1/-1); refs "ring", "bar", "active", "set1".."set6";
-- ring "set-count", "active-set".

--- Switches the active set by `delta` (keys "next/previous set", paging in
--- the one-row bar). Restricted code fragment; expects the local `delta`.
local CYCLE_CORE = [=[
local ring = self:GetFrameRef("ring")
local count = ring:GetAttribute("set-count") or 0
if count < 1 then
    ring:SetAttribute("result", "no-sets")
    ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
    return
end
local active = ring:GetAttribute("active-set") or 0
local new
if active < 1 or active > count then
    if delta > 0 then new = 1 else new = count end
else
    new = (active - 1 + delta) % count + 1
end
local source = self:GetFrameRef("set" .. new)
local target = self:GetFrameRef("active")
target:SetAttribute("sequence", source:GetAttribute("sequence"))
target:SetAttribute("open-set", source:GetAttribute("open-set"))
target:SetAttribute("type", source:GetAttribute("type"))
target:SetAttribute("macrotext", source:GetAttribute("macrotext"))
ring:SetAttribute("active-set", new)

local view = ring:GetAttribute("view")
if view == "set" or view == "setchoice" then
    ring:SetAttribute("marked", nil)
    ring:SetAttribute("set", new)
    ring:SetAttribute("view", "set")
end
if ring:GetAttribute("mode") == "bar" and ring:GetAttribute("start-view") == "setchoice" then
    local bar = self:GetFrameRef("bar")
    if bar:GetAttribute("pager") then
        -- one-row bar: the new active set is the visible page
        local page = new
]=] .. SHOW_PAGE .. [=[
    elseif bar:IsShown() then
        for i = 1, 6 do
            local row = bar:GetFrameRef("row" .. i)
            if row then row:Hide() end
        end
        local own = bar:GetFrameRef("row" .. new)
        if own then own:Show() end
        -- a collapsed bar unfolds with the row
        local content = bar:GetFrameRef("content")
        if content and not content:IsShown() and bar:GetAttribute("full-width") then
            content:Show()
            bar:SetWidth(bar:GetAttribute("full-width"))
            bar:SetHeight(bar:GetAttribute("full-height"))
        end
        bar:SetAttribute("open", "set" .. new)
        bar:SetAttribute("open-prefix", "set-" .. new .. "-")
    end
end
ring:SetAttribute("result", "active-set")
ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
]=]

--- Display "classic": the keys "next/previous set / element" switch the
--- element instead - the open totem ring of the ring, the open row of the
--- bar or the page of the one-row bar (shows ring or bar if needed).
--- Restricted code fragment; expects the local `delta`, returns when done.
local CYCLE_ELEMENT = [=[
local ring = self:GetFrameRef("ring")
if ring:GetAttribute("start-view") == "element" then
    if ring:GetAttribute("mode") == "bar" then
        local bar = self:GetFrameRef("bar")
        local n = bar:GetAttribute("page-n") or 0
        if n < 1 then return end
        local current = bar:GetAttribute("pager") and (bar:GetAttribute("page") or 1) or 0
        if current == 0 then
            for k = 1, n do
                local t = bar:GetFrameRef("tile" .. k)
                if t and t:GetAttribute("group") == bar:GetAttribute("open") then current = k end
            end
        end
        local page
        if current == 0 then
            if delta > 0 then page = 1 else page = n end
        else
            page = (current - 1 + delta) % n + 1
        end
        bar:Show()
        if bar:GetAttribute("pager") then
]=] .. SHOW_PAGE .. [=[
        else
            for i = 1, 6 do
                local row = bar:GetFrameRef("row" .. i)
                if row then row:Hide() end
            end
            local own = bar:GetFrameRef("row" .. page)
            if own then own:Show() end
            local tile = bar:GetFrameRef("tile" .. page)
            -- a collapsed bar unfolds with the row
            local content = bar:GetFrameRef("content")
            if content and not content:IsShown() and bar:GetAttribute("full-width") then
                content:Show()
                bar:SetWidth(bar:GetAttribute("full-width"))
                bar:SetHeight(bar:GetAttribute("full-height"))
            end
            if tile then
                bar:SetAttribute("open", tile:GetAttribute("group"))
                bar:SetAttribute("open-prefix", tile:GetAttribute("prefix"))
            end
        end
    else
        local n = ring:GetAttribute("element-n") or 0
        if n < 1 then return end
        local current = 0
        if ring:GetAttribute("view") == "totem" then
            for k = 1, n do
                if ring:GetAttribute("element-key-" .. k) == ring:GetAttribute("element") then current = k end
            end
        end
        local index
        if current == 0 then
            if delta > 0 then index = 1 else index = n end
        else
            index = (current - 1 + delta) % n + 1
        end
        ring:SetAttribute("marked", nil)
        ring:SetAttribute("set", nil)
        ring:SetAttribute("element", ring:GetAttribute("element-key-" .. index))
        ring:SetAttribute("view", "totem")
        ring:Show()
    end
    ring:SetAttribute("result", "element")
    ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
    return
end
]=]

--- Keys "next / previous set / element" (secure click handlers, also in
--- combat): with sets the active set, with "classic" the element.
Snippets.CYCLE_SET = [=[
local delta = self:GetAttribute("delta") or 1
]=] .. CYCLE_ELEMENT .. CYCLE_CORE

--- Paging in the one-row bar (arrows and the page tile; right click goes
--- back). With sets the page is the active set (same switch as the keys
--- "next/previous set"); with elements only the visible page changes.
Snippets.BAR_PAGE = [=[
local bar = self:GetFrameRef("bar")
if not bar:GetAttribute("pager") then return end
local delta = self:GetAttribute("delta") or 1
if button == "RightButton" then delta = -delta end
if not bar:GetAttribute("page-sets") then
    local n = bar:GetAttribute("page-n") or 0
    if n < 1 then return end
    local page = ((bar:GetAttribute("page") or 1) - 1 + delta) % n + 1
]=] .. SHOW_PAGE .. [=[
    return
end
]=] .. CYCLE_CORE

-- Keys "field 1".."field 8" (pre-click of a secure action button; the field
-- number is the attribute "field"). Acts on what is open:
--   totem ring / set ring     place totem k of that ring
--   element ring / set choice open element k / set k
--   bar with an open row      place item k of that row (bar "open-prefix")
--   nothing open              place totem k of the active set
-- After placing it behaves like a click in the ring / bar.
Snippets.FIELD_PRE = [=[
if down then return false end
local ring = self:GetFrameRef("ring")
local k = self:GetAttribute("field") or 0
local view = ring:GetAttribute("view") or "closed"
local rest = ring:GetAttribute("start-view") or "element"
local bar = self:GetFrameRef("bar")
local barMode = ring:GetAttribute("mode") == "bar"
local prefix, inRing, inBar

if barMode then
    local open = bar:IsShown() and bar:GetAttribute("open-prefix")
    if open then
        prefix, inBar = open, true
    end
elseif view == "totem" then
    prefix, inRing = "totem-" .. tostring(ring:GetAttribute("element")) .. "-", true
elseif view == "set" then
    prefix, inRing = "set-" .. tostring(ring:GetAttribute("set")) .. "-", true
elseif view == "element" then
    if k <= (ring:GetAttribute("element-n") or 0) then
        ring:SetAttribute("element", ring:GetAttribute("element-key-" .. k))
        ring:SetAttribute("view", "totem")
        ring:SetAttribute("result", "element")
        ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
    end
    return false
elseif view == "setchoice" then
    if k <= (ring:GetAttribute("setc-n") or 0) then
        ring:SetAttribute("set", ring:GetAttribute("setc-key-" .. k))
        ring:SetAttribute("view", "set")
        ring:SetAttribute("result", "set")
        ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
    end
    return false
end
if not prefix then
    local active = ring:GetAttribute("active-set") or 0
    if active > 0 then prefix = "set-" .. active .. "-" end
end
if not prefix or k > (ring:GetAttribute(prefix .. "n") or 0) then
    return false
end

local status = ring:GetAttribute(prefix .. "status-" .. k)
local spell = ring:GetAttribute(prefix .. "spell-" .. k)
if status ~= "ready" or not spell then
    if inRing then ring:SetAttribute("marked", k) end
    ring:SetAttribute("result", "blocked:" .. tostring(status or "empty"))
    ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
    return false
end

self:SetAttribute("type", "spell")
self:SetAttribute("spell", spell)
self:SetAttribute("*type*", "spell")
self:SetAttribute("*spell*", spell)
if inRing and not ring:GetAttribute("stay") then
    ring:SetAttribute("element", nil)
    ring:SetAttribute("set", nil)
    ring:SetAttribute("marked", nil)
    if ring:GetAttribute("persistent") then
        ring:SetAttribute("view", rest)
    else
        ring:SetAttribute("view", "closed")
        ring:Hide()
    end
elseif inRing then
    ring:SetAttribute("marked", nil)
end
-- like a click in the bar: the row closes unless "keep open" / "fade" (keep-row)
if inBar and not bar:GetAttribute("keep-row") then
    if not bar:GetAttribute("pager") then
        for i = 1, 6 do
            local row = bar:GetFrameRef("row" .. i)
            if row then row:Hide() end
        end
        bar:SetAttribute("open", nil)
        bar:SetAttribute("open-prefix", nil)
    end
    if not bar:GetAttribute("persistent") then bar:Hide() end
end
ring:SetAttribute("result", "cast:" .. spell)
ring:SetAttribute("seq", (ring:GetAttribute("seq") or 0) + 1)
return nil, true
]=]

--- Bar tile OnEnter (secure): while a key is held for the bar gesture
--- (bar attribute "gesture"), hovering a tile opens its totem row.
Snippets.BAR_TILE_ENTER = [=[
local bar = self:GetFrameRef("bar")
if not (bar:GetAttribute("gesture") or bar:GetAttribute("hover-open")) or bar:GetAttribute("pager") then return end
local key = self:GetAttribute("group")
if not key or bar:GetAttribute("open") == key then return end
for i = 1, 6 do
    local row = self:GetFrameRef("row" .. i)
    if row then row:Hide() end
end
self:GetFrameRef("own"):Show()
bar:SetAttribute("open", key)
bar:SetAttribute("open-prefix", self:GetAttribute("prefix"))
]=]

--- Post-click of the select button: the button never keeps a castable
--- state after the click.
Snippets.SELECT_POST = [=[
self:SetAttribute("type", nil)
self:SetAttribute("spell", nil)
self:SetAttribute("*type*", nil)
self:SetAttribute("*spell*", nil)
]=]

--- Builds every attribute the snippets read (applied out of combat only).
---@param layout TotemrufLayout ring layout (inner/outer radius)
---@param size number square frame size in ring units
---@param totems table<string, table[]> per element: { spell, status = "ready"|"locked"|"empty", ranks? = { { spell = "Name(Rank 2)" } } }
---@param fanOuter number|false|nil outer radius of the rank fan; nil/false disables it
---@param satellites { x: number, y: number, spell: string }[] utility spells
---@param satRadius number hit radius of a satellite
---@param sets table[]|nil resolved sets: { slots = { { spell, status } } }
---@return table<string, any> attributes
function Snippets.BuildAttributes(layout, size, totems, fanOuter, satellites, satRadius, sets)
    local attrs = {
        size = size,
        inner = layout.innerRadius,
        outer = layout.outerRadius,
        ["element-n"] = ns.Elements.count,
        ["fan-outer"] = fanOuter or false,
        ["sat-n"] = satellites and #satellites or 0,
        ["sat-r"] = satRadius or 0,
    }
    attrs["setc-n"] = sets and #sets or 0
    for i, set in ipairs(sets or {}) do
        attrs["setc-key-" .. i] = i
        local prefix = "set-" .. i .. "-"
        attrs[prefix .. "n"] = #set.slots
        for k, slot in ipairs(set.slots) do
            attrs[prefix .. "spell-" .. k] = (slot.status == "ready" and slot.spell) or false
            attrs[prefix .. "status-" .. k] = slot.status
        end
    end
    for i, s in ipairs(satellites or {}) do
        attrs["sat-x-" .. i] = s.x
        attrs["sat-y-" .. i] = s.y
        attrs["sat-spell-" .. i] = s.spell
    end
    for i, element in ipairs(ns.Elements.list) do
        attrs["element-key-" .. i] = element.key
    end
    for n = 1, Snippets.MAX_SEGMENTS do
        local unit = ns.Geometry.NewLayout(n, 0, 1, layout.rotation)
        for i = 1, n do
            local x, y = ns.Geometry.SegmentCenter(unit, i, 1)
            attrs["vx-" .. n .. "-" .. i] = x
            attrs["vy-" .. n .. "-" .. i] = y
        end
    end
    for _, element in ipairs(ns.Elements.list) do
        local list = totems[element.key] or {}
        local prefix = "totem-" .. element.key .. "-"
        local n = math.min(#list, Snippets.MAX_SEGMENTS)
        attrs[prefix .. "n"] = n
        local elementLayout = n > 0 and ns.Geometry.NewLayout(n, layout.innerRadius, layout.outerRadius, layout.rotation)
        for i = 1, n do
            attrs[prefix .. "spell-" .. i] = list[i].spell or false
            attrs[prefix .. "status-" .. i] = list[i].status
            local ranks = (fanOuter and list[i].status == "ready" and list[i].ranks) or {}
            local m = math.min(#ranks, Snippets.MAX_PIPS)
            attrs[prefix .. "ranks-" .. i] = m
            if m > 0 then
                for k, angle in ipairs(ns.Geometry.FanAngles(elementLayout, i, m)) do
                    local a = math.rad(angle)
                    attrs[prefix .. "pvx-" .. i .. "-" .. k] = math.sin(a)
                    attrs[prefix .. "pvy-" .. i .. "-" .. k] = math.cos(a)
                    attrs[prefix .. "rank-" .. i .. "-" .. k] = ranks[k].spell
                end
            end
        end
    end
    return attrs
end
