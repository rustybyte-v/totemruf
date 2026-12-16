-- Client/Bar.lua
-- The bar design: a row (or column) of element/set tiles plus utility
-- spells; clicking a tile opens the totem row of that group beside it.
-- Layout "pages" (one-row bar): only one group is shown at a time - its tile
-- and its totem row inside the bar - and a Blizzard-style page strip
-- (up/down arrows, page number) or the tile itself switches the page.
--
-- Layout "compact": the tiles of the element/set rows without names, each
-- with a color strip below; an element tile shows its standing totem, and
-- hovering a tile opens its row above it (it closes again shortly after the
-- mouse left, out of combat).
--
-- Every standing totem turns grey while the player is out of its reach
-- (Client/Range.lua, option "rangeGray").
--
-- Style "night" is the moonlight look (designer draft "Mondlicht"): rounded
-- night blue frames, icons with rounded corners and a rim in the element
-- color, a soft glow under standing totems, key badges, the remaining time
-- in the middle. Its textures come from tools/import_designer_atlas.py.
--
-- The open styles "native" and "mist" (Core/Looks.lua) have no plate, no logo
-- and no names. Native: action slots like the game's own; a standing totem
-- carries its time and a strip that runs out at the lower edge. Mist: round
-- icons with feathered edges, an arc around a standing totem, the time below.
-- The compact bar can also form an arc beside the character or sit at the
-- player frame (db.compactPlace, Client/Dock.lua).
--
-- Everything that casts or opens is a secure button, so the bar also works in
-- combat. Blizzard look: spell icons, action button frames, cooldown swipes
-- and spell tooltips. Layout options: size, spacing, orientation, side of the
-- rows, set names, logo. Row behavior after placing: close / fade / keep open.
local _, ns = ...

local Bar = {}
ns.Bar = Bar

local L = ns.L
local Looks = ns.Looks
local TILE, SMALL, PAD, LABEL, HANDLE = 40, 30, 10, 14, 52 -- spacing: ns.db.barGap
local STRIP, ARROW = 30, 18 -- page strip of the one-row bar: width, arrow size
local QUICKSLOT = "Interface\\Buttons\\UI-Quickslot2"
local FONT = "Fonts\\FRIZQT__.TTF"
local MAX_RANKS = ns.SecureSnippets.MAX_PIPS
local MAX_GROUPS = 6 -- 4 elements or up to 6 sets

local bar, watcher, content, handle, strip
local tiles, rows, utilityButtons = {}, {}, {}
local spellButtons = {} -- every casting button, for cooldown/usable updates
local active, persistent, editing = false, false, false
local rowMode = "close"       -- totem row after placing: "close" | "fade" | "keep"
local FADE_AFTER = 4          -- seconds without mouse / cast before a row fades
local FADED_ALPHA = 0.25      -- faint row in combat (it can only close afterwards)
local idle = 0
local compact = false         -- layout "compact" (SetContent)
local FAR_COLOR = { 0.55, 0.55, 0.55 }
local SET_STRIP = { 0.80, 0.65, 0.35 } -- strip below set tiles (no element color)

-- Restricted code ------------------------------------------------------------

--- Tile click (secure): toggles its totem row, closes the others. Compact
--- ("hover-open"): the row was opened by hovering, a click keeps it open.
local TILE_ONCLICK = [=[
local bar = self:GetFrameRef("bar")
local key = self:GetAttribute("group")
local open = bar:GetAttribute("open")
for i = 1, 6 do
    local row = self:GetFrameRef("row" .. i)
    if row then row:Hide() end
end
if open == key and not bar:GetAttribute("hover-open") then
    bar:SetAttribute("open", nil)
    bar:SetAttribute("open-prefix", nil)
else
    self:GetFrameRef("own"):Show()
    bar:SetAttribute("open", key)
    bar:SetAttribute("open-prefix", self:GetAttribute("prefix"))
end
]=]

--- Logo click (secure): collapses the bar to the logo or expands it again.
local HANDLE_ONCLICK = [=[
local bar = self:GetFrameRef("bar")
local content = self:GetFrameRef("content")
if content:IsShown() and bar:GetAttribute("pager") then
    content:Hide()
    bar:SetWidth(bar:GetAttribute("collapsed-width"))
    bar:SetHeight(bar:GetAttribute("collapsed-height"))
elseif content:IsShown() then
    content:Hide()
    for i = 1, 6 do
        local row = bar:GetFrameRef("row" .. i)
        if row then row:Hide() end
    end
    bar:SetAttribute("open", nil)
    bar:SetAttribute("open-prefix", nil)
    bar:SetWidth(bar:GetAttribute("collapsed-width"))
    bar:SetHeight(bar:GetAttribute("collapsed-height"))
else
    content:Show()
    bar:SetWidth(bar:GetAttribute("full-width"))
    bar:SetHeight(bar:GetAttribute("full-height"))
end
]=]

--- Casting buttons (secure): only clicks with a spell go through.
local CAST_PRE = [=[
if not self:GetAttribute("type") then return false end
return nil, true
]=]
--- After a cast (secure): the rows close and the bar hides, unless "keep
--- row" (totem row option) or "always show" says otherwise.
local CAST_POST = [=[
local bar = self:GetFrameRef("bar")
-- a click ends a held bar gesture: the key release places nothing more
bar:SetAttribute("gesture", nil)
if bar:GetAttribute("keep-row") then return end
if not bar:GetAttribute("pager") then
    for i = 1, 6 do
        local row = bar:GetFrameRef("row" .. i)
        if row then row:Hide() end
    end
    bar:SetAttribute("open", nil)
    bar:SetAttribute("open-prefix", nil)
end
if not bar:GetAttribute("persistent") then bar:Hide() end
]=]

-- Helpers --------------------------------------------------------------------

-- Secure container with Blizzard tooltip border (BackdropTemplate if present).
local CONTAINER = BackdropTemplateMixin and "SecureHandlerBaseTemplate,BackdropTemplate" or "SecureHandlerBaseTemplate"

-- Style (Bar.ApplyStyle): flat buttons in every style but bronze, grey look
-- only in "dark", rounded night blue frames in "night"; `plain` hides the
-- borders. `open` = native or mist; `round` = round icons with a duration arc.
local flat, plain, night = false, false, false
local open, native, mist, round = false, false, false, false
local place = "row" -- where the compact bar sits (Looks.BarPlace, SetContent)
local WHITE = "Interface\\Buttons\\WHITE8X8"
local NIGHT_LINE = { 0.47, 0.38, 0.27, 1 }
local NIGHT_PLAIN = { 0.04, 0.06, 0.10, 1 } -- button edge without the gold line
local MEDIA = ns.Themes.MEDIA
local NIGHT_INSET = 5    -- night plate: px inside the bar edge (the margin stays for the layout)
local NIGHT_ALPHA = 0.55 -- night plate: opacity
local RIM_GOLD = { 0.78, 0.65, 0.45 }   -- rim of buttons without an element (night)
local RIM_OPEN = { 1.00, 0.90, 0.65 }   -- rim of the tile whose row is open (night)
local TIMER_GREEN = { 0.55, 1, 0.75 }   -- remaining time (bronze / dark)
local TIMER_WHITE = { 1, 1, 1 }         -- remaining time (night)
local LABEL_NIGHT = { 0.90, 0.88, 0.82 }

--- Background and border: dark with a gold tooltip border (bronze style),
--- near-black with a thin grey edge (dark style) or a rounded night blue
--- frame with a gold line (night style, Skin.NightFrame).
local function Backdrop(frame)
    if not frame.SetBackdrop then return end
    -- night: a light, see-through plate that hugs the tiles
    ns.Skin.NightFrame(frame, night, plain, NIGHT_INSET, NIGHT_ALPHA)
    if night then
        frame:SetBackdrop(nil)
    elseif flat then
        frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
            insets = { left = 1, right = 1, top = 1, bottom = 1 } })
        frame:SetBackdropColor(0.05, 0.05, 0.05, 0.9)
        -- option "no border": the edge takes the color of the plate
        if plain then
            frame:SetBackdropBorderColor(0.05, 0.05, 0.05, 0.9)
        else
            frame:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)
        end
    else
        frame:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        frame:SetBackdropColor(0.06, 0.05, 0.04, 0.92)
        frame:SetBackdropBorderColor(0.80, 0.65, 0.35, 1)
    end
end

-- mist: how far the shade reaches beyond the icons
local SHADE_X, SHADE_Y = 44, 30
local ARC_TIME = 36          -- arc beside the character: room for the time left of the icon
local BAR_ARC_RADIUS = 150   -- distance of that arc to the character
local FAR_RED = { 1, 0.40, 0.33 }
local LINE_MIST = { 1, 0.95, 0.84, 0.35 }
local CREAM = { 1, 0.95, 0.84 }

