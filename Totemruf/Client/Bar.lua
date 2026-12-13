-- Client/Bar.lua
-- The bar design: a row (or column) of element/set tiles plus utility
-- spells; clicking a tile opens the totem row of that group beside it.
-- Layout "pages" (one-row bar): only one group is shown at a time - its tile
-- and its totem row inside the bar - and a Blizzard-style page strip
-- (up/down arrows, page number) or the tile itself switches the page.
--
-- Everything that casts or opens is a secure button, so the bar also works in
-- combat. Blizzard look: spell icons, action button frames, cooldown swipes
-- and spell tooltips. Layout options: size, spacing, orientation, side of the
-- rows, set names, logo. Row behavior after placing: close / fade / keep open.
local _, ns = ...

local Bar = {}
ns.Bar = Bar

local L = ns.L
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

-- Restricted code ------------------------------------------------------------

--- Tile click (secure): toggles its totem row, closes the others.
local TILE_ONCLICK = [=[
local bar = self:GetFrameRef("bar")
local key = self:GetAttribute("group")
local open = bar:GetAttribute("open")
for i = 1, 6 do
    local row = self:GetFrameRef("row" .. i)
    if row then row:Hide() end
end
if open == key then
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

local flat, plain = false, false -- style "dark", without borders (Bar.ApplyStyle)
local WHITE = "Interface\\Buttons\\WHITE8X8"

--- Background and border: dark with a gold tooltip border (bronze style)
--- or near-black with a thin grey edge (dark style).
local function Backdrop(frame)
    if not frame.SetBackdrop then return end
    if flat then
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

--- Shows or hides the backdrop of a row (the one-row bar draws its rows
--- without a frame of their own).
local function RowFrame(frame, shown)
    if not frame.SetBackdrop then return end
    if shown then
        Backdrop(frame)
    else
        frame:SetBackdropColor(0, 0, 0, 0)
        frame:SetBackdropBorderColor(0, 0, 0, 0)
    end
end

--- Blizzard action button look (icon, frame, cooldown, hotkey text).
local function Style(button, size)
    button:SetSize(size, size)
    button.icon = button:CreateTexture(nil, "BACKGROUND")
    button.icon:SetAllPoints()
    button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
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
    b.icon:SetDesaturated(locked and true or false)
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
                b.keycap:SetSize(math.max(16, b.hotkey:GetStringWidth() + 8), 14)
                b.keycap:Show()
            else
                b.keycap:Hide()
            end
        end
    end
end

--- Remaining time of the standing totems (option "show totem duration").
function Bar.UpdateTimers()
    if not bar or not bar:IsShown() then return end
    local active = ns.db.showTimers and ns.ActiveTotems() or {}
    local now = GetTime()
    for _, tile in ipairs(tiles) do
        local a = tile.elementKey and active[tile.elementKey]
        local left = a and ns.Timers.Remaining(a.start, a.duration, now)
        if left then
            tile.timer:SetText(ns.Timers.Format(left))
            tile.timer:Show()
            if tile.cdStart ~= a.start then
                tile.cdStart = a.start
                tile.cooldown:SetCooldown(a.start, a.duration)
            end
        else
            tile.timer:Hide()
            if tile.cdStart then
                tile.cdStart = nil
                tile.cooldown:Clear()
            end
        end
    end
    for _, row in ipairs(rows) do
        for _, b in ipairs(row.buttons) do
            local a = b.element and active[b.element]
            local left = a and b:IsShown() and ns.Timers.IsActive(active, b.element, b.totemName)
                and ns.Timers.Remaining(a.start, a.duration, now)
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

--- One button in the bronze look (action button frame, key plate) or the
--- dark look (1 px black frame, plain key text in the top right corner).
local function StyleButton(b)
    b.normal:SetShown(not flat)
    b.edge:SetShown(flat)
    if b.keycap then
        b.keycap:SetAlpha(flat and 0 or 1)
        b.hotkey:ClearAllPoints()
        if flat then
            b.hotkey:SetPoint("TOPRIGHT", b, "TOPRIGHT", -2, -2)
            b.hotkey:SetTextColor(0.92, 0.92, 0.92)
        else
            b.hotkey:SetPoint("CENTER", b.keycap, "CENTER", 0, 0)
            b.hotkey:SetTextColor(1, 0.92, 0.7)
        end
    end
end

--- Applies the style of ring and bar ("bronze" | "dark", ns.db.style) to
--- every part of the bar. Only looks: allowed in combat as well.
function Bar.ApplyStyle()
    if not bar then return end
    flat = ns.db.style == "dark"
    plain = flat and ns.db.plainDark and true or false
    Backdrop(bar)
    local paged = bar:GetAttribute("pager")
    for _, row in ipairs(rows) do RowFrame(row, not paged) end
    for _, b in ipairs(spellButtons) do StyleButton(b) end
    local text = flat and { 0.85, 0.85, 0.85 } or { 1, 0.82, 0 }
    for _, tile in ipairs(tiles) do
        StyleButton(tile)
        tile.label:SetTextColor(unpack(text))
        tile.selected:SetDesaturated(flat)
    end
    for _, row in ipairs(rows) do row.label:SetTextColor(unpack(text)) end
    handle.mask:SetDesaturated(flat)
    handle.waves:SetDesaturated(flat)
    local line = flat and { 0.3, 0.3, 0.3, 1 } or { 0.80, 0.65, 0.35, 0.8 }
    bar.separator:SetColorTexture(unpack(line))
    bar.pageSeparator:SetColorTexture(line[1], line[2], line[3], 0.5)
    for _, arrow in ipairs(strip.arrows) do
        for _, t in ipairs({ arrow:GetNormalTexture(), arrow:GetPushedTexture() }) do
            if t then t:SetDesaturated(flat) end
        end
    end
    strip.number:SetTextColor(unpack(flat and { 0.9, 0.9, 0.9 } or { 1, 0.82, 0 }))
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
            for _, tile in ipairs(tiles) do tile.selected:SetShown(not paging and tile.key == open) end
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

--- The logo handle (anchor of the call animation).
function Bar.GetHandle()
    return handle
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
        for i, element in ipairs(ns.Elements.list) do
            groups[i] = { key = element.key, prefix = "totem-" .. element.key .. "-", element = element.key, label = L[element.labelKey],
                icon = resolveIcon(theme.elementIconSpells[element.key]), items = byElement[element.key] or {}, ranks = true }
        end
    end
    Bar.groups = groups

    -- Layout "pages": one page (tile + totem row) at a time, see the header.
    local paged = ns.db.barLayout == "pages" and #groups > 0
    bar:SetAttribute("pager", paged or nil)
    bar:SetAttribute("page-sets", (paged and sets) and true or nil)
    bar:SetAttribute("page-n", #groups)
    if not paged then bar:SetAttribute("page", nil) end

    -- Orientation: "along" runs left to right (horizontal) or top to bottom
    -- (vertical); Place puts a TILE-sized button at position `along`.
    local vertical = ns.db.barOrientation == "vertical"
    -- without the logo the bar starts with its first tile and cannot collapse
    local logo = ns.db.barLogo ~= false
    local handleLen = (not logo and 0) or (vertical and (TILE + 6)) or HANDLE
    handle:SetShown(logo)
    if not logo and not content:IsShown() then content:Show() end
    local function Place(frame, along)
        frame:ClearAllPoints()
        if vertical then
            frame:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD, -along)
        else
            frame:SetPoint("TOPLEFT", bar, "TOPLEFT", along, -PAD)
        end
    end
    handle:ClearAllPoints()
    if vertical then
        handle:SetSize(TILE + 6, TILE + 6)
        handle:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD - 3, -PAD + 2)
        handle.mask:ClearAllPoints()
        handle.mask:SetPoint("CENTER")
        handle.waves:Hide()
    else
        handle:SetSize(HANDLE - 6, TILE + 6)
        handle:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD - 2, -PAD + 2)
        handle.mask:ClearAllPoints()
        handle.mask:SetPoint("LEFT", -2, 0)
        handle.waves:Show()
    end
    -- names: below the tiles (horizontal) or below the totems of the open row (vertical)
    local function NameShown(group)
        return group and (group.element ~= nil or ns.db.barSetNames ~= false)
    end

    local x = PAD + handleLen
    if paged then
        -- page strip (arrows + number), then all page tiles on one spot
        Place(strip, x)
        if vertical then
            strip:ClearAllPoints()
            strip:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD + (TILE - STRIP) / 2, -x)
        end
        strip:Show()
        x = x + (vertical and TILE or STRIP) + gap
    else
        strip:Hide()
    end
    local pageNames = false
    for i, tile in ipairs(tiles) do
        local group = groups[i]
        if group then
            Place(tile, x)
            tile:SetAttribute("group", group.key)
            tile:SetAttribute("prefix", group.prefix)
            tile:SetAttribute("_onclick", paged and ns.SecureSnippets.BAR_PAGE or TILE_ONCLICK)
            tile.key, tile.elementKey = group.key, group.element
            tile.icon:SetTexture(group.icon)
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
            bar.pageSeparator:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD, -(x + 2))
        else
            bar.pageSeparator:SetSize(1, TILE)
            bar.pageSeparator:SetPoint("TOPLEFT", bar, "TOPLEFT", x + 2, -PAD)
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
            bar.separator:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD, -(x + 2))
        else
            bar.separator:SetSize(2, TILE)
            bar.separator:SetPoint("TOPLEFT", bar, "TOPLEFT", x + 2, -PAD)
        end
        bar.separator:Show()
        x = x + gap + 6
    else
        bar.separator:Hide()
    end
    for i, u in ipairs(readyUtility) do
        local b = utilityButtons[i] or CastButton(content, TILE)
        utilityButtons[i] = b
        Place(b, x)
        Assign(b, u.name, u.spellID, u.icon, nil, false)
        x = x + TILE + gap
    end
    for i = #readyUtility + 1, #utilityButtons do utilityButtons[i]:Hide() end
    -- utility buttons the bar gesture may place (refs "cast1".. on the bar)
    for i, b in ipairs(utilityButtons) do SecureHandlerSetFrameRef(bar, "cast" .. i, b) end
    bar:SetAttribute("cast-n", #utilityButtons)
    local fullLength = x - gap + PAD
    local fullW, fullH, smallW, smallH
    if vertical then
        fullW, fullH = PAD + TILE + PAD, fullLength
        smallW, smallH = fullW, logo and (PAD + handleLen) or fullH
    else
        -- without names below the tiles (sets, option off) the bar is lower
        local labels = not sets or ns.db.barSetNames ~= false
        fullW, fullH = fullLength, PAD + TILE + (labels and LABEL or 0) + PAD
        smallW, smallH = logo and (PAD + HANDLE) or fullW, fullH
    end
    bar:SetAttribute("full-width", fullW)
    bar:SetAttribute("full-height", fullH)
    bar:SetAttribute("collapsed-width", smallW)
    bar:SetAttribute("collapsed-height", smallH)
    if content:IsShown() then bar:SetSize(fullW, fullH) else bar:SetSize(smallW, smallH) end

    -- Totem rows: above the bar, centered over their tile where possible
    -- (horizontal), or beside their tile (vertical, name below the totems).
    local leftSide = vertical and ns.db.barRowSide == "left"
    for i, row in ipairs(rows) do
        local group = groups[i]
        local list = group and group.items or {}
        local maxRanks = 0
        -- one-row bar: the row lives in the (foldable) content, without a frame
        row:SetParent(paged and content or bar)
        RowFrame(row, not paged)
        local rowName = vertical and not paged and NameShown(group)
        local bottom = PAD + (rowName and LABEL or 0)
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
            else
                b:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", PAD + (j - 1) * (TILE + gap), bottom)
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
        local width = PAD * 2 + math.max(1, #list) * (TILE + gap) - gap
        local height = PAD + bottom + TILE + (maxRanks > 0 and (math.max(gap, 4) + maxRanks * (SMALL + 4)) or 0)
        row:SetSize(width, height)
        row:ClearAllPoints()
        if paged then
            -- inside the bar, after the page tile
            local length = math.max(1, #list) * (TILE + gap) - gap
            if vertical then
                row:SetSize(TILE, length)
                row:SetPoint("TOPLEFT", bar, "TOPLEFT", PAD, -rowStart)
            else
                row:SetSize(length, TILE)
                row:SetPoint("TOPLEFT", bar, "TOPLEFT", rowStart, -PAD)
            end
        elseif vertical then
            -- the totems line up with their tile; ranks grow upwards, the name sits below
            local tileBottom = PAD + handleLen + (i - 1) * (TILE + gap) + TILE
            local y = -(tileBottom + bottom)
            if leftSide then
                row:SetPoint("BOTTOMRIGHT", bar, "TOPLEFT", -2, y)
            else
                row:SetPoint("BOTTOMLEFT", bar, "TOPRIGHT", 2, y)
            end
        else
            local offset = math.max(0, PAD + handleLen + (i - 1) * (TILE + gap) + TILE / 2 - width / 2)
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
--- Mouseover mode: the bar (with an open row) fades out when the mouse is
--- over neither and comes back with it. SetAlpha is allowed in combat.
---@param elapsed number
function Bar.HoverStep(elapsed)
    if not bar or not bar:IsShown() then return end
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

--- Scale and position of the bar; its own size (barScale) comes on top of
--- the global scale.
---@param scale number
---@param x number offset from the screen center
---@param y number
function Bar.ApplyPosition(scale, x, y)
    Bar.Create()
    scale = scale * ns.Settings.ClampBarScale(ns.db.barScale)
    bar:SetScale(scale)
    bar:ClearAllPoints()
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
