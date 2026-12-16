-- Client/Ring.lua
-- The ring design ("Rune Circle") and everything secure behind both designs.
--
-- Frames:
--   TotemrufRing            secure header: state attributes ("view",
--                           "element", "set", "marked", ...) and the mouse
--                           position for the snippet. No visuals.
--   TotemrufSelectButton    secure action button behind the key "Open ring /
--                           bar" (Core/SecureSnippets.lua SELECT_PRE/POST).
--   TotemrufRingClickArea   secure click area over the visible ring (mouse
--                           clicks; the game's own right click is never rebound).
--   TotemrufActiveSetButton, TotemrufSet1..6Button, TotemrufNextSetButton,
--   TotemrufPrevSetButton, TotemrufField1..8Button
--                           secure buttons behind the other key bindings.
--   TotemrufDisplay         plain frame that draws the ring; it only follows
--                           the secure attributes and may change in combat.
--
-- The display follows the secure state by polling (watcher OnUpdate). No
-- insecure code runs inside a secure click: a hook there could taint the
-- spell cast. Changes to secure frames go through Deferred() and wait for the
-- end of combat when necessary.
local _, ns = ...

local Ring = {}
ns.Ring = Ring

local L = ns.L
local INNER, OUTER, SIZE = 40, 120, 256
local SYMBOL, ICON, ROUND_ICON, ICON_FRAME = 60, 36, 42, 56
local FONT = "Fonts\\FRIZQT__.TTF"

-- Round icons: share of the dark icon rim cut off by CircleMaskInset.
local ROUND_CROP = 0.08 -- must match tools/generate_media.py
local ROUND_SCALE = 1 / (1 - 2 * ROUND_CROP)

--- Makes a texture a round spell icon (also used by the option pages).
--- Blizzard icons carry a dark rim and the client forbids tex coords on
--- masked textures, so the mask circle starts inside the rim
--- (CircleMaskInset) and the texture is drawn larger by the same share: the
--- visible circle keeps the size the caller asks for.
---@param texture table Texture
---@return table texture
function ns.RoundIcon(texture)
    if not texture.SetMask then return texture end
    texture:SetMask(ns.Themes.MEDIA .. "CircleMaskInset")
    local setSize = texture.SetSize
    texture.SetSize = function(self, w, h)
        setSize(self, w * ROUND_SCALE, (h or w) * ROUND_SCALE)
    end
    local w, h = texture:GetSize()
    if w and w > 0 then texture:SetSize(w, h) end
    return texture
end
local MAX = ns.SecureSnippets.MAX_SEGMENTS
local MAX_PIPS = ns.SecureSnippets.MAX_PIPS
-- Rank fan ("show all ranks"): pips on an arc just outside the ring.
local FAN_OUTER, PIP_RADIUS, PIP = OUTER + 40, OUTER + 22, 28
-- Utility spells as satellites (round Blizzard icons) outside the element ring.
-- With the rank fan shown the satellites move outwards, behind the fan.
local SAT_DIST, SAT_DIST_FAN, SAT_SIZE, SAT_HIT = OUTER + 30, OUTER + 62, 34, 17

Ring.INNER, Ring.OUTER, Ring.SIZE = INNER, OUTER, SIZE

--- Number of set keys (= Sets.MAX, one binding each in Bindings.xml).
Ring.SET_BUTTONS = 6 -- = Sets.MAX, one binding each (Bindings.xml)

--- Binding action of set key `i`.
---@param i integer
---@return string
function Ring.SetBindingAction(i)
    return "CLICK TotemrufSet" .. i .. "Button:LeftButton"
end

--- Names of all Totemruf bindings in Blizzard's key binding window, in
--- the active language; set keys carry the set's name.
function Ring.UpdateBindingNames()
    BINDING_HEADER_TOTEMRUF = L.BINDING_HEADER
    _G["BINDING_NAME_CLICK TotemrufSelectButton:LeftButton"] = L.BINDING_SELECT
    _G["BINDING_NAME_CLICK TotemrufActiveSetButton:LeftButton"] = L.BINDING_ACTIVE_SET
    for k = 1, ns.Keys.FIELDS do
        _G["BINDING_NAME_" .. ns.Keys.FieldAction(k)] = L.BINDING_FIELD .. " " .. k
    end
    _G["BINDING_NAME_CLICK TotemrufNextSetButton:LeftButton"] = L.BINDING_NEXT_SET
    _G["BINDING_NAME_CLICK TotemrufPrevSetButton:LeftButton"] = L.BINDING_PREVIOUS_SET
    local sets = ns.charDB and ns.charDB.sets or {}
    for i = 1, Ring.SET_BUTTONS do
        local name = sets[i] and sets[i].name
        -- "Set – Dungeon"; unused slots keep their number: "Set 3 (not created)"
        _G["BINDING_NAME_" .. Ring.SetBindingAction(i)] = name and (L.BINDING_SET .. " – " .. name)
            or (L.BINDING_SET .. " " .. i .. " (" .. L.BINDING_SET_UNUSED .. ")")
    end
end
Ring.UpdateBindingNames()

local header, button, display, clickArea
local widgets, dividers = {}, {}
local totems = {}      -- [elementKey] = array of { key, name, icon, status }
local pending = {}     -- work deferred until combat ends
local preview          -- { view, element } while the preview is shown
local mode, persistentOn = "ring", false -- active theme kind, "always show"
local IsResting -- defined with the preview code below
local pips = {}
local satellites = {}  -- { x, y, spell, name, icon } of the visible utility spells
local satWidgets = {}

--- The active theme definition in the chosen ring style (Looks.STYLES).
local function Theme()
    return ns.Themes.Styled(ns.Themes.Get(ns.db and ns.db.theme), ns.db and ns.db.style, ns.db and ns.db.plainDark)
end

--- Icon center of a segment; the open styles move the icons outwards onto
--- the ring (theme.radius). Hit testing only knows angles, so it still fits.
local function IconCenter(layout, index)
    return ns.Geometry.SegmentCenter(layout, index, Theme().radius)
end

--- Textures and texts of one ring segment (created on first use).
local function CreateWidget(index)
    local w = {}
    w.back = display:CreateTexture(nil, "ARTWORK", nil, 1)
    w.round = display:CreateTexture(nil, "ARTWORK", nil, 2)
    ns.RoundIcon(w.round)
    w.square = display:CreateTexture(nil, "ARTWORK", nil, 2)
    w.square:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    w.symbol = display:CreateTexture(nil, "ARTWORK", nil, 2)
    w.frame = display:CreateTexture(nil, "ARTWORK", nil, 3)
    w.lock = display:CreateTexture(nil, "OVERLAY", nil, 1)
    w.lock:SetSize(18, 18)
    w.label = display:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    w.label:SetFont(FONT, 14, "")
    w.label:SetShadowOffset(1, -1)
    w.label:SetShadowColor(0, 0, 0, 1)
    w.status = display:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
    -- key label: small bronze key plate with bright text (field keys)
    w.keycap = display:CreateTexture(nil, "OVERLAY", nil, 5)
    w.keycap:SetTexture(ns.Themes.MEDIA .. "KeyCap")
    w.hotkey = display:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    w.hotkey:SetFont(FONT, 11, "OUTLINE")
    w.hotkey:SetTextColor(1, 0.92, 0.7)
    w.hotkey:SetDrawLayer("OVERLAY", 6)
    -- remaining time of a standing totem: large number on its (darkened) icon
    w.timer = display:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    w.timer:SetFont(FONT, 17, "THICKOUTLINE")
    w.elementRing = display:CreateTexture(nil, "ARTWORK", nil, 1)
    w.elementRing:SetTexture(ns.Themes.MEDIA .. "ActiveRing")
    w.elementRing:SetBlendMode("ADD")
    w.activeRing = display:CreateTexture(nil, "ARTWORK", nil, 4)
    w.activeRing:SetTexture(ns.Themes.MEDIA .. "ActiveRing")
    w.activeRing:SetBlendMode("ADD")
    -- open styles: faint arc of the segment ("mist") and the duration arc
    w.segment = display:CreateTexture(nil, "BORDER", nil, 2)
    w.segment:SetAllPoints()
    w.arc = ns.Skin.CreateArc(display)
    widgets[index] = w
    return w
end

--- Hides every part of a segment widget.
local function HideWidget(w)
    w.back:Hide(); w.round:Hide(); w.square:Hide(); w.symbol:Hide(); w.frame:Hide()
    w.lock:Hide(); w.label:Hide(); w.status:Hide(); w.timer:Hide(); w.activeRing:Hide()
    w.elementRing:Hide()
    -- a reused icon must not stay dimmed by a timer from the previous view
    w.round:SetVertexColor(1, 1, 1)
    w.square:SetVertexColor(1, 1, 1)
    w.hotkey:Hide()
    w.keycap:Hide()
    if w.star then w.star:Hide() end
    w.segment:Hide()
    ns.Skin.SetArc(w.arc, nil)
end

--- Divider line texture `index` between two segments (created on first use).
local function Divider(index)
    local d = dividers[index]
    if not d then
        d = { dark = display:CreateLine(nil, "BORDER", nil, 1), light = display:CreateLine(nil, "BORDER", nil, 2) }
        d.dark:SetThickness(3)
        d.light:SetThickness(1)
        dividers[index] = d
    end
    return d
end

--- Current view state: the preview when one is shown, else the secure
--- attributes.
---@return string|nil view
---@return string|nil element
---@return integer|nil marked
---@return integer|nil set
local function State()
    if preview then return preview.view, preview.element, nil, preview.set end
    return header:GetAttribute("view"), header:GetAttribute("element"), header:GetAttribute("marked"), header:GetAttribute("set")
end

local resolvedSets = {} -- { name, behavior, slots } per set (Sets.Resolve)
local setButtons = {}   -- TotemrufSet1Button .. TotemrufSet6Button
local slotButtons = {}  -- [set][slot]: enters the slot's totem into the Blizzard totem bar
local activeButton      -- TotemrufActiveSetButton: the key of the active set

--- Segments of a view: elements, set choice, the totems of an element or
--- the totems of a set.
---@return table[] slots
local function SlotsFor(view, element, set)
    if view == "setchoice" then
        local slots = {}
        for i, s in ipairs(resolvedSets) do
            slots[i] = { key = i, label = s.name, name = s.name, status = "ready", icon = s.icon }
        end
        return slots
    elseif view == "set" then
        local s = resolvedSets[set]
        return s and s.slots or {}
    elseif view == "element" then
        local slots = {}
        for i, e in ipairs(ns.Elements.list) do
            slots[i] = { key = e.key, label = L[e.labelKey], color = e.color, status = "ready" }
        end
        return slots
    elseif view == "totem" then
        return totems[element] or {}
    end
    return {}
end

--- Centers a region at (x, y) of the display, optionally with a square size.
local function Place(region, x, y, size)
    region:ClearAllPoints()
    region:SetPoint("CENTER", display, "CENTER", x, y)
    if size then region:SetSize(size, size) end
end

--- Draws an element segment: the drawn symbol, or the game icon of a totem
--- of that element (option "element pictures"), and the name.
local function DrawElement(w, slot, x, y, theme)
    local tx = theme.textures
    if ns.Settings.ElementIcons(ns.db.elementIcons, "ring", ns.db.style) == "spell" then
        local element = ns.Elements.Get(slot.key)
        Place(w.round, x, y + 6, ROUND_ICON)
        w.round:SetTexture(ns.ResolveIcon(element.iconSpell))
        w.round:SetDesaturated(false)
        w.round:SetAlpha(1)
        w.round:Show()
        Place(w.frame, x, y + 6, ICON_FRAME)
        w.frame:SetTexture(tx.iconRing)
        w.frame:SetAlpha(1)
        w.frame:Show()
        w.label:SetPoint("TOP", w.frame, "BOTTOM", 0, 6)
    elseif theme.iconMode == "symbol" then
        Place(w.symbol, x, y + 6, SYMBOL)
        w.symbol:SetTexture(tx.symbols[slot.key])
        w.symbol:Show()
        w.label:SetPoint("TOP", w.symbol, "BOTTOM", 0, 4)
    else
        local c = slot.color
        Place(w.back, x, y + 4, ICON + 10)
        w.back:SetColorTexture(c[1] * 0.45, c[2] * 0.45, c[3] * 0.45, 1)
        w.back:Show()
        Place(w.symbol, x, y + 4, ICON + 6)
        w.symbol:SetTexture(tx.symbols[slot.key])
        w.symbol:Show()
        w.label:SetPoint("TOP", w.back, "BOTTOM", 0, -1)
    end
    w.label:SetText(slot.label)
    w.label:SetTextColor(unpack(theme.colors.text))
    w.label:Show()
end

-- Set choice: set name with its totems as small medallions below; a star
-- marks the active set.
local STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
-- Set in the set choice (mockup "set icons", variant B): the set's icon in a
-- medallion, the name below, a star at the active set.
local SET_ICON = ICON_FRAME -- same medallion size as a totem
--- Draws a set in the set choice: the set icon in a medallion, the name
--- below, a star at the active set (mockup "set icons", variant B).
local function DrawSetChoice(w, slot, x, y, theme)
    local icon = slot.icon or (ns.Themes.MEDIA .. "Logo-Mask")
    if theme.iconMode == "symbol" then
        Place(w.round, x, y + 10, ROUND_ICON)
        w.round:SetTexture(icon)
        w.round:SetDesaturated(false)
        w.round:SetAlpha(1)
        w.round:Show()
        Place(w.frame, x, y + 10, SET_ICON)
        w.frame:SetTexture(theme.textures.iconRing)
        w.frame:SetAlpha(1)
        w.frame:Show()
    else
        Place(w.back, x, y + 10, ICON + 6)
        w.back:SetColorTexture(0.05, 0.05, 0.05, 1)
        w.back:Show()
        Place(w.square, x, y + 10, ICON + 2)
        w.square:SetTexture(icon)
        w.square:SetDesaturated(false)
        w.square:SetAlpha(1)
        w.square:Show()
    end
    w.star = w.star or display:CreateTexture(nil, "OVERLAY", nil, 2)
    w.star:SetTexture(STAR)
    w.star:SetSize(14, 14)
    w.star:ClearAllPoints()
    w.star:SetPoint("CENTER", display, "CENTER", x + SET_ICON / 2 - 6, y + 10 + SET_ICON / 2 - 6)
    w.star:SetShown(slot.key == ns.charDB.activeSet)
    w.label:ClearAllPoints()
    w.label:SetPoint("CENTER", display, "CENTER", x, y - 28)
    w.label:SetText(slot.label)
    w.label:SetTextColor(unpack(theme.colors.text))
    w.label:Show()
end

--- Draws a totem segment: icon in its setting, lock for unlearned totems.
local function DrawTotem(w, slot, x, y, theme)
    if slot.status == "empty" then
        -- empty set slot: bare bronze setting and "empty"
        Place(w.frame, x, y, ICON_FRAME)
        w.frame:SetTexture(theme.textures.iconRing)
        w.frame:SetAlpha(0.6)
        w.frame:Show()
        w.label:ClearAllPoints()
        w.label:SetPoint("CENTER", display, "CENTER", x, y)
        w.label:SetText(L.STATUS_EMPTY)
        w.label:SetTextColor(0.6, 0.56, 0.48)
        w.label:Show()
        return
    end
    w.frame:SetAlpha(1)
    local locked = slot.status ~= "ready"
    local icon
    if theme.iconMode == "symbol" then
        -- Bronze medallion: round spell icon in a bronze setting (mockup variant A).
        icon = w.round
        Place(icon, x, y, ROUND_ICON)
        Place(w.frame, x, y, ICON_FRAME)
        w.frame:SetTexture(theme.textures.iconRing)
        w.frame:Show()
    else
        icon = w.square
        Place(w.back, x, y, ICON + 6)
        w.back:SetColorTexture(0.05, 0.05, 0.05, 1)
        w.back:Show()
        Place(icon, x, y, ICON + 2)
    end
    icon:SetTexture(slot.icon)
    icon:SetDesaturated(locked)
    icon:SetAlpha(locked and 0.55 or 1)
    icon:Show()
    if locked then
        w.lock:SetTexture(theme.textures.lock)
        w.lock:ClearAllPoints()
        if theme.iconMode == "symbol" then
            w.lock:SetPoint("CENTER", icon, "BOTTOMRIGHT", -4, 4)
            w.lock:SetSize(20, 20)
        else
            w.lock:SetPoint("CENTER", icon, "BOTTOMRIGHT", -2, 2)
            w.lock:SetSize(18, 18)
        end
        w.lock:Show()
    end
end

--- Open styles: any slot of any view as a round icon on the ring, without
--- a name - the hovered one is named in the center (UpdateCenter).
local function DrawOpenSlot(w, view, slot, x, y, theme)
    local icon = slot.icon
    if view == "element" then
        if ns.Settings.ElementIcons(ns.db.elementIcons, "ring", ns.db.style) == "symbol" then
            icon = theme.textures.elementIcons[slot.key]
        else
            icon = ns.ResolveIcon(ns.Elements.Get(slot.key).iconSpell)
        end
    elseif view == "setchoice" then
        icon = icon or (ns.Themes.MEDIA .. "Logo-Mask")
        w.star = w.star or display:CreateTexture(nil, "OVERLAY", nil, 2)
        w.star:SetTexture(STAR)
        Place(w.star, x - 18, y + 18, 14)
        w.star:SetShown(slot.key == ns.charDB.activeSet)
    end
    Place(w.frame, x, y, ICON_FRAME)
    w.frame:SetTexture(theme.textures.iconRing)
    w.frame:SetAlpha(slot.status == "empty" and 0.6 or 1)
    w.frame:Show()
    if slot.status == "empty" or not icon then return end
    local locked = slot.status ~= "ready"
    Place(w.round, x, y, ROUND_ICON)
    w.round:SetTexture(icon)
    w.round:SetDesaturated(locked)
    w.round:SetAlpha(locked and 0.5 or 1)
    w.round:Show()
    if locked then
        w.lock:SetTexture(theme.textures.lock)
        Place(w.lock, x + 14, y - 14, 18)
        w.lock:Show()
    end
end

--- Open styles: hovered element / totem / set in the center, with one line
--- about it below (what stands there and for how long, or what a click does).
local function UpdateCenter()
    if not Theme().open then return end
    local view, element, _, set = State()
    local title, line, color = "", "", nil
    local slot = display.hoverSlot
    if slot then
        title = display.hoverText or ""
        local key = view == "element" and slot.key or slot.element or element
        local a = view ~= "setchoice" and key and ns.ActiveTotems()[key]
        local left = a and ns.Timers.Remaining(a.start, a.duration, GetTime())
        local here = left and (view == "element" or (slot.name and ns.Timers.IsActive({ [key] = a }, key, slot.name)))
        if here then
            line = view == "element" and (tostring(a.name) .. "  " .. ns.Timers.Format(left)) or ns.Timers.Format(left)
            if ns.TotemRange.IsFar(key) then line, color = line .. " - " .. L.BAR_TOO_FAR, { 1, 0.4, 0.33 } end
        elseif slot.status == "locked" then
            line = L.STATUS_LOCKED
        elseif (view == "totem" or view == "set") and slot.status == "ready" then
            line = header:GetAttribute("holding") and L.RING_RELEASE or L.RING_CLICK
        end
    elseif display.hoverText then
        title = display.hoverText -- utility spell beside the ring
    elseif view == "totem" then
        local e = ns.Elements.Get(element)
        title = e and L[e.labelKey] or ""
    elseif view == "set" then
        title = resolvedSets[set] and resolvedSets[set].name or ""
    end
    display.centerText:SetText(title)
    display.centerLine:SetText(line)
    display.centerLine:SetTextColor(unpack(color or { 0.95, 0.95, 0.95 }))
end

--- Layout of the segments currently shown.
---@return TotemrufLayout|nil
function Ring.CurrentLayout()
    local count = display.slots and #display.slots or 0
    if count < 1 then return nil end
    return ns.Geometry.NewLayout(math.min(count, MAX), INNER, OUTER)
end

--- Shows a highlight wedge (hover or marked) over segment `index`.
local function ShowWedge(texture, index, layout, color)
    local _, _, center = ns.Geometry.SegmentArc(layout, index)
    texture:SetTexture(Theme().textures.wedgePrefix .. layout.count)
    texture:SetVertexColor(color[1], color[2], color[3], 1)
    texture:SetAlpha(color[4] or 1)
    texture:SetRotation(-math.rad(center)) -- SetRotation turns counter-clockwise
    texture:Show()
end

--- Hides all rank pips.
local function HideFan()
    for _, p in ipairs(pips) do p.icon:Hide(); p.ring:Hide(); p.label:Hide() end
end

--- Redraws the display from the current state (view, element, set, hover).
function Ring.Refresh()
    if not display then return end
    local view, element, marked, set = State()
    if mode == "bar" then view = nil end
    display.view = view
    display.hoverKey = nil
    HideFan()
    display.hoverWedge:Hide()
    display.markWedge:Hide()
    display.plate:Hide()
    display.nameText:SetText("")
    display.centerLine:SetText("")
    display.hoverSlot, display.hoverText = nil, nil
    if view ~= "element" and view ~= "totem" and view ~= "setchoice" and view ~= "set" then
        if GameTooltip:GetOwner() == display then GameTooltip:Hide() end
        display.slots = nil
        display:Hide()
        return
    end
    local theme = Theme()
    local slots = SlotsFor(view, element, set)
    display.slots = slots
    display.ring:SetTexture(theme.textures.ring)
    display.plate:SetTexture(theme.textures.plate)
    display.centerText:SetTextColor(unpack(theme.colors.text))

    -- Logo mask in the center: large in the element ring, small above the
    -- element name in the totem ring.
    display.mouse:SetTexture(theme.textures.logoMask)
    display.mouse:SetDesaturated(theme.grayLogo and true or false)
    display.mouse:ClearAllPoints()
    display.centerText:ClearAllPoints()
    display.centerText:SetWidth(theme.open and 124 or 0)
    display.centerText:SetFont(FONT, theme.open and 16 or 18, "")
    local firstRing = view == "element" or view == "setchoice"
    if firstRing then
        display.mouse:SetSize(66, 66)
        display.mouse:SetPoint("CENTER", 0, 0)
        display.centerText:SetPoint("CENTER")
    else
        display.mouse:SetSize(34, 34)
        display.mouse:SetPoint("CENTER", 0, 13)
        display.centerText:SetPoint("CENTER", 0, -10)
    end
    display.mouse:SetShown(not theme.open)
    -- Inside a set: the set's own icon in the center instead of logo and name
    -- (the set choice already shows names and icons).
    local setInfo = view == "set" and not theme.open and resolvedSets[set]
    if setInfo then
        display.mouse:Hide()
        display.setIcon:SetTexture(setInfo.icon or theme.textures.logoMask)
        display.setIcon:Show()
        display.setIconRing:SetTexture(theme.textures.iconRing)
        display.setIconRing:Show()
    else
        display.setIcon:Hide()
        display.setIconRing:Hide()
    end
    for i, element in ipairs(ns.Elements.list) do
        display.gems[i]:SetTexture(theme.textures.gems[element.key])
        display.gems[i]:SetShown(not theme.open)
    end
    Ring.DrawSatellites(satellites, nil) -- utility spells in every ring
    if firstRing then
        display.centerText:SetText("")
    elseif view == "set" then
        display.centerText:SetText("")
    else
        local e = ns.Elements.Get(element)
        display.centerText:SetText(e and L[e.labelKey] or "")
    end
    if theme.open then
        display.centerText:ClearAllPoints()
        display.centerText:SetPoint("BOTTOM", display, "CENTER", 0, -3)
        UpdateCenter()
    end

    local layout = Ring.CurrentLayout()
    local count = layout and layout.count or 0

    for i = 1, MAX do
        local d = dividers[i]
        if i <= count and count > 1 and not theme.open then
            d = Divider(i)
            local start = math.rad(ns.Geometry.SegmentArc(layout, i))
            local sx, sy = math.sin(start), math.cos(start)
            for _, line in ipairs({ d.dark, d.light }) do
                line:SetStartPoint("CENTER", display, sx * (INNER + 1), sy * (INNER + 1))
                line:SetEndPoint("CENTER", display, sx * (OUTER - 1), sy * (OUTER - 1))
                line:Show()
            end
            d.dark:SetColorTexture(unpack(theme.colors.divider))
            d.light:SetColorTexture(unpack(theme.colors.dividerLight))
        elseif d then
            d.dark:Hide(); d.light:Hide()
        end
    end

    -- Engraved runes in the outer corners of each segment (only if there is room).
    local runeIndex = 0
    if theme.engravings and layout and layout.step >= 40 then
        for i = 1, count do
            local start, finish = ns.Geometry.SegmentArc(layout, i)
            for _, angle in ipairs({ start + 11, finish - 11 }) do
                runeIndex = runeIndex + 1
                local r = display.runes[runeIndex]
                if not r then
                    r = display:CreateTexture(nil, "BORDER", nil, 2)
                    r:SetSize(15, 15)
                    display.runes[runeIndex] = r
                end
                local a = math.rad(angle)
                Place(r, math.sin(a) * 106, math.cos(a) * 106)
                r:SetTexture(theme.textures.rune)
                r:SetRotation(-a)
                r:Show()
            end
        end
    end
    for i = runeIndex + 1, #display.runes do display.runes[i]:Hide() end

    for i = 1, math.max(#widgets, count) do
        local w = widgets[i] or CreateWidget(i)
        HideWidget(w)
        local slot = i <= count and slots[i]
        if slot then
            local x, y = IconCenter(layout, i)
            w.label:ClearAllPoints()
            ns.Skin.IconShape(w.round, theme.soft and "mist" or "round")
            w.timer:SetFont(FONT, theme.open and 12 or 17, theme.open and "OUTLINE" or "THICKOUTLINE")
            if theme.segments then
                local _, _, center = ns.Geometry.SegmentArc(layout, i)
                w.segment:SetTexture(theme.segments .. count)
                w.segment:SetRotation(-math.rad(center))
                w.segment:SetVertexColor(1, 1, 1, 0.4)
                w.segment:Show()
            end
            -- key of "field i" (if the player bound one), like Blizzard's action bars
            local key = i <= ns.Keys.FIELDS and GetBindingKey(ns.Keys.FieldAction(i))
            if key then
                -- always the same corner: top left of the medallion / symbol
                local first = view == "element" or view == "setchoice"
                local kx, ky = x + (first and -30 or -24), y + (first and 28 or 22)
                if theme.open then kx, ky = x + 21, y + 19 end -- top right, like the action bars
                w.hotkey:SetText(ns.Keys.Short(key))
                w.hotkey:ClearAllPoints()
                w.hotkey:SetPoint("CENTER", display, "CENTER", kx, ky)
                w.keycap:ClearAllPoints()
                w.keycap:SetPoint("CENTER", display, "CENTER", kx, ky)
                w.keycap:SetSize(math.max(18, w.hotkey:GetStringWidth() + 10), 15)
                -- dark style: plain key text without the bronze plate
                w.keycap:SetTexture(theme.textures.keycap or (ns.Themes.MEDIA .. "KeyCap"))
                w.keycap:SetShown(not theme.flat)
                w.hotkey:SetTextColor(unpack(theme.flat and { 0.92, 0.92, 0.92 } or { 1, 0.92, 0.7 }))
                w.hotkey:Show()
            end
            if theme.open then
                DrawOpenSlot(w, view, slot, x, y, theme)
            elseif view == "element" then
                DrawElement(w, slot, x, y, theme)
            elseif view == "setchoice" then
                DrawSetChoice(w, slot, x, y, theme)
            else
                DrawTotem(w, slot, x, y, theme)
                if view == "set" and slot.element then
                    -- a set mixes elements: a faint ring in the element color
                    local g = ns.Elements.Get(slot.element).glow
                    Place(w.elementRing, x, y, ICON_FRAME + 8)
                    w.elementRing:SetVertexColor(g[1], g[2], g[3], 1)
                    w.elementRing:SetAlpha(0.55)
                    w.elementRing:Show()
                end
            end
            if marked == i then
                w.status:ClearAllPoints()
                w.status:SetPoint("CENTER", display, "CENTER", x, y + 26)
                w.status:SetText(slot.status == "locked" and L.STATUS_LOCKED or L.STATUS_EMPTY)
                w.status:Show()
                ShowWedge(display.markWedge, i, layout, theme.colors.blocked)
            end
        end
    end
    display:Show()
    display.timerElapsed = 1 -- refresh the totem timers on the next frame
end

--- Rank pip widget `k` (created on first use).
local function Pip(k)
    local p = pips[k]
    if p then return p end
    p = {}
    p.icon = display:CreateTexture(nil, "OVERLAY", nil, 1)
    ns.RoundIcon(p.icon)
    p.ring = display:CreateTexture(nil, "OVERLAY", nil, 2)
    p.label = display:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    p.label:SetFont(FONT, 11, "OUTLINE")
    pips[k] = p
    return p
end

-- Shows the rank fan of a segment; hoveredPip is highlighted.
local function ShowFan(layout, index, slot, hoveredPip)
    HideFan()
    local ranks = slot and slot.status == "ready" and slot.ranks
    if not ranks or #ranks == 0 then return end
    local m = math.min(#ranks, MAX_PIPS)
    local theme = Theme()
    for k, angle in ipairs(ns.Geometry.FanAngles(layout, index, m)) do
        local p = Pip(k)
        local a = math.rad(angle)
        local x, y = math.sin(a) * PIP_RADIUS, math.cos(a) * PIP_RADIUS
        local size = (k == hoveredPip) and PIP + 6 or PIP
        ns.Skin.IconShape(p.icon, theme.soft and "mist" or "round")
        Place(p.icon, x, y, size * 0.76)
        p.icon:SetTexture(slot.icon)
        p.icon:Show()
        Place(p.ring, x, y, size)
        p.ring:SetTexture(theme.textures.iconRing)
        if k == hoveredPip then p.ring:SetVertexColor(1, 0.85, 0.35) else p.ring:SetVertexColor(1, 1, 1) end
        p.ring:Show()
        p.label:ClearAllPoints()
        p.label:SetPoint("CENTER", display, "CENTER", x + size * 0.32, y - size * 0.32)
        p.label:SetText(ranks[k].label or "")
        p.label:SetTextColor(1, k == hoveredPip and 0.85 or 1, k == hoveredPip and 0.3 or 1)
        p.label:Show()
    end
end

-- Round Blizzard spell icons in a bronze setting; hovered one glows gold.
function Ring.DrawSatellites(list, hovered)
    for i, s in ipairs(list) do
        local w = satWidgets[i]
        if not w then
            w = { icon = display:CreateTexture(nil, "ARTWORK", nil, 6), ring = display:CreateTexture(nil, "ARTWORK", nil, 7) }
            ns.RoundIcon(w.icon)
            satWidgets[i] = w
        end
        local size = (i == hovered) and SAT_SIZE + 6 or SAT_SIZE
        ns.Skin.IconShape(w.icon, Theme().soft and "mist" or "round")
        Place(w.icon, s.x, s.y, size * 0.76)
        w.icon:SetTexture(s.icon)
        Place(w.ring, s.x, s.y, size)
        w.ring:SetTexture(Theme().textures.iconRing)
        if i == hovered then w.ring:SetVertexColor(1, 0.85, 0.35) else w.ring:SetVertexColor(1, 1, 1) end
        w.icon:Show(); w.ring:Show()
    end
    for i = #list + 1, #satWidgets do satWidgets[i].icon:Hide(); satWidgets[i].ring:Hide() end
end

-- Remaining time of the placed totems (design T-B, option "show totem duration").
-- Element ring: a glowing arc in element color along the rim shrinks with the
-- remaining time; the time stands next to the element name.
-- Totem ring: the standing totem gets a glowing ring and the time on a plate.
local ARC_RADIUS, ARC_DOTS, ARC_DOT = 112, 40, 7
local arcs = {} -- [element index] = array of dot textures

--- "rrggbb" of an { r, g, b } color, for color escape codes.
local function Hex(c)
    local function B(v) return math.floor(v * 255 + 0.5) end
    return ("%02x%02x%02x"):format(B(c[1]), B(c[2]), B(c[3]))
end

--- Dots of the duration arc of segment `i` (created on first use).
local function ArcDotsFor(i)
    local list = arcs[i]
    if list then return list end
    list = {}
    for k = 1, ARC_DOTS do
        local t = display:CreateTexture(nil, "BORDER", nil, 5)
        t:SetTexture(ns.Themes.MEDIA .. "ArcDot")
        t:SetSize(ARC_DOT, ARC_DOT)
        list[k] = t
    end
    arcs[i] = list
    return list
end

--- Hides all duration arcs.
local function HideArcs()
    for _, list in pairs(arcs) do
        for _, t in ipairs(list) do t:Hide() end
    end
end

--- Hides time texts and active rings of all segments, undims the icons.
--- Darkens a segment's icon under its timer, or restores it.
---@param w table segment widget
---@param dim boolean
local function DimIcon(w, dim)
    local v = dim and 0.45 or 1
    w.round:SetVertexColor(v, v, v)
    w.square:SetVertexColor(v, v, v)
end

local function HideTotemTimers()
    for _, w in ipairs(widgets) do
        w.timer:Hide(); w.activeRing:Hide()
        DimIcon(w, false)
    end
end

local FAR_GLOW = { 0.55, 0.55, 0.55 } -- standing totem out of reach (Client/Range.lua)

--- Open styles: an arc in the element color around every standing totem and
--- a small time at its lower edge; grey while it is out of reach.
local function UpdateOpenTimers(view, layout, slots, active, now)
    HideArcs()
    local _, ringElement = State()
    for i, w in ipairs(widgets) do
        local slot = layout and slots[i]
        local key = slot and view ~= "setchoice" and ((view == "element" and slot.key) or slot.element or ringElement)
        local a = key and active[key]
        local left = a and (view == "element" or (slot.name and ns.Timers.IsActive(active, key, slot.name)))
            and ns.Timers.Remaining(a.start, a.duration, now)
        if left then
            local far = ns.TotemRange.IsFar(key)
            local x, y = IconCenter(layout, i)
            Place(w.arc, x, y, ICON_FRAME)
            ns.Skin.SetArc(w.arc, far and FAR_GLOW or ns.Elements.Get(key).glow, a.start, a.duration)
            w.round:SetDesaturated(far and true or false)
            Place(w.timer, x, y - 15)
            w.timer:SetText(ns.Timers.Format(left))
            w.timer:SetTextColor(1, far and 0.4 or 1, far and 0.33 or 1)
            w.timer:Show()
        else
            ns.Skin.SetArc(w.arc, nil)
            w.timer:Hide()
            if slot then w.round:SetDesaturated(slot.status ~= "ready") end
        end
    end
    UpdateCenter()
end

--- Remaining time of the standing totems: arcs in the element ring, the
--- number on the dimmed icon and the active ring in the totem ring (option
--- "show totem duration"); grey while the player is out of the totem's reach.
function Ring.UpdateTimers()
    if not display or not display:IsShown() then return end
    local view = display.view
    local layout = Ring.CurrentLayout()
    local slots = display.slots or {}
    local active = (ns.db.showTimers and layout) and ns.ActiveTotems() or {}
    local now = GetTime()
    if Theme().open then return UpdateOpenTimers(view, layout, slots, active, now) end
    if view == "element" and layout then
        HideTotemTimers()
        for i, element in ipairs(ns.Elements.list) do
            local a = active[element.key]
            local left = a and ns.Timers.Remaining(a.start, a.duration, now)
            local w, slot = widgets[i], slots[i]
            local glow = ns.TotemRange.IsFar(element.key) and FAR_GLOW or element.glow
            if w and slot then
                if left then
                    w.label:SetText(slot.label .. "  |cff" .. Hex(glow) .. ns.Timers.Format(left) .. "|r")
                else
                    w.label:SetText(slot.label)
                end
            end
            local dots = ArcDotsFor(i)
            if left then
                local _, _, center = ns.Geometry.SegmentArc(layout, i)
                local g = glow
                for k, d in ipairs(ns.Timers.ArcDots(center, layout.step - 12, ARC_DOTS, left / a.duration)) do
                    local t = dots[k]
                    local r = math.rad(d.angle)
                    Place(t, math.sin(r) * ARC_RADIUS, math.cos(r) * ARC_RADIUS)
                    if d.lit then
                        t:SetVertexColor(g[1], g[2], g[3], 1)
                        t:SetBlendMode("ADD")
                    else
                        t:SetVertexColor(0.25, 0.21, 0.16, 0.9)
                        t:SetBlendMode("BLEND")
                    end
                    t:Show()
                end
            else
                for _, t in ipairs(dots) do t:Hide() end
            end
        end
    elseif (view == "totem" or view == "set") and layout then
        HideArcs()
        local _, ringElement = State()
        for i, w in ipairs(widgets) do
            local slot = slots[i]
            -- totem ring: one element; set ring: each slot has its own element
            local key = (slot and slot.element) or ringElement
            local element = ns.Elements.Get(key)
            local a = active[key]
            local left = slot and slot.name and a and element and ns.Timers.IsActive(active, key, slot.name)
                and ns.Timers.Remaining(a.start, a.duration, now)
            if left then
                local x, y = ns.Geometry.SegmentCenter(layout, i)
                local g = ns.TotemRange.IsFar(key) and FAR_GLOW or element.glow
                Place(w.activeRing, x, y, ICON_FRAME + 14)
                w.activeRing:SetVertexColor(g[1], g[2], g[3], 1)
                w.activeRing:Show()
                -- the number sits on the icon, so it never runs into a
                -- neighbor or a key plate
                DimIcon(w, true)
                w.timer:ClearAllPoints()
                w.timer:SetPoint("CENTER", display, "CENTER", x, y)
                w.timer:SetText(ns.Timers.Format(left))
                w.timer:SetTextColor(g[1], g[2], g[3])
                w.timer:Show()
            else
                w.timer:Hide(); w.activeRing:Hide()
                DimIcon(w, false)
            end
        end
    else
        HideArcs()
        HideTotemTimers()
    end
end

-- Blizzard spell tooltip next to the ring (option "show tooltips").
local function ShowSpellTooltip(spellID)
    if not (ns.db.showTooltips and spellID) then
        if GameTooltip:GetOwner() == display then GameTooltip:Hide() end
        return
    end
    GameTooltip:SetOwner(display, "ANCHOR_NONE")
    GameTooltip:ClearAllPoints()
    GameTooltip:SetPoint("LEFT", display, "RIGHT", 24, 0)
    GameTooltip:SetSpellByID(spellID)
    GameTooltip:Show()
end

--- Display OnUpdate: timers (5x per second), hover highlight, tooltips.
local function OnUpdate(self, elapsed)
    self.timerElapsed = (self.timerElapsed or 0) + (elapsed or 0)
    if self.timerElapsed >= 0.2 then
        self.timerElapsed = 0
        Ring.UpdateTimers()
    end
    local layout = self.slots and Ring.CurrentLayout()
    if not layout then return end
    local cx, cy = self:GetCenter()
    local mx, my = GetCursorPosition()
    local dx, dy = ns.Geometry.CursorToLocal(mx, my, self:GetEffectiveScale(), cx, cy)
    local slots = self.slots
    local zone, index, pip
    if self.view == "totem" and ns.db.showRanks then
        zone, index, pip = ns.Geometry.HitTestWithFan(layout, dx, dy, FAN_OUTER, function(i)
            local s = slots[i]
            return (s and s.status == "ready" and s.ranks) and math.min(#s.ranks, MAX_PIPS) or 0
        end)
    else
        zone, index = ns.Geometry.HitTest(layout, dx, dy)
    end
    if zone ~= "segment" and zone ~= "fan" then index, pip = nil, nil end
    local sat = (zone == "outside") and ns.Geometry.HitSatellite(dx, dy, satellites, SAT_HIT) or nil
    local key = sat and ("s" .. sat) or (index and (index .. ":" .. (pip or 0))) or nil
    if key == self.hoverKey then return end
    self.hoverKey = key
    Ring.DrawSatellites(satellites, sat)
    if sat then
        ShowSpellTooltip(satellites[sat].spellID)
        HideFan()
        self.hoverWedge:Hide()
        if Theme().open then
            self.hoverSlot, self.hoverText = nil, satellites[sat].name
            UpdateCenter()
            return
        end
        self.nameText:SetText(satellites[sat].name)
        self.plate:SetWidth(math.max(140, self.nameText:GetStringWidth() + 60))
        self.plate:Show()
        return
    end
    local slot = index and slots[index]
    if slot then
        local theme = Theme()
        local lit = theme.colors.highlight
        if theme.open and self.view ~= "setchoice" then
            -- the open styles light the part in the color of its element
            local _, ringElement = State()
            local e = ns.Elements.Get(self.view == "element" and slot.key or slot.element or ringElement)
            lit = e and e.glow or lit
        end
        ShowWedge(self.hoverWedge, index, layout, lit)
        if self.view == "totem" and ns.db.showRanks then ShowFan(layout, index, slot, pip) end
        local text = slot.name or slot.label or ""
        if pip and slot.ranks and slot.ranks[pip] then
            text = text .. " (" .. L.RANK .. " " .. slot.ranks[pip].label .. ")"
        elseif slot.rankLabel and self.view == "totem" then
            text = text .. " (" .. L.RANK .. " " .. slot.rankLabel .. ")"
        end
        if slot.status == "locked" and not theme.open then text = text .. " – " .. L.STATUS_LOCKED end
        if slot.status == "empty" then text = L.STATUS_EMPTY end
        local rank = pip and slot.ranks and slot.ranks[pip]
        ShowSpellTooltip((rank and rank.spellID) or slot.spellID)
        if theme.open then
            self.hoverSlot, self.hoverText = slot, text
            UpdateCenter()
            return
        end
        self.nameText:SetText(text)
        self.plate:SetWidth(math.max(140, self.nameText:GetStringWidth() + 60))
        self.plate:Show()
    else
        ShowSpellTooltip(nil)
        HideFan()
        self.hoverWedge:Hide()
        self.nameText:SetText("")
        self.plate:Hide()
        self.hoverSlot, self.hoverText = nil, nil
        UpdateCenter()
    end
end

--- Creates all secure frames, the display and the watcher (once, at login).
function Ring.Create()
    if header then return end

    header = CreateFrame("Frame", "TotemrufRing", UIParent, "SecureHandlerBaseTemplate")
    header:SetSize(SIZE, SIZE)
    header:EnableMouse(false)
    header:Hide()

    button = CreateFrame("Button", "TotemrufSelectButton", UIParent, "SecureActionButtonTemplate")
    button:SetSize(1, 1)
    button:SetPoint("CENTER")
    button:SetAlpha(0)
    button:EnableMouse(false)
    button:RegisterForClicks("AnyDown", "AnyUp")
    button:SetAttribute("useOnKeyDown", false)      -- the action may only run on release
    button:SetAttribute("pressAndHoldAction", false)
    SecureHandlerSetFrameRef(button, "ring", header)
    SecureHandlerSetFrameRef(button, "bar", ns.Bar.GetFrame())
    SecureHandlerWrapScript(button, "OnClick", header, ns.SecureSnippets.SELECT_PRE, ns.SecureSnippets.SELECT_POST)

    -- Click area: covers the secure ring and is visible only with it, so
    -- mouse clicks reach Totemruf only over the ring. The game's own mouse
    -- buttons (e.g. right click to turn) are never rebound.
    clickArea = CreateFrame("Button", "TotemrufRingClickArea", header, "SecureActionButtonTemplate")
    clickArea:SetAllPoints(header)
    clickArea:EnableMouse(true)
    clickArea:RegisterForClicks("AnyDown", "AnyUp")
    clickArea:SetAttribute("useOnKeyDown", false)
    clickArea:SetAttribute("pressAndHoldAction", false)
    SecureHandlerSetFrameRef(clickArea, "ring", header)
    SecureHandlerSetFrameRef(clickArea, "bar", ns.Bar.GetFrame())
    SecureHandlerWrapScript(clickArea, "OnClick", header, ns.SecureSnippets.SELECT_PRE, ns.SecureSnippets.SELECT_POST)

    -- "Active set": one key for whichever set is active (chosen by hand or
    -- automatically by situation); same decision logic as the set keys.
    activeButton = CreateFrame("Button", "TotemrufActiveSetButton", UIParent, "SecureActionButtonTemplate")
    activeButton:SetSize(1, 1)
    activeButton:SetPoint("CENTER")
    activeButton:SetAlpha(0)
    activeButton:EnableMouse(false)
    activeButton:RegisterForClicks("AnyDown", "AnyUp")
    activeButton:SetAttribute("useOnKeyDown", false)
    activeButton:SetAttribute("pressAndHoldAction", false)
    activeButton:SetAttribute("sequence", true)
    SecureHandlerSetFrameRef(activeButton, "ring", header)
    SecureHandlerSetFrameRef(activeButton, "bar", ns.Bar.GetFrame())
    SecureHandlerWrapScript(activeButton, "OnClick", header, ns.SecureSnippets.SELECT_PRE, ns.SecureSnippets.SELECT_POST)
    -- (after the secure click) a key without anything to do says why
    activeButton:HookScript("PostClick", function(self, _, down)
        if down then return end
        if not self:GetAttribute("type") and not self:GetAttribute("open-set") then
            local problem = ns.SetKeyProblem(ns.charDB.activeSet)
            if problem then ns.ScreenMessage(problem) end
        end
    end)

    -- One secure button per set binding, same decision logic as the select button.
    for i = 1, Ring.SET_BUTTONS do
        local b = CreateFrame("Button", "TotemrufSet" .. i .. "Button", UIParent, "SecureActionButtonTemplate")
        b:SetSize(1, 1)
        b:SetPoint("CENTER")
        b:SetAlpha(0)
        b:EnableMouse(false)
        b:RegisterForClicks("AnyDown", "AnyUp")
        b:SetAttribute("useOnKeyDown", false)
        b:SetAttribute("pressAndHoldAction", false)
        b:SetAttribute("sequence", true) -- inert until the sets are applied
        SecureHandlerSetFrameRef(b, "ring", header)
        SecureHandlerSetFrameRef(b, "bar", ns.Bar.GetFrame())
        SecureHandlerWrapScript(b, "OnClick", header, ns.SecureSnippets.SELECT_PRE, ns.SecureSnippets.SELECT_POST)
        b:HookScript("PostClick", function(self, _, down)
            if down then return end
            if not self:GetAttribute("type") and not self:GetAttribute("open-set") then
                local problem = ns.SetKeyProblem(i)
                if problem then ns.ScreenMessage(problem) end
            end
        end)
        setButtons[i] = b
        -- "All at once": four buttons that enter the set's totems into the
        -- Blizzard totem bar; the set key's macro clicks them, then casts Call
        -- of the Elements (entering is no spell, so one key press may do all).
        slotButtons[i] = {}
        for k = 1, ns.Elements.count do
            local sb = CreateFrame("Button", ns.Sets.SlotButtonName(i, k), UIParent, "SecureActionButtonTemplate")
            sb:SetSize(1, 1)
            sb:SetPoint("CENTER")
            sb:SetAlpha(0)
            sb:EnableMouse(false)
            sb:RegisterForClicks("AnyUp", "AnyDown")
            sb:SetAttribute("useOnKeyDown", false)
            slotButtons[i][k] = sb
        end
    end

    display = CreateFrame("Frame", "TotemrufDisplay", UIParent)
    display:SetSize(SIZE, SIZE)
    display:SetFrameStrata("DIALOG")
    display:Hide()
    display.ring = display:CreateTexture(nil, "BACKGROUND")
    display.ring:SetAllPoints()
    display.markWedge = display:CreateTexture(nil, "BORDER", nil, 3)
    display.markWedge:SetAllPoints()
    display.hoverWedge = display:CreateTexture(nil, "BORDER", nil, 4)
    display.hoverWedge:SetAllPoints()
    display.hoverWedge:SetBlendMode("BLEND")
    display.runes = {}
    display.mouse = display:CreateTexture(nil, "ARTWORK")
    display.mouse:SetSize(66, 66)
    display.mouse:SetPoint("CENTER")
    display.setIcon = display:CreateTexture(nil, "ARTWORK", nil, 1)
    display.setIcon:SetSize(54, 54)
    display.setIcon:SetPoint("CENTER")
    ns.RoundIcon(display.setIcon)
    display.setIcon:Hide()
    display.setIconRing = display:CreateTexture(nil, "ARTWORK", nil, 2)
    display.setIconRing:SetSize(72, 72)
    display.setIconRing:SetPoint("CENTER")
    display.setIconRing:Hide()
    -- Element gems at the four cardinal points of the rim (as on the crest).
    display.gems = {}
    for i = 1, ns.Elements.count do
        local gem = display:CreateTexture(nil, "ARTWORK", nil, 5)
        gem:SetSize(32, 32)
        local a = math.rad((i - 1) * 90)
        gem:SetPoint("CENTER", display, "CENTER", math.sin(a) * 123, math.cos(a) * 123)
        display.gems[i] = gem
    end
    display.centerText = display:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    display.centerText:SetFont(FONT, 18, "")
    display.centerText:SetShadowOffset(1, -1)
    display.centerText:SetPoint("CENTER")
    -- open styles: one line about the hovered totem below its name
    display.centerLine = display:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    display.centerLine:SetFont(FONT, 12, "")
    display.centerLine:SetShadowOffset(1, -1)
    display.centerLine:SetWidth(124)
    display.centerLine:SetPoint("TOP", display, "CENTER", 0, -6)
    display.plate = display:CreateTexture(nil, "ARTWORK")
    display.plate:SetSize(180, 45)
    display.plate:SetPoint("TOP", display, "BOTTOM", 0, 6)
    display.plate:SetTexture(Theme().textures.plate)
    display.nameText = display:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    display.nameText:SetFont(FONT, 14, "")
    display.nameText:SetShadowOffset(1, -1)
    display.nameText:SetPoint("CENTER", display.plate, "CENTER", 0, 0)
    display:SetScript("OnUpdate", OnUpdate)

    -- Keys "field 1".."field 8": act on the open ring / bar row, otherwise on
    -- the active set (Core/SecureSnippets FIELD_PRE). Only keys the player
    -- binds himself; nothing is bound by Totemruf.
    for k = 1, ns.Keys.FIELDS do
        local f = CreateFrame("Button", "TotemrufField" .. k .. "Button", UIParent, "SecureActionButtonTemplate")
        f:SetSize(1, 1)
        f:SetPoint("CENTER")
        f:SetAlpha(0)
        f:EnableMouse(false)
        f:RegisterForClicks("AnyDown", "AnyUp")
        f:SetAttribute("useOnKeyDown", false)
        f:SetAttribute("pressAndHoldAction", false)
        f:SetAttribute("field", k)
        SecureHandlerSetFrameRef(f, "ring", header)
        SecureHandlerSetFrameRef(f, "bar", ns.Bar.GetFrame())
        SecureHandlerWrapScript(f, "OnClick", header, ns.SecureSnippets.FIELD_PRE, ns.SecureSnippets.SELECT_POST)
    end

    -- Keys "next set" / "previous set": secure click handlers (Core/SecureSnippets
    -- CYCLE_SET), so switching also works in combat and updates an open ring/bar.
    Ring.cycleButtons = {}
    for name, delta in pairs({ TotemrufNextSetButton = 1, TotemrufPrevSetButton = -1 }) do
        local c = CreateFrame("Button", name, UIParent, "SecureHandlerClickTemplate")
        c:SetSize(1, 1)
        c:SetPoint("CENTER")
        c:SetAlpha(0)
        c:EnableMouse(false)
        c:RegisterForClicks("AnyUp")
        c:SetAttribute("delta", delta)
        c:SetAttribute("_onclick", ns.SecureSnippets.CYCLE_SET)
        SecureHandlerSetFrameRef(c, "ring", header)
        SecureHandlerSetFrameRef(c, "bar", ns.Bar.GetFrame())
        SecureHandlerSetFrameRef(c, "active", activeButton)
        for i, b in ipairs(setButtons) do SecureHandlerSetFrameRef(c, "set" .. i, b) end
        Ring.cycleButtons[name] = c
    end
    -- paging in the one-row bar switches sets the same way
    ns.Bar.LinkPaging(header, activeButton, setButtons)

    -- The display follows the secure state by polling. No insecure code may run
    -- inside the secure click (a hook there could taint the spell cast).
    local watcher = CreateFrame("Frame")
    local last = {}
    watcher:SetScript("OnUpdate", function(_, elapsed)
        Ring.VisibilityStep(elapsed or 0)
        local view, element, marked = header:GetAttribute("view"), header:GetAttribute("element"), header:GetAttribute("marked")
        local set = header:GetAttribute("set")
        if view ~= last.view or element ~= last.element or marked ~= last.marked or set ~= last.set then
            last.view, last.element, last.marked, last.set = view, element, marked, set
            if view and view ~= "closed" and not IsResting() then
                preview, flashUntil = nil, nil
                display:SetAlpha(1)
            end
            Ring.Refresh()
        end
        local activeSet = header:GetAttribute("active-set")
        if activeSet ~= last.activeSet then
            local before = last.activeSet
            last.activeSet = activeSet
            if before ~= nil and ns.OnSecureActiveSet then ns.OnSecureActiveSet(activeSet) end
            Ring.Refresh()
        end
        local seq = header:GetAttribute("seq")
        if seq ~= last.seq then
            last.seq = seq
            local result = header:GetAttribute("result")
            if result and ns.OnRingResult then ns.OnRingResult(result) end
        end
    end)
end

-- Display-only preview (no secure state, never casts). view nil hides it.
local flashUntil -- a set shown briefly after switching sets (display only)
--- True while no ring is actively used: closed, or resting on the first
--- ring with "always show" and no key held.
IsResting = function()
    local view = header:GetAttribute("view")
    if view == nil or view == "closed" then return true end
    return header:GetAttribute("persistent") and view == header:GetAttribute("start-view") and not header:GetAttribute("holding")
end

--- Display-only preview (never casts, no secure state). view nil hides it.
---@param view string|nil "element" | "totem"
---@param element string|nil
---@return boolean ok false while a ring is actively used
function Ring.SetPreview(view, element)
    if mode == "bar" then return ns.Bar.SetPreview(view ~= nil) end
    if view and not IsResting() then return false end
    flashUntil = nil
    preview = view and { view = view, element = element } or nil
    display:SetAlpha(1)
    Ring.Refresh()
    return true
end

-- After switching sets while the ring rests (hidden, or invisible in the
-- mouseover mode): show the new set for a moment. Display only, so it also
-- works in combat and never takes a click.
local FLASH_TIME = 2.5
local HOVER_GRACE = 0.8 -- seconds away before the ring fades (mouseover mode)
local hoverAway = 0
--- After switching sets while the ring rests (hidden, or invisible in the
--- mouseover mode): shows the new set for a moment. Display only, so it also
--- works in combat and never takes a click.
---@param index integer set index
function Ring.FlashSet(index)
    if mode ~= "ring" or not display or not index or index < 1 or not resolvedSets[index] then return end
    if not IsResting() or (preview and not flashUntil) then return end
    if persistentOn and not ns.db.ringHover then return end -- the visible ring switches itself
    preview = { view = "set", set = index }
    flashUntil = GetTime() + FLASH_TIME
    display:SetAlpha(1)
    Ring.Refresh()
end

-- Per frame: end a flash; mouseover mode: the resting ring fades in while the
-- mouse is over it and out again (SetAlpha is allowed in combat).
function Ring.VisibilityStep(elapsed)
    if not display then return end
    local target = 1
    if flashUntil then
        if GetTime() > flashUntil then
            target = 0
            if (display:GetAlpha() or 1) <= 0.05 then
                flashUntil = nil
                preview = nil
                Ring.Refresh()
                if not (persistentOn and ns.db.ringHover) then display:SetAlpha(1) end
                return
            end
        end
    elseif mode == "ring" and persistentOn and ns.db.ringHover and not Ring.IsEditing() and not preview then
        -- also an open totem/set ring ("stay in the ring") fades when the mouse
        -- leaves and comes back with it; never while the key is held, and only
        -- after a short moment away (time to reach the ring after a key tap)
        if display:IsMouseOver() or header:GetAttribute("holding") then
            hoverAway = 0
        else
            hoverAway = hoverAway + elapsed
            if hoverAway > HOVER_GRACE then target = 0 end
        end
    end
    local alpha = display:GetAlpha() or 1
    if alpha ~= target then
        local step = elapsed * (target > alpha and 8 or 3)
        if alpha < target then alpha = math.min(target, alpha + step) else alpha = math.max(target, alpha - step) end
        display:SetAlpha(alpha)
    end
end

--- True while a preview (or the bar preview) is shown.
---@return boolean
function Ring.IsPreview()
    if mode == "bar" then return ns.Bar.IsPreview() end
    return preview ~= nil
end

--- Runs `fn` now, or after combat when secure frames are locked. A newer
--- call with the same key replaces a pending one.
---@param key string
---@param fn function
---@return boolean ranNow
local function Deferred(key, fn)
    if InCombatLockdown() then
        pending[key] = fn
        return false
    end
    fn()
    return true
end

--- Runs the work deferred during combat (PLAYER_REGEN_ENABLED).
function Ring.FlushPending()
    for key, fn in pairs(pending) do
        pending[key] = nil
        fn()
    end
end

-- byElement[elementKey] = catalog slots { key, name, icon, status, ranks };
-- utility = utility spell slots (bar only). Feeds ring and bar.
-- Set keys: "ring" sets open their set ring, "sequence" sets cast their
-- /castsequence macro, unused keys do nothing.

--- Name of Call of the Elements if it is learned, else nil.
local function CallSpellName(utility)
    for _, u in ipairs(utility or {}) do
        if u.key == "call_of_the_elements" and u.status == "ready" then return u.name end
    end
end

-- What a set key does for set `i`: open the set ring, cast the sequence or
-- Call of the Elements macro, or nothing (no set / not usable in this mode).
local function ApplySetKey(b, i, set, callSpell)
    local static = set and (set.behavior == "sequence" or set.behavior == "call")
    local disabled = not set or (mode == "bar" and ns.charDB.displayMode ~= "sets" and not static)
    local macro
    if set and set.behavior == "call" then
        macro = ns.Sets.CallMacro(i, set.slots, callSpell)
    elseif set and set.behavior == "sequence" then
        macro = ns.Sets.SequenceMacro(set.slots, ns.db.sequenceReset)
    end
    if static then
        b:SetAttribute("sequence", true)
        b:SetAttribute("open-set", nil)
        b:SetAttribute("type", macro and "macro" or nil)
        b:SetAttribute("macrotext", macro)
    elseif disabled then
        b:SetAttribute("sequence", true) -- inert: no type, nothing happens
        b:SetAttribute("open-set", nil)
        b:SetAttribute("type", nil)
        b:SetAttribute("macrotext", nil)
    else
        b:SetAttribute("sequence", nil)
        b:SetAttribute("open-set", i)
        b:SetAttribute("type", nil)
        b:SetAttribute("macrotext", nil)
    end
end

--- Sets up all set keys, the active-set key and the totem bar buttons of
--- the sets (out of combat).
local function ConfigureSetButtons(sets, utility)
    local callSpell = CallSpellName(utility)
    for i, b in ipairs(setButtons) do
        local set = sets[i]
        -- totem bar slots of this set, one per element ("multispell":
        -- SetMultiCastSpell(action, spell)) with the totem marked for Call of the Elements
        local callSlots = (set and set.behavior == "call") and ns.Sets.CallSlots(set.slots) or {}
        for k, sb in ipairs(slotButtons[i]) do
            local slot = callSlots[ns.Elements.list[k].key]
            local ready = slot and slot.spellID
            sb:SetAttribute("type", ready and "multispell" or nil)
            sb:SetAttribute("action", ns.Sets.MultiCastAction(ns.Elements.list[k].key))
            sb:SetAttribute("spell", ready and slot.spellID or nil)
        end
        ApplySetKey(b, i, set, callSpell)
    end
    header:SetAttribute("set-count", #sets)
    header:SetAttribute("active-set", ns.charDB.activeSet)
    -- "Active set" key: behaves like the key of the active set
    local active = ns.charDB.activeSet
    ApplySetKey(activeButton, active or 0, active and sets[active], callSpell)
end

--- The resolved sets of the active profile ({ name, behavior, slots, icon }).
---@return table[]
function Ring.GetSets()
    return resolvedSets
end

--- New ring content: catalog slots, utility spells and sets. Rebuilds the
--- secure attributes, the set keys and the bar (deferred in combat).
---@param byElement table<string, TotemrufSlot[]>
---@param utility TotemrufSlot[]
---@param sets TotemrufSet[]
---@return boolean ranNow
function Ring.SetTotems(byElement, utility, sets)
    return Deferred("totems", function()
        totems = byElement
        resolvedSets = {}
        for i, set in ipairs(sets or {}) do
            local slots = ns.Sets.Resolve(set, byElement)
            resolvedSets[i] = { name = set.name, behavior = set.behavior, slots = slots, icon = ns.Sets.Icon(set, slots) }
        end
        local fan = ns.db.showRanks and FAN_OUTER or nil
        satellites = {}
        for _, u in ipairs(utility or {}) do
            local cfg = ns.db.utility[u.key]
            if u.status == "ready" and cfg and cfg.show then
                local x, y = ns.Geometry.SatellitePosition(cfg.angle, fan and SAT_DIST_FAN or SAT_DIST)
                satellites[#satellites + 1] = { x = x, y = y, spell = u.name, name = u.name, icon = u.icon, spellID = u.spellID }
            end
        end
        -- The secure frame must cover fan and satellites, or the mouse position is unknown there.
        local extent = OUTER + 8
        if fan then extent = FAN_OUTER + 8 end
        if #satellites > 0 then extent = math.max(extent, (fan and SAT_DIST_FAN or SAT_DIST) + SAT_HIT + 8) end
        local size = math.max(SIZE, 2 * extent)
        header:SetSize(size, size)
        local secure = {}
        for key, list in pairs(byElement) do
            secure[key] = {}
            for i, t in ipairs(list) do
                secure[key][i] = { spell = t.status == "ready" and t.name or nil, status = t.status, ranks = t.ranks }
            end
        end
        local layout = ns.Geometry.NewLayout(4, INNER, OUTER)
        for k, v in pairs(ns.SecureSnippets.BuildAttributes(layout, size, secure, fan, satellites, SAT_HIT, resolvedSets)) do
            header:SetAttribute(k, v)
        end
        ConfigureSetButtons(resolvedSets, utility)
        Ring.UpdateBindingNames()
        ns.Bar.SetContent(byElement, utility, ns.db.showRanks, ns.ResolveIcon,
            ns.charDB.displayMode == "sets" and resolvedSets or nil)
        if display:IsShown() then Ring.Refresh() end
    end)
end

--- Applies scale and position to ring and bar, clamped to the screen.
---@param db table settings (scale, position)
---@return boolean ranNow
function Ring.ApplyPosition(db)
    return Deferred("position", function()
        local scale = ns.Settings.ClampScale(db.scale)
        local x, y = ns.Geometry.ClampOffset(db.position.x, db.position.y, (OUTER + 8) * scale,
            UIParent:GetWidth(), UIParent:GetHeight())
        for _, frame in ipairs({ header, display }) do
            frame:SetScale(scale)
            frame:ClearAllPoints()
            -- SetPoint offsets are in the frame's own scaled units.
            frame:SetPoint("CENTER", UIParent, "CENTER", x / scale, y / scale)
        end
        ns.Bar.ApplyPosition(x, y)
    end)
end

--- Applies the design kind and "always show" (out of combat; deferred
--- otherwise). Also resets any open state, e.g. a ring stuck open.
---@param kind "ring"|"bar"
---@param isPersistent boolean
---@return boolean ranNow
function Ring.Configure(kind, isPersistent)
    preview = nil
    return Deferred("configure", function()
        mode, persistentOn = kind or "ring", isPersistent and true or false
        header:SetAttribute("mode", mode)
        header:SetAttribute("persistent", persistentOn or nil)
        local startView = (ns.charDB and ns.charDB.displayMode == "sets") and "setchoice" or "element"
        header:SetAttribute("start-view", startView)
        header:SetAttribute("stay", ns.db.afterCast == "stay" or nil)
        header:SetAttribute("set", nil)
        header:SetAttribute("holding", nil)
        header:SetAttribute("marked", nil)
        header:SetAttribute("element", nil)
        ClearOverrideBindings(header)
        local ringPersistent = mode == "ring" and persistentOn
        if ringPersistent then
            -- "Always show": the ring rests visibly; its click area takes the mouse.
            display:SetFrameStrata("MEDIUM")
            header:SetAttribute("view", startView)
            header:Show()
        else
            display:SetFrameStrata("DIALOG")
            header:SetAttribute("view", "closed")
            header:Hide()
        end
        ns.Bar.Configure(mode == "bar", persistentOn)
        Ring.Refresh()
    end)
end

--- Closes an open ring (resets the state).
function Ring.Close() return Ring.Configure(mode, persistentOn) end
--- Active design kind: "ring" | "bar".
function Ring.GetMode() return mode end
--- The display frame (e.g. anchor of the call animation).
function Ring.GetDisplay() return display end
--- Index of the set whose ring is open, if any.
function Ring.GetCurrentSet() return header and header:GetAttribute("set") end

--- After the active set changed (out of combat): an open set ring or set
--- choice switches to it, an open bar opens its row.
---@param index integer
function Ring.ShowSet(index)
    if InCombatLockdown() or not header or not index or index < 1 then return end
    local view = header:GetAttribute("view")
    if view == "set" or view == "setchoice" then
        header:SetAttribute("marked", nil)
        header:SetAttribute("set", index)
        header:SetAttribute("view", "set")
    end
    if mode == "bar" and ns.charDB.displayMode == "sets" then ns.Bar.OpenRow(index) end
end

-- Edit mode ------------------------------------------------------------------
-- Shows the element ring as a draggable preview with a dashed frame. Only the
-- display moves; the secure ring follows when the position is locked.

local edit

--- Dashed frame around the display in edit mode (created on first use).
local function CreateDashes()
    local margin, thickness = 6, 2
    local len = SIZE + 2 * margin
    local dashes = {}
    local function Side(file, w, h, l, r, t, b)
        local tex = display:CreateTexture(nil, "OVERLAY")
        tex:SetTexture(ns.Themes.MEDIA .. file, "REPEAT", "REPEAT")
        tex:SetSize(w, h)
        tex:SetTexCoord(l, r, t, b)
        dashes[#dashes + 1] = tex
        return tex
    end
    Side("Dash", len, thickness, 0, len / 16, 0, 1):SetPoint("BOTTOM", display, "TOP", 0, margin)
    Side("Dash", len, thickness, 0, len / 16, 0, 1):SetPoint("TOP", display, "BOTTOM", 0, -margin)
    Side("DashV", thickness, len, 0, 1, 0, len / 16):SetPoint("RIGHT", display, "LEFT", -margin, 0)
    Side("DashV", thickness, len, 0, 1, 0, len / 16):SetPoint("LEFT", display, "RIGHT", margin, 0)
    return dashes
end

--- Offset of the display center from the screen center, in UIParent units.
---@return number x
---@return number y
function Ring.DisplayOffset()
    if mode == "bar" then return ns.Bar.Offset() end
    local scale = display:GetScale()
    local cx, cy = display:GetCenter()
    return cx * scale - UIParent:GetWidth() / 2, cy * scale - UIParent:GetHeight() / 2
end

--- True in edit mode (ring or bar).
---@return boolean
function Ring.IsEditing()
    if mode == "bar" then return ns.Bar.IsEditing() end
    return edit ~= nil
end

--- Edit mode: shows the ring (or bar) as a draggable preview with a dashed
--- frame. Leaving it without locking discards the move. Out of combat only.
---@param on boolean
---@return boolean ok
function Ring.SetEditMode(on)
    if mode == "bar" then
        local ok = ns.Bar.SetEditMode(on)
        if ok and not on then Ring.ApplyPosition(ns.db) end
        return ok
    end
    if on then
        if InCombatLockdown() then return false end
        if not Ring.SetPreview("element") then return false end
        edit = edit or {}
        edit.dashes = edit.dashes or CreateDashes()
        for _, t in ipairs(edit.dashes) do t:Show() end
        -- The invisible secure click area lies over the ring; it would catch
        -- the drag. Edit mode is out of combat only, so it may be
        -- switched off here and is restored when editing ends.
        clickArea:EnableMouse(false)
        display:SetFrameStrata("DIALOG")
        display:Raise()
        display:SetMovable(true)
        display:SetClampedToScreen(true)
        display:EnableMouse(true)
        display:RegisterForDrag("LeftButton")
        display:SetScript("OnDragStart", display.StartMoving)
        display:SetScript("OnDragStop", display.StopMovingOrSizing)
        return true
    end
    if edit then
        for _, t in ipairs(edit.dashes) do t:Hide() end
        edit = nil
    end
    display:EnableMouse(false)
    display:SetScript("OnDragStart", nil)
    display:SetScript("OnDragStop", nil)
    if not InCombatLockdown() then
        clickArea:EnableMouse(true)
        display:SetFrameStrata((mode == "ring" and persistentOn) and "MEDIUM" or "DIALOG")
    end
    Ring.SetPreview(nil)
    Ring.ApplyPosition(ns.db)
    return true
end