--- Shows or hides the backdrop of a row (the one-row bar draws its rows
--- without a frame of their own).
local function RowFrame(frame, shown)
    if not frame.SetBackdrop then return end
    if shown then
        Backdrop(frame)
    else
        ns.Skin.NightFrame(frame, false)
        if frame:GetBackdrop() then
            frame:SetBackdropColor(0, 0, 0, 0)
            frame:SetBackdropBorderColor(0, 0, 0, 0)
        end
    end
end

--- Blizzard action button look (icon, frame, cooldown, hotkey text).
local function Style(button, size)
    button:SetSize(size, size)
    button.icon = button:CreateTexture(nil, "BACKGROUND")
    ns.Skin.MaskedIcon(button.icon, button, size)
    -- dark style: a 1 px black frame instead of the action button frame
    button.edge = button:CreateTexture(nil, "BACKGROUND", nil, -1)
    button.edge:SetColorTexture(0, 0, 0, 1)
    button.edge:SetPoint("TOPLEFT", -1, 1)
    button.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    button.edge:Hide()
    local normal = button:CreateTexture(nil, "ARTWORK")
    normal:SetTexture(QUICKSLOT)
    normal:SetSize(size * 1.7, size * 1.7)
    normal:SetPoint("CENTER", 0, -1)
    button.normal = normal
    button:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    button:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    button.cooldown = CreateFrame("Cooldown", nil, button, "CooldownFrameTemplate")
    button.cooldown:SetAllPoints()
    -- night: rounded icon (mask), a tinted rim and a soft glow
    button.rim = button:CreateTexture(nil, "ARTWORK", nil, 3)
    button.rim:SetTexture(MEDIA .. "TileRim")
    button.rim:SetAllPoints()
    button.rim:Hide()
    button.glow = button:CreateTexture(nil, "BACKGROUND", nil, -3)
    button.glow:SetTexture(MEDIA .. "TileGlow")
    button.glow:SetBlendMode("ADD")
    button.glow:SetSize(size * 1.9, size * 1.9)
    button.glow:SetPoint("CENTER")
    button.glow:Hide()
    -- open styles: slot frame (46 units around a slot of 40) or round frame
    button.frame = button:CreateTexture(nil, "ARTWORK", nil, 4)
    button.frame:SetPoint("CENTER")
    button.frame:Hide()
    button.size = size
end

-- Duration of a standing totem in the open styles ----------------------------------

--- Hides strip and arc of a button.
local function HideDuration(b)
    if b.time then b.time:Hide(); b.timeBack:Hide() end
    if b.arc then ns.Skin.SetArc(b.arc, nil) end
end

--- What is left of a standing totem: an arc around a round icon, a strip at
--- the lower edge of a slot. Only looks, allowed in combat.
---@param b table button
---@param color number[]
---@param a TotemrufTotemInfo
---@param left number seconds
local function ShowDuration(b, color, a, left)
    if round then
        if not b.arc then
            b.arc = ns.Skin.CreateArc(b)
            b.arc:SetPoint("CENTER")
            b.arc:SetSize(b.size * 56 / 42, b.size * 56 / 42)
        end
        ns.Skin.SetArc(b.arc, color, a.start, a.duration)
        return
    end
    if not b.time then
        b.timeBack = b:CreateTexture(nil, "OVERLAY", nil, 2)
        b.timeBack:SetColorTexture(0, 0, 0, 0.75)
        b.timeBack:SetPoint("BOTTOMLEFT", 2, 2)
        b.timeBack:SetPoint("BOTTOMRIGHT", -2, 2)
        b.timeBack:SetHeight(4)
        b.time = b:CreateTexture(nil, "OVERLAY", nil, 3)
        b.time:SetPoint("BOTTOMLEFT", 2, 2)
        b.time:SetHeight(3)
    end
    b.time:SetColorTexture(color[1], color[2], color[3], 1)
    b.time:SetWidth(math.max(1, (b.size - 4) * math.min(1, left / a.duration)))
    b.timeBack:Show()
    b.time:Show()
end

--- Night look: rim color of a button and its glow. `color` nil = gold
--- (no element); state "far" greys, "none" dims, "open" lights the rim.
---@param b table button
---@param color number[]|nil element color
---@param state string "ok" | "far" | "none" | "open"
---@param glowOn boolean|nil soft glow under the button
local function Rim(b, color, state, glowOn)
    if not night then return end
    local c = color or RIM_GOLD
    if state == "far" then
        c = FAR_COLOR
    elseif state == "none" then
        c = { c[1] * 0.45, c[2] * 0.45, c[3] * 0.45 }
    elseif state == "open" then
        c = RIM_OPEN
    end
    b.rim:SetVertexColor(c[1], c[2], c[3], 1)
    b.glow:SetShown(glowOn and true or false)
    if glowOn then b.glow:SetVertexColor(c[1], c[2], c[3], 0.55) end
end

--- Element glow color by key (nil for sets and utility spells).
local function ElementColor(key)
    local e = key and ns.Elements.Get(key)
    return e and e.glow or nil
end

--- Spell tooltip on hover (option "show tooltips").
local function Tooltip(button)
    button:HookScript("OnEnter", function(self)
        if not self.spellID or not ns.db.showTooltips then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetSpellByID(self.spellID)
        if self.rankText then GameTooltip:AddLine(self.rankText, 1, 0.82, 0) end
        GameTooltip:Show()
    end)
    button:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

--- A secure button that casts its assigned spell.
local function CastButton(parent, size)
    local b = CreateFrame("Button", nil, parent, "SecureActionButtonTemplate")
    Style(b, size)
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    SecureHandlerSetFrameRef(b, "bar", bar)
    SecureHandlerWrapScript(b, "OnClick", bar, CAST_PRE, CAST_POST)
    Tooltip(b)
    -- remember the attempt (after the secure click) for the call animation
    b:HookScript("PostClick", function(self)
        local spell = self:GetAttribute("spell")
        if spell and ns.NoteAttempt then ns.NoteAttempt(spell) end
    end)
    b.timer = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.timer:SetFont(FONT, 11, "OUTLINE")
    b.timer:SetTextColor(0.55, 1, 0.75)
    b.timer:SetPoint("TOP", b, "TOP", 0, -2)
    -- key label in the same key plate style as the ring
    b.keycap = b:CreateTexture(nil, "OVERLAY", nil, 5)
    b.keycap:SetTexture(ns.Themes.MEDIA .. "KeyCap")
    b.keycap:SetPoint("CENTER", b, "TOPLEFT", 6, -3)
    b.keycap:Hide()
    b.hotkey = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.hotkey:SetFont(FONT, 10, "OUTLINE")
    b.hotkey:SetTextColor(1, 0.92, 0.7)
    b.hotkey:SetDrawLayer("OVERLAY", 6)
    b.hotkey:SetPoint("CENTER", b.keycap, "CENTER", 0, 0)
    b.rankLabel = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    b.rankLabel:SetPoint("BOTTOMRIGHT", -2, 2)
    spellButtons[#spellButtons + 1] = b
    return b
end

--- Sets what a casting button does. spell nil = locked (shown, never casts).
local function Assign(b, spell, spellID, icon, rank, locked)
    b:SetAttribute("type", (not locked and spell) and "spell" or nil)
    b:SetAttribute("spell", (not locked and spell) or nil)
    b.spellID = spellID
    b.rankText = rank and (L.RANK .. " " .. rank) or nil
    b.icon:SetTexture(icon)
    b.locked = locked and true or false
    b.icon:SetDesaturated(b.locked)
    b.icon:SetAlpha(locked and 0.5 or 1)
    b.rankLabel:SetText(rank or "")
    b:Show()
end

--- True for "secret" client values (in combat), see Client/Init.lua.
local function Secret(value)
    return issecretvalue ~= nil and issecretvalue(value) and true or false
end

--- Cooldown swipe of a spell. The duration object of the client may carry
--- secret values (in combat) and is handed to the cooldown frame unread.
local function ShowCooldown(cooldown, spellID)
    if C_Spell and C_Spell.GetSpellCooldownDuration and cooldown.SetCooldownFromDurationObject then
        local duration = C_Spell.GetSpellCooldownDuration(spellID)
        if duration then
            cooldown:SetCooldownFromDurationObject(duration)
        else
            cooldown:Clear()
        end
        return
    end
    local start, duration = 0, 0
    if C_Spell and C_Spell.GetSpellCooldown then
        local info = C_Spell.GetSpellCooldown(spellID)
        if info then start, duration = info.startTime, info.duration end
    elseif GetSpellCooldown then
        start, duration = GetSpellCooldown(spellID)
    end
    if Secret(start) or Secret(duration) then return end
    if start and duration and duration > 1.5 then
        cooldown:SetCooldown(start, duration)
    else
        cooldown:Clear()
    end
end

--- Usable / not enough mana (modern and legacy API).
local function SpellUsable(spellID)
    if C_Spell and C_Spell.IsSpellUsable then return C_Spell.IsSpellUsable(spellID) end
    if IsUsableSpell then return IsUsableSpell(spellID) end
    return true
end

-- shared with the shock bar (Client/Combat.lua)
Bar.ShowCooldown, Bar.SpellUsable = ShowCooldown, SpellUsable

--- Cooldowns and usability of all visible buttons.
function Bar.UpdateState()
    for _, b in ipairs(spellButtons) do
        if b:IsShown() and b.spellID and b:GetAttribute("type") then
            ShowCooldown(b.cooldown, b.spellID)
            local usable, noMana = SpellUsable(b.spellID)
            if Secret(usable) or Secret(noMana) then
                b.icon:SetVertexColor(1, 1, 1)
            elseif noMana then
                b.icon:SetVertexColor(0.5, 0.5, 1)
            elseif usable == false then
                b.icon:SetVertexColor(0.4, 0.4, 0.4)
            else
                b.icon:SetVertexColor(1, 1, 1)
            end
        end
    end
end

--- Key caps of "field 1".."field 8" on the buttons of the rows.
function Bar.UpdateHotkeys()
    for _, row in ipairs(rows) do
        for j, b in ipairs(row.buttons) do
            local key = j <= ns.Keys.FIELDS and GetBindingKey(ns.Keys.FieldAction(j))
            b.hotkey:SetText(key and ns.Keys.Short(key) or "")
            if key then
                b.keycap:SetSize(math.max(night and 14 or 16, b.hotkey:GetStringWidth() + (night and 6 or 8)), 14)
                b.keycap:Show()
            else
                b.keycap:Hide()
            end
        end
    end
end

--- Color of the remaining time.
local function TimerColor(far)
    if open then return far and FAR_RED or TIMER_WHITE end
    return far and FAR_COLOR or (night and TIMER_WHITE or TIMER_GREEN)
end

--- Remaining time of the standing totems (option "show totem duration").
function Bar.UpdateTimers()
    if not bar or not bar:IsShown() then return end
    local standing = ns.ActiveTotems()
    local active = ns.db.showTimers and standing or {}
    local now = GetTime()
    local paged = bar:GetAttribute("pager")
    for _, tile in ipairs(tiles) do
        local element = tile.elementKey
        local far = element and ns.TotemRange.IsFar(element) and standing[element] ~= nil
        tile.icon:SetDesaturated(far and true or false)
        tile.timer:SetTextColor(unpack(TimerColor(far)))
        tile.far:SetShown(compact and not open and far and true or false)
        tile.farPill:SetShown(compact and not open and far and true or false)
        if night then
            local isOpen = tile.key ~= nil and tile.key == bar:GetAttribute("open") and not bar:GetAttribute("pager")
            local up = element and standing[element] ~= nil
            local state = (far and "far") or (isOpen and "open") or ((compact and element and not up) and "none") or "ok"
            Rim(tile, ElementColor(element), state, isOpen or (up and not far))
            tile.label:SetTextColor(unpack(isOpen and RIM_OPEN or LABEL_NIGHT))
        end
        if tile.strip:IsShown() then
            local e = element and ns.Elements.Get(element)
            local c = far and FAR_COLOR or (e and e.color) or SET_STRIP
            tile.strip:SetColorTexture(c[1], c[2], c[3], 1)
        end
        if compact and element then
            -- compact: the tile shows the standing totem, dimmed without one
            local s = standing[element]
            tile.icon:SetTexture((s and s.icon) or tile.groupIcon)
            local v = s and 1 or 0.4
            tile.icon:SetVertexColor(v, v, v)
        end
        local a = element and active[element]
        local left = a and ns.Timers.Remaining(a.start, a.duration, now)
        if left then
            tile.timer:SetText(ns.Timers.Format(left))
            tile.timer:Show()
            if open then
                ShowDuration(tile, far and FAR_COLOR or ElementColor(element), a, left)
            elseif tile.cdStart ~= a.start then
                tile.cdStart = a.start
                tile.cooldown:SetCooldown(a.start, a.duration)
            end
        else
            tile.timer:Hide()
            if open then HideDuration(tile) end
        end
        -- the open styles show strip or arc instead of the swipe
        if tile.cdStart and (open or not left) then
            tile.cdStart = nil
            tile.cooldown:Clear()
        end
    end
    for _, row in ipairs(rows) do
        for _, b in ipairs(row.buttons) do
            local a = b.element and active[b.element]
            local left = a and b:IsShown() and ns.Timers.IsActive(active, b.element, b.totemName)
                and ns.Timers.Remaining(a.start, a.duration, now)
            local far = b.element and b:IsShown() and ns.TotemRange.IsFar(b.element)
                and ns.Timers.IsActive(standing, b.element, b.totemName)
            b.icon:SetDesaturated((b.locked or far) and true or false)
            b.timer:SetTextColor(unpack(TimerColor(far)))
            if open then b.hotkey:SetTextColor(unpack(far and FAR_RED or TIMER_WHITE)) end
            if night and b:IsShown() then
                -- one row ("4 of 8 placed"): totems that are not standing stay dim
                local up = b.element and ns.Timers.IsActive(standing, b.element, b.totemName)
                local idle = b.locked or (paged and b.element and not up)
                Rim(b, ElementColor(b.element), (far and "far") or (idle and "none") or "ok", up and not far)
                if not far then b.icon:SetDesaturated(b.locked and true or false) end
                b.icon:SetAlpha(idle and 0.55 or 1)
            elseif b.icon.SetAlpha then
                b.icon:SetAlpha(open and b.locked and 0.5 or 1)
            end
            if open then
                -- in a slot the time takes the place of the rank number
                b.rankLabel:SetShown(round or not left)
                if left then
                    ShowDuration(b, far and FAR_COLOR or ElementColor(b.element), a, left)
                else
                    HideDuration(b)
                end
            end
            if left then
                b.timer:SetText(ns.Timers.Format(left))
                b.timer:Show()
            else
                b.timer:Hide()
            end
        end
    end
end

-- Style -----------------------------------------------------------------------

--- Where the remaining time of a button stands in the open styles: at the
--- lower edge of a slot, below a round icon, left of it in the arc.
local function PlaceOpenTimer(b, isTile)
    b.timer:ClearAllPoints()
    b.timer:SetFont(FONT, 11, "OUTLINE")
    if not round then
        b.timer:SetPoint("BOTTOM", b, "BOTTOM", 0, 7)
    elseif isTile and place == "arc" then
        b.timer:SetPoint("RIGHT", b, "LEFT", -6, 0)
    else
        b.timer:SetPoint("TOP", b, "BOTTOM", 0, -3)
    end
end

--- Frame, icon shape, highlight and swipe of a button in an open style.
local function StyleOpenButton(b, isTile)
    HideDuration(b) -- strip and arc may have changed places
    b.normal:Hide()
    b.edge:Hide()
    b.rim:Hide()
    b.glow:Hide()
    ns.Skin.IconShape(b.icon, (mist and "mist") or (round and "round") or "slot")
    local k = round and 56 / 42 or 46 / 40
    b.frame:SetSize(b.size * k, b.size * k)
    b.frame:SetTexture(MEDIA .. ((mist and "IconRing-Mist") or (round and "IconRing-Native") or "SlotFrame"))
    b.frame:Show()
    local shape = MEDIA .. (round and "CircleMask" or "SlotShape")
    b:SetHighlightTexture(shape, "ADD")
    b:GetHighlightTexture():SetAlpha(0.22)
    b:SetPushedTexture(shape)
    local pushed = b:GetPushedTexture()
    if pushed then pushed:SetVertexColor(0, 0, 0, 0.4) end
    PlaceOpenTimer(b, isTile)
    if b.keycap then
        b.keycap:SetAlpha(0) -- plain key text, like the action bars
        b.hotkey:ClearAllPoints()
        b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", round and 2 or -3, round and 2 or -4)
        b.hotkey:SetTextColor(1, 1, 1)
    end
end

--- One button in the bronze look (action button frame, key plate) or the
--- dark look (1 px black frame, plain key text in the top right corner).
local function StyleButton(b, isTile)
    if b.cooldown.SetSwipeTexture then
        b.cooldown:SetSwipeTexture((round and MEDIA .. "CircleMask") or (open and MEDIA .. "SlotShape") or WHITE)
        b.cooldown:SetSwipeColor(0, 0, 0, open and 0.7 or 0.8)
    end
    if open then return StyleOpenButton(b, isTile) end
    b.frame:Hide()
    HideDuration(b)
    if b.rankLabel then b.rankLabel:Show() end
    b:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    b.normal:SetShown(not flat)
    b.edge:SetShown(flat and not night)
    ns.Skin.IconShape(b.icon, night and "rounded" or "square")
    b.rim:SetShown(night)
    if not night then b.glow:Hide() end
    Rim(b, nil, "ok", false)
    b:SetHighlightTexture(night and (MEDIA .. "TileSelect") or "Interface\\Buttons\\ButtonHilight-Square", "ADD")
    b:GetHighlightTexture():SetAlpha(1)
    if isTile then
        b.timer:ClearAllPoints()
        b.timer:SetFont(FONT, 13, "OUTLINE")
        b.timer:SetPoint("CENTER", b, "CENTER", 0, 0)
    end
    if b.timer and b.keycap then
        -- night: the remaining time sits in the middle, like on the tiles
        b.timer:ClearAllPoints()
        if night then
            b.timer:SetFont(FONT, 13, "OUTLINE")
            b.timer:SetPoint("CENTER", b, "CENTER", 0, 0)
        else
            b.timer:SetFont(FONT, 11, "OUTLINE")
            b.timer:SetPoint("TOP", b, "TOP", 0, -2)
        end
    end
    b.edge:SetColorTexture(unpack(night and not plain and NIGHT_LINE or night and NIGHT_PLAIN or { 0, 0, 0, 1 }))
    if b.keycap then
        b.keycap:SetAlpha((flat and not night) and 0 or 1)
        b.keycap:SetTexture(MEDIA .. (night and "KeyBadge" or "KeyCap"))
        b.keycap:ClearAllPoints()
        b.hotkey:ClearAllPoints()
        if night then
            -- key badge in the top right corner, white key text on it
            b.keycap:SetPoint("CENTER", b, "TOPRIGHT", -5, -5)
            b.hotkey:SetPoint("CENTER", b.keycap, "CENTER", 0, 0)
            b.hotkey:SetTextColor(1, 1, 1)
        elseif flat then
            b.keycap:SetPoint("CENTER", b, "TOPLEFT", 6, -3)
            b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
            b.hotkey:SetTextColor(unpack(night and { 1, 0.92, 0.75 } or { 0.92, 0.92, 0.92 }))
        else
            b.keycap:SetPoint("CENTER", b, "TOPLEFT", 6, -3)
            b.hotkey:SetPoint("CENTER", b.keycap, "CENTER", 0, 0)
            b.hotkey:SetTextColor(1, 0.92, 0.7)
        end
    end
end

--- Applies the style of the bar (ns.db.barStyle) to every part of it. Only
--- looks; sizes and places that differ in the open styles come from
--- SetContent, so a change between the two groups needs a rebuild.
function Bar.ApplyStyle()
    if not bar then return end
    local style = ns.db.barStyle
    local dark = style == "dark"
    night, native, mist = style == "night", style == "native", style == "mist"
    open = native or mist
    round = mist or (native and place ~= "row")
    flat = dark or night or open
    plain = (dark or night) and ns.db.plainDark and true or false
    -- no plate in the open styles and around an arc or beside the player frame
    RowFrame(bar, not open and place == "row")
    bar.shade:SetShown(mist and place == "row")
    local paged = bar:GetAttribute("pager")
    for _, row in ipairs(rows) do RowFrame(row, not paged and not open) end
    for _, b in ipairs(spellButtons) do StyleButton(b) end
    local text = night and LABEL_NIGHT or dark and { 0.85, 0.85, 0.85 } or mist and CREAM or { 1, 0.82, 0 }
    for _, tile in ipairs(tiles) do
        StyleButton(tile, true)
        tile.selected:SetTexture(round and (MEDIA .. "RoundSelect") or "Interface\\Buttons\\CheckButtonHilight")
        tile.label:SetTextColor(unpack(text))
        tile.selected:SetDesaturated(dark)
        tile.selected:SetShown(not night and not paged and tile.key ~= nil and tile.key == bar:GetAttribute("open"))
        tile.timer:SetTextColor(unpack(TimerColor(false)))
    end
    -- night: the Totemruf crest as handle, gold page arrows
    handle.mask:SetTexture(MEDIA .. (night and "Logo-Crest" or "Logo-Mask"))
    handle:SetHighlightTexture(MEDIA .. (night and "RoundGlow" or "Logo-MaskEyes"), "ADD")
    handle.waves:SetShown(not night and not bar.isVertical)
    local chevrons = night or open -- plain arrows instead of Blizzard's buttons
    for i, arrow in ipairs(strip.arrows) do
        local name = i == 1 and "Up" or "Down"
        if chevrons then
            arrow:SetNormalTexture(MEDIA .. "Arrow" .. name)
            arrow:SetPushedTexture(MEDIA .. "Arrow" .. name)
        else
            arrow:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Up")
            arrow:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Down")
        end
        local normal, pushed = arrow:GetNormalTexture(), arrow:GetPushedTexture()
        if normal then normal:SetVertexColor(unpack(mist and CREAM or chevrons and { 1, 0.86, 0.55 } or { 1, 1, 1 })) end
        if pushed then pushed:SetVertexColor(unpack(chevrons and { 0.7, 0.6, 0.4 } or { 1, 1, 1 })) end
    end
    for _, row in ipairs(rows) do row.label:SetTextColor(unpack(text)) end
    handle.mask:SetDesaturated(dark)
    handle.waves:SetDesaturated(dark)
    -- native separates with a gap only, mist with a thin light line
    local line = native and { 0, 0, 0, 0 } or mist and LINE_MIST or night and not plain and NIGHT_LINE or night and { 0.15, 0.18, 0.25, 1 } or dark and { 0.3, 0.3, 0.3, 1 } or { 0.80, 0.65, 0.35, 0.8 }
    bar.separator:SetColorTexture(unpack(line))
    bar.pageSeparator:SetColorTexture(line[1], line[2], line[3], open and line[4] or 0.5)
    for _, arrow in ipairs(strip.arrows) do
        for _, t in ipairs({ arrow:GetNormalTexture(), arrow:GetPushedTexture() }) do
            if t then t:SetDesaturated(dark) end
        end
    end
    strip.number:SetTextColor(unpack((dark or night or open) and { 0.92, 0.92, 0.92 } or { 1, 0.82, 0 }))
    Bar.UpdateTimers()
end

-- Creation ------------------------------------------------------------------

--- Creates the bar, its tiles, rows and the logo handle (once).
---@return table bar
function Bar.Create()
    if bar then return bar end
    bar = CreateFrame("Frame", "TotemrufBar", UIParent, CONTAINER)
    Backdrop(bar)
    bar:SetFrameStrata("MEDIUM")
    bar:SetClampedToScreen(true)
    bar:Hide()
    -- mist: a soft dark breath instead of a plate
    bar.shade = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
    bar.shade:SetTexture(MEDIA .. "SoftShade")
    bar.shade:SetPoint("TOPLEFT", -SHADE_X, SHADE_Y)
    bar.shade:SetPoint("BOTTOMRIGHT", SHADE_X, -SHADE_Y)
    bar.shade:Hide()

    -- Element tiles and utility spells live in "content" so the handle can collapse them.
    content = CreateFrame("Frame", nil, bar, "SecureHandlerBaseTemplate")
    content:SetAllPoints()

    -- Logo handle: mask with sound waves at the left end.
    handle = CreateFrame("Button", nil, bar, "SecureHandlerClickTemplate")
    handle:SetSize(HANDLE - 6, TILE + 6)
    handle:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD - 2, -PAD + 2)
    handle:RegisterForClicks("AnyUp")
    handle.mask = handle:CreateTexture(nil, "ARTWORK")
    handle.mask:SetSize(TILE + 4, TILE + 4)
    handle.mask:SetPoint("LEFT", -2, 0)
    handle.mask:SetTexture(ns.Themes.MEDIA .. "Logo-Mask")
    handle.waves = handle:CreateTexture(nil, "ARTWORK")
    handle.waves:SetSize(20, 20)
    handle.waves:SetPoint("LEFT", handle.mask, "RIGHT", -6, 0)
    handle.waves:SetTexture(ns.Themes.MEDIA .. "Waves")
    handle:SetHighlightTexture(ns.Themes.MEDIA .. "Logo-MaskEyes", "ADD")
    handle:GetHighlightTexture():ClearAllPoints()
    handle:GetHighlightTexture():SetAllPoints(handle.mask)
    handle:SetAttribute("_onclick", HANDLE_ONCLICK)
    SecureHandlerSetFrameRef(handle, "bar", bar)
    SecureHandlerSetFrameRef(handle, "content", content)
    SecureHandlerSetFrameRef(bar, "content", content) -- set keys unfold a collapsed bar
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() if editing then bar:StartMoving() end end)
    handle:SetScript("OnDragStop", function() bar:StopMovingOrSizing() end)
    handle:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine("Totemruf")
        GameTooltip:AddLine(L.BAR_HANDLE, 1, 1, 1)
        GameTooltip:Show()
    end)
    handle:HookScript("OnLeave", function() GameTooltip:Hide() end)

    -- Groups: the four elements (classic) or up to six sets (display "sets").
    for i = 1, MAX_GROUPS do
        local row = CreateFrame("Frame", nil, bar, CONTAINER)
        Backdrop(row)
        row:Hide()
        row.buttons, row.rankButtons = {}, {}
        row.label = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        row.label:SetPoint("BOTTOM", row, "BOTTOM", 0, PAD - 2)
        row.label:Hide()
        rows[i] = row
        SecureHandlerSetFrameRef(bar, "row" .. i, row)

        local tile = CreateFrame("Button", nil, content, "SecureHandlerClickTemplate")
        Style(tile, TILE)
        -- remaining time of the standing totem of this element (reverse swipe)
        tile.cooldown:SetReverse(true)
        if tile.cooldown.SetHideCountdownNumbers then tile.cooldown:SetHideCountdownNumbers(true) end
        tile.timer = tile:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        tile.timer:SetFont(FONT, 13, "OUTLINE")
        tile.timer:SetTextColor(0.55, 1, 0.75)
        tile.timer:SetPoint("CENTER", tile, "CENTER", 0, 0)
        tile:RegisterForClicks("AnyUp")
        tile:SetAttribute("_onclick", TILE_ONCLICK)
        -- bar gesture: hovering a tile while the key is held opens its row
        SecureHandlerWrapScript(tile, "OnEnter", tile, ns.SecureSnippets.BAR_TILE_ENTER)
        -- shift-click on a set tile: make it the active set (after the secure click)
        tile:HookScript("PostClick", function(self)
            if bar:GetAttribute("pager") then return end -- the page tile pages instead
            local index = IsShiftKeyDown() and self.key and tonumber(self.key:match("^set(%d+)$"))
            if index and ns.SetActiveSet then ns.SetActiveSet(index) end
        end)
        tile:HookScript("OnEnter", function(self)
            local paging = bar:GetAttribute("pager")
            if not paging and (self.label:IsShown() or not self.label:GetText() or self.label:GetText() == "") then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.label:GetText() or "")
            if paging then GameTooltip:AddLine(L.BAR_PAGE_TILE, 1, 1, 1) end
            GameTooltip:Show()
        end)
        tile:HookScript("OnLeave", function() GameTooltip:Hide() end)
        tile.label = tile:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tile.label:SetPoint("TOP", tile, "BOTTOM", 0, -2)
        -- compact: color strip below the tile, "too far" above it
        tile.strip = tile:CreateTexture(nil, "OVERLAY")
        tile.strip:SetPoint("TOPLEFT", tile, "BOTTOMLEFT", 2, -4)
        tile.strip:SetPoint("TOPRIGHT", tile, "BOTTOMRIGHT", -2, -4)
        tile.strip:SetHeight(3)
        tile.strip:Hide()
        tile.farPill = tile:CreateTexture(nil, "OVERLAY", nil, 6)
        tile.farPill:SetTexture(MEDIA .. "PillRed")
        tile.farPill:SetSize(48, 18)
        tile.farPill:SetPoint("BOTTOM", tile, "TOP", 0, 1)
        tile.farPill:Hide()
        tile.far = tile:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tile.far:SetDrawLayer("OVERLAY", 7)
        tile.far:SetFont(FONT, 10, "OUTLINE")
        tile.far:SetTextColor(1, 0.45, 0.38)
        tile.far:SetPoint("CENTER", tile.farPill, "CENTER", 0, 0)
        tile.far:SetText(L.BAR_TOO_FAR)
        tile.far:Hide()
        tile.selected = tile:CreateTexture(nil, "OVERLAY")
        tile.selected:SetTexture("Interface\\Buttons\\CheckButtonHilight")
        tile.selected:SetBlendMode("ADD")
        tile.selected:SetAllPoints()
        tile.selected:Hide()
        tiles[i] = tile
    end
    for i, tile in ipairs(tiles) do
        SecureHandlerSetFrameRef(tile, "bar", bar)
        for j, row in ipairs(rows) do SecureHandlerSetFrameRef(tile, "row" .. j, row) end
        SecureHandlerSetFrameRef(tile, "own", rows[i])
        SecureHandlerSetFrameRef(bar, "tile" .. i, tile)
        tile:SetAttribute("delta", 1) -- page tile: click forward, right click back
    end

    -- Page strip of the one-row bar: arrow up (next page), page number,
    -- arrow down (previous page), like Blizzard's action bar.
    strip = CreateFrame("Frame", nil, content)
    strip:SetSize(STRIP, TILE)
    strip.number = strip:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    strip.number:SetPoint("CENTER", strip, "LEFT", ARROW + 6, 0)
    strip.arrows = {}
    for _, def in ipairs({ { "Up", 1, "TOPLEFT", L.BAR_PAGE_NEXT }, { "Down", -1, "BOTTOMLEFT", L.BAR_PAGE_PREV } }) do
        local name, delta, point, tip = def[1], def[2], def[3], def[4]
        local b = CreateFrame("Button", nil, strip, "SecureHandlerClickTemplate")
        b:SetSize(ARROW, ARROW)
        b:SetPoint(point, strip, point, 0, 0)
        b:SetNormalTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Up")
        b:SetPushedTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-ScrollBar-Scroll" .. name .. "Button-Highlight", "ADD")
        b:RegisterForClicks("AnyUp")
        b:SetAttribute("delta", delta)
        b:SetAttribute("_onclick", ns.SecureSnippets.BAR_PAGE)
        SecureHandlerSetFrameRef(b, "bar", bar)
        b:HookScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(tip)
            GameTooltip:Show()
        end)
        b:HookScript("OnLeave", function() GameTooltip:Hide() end)
        strip.arrows[#strip.arrows + 1] = b
    end
    strip:Hide()

    bar.pageSeparator = content:CreateTexture(nil, "ARTWORK")
    bar.pageSeparator:SetColorTexture(0.80, 0.65, 0.35, 0.5)

    bar.separator = content:CreateTexture(nil, "ARTWORK")
    bar.separator:SetColorTexture(0.80, 0.65, 0.35, 0.8)
    bar.separator:SetSize(2, TILE)

    -- Selected tile follows the secure "open" attribute (polled, never hooked).
    watcher = CreateFrame("Frame")
    local lastOpen = false
    local elapsedSum = 0
    watcher:SetScript("OnUpdate", function(_, elapsed)
        elapsedSum = elapsedSum + (elapsed or 0)
        Bar.FadeStep(elapsed or 0)
        Bar.HoverStep(elapsed or 0)
        if elapsedSum >= 0.2 then
            elapsedSum = 0
            Bar.UpdateTimers()
        end
        local open = bar:GetAttribute("open")
        if open ~= lastOpen then
            lastOpen = open
            local paging = bar:GetAttribute("pager")
            for _, tile in ipairs(tiles) do tile.selected:SetShown(not night and not paging and tile.key == open) end
            Bar.UpdateTimers() -- night: the open tile lights its rim
        end
        local page = bar:GetAttribute("page")
        if page ~= strip.page then
            strip.page = page
            strip.number:SetText(page and tostring(page) or "")
        end
    end)
    return bar
end

--- Gives the paging controls (arrows, page tiles) what the set switch of
--- the keys "next/previous set" needs: with sets the page is the active set.
---@param header table secure ring header ("ring")
---@param activeButton table "active set" key button
---@param setButtons table[] set key buttons
function Bar.LinkPaging(header, activeButton, setButtons)
    Bar.Create()
    local controls = { unpack(strip.arrows) }
    for _, tile in ipairs(tiles) do controls[#controls + 1] = tile end
    for _, c in ipairs(controls) do
        SecureHandlerSetFrameRef(c, "ring", header)
        SecureHandlerSetFrameRef(c, "active", activeButton)
        for i, b in ipairs(setButtons) do SecureHandlerSetFrameRef(c, "set" .. i, b) end
    end
end

--- Shows page `index` of the one-row bar (out of combat).
---@param index integer
function Bar.ShowPage(index)
    if not bar or InCombatLockdown() or not bar:GetAttribute("pager") then return end
    local n = bar:GetAttribute("page-n") or 0
    if n < 1 then return end
    index = math.min(math.max(index or 1, 1), n)
    for i, row in ipairs(rows) do
        row:SetShown(i == index)
        row:SetAlpha(1)
        tiles[i]:SetShown(i == index)
    end
    bar:SetAttribute("open", tiles[index].key)
    bar:SetAttribute("open-prefix", tiles[index]:GetAttribute("prefix"))
    bar:SetAttribute("page", index)
end

--- True when the one-row bar ("pages") is active.
function Bar.IsPaged()
    return bar ~= nil and bar:GetAttribute("pager") and true or false
end

--- The bar frame (created on first use).
function Bar.GetFrame()
    return Bar.Create()
end

--- Anchor of the call animation: the logo handle, or the bar without one.
function Bar.GetHandle()
    return (handle and not handle:IsShown()) and bar or handle
end

--- Opens the row of group `index` and unfolds a collapsed bar (out of
--- combat, only while the bar is shown).
---@param index integer
function Bar.OpenRow(index)
    if bar and bar:GetAttribute("pager") then return Bar.ShowPage(index) end
    if not bar or InCombatLockdown() or not bar:IsShown() or not rows[index] or not tiles[index].key then return end
    for _, row in ipairs(rows) do row:Hide() end
    if not content:IsShown() and bar:GetAttribute("full-width") then
        content:Show()
        bar:SetSize(bar:GetAttribute("full-width"), bar:GetAttribute("full-height"))
    end
    rows[index]:Show()
    bar:SetAttribute("open", tiles[index].key)
    bar:SetAttribute("open-prefix", tiles[index]:GetAttribute("prefix"))
end

-- Content (out of combat only; called through Ring's deferral) ------------

--- Lays out the bar (out of combat).
---@param byElement table<string, TotemrufSlot[]> catalog slots
---@param utility TotemrufSlot[] utility spells
---@param showRanks boolean rank columns above the totems
---@param resolveIcon fun(spellID: integer): any
---@param sets table[]|nil resolved sets (display "sets"), nil = one group per element
function Bar.SetContent(byElement, utility, showRanks, resolveIcon, sets)
    Bar.Create()
    local gap = ns.Settings.ClampGap(ns.db.barGap)
    local theme = ns.Themes.Get("bar")
    local groups = {}
    if sets then
        for i, set in ipairs(sets) do
            local items = {}
            for _, slot in ipairs(set.slots) do
                if slot.status ~= "empty" then items[#items + 1] = slot end
            end
            groups[i] = { key = "set" .. i, prefix = "set-" .. i .. "-", label = set.name,
                icon = set.icon or (ns.Themes.MEDIA .. "Logo-Mask"), items = items }
        end
    else
        -- element tiles: the game icon of a totem or the drawn symbol (option "element pictures")
        local symbols = ns.Settings.ElementIcons(ns.db.elementIcons, "bar") == "symbol"
        for i, element in ipairs(ns.Elements.list) do
            local icon = symbols and theme.textures.elementIcons[element.key] or resolveIcon(element.iconSpell)
            groups[i] = { key = element.key, prefix = "totem-" .. element.key .. "-", element = element.key, label = L[element.labelKey],
                icon = icon, items = byElement[element.key] or {}, ranks = true }
        end
    end
    Bar.groups = groups

    -- Layout "pages": one page (tile + totem row) at a time, see the header.
    local paged = ns.db.barLayout == "pages" and #groups > 0
    compact = ns.db.barLayout == "compact"
    place = Looks.BarPlace(ns.db)
    local isOpen, isMist = Looks.IsOpen(ns.db.barStyle), ns.db.barStyle == "mist"
    local isRound = isMist or (isOpen and place ~= "row")
    -- without a plate the bar needs no margin
    local pad = (isOpen or place ~= "row") and 3 or PAD
    -- compact: hovering a tile opens its row (BAR_TILE_ENTER)
    bar:SetAttribute("hover-open", compact or nil)
    bar:SetAttribute("pager", paged or nil)
    bar:SetAttribute("page-sets", (paged and sets) and true or nil)
    bar:SetAttribute("page-n", #groups)
    if not paged then bar:SetAttribute("page", nil) end

    -- Orientation: "along" runs left to right (horizontal) or top to bottom
    -- (vertical); Place puts a TILE-sized button at position `along`.
    local vertical = ns.db.barOrientation == "vertical" and place == "row"
    bar.isVertical = vertical
    -- round icons need room for their frames, in a column also for the time below
    if isRound then gap = math.max(gap, vertical and 18 or 12) end
    -- without the logo the bar starts with its first tile and cannot collapse
    local logo = ns.db.barLogo ~= false and not isOpen and place == "row"
    local handleLen = (not logo and 0) or (vertical and (TILE + 6)) or HANDLE
    handle:SetShown(logo)
    if not logo and not content:IsShown() then content:Show() end
    local function Place(frame, along)
        frame:ClearAllPoints()
        if vertical then
            frame:SetPoint("TOPLEFT", bar, "TOPLEFT", pad, -along)
        else
            frame:SetPoint("TOPLEFT", bar, "TOPLEFT", along, -pad)
        end
    end
    handle:ClearAllPoints()
    if vertical then
        handle:SetSize(TILE + 6, TILE + 6)
        handle:SetPoint("TOPLEFT", bar, "TOPLEFT", pad - 3, -pad + 2)
        handle.mask:ClearAllPoints()
        handle.mask:SetPoint("CENTER")
        handle.waves:Hide()
    else
        handle:SetSize(HANDLE - 6, TILE + 6)
        handle:SetPoint("TOPLEFT", bar, "TOPLEFT", pad - 2, -pad + 2)
        handle.mask:ClearAllPoints()
        handle.mask:SetPoint("LEFT", -2, 0)
        handle.waves:Show()
    end
    -- names: below the tiles (horizontal) or below the totems of the open row (vertical)
    local function NameShown(group)
        if compact or isOpen then return false end -- color strip / tooltip instead of names
        return group and (group.element ~= nil or ns.db.barSetNames ~= false)
    end

    local x = pad + handleLen
    if paged then
        -- page strip (arrows + number), then all page tiles on one spot
        Place(strip, x)
        if vertical then
            strip:ClearAllPoints()
            strip:SetPoint("TOPLEFT", bar, "TOPLEFT", pad + (TILE - STRIP) / 2, -x)
        end
        strip:Show()
        x = x + (vertical and TILE or STRIP) + gap
    else
        strip:Hide()
    end
    local pageNames = false
    local line = {} -- tiles and utility buttons in order, for the arc
    for i, tile in ipairs(tiles) do
        local group = groups[i]
        if group then
            Place(tile, x)
            tile:SetAttribute("group", group.key)
            tile:SetAttribute("prefix", group.prefix)
            tile:SetAttribute("_onclick", paged and ns.SecureSnippets.BAR_PAGE or TILE_ONCLICK)
            tile.key, tile.elementKey = group.key, group.element
            tile.groupIcon = group.icon
            tile.icon:SetTexture(group.icon)
            tile.icon:SetVertexColor(1, 1, 1)
            tile.strip:SetShown(compact and not isOpen)
            line[#line + 1] = tile
            tile.label:SetText(group.label)
            tile.isSet = group.element == nil
            -- the page tile carries its name below it in both orientations
            tile.label:SetShown((paged or not vertical) and NameShown(group) and true or false)
            if NameShown(group) then pageNames = true end
            tile.along = x
            tile:Show()
            if not paged then x = x + TILE + gap end
        else
            tile.key, tile.elementKey = nil, nil
            tile:Hide()
        end
    end
    -- one-row bar: the totem area is as long as the longest page (fixed width)
    local rowStart
    if paged then
        x = x + TILE + gap + ((vertical and pageNames) and LABEL or 0)
        bar.pageSeparator:ClearAllPoints()
        if vertical then
            bar.pageSeparator:SetSize(TILE, 1)
            bar.pageSeparator:SetPoint("TOPLEFT", bar, "TOPLEFT", pad, -(x + 2))
        else
            bar.pageSeparator:SetSize(1, TILE)
            bar.pageSeparator:SetPoint("TOPLEFT", bar, "TOPLEFT", x + 2, -pad)
        end
        bar.pageSeparator:Show()
        x = x + gap + 4
        rowStart = x
        local longest = 1
        for _, group in ipairs(groups) do longest = math.max(longest, #group.items) end
        x = x + longest * (TILE + gap)
    else
        bar.pageSeparator:Hide()
    end

    local readyUtility = {}
    for _, u in ipairs(utility or {}) do
        local cfg = ns.db.utility[u.key]
        if u.status == "ready" and (not cfg or cfg.bar ~= false) then readyUtility[#readyUtility + 1] = u end
    end
    if #readyUtility > 0 then
        bar.separator:ClearAllPoints()
        if vertical then
            bar.separator:SetSize(TILE, 2)
            bar.separator:SetPoint("TOPLEFT", bar, "TOPLEFT", pad, -(x + 2))
        else
            bar.separator:SetSize(2, TILE)
            bar.separator:SetPoint("TOPLEFT", bar, "TOPLEFT", x + 2, -pad)
        end
        bar.separator:SetShown(place ~= "arc")
        x = x + gap + (isOpen and 10 or 6)
    else
        bar.separator:Hide()
    end
    for i, u in ipairs(readyUtility) do
        local b = utilityButtons[i] or CastButton(content, TILE)
        utilityButtons[i] = b
        Place(b, x)
        line[#line + 1] = b
        Assign(b, u.name, u.spellID, u.icon, nil, false)
        x = x + TILE + gap
    end
    for i = #readyUtility + 1, #utilityButtons do utilityButtons[i]:Hide() end
    -- utility buttons the bar gesture may place (refs "cast1".. on the bar)
    for i, b in ipairs(utilityButtons) do SecureHandlerSetFrameRef(bar, "cast" .. i, b) end
    bar:SetAttribute("cast-n", #utilityButtons)
    local fullLength = x - gap + pad
    local fullW, fullH, smallW, smallH
    if vertical then
        fullW, fullH = pad + TILE + pad, fullLength
        smallW, smallH = fullW, logo and (pad + handleLen) or fullH
    else
        -- without names below the tiles (sets, option off) the bar is lower
        -- round icons carry the remaining time below them
        local labels = not compact and not isOpen and (not sets or ns.db.barSetNames ~= false)
        fullW, fullH = fullLength, pad + TILE + ((labels or isRound) and LABEL or 0) + pad
        smallW, smallH = logo and (pad + HANDLE) or fullW, fullH
    end
    if place == "arc" then
        local points, w, h = ns.Geometry.ArcPoints(#line, TILE + math.max(gap, 6) + 6, BAR_ARC_RADIUS, "left")
        for i, frame in ipairs(line) do
            frame:ClearAllPoints()
            frame:SetPoint("CENTER", bar, "CENTER", points[i].x, points[i].y)
        end
        fullW, fullH = w + TILE + 2 * pad, h + TILE + 2 * pad
        smallW, smallH = fullW, fullH
    end
    bar:SetAttribute("full-width", fullW)
    bar:SetAttribute("full-height", fullH)
    bar:SetAttribute("collapsed-width", smallW)
    bar:SetAttribute("collapsed-height", smallH)
    if content:IsShown() then bar:SetSize(fullW, fullH) else bar:SetSize(smallW, smallH) end

    -- Totem rows: above the bar, centered over their tile where possible
    -- (horizontal), or beside their tile (vertical, name below the totems).
    local leftSide = vertical and ns.db.barRowSide == "left"
    local rowPad = isOpen and 3 or PAD -- rows keep their plate where the bar has none
    for i, row in ipairs(rows) do
        local group = groups[i]
        local list = group and group.items or {}
        local maxRanks = 0
        -- one-row bar: the row lives in the (foldable) content, without a frame
        row:SetParent(paged and content or bar)
        RowFrame(row, not paged and not isOpen)
        local below = place == "player" -- the row opens below the tiles, its ranks downwards
        local rowName = vertical and not paged and NameShown(group)
        local bottom = rowPad + (rowName and LABEL or isRound and not paged and LABEL or 0)
        row.label:SetText(group and group.label or "")
        row.label:SetShown(rowName and true or false)
        for j, slot in ipairs(list) do
            local b = row.buttons[j] or CastButton(row, TILE)
            row.buttons[j] = b
            b:ClearAllPoints()
            if paged and vertical then
                b:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -(j - 1) * (TILE + gap))
            elseif paged then
                b:SetPoint("TOPLEFT", row, "TOPLEFT", (j - 1) * (TILE + gap), 0)
            elseif below then
                b:SetPoint("TOPLEFT", row, "TOPLEFT", rowPad + (j - 1) * (TILE + gap), -rowPad)
            else
                b:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", rowPad + (j - 1) * (TILE + gap), bottom)
            end
            Assign(b, slot.spell or slot.name, slot.spellID, slot.icon, slot.rankLabel, slot.status ~= "ready")
            b.totemName, b.element = slot.name, slot.element
            b.field = j

            -- Rank column above the totem (option "show all ranks").
            local ranks = (showRanks and group.ranks and slot.status == "ready" and slot.ranks) or {}
            row.rankButtons[j] = row.rankButtons[j] or {}
            local column = row.rankButtons[j]
            for k = 1, math.min(#ranks, MAX_RANKS) do
                local rb = column[k] or CastButton(row, SMALL)
                column[k] = rb
                rb:ClearAllPoints()
                if paged and vertical then
                    -- a column bar has no room above: the ranks run to the side
                    rb:SetPoint("LEFT", b, "RIGHT", math.max(gap, 4) + (k - 1) * (SMALL + 4), 0)
                elseif below then
                    rb:SetPoint("TOP", b, "BOTTOM", 0, -math.max(gap, 4) - (isRound and LABEL or 0) - (k - 1) * (SMALL + 4))
                else
                    rb:SetPoint("BOTTOM", b, "TOP", 0, math.max(gap, 4) + (k - 1) * (SMALL + 4))
                end
                Assign(rb, ranks[k].spell, ranks[k].spellID, slot.icon, ranks[k].label, false)
            end
            for k = math.min(#ranks, MAX_RANKS) + 1, #column do column[k]:Hide() end
            maxRanks = math.max(maxRanks, math.min(#ranks, MAX_RANKS))
        end
        for j = #list + 1, #row.buttons do
            row.buttons[j]:Hide()
            for _, rb in ipairs(row.rankButtons[j] or {}) do rb:Hide() end
        end
        -- every cast button of the row (totems and ranks) for the bar gesture
        local casts = 0
        for j, b in ipairs(row.buttons) do
            casts = casts + 1
            SecureHandlerSetFrameRef(row, "cast" .. casts, b)
            for _, rb in ipairs(row.rankButtons[j] or {}) do
                casts = casts + 1
                SecureHandlerSetFrameRef(row, "cast" .. casts, rb)
            end
        end
        row:SetAttribute("cast-n", casts)
        local width = rowPad * 2 + math.max(1, #list) * (TILE + gap) - gap
        local height = rowPad + bottom + TILE + (maxRanks > 0 and (math.max(gap, 4) + maxRanks * (SMALL + 4)) or 0)
        row:SetSize(width, height)
        row:ClearAllPoints()
        if paged then
            -- inside the bar, after the page tile
            local length = math.max(1, #list) * (TILE + gap) - gap
            if vertical then
                row:SetSize(TILE, length)
                row:SetPoint("TOPLEFT", bar, "TOPLEFT", pad, -rowStart)
            else
                row:SetSize(length, TILE)
                row:SetPoint("TOPLEFT", bar, "TOPLEFT", rowStart, -pad)
            end
        elseif place == "arc" and tiles[i].key then
            -- away from the character, past the remaining time
            row:SetPoint("BOTTOMRIGHT", tiles[i], "BOTTOMLEFT", -ARC_TIME, -bottom)
        elseif below then
            row:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", pad - rowPad, -4)
        elseif vertical then
            -- the totems line up with their tile; ranks grow upwards, the name sits below
            local tileBottom = pad + handleLen + (i - 1) * (TILE + gap) + TILE
            local y = -(tileBottom + bottom)
            if leftSide then
                row:SetPoint("BOTTOMRIGHT", bar, "TOPLEFT", -2, y)
            else
                row:SetPoint("BOTTOMLEFT", bar, "TOPRIGHT", 2, y)
            end
        else
            local offset = math.max(0, pad + handleLen + (i - 1) * (TILE + gap) + TILE / 2 - width / 2)
            row:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", offset, 2)
        end
    end
    if paged then
        -- sets: the page is the active set; elements: keep the page shown
        local page = sets and (ns.charDB.activeSet or 0) or (bar:GetAttribute("page") or 1)
        if page < 1 then page = 1 end
        Bar.ShowPage(page)
    end
    Bar.ApplyStyle()
    Bar.UpdateState()
    Bar.UpdateHotkeys()
    -- a docked bar hangs at its upper left corner: the new size moves its center
    if place == "player" and not editing then
        Bar.ApplyPosition(ns.db.position.x, ns.db.position.y)
    end
end

-- Visibility, position, edit mode (out of combat) -------------------------

--- Visibility (bar design active, always show) and reset of open rows;
--- with "keep open" an open row stays open.
---@param isActive boolean
---@param isPersistent boolean
function Bar.Configure(isActive, isPersistent)
    Bar.Create()
    local wasOpen = bar:GetAttribute("open")
    active, persistent = isActive, isPersistent
    bar:SetAttribute("persistent", isPersistent and true or nil)
    bar:SetAttribute("keep-row", rowMode ~= "close" or nil)
    for _, row in ipairs(rows) do
        row:Hide()
        row:SetAlpha(1)
    end
    bar:SetAttribute("open", nil)
    bar:SetAttribute("open-prefix", nil)
    content:Show()
    if bar:GetAttribute("full-width") then
        bar:SetSize(bar:GetAttribute("full-width"), bar:GetAttribute("full-height") or bar:GetHeight())
    end
    bar:SetShown(isActive and isPersistent)
    if bar:GetAttribute("pager") then
        Bar.ShowPage(bar:GetAttribute("page") or 1)
        return
    end
    -- "keep open": a row that was open stays open (e.g. settings applied after a fight)
    if rowMode == "keep" and wasOpen then
        for i, tile in ipairs(tiles) do
            if tile.key == wasOpen then Bar.OpenRow(i) end
        end
    end
end

--- True when the bar design is active.
function Bar.IsActive() return active end

--- Totem row after placing a totem: "close" | "fade" | "keep". The secure
--- part keeps the row open ("keep-row"); fading happens in FadeStep.
---@param value string
function Bar.SetRowMode(value)
    rowMode = value or "close"
    idle = 0
    if not bar then return end
    if not InCombatLockdown() then bar:SetAttribute("keep-row", rowMode ~= "close" or nil) end
    for _, row in ipairs(rows) do row:SetAlpha(1) end
end

--- Restarts the fade wait (a totem was just placed).
function Bar.Touch()
    idle = 0
end

--- Closes the open row (out of combat); the bar hides too unless "always show".
local function CloseRows()
    for _, row in ipairs(rows) do
        row:Hide()
        row:SetAlpha(1)
    end
    bar:SetAttribute("open", nil)
    bar:SetAttribute("open-prefix", nil)
    if not persistent and not editing then bar:Hide() end
end

-- "fade": an open row waits FADE_AFTER seconds without the mouse over the bar
-- and without a cast, then fades out and closes. In combat a secure row may
-- not close: it only turns faint and closes after the fight.
-- "on mouseover": the bar (with an open row) is invisible until the mouse
-- is over it; edit mode keeps it visible. SetAlpha is allowed in combat.
local HOVER_GRACE = 0.8 -- seconds away before the bar fades (mouseover mode)
local hoverAway = 0
local COMPACT_GRACE = 0.6 -- compact: seconds away before an open row closes
local compactAway = 0

--- Compact: a row opened by hovering closes shortly after the mouse left
--- bar and row - out of combat only (secure rows), and not with "keep open".
---@param elapsed number
function Bar.CompactStep(elapsed)
    if not compact or rowMode == "keep" or editing or not bar:GetAttribute("open") then
        compactAway = 0
        return
    end
    local over = bar:IsMouseOver()
    for _, row in ipairs(rows) do
        if row:IsShown() and row:IsMouseOver() then over = true end
    end
    if over or bar:GetAttribute("gesture") then
        compactAway = 0
        return
    end
    compactAway = compactAway + elapsed
    if compactAway > COMPACT_GRACE and not InCombatLockdown() then
        compactAway = 0
        for _, row in ipairs(rows) do row:Hide() end
        bar:SetAttribute("open", nil)
        bar:SetAttribute("open-prefix", nil)
    end
end
--- Mouseover mode: the bar (with an open row) fades out when the mouse is
--- over neither and comes back with it. SetAlpha is allowed in combat.
---@param elapsed number
function Bar.HoverStep(elapsed)
    if not bar or not bar:IsShown() then return end
    Bar.CompactStep(elapsed)
    local target = 1
    if persistent and ns.db.barHover and not editing then
        -- bar and its open totem row (a child of the bar) fade together when
        -- the mouse is over neither, and come back together with it
        local over = bar:IsMouseOver()
        for _, row in ipairs(rows) do
            if row:IsShown() and row:IsMouseOver() then over = true end
        end
        if over then
            hoverAway = 0
        else
            hoverAway = hoverAway + elapsed
            if hoverAway > HOVER_GRACE then target = 0 end
        end
    end
    local alpha = bar:GetAlpha() or 1
    if alpha ~= target then
        local step = elapsed * (target > alpha and 8 or 3)
        if alpha < target then alpha = math.min(target, alpha + step) else alpha = math.max(target, alpha - step) end
        bar:SetAlpha(alpha)
    end
end

--- "Fade": an open row waits FADE_AFTER seconds without the mouse and
--- without a cast, then fades out and closes. In combat a secure row may
--- not close: it only turns faint and closes after the fight.
---@param elapsed number
function Bar.FadeStep(elapsed)
    if rowMode ~= "fade" or not bar:IsShown() or editing or bar:GetAttribute("pager") then return end
    local open = bar:GetAttribute("open")
    if not open then
        idle = 0
        return
    end
    local over = bar:IsMouseOver()
    for _, row in ipairs(rows) do
        if row:IsShown() and row:IsMouseOver() then over = true end
    end
    if over then idle = 0 else idle = idle + elapsed end
    local target = 1
    if idle > FADE_AFTER then
        target = InCombatLockdown() and FADED_ALPHA or 0
    end
    for _, row in ipairs(rows) do
        if row:IsShown() then
            local alpha = row:GetAlpha() or 1
            if alpha ~= target then
                local step = elapsed * 2
                if alpha < target then alpha = math.min(target, alpha + step * 3) else alpha = math.max(target, alpha - step) end
                row:SetAlpha(alpha)
            end
            if alpha <= 0 and not InCombatLockdown() then
                CloseRows()
                idle = 0
                return
            end
        end
    end
end

--- Size and position of the bar. The compact bar has places of its own: the
--- arc beside the character and the player frame.
---@param x number offset from the screen center
---@param y number
function Bar.ApplyPosition(x, y)
    Bar.Create()
    local scale = ns.Settings.ClampBarScale(ns.db.barScale)
    bar:SetScale(scale)
    bar:ClearAllPoints()
    local where = Looks.BarPlace(ns.db)
    if where == "arc" then
        x, y = ns.db.barArcPosition.x, ns.db.barArcPosition.y
    end
    local rect = where == "player" and ns.Dock.Rect("player")
    if rect and bar:GetAttribute("full-width") then
        local width, height = bar:GetAttribute("full-width") * scale, bar:GetAttribute("full-height") * scale
        local cx, cy = Looks.DockCenter("bar", "player", rect, width, height, ns.CombatUI.DockedHeight())
        local o = ns.db.barDockOffset
        bar:SetPoint("CENTER", UIParent, "BOTTOMLEFT", (cx + o.x) / scale, (cy + o.y) / scale)
        return
    end
    bar:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
end

--- Offset of the bar center from the screen center.
---@return number x
---@return number y
function Bar.Offset()
    local scale = bar:GetScale()
    local cx, cy = bar:GetCenter()
    return cx * scale - UIParent:GetWidth() / 2, cy * scale - UIParent:GetHeight() / 2
end

local editStart -- offset of the bar when the edit mode began

--- Saves a dragged position where the place of the bar keeps it: the arc has
--- a position of its own, at the player frame the distance dragged counts.
---@param x number offset from the screen center
---@param y number
---@return boolean saved false = the common position of ring and bar is meant
function Bar.SavePosition(x, y)
    local where = Looks.BarPlace(ns.db)
    if where == "arc" then
        ns.db.barArcPosition = { x = math.floor(x + 0.5), y = math.floor(y + 0.5) }
        return true
    elseif where == "player" and editStart and ns.Dock.Rect("player") then
        local o = ns.db.barDockOffset
        ns.db.barDockOffset = { x = math.floor(o.x + x - editStart.x + 0.5), y = math.floor(o.y + y - editStart.y + 0.5) }
        return true
    end
    return false
end

--- Preview: simply shows the bar (out of combat).
---@param on boolean
---@return boolean ok
function Bar.SetPreview(on)
    if InCombatLockdown() then return false end
    bar:SetShown(on or (active and persistent))
    return true
end

--- True while the bar is shown only as a preview.
function Bar.IsPreview()
    return bar and bar:IsShown() and not persistent
end

local dashes
--- Dashed frame around the bar in edit mode (created on first use).
local function Dashes()
    if dashes then return dashes end
    dashes = {}
    local function Side(file, l, r, t, b)
        local tex = bar:CreateTexture(nil, "OVERLAY")
        tex:SetTexture(ns.Themes.MEDIA .. file, "REPEAT", "REPEAT")
        tex:SetTexCoord(l, r, t, b)
        dashes[#dashes + 1] = tex
        return tex
    end
    local top = Side("Dash", 0, 20, 0, 1)
    top:SetPoint("BOTTOMLEFT", bar, "TOPLEFT", -6, 4); top:SetPoint("BOTTOMRIGHT", bar, "TOPRIGHT", 6, 4); top:SetHeight(2)
    local bottom = Side("Dash", 0, 20, 0, 1)
    bottom:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", -6, -4); bottom:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 6, -4); bottom:SetHeight(2)
    local left = Side("DashV", 0, 1, 0, 4)
    left:SetPoint("TOPRIGHT", bar, "TOPLEFT", -4, 6); left:SetPoint("BOTTOMRIGHT", bar, "BOTTOMLEFT", -4, -6); left:SetWidth(2)
    local right = Side("DashV", 0, 1, 0, 4)
    right:SetPoint("TOPLEFT", bar, "TOPRIGHT", 4, 6); right:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", 4, -6); right:SetWidth(2)
    return dashes
end

--- True in edit mode.
function Bar.IsEditing() return editing end

--- Edit mode: the bar can be dragged. Out of combat only.
---@param on boolean
---@return boolean ok
function Bar.SetEditMode(on)
    if InCombatLockdown() then return false end
    editing = on and true or false
    if editing then
        local x, y = Bar.Offset()
        editStart = { x = x, y = y }
    end
    for _, t in ipairs(Dashes()) do t:SetShown(editing) end
    bar:SetMovable(editing)
    bar:EnableMouse(editing)
    if editing then
        bar:RegisterForDrag("LeftButton")
        bar:SetScript("OnDragStart", bar.StartMoving)
        bar:SetScript("OnDragStop", bar.StopMovingOrSizing)
        bar:Show()
    else
        bar:SetScript("OnDragStart", nil)
        bar:SetScript("OnDragStop", nil)
        bar:SetShown(active and persistent)
    end
    return true
end
